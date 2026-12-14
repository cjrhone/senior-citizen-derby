extends Node3D
## The Airborne item's wind-up: an air horn pops up over the user's head and
## swells while a red warning ring pulses on the floor round them, showing
## exactly who's about to get launched. Then it goes off (ItemEffects.blast).

const WINDUP := 1.1

var vehicle: DerbyVehicle
var driver: FredDriver
var radius := 4.5

var _t := 0.0
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _fill: MeshInstance3D
var _fill_mat: StandardMaterial3D
var _horn: Node3D


func setup(v: DerbyVehicle, d: FredDriver, r: float) -> void:
	vehicle = v
	driver = d
	radius = r


func _ready() -> void:
	_build()
	_follow()
	Sfx.play("airhorn", global_position, 4.0, 0.0)


func _physics_process(delta: float) -> void:
	_t += delta
	if not is_instance_valid(vehicle) or not vehicle.has_rider():
		queue_free()
		return
	_follow()
	var k := clampf(_t / WINDUP, 0.0, 1.0)
	# Pulse faster and brighter as it builds.
	var pulse := 0.5 + 0.5 * sin(_t * lerpf(10.0, 34.0, k))
	_ring_mat.albedo_color.a = lerpf(0.35, 0.95, pulse)
	_fill_mat.albedo_color.a = lerpf(0.05, 0.3, k) * (0.6 + 0.4 * pulse)
	_fill.scale = Vector3(radius * k, 1.0, radius * k)
	_horn.scale = Vector3.ONE * (1.0 + 0.25 * k + 0.06 * sin(_t * 40.0))
	if _t >= WINDUP:
		ItemEffects.blast(vehicle, driver, radius)
		queue_free()


func _follow() -> void:
	global_position = Vector3(vehicle.global_position.x, 0.06, vehicle.global_position.z)
	var head: Node3D = driver.bones.get("Head") if driver else null
	if head:
		_horn.global_position = head.global_position + Vector3.UP * 0.75
	var cam := get_viewport().get_camera_3d()
	if cam:
		var to := cam.global_position - _horn.global_position
		to.y = 0.0
		if to.length() > 0.1:
			_horn.global_rotation = Vector3(0, atan2(to.x, to.z) + PI * 0.5, 0)


func _build() -> void:
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.18
	tm.outer_radius = radius
	tm.rings = 48
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(1.0, 0.2, 0.1, 0.8)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.material = _ring_mat
	_ring.mesh = tm
	_ring.scale = Vector3(1, 0.05, 1)
	add_child(_ring)
	_fill = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.02
	_fill_mat = StandardMaterial3D.new()
	_fill_mat.albedo_color = Color(1.0, 0.3, 0.1, 0.1)
	_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.material = _fill_mat
	_fill.mesh = cm
	add_child(_fill)
	# The horn: red canister plus a flared trumpet.
	_horn = Node3D.new()
	_horn.top_level = true
	add_child(_horn)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.85, 0.1, 0.1)
	red.roughness = 0.4
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.95, 0.95)
	white.metallic = 0.4
	white.roughness = 0.3
	var can := MeshInstance3D.new()
	var canm := CylinderMesh.new()
	canm.top_radius = 0.09
	canm.bottom_radius = 0.09
	canm.height = 0.3
	canm.material = red
	can.mesh = canm
	_horn.add_child(can)
	var bell := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.04
	bm.bottom_radius = 0.17
	bm.height = 0.32
	bm.material = white
	bell.mesh = bm
	# Trumpet points sideways out of the top of the can.
	bell.rotation.z = -PI * 0.5
	bell.position = Vector3(0.2, 0.2, 0)
	_horn.add_child(bell)
