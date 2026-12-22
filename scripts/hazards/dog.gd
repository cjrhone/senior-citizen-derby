class_name ParkDog
extends CharacterBody3D
## The park's resident dog. Wanders near its spot, chases any racer who
## comes close, and clamps onto an arm or leg. Shake it off (mash A/D, or
## hit nitro) before the timer runs out, or it rips that limb off and runs
## away with it.

enum State { WANDER, CHASE, BITE, CARRY, RETURN }

@export var dog_name := "Rex"
@export var fur_color := Color(0.72, 0.5, 0.28)
## Ears and paws.
@export var patch_color := Color(0.25, 0.16, 0.1)
@export var wander_radius := 9.0
## Racers this close to the dog get chased.
@export var notice_range := 11.0
## The dog won't chase further than this from home.
@export var leash := 30.0
@export var walk_speed := 2.2
## Faster than a pushing granny (6.6 m/s), slower than nitro.
@export var run_speed := 8.0
## Seconds the racer has to shake the dog off.
@export var bite_time := 2.6
## A/D flips needed to shake it off.
@export var wiggles_needed := 9
## How hard it yanks back on the limb while biting.
@export var tug := 0.12
## Seconds before it will go after the same racer again.
@export var target_cooldown := 7.0
## AI racers' chance of shaking the dog off.
@export_range(0.0, 1.0) var ai_escape_chance := 0.5

const GRAVITY := 20.0
const BITE_BONES := ["LeftFoot", "RightFoot", "LeftLeg", "RightLeg", "LeftForeArm", "RightForeArm", "LeftUpLeg", "RightUpLeg", "LeftArm", "RightArm"]

var state := State.WANDER
var home := Vector3.ZERO
var _goal := Vector3.ZERO
var _goal_timer := 0.0
var _target: DerbyVehicle
var _driver: FredDriver
var _bone := ""
var _bite_t := 0.0
var _wiggle_start := 0
var _ai_escapes := false
var _carry: PhysicalBone3D
var _carry_t := 0.0
var _cooldowns := {} # vehicle instance id -> seconds left
var _anim_t := 0.0
var _shake := 0.0

var _body: Node3D
var _head: Node3D
var _tail: Node3D
var _legs: Array[Node3D] = []
var _mouth: Marker3D


func _ready() -> void:
	add_to_group("road_hazards")
	home = global_position
	home.y = 0.0
	collision_layer = 0
	collision_mask = GameManager.LAYER_WORLD
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 0.8
	shape.shape = cap
	shape.position.y = 0.45
	add_child(shape)
	_build_dog()
	_pick_goal()


func _physics_process(delta: float) -> void:
	for id in _cooldowns.keys():
		_cooldowns[id] -= delta
		if _cooldowns[id] <= 0.0:
			_cooldowns.erase(id)
	match state:
		State.WANDER:
			_wander(delta)
		State.CHASE:
			_chase(delta)
		State.BITE:
			_bite(delta)
			return # position is set straight from the limb
		State.CARRY:
			_carry_limb(delta)
		State.RETURN:
			_move_toward(home, run_speed * 0.6, delta)
			if _flat(global_position).distance_to(home) < 2.0:
				state = State.WANDER
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()


func _process(delta: float) -> void:
	_animate(delta)


# --- States -------------------------------------------------------------------

func _wander(delta: float) -> void:
	_goal_timer -= delta
	if _goal_timer <= 0.0 or _flat(global_position).distance_to(_goal) < 0.6:
		_pick_goal()
	_move_toward(_goal, walk_speed, delta)
	var v := _find_target()
	if v:
		_start_chase(v)


func _chase(delta: float) -> void:
	if not is_instance_valid(_target) or not _target.has_rider() or _flat(global_position).distance_to(home) > leash:
		state = State.RETURN
		return
	_driver = _target.rider as FredDriver
	if _driver == null:
		state = State.RETURN
		return
	# Run at the racer's nearest bite-able limb.
	var bone := _nearest_bone()
	if bone == "":
		state = State.RETURN
		return
	var at: Vector3 = _driver.bones[bone].global_position
	_move_toward(at, run_speed, delta)
	if _mouth.global_position.distance_to(at) < 0.75:
		_start_bite(bone)


