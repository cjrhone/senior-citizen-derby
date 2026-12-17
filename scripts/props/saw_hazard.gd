class_name SawHazard
extends Node3D
## A spinning floor saw. Any racer who touches the blade loses one limb
## (an arm or a leg, whichever touched it; a random one if the cart did).
## The blade runs along the node's local Z (the direction racers travel).

@export var blade_radius := 0.6
## How high the blade's centre sits. Below radius = partly buried in a slot.
@export var blade_height := 0.12
@export var spin_speed := 22.0 ## rad/s
## Seconds before the same racer can lose another limb to this saw.
@export var cooldown := 1.0
## Chance a racer whose cart rolls over the blade gets split down the middle
## instead of losing a limb. Bodies that slide into the blade always split.
@export var split_chance := 0.3

var _blade: Node3D
var _sparks: CPUParticles3D
var _last_cut := {} # driver instance id -> time
var _pending := {} # driver instance id -> [driver, time the cart touched]
var _time := 0.0


func _ready() -> void:
	add_to_group("road_hazards")
	_build()
	var hum := Sfx.make_loop("saw_loop", self, -8.0, 4.0)
	if hum:
		hum.play()


func _process(delta: float) -> void:
	_blade.rotate_object_local(Vector3.UP, spin_speed * delta)


func _physics_process(delta: float) -> void:
	_time += delta
	# The cart went over the blade but Fred's own legs straddled it: the
	# saw still gets a limb.
	for id in _pending.keys():
		var entry: Array = _pending[id]
		if _time - entry[1] > 0.6:
			_pending.erase(id)
			var driver: FredDriver = entry[0]
			if is_instance_valid(driver) and driver.is_seated():
				_cut(driver, "")


func _build() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.78, 0.8, 0.84)
	steel.metallic = 1.0
	steel.roughness = 0.25
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.12, 0.13)
	dark.roughness = 0.6
	var hazard := StandardMaterial3D.new()
	hazard.albedo_color = Color(0.95, 0.75, 0.1)

	# Housing: a yellow plate with a dark slot the blade pokes out of.
	var plate := MeshInstance3D.new()
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(0.9, 0.06, blade_radius * 2.0 + 0.5)
	plate_mesh.material = hazard
	plate.mesh = plate_mesh
	plate.position.y = 0.03
	add_child(plate)
	var slot := MeshInstance3D.new()
	var slot_mesh := BoxMesh.new()
	slot_mesh.size = Vector3(0.18, 0.065, blade_radius * 2.0 + 0.1)
	slot_mesh.material = dark
	slot.mesh = slot_mesh
	slot.position.y = 0.035
	add_child(slot)

	# Blade: a thin disc standing on edge (axis = local X), with teeth.
	var pivot := Node3D.new()
	pivot.position.y = blade_height
	pivot.rotation.z = PI * 0.5 # disc axis along X
	add_child(pivot)
	_blade = Node3D.new()
	pivot.add_child(_blade)
	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = blade_radius
	disc_mesh.bottom_radius = blade_radius
	disc_mesh.height = 0.03
	disc_mesh.radial_segments = 40
	disc_mesh.material = steel
	disc.mesh = disc_mesh
	_blade.add_child(disc)
	var hub := MeshInstance3D.new()
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.12
	hub_mesh.bottom_radius = 0.12
	hub_mesh.height = 0.08
	hub_mesh.material = dark
	hub.mesh = hub_mesh
	_blade.add_child(hub)
	var tooth_mesh := PrismMesh.new()
	tooth_mesh.size = Vector3(0.09, 0.1, 0.03)
	tooth_mesh.material = steel
	for i in 16:
		var a := TAU * i / 16.0
		var tooth := MeshInstance3D.new()
		tooth.mesh = tooth_mesh
		# Prism points along its +Y; lay it in the disc plane (XZ here) pointing out.
		tooth.rotation = Vector3(PI * 0.5, a, 0)
		tooth.position = Vector3(sin(a), 0, cos(a)) * (blade_radius + 0.03)
		_blade.add_child(tooth)

	# Hit zone: the part of the blade above the ground.
	var area := Area3D.new()
	area.collision_layer = GameManager.LAYER_TRIGGERS
	area.collision_mask = GameManager.LAYER_RIDERS | GameManager.LAYER_VEHICLES
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = blade_radius + 0.05
	cyl.height = 0.22
	shape.shape = cyl
	shape.position.y = blade_height
	shape.rotation.z = PI * 0.5
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_body_entered)

	_sparks = CPUParticles3D.new()
	_sparks.position.y = blade_height + blade_radius * 0.8
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.explosiveness = 0.9
	_sparks.amount = 40
	_sparks.lifetime = 0.5
	_sparks.direction = Vector3.UP
	_sparks.spread = 60.0
	_sparks.initial_velocity_min = 3.0
	_sparks.initial_velocity_max = 7.0
	_sparks.gravity = Vector3(0, -14, 0)
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.02, 0.02, 0.06)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.75, 0.25)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.6, 0.1)
	glow.emission_energy_multiplier = 3.0
	spark_mesh.material = glow
	_sparks.mesh = spark_mesh
	add_child(_sparks)


