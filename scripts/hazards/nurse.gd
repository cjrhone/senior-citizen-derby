class_name HallNurse
extends CharacterBody3D
## A Sunny Acres nurse. Stands at her post in the hallway; when a racer
## comes close she runs at them, grabs the back of their ride and digs her
## heels in, dragging them back down the hall ("Back to bed, you!").
## Mash A / D to shake her off: she goes flat on the floor, lies there
## seeing stars, and is back at her post 15 s later.
## Low-poly on purpose: built from 6-sided primitives at load time.

enum State { IDLE, CHASE, GRAB, RETURN, FALLEN, ESCORT, DOOR_OUT, DOOR_IN, AWAY }

@export var nurse_name := "Nurse Ratchet"
@export var scrubs_color := Color(0.42, 0.72, 0.78)
@export var skin_color := Color(0.93, 0.76, 0.62)
@export var hair_color := Color(0.35, 0.22, 0.12)
## Racers this close get chased.
@export var notice_range := 6.5
## She won't chase further than this from her post.
@export var leash := 20.0
## Faster than a Slow Race racer (~2 m/s), so she catches you.
@export var run_speed := 4.2
## How fast she hauls the racer backwards while holding on (m/s).
@export var drag_speed := 1.6
## World direction "backwards" is (the hallway runs along +Z). Zero = behind
## whatever way the racer is facing.
@export var drag_dir := Vector3(0, 0, -1)
## A/D flips needed to shake her off.
@export var wiggles_needed := 8
## She gives up (and walks back to her post) after this long.
@export var max_hold := 7.0
## Seconds after being knocked down before she is back at her post.
@export var respawn_time := 15.0
## Seconds she lies there seeing stars before getting up and leaving.
@export var down_time := 4.0
## Seconds before she'll go after the same racer again after giving up.
@export var target_cooldown := 6.0

## Respawn escort: seconds she pushes (and the racer is immune), push speed.
const ESCORT_TIME := 3.0
const ESCORT_SPEED := 3.2
const GRAVITY := 20.0
const GRAB_TEXT := "NURSE! SHAKE HER OFF!"

var state := State.IDLE
var home := Vector3.ZERO
var _home_yaw := 0.0
var _target: DerbyVehicle
var _hold_t := 0.0
var _wiggle_start := 0
var _ai_escape_at := 0.0
var _down_t := 0.0
var _cooldowns := {} # vehicle instance id -> seconds left
var _extent_cache := {} # vehicle instance id -> AABB (vehicle-local)
var _anim_t := 0.0
var _jitter := 0.0
## Spawned by escort(): pushes a respawned racer along, then walks off.
var escort := false
# Walking through a staff door (see NurseDoor).
const DOOR_WALK := 1.8
var _door: NurseDoor
var _door_wait := 0.0
var _door_phase := 0
var _door_dest := Vector3.ZERO
var _door_t := 0.0
var _after := State.IDLE

var _body: Node3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _stars: Node3D
var _shape: CollisionShape3D


## A nurse appears behind a freshly respawned racer and gives them a push:
## they're immune for ESCORT_TIME seconds, then she lets go and wanders off.
static func escort_racer(v: DerbyVehicle) -> void:
	if not is_instance_valid(v) or not v.is_inside_tree():
		return
	for old in v.get_tree().get_nodes_in_group("escort_nurses"):
		if old._target == v:
			old.queue_free() # one escort per racer
	var n := HallNurse.new()
	n.escort = true
	n._target = v
	var cols := [Color(0.42, 0.72, 0.78), Color(0.92, 0.6, 0.72), Color(0.66, 0.58, 0.85), Color(0.5, 0.78, 0.55)]
	n.scrubs_color = cols.pick_random()
	n.hair_color = [Color(0.35, 0.22, 0.12), Color(0.85, 0.75, 0.45), Color(0.6, 0.6, 0.6), Color(0.15, 0.1, 0.08)].pick_random()
	v.get_parent().add_child(n)
	v.immune_time = ESCORT_TIME
	# A door appears in the nearest wall (or beside the racer, out of the
	# camera's way) and she steps out of it, then hurries over to push.
	var back := n._back_dir(v)
	var at := n._grab_point(v) + back * 0.8
	at.y = v.global_position.y - 0.6
	var xf := NurseDoor.place_near(v.get_world_3d(), at, -back, 7.0, 2.6)
	n._come_out(xf, State.ESCORT, xf.origin + xf.basis.z * 0.9)


