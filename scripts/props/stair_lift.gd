@tool
extends Node3D
## Stair lift booster. Drive onto the glowing pad (under the big arrow sign)
## and the lift seat grabs you: it carries you along its wall rail, up over
## whatever is in the way and back down, fast. Several racers can ride at
## once, one seat each, a short gap apart. Nobody can hurt you on the ride
## (no hits, no dogs, no knock-outs), and at the end it drops you off with a
## full nitro tank and a shove.
##
## Local space: the ride runs along +Z from the pad (z = 0) for `length`
## metres. The rail is on the wall_side (+1 = +X, -1 = -X). Everything is
## built in code, so placing one is just this node and a transform.

@export var length := 22.0:
	set(v):
		length = v
		_rebuild()
## How high the seat climbs mid-ride (m).
@export var rise := 1.6:
	set(v):
		rise = v
		_rebuild()
## Which side the wall rail is on: 1 = +X, -1 = -X.
@export var wall_side := 1.0:
	set(v):
		wall_side = v
		_rebuild()
## Ride speed (m/s), scaled by the rider's speed_mult (Slow Race).
@export var speed := 24.0
## Gap (m) kept between riders: the next racer boards once the one in front
## is this far up the rail.
@export var rider_gap := 3.0
## Exit speed as a multiple of the rider's top speed.
@export var exit_boost := 1.35

const RAIL_OUT := 1.05 # rail's sideways distance from the ride line
const RAIL_UP := 0.95 # rail height above the seat

## One per racer on the lift.
class Ride:
	var vehicle: DerbyVehicle
	var s := 0.0 # 0..1 along the ride
	var gravity := 1.0
	var chair: Node3D

var _rides: Array[Ride] = []
var _entry: Area3D
var _looks: Node3D
## The empty seat waiting at the bottom.
var _chair: Node3D
var _arrow: Node3D
var _chevrons: Array[MeshInstance3D] = []
var _pad_mat: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	var area := Area3D.new()
	area.name = "Entry"
	area.collision_layer = 0
	area.collision_mask = 1 << 1 # vehicles
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 2.0, 2.6)
	shape.shape = box
	shape.position = Vector3(0, 1.0, 0.2)
	area.add_child(shape)
	add_child(area)
	_entry = area


# --- Ride ---------------------------------------------------------------------

## Ride line point at s (0..1), local space. Up the "stairs" over the
## first quarter, along the landing, back down over the last quarter.
func _point(s: float) -> Vector3:
	var up := smoothstep(0.0, 0.28, s) * (1.0 - smoothstep(0.72, 1.0, s))
	return Vector3(0.0, 0.05 + rise * up, s * length)


## Seat anyone waiting on the pad, as soon as the rider in front has
## cleared the gap.
func _board_waiting() -> void:
	for body in _entry.get_overlapping_bodies():
		var v := body as DerbyVehicle
		if v == null or v.on_lift or v.locked or v.finished or not v.has_rider():
			continue
		var clear := true
		for r in _rides:
			if r.s * length < rider_gap:
				clear = false
		if not clear:
			return
		var ride := Ride.new()
		ride.vehicle = v
		ride.gravity = v.gravity_scale
		ride.chair = _build_chair(_looks)
		_rides.append(ride)
		v.on_lift = true
		v.locked = true # no fighting from the seat either
		v.riding = false
		v.gravity_scale = 0.0
		Sfx.play("item_get", v.global_position, -2.0 if v.player_controlled else -10.0, 0.0)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_board_waiting()
	for ride in _rides.duplicate():
		_carry(ride, delta)
	# The waiting seat hides while someone has only just set off.
	if _chair:
		var busy := false
		for r in _rides:
			if r.s * length < rider_gap:
				busy = true
		_chair.visible = not busy