func _bite(delta: float) -> void:
	if not is_instance_valid(_target) or not _target.has_rider() or _driver._loose.has(_bone):
		_end_bite(false)
		return
	_bite_t += delta
	var pb: PhysicalBone3D = _driver.bones[_bone]
	# Hang off the limb, body trailing behind the cart.
	var back := -_target.linear_velocity
	back.y = 0.0
	if back.length() < 0.5:
		back = -_target.global_basis.z
	back = back.normalized()
	var mouth_off := _mouth.global_position - global_position
	var want := pb.global_position - mouth_off
	want.y = maxf(pb.global_position.y - 0.45, 0.0)
	global_position = global_position.lerp(want, 0.6)
	var face := pb.global_position - global_position
	face.y = 0.0
	if face.length() > 0.05:
		look_at(global_position + face, Vector3.UP, true)
	_shake += delta * 30.0
	# Yank the limb back and slow the cart a little.
	pb.linear_velocity = pb.linear_velocity.lerp(pb.linear_velocity + back * 3.0 + Vector3(sin(_shake), 0, cos(_shake * 0.7)) * 1.5, tug)
	_target.apply_central_force(-_target.linear_velocity * _target.mass * 0.6)
	# Escape check.
	var wiggles := _target.wiggle_count - _wiggle_start
	var progress := clampf(float(wiggles) / float(wiggles_needed), 0.0, 1.0)
	if not _target.player_controlled:
		progress = clampf(_bite_t / bite_time * (1.25 if _ai_escapes else 0.8), 0.0, 1.0)
	_target.bite_escape = progress
	if _target.nitro_active or progress >= 1.0:
		_end_bite(true)
	elif _bite_t >= bite_time:
		_rip_off()


func _carry_limb(delta: float) -> void:
	_carry_t -= delta
	# Run away from the racers with the prize.
	var away := global_position - (_target.global_position if is_instance_valid(_target) else home)
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3.FORWARD
	var dest := global_position + away.normalized() * 5.0
	if _flat(dest).distance_to(home) > leash:
		dest = home
	_move_toward(dest, run_speed * 0.75, delta)
	if is_instance_valid(_carry) and _driver and _driver._loose.has(_carry.name):
		var to := _mouth.global_position - _carry.global_position
		_carry.linear_velocity = (to / delta * 0.4).limit_length(14.0) + velocity
	else:
		_carry = null # Fred respawned and got it back
	if _carry_t <= 0.0 or _carry == null:
		_carry = null
		state = State.RETURN


# --- Transitions --------------------------------------------------------------

func _start_chase(v: DerbyVehicle) -> void:
	_target = v
	_driver = v.rider as FredDriver
	state = State.CHASE
	Sfx.play("dog_bark", global_position, 2.0, 0.15)
	_bark(v, ["Woof!", "Here, doggy...", "BAD DOG!"].pick_random())


func _start_bite(bone: String) -> void:
	state = State.BITE
	_bone = bone
	_bite_t = 0.0
	_wiggle_start = _target.wiggle_count
	_ai_escapes = randf() < ai_escape_chance
	_target.bite_escape = 0.0
	velocity = Vector3.ZERO
	Sfx.play("dog_growl", global_position, 0.0)
	_bark(_target, "SHAKE IT OFF! Mash A / D!")


func _end_bite(escaped: bool) -> void:
	if is_instance_valid(_target):
		_target.bite_escape = -1.0
		_cooldowns[_target.get_instance_id()] = target_cooldown
		if escaped:
			Sfx.play("dog_yelp", global_position, 0.0, 0.12)
			_bark(_target, ["Shook him off!", "Get off me, mutt!", "Not today, Fido!"].pick_random())
	# Flung off: tumble backwards, then head home.
	var back := -_target.global_basis.z if is_instance_valid(_target) else Vector3.BACK
	velocity = back * 6.0 + Vector3.UP * 4.0
	state = State.RETURN


func _rip_off() -> void:
	if _driver.absorb_hit():
		_end_bite(true) # Painkillers soak it up: the dog gives up
		return
	_target.bite_escape = -1.0
	_cooldowns[_target.get_instance_id()] = target_cooldown
	_bark(_target, ["Bad dog! BAD DOG!", "He's got the leg!", "Fetch!"].pick_random())
	_driver.sever(_bone)
	_carry = _driver.bones[_bone]
	_carry_t = 6.0
	state = State.CARRY


# --- Helpers ------------------------------------------------------------------

func _find_target() -> DerbyVehicle:
	var best: DerbyVehicle
	var best_d := notice_range
	for v in get_tree().get_nodes_in_group("racers"):
		var dv := v as DerbyVehicle
		if dv == null or not dv.has_rider() or dv.locked or dv.on_lift or dv.immune_time > 0.0 or dv.finished or _cooldowns.has(dv.get_instance_id()):
			continue
		if not dv.rider is FredDriver:
			continue
		if _flat(dv.global_position).distance_to(home) > leash:
			continue
		var d := _flat(dv.global_position).distance_to(_flat(global_position))
		if d < best_d:
			best = dv
			best_d = d
	return best


func _nearest_bone() -> String:
	var best := ""
	var best_d := INF
	for b in BITE_BONES:
		if _driver._loose.has(b) or not _driver.bones.has(b):
			continue
		var d: float = _driver.bones[b].global_position.distance_to(_mouth.global_position)
		# Dogs go for ankles.
		if b.ends_with("Foot") or (b.ends_with("Leg") and not b.ends_with("UpLeg")):
			d -= 0.3
		if d < best_d:
			best = b
			best_d = d
	return best


