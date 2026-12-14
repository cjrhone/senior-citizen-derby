extends DerbyVehicle
## Cyclin' Cyril's bicycle. The quickest thing on the grid and the most
## fragile: he leans the bike into corners, pedals like mad, swings a bike
## pump at people with his right hand, and a big enough crash sends him over
## the handlebars.
##
## Like the Segway it really rolls on four small hidden wheels set close
## together; the two big wheels (Visuals/Bike/WheelF, WheelR) are for show.
## Visuals/Bike leans as a whole, pivoting on the ground.

## Lean into turns (radians at full steer).
@export var bike_lean := 0.35
## Metres per crank revolution.
@export var gear := 2.4
## A crash this big (damage) throws him over the bars.
@export var over_the_bars := 24.0

var crank := 0.0
var _bike: Node3D
var _bike_rest := Transform3D.IDENTITY
var _wheel_f: Node3D
var _wheel_r: Node3D
var _fork: Node3D
var _fork_rest := Transform3D.IDENTITY
var _crank: Node3D
var _pedals: Array[Node3D] = []
var _lean := 0.0
var _roll := 0.0
var _throwing := false


func _ready() -> void:
	super()
	_bike = get_node_or_null("Visuals/Bike")
	if _bike:
		_bike_rest = _bike.transform
	_wheel_f = get_node_or_null("Visuals/Bike/Fork/WheelF")
	_wheel_r = get_node_or_null("Visuals/Bike/WheelR")
	_fork = get_node_or_null("Visuals/Bike/Fork")
	if _fork:
		_fork_rest = _fork.transform
	_crank = get_node_or_null("Visuals/Bike/Crank")
	for n in ["Visuals/Bike/Crank/PedalL", "Visuals/Bike/Crank/PedalR"]:
		var p := get_node_or_null(n) as Node3D
		if p:
			_pedals.append(p)
	var d := rider as FredDriver
	if d:
		d.seat_roll = bike_lean
		_build_pump.call_deferred()


## A bike pump in his right hand.
func _build_pump() -> void:
	var d := rider as FredDriver
	if d == null or d.skeleton == null:
		return
	var attach := BoneAttachment3D.new()
	attach.name = "BikePump"
	attach.bone_name = FredDriver.BONE_PREFIX + "RightHand"
	d.skeleton.add_child(attach)
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.85, 0.15, 0.12)
	body.roughness = 0.5
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.08, 0.08, 0.08)
	var parts := [
		[Vector3(0, 0.08, 0), 0.03, 0.18, black], # handle
		[Vector3(0, 0.36, 0), 0.032, 0.42, body], # barrel
		[Vector3(0, 0.6, 0), 0.012, 0.1, black], # nozzle
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = p[1]
		m.bottom_radius = p[1]
		m.height = p[2]
		m.radial_segments = 8
		mi.mesh = m
		mi.material_override = p[3]
		mi.position = p[0]
		attach.add_child(mi)
	# The T-handle across the grip.
	var t := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.015
	tm.bottom_radius = 0.015
	tm.height = 0.16
	t.mesh = tm
	t.material_override = black
	t.position = Vector3(0, 0.0, 0)
	t.rotation = Vector3(0, 0, PI / 2)
	attach.add_child(t)


func _physics_process(delta: float) -> void:
	super(delta)
	var speed := forward_speed()
	var steer_amount := steering / maxf(max_steer_angle, 0.01)
	# Lean harder the faster he goes (none at a standstill).
	var want := steer_amount * bike_lean * clampf(absf(speed) / 4.0, 0.0, 1.0)
	_lean = lerpf(_lean, want, 1.0 - exp(-6.0 * delta))
	if _bike:
		var xf := _bike_rest
		xf.basis = Basis(Vector3.BACK, -_lean) * _bike_rest.basis
		xf.origin = Basis(Vector3.BACK, -_lean) * _bike_rest.origin
		_bike.transform = xf
	if _fork:
		var fx := _fork_rest
		fx.basis = Basis(_fork_rest.basis.y.normalized(), steering * 0.8) * _fork_rest.basis
		_fork.transform = fx
	_roll += speed * delta / 0.33
	if _wheel_f:
		_wheel_f.rotation.x = _roll
	if _wheel_r:
		_wheel_r.rotation.x = _roll
	# Pedals: the crank turns with the back wheel, plus a spin-up from a standstill.
	var pedalling := has_rider() and not locked and input_throttle > 0.05
	var rate := speed / gear
	if pedalling:
		rate = maxf(rate, 0.8 * input_throttle)
	crank = fmod(crank + rate * TAU * delta, TAU * 64.0)
	if _crank:
		_crank.rotation.x = crank
		for p in _pedals:
			p.rotation.x = -crank # pedals stay flat
	var d := rider as FredDriver
	if d and d.is_seated():
		d.pose_phase = crank
		# Lean with the bike: FredDriver rolls his upper body by steer * seat_roll.
		d.seat_roll = clampf(_lean / steer_amount, 0.0, bike_lean) if absf(steer_amount) > 0.05 else 0.0


func take_damage(amount: float, reason := "crash") -> void:
	var was_riding := has_rider()
	super(amount, reason)
	if not was_riding or not has_rider() or _throwing or on_lift or immune_time > 0.0:
		return
	if (reason == "crash" or reason == "landing") and amount >= over_the_bars:
		# Over the handlebars he goes.
		_throwing = true
		Sfx.play("crash", global_position, 2.0, 0.1)
		eject(reason, global_basis.z * 5.0 + Vector3.UP * 5.0)
		apply_torque_impulse(global_basis.x * mass * 0.4)
		_throwing = false
