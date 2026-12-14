extends DerbyVehicle
## Elliptical Elaine's cross-trainer, on casters. It works: she strides on
## the pedals, pumps the handles, and the flywheel drives it along. She never
## punches (her hands are busy); she kicks, and after a million reps those
## kicks send rides skidding across the track (kick_shove, see RacerStats).
##
## Visuals/PedalL and PedalR sit at the crank and carry the foot pads round
## an ellipse; Visuals/HandleL and HandleR pivot at their base.

## Metres travelled per pedal revolution.
@export var stride_length := 1.5
## Revolutions per second when stood still with the throttle down.
@export var idle_cadence := 0.6
## Pedal ellipse (m): fore-aft and up-down half-sizes.
@export var pedal_reach := 0.22
@export var pedal_rise := 0.06
## Handle swing (radians).
@export var handle_swing := 0.35

var phase := 0.0
var _pedals := {}
var _pedal_rest := {}
var _handles := {}
var _handle_rest := {}
var _flywheel: Node3D


func _ready() -> void:
	super()
	for side in ["L", "R"]:
		var p := get_node_or_null("Visuals/Pedal" + side) as Node3D
		if p:
			_pedals[side] = p
			_pedal_rest[side] = p.transform
		var h := get_node_or_null("Visuals/Handle" + side) as Node3D
		if h:
			_handles[side] = h
			_handle_rest[side] = h.transform
	_flywheel = get_node_or_null("Visuals/Flywheel")


func _drive(delta: float) -> void:
	super(delta)
	# A little surge on each push of the pedals.
	if engine_force > 0.0:
		engine_force *= 0.75 + 0.5 * absf(sin(phase))


func _physics_process(delta: float) -> void:
	super(delta)
	var rate := absf(forward_speed()) / stride_length
	if has_rider() and not locked and input_throttle > 0.05:
		rate = maxf(rate, idle_cadence * input_throttle)
	phase = fmod(phase + rate * TAU * delta, TAU * 64.0)
	var d := rider as FredDriver
	if d and d.is_seated():
		d.pose_phase = phase
	for side in _pedals:
		# Left foot forward when the left leg is (sin > 0), right opposite.
		var ph := phase + (0.0 if side == "L" else PI)
		var xf: Transform3D = _pedal_rest[side]
		xf.origin += Vector3(0, pedal_rise * cos(ph), pedal_reach * sin(ph))
		_pedals[side].transform = xf
	for side in _handles:
		# Each arm pushes against its leg.
		var ph := phase + (PI if side == "L" else 0.0)
		var xf: Transform3D = _handle_rest[side]
		xf.basis = Basis(Vector3.RIGHT, handle_swing * sin(ph)) * xf.basis
		_handles[side].transform = xf
	if _flywheel:
		_flywheel.rotation.x = -phase * 2.0