func _move_toward(at: Vector3, speed: float, delta: float) -> void:
	var to := at - global_position
	to.y = 0.0
	var v := Vector3.ZERO
	if to.length() > 0.2:
		v = to.normalized() * speed
		var look := global_position + to
		look_at(Vector3(look.x, global_position.y, look.z), Vector3.UP, true)
	velocity.x = lerpf(velocity.x, v.x, 1.0 - exp(-8.0 * delta))
	velocity.z = lerpf(velocity.z, v.z, 1.0 - exp(-8.0 * delta))


func _pick_goal() -> void:
	var a := randf() * TAU
	_goal = home + Vector3(cos(a), 0, sin(a)) * randf_range(1.0, wander_radius)
	_goal_timer = randf_range(2.0, 5.0)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _bark(v: DerbyVehicle, text: String) -> void:
	var rm := get_tree().get_first_node_in_group("race_manager")
	if rm and v == rm.player:
		rm.message.emit(text)


# --- Look ---------------------------------------------------------------------

func _build_dog() -> void:
	var fur := StandardMaterial3D.new()
	fur.albedo_color = fur_color
	fur.roughness = 0.95
	var dark := StandardMaterial3D.new()
	dark.albedo_color = patch_color
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.05, 0.05)
	black.roughness = 0.3
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.85, 0.1, 0.1)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.95, 0.95)

	_body = Node3D.new()
	add_child(_body)
	# Torso along +Z (the dog faces +Z).
	var torso := _part(_capsule(0.22, 0.9, fur), Vector3(0, 0.55, 0), Vector3(PI * 0.5, 0, 0))
	_body.add_child(torso)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.78, 0.45)
	_body.add_child(_head)
	_head.add_child(_part(_box(Vector3(0.3, 0.28, 0.32), fur), Vector3.ZERO))
	_head.add_child(_part(_box(Vector3(0.18, 0.14, 0.2), fur), Vector3(0, -0.05, 0.22)))
	_head.add_child(_part(_sphere(0.045, black), Vector3(0, -0.01, 0.33)))
	for sx in [-1.0, 1.0]:
		_head.add_child(_part(_sphere(0.035, white), Vector3(0.08 * sx, 0.06, 0.15)))
		_head.add_child(_part(_sphere(0.02, black), Vector3(0.08 * sx, 0.06, 0.175)))
		_head.add_child(_part(_box(Vector3(0.08, 0.2, 0.04), dark), Vector3(0.14 * sx, 0.12, -0.05), Vector3(0, 0, 0.5 * sx)))
	# Teeth, for menace.
	for i in 4:
		_head.add_child(_part(_box(Vector3(0.025, 0.04, 0.02), white), Vector3(-0.05 + i * 0.033, -0.13, 0.3)))
	_mouth = Marker3D.new()
	_mouth.position = Vector3(0, -0.08, 0.36)
	_head.add_child(_mouth)
	# Collar.
	_body.add_child(_part(_cylinder(0.16, 0.06, red), Vector3(0, 0.7, 0.32), Vector3(PI * 0.35, 0, 0)))
	# Legs (pivot at the hip so they can swing).
	for p in [Vector3(-0.13, 0.45, 0.3), Vector3(0.13, 0.45, 0.3), Vector3(-0.13, 0.45, -0.3), Vector3(0.13, 0.45, -0.3)]:
		var hip := Node3D.new()
		hip.position = p
		_body.add_child(hip)
		hip.add_child(_part(_cylinder(0.055, 0.45, fur), Vector3(0, -0.22, 0)))
		hip.add_child(_part(_sphere(0.07, dark), Vector3(0, -0.44, 0.03)))
		_legs.append(hip)
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.68, -0.42)
	_body.add_child(_tail)
	_tail.add_child(_part(_cylinder(0.035, 0.35, fur), Vector3(0, 0.15, -0.05), Vector3(-0.5, 0, 0)))


func _animate(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	var rate := 4.0 + speed * 2.2
	_anim_t += delta * rate
	var swing := clampf(speed / run_speed, 0.0, 1.0) * 0.9
	for i in _legs.size():
		var phase := _anim_t + (PI if i % 2 == 0 else 0.0) + (0.0 if i < 2 else PI * 0.5)
		_legs[i].rotation.x = sin(phase) * swing
	_tail.rotation.y = sin(_anim_t * 2.5) * (0.9 if state != State.BITE else 0.3)
	if state == State.BITE:
		# Thrash the head.
		_head.rotation = Vector3(sin(_shake * 0.9) * 0.2, sin(_shake) * 0.5, sin(_shake * 1.3) * 0.25)
	else:
		_head.rotation = _head.rotation.lerp(Vector3.ZERO, 0.2)
	_body.position.y = absf(sin(_anim_t)) * 0.05 * clampf(speed / 3.0, 0.0, 1.0)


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
	m.material = mat
	return m


func _capsule(r: float, h: float, mat: Material) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.material = mat
	return m


func _cylinder(r: float, h: float, mat: Material) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.material = mat
	return m