func _ready() -> void:
	if escort:
		_ready_escort()
		return
	add_to_group("nurses")
	add_to_group("road_hazards")
	home = global_position
	_home_yaw = rotation.y
	collision_layer = 0
	collision_mask = GameManager.LAYER_WORLD
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.7
	_shape.shape = cap
	_shape.position.y = 0.85
	add_child(_shape)
	_build_nurse()


func _physics_process(delta: float) -> void:
	for id in _cooldowns.keys():
		_cooldowns[id] -= delta
		if _cooldowns[id] <= 0.0:
			_cooldowns.erase(id)
	match state:
		State.IDLE:
			_idle(delta)
		State.CHASE:
			_chase(delta)
		State.GRAB:
			_grab(delta)
			return # position comes straight from the racer
		State.RETURN:
			_move_toward(home, run_speed * 0.45, delta)
			if _flat(global_position).distance_to(_flat(home)) < 0.4:
				state = State.IDLE
		State.FALLEN:
			_fallen(delta)
		State.ESCORT:
			_escort(delta)
			return
		State.DOOR_OUT:
			_door_out(delta)
			return
		State.DOOR_IN:
			_door_in(delta)
			return
		State.AWAY:
			_down_t -= delta
			if _down_t <= 0.0:
				_respawn()
			return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()


func _process(delta: float) -> void:
	_animate(delta)


func _exit_tree() -> void:
	if is_instance_valid(_door) and not _door.is_queued_for_deletion():
		_door.close_and_vanish()


# --- States -------------------------------------------------------------------

func _idle(delta: float) -> void:
	velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-8.0 * delta))
	velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-8.0 * delta))
	rotation.y = lerp_angle(rotation.y, _home_yaw, 1.0 - exp(-3.0 * delta))
	var v := _find_target()
	if v:
		_start_chase(v)


func _chase(delta: float) -> void:
	if not _valid(_target) or _flat(global_position).distance_to(_flat(home)) > leash \
			or _target.bite_escape >= 0.0:
		_give_up(false)
		return
	var grab_at := _grab_point(_target)
	_move_toward(grab_at, run_speed, delta)
	if _flat(global_position).distance_to(_flat(grab_at)) < 0.55:
		_start_grab()


func _grab(delta: float) -> void:
	if not _valid(_target):
		_give_up(false)
		return
	_hold_t += delta
	_jitter += delta * 24.0
	var back := _back_dir(_target)
	# Hang on to the back of the ride, heels dug in.
	var at := _grab_point(_target)
	at.y = home.y
	global_position = global_position.lerp(at, 0.5)
	var face := _target.global_position - global_position
	face.y = 0.0
	if face.length() > 0.05:
		look_at(global_position + face, Vector3.UP, true)
	# Haul the racer backwards: steer their flat velocity to drag_speed back.
	var vel := _target.linear_velocity
	vel.y = 0.0
	var want := back * drag_speed
	_target.apply_central_force((want - vel) * _target.mass * 5.0)
	# Shake-off check (A/D mashing, same as the dog).
	var progress := clampf(float(_target.wiggle_count - _wiggle_start) / float(wiggles_needed), 0.0, 1.0)
	if not _target.player_controlled:
		progress = clampf(_hold_t / _ai_escape_at, 0.0, 1.0)
	_target.bite_escape = progress
	if progress >= 1.0:
		_shaken_off()
	elif _hold_t >= max_hold:
		_bark(_target, ["Fine, go break a hip then!", "I'm on my break anyway."].pick_random())
		_give_up(true)


