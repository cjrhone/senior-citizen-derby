extends DerbyVehicle
## The Caddy Couple's golf cart: a tiny two-seater. Carl drives (and
## doesn't fight), Mavis rides shotgun and swings a golf club at anyone who
## comes alongside. To keep two-on-one fair the cart is kiddie-sized,
## slow and turns like a shopping trolley full of bricks.

## Mavis's character scene (a FredDriver).
@export var passenger_scene: PackedScene
## Extra cut to the turning on top of the Handling stat.
@export var turn_penalty := 0.7

var passenger: FredDriver
var _passenger_anchor: Node3D


func _ready() -> void:
	super()
	max_yaw_rate *= turn_penalty
	steer_speed *= turn_penalty
	_passenger_anchor = get_node_or_null("PassengerAnchor")
	if passenger_scene == null or _passenger_anchor == null:
		return
	passenger = passenger_scene.instantiate() as FredDriver
	passenger.name = "Passenger"
	add_child(passenger)
	# Mavis fights with the golf row's attack stats (and club quirks), so the
	# character select bars describe her, not hand-set scene numbers.
	RacerStats.apply_rider(passenger, "golf")
	# Two ragdolls on one tiny bench: don't let them fight over the space.
	var d := rider as FredDriver
	if d:
		for a: PhysicalBone3D in d.bones.values():
			for b: PhysicalBone3D in passenger.bones.values():
				a.add_collision_exception_with(b)
	passenger.seat_on(self, _passenger_anchor)
	_build_club()


## A driver (the golf kind) in Mavis's right hand, down the fingers like the
## chainsaw cane.
func _build_club() -> void:
	var attach := BoneAttachment3D.new()
	attach.name = "GolfClub"
	attach.bone_name = FredDriver.BONE_PREFIX + "RightHand"
	passenger.skeleton.add_child(attach)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.78, 0.8, 0.84)
	steel.metallic = 1.0
	steel.roughness = 0.25
	var grip := StandardMaterial3D.new()
	grip.albedo_color = Color(0.1, 0.1, 0.1)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.15, 0.15, 0.2)
	head_mat.metallic = 0.6
	head_mat.roughness = 0.3
	var parts := [
		[CylinderMesh.new(), grip, Vector3(0, 0.08, 0), Vector3(0.022, 0.2, 0.022)],
		[CylinderMesh.new(), steel, Vector3(0, 0.55, 0), Vector3(0.012, 0.8, 0.012)],
		[BoxMesh.new(), head_mat, Vector3(0, 0.98, 0.05), Vector3(0.07, 0.09, 0.16)],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var mesh: PrimitiveMesh = p[0]
		if mesh is CylinderMesh:
			(mesh as CylinderMesh).top_radius = p[3].x
			(mesh as CylinderMesh).bottom_radius = p[3].x
			(mesh as CylinderMesh).height = p[3].y
			(mesh as CylinderMesh).radial_segments = 8
		else:
			(mesh as BoxMesh).size = p[3]
		mi.mesh = mesh
		mi.material_override = p[1]
		mi.position = p[2]
		attach.add_child(mi)


func _physics_process(delta: float) -> void:
	super(delta)
	if passenger == null or not passenger.is_seated():
		return
	passenger.update_drive_state(forward_speed(), steering / maxf(max_steer_angle, 0.01), false)
	passenger.set_nitro(nitro_active)
	# The club is in her right hand: every swing is a right-handed one.
	if passenger._strike == "punch" and passenger._strike_t < STRIKE_SIDE_LOCK_T:
		passenger._strike_side = "Right"


const STRIKE_SIDE_LOCK_T := 0.2


## Mavis does the fighting, so attack items (Prune Juice, Chainsaw Cane) go to her.
func fighter() -> DerbyDriver:
	if passenger and passenger.is_seated():
		return passenger
	return rider


func eject(reason: String, extra_velocity := Vector3.ZERO) -> void:
	var had_rider := has_rider()
	super(reason, extra_velocity)
	if had_rider and not has_rider() and passenger and passenger.is_seated():
		# Mavis goes flying too, a little to the side.
		passenger.eject(_prev_velocity + extra_velocity + global_basis.x * -1.5, angular_velocity, global_position)


func respawn_at(xform: Transform3D) -> void:
	super(xform)
	if passenger:
		passenger.seat_on(self, _passenger_anchor)


func finish_race() -> void:
	super()
	if passenger:
		passenger.celebrate()
