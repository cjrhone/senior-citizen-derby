extends DerbyVehicle
## Walker Wilma's zimmer frame. She actually walks it: the frame only moves
## in shuffle-step bursts (a lunge forward on every step, a near stall in
## between), and instead of punching she hoists the whole walker up over
## her head and slams it down on whoever is in front of her.
##
## The frame's meshes live under Visuals/Frame, whose origin sits on the
## handgrips, so lifting it pivots about her hands.

## Steps per second at full throttle.
@export var step_rate := 1.7
## Forward kick (m/s) on every step.
@export var step_kick := 1.15
## How much push is left between steps (0 = dead stop).
@export_range(0.0, 1.0) var between_steps := 0.12

@export_group("Walker Slam")
## Reach of the slam (m from the grips), scaled by her Reach stat.
@export var slam_range := 2.0
## Only hits racers within this angle of straight ahead (degrees).
@export var slam_arc := 75.0
@export var slam_time := 0.6
## Damage multiplier over her punch damage.
@export var slam_damage_mult := 1.5

## 0..1 through the current step (read by the frame animation).
var step_phase := 0.0
var _steps := 0.0
var _frame: Node3D
var _frame_rest := Transform3D.IDENTITY
var _slam_t := -1.0
var _slam_hit := false
var _slam_target: FredDriver
var _slam_cd := 1.5
var _lift := 0.0


func _ready() -> void:
	super()
	_frame = get_node_or_null("Visuals/Frame")
	if _frame:
		_frame_rest = _frame.transform


func _drive(delta: float) -> void:
	super(delta)
	if engine_force <= 0.0:
		step_phase = move_toward(step_phase, 0.0, delta * 2.0)
		return
	# Faster shuffling with the throttle down and with nitro ("power walk").
	var rate := step_rate * (0.6 + 0.4 * input_throttle) * (1.8 if nitro_active else 1.0)
	var mobility := _mobility()
	var before := floorf(_steps)
	_steps += delta * rate * maxf(mobility, 0.4)
	step_phase = fmod(_steps, 1.0)
	# Push hard through the step, then almost nothing while the frame is
	# picked up and put down again.
	var pulse := between_steps + (1.0 - between_steps) * 1.9 * pow(sin(step_phase * PI), 2.0)
	engine_force *= pulse
	if floorf(_steps) != before:
		apply_central_impulse(global_basis.z * step_kick * mobility * mass * (1.3 if nitro_active else 1.0))
		Sfx.play("item_tick", global_position, -14.0 if not player_controlled else -8.0, 0.2)



## How well she can move herself along (lost legs slow the shuffle).
func _mobility() -> float:
	return rider.get_mobility() if rider else 1.0


func _physics_process(delta: float) -> void:
	super(delta)
	_update_slam(delta)
	_animate_frame(delta)


func _update_slam(delta: float) -> void:
	var d := rider as FredDriver
	if d == null or not has_rider():
		_slam_t = -1.0
		return
	if _slam_t >= 0.0:
		var was := _slam_t
		# Prune Juice: everything a bit quicker.
		var prune: bool = d.get("prune_time") != null and d.prune_time > 0.0
		_slam_t += delta / (maxf(d.strike_time * 2.0, slam_time) * (0.7 if prune else 1.0))
		# The hit lands as the frame comes crashing down.
		if was < 0.8 and _slam_t >= 0.8 and not _slam_hit:
			_land_slam(d)
		if _slam_t >= 1.0:
			_slam_t = -1.0
			var prune_cd: bool = d.get("prune_time") != null and d.prune_time > 0.0
			_slam_cd = d.attack_cooldown * randf_range(1.0, 1.6) * (0.5 if prune_cd else 1.0)
		return
	_slam_cd -= delta
	if _slam_cd > 0.0 or locked or finished or d._stagger > 0.5:
		return
	var target := _find_target(d, 1.0)
	if target == null:
		return
	_slam_target = target
	_slam_t = 0.0
	_slam_hit = false
	Sfx.play("swing", global_position, -2.0, 0.1)


func _reach(d: FredDriver) -> float:
	return slam_range * (d.attack_range / 1.8) + (0.6 if d.chainsaw_time > 0.0 else 0.0)