func _fallen(delta: float) -> void:
	if is_on_floor():
		velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-4.0 * delta))
		velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-4.0 * delta))
	_down_t -= delta
	if respawn_time - _down_t >= down_time:
		# Up she gets, and off through the nearest staff door.
		_body.rotation = Vector3.ZERO
		_body.position = Vector3.ZERO
		var fwd := global_basis.z
		var xf := NurseDoor.place_near(get_world_3d(), global_position, fwd)
		_go_into(xf, State.AWAY)


func _ready_escort() -> void:
	add_to_group("escort_nurses")
	collision_layer = 0
	collision_mask = GameManager.LAYER_WORLD
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.7
	_shape.shape = cap
	_shape.position.y = 0.85
	add_child(_shape)
	_build_nurse()
	drag_dir = Vector3.ZERO # "behind" = behind the racer


func _escort(delta: float) -> void:
	_hold_t += delta
	if not _valid(_target) or _hold_t >= ESCORT_TIME:
		_start_leave()
		return
	_target.immune_time = maxf(_target.immune_time, ESCORT_TIME - _hold_t)
	# Behind the racer (and behind Fred if he's on foot), hands on the ride.
	var back := _back_dir(_target)
	var at := _grab_point(_target) + back * (0.0 if _target.riding else 0.7)
	at.y = global_position.y
	# Hurry to her spot, then stay with the ride.
	global_position = global_position.move_toward(at, maxf(6.0, _target.linear_velocity.length() * 1.5) * delta)
	var face := _target.global_position - global_position
	face.y = 0.0
	if face.length() > 0.05:
		look_at(global_position + face, Vector3.UP, true)
	velocity = -back * _target.linear_velocity.length()
	if _target.locked:
		return
	# Push them along up to ESCORT_SPEED, never slowing them down.
	var fwd := -back
	var along := _target.linear_velocity.dot(fwd)
	if along < ESCORT_SPEED:
		_target.apply_central_force(fwd * (ESCORT_SPEED - along) * 4.0 * _target.mass)


func _start_leave() -> void:
	if _valid(_target) and _target.player_controlled:
		_bark(_target, ["Off you go, dear!", "Try not to break anything.", "Drink some water!"].pick_random())
	var fwd := -_back_dir(_target) if _valid(_target) else global_basis.z
	_target = null
	var xf := NurseDoor.place_near(get_world_3d(), global_position, fwd)
	_go_into(xf, State.AWAY)


# --- Doors --------------------------------------------------------------------

## Appear behind a door at `xf` (+Z out), wait for it to open, walk out to
## `dest`, then carry on as `after`.
func _come_out(xf: Transform3D, after: State, dest: Vector3) -> void:
	_door = NurseDoor.spawn(get_parent(), xf)
	global_position = xf.origin - xf.basis.z * 0.2
	_face(xf.basis.z)
	visible = false
	velocity = Vector3.ZERO
	_door_wait = _door.open()
	_door_dest = dest
	_door_dest.y = xf.origin.y
	_door_t = 0.0
	_after = after
	state = State.DOOR_OUT


## Have a door appear at `xf`, walk to it and through it, then go `after`
## (AWAY: hidden until respawn; escorts just leave).
func _go_into(xf: Transform3D, after: State) -> void:
	_door = NurseDoor.spawn(get_parent(), xf)
	_door_wait = _door.open()
	_door_phase = 0
	_door_dest = _door.front(0.9)
	_door_dest.y = global_position.y
	_door_t = 0.0
	_after = after
	state = State.DOOR_IN


