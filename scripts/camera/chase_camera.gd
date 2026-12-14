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
var _action_node: Node3D
var _action_end := 0
var _action_start := 0
var _action_side := 1.0


func _ready() -> void:
	top_level = true
	_base_fov = fov
	_base_shake = shake_strength
	_apply_settings()
	GameManager.settings_changed.connect(_apply_settings)
	if vehicle:
		vehicle.respawned.connect(_snap)
		vehicle.damaged.connect(func(amount): add_trauma(amount / 40.0))
		vehicle.rider_ejected.connect(func(_r): add_trauma(0.8))
		_snap.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_toggle"):
		_view = (_view + 1) % views.size()


func _physics_process(delta: float) -> void:
	if vehicle == null:
		return
	if in_action_shot():
		_update_action_shot()
		return
	var back := -vehicle.global_basis.z
	back.y = 0.0
	if back.length_squared() > 0.01:
		_back = _back.slerp(back.normalized(), 1.0 - exp(-turn_speed * delta)).normalized()
	var target := _target_position()
	var t := 1.0 - exp(-follow_speed * delta)
	global_position = global_position.lerp(target, t)
	var focus := _focus_point()
	if global_position.distance_squared_to(focus) > 0.01:
		look_at(focus, Vector3.UP)
	# Nitro: widen the view. Hits: shake.
	var want_fov := _base_fov + (nitro_fov_kick if vehicle.nitro_active else 0.0)
	fov = lerpf(fov, want_fov, 1.0 - exp(-5.0 * delta))
	_trauma = maxf(_trauma - shake_decay * delta, 0.0)
	if vehicle.nitro_active:
		_trauma = maxf(_trauma, 0.15)
	if _trauma > 0.0:
		_noise_t += delta * 40.0
		var amt := _trauma * _trauma * shake_strength
		global_position += global_basis * Vector3(sin(_noise_t * 1.3) * amt, sin(_noise_t * 1.7 + 1.0) * amt, 0.0)
		rotate_object_local(Vector3.FORWARD, sin(_noise_t * 0.9) * amt * 0.15)


## Quick orbiting close-up of something (a flying limb). Real-time seconds,
## so it isn't stretched out by slow-mo.
func action_shot(node: Node3D, seconds: float) -> void:
	_action_node = node
	_action_start = Time.get_ticks_msec()
	_action_end = _action_start + int(seconds * 1000.0)
	# Start on the side the camera is already on, so the cut isn't jarring.
	var to_cam := global_position - node.global_position
	_action_side = 1.0 if vehicle.global_basis.x.dot(to_cam) >= 0.0 else -1.0
	add_trauma(0.5)


func in_action_shot() -> bool:
	return is_instance_valid(_action_node) and Time.get_ticks_msec() < _action_end


func _update_action_shot() -> void:
	var t := float(Time.get_ticks_msec() - _action_start) / float(_action_end - _action_start)
	var focus := _action_node.global_position
	var side := vehicle.global_basis.x * _action_side
	var fwd := vehicle.global_basis.z
	# Swing from the side round toward the front, closing in a little.
	var ang := lerpf(-0.4, 0.9, t)
	var dir := (side * cos(ang) + fwd * sin(ang)).normalized()
	var dist := lerpf(3.0, 2.2, t)
	global_position = focus + dir * dist + Vector3.UP * lerpf(1.0, 0.6, t)
	look_at(focus, Vector3.UP)
	fov = lerpf(fov, _base_fov - 10.0, 0.2)
	if t > 0.97:
		reset_physics_interpolation()


## Pause-menu camera options: distance, height, field of view, shake.
func _apply_settings() -> void:
	_base_fov = float(GameManager.setting("cam_fov"))
	fov = _base_fov
	shake_strength = _base_shake * float(GameManager.setting("cam_shake"))


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _snap() -> void:
	var back := -vehicle.global_basis.z
	back.y = 0.0
	if back.length_squared() > 0.01:
		_back = back.normalized()
	global_position = _target_position()
	look_at(_focus_point(), Vector3.UP)
	reset_physics_interpolation()


func _focus_node() -> Node3D:
	if vehicle.rider and not vehicle.rider.is_seated():
		return vehicle.rider.get_focus_body()
	return vehicle


func _focus_point() -> Vector3:
	return _focus_node().global_position + Vector3.UP * look_height


func _target_position() -> Vector3:
	var focus := _focus_node()
	if focus == vehicle:
		var v := views[_view]
		var dist := v.x * float(GameManager.setting("cam_distance"))
		var up := v.y * float(GameManager.setting("cam_height"))
		return focus.global_position + _back * dist + Vector3.UP * up
	# Ragdoll view: keep our current side, just stay at a fixed range.
	var away := global_position - focus.global_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.BACK
	return focus.global_position + away.normalized() * ragdoll_distance * float(GameManager.setting("cam_distance")) \
			+ Vector3.UP * ragdoll_height * float(GameManager.setting("cam_height"))
