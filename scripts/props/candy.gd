extends Area3D
## A wrapped boiled sweet floating over the track. Drive through it for +1%
## speed (DerbyVehicle.add_candy, max 25). It pops back after a few seconds.
## Built entirely in code so the spawner can drop hundreds without a scene.

const COLORS := [
	Color(1.0, 0.2, 0.3), Color(1.0, 0.6, 0.1), Color(1.0, 0.9, 0.2),
	Color(0.3, 0.85, 0.35), Color(0.25, 0.6, 1.0), Color(0.75, 0.35, 1.0),
	Color(1.0, 0.45, 0.8),
]

## Seconds until a collected candy comes back.
@export var respawn_time := 8.0
@export var spin_speed := 2.5
@export var bob_height := 0.12
@export var candy_scale := 1.6

var _visual: Node3D
var _base_y := 0.0
var _phase := 0.0
var _away := 0.0


func _ready() -> void:
	monitorable = false
	collision_layer = 0
	collision_mask = GameManager.LAYER_VEHICLES | GameManager.LAYER_RIDERS
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.55
	shape.shape = sphere
	add_child(shape)
	_build_visual(COLORS.pick_random())
	_phase = randf() * TAU
	_base_y = _visual.position.y
	body_entered.connect(_on_body_entered)


func _build_visual(col: Color) -> void:
	_visual = Node3D.new()
	_visual.scale = Vector3.ONE * candy_scale
	add_child(_visual)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.15
	mat.metallic_specular = 0.9
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.35
	var stripe := StandardMaterial3D.new()
	stripe.albedo_color = Color(1, 1, 1)
	stripe.roughness = 0.2
	# Sweet in the middle...
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.17
	sm.height = 0.3
	body.mesh = sm
	body.material_override = mat
	body.scale = Vector3(1.25, 1, 1)
	_visual.add_child(body)
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.155
	bm.bottom_radius = 0.155
	bm.height = 0.06
	band.mesh = bm
	band.material_override = stripe
	band.rotation = Vector3(0, 0, PI / 2)
	_visual.add_child(band)
	# ...and twisted wrapper ends either side.
	for sx in [-1.0, 1.0]:
		var twist := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.13
		cm.height = 0.18
		cm.radial_segments = 6
		twist.mesh = cm
		twist.material_override = mat
		twist.rotation = Vector3(0, 0, -sx * PI / 2)
		twist.position = Vector3(sx * 0.3, 0, 0)
		_visual.add_child(twist)


func _process(delta: float) -> void:
	if _away > 0.0:
		_away -= delta
		if _away <= 0.0:
			_visual.visible = true
			_visual.scale = Vector3.ONE * 0.1
			create_tween().tween_property(_visual, "scale", Vector3.ONE * candy_scale, 0.3).set_trans(Tween.TRANS_BACK)
			set_deferred("monitoring", true)
		return
	_phase += delta
	_visual.rotation.y += spin_speed * delta
	_visual.position.y = _base_y + sin(_phase * 3.0) * bob_height


func _on_body_entered(body: Node) -> void:
	if _away > 0.0:
		return
	var v := _vehicle_of(body)
	if v == null or not v.has_rider():
		return
	var counted := v.add_candy()
	_away = respawn_time
	_visual.visible = false
	set_deferred("monitoring", false)
	if v.player_controlled:
		Sfx.play("item_tick" if counted else "box_pop", global_position, -2.0 if counted else -10.0, 0.0)
	_pop_fx(_visual.get_child(0).material_override.albedo_color)


func _vehicle_of(body: Node) -> DerbyVehicle:
	var n := body
	while n != null:
		if n is DerbyVehicle:
			return n
		n = n.get_parent()
	return null


func _pop_fx(col: Color) -> void:
	var fx := CPUParticles3D.new()
	fx.one_shot = true
	fx.amount = 14
	fx.lifetime = 0.45
	fx.explosiveness = 1.0
	fx.direction = Vector3.UP
	fx.spread = 180.0
	fx.initial_velocity_min = 2.0
	fx.initial_velocity_max = 4.0
	fx.gravity = Vector3(0, -6, 0)
	fx.scale_amount_min = 0.5
	fx.scale_amount_max = 1.0
	var m := SphereMesh.new()
	m.radius = 0.04
	m.height = 0.08
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	fx.mesh = m
	add_child(fx)
	fx.emitting = true
	get_tree().create_timer(1.0).timeout.connect(fx.queue_free)
