class_name ChaseCamera
extends Camera3D
## Follows the vehicle from behind. Switches to the rider's ragdoll while
## they are flying through the air. Press camera_toggle to cycle views.

@export var vehicle: DerbyVehicle
## Each entry: x = distance behind, y = height above the target.
@export var views: Array[Vector2] = [Vector2(4.8, 2.4), Vector2(8.0, 4.0), Vector2(3.2, 1.8)]
@export var follow_speed := 6.0
## How fast the camera swings around behind the cart (per second). Lower
## keeps it calm when the cart spins.
@export var turn_speed := 3.0
@export var look_height := 1.0
@export var ragdoll_distance := 6.0
@export var ragdoll_height := 3.0

@export_group("Oomph")
## Extra field of view while boosting.
@export var nitro_fov_kick := 16.0
@export var shake_strength := 0.35
@export var shake_decay := 1.8

var _view := 0
var _base_fov := 70.0
var _base_shake := 0.35
var _trauma := 0.0
var _noise_t := 0.0
var _back := Vector3.BACK
var _chase_position: Vector3
var _chase_fov := 70.0
var _lead := Vector3.ZERO
var _lift := 0.0
var _bank := 0.0
var _action_node: Node3D
var _shot_ride: DerbyVehicle
var _action_length := 0.0
var _elapsed := 0.0
var _action_side := 1.0
var _shot_back := Vector3.BACK
var _shot_focus := Vector3.ZERO
var _ragdoll_back := Vector3.BACK
var _room: Node3D
var _volume: AABB
var _visibility := preload("res://scripts/camera/racer_visibility.gd").new()


func confine_to(room: Node3D, volume: AABB) -> void:
	_room = room
	_volume = volume


func _inside(eye: Vector3) -> Vector3:
	if _room == null:
		return eye
	var local := _room.to_local(eye)
	return _room.to_global(local.clamp(_volume.position, _volume.end))


## If backing up pins the camera to a wall, slide it along that wall
## to keep the driver in frame. Prefer the current side
## near a perpendicular heading so small steering corrections don't flip it.
func _chase_goal(subject: Node3D, snap := false) -> Vector3:
	var want := _target_position(subject)
	if _room == null:
		return want
	var p := _room.to_local(subject.global_position)
	var raw := _room.to_local(want)
	var eye := raw.clamp(_volume.position, _volume.end)
	var reach := minf(2.65, (raw - p).slide(Vector3.UP).length())
	if (eye - p).slide(Vector3.UP).length() < reach - 0.001:
		var wall := Vector3.AXIS_X if absf(raw.x - eye.x) > absf(raw.z - eye.z) else Vector3.AXIS_Z
		var along := Vector3.AXIS_Z if wall == Vector3.AXIS_X else Vector3.AXIS_X
		var slide := sqrt(maxf(0.0, reach * reach - pow(eye[wall] - p[wall], 2)))
		var side := eye[along] - p[along]
		if absf(side) < 0.4:
			side = -1.0 if snap else _room.to_local(_chase_position)[along] - p[along]
		var shift := slide if side > 0.0 else -slide
		if p[along] + shift < _volume.position[along] or p[along] + shift > _volume.end[along]:
			shift = -shift
		eye[along] = p[along] + shift
	return _room.to_global(eye.clamp(_volume.position, _volume.end))


func _ready() -> void:
	top_level = true
	_base_shake = shake_strength
	_apply_settings()
	GameManager.settings_changed.connect(_apply_settings)
	if vehicle:
		vehicle.respawned.connect(_snap)
		vehicle.damaged.connect(func(amount): add_trauma(amount / 40.0))
		vehicle.rider_ejected.connect(func(_r):
			_ragdoll_back = _back
			add_trauma(0.8))
		_snap()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_toggle"):
		if in_action_shot():
			_action_length = 0.0
			var race := get_tree().get_first_node_in_group("race_manager") as RaceManager
			if race:
				race.end_slowmo()
			reset_physics_interpolation()
		else:
			_view = (_view + 1) % views.size()