func _door_out(delta: float) -> void:
	_door_wait -= delta
	_hold_t += delta # an escort's 3 s start when the racer respawns
	if _door_wait > 0.0:
		return
	visible = true
	_door_t += delta
	if _walk_to(_door_dest, delta) or _door_t > 3.0:
		if is_instance_valid(_door):
			_door.close_and_vanish()
		_door = null
		velocity = Vector3.ZERO
		state = _after
		if state == State.IDLE:
			rotation = Vector3(0, _home_yaw, 0)


func _door_in(delta: float) -> void:
	_door_wait -= delta
	_door_t += delta
	if _door_phase == 0:
		if _walk_to(_door_dest, delta) or _door_t > 6.0:
			if _door_wait <= 0.0:
				_door_phase = 1
				_door_dest = _door.global_position - _door.global_basis.z * 0.3
				_door_dest.y = global_position.y
		return
	if _walk_to(_door_dest, delta) or _door_t > 9.0:
		visible = false
		velocity = Vector3.ZERO
		if is_instance_valid(_door):
			_door.close_and_vanish()
		_door = null
		if escort:
			queue_free()
			return
		state = _after


## Walk straight at `to` (no physics: doors are in walls). True on arrival.
func _walk_to(to: Vector3, delta: float) -> bool:
	var d := to - global_position
	d.y = 0.0
	if d.length() < 0.05:
		velocity = Vector3.ZERO
		return true
	var step := minf(DOOR_WALK * delta, d.length())
	global_position += d.normalized() * step
	velocity = d.normalized() * DOOR_WALK
	_face(d)
	return false


