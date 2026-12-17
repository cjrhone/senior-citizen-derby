extends Camera3D
## TV-style director for the title screen. Cuts between chase, frontal,
## side-on, wheel-level, orbiting, trackside, tower, drone and wide shots,
## swapping racers as it goes. A wipeout or a lost limb gets an instant
## slow-mo close-up.

signal shot_changed(vehicle: DerbyVehicle, shot: String)

## Seconds a shot lasts (picked at random between the two).
@export var shot_min := 3.0
@export var shot_max := 5.5
## How often each kind of shot is picked, relative to the others.
@export var shot_weights := {
	"chase": 3.0, "front": 3.0, "side": 2.0, "wheel": 1.5, "orbit": 1.5,
	"trackside": 3.0, "tower": 1.5, "drone": 1.5, "wide": 2.0,
}
## Slow-motion for wipeout close-ups (1 = off).
@export var incident_slowmo := 0.35
@export var incident_seconds := 2.4
## How far below centre the subject sits (share of the field of view).
@export var headroom := 0.2
## Park limits the camera stays inside (the picket fence).
@export var bounds := Vector2(53.0, 33.0)

const WORLD_MASK := 1

var racers: Array[DerbyVehicle] = []
var target: DerbyVehicle
var shot := ""

var _shot_start := 0
var _shot_end := 0
var _side := 1.0
var _angle := 0.0
var _anchor := Vector3.ZERO
var _fwd := Vector3.FORWARD
var _base_fov := 60.0
var _want_fov := 60.0
var _noise_t := 0.0
var _last_incident := -100000
var _incident_limb: Node3D


func _ready() -> void:
	top_level = true
	current = true
	_setup.call_deferred()


func _setup() -> void:
	for n in get_tree().get_nodes_in_group("racers"):
		var v := n as DerbyVehicle
		if v == null:
			continue
		racers.append(v)
		v.rider_ejected.connect(func(_reason): _incident(v))
		v.limb_lost.connect(func(limb): _incident(v, v.rider.get_limb_node(limb) if v.rider else null))
	if not racers.is_empty():
		target = racers[0]
		_start_shot("wide", target)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var now := Time.get_ticks_msec()
	if now >= _shot_end or _shot_went_stale():
		_cut()
	var fwd := _flat(target.global_basis.z)
	if fwd.length_squared() > 0.01:
		_fwd = _fwd.slerp(fwd.normalized(), 1.0 - exp(-4.0 * delta)).normalized()
	_angle += delta * 0.7
	var want := _camera_position()
	var follow := 1.0 if shot in ["trackside", "tower", "wide"] else 1.0 - exp(-8.0 * delta)
	global_position = global_position.lerp(want, follow)
	_aim()
	fov = lerpf(fov, _want_fov, 1.0 - exp(-3.0 * delta))
	# A touch of hand-held wobble.
	_noise_t += delta
	rotate_object_local(Vector3.RIGHT, sin(_noise_t * 1.7) * 0.004)
	rotate_object_local(Vector3.UP, sin(_noise_t * 1.1 + 2.0) * 0.005)


## Cut to a new shot of (usually) a different racer.
func _cut() -> void:
	Engine.time_scale = 1.0
	var candidates: Array[DerbyVehicle] = []
	for v in racers:
		if v != target and v.has_rider():
			candidates.append(v)
	var who: DerbyVehicle = candidates.pick_random() if not candidates.is_empty() else target
	for attempt in 8:
		var kind := _pick_shot()
		if _start_shot(kind, who):
			return
	_start_shot("drone", who)


func _pick_shot() -> String:
	var total := 0.0
	for k in shot_weights:
		if k != shot:
			total += shot_weights[k]
	var roll := randf() * total
	for k in shot_weights:
		if k == shot:
			continue
		roll -= shot_weights[k]
		if roll <= 0.0:
			return k
	return "chase"


## Returns false if the racer can't be seen from where the shot would start.
func _start_shot(kind: String, who: DerbyVehicle, seconds := -1.0) -> bool:
	var old := [shot, target, _side, _anchor, _fwd]
	shot = kind
	target = who
	var fwd := _flat(who.global_basis.z)
	_fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	_side = [-1.0, 1.0].pick_random()
	_angle = randf() * TAU
	var ok := false
	for attempt in 2:
		_place_anchor()
		if _can_see(_camera_position()):
			ok = true
			break
		_side = -_side
	if not ok and kind != "incident" and kind != "drone":
		shot = old[0]
		target = old[1]
		_side = old[2]
		_anchor = old[3]
		_fwd = old[4]
		return false
	if seconds < 0.0:
		seconds = randf_range(shot_min, shot_max)
	_shot_start = Time.get_ticks_msec()
	_shot_end = _shot_start + int(seconds * 1000.0)
	global_position = _camera_position()
	_want_fov = _shot_fov()
	fov = _want_fov
	_aim()
	reset_physics_interpolation()
	shot_changed.emit(target, shot)
	return true