func _physics_process(delta: float) -> void:
	if vehicle == null:
		return
	var real_dt := delta / maxf(Engine.time_scale, 0.01)
	# Keep a clean chase rig moving underneath the cutaway. Camera noise and
	# the close-up should never feed back into the next frame's steering view.
	var back := -vehicle.global_basis.z
	back.y = 0.0
	if back.length_squared() > 0.01:
		var yaw := _back.signed_angle_to(back, Vector3.UP)
		_back = _back.rotated(Vector3.UP, yaw * (1.0 - exp(-turn_speed * delta))).normalized()
	var speed := clampf(vehicle.forward_speed() / 9.0, 0.0, 1.0)
	var steer := vehicle.steering / maxf(vehicle.max_steer_angle, 0.01)
	var focus_node := _focus_node()
	var seated := focus_node == vehicle
	var ahead := -_back * speed * 1.35 + vehicle.global_basis.x * steer * speed * 0.55
	_lead = _lead.lerp(ahead if seated else Vector3.ZERO, 1.0 - exp(-5.2 * delta))
	var tilt := steer * speed * (0.053 if vehicle.drifting else 0.018) if seated else 0.0
	_bank = lerpf(_bank, tilt * float(GameManager.setting("cam_shake")), 1.0 - exp(-6.0 * delta))
	var focus := focus_node.global_position + Vector3.UP * (look_height if seated else 0.3) + _lead
	var goal := _chase_goal(focus_node)
	_chase_position = _chase_position.lerp(goal, 1.0 - exp(-follow_speed * delta))
	# When reversing the view in a corner, arc over the seat during the
	# crossover, even if the player has chosen the lowest camera setting.
	if seated and _room:
		var gap := (_chase_position - vehicle.global_position).slide(Vector3.UP).length()
		var overhead := maxf(_chase_position.y, vehicle.global_position.y + 3.0)
		_chase_position.y = lerpf(overhead, _chase_position.y, smoothstep(0.3, 1.7, gap))
	var want_fov := _base_fov + speed * 3.0 + (nitro_fov_kick if vehicle.nitro_active else 0.0)
	_chase_fov = lerpf(_chase_fov, want_fov, 1.0 - exp(-5.0 * delta))
	var eye := _chase_position
	if seated:
		eye = _over_crest(eye, delta)
	fov = _chase_fov
	var blend := 0.0
	if in_action_shot():
		_elapsed += real_dt
		var t := clampf(_elapsed / _action_length, 0.0, 1.0)
		blend = smoothstep(0.0, 0.17, t) * (1.0 - smoothstep(0.66, 1.0, t))
		# Track the actual detached bone. Keep the initial horizon even when
		# the vehicle tumbles and move around the side the limb came off.
		_shot_focus = _shot_focus.lerp(_action_node.global_position, 1.0 - exp(-35.0 * real_dt))
		var arc := _shot_back.rotated(Vector3.UP, _action_side * lerpf(1.44, 2.67, t))
		var offset := arc * lerpf(2.75, 1.82, t) + Vector3.UP * lerpf(1.35, 0.62, t)
		focus = focus.lerp(_shot_focus, blend)
		eye = eye.lerp(_shot_focus + offset, blend)
		fov = lerpf(_chase_fov, clampf(_base_fov - 16.0, 43.0, 65.0), blend)
	# A ray alone can miss the room if the tracked ragdoll went through a
	# wall, or if the shot started in the ceiling on the very first frame.
	global_position = _inside(_clear_view(focus, _inside(eye)))
	var aim := focus - global_position
	if aim.length_squared() > 0.001 and absf(aim.normalized().y) < 0.999:
		look_at(focus, Vector3.UP)
	rotate_object_local(Vector3.FORWARD, _bank * (1.0 - blend))
	_trauma = maxf(_trauma - shake_decay * real_dt, 0.0)
	if vehicle.nitro_active:
		_trauma = maxf(_trauma, 0.15)
	if _trauma > 0.0:
		_noise_t += real_dt * 40.0
		var amt := _trauma * _trauma * shake_strength * (1.0 - blend)
		var shake := Vector3(sin(_noise_t * 1.3) * amt, sin(_noise_t * 1.7 + 1.0) * amt, 0.0)
		global_position = _inside(global_position + global_basis * shake)
		rotate_object_local(Vector3.FORWARD, sin(_noise_t * 0.9) * amt * 0.15)
	var subject := _shot_ride if blend > 0.5 else vehicle
	var center := _shot_focus if blend > 0.5 else focus_node.global_position + Vector3.UP * (1.0 if seated else 0.15)
	_visibility.update(get_tree().get_nodes_in_group("racers"), subject, global_position, center, real_dt)