func _carry(ride: Ride, delta: float) -> void:
	var v := ride.vehicle
	if not is_instance_valid(v):
		_drop(ride)
		return
	var target := to_global(_point(ride.s))
	# Respawned (or otherwise yanked away) mid-ride: let go, no boost.
	if v.global_position.distance_to(target) > 4.0 + speed * v.speed_mult * 0.1:
		_release(ride, false)
		return
	ride.s = minf(ride.s + speed * v.speed_mult * delta / length, 1.0)
	target = to_global(_point(ride.s))
	var ahead := to_global(_point(minf(ride.s + 0.02, 1.0))) - to_global(_point(maxf(ride.s - 0.02, 0.0)))
	var tangent := ahead.normalized() if ahead.length_squared() > 0.0001 else global_basis.z
	v.linear_velocity = tangent * speed * v.speed_mult + (target - v.global_position) * 12.0
	# Face along the rail, nose tipped up the stairs.
	var z := tangent
	var x := Vector3.UP.cross(z).normalized()
	var want := Basis(x, z.cross(x), z)
	var dq := want.get_rotation_quaternion() * v.global_basis.get_rotation_quaternion().inverse()
	if dq.w < 0.0:
		dq = -dq
	var axis := Vector3(dq.x, dq.y, dq.z)
	var spin := Vector3.ZERO
	if axis.length() > 0.00001:
		spin = axis.normalized() * 2.0 * acos(clampf(dq.w, -1.0, 1.0)) * 10.0
	v.angular_velocity = spin
	if is_instance_valid(ride.chair):
		ride.chair.position = _point(ride.s)
	if ride.s >= 1.0:
		_release(ride, true)


## Forget a ride and put its seat away.
func _drop(ride: Ride) -> void:
	_rides.erase(ride)
	if is_instance_valid(ride.chair):
		ride.chair.queue_free()


func _release(ride: Ride, boost: bool) -> void:
	var v := ride.vehicle
	_drop(ride)
	if not is_instance_valid(v):
		return
	v.on_lift = false
	v.locked = false
	v.gravity_scale = ride.gravity
	v._grace = 0.6
	if boost:
		var fwd := global_basis.z
		var out := maxf(v.top_speed_kmh / 3.6 * exit_boost * v.speed_mult, speed * v.speed_mult)
		v.linear_velocity = fwd * out
		v.angular_velocity = Vector3.ZERO
		v.add_boost(1.5) # "full tank": a short nitro burst off the top
		Sfx.play("boost_start", v.global_position, -2.0 if v.player_controlled else -10.0, 0.0)