func _grip_pos() -> Vector3:
	return _frame.global_position if _frame else global_position


## Closest seated racer in front of the walker, within reach * slack.
func _find_target(d: FredDriver, slack: float) -> FredDriver:
	var best: FredDriver
	var best_d := _reach(d) * slack
	var from := _grip_pos()
	var fwd := global_basis.z
	fwd.y = 0.0
	for o in get_tree().get_nodes_in_group("derby_drivers"):
		var other := o as FredDriver
		if other == null or other == d or not other.is_seated() or other._vehicle == self:
			continue
		var to: Vector3 = other.bones["Hips"].global_position - from
		var dist := to.length()
		to.y = 0.0
		if dist >= best_d or rad_to_deg(fwd.angle_to(to)) > slam_arc:
			continue
		best = other
		best_d = dist
	return best


func _land_slam(d: FredDriver) -> void:
	_slam_hit = true
	var at := _grip_pos() + global_basis.z * 0.6
	Sfx.play("can_clank", at, 2.0, 0.1)
	var target := _slam_target
	if not is_instance_valid(target) or not target.is_seated() or target.bones["Hips"].global_position.distance_to(_grip_pos()) > _reach(d) * 1.35:
		return # whiffed: they got away
	# Whichever body part is closest to where the frame comes down.
	var hit_name := "Head"
	var hit_d := INF
	for n in target.bones:
		if target._loose.has(n):
			continue
		var dist: float = target.bones[n].global_position.distance_to(at)
		if dist < hit_d:
			hit_d = dist
			hit_name = n
	target.note_hit_by(d)
	if target.absorb_hit():
		return # painkillers
	Sfx.play("punch", at, 4.0, 0.1)
	var flat: Vector3 = target.bones["Hips"].global_position - _grip_pos()
	flat.y = 0.0
	flat = flat.normalized() if flat.length_squared() > 0.0001 else global_basis.z
	if d.chainsaw_time > 0.0:
		Sfx.play("saw_cut", at, 0.0, 0.1)
		var limbs := FredDriver.LIMB_BONES.filter(func(n): return not target._loose.has(n))
		if not limbs.is_empty():
			target.sever(hit_name if limbs.has(hit_name) else limbs.pick_random())
	# Down on their head, and shoved away.
	target.bones["Head"].linear_velocity += Vector3.DOWN * 7.0 + flat * 3.0
	target.bones[hit_name].linear_velocity += flat * 6.0
	var victim := target._vehicle as DerbyVehicle
	if victim:
		victim.apply_central_impulse((flat * 2.4 + Vector3.UP * 0.6) * victim.mass)
		victim.take_damage(d.punch_damage * slam_damage_mult, "walker")
	for limb in ["LeftArm", "RightArm"]:
		if not target._loose.has(limb):
			target.damage_limb(limb, d.strike_limb_damage * 0.7)


## Little hop of the frame on every step, and the big overhead slam.
func _animate_frame(delta: float) -> void:
	if _frame == null:
		return
	var pitch := 0.0 # radians about the grips; negative = front legs up
	var forward := 0.0
	if _slam_t >= 0.0:
		var t := _slam_t
		if t < 0.55:
			pitch = -2.2 * smoothstep(0.0, 0.55, t) # hoisted up and over
		elif t < 0.8:
			pitch = lerpf(-2.2, 0.12, smoothstep(0.55, 0.8, t)) # SLAM
			forward = 0.25 * smoothstep(0.55, 0.8, t)
		else:
			pitch = lerpf(0.12, 0.0, smoothstep(0.8, 1.0, t))
			forward = lerpf(0.25, 0.0, smoothstep(0.8, 1.0, t))
	else:
		# Pick the frame up a touch mid-step, plonk it down at the end.
		var want := sin(step_phase * PI) if engine_force > 0.0 else 0.0
		_lift = lerpf(_lift, want, 1.0 - exp(-12.0 * delta))
		pitch = -0.12 * _lift
	var xf := _frame_rest
	xf.basis = Basis(Vector3.RIGHT, pitch) * _frame_rest.basis
	xf.origin += Vector3(0, 0.04 * _lift if _slam_t < 0.0 else 0.0, forward)
	_frame.transform = xf