func _exit_tree() -> void:
	_visibility.reset()


## The look-ahead point can clear a ramp while the rider is hidden behind it.
## Test the footwell too. Gain height only as needed, then settle smoothly.
func _over_crest(eye: Vector3, dt: float) -> Vector3:
	var foot := vehicle.global_position + Vector3.UP * 0.35
	var ray := PhysicsRayQueryParameters3D.create(foot, eye, GameManager.LAYER_WORLD)
	var world := get_world_3d().direct_space_state
	var needed := 0.0
	if not world.intersect_ray(ray).is_empty():
		var low := 0.0
		needed = 3.6
		for i in 6:
			var height := (low + needed) * 0.5
			ray.to = _inside(eye + Vector3.UP * height)
			if world.intersect_ray(ray).is_empty():
				needed = height
			else:
				low = height
	# Absorb tiny height changes from the suspension and the ray search.
	var rate := 22.0 if needed > _lift else 8.0
	_lift = maxf(needed - 0.4, lerpf(_lift, needed, 1.0 - exp(-rate * dt)))
	return _inside(eye + Vector3.UP * _lift)


func _clear_view(focus: Vector3, eye: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(focus, eye, GameManager.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return eye
	var contact: Vector3 = hit.position
	return contact.move_toward(focus, 0.22)


func action_shot(node: Node3D, seconds: float, source: DerbyVehicle = null) -> void:
	if source == null:
		source = vehicle
	_action_node = node
	_shot_ride = source
	_shot_focus = node.global_position
	_shot_back = -source.global_basis.z.slide(Vector3.UP).normalized()
	if _shot_back.is_zero_approx():
		_shot_back = _back
	var outward := _shot_focus - source.global_position
	if node is PhysicalBone3D:
		outward += (node.linear_velocity - source.linear_velocity) * 0.15
	_action_side = signf(Vector3.UP.cross(_shot_back).dot(outward))
	if is_zero_approx(_action_side):
		_action_side = 1.0
	if _room:
		# Film from the roomier side when the incident is against a wall.
		var offset := _shot_back.rotated(Vector3.UP, _action_side * PI * 0.5) * 2.7
		if _inside(_shot_focus + offset).distance_to(_shot_focus) < 1.8:
			_action_side *= -1.0
	_action_length = seconds
	_elapsed = 0.0
	add_trauma(0.38)


func in_action_shot() -> bool:
	return _elapsed < _action_length and not vehicle.finished and is_instance_valid(_action_node) and _action_node.is_inside_tree()


## Pause-menu camera options: distance, height, field of view, shake.
func _apply_settings() -> void:
	_base_fov = float(GameManager.setting("cam_fov"))
	fov = _base_fov
	shake_strength = _base_shake * float(GameManager.setting("cam_shake"))


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _snap() -> void:
	_action_length = 0.0
	_trauma = 0.0
	_lift = 0.0
	_lead = Vector3.ZERO
	_bank = 0.0
	_chase_fov = _base_fov
	var back := -vehicle.global_basis.z
	back.y = 0.0
	if back.length_squared() > 0.01:
		_back = back.normalized()
	_chase_position = _chase_goal(vehicle, true)
	global_position = _chase_position
	look_at(vehicle.global_position + Vector3.UP * look_height, Vector3.UP)
	reset_physics_interpolation()


func _focus_node() -> Node3D:
	if vehicle.rider and not vehicle.rider.is_seated():
		var body := vehicle.rider.get_focus_body()
		if is_instance_valid(body):
			return body
	return vehicle


func _target_position(focus: Node3D) -> Vector3:
	if focus == vehicle:
		var v := views[_view]
		var dist := v.x * float(GameManager.setting("cam_distance"))
		var up := v.y * float(GameManager.setting("cam_height"))
		return focus.global_position + _back * dist + Vector3.UP * up
	# Ragdoll view: keep our current side, just stay at a fixed range.
	return focus.global_position + _ragdoll_back * ragdoll_distance * float(GameManager.setting("cam_distance")) \
			+ Vector3.UP * ragdoll_height * float(GameManager.setting("cam_height"))
