@tool
extends Node3D
## Stair lift booster. Drive onto the glowing pad (under the big arrow sign)
## and the lift seat grabs you: it carries you along its wall rail, up over
## whatever is in the way and back down, at a steady clip. Nobody can hurt
## you on the ride (no hits, no dogs, no knock-outs), and at the end it
## drops you off with a full nitro tank and a shove.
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
@export var speed := 8.0
## Exit speed as a multiple of the rider's top speed.
@export var exit_boost := 1.35
## Seconds for the empty seat to trundle back to the bottom.
@export var return_time := 1.2

const RAIL_OUT := 1.05 # rail's sideways distance from the ride line
const RAIL_UP := 0.95 # rail height above the seat

var _rider: DerbyVehicle
var _s := 0.0 # 0..1 along the ride
var _return := 0.0 # > 0 while the seat goes back down
var _gravity := 1.0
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
	area.body_entered.connect(_on_body_entered)


# --- Ride ---------------------------------------------------------------------

## Ride line point at s (0..1), local space. Up the "stairs" over the
## first quarter, along the landing, back down over the last quarter.
func _point(s: float) -> Vector3:
	var up := smoothstep(0.0, 0.28, s) * (1.0 - smoothstep(0.72, 1.0, s))
	return Vector3(0.0, 0.05 + rise * up, s * length)


func _on_body_entered(body: Node3D) -> void:
	var v := body as DerbyVehicle
	if v == null or _rider != null or _return > 0.0 or v.on_lift or v.locked or v.finished or not v.has_rider():
		return
	_rider = v
	_s = 0.0
	v.on_lift = true
	v.locked = true # no fighting from the seat either
	v.riding = false
	_gravity = v.gravity_scale
	v.gravity_scale = 0.0
	Sfx.play("item_get", v.global_position, -2.0 if v.player_controlled else -10.0, 0.0)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _rider:
		_carry(delta)
	elif _return > 0.0:
		_return = maxf(_return - delta, 0.0)
		_s = _return / return_time
		_place_chair(_s)


func _carry(delta: float) -> void:
	var v := _rider
	if not is_instance_valid(v):
		_rider = null
		return
	var target := to_global(_point(_s))
	# Respawned (or otherwise yanked away) mid-ride: let go, no boost.
	if v.global_position.distance_to(target) > 4.0:
		_release(false)
		return
	_s = minf(_s + speed * v.speed_mult * delta / length, 1.0)
	target = to_global(_point(_s))
	var ahead := to_global(_point(minf(_s + 0.02, 1.0))) - to_global(_point(maxf(_s - 0.02, 0.0)))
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
	_place_chair(_s)
	if _s >= 1.0:
		_release(true)


func _release(boost: bool) -> void:
	var v := _rider
	_rider = null
	_return = return_time
	if not is_instance_valid(v):
		return
	v.on_lift = false
	v.locked = false
	v.gravity_scale = _gravity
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

	# The seat: a footplate under the racer and a chair back on the rail side.
	_chair = Node3D.new()
	_chair.name = "Chair"
	root.add_child(_chair)
	_box(_chair, Vector3(1.3, 0.06, 1.4), Vector3(wall_side * 0.15, -0.02, 0), beige)
	_box(_chair, Vector3(0.12, 0.8, 1.0), Vector3(wall_side * 0.85, 0.45, 0), beige)
	_box(_chair, Vector3(0.5, 0.08, 0.12), Vector3(wall_side * 0.55, 0.7, -0.45), beige)
	_box(_chair, Vector3(0.5, 0.08, 0.12), Vector3(wall_side * 0.55, 0.7, 0.45), beige)
	_box(_chair, Vector3(0.25, 0.3, 0.3), Vector3(wall_side * RAIL_OUT, RAIL_UP, 0), metal)
	_place_chair(0.0)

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
	var sub := _label(board, "SAFE RIDE + FULL NITRO", Vector3(0, 1.85, 0), 56, Color(0.6, 1.0, 0.6))
	sub.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y


func _place_chair(s: float) -> void:
	if _chair:
		_chair.position = _point(s)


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
	l.pixel_size = 0.008
	l.modulate = color
	l.outline_size = 18
	l.outline_modulate = Color(0.08, 0.06, 0.04)
	l.position = pos
	parent.add_child(l)
	return l
