class_name NurseDoor
extends Node3D
## A staff door that fades in (flush on a wall, or freestanding out in the
## open), swings open so a nurse can walk through, then closes and fades away.
## The door faces +Z: that's the side people come out of.

const W := 1.1
const H := 2.2
const FADE := 0.25
const SWING := 0.3

## How open it is, 0..1 (animated by open()/close()).
var openness := 0.0
var _mats: Array[StandardMaterial3D] = []
var _alpha := 0.0
var _hinge: Node3D
var _tween: Tween


## Make a door at `xform` (origin on the floor, +Z facing out) under `parent`.
static func spawn(parent: Node, xform: Transform3D) -> NurseDoor:
	var d := NurseDoor.new()
	parent.add_child(d)
	d.global_transform = xform
	return d


## Where to put a door near `from`: flush on the closest wall to the left or
## right of `facing` (within `reach`), else freestanding `fallback_dist` off
## to one side. The door faces back toward `from`.
static func place_near(world: World3D, from: Vector3, facing: Vector3, reach := 8.0, fallback_dist := 2.5) -> Transform3D:
	facing.y = 0.0
	if facing.length() < 0.01:
		facing = Vector3.BACK
	var side := facing.normalized().cross(Vector3.UP)
	var best: Dictionary = {}
	var best_d := INF
	var space := world.direct_space_state
	var eye := from + Vector3.UP * 1.0
	for dir in [side, -side]:
		var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * reach, GameManager.LAYER_WORLD)
		var hit := space.intersect_ray(q)
		if hit and absf(hit.normal.y) < 0.3:
			var d: float = eye.distance_to(hit.position)
			if d < best_d:
				best_d = d
				best = hit
	if not best.is_empty():
		var n: Vector3 = best.normal
		n.y = 0.0
		n = n.normalized()
		var at: Vector3 = best.position + n * 0.04
		at.y = from.y
		return Transform3D(Basis.looking_at(n, Vector3.UP, true), at)
	var out := side * (1.0 if randf() < 0.5 else -1.0)
	var at2 := from + out * fallback_dist
	return Transform3D(Basis.looking_at(-out, Vector3.UP, true), at2)


func _ready() -> void:
	_build()
	_set_alpha(0.0)
	Sfx.play("box_pop", global_position, -10.0, 0.1)
	var tw := create_tween()
	tw.tween_method(_set_alpha, 0.0, 1.0, FADE)


## Open the door (after it has faded in). Returns seconds until it's open.
func open() -> float:
	var wait := maxf(FADE - _alpha * FADE, 0.0)
	_swing(1.0, wait)
	Sfx.play("swing", global_position, -8.0, 0.1)
	return wait + SWING


## Close, then fade away and free itself.
func close_and_vanish() -> void:
	_swing(0.0, 0.0)
	var tw := create_tween()
	tw.tween_interval(SWING + 0.15)
	tw.tween_method(_set_alpha, 1.0, 0.0, FADE)
	tw.tween_callback(queue_free)


## Point just outside the doorway, `dist` metres out.
func front(dist := 1.0) -> Vector3:
	return global_position + global_basis.z * dist


func _swing(to: float, delay: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if delay > 0.0:
		_tween.tween_interval(delay)
	_tween.tween_property(self, "openness", to, SWING).set_trans(Tween.TRANS_SINE)


func _process(_delta: float) -> void:
	if _hinge:
		_hinge.rotation.y = -openness * 1.7


func _set_alpha(a: float) -> void:
	_alpha = a
	for m in _mats:
		m.albedo_color.a = a
		m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if a >= 0.999 else BaseMaterial3D.TRANSPARENCY_ALPHA


func _build() -> void:
	var frame := _mat(Color(0.95, 0.95, 0.92))
	var panel := _mat(Color(0.55, 0.75, 0.78))
	var dark := _mat(Color(0.03, 0.03, 0.04))
	var glass := _mat(Color(0.75, 0.88, 0.95))
	var red := _mat(Color(0.85, 0.12, 0.12))
	var metal := _mat(Color(0.7, 0.7, 0.72))
	# Dark doorway behind the door (what you see once it opens).
	_box(Vector3(W, H, 0.04), Vector3(0, H * 0.5, -0.03), dark)
	# Frame.
	_box(Vector3(0.12, H + 0.12, 0.16), Vector3(-W * 0.5 - 0.06, (H + 0.12) * 0.5, 0), frame)
	_box(Vector3(0.12, H + 0.12, 0.16), Vector3(W * 0.5 + 0.06, (H + 0.12) * 0.5, 0), frame)
	_box(Vector3(W + 0.24, 0.12, 0.16), Vector3(0, H + 0.06, 0), frame)
	# Red cross sign over the door.
	_box(Vector3(0.3, 0.08, 0.03), Vector3(0, H + 0.32, 0.03), red)
	_box(Vector3(0.08, 0.3, 0.03), Vector3(0, H + 0.32, 0.03), red)
	# The door itself, hinged on its left edge (seen from the front), opening
	# outwards.
	_hinge = Node3D.new()
	_hinge.position = Vector3(-W * 0.5, 0, 0.02)
	add_child(_hinge)
	_box(Vector3(W - 0.02, H - 0.02, 0.06), Vector3(W * 0.5, H * 0.5, 0), panel, _hinge)
	_box(Vector3(0.3, 0.45, 0.07), Vector3(W * 0.5, H * 0.68, 0), glass, _hinge)
	_box(Vector3(0.14, 0.04, 0.06), Vector3(W - 0.14, H * 0.46, 0.05), metal, _hinge)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	_mats.append(m)
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node = self) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
