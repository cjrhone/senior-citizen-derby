extends DerbyVehicle
## Segway Sid's two-wheeler. He leans to steer (the stalk and Sid tilt into
## every turn and forward with the throttle), and it's a terrible platform
## to take a punch on: a big hit, or a couple of small ones close together,
## and the whole thing goes over and Sid is flung over the handlebar.
##
## Physically it rolls on four small hidden wheels close together, so it
## stays drivable; the two big wheels you see are just for show.

## Stalk lean into turns (radians at full steer).
@export var stalk_side_lean := 0.3
## Stalk lean forward at full throttle (radians).
@export var stalk_forward_lean := 0.22
## One hit this big knocks it over.
@export var topple_hit := 20.0
## Or this much damage from hits piled up (drains at wobble_decay per s).
@export var topple_wobble := 34.0
@export var wobble_decay := 12.0

const HIT_REASONS := ["punch", "kick", "lance", "can", "walker", "crutch", "mower", "leg", "blast", "bite", "crash"]

var wobble := 0.0
var _stalk: Node3D
var _stalk_rest := Transform3D.IDENTITY
var _wheel_vis: Array[Node3D] = []
var _roll := 0.0
var _lean_side := 0.0
var _lean_fwd := 0.0
var _toppling := false


func _ready() -> void:
	super()
	_stalk = get_node_or_null("Visuals/Stalk")
	if _stalk:
		_stalk_rest = _stalk.transform
	for n in ["Visuals/WheelL", "Visuals/WheelR"]:
		var w := get_node_or_null(n) as Node3D
		if w:
			_wheel_vis.append(w)


func _physics_process(delta: float) -> void:
	super(delta)
	wobble = maxf(wobble - wobble_decay * delta, 0.0)
	# Lean into the turn and into the throttle.
	var steer_amount := steering / maxf(max_steer_angle, 0.01)
	_lean_side = lerpf(_lean_side, steer_amount * stalk_side_lean, 1.0 - exp(-8.0 * delta))
	var push := input_throttle - input_brake if has_rider() and not locked else 0.0
	if nitro_active:
		push = 1.6
	_lean_fwd = lerpf(_lean_fwd, push * stalk_forward_lean, 1.0 - exp(-5.0 * delta))
	# Wobbly after a hit.
	var shake := sin(Time.get_ticks_msec() * 0.03) * minf(wobble / topple_wobble, 1.0) * 0.18
	if _stalk:
		var xf := _stalk_rest
		xf.basis = Basis(Vector3.BACK, -_lean_side + shake) * Basis(Vector3.RIGHT, _lean_fwd) * _stalk_rest.basis
		_stalk.transform = xf
	_roll += forward_speed() * delta / 0.22
	for w in _wheel_vis:
		w.rotation.x = _roll


func take_damage(amount: float, reason := "crash") -> void:
	var was_riding := has_rider()
	super(amount, reason)
	if not was_riding or not has_rider() or _toppling or on_lift:
		return
	if not HIT_REASONS.has(reason):
		return
	# Crashes only count when they're big.
	var counted := amount if reason != "crash" else maxf(amount - 10.0, 0.0)
	wobble += counted
	if counted >= topple_hit or wobble >= topple_wobble:
		topple(reason)


## Over it goes: the Segway pitches forward and Sid is thrown over the bar.
func topple(_reason := "topple") -> void:
	if not has_rider():
		return
	_toppling = true
	wobble = 0.0
	Sfx.play("crash", global_position, 2.0, 0.1)
	Sfx.play("dog_yelp", global_position, -2.0, 0.25) # "WHOA-oh-oh!"
	var fwd := global_basis.z
	var side := global_basis.x * randf_range(-1.0, 1.0)
	eject("topple", fwd * 5.5 + Vector3.UP * 6.0 + side * 1.5)
	apply_central_impulse((-fwd * 1.5 + Vector3.UP * 1.0) * mass)
	apply_torque_impulse(global_basis.x * mass * 0.3 + global_basis.z * randf_range(-0.1, 0.1) * mass)
	_toppling = false