## Fixed cameras: decide where the tripod goes.
func _place_anchor() -> void:
	var p := target.global_position
	var side := _fwd.cross(Vector3.UP) * _side
	match shot:
		"trackside":
			# Ahead of the racer at the side of the road; they drive past it.
			_anchor = p + _fwd * randf_range(14.0, 20.0) + side * randf_range(4.0, 7.0)
			_anchor.y = randf_range(0.8, 2.6)
		"tower":
			# On a pole in the middle of the island.
			_anchor = Vector3(clampf(p.x * 0.4, -25.0, 25.0), 9.0, clampf(p.z * 0.2, -8.0, 8.0))
		"wide":
			# High in the corner of the park nearest the action.
			var c := _pack_centre()
			_anchor = Vector3(signf(c.x + 0.01) * (bounds.x - 3.0), 13.0, signf(c.z + 0.01) * (bounds.y - 3.0))
		_:
			return
	_anchor.x = clampf(_anchor.x, -bounds.x, bounds.x)
	_anchor.z = clampf(_anchor.z, -bounds.y, bounds.y)
	# Standing on the island? Lift the tripod onto it.
	if shot == "trackside" and absf(_anchor.x) < 36.0 and absf(_anchor.z) < 16.0:
		_anchor.y += 1.6


func _camera_position() -> Vector3:
	var p := _subject()
	var side := _fwd.cross(Vector3.UP) * _side
	var pos := p
	match shot:
		"chase":
			pos = p - _fwd * 4.6 + side * 0.9 + Vector3.UP * 1.3
		"front":
			pos = p + _fwd * 4.6 + side * 1.3 + Vector3.UP * 0.5
		"side":
			pos = p + side * 4.8 + _fwd * 1.2 + Vector3.UP * 0.4
		"wheel":
			pos = p + side * 1.9 + _fwd * 2.6 - Vector3.UP * 0.55
		"orbit":
			pos = p + Vector3(cos(_angle), 0.0, sin(_angle)) * 5.5 + Vector3.UP * 1.6
		"incident":
			pos = p + Vector3(cos(_angle * 0.6), 0.0, sin(_angle * 0.6)) * 4.2 + Vector3.UP * 1.2
		"drone":
			pos = p - _fwd * 4.0 + Vector3.UP * 13.0
		_:
			return _anchor
	pos.x = clampf(pos.x, -bounds.x, bounds.x)
	pos.z = clampf(pos.z, -bounds.y, bounds.y)
	pos.y = maxf(pos.y, 0.35)
	return pos


func _shot_fov() -> float:
	match shot:
		"front": return 55.0
		"wheel": return 78.0
		"side": return 58.0
		"incident": return 50.0
		"drone": return 60.0
		"wide": return 55.0
		"trackside", "tower":
			# Long lens: zoom to keep the racer about the same size.
			var dist := maxf(global_position.distance_to(_subject()), 1.0)
			return clampf(rad_to_deg(2.0 * atan(3.2 / dist)), 14.0, 62.0)
	return _base_fov


func _aim() -> void:
	var look := _subject()
	if shot == "wide":
		look = _pack_centre() + Vector3.UP
	elif shot == "wheel":
		look += Vector3.UP * 0.2
	if shot in ["trackside", "tower"]:
		_want_fov = _shot_fov()
	# Aim a little high so the racers sit in the lower half of the frame,
	# clear of the title.
	look.y += global_position.distance_to(look) * tan(deg_to_rad(fov * headroom))
	if global_position.distance_squared_to(look) > 0.05:
		look_at(look, Vector3.UP)


## The point the shot is about: the racer's chest, or their ragdoll once
## they've come off.
func _subject() -> Vector3:
	if shot == "incident" and is_instance_valid(_incident_limb):
		return _incident_limb.global_position
	if target.rider and not target.rider.is_seated():
		var body := target.rider.get_focus_body()
		if is_instance_valid(body):
			return body.global_position + Vector3.UP * 0.3
	return target.global_position + Vector3.UP * 0.9


func _pack_centre() -> Vector3:
	var sum := Vector3.ZERO
	for v in racers:
		sum += v.global_position
	return sum / maxf(racers.size(), 1.0)


func _can_see(from: Vector3) -> bool:
	var to := _subject()
	var q := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## A fixed camera whose racer has gone out of sight, or a racer who has
## been lying on the floor too long.
func _shot_went_stale() -> bool:
	var age := Time.get_ticks_msec() - _shot_start
	if age < 1200:
		return false
	match shot:
		"trackside":
			var d := global_position.distance_to(_subject())
			return d > 34.0 or not _can_see(global_position)
		"tower":
			return not _can_see(global_position)
		"incident", "wide":
			return false
	return not target.has_rider() and age > 2000


## Somebody wiped out or lost a limb: cut straight to them in slow-mo.
func _incident(v: DerbyVehicle, limb: Node3D = null) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_incident < 6000 or racers.is_empty():
		return
	_last_incident = now
	_incident_limb = limb
	if not _start_shot("incident", v, incident_seconds):
		return
	if incident_slowmo < 1.0:
		Engine.time_scale = incident_slowmo
		get_tree().create_timer(incident_seconds * 0.6, true, false, true).timeout.connect(
			func(): Engine.time_scale = 1.0)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