func _on_body_entered(body: Node3D) -> void:
	var driver: FredDriver
	var touched := ""
	if body is PhysicalBone3D:
		var n: Node = body
		while n and not n is FredDriver:
			n = n.get_parent()
		driver = n as FredDriver
		touched = body.name
	elif body is DerbyVehicle:
		driver = (body as DerbyVehicle).rider as FredDriver
	if driver == null or not driver.is_seated() and touched == "":
		return
	if touched != "" and driver._loose.has(touched):
		return # a limb that already came off
	if driver.sliced:
		return
	# The blade stands on edge along the track: a body that goes into it
	# gets split down the middle.
	if touched == "Hips" or touched == "Spine1" or touched == "Head":
		_split(driver)
		return
	if touched == "":
		# Just the cart so far: Fred's legs are right behind it.
		if _time - _last_cut.get(driver.get_instance_id(), -100.0) >= cooldown:
			_pending[driver.get_instance_id()] = [driver, _time]
		return
	_cut(driver, touched)


func _cut(driver: FredDriver, touched: String) -> void:
	var id := driver.get_instance_id()
	_pending.erase(id)
	if _time - _last_cut.get(id, -100.0) < cooldown:
		return
	if touched == "" and randf() < split_chance:
		_split(driver) # the blade came up right between his legs
		return
	var limb := _pick_limb(driver, touched)
	if limb == "":
		return
	_last_cut[id] = _time
	if driver.absorb_hit():
		_sparks.restart()
		return # Painkillers: didn't feel a thing
	driver.sever(limb)
	driver.stagger(0.4)
	_sparks.restart()
	Sfx.play("saw_cut", global_position, 2.0)


func _split(driver: FredDriver) -> void:
	var id := driver.get_instance_id()
	_pending.erase(id)
	if _time - _last_cut.get(id, -100.0) < cooldown:
		return
	_last_cut[id] = _time
	_sparks.restart()
	if driver.absorb_hit():
		return # Painkillers: didn't feel a thing
	driver.slice_vertical(global_basis.x)
	Sfx.play("saw_cut", global_position, 4.0)


## The whole arm or leg that touched the blade, else a random one.
func _pick_limb(driver: FredDriver, touched: String) -> String:
	var whole := {
		"LeftUpLeg": "LeftUpLeg", "LeftLeg": "LeftUpLeg", "LeftFoot": "LeftUpLeg",
		"RightUpLeg": "RightUpLeg", "RightLeg": "RightUpLeg", "RightFoot": "RightUpLeg",
		"LeftArm": "LeftArm", "LeftForeArm": "LeftArm",
		"RightArm": "RightArm", "RightForeArm": "RightArm",
	}
	if whole.has(touched) and not driver._loose.has(whole[touched]):
		return whole[touched]
	var options: Array[String] = []
	# It's a floor saw: legs first.
	var pool := ["LeftUpLeg", "RightUpLeg"]
	if driver._loose.has("LeftUpLeg") and driver._loose.has("RightUpLeg"):
		pool = ["LeftArm", "RightArm"]
	for limb in pool:
		if not driver._loose.has(limb):
			options.append(limb)
	return options.pick_random() if not options.is_empty() else ""