# --- Looks --------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if _arrow:
		_arrow.position.y = 3.0 + 0.15 * sin(_t * 3.0)
	# Chevrons light up in sequence, running toward the rail.
	for i in _chevrons.size():
		var k := fmod(_t * 2.0 - i * 0.33, 1.0)
		(_chevrons[i].material_override as StandardMaterial3D).emission_energy_multiplier = 0.6 + 2.4 * maxf(0.0, 1.0 - k * 2.0)
	if _pad_mat:
		_pad_mat.emission_energy_multiplier = 0.5 + 0.35 * sin(_t * 4.0)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var old := get_node_or_null("Looks")
	if old:
		remove_child(old)
		old.queue_free()
	_chevrons.clear()
	var root := Node3D.new()
	root.name = "Looks"
	add_child(root)
	_looks = root
	for r in _rides:
		r.chair = null # freed with the old looks; riders carry on without one
	var metal := _mat(Color(0.82, 0.82, 0.78), 0.35, 0.8)
	var beige := _mat(Color(0.85, 0.78, 0.62), 0.7)
	var green := _mat(Color(0.3, 0.85, 0.35), 0.5)
	green.emission_enabled = true
	green.emission = Color(0.3, 1.0, 0.35)
	green.emission_energy_multiplier = 0.5
	_pad_mat = green
	var yellow := _mat(Color(1.0, 0.85, 0.15), 0.5)
	yellow.emission_enabled = true
	yellow.emission = Color(1.0, 0.8, 0.1)
	yellow.emission_energy_multiplier = 1.2

	# The rail: a run of tubes along the wall side, on posts.
	var n := maxi(int(length / 1.0), 8)
	var side := Vector3(wall_side * RAIL_OUT, 0, 0)
	for i in n:
		var a := _point(float(i) / n) + side + Vector3.UP * RAIL_UP
		var b := _point(float(i + 1) / n) + side + Vector3.UP * RAIL_UP
		_tube(root, a, b, 0.05, metal)
	var posts := maxi(int(length / 3.5), 2)
	for i in posts + 1:
		var p := _point(float(i) / posts) + side + Vector3.UP * RAIL_UP
		_tube(root, Vector3(p.x, 0.0, p.z), p, 0.035, metal)
	# Motor box at the top of the run.
	_box(root, Vector3(0.35, 0.4, 0.5), _point(0.5) + side + Vector3.UP * (RAIL_UP + 0.3), beige)

	_chair = _build_chair(root)
	_chair.name = "Chair"

	# Glowing pad with running chevrons pointing up the ride.
	_box(root, Vector3(2.4, 0.03, 3.0), Vector3(0, 0.02, -0.3), green)
	for i in 3:
		var c := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(1.3, 0.6, 0.02)
		c.mesh = pm
		var m := yellow.duplicate() as StandardMaterial3D
		c.material_override = m
		# Apex (+Y) laid flat pointing down the ride (+Z).
		c.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.05, -1.3 + i * 0.85))
		root.add_child(c)
		_chevrons.append(c)

	# Sign over the pad, facing whoever is driving up to it.
	var board := Node3D.new()
	board.name = "Sign"
	root.add_child(board)
	board.position = Vector3(0, 0, -1.8)
	_tube(board, Vector3(-wall_side * 1.4, 0, 0), Vector3(-wall_side * 1.4, 2.6, 0), 0.05, metal)
	_arrow = Node3D.new()
	_arrow.position = Vector3(0, 3.0, 0)
	board.add_child(_arrow)
	var shaft := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.32, 0.6, 0.08)
	shaft.mesh = sm
	shaft.material_override = yellow
	shaft.position = Vector3(0, -0.2, 0)
	_arrow.add_child(shaft)
	var head := MeshInstance3D.new()
	var hm := PrismMesh.new()
	hm.size = Vector3(0.9, 0.55, 0.08)
	head.mesh = hm
	head.material_override = yellow
	head.position = Vector3(0, 0.37, 0)
	_arrow.add_child(head)
	var title := _label(board, "STAIR LIFT", Vector3(0, 2.25, 0), 96, Color(1.0, 0.9, 0.3))
	title.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	var sub := _label(board, "SAFE RIDE + BOOST", Vector3(0, 1.85, 0), 56, Color(0.6, 1.0, 0.6))
	sub.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y


## A seat at the bottom of the rail: a footplate under the racer and a
## chair back on the rail side.
func _build_chair(parent: Node3D) -> Node3D:
	var chair := Node3D.new()
	parent.add_child(chair)
	var metal := _mat(Color(0.82, 0.82, 0.78), 0.35, 0.8)
	var beige := _mat(Color(0.85, 0.78, 0.62), 0.7)
	_box(chair, Vector3(1.3, 0.06, 1.4), Vector3(wall_side * 0.15, -0.02, 0), beige)
	_box(chair, Vector3(0.12, 0.8, 1.0), Vector3(wall_side * 0.85, 0.45, 0), beige)
	_box(chair, Vector3(0.5, 0.08, 0.12), Vector3(wall_side * 0.55, 0.7, -0.45), beige)
	_box(chair, Vector3(0.5, 0.08, 0.12), Vector3(wall_side * 0.55, 0.7, 0.45), beige)
	_box(chair, Vector3(0.25, 0.3, 0.3), Vector3(wall_side * RAIL_OUT, RAIL_UP, 0), metal)
	chair.position = _point(0.0)
	return chair


func _mat(color: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _tube(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var seg_len := a.distance_to(b)
	if seg_len < 0.001:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = seg_len
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = mat
	var y := (b - a) / seg_len
	var ref := Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x := ref.cross(y).normalized()
	var z := x.cross(y)
	mi.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)
	parent.add_child(mi)


func _label(parent: Node3D, text: String, pos: Vector3, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.005
	l.modulate = color
	l.outline_size = 18
	l.outline_modulate = Color(0.08, 0.06, 0.04)
	l.position = pos
	parent.add_child(l)
	return l