func _face(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() > 0.01:
		look_at(global_position + dir, Vector3.UP, true)


# --- Transitions --------------------------------------------------------------

func _start_chase(v: DerbyVehicle) -> void:
	_target = v
	state = State.CHASE
	Sfx.play("swing", global_position, 0.0, 0.15)
	_bark(v, ["Where do you think YOU'RE going?", "It's past your bedtime!", "NURSE COMING THROUGH!"].pick_random())


func _start_grab() -> void:
	var drv := _target.rider as FredDriver
	if drv and drv.absorb_hit():
		# Painkillers: she bounces right off.
		_bark(_target, "Bounced the nurse!")
		_fall(_back_dir(_target))
		return
	state = State.GRAB
	_hold_t = 0.0
	_jitter = 0.0
	_wiggle_start = _target.wiggle_count
	_ai_escape_at = randf_range(1.6, 4.0)
	_target.bite_escape = 0.0
	_target.set_meta("grab_text", GRAB_TEXT)
	velocity = Vector3.ZERO
	Sfx.play("punch", global_position, -2.0, 0.1)
	_bark(_target, "GOTCHA! Back to bed!")


func _release_target() -> void:
	if _valid(_target):
		if state == State.GRAB:
			_target.bite_escape = -1.0
		if _target.has_meta("grab_text"):
			_target.remove_meta("grab_text")


func _shaken_off() -> void:
	var back := _back_dir(_target)
	_release_target()
	_bark(_target, ["Shook off the nurse!", "Not today, Nurse!", "I'll take my pills LATER!"].pick_random())
	_fall(back)


func _give_up(cooldown: bool) -> void:
	_release_target()
	if cooldown and _valid(_target):
		_cooldowns[_target.get_instance_id()] = target_cooldown
	_target = null
	state = State.RETURN


## Shaken off (or bounced): sprawl on the floor, back at the post 15 s later.
func _fall(back: Vector3) -> void:
	_release_target()
	_target = null
	state = State.FALLEN
	_down_t = respawn_time
	velocity = back * 3.5 + Vector3.UP * 3.0
	Sfx.play("crash", global_position, -4.0, 0.15)


func _respawn() -> void:
	velocity = Vector3.ZERO
	_body.rotation = Vector3.ZERO
	_body.position = Vector3.ZERO
	# Back out of a staff door in the wall behind her post.
	var out := Basis(Vector3.UP, _home_yaw).z
	var xf := NurseDoor.place_near(get_world_3d(), home, out)
	var q := PhysicsRayQueryParameters3D.create(home + Vector3.UP, home + Vector3.UP - out * 4.0, GameManager.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		var at: Vector3 = hit.position + out * 0.04
		at.y = home.y
		xf = Transform3D(Basis.looking_at(out, Vector3.UP, true), at)
	_come_out(xf, State.IDLE, home)


# --- Helpers ------------------------------------------------------------------

func _find_target() -> DerbyVehicle:
	var best: DerbyVehicle
	var best_d := notice_range
	for n in get_tree().get_nodes_in_group("racers"):
		var dv := n as DerbyVehicle
		if not _valid(dv) or dv.locked or dv.finished or dv.bite_escape >= 0.0 or dv.immune_time > 0.0:
			continue
		if _cooldowns.has(dv.get_instance_id()) or _claimed(dv):
			continue
		if _flat(dv.global_position).distance_to(_flat(home)) > leash:
			continue
		var d := _flat(dv.global_position).distance_to(_flat(global_position))
		if d < best_d:
			best = dv
			best_d = d
	return best


## Another nurse is already after this racer.
func _claimed(dv: DerbyVehicle) -> bool:
	for n in get_tree().get_nodes_in_group("nurses"):
		if n != self and n._target == dv:
			return true
	return false


func _valid(dv: DerbyVehicle) -> bool:
	return is_instance_valid(dv) and dv.has_rider()


func _back_dir(dv: DerbyVehicle) -> Vector3:
	var d := drag_dir
	if d.length() < 0.01:
		d = -dv.global_basis.z
	d.y = 0.0
	return d.normalized()


## The spot just behind the racer's ride (in the drag direction), where she
## grabs on. Uses the ride's mesh bounds so stretchers and carts both work.
func _grab_point(dv: DerbyVehicle) -> Vector3:
	var back := _back_dir(dv)
	var box := _local_extent(dv)
	var local_dir := dv.global_basis.inverse() * back
	var half := box.size * 0.5
	var c := box.get_center()
	var reach := c.dot(local_dir) + absf(local_dir.x) * half.x + absf(local_dir.y) * half.y + absf(local_dir.z) * half.z
	return dv.global_position + back * (reach + 0.3)


func _local_extent(dv: DerbyVehicle) -> AABB:
	var id := dv.get_instance_id()
	if _extent_cache.has(id):
		return _extent_cache[id]
	var box := AABB(Vector3(-0.4, 0, -0.5), Vector3(0.8, 1.0, 1.0))
	var first := true
	var inv := dv.global_transform.affine_inverse()
	var stack: Array[Node] = [dv]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == dv.rider:
			continue
		var mi := n as MeshInstance3D
		if mi and mi.mesh and mi.is_visible_in_tree():
			var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
			if first:
				box = b
				first = false
			else:
				box = box.merge(b)
		stack.append_array(n.get_children())
	# Clamp silly sizes (stray particles, decals).
	box.size = box.size.min(Vector3(2.5, 2.5, 3.0))
	_extent_cache[id] = box
	return box


func _move_toward(at: Vector3, speed: float, delta: float) -> void:
	var to := at - global_position
	to.y = 0.0
	var v := Vector3.ZERO
	if to.length() > 0.15:
		v = to.normalized() * speed
		var look := global_position + to
		look_at(Vector3(look.x, global_position.y, look.z), Vector3.UP, true)
	velocity.x = lerpf(velocity.x, v.x, 1.0 - exp(-8.0 * delta))
	velocity.z = lerpf(velocity.z, v.z, 1.0 - exp(-8.0 * delta))


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _bark(v: DerbyVehicle, text: String) -> void:
	var rm := get_tree().get_first_node_in_group("race_manager")
	if rm and v == rm.player:
		rm.message.emit(text)


# --- Look ---------------------------------------------------------------------

func _build_nurse() -> void:
	var scrubs := _mat(scrubs_color, 0.9)
	var skin := _mat(skin_color, 0.7)
	var hair := _mat(hair_color, 0.9)
	var white := _mat(Color(0.96, 0.96, 0.96), 0.6)
	var red := _mat(Color(0.85, 0.1, 0.12), 0.6)
	var black := _mat(Color(0.05, 0.05, 0.05), 0.3)
	var yellow := _mat(Color(1.0, 0.85, 0.2), 0.4)
	yellow.emission_enabled = true
	yellow.emission = Color(1.0, 0.8, 0.2)

	# The model faces +Z; _body pivots at her feet so she can topple over.
	_body = Node3D.new()
	add_child(_body)
	# Legs (pivot at the hip).
	for sx in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(0.1 * sx, 0.92, 0)
		_body.add_child(hip)
		hip.add_child(_part(_cylinder(0.075, 0.06, 0.86, scrubs), Vector3(0, -0.43, 0)))
		hip.add_child(_part(_box(Vector3(0.13, 0.08, 0.24), white), Vector3(0, -0.88, 0.04)))
		_legs.append(hip)
	# Torso: scrub top flaring at the hips, a pocket, a name badge.
	_body.add_child(_part(_cylinder(0.2, 0.23, 0.62, scrubs), Vector3(0, 1.22, 0)))
	_body.add_child(_part(_box(Vector3(0.1, 0.08, 0.02), white), Vector3(0.09, 1.38, 0.2)))
	_body.add_child(_part(_box(Vector3(0.1, 0.1, 0.02), scrubs.duplicate()), Vector3(-0.1, 1.1, 0.22)))
	# Neck and head.
	_body.add_child(_part(_cylinder(0.06, 0.06, 0.1, skin), Vector3(0, 1.57, 0)))
	var head := Node3D.new()
	head.position = Vector3(0, 1.72, 0)
	_body.add_child(head)
	head.add_child(_part(_sphere(0.14, skin), Vector3.ZERO))
	head.add_child(_part(_sphere(0.145, hair), Vector3(0, 0.04, -0.04)))
	head.add_child(_part(_sphere(0.08, hair), Vector3(0, 0.0, -0.17))) # bun
	for sx in [-1.0, 1.0]:
		head.add_child(_part(_sphere(0.022, black), Vector3(0.05 * sx, 0.01, 0.125)))
	head.add_child(_part(_box(Vector3(0.08, 0.018, 0.02), red), Vector3(0, -0.07, 0.12))) # stern mouth
	# Nurse's cap with a red cross.
	var cap := Node3D.new()
	cap.position = Vector3(0, 0.15, 0.02)
	cap.rotation.x = -0.25
	head.add_child(cap)
	cap.add_child(_part(_box(Vector3(0.22, 0.08, 0.12), white), Vector3.ZERO))
	cap.add_child(_part(_box(Vector3(0.06, 0.018, 0.005), red), Vector3(0, 0.0, 0.062)))
	cap.add_child(_part(_box(Vector3(0.018, 0.06, 0.005), red), Vector3(0, 0.0, 0.062)))
	# Arms (pivot at the shoulder).
	for sx in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.position = Vector3(0.25 * sx, 1.48, 0)
		_body.add_child(sh)
		sh.add_child(_part(_cylinder(0.06, 0.06, 0.24, scrubs), Vector3(0, -0.1, 0)))
		sh.add_child(_part(_cylinder(0.045, 0.04, 0.36, skin), Vector3(0, -0.38, 0)))
		sh.add_child(_part(_sphere(0.05, skin), Vector3(0, -0.58, 0)))
		_arms.append(sh)
	# Dizzy stars for when she's on the floor.
	_stars = Node3D.new()
	_stars.position = Vector3(0, 0.35, 0)
	_stars.visible = false
	add_child(_stars)
	for i in 3:
		var a := TAU * i / 3.0
		_stars.add_child(_part(_sphere(0.05, yellow), Vector3(cos(a) * 0.25, 0, sin(a) * 0.25)))


func _animate(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	_anim_t += delta * (3.0 + speed * 2.6)
	_stars.visible = state == State.FALLEN
	match state:
		State.ESCORT:
			# Leaning into the push, arms out, legs pumping.
			var run := clampf(speed / ESCORT_SPEED, 0.3, 1.0)
			_body.rotation.x = lerpf(_body.rotation.x, 0.35, 0.2)
			_body.rotation.z = 0.0
			_body.position.y = absf(sin(_anim_t)) * 0.05 * run
			for i in _arms.size():
				_arms[i].rotation = Vector3(-1.45, 0, 0)
			for i in _legs.size():
				var ph := _anim_t + (PI if i == 0 else 0.0)
				_legs[i].rotation = Vector3(sin(ph) * 0.8 * run, 0, 0)
		State.GRAB:
			# Leaning back, arms out, legs braced and scrabbling.
			_body.rotation.x = lerpf(_body.rotation.x, -0.38 + sin(_jitter) * 0.04, 0.3)
			_body.rotation.z = sin(_jitter * 0.7) * 0.06
			for i in _arms.size():
				_arms[i].rotation = Vector3(-1.35 + sin(_jitter + i) * 0.08, 0, 0.0)
			_legs[0].rotation = Vector3(-0.45 + sin(_jitter) * 0.15, 0, 0)
			_legs[1].rotation = Vector3(0.25 - sin(_jitter) * 0.15, 0, 0)
		State.FALLEN:
			# Flat on her back, limbs splayed.
			_body.rotation.x = lerpf(_body.rotation.x, -PI * 0.5, 0.18)
			_body.rotation.z = lerpf(_body.rotation.z, 0.0, 0.2)
			_body.position.y = lerpf(_body.position.y, 0.14, 0.2)
			for i in _arms.size():
				var sx := -1.0 if i == 0 else 1.0
				_arms[i].rotation = _arms[i].rotation.lerp(Vector3(-0.3, 0, -1.3 * sx), 0.2)
			for i in _legs.size():
				var sx := -1.0 if i == 0 else 1.0
				_legs[i].rotation = _legs[i].rotation.lerp(Vector3(0, 0, -0.25 * sx), 0.2)
			_stars.rotation.y += delta * 4.0
			# Stars sit over her head, which is behind her feet now.
			_stars.position = Vector3(0, 0.4, -1.7)
		_:
			var run := clampf(speed / run_speed, 0.0, 1.0)
			_body.rotation.x = lerpf(_body.rotation.x, 0.18 * run, 0.2)
			_body.rotation.z = lerpf(_body.rotation.z, 0.0, 0.2)
			_body.position.y = absf(sin(_anim_t)) * 0.06 * run
			for i in _legs.size():
				var ph := _anim_t + (PI if i == 0 else 0.0)
				_legs[i].rotation = Vector3(sin(ph) * 0.8 * run, 0, 0)
			for i in _arms.size():
				var sx := -1.0 if i == 0 else 1.0
				if state == State.CHASE:
					# Arms out in front, grabby.
					_arms[i].rotation = Vector3(-1.25 + sin(_anim_t * 2.0 + i) * 0.15, 0, 0)
				else:
					var ph := _anim_t + (0.0 if i == 0 else PI)
					_arms[i].rotation = Vector3(sin(ph) * 0.6 * run, 0, 0.08 * sx)


func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _part(mesh: Mesh, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	return mi


func _box(size: Vector3, mat: Material) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	m.material = mat
	return m


func _sphere(r: float, mat: Material) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 6
	m.rings = 3
	m.material = mat
	return m


func _cylinder(top: float, bottom: float, h: float, mat: Material) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 6
	m.rings = 1
	m.material = mat
	return m
