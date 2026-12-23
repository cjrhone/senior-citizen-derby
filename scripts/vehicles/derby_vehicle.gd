class_name DerbyVehicle
extends VehicleBody3D
## A racer: a vehicle (the shopping cart) plus its driver (Fred).
##
## Input comes from the player (player_controlled) or from an AI node that
## fills in the input_* fields. The driver has health: impacts and hard
## landings hurt, and at 0 health the driver goes ragdoll.
## Vehicle forward is +Z (Godot's VehicleBody3D convention).

const RacerStats := preload("res://scripts/characters/racer_stats.gd")
## Each candy adds 1% speed, up to 25 candies (+25%).
const CANDY_MAX := 25
const CANDY_BOOST := 0.01

signal rider_ejected(reason: String)
signal respawned
signal health_changed(health: float, max_health: float)
signal damaged(amount: float)
signal nitro_changed(amount: float, capacity: float)
signal limb_lost(limb: String)
## Candy picked up (see scripts/props/candy.gd).
signal candy_changed(count: int, max_count: int)
## Item roulette started (rolling = true) or landed on an item.
signal item_changed(item_id: String, rolling: bool)
## An item was used (see ItemEffects).
signal item_used(item_id: String)

@export var player_controlled := true
@export var racer_name := "Fred"
## Character scene to spawn as the driver (must extend DerbyDriver).
## Ignored if the vehicle already has a child named "Driver".
@export var driver_scene: PackedScene

@export_group("Driving")
@export var max_engine_force := 260.0
@export var max_reverse_force := 140.0
@export var reverse_kmh := 8.0
@export var reverse_delay := 0.23
@export var turn_in_seconds := 0.16
@export var max_brake := 4.0
@export var max_steer_angle := 0.5 ## Radians, at walking speed.
@export var steer_speed := 3.0
## Fastest the cart may turn (rad/s). Steering angle shrinks with speed to
## respect it, so the cart can't whip around at full tilt.
@export var max_yaw_rate := 1.6
## How hard sideways sliding is cancelled (per second). Higher = grippier.
@export var grip_assist := 5.0
@export var ride_grip_assist := 2.5
## How strongly the cart's spin is pulled toward what the steering asks for.
## Stops spin-outs after bumps and hits.
@export var yaw_assist := 20.0
## Top speed while running and pushing.
@export var top_speed_kmh := 24.0
## Speed added when hopping on (like a skateboard push).
@export var hop_kick := 1.5
## Steering multiplier while riding on the cart.
@export var ride_steer_factor := 0.7
## Rolling resistance (per second) while riding. Lower = coasts further.
@export var ride_drag := 0.04
@export var push_drag := 0.25

@export_group("Nitro")
## Allows items and earned boosts.
@export var nitro_enabled := true
## Scales top speed and push force on top of the racer's stats.
var speed_mult := 1.0
## The nitro button burns a tank that refills when it's released (off in Slow
## Race). The Nitro item and drift boosts (add_boost) come on top, don't use
## the tank, and push just as hard.
@export var nitro_tank_enabled := true
@export var nitro_capacity := 100.0
@export var nitro_burn := 30.0 ## Per second while the button is held.
## Least fuel needed to light it, so an empty tank doesn't sputter.
@export var nitro_min_start := 12.0
@export var nitro_regen := 7.0 ## Per second while not boosting.
@export var nitro_force_mult := 2.4
@export var nitro_top_speed_mult := 1.7
## Nitro also works while riding the cart (rocket cart!).
@export var nitro_force_riding := 0.8
## Where the booster flames come out (local space). Empty = the cart's two.
@export var nitro_flame_points: PackedVector3Array = PackedVector3Array()
## Flame size multiplier (Gail's jet is big).
@export var nitro_flame_scale := 1.0
## Looping sound while boosting, from assets/sfx. The driver's own
## boost_sound wins if it has one, so each racer sounds different.
@export var nitro_loop_sound := ""

@export_group("Drift")
## Seconds of drifting needed for each boost tier, and the boost each gives.
@export var drift_tiers := PackedFloat32Array([0.6, 1.4, 2.3])
@export var drift_boosts := PackedFloat32Array([1.0, 1.8, 2.8])
## Side grip while drifting (x normal grip). Lower = slidier.
@export var drift_grip := 0.3
## How much tighter the cart rotates while drifting.
@export var drift_spin := 1.7
## Fraction of steering authority at full throttle during a power slide.
## Ease off the accelerator to tighten the radius.
@export_range(0.4, 1.5) var drift_power_turn := 0.74
## Seconds the Nitro item boosts for.
@export var nitro_item_seconds := 3.0
## Instant shove when a boost starts (m/s added forward, up to the boosted
## top speed), so it kicks in at once instead of slowly winding up.
@export var boost_kick := 4.0

@export_group("Vehicle")
## Can the driver hop on and ride (shopping cart only).
@export var can_hop := true

@export_group("Riders")
## Share of each carried rider's ragdoll mass the ride takes on (0 = riders
## weigh nothing, the old behaviour). Riders who push on foot (Fred, Wilma)
## carry their own weight.
@export var rider_weight_share := 0.6
## How far the carried weight sits toward the riders' hips (0 = it stays at
## the ride's own centre of mass, 1 = right at the hips: tippy).
@export var rider_com_share := 0.35
## How hard a shoved rider shoves the ride back (0 = off). The muscles that
## keep riders in their seat push on the ride with an equal and opposite kick.
@export var rider_pushback := 1.0
## The load the ride was tuned with: its own rider, seated as usual. Every
## ride's mass and stats were tuned back when riders weighed nothing, so that
## tuned mass already stands for "ride + its rider". Only the difference is
## added: extra riders (Mavis) make it heavier, an empty ride is lighter.
var tuned_load := 0.0
var _base_mass := 0.0
var _base_com := Vector3.ZERO
var _riders: Array[DerbyDriver] = []
var _load_key := -1.0

@export_group("Health")
@export var max_health := 100.0
## Horizontal speed change (m/s, one tick) before an impact starts to hurt.
@export var impact_threshold := 2.5
@export var impact_damage := 14.0 ## Damage per m/s above the threshold.
@export var landing_threshold := 6.0
@export var landing_damage := 8.0
## Damage taken while riding the cart is multiplied by this.
@export var riding_damage_mult := 1.5
@export var regen_delay := 3.0
@export var regen_rate := 4.0 ## Health per second once regen kicks in.
## Torque that keeps the cart upright (0 = no help). Big hits can still flip it.
@export var stability := 9.0
## Seconds upside down before the driver is knocked out.
@export var flip_knockout_time := 0.8
## Extra launch velocity when the player bails out on purpose (local space).
@export var bail_launch := Vector3(0.0, 4.5, 3.0)

@onready var anchor: Marker3D = $DriverAnchor
var rider: DerbyDriver
## Item held (placeholder power-ups; they don't do anything yet).
var current_item := ""
var item_rolling := false
## Counts left/right steering flips; mashing A/D shakes off the dog.
var wiggle_count := 0
var _last_steer_sign := 0
## 0..1 while a dog has hold of the driver, -1 otherwise (for the HUD).
var bite_escape := -1.0
## Riding a stair lift (scripts/props/stair_lift.gd): can't be hurt or knocked off.
var on_lift := false
## Seconds of respawn immunity left (set by the escort nurse): no damage,
## no knockouts, no lost limbs.
var immune_time := 0.0

# Filled by the player or an AI each tick.
var input_throttle := 0.0
var input_brake := 0.0
var input_steer := 0.0 ## +1 = left.
var input_hop := false ## Edge-triggered: true for one tick toggles riding.
var input_bail := false
var input_drift := false ## Held (Shift).
var input_nitro := false ## Held (F).
var input_use_item := false ## Edge-triggered.

var health := 100.0
var riding := false
## Fuel left in the tank (0..nitro_capacity).
var nitro := 100.0
var _tank_lit := false
## Candies collected this race (0..CANDY_MAX).
var candy := 0
var nitro_active := false
## Seconds of boost left (from a drift or the Nitro item).
var boost_time := 0.0
var drifting := false
## How long the current drift has been held.
var drift_time := 0.0
var _drift_dir := 0.0
var _drift_lost := 0.0
var _drift_straight := 0.0
var _brake_hold := 0.0
var _turn := 0.0
var _drift_fx: Array[CPUParticles3D] = []
var _drift_mats: Array[StandardMaterial3D] = []
var finished := false
## While locked (countdown), the driver holds the cart still.
var locked := false

var _prev_velocity := Vector3.ZERO
var _flip_timer := 0.0
var _grace := 0.5
var _since_damage := 99.0
var _wheels: Array[VehicleWheel3D] = []
var _flames: Array[CPUParticles3D] = []
var _wheelbase := 0.7
var _nitro_loop: AudioStreamPlayer3D
var _was_nitro := false
var _boost_db := -6.0


func _ready() -> void:
	add_to_group("racers")
	_build_nitro_fx()
	health = max_health
	var front_z := -INF
	var rear_z := INF
	for c in get_children():
		if c is VehicleWheel3D:
			_wheels.append(c)
			front_z = maxf(front_z, c.position.z)
			rear_z = minf(rear_z, c.position.z)
	if _wheels.size() >= 2:
		_wheelbase = maxf(front_z - rear_z, 0.2)
	rider = get_node_or_null("Driver") as DerbyDriver
	if rider == null and driver_scene:
		rider = driver_scene.instantiate() as DerbyDriver
		rider.name = "Driver"
		if player_controlled and rider is FredDriver:
			rider.nametag = ""
		add_child(rider)
	if rider:
		# Speed, handling, attack speed etc. come from the racer's stats.
		RacerStats.apply(self, rider)
		health = max_health
		nitro = nitro_capacity
	_base_mass = mass
	_base_com = center_of_mass
	if center_of_mass_mode != RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM:
		center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		_base_com = Vector3.ZERO
	tuned_load = _rider_load(rider, false)
	_build_boost_sound()
	_build_drift_fx()
	if player_controlled:
		var audio := preload("res://scripts/audio/rolling_audio.gd").new()
		audio.name = "RollingAudio"
		add_child(audio)
	if rider:
		rider.limb_lost.connect(func(limb): limb_lost.emit(limb))
		rider.seat_on(self, anchor)


## Speed multiplier from collected candy (1.0 .. 1.25).
func candy_mult() -> float:
	return 1.0 + candy * CANDY_BOOST


## Returns true if the candy counted (false once the jar is full).
func add_candy() -> bool:
	if candy >= CANDY_MAX:
		return false
	candy += 1
	candy_changed.emit(candy, CANDY_MAX)
	return true


## Whoever does this ride's fighting (attack items go to them).
func fighter() -> DerbyDriver:
	return rider


## Mass a rider adds to the ride right now (0 if they're off or on foot).
func _rider_load(d: DerbyDriver, check_seated := true) -> float:
	if d == null or (check_seated and not d.is_seated()):
		return 0.0
	# Pushers (Fred, Wilma) are on their own feet. Fred's hop-on ride was
	# tuned weightless too, so it stays that way.
	var on_foot: bool = "pose_mode" in d and d.get("pose_mode") == "push"
	if on_foot:
		return 0.0
	var body_mass: float = d.get("total_mass") if "total_mass" in d else 60.0
	return body_mass * rider_weight_share


## Every driver and passenger on this ride (found once, after _ready).
func get_riders() -> Array[DerbyDriver]:
	if _riders.is_empty():
		for c in get_children():
			if c is DerbyDriver:
				_riders.append(c)
	return _riders


## Put carried riders' weight beyond the tuned load into the body: more mass,
## and a centre of mass pulled up toward their hips. Only touches the body
## when the load changes.
func _update_rider_load() -> void:
	var total := 0.0
	var moment := Vector3.ZERO
	var key := 0.0
	for d in get_riders():
		var load: float = _rider_load(d)
		if load <= 0.0:
			continue
		var hips := d.get_focus_body()
		var at := to_local(hips.global_position) if hips != d else Vector3(0, 0.6, 0)
		total += load
		moment += at * load
		key += load * (1.0 + float(d.get_index()))
	if is_equal_approx(key, _load_key):
		return
	_load_key = key
	var extra := total - tuned_load
	mass = maxf(_base_mass + extra, _base_mass * 0.6)
	if extra > 0.0:
		var rider_com := moment / total
		center_of_mass = (_base_com * _base_mass + _base_com.lerp(rider_com, rider_com_share) * extra) / mass
	else:
		center_of_mass = _base_com


func has_rider() -> bool:
	return rider != null and rider.is_seated()


func speed_kmh() -> float:
	# Falling off a jump shouldn't wind up the speedometer or cut the motor.
	return Vector2(linear_velocity.x, linear_velocity.z).length() * 3.6


func forward_speed() -> float:
	return linear_velocity.dot(global_basis.z)


func _physics_process(delta: float) -> void:
	_grace = maxf(_grace - delta, 0.0)
	immune_time = maxf(immune_time - delta, 0.0)
	if player_controlled:
		_read_player_input()
	_count_wiggles()
	if has_rider() and not finished and not locked:
		_drive(delta)
		if input_use_item:
			use_item()
	else:
		nitro_active = false
		_tank_lit = false
		boost_time = 0.0
		_end_drift(false)
		if rider:
			rider.set_nitro(false)
		engine_force = 0.0
		steering = move_toward(steering, 0.0, steer_speed * delta)
		_turn = 0.0
		_brake_hold = 0.0
		brake = max_brake if (finished or locked) else 0.3
	if rider:
		rider.update_drive_state(forward_speed(), steering / max_steer_angle, riding)
	if not _tank_lit and nitro < nitro_capacity:
		nitro = minf(nitro + nitro_regen * delta, nitro_capacity)
		nitro_changed.emit(nitro, nitro_capacity)
	_update_rider_load()
	_stabilize()
	_assist_grip()
	_check_impacts(delta)
	_regen(delta)
	for f in _flames:
		f.emitting = nitro_active
	if nitro_active and not _was_nitro:
		Sfx.play("boost_start", global_position, -8.0 if player_controlled else -14.0, 0.05)
		if _nitro_loop:
			_nitro_loop.volume_db = -30.0
			_nitro_loop.play()
	_was_nitro = nitro_active
	# Fade the booster in and out instead of cutting it on and off.
	if _nitro_loop and _nitro_loop.playing:
		var target := _boost_db if nitro_active else -40.0
		_nitro_loop.volume_db = move_toward(_nitro_loop.volume_db, target, (60.0 if nitro_active else 45.0) * delta)
		if not nitro_active and _nitro_loop.volume_db <= -39.0:
			_nitro_loop.stop()
	_prev_velocity = linear_velocity
	input_hop = false
	input_bail = false
	input_use_item = false


## Spin the item roulette; lands on a random item after a moment.
func roll_item(spin_time := 2.0) -> void:
	if item_rolling or current_item != "":
		return # already holding something
	item_rolling = true
	current_item = ""
	item_changed.emit("", true)
	get_tree().create_timer(spin_time).timeout.connect(func():
		item_rolling = false
		current_item = ItemCatalog.random_id()
		item_changed.emit(current_item, false))


## Fire off the held item.
func use_item() -> void:
	if current_item == "" or item_rolling or not has_rider():
		return
	var id := current_item
	if not ItemEffects.use(self, id):
		return # nothing to do with it right now (e.g. no limbs missing)
	current_item = ""
	item_changed.emit("", false)
	item_used.emit(id)


func _count_wiggles() -> void:
	var sign_now := 0
	if input_steer > 0.5:
		sign_now = 1
	elif input_steer < -0.5:
		sign_now = -1
	if sign_now != 0 and sign_now != _last_steer_sign:
		if _last_steer_sign != 0:
			wiggle_count += 1
		_last_steer_sign = sign_now


func _read_player_input() -> void:
	input_throttle = Input.get_action_strength("accelerate")
	input_brake = Input.get_action_strength("brake")
	input_steer = Input.get_axis("steer_right", "steer_left")
	input_hop = Input.is_action_just_pressed("hop")
	input_bail = Input.is_action_just_pressed("eject")
	input_drift = Input.is_action_pressed("nitro") # Shift: drift (the action kept its old name)
	input_nitro = Input.is_action_pressed("boost") # F: nitro tank
	input_use_item = Input.is_action_just_pressed("use_item")


func _drive(delta: float) -> void:
	var fwd := forward_speed()
	if input_hop:
		set_riding(not riding)

	var force := 0.0
	var brake_force := 0.0
	_update_drift(delta)
	boost_time = maxf(boost_time - delta, 0.0)
	_update_tank(delta)
	nitro_active = nitro_enabled and (boost_time > 0.0 or _tank_lit)
	var sweet := candy_mult()
	var top := top_speed_kmh * speed_mult * sweet * (nitro_top_speed_mult if nitro_active else 1.0)
	var taper := maxf(1.0, 4.0 * speed_mult)
	# Missing legs (or arms) slow the pushing down.
	var mobility := rider.get_mobility() if rider else 1.0
	if riding:
		# No pushing while standing on the cart. Braking = hop off.
		if input_brake > 0.5:
			set_riding(false)
		if nitro_active:
			var headroom := clampf((top - speed_kmh()) / taper, 0.0, 1.0)
			force = max_engine_force * speed_mult * nitro_force_mult * nitro_force_riding * headroom
	else:
		if input_throttle > 0.0 or nitro_active:
			# Taper off near top speed instead of switching on and off.
			var headroom := clampf((top - speed_kmh()) / taper, 0.0, 1.0)
			var throttle := 1.0 if nitro_active else input_throttle
			if not nitro_active:
				headroom = clampf((top * maxf(mobility, 0.3) - speed_kmh()) / taper, 0.0, 1.0)
			force = throttle * max_engine_force * speed_mult * headroom * (nitro_force_mult if nitro_active else mobility)
	force *= sweet
	# Brake wins even during a boost. Give a stopped driver a moment to
	# release the pedal before backing up, and keep reverse at walking pace.
	if input_brake > 0.0:
		_brake_hold = _brake_hold + delta if fwd <= 0.15 and input_throttle == 0.0 else 0.0
		if _brake_hold < reverse_delay or input_throttle > 0.0 or fwd > 0.15:
			force = 0.0
			brake_force = input_brake * max_brake
		else:
			var room := clampf((reverse_kmh * speed_mult + fwd * 3.6) / 2.0, 0.0, 1.0)
			force = -input_brake * max_reverse_force * room
	else:
		_brake_hold = 0.0
	engine_force = force
	brake = brake_force

	# Simple rolling resistance so coasting eventually stops.
	var drag := ride_drag if riding else push_drag
	var flat_vel := Vector3(linear_velocity.x, 0, linear_velocity.z)
	apply_central_force(-flat_vel * drag * mass)

	var max_angle := minf(max_steer_angle, atan(_wheelbase * max_yaw_rate / maxf(absf(fwd), 0.1)))
	var demand := input_steer
	if player_controlled:
		# Ease small stick corrections, preserve full lock and center quickly.
		# The raw axis still counts for shaking off a dog.
		demand = lerpf(demand, demand * absf(demand), 0.38)
		var unwind := _turn * demand < 0.0 or absf(demand) < absf(_turn)
		var ramp := turn_in_seconds * lerpf(0.55, 1.0, clampf(absf(fwd) / 6.0, 0.0, 1.0))
		_turn = move_toward(_turn, demand, delta / maxf(0.01, ramp * (0.45 if unwind else 1.0)))
		demand = _turn
		# Preserve small stick corrections while making a held key carve a
		# sweep. Lifting off tightens the turn. AI already meters its steering.
		if drifting and demand * _drift_dir > 0.0:
			var power := input_throttle * clampf(absf(fwd) / 4.5, 0.0, 1.0)
			demand /= lerpf(1.0, maxf(1.0, drift_spin / drift_power_turn), power * absf(demand))
	var steer_target := demand * max_angle
	if riding:
		steer_target *= ride_steer_factor
	steering = move_toward(steering, steer_target, steer_speed * delta)

	if rider:
		rider.set_nitro(nitro_active)

	if input_bail:
		eject("bail", global_basis * bail_launch)


## Two rocket flames out the back-bottom of the cart, shown while boosting.
func _build_nitro_fx() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var mesh := SphereMesh.new()
	mesh.radius = 0.045
	mesh.height = 0.09
	mesh.radial_segments = 8
	mesh.rings = 4
	mesh.material = mat
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.6, 0.85, 1.0, 1.0))
	ramp.set_color(1, Color(1.0, 0.3, 0.05, 0.0))
	ramp.add_point(0.25, Color(1.0, 0.85, 0.3, 1.0))
	var size := Curve.new()
	size.add_point(Vector2(0, 0.6))
	size.add_point(Vector2(0.3, 1.4))
	size.add_point(Vector2(1, 0.2))
	var points := nitro_flame_points
	if points.is_empty():
		points = PackedVector3Array([Vector3(-0.22, 0.25, -0.5), Vector3(0.22, 0.25, -0.5)])
	for at in points:
		var p := CPUParticles3D.new()
		p.name = "NitroFlame"
		p.mesh = mesh
		p.amount = 120
		p.lifetime = 0.22
		p.local_coords = false
		p.emitting = false
		p.direction = Vector3(0, 0.1, -1)
		p.spread = 6.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 5.0
		p.gravity = Vector3(0, 1.0, 0)
		p.scale_amount_curve = size
		p.color_ramp = ramp
		p.position = at
		p.scale_amount_min = nitro_flame_scale
		p.scale_amount_max = nitro_flame_scale
		p.initial_velocity_min *= sqrt(nitro_flame_scale)
		p.initial_velocity_max *= sqrt(nitro_flame_scale)
		add_child(p)
		_flames.append(p)


## Burn the tank while the nitro button is held. An earned boost runs first,
## so holding the button through one doesn't waste fuel.
func _update_tank(delta: float) -> void:
	var held := input_nitro and nitro_enabled and nitro_tank_enabled and input_brake == 0.0
	if not held or nitro <= 0.0:
		_tank_lit = false
	elif nitro >= nitro_min_start:
		_tank_lit = boost_time <= 0.0
	elif boost_time > 0.0:
		_tank_lit = false
	if _tank_lit:
		nitro = maxf(nitro - nitro_burn * delta, 0.0)
		nitro_changed.emit(nitro, nitro_capacity)


# --- Drifting ---------------------------------------------------------------------

## Add seconds of boost (Nitro item, drift release).
func add_boost(seconds: float) -> void:
	if not nitro_enabled:
		return
	var fresh := boost_time <= 0.0
	boost_time = maxf(boost_time, 0.0) + seconds
	nitro_active = has_rider()
	if fresh and has_rider() and input_brake == 0.0:
		# Kick it off with a shove forward (capped at the boosted top speed).
		var fwd := global_basis.z
		var cap := top_speed_kmh * speed_mult * candy_mult() * nitro_top_speed_mult / 3.6
		var along := linear_velocity.dot(fwd)
		var want := minf(maxf(along, 0.0) + boost_kick * speed_mult, cap)
		if want > along:
			var kick := fwd * (want - along)
			linear_velocity += kick
			# This deliberate change of speed isn't a collision.
			_prev_velocity += kick


## 0 = not charged yet, 1..3 = boost tier the current drift has reached.
func drift_tier() -> int:
	var tier := 0
	for t in drift_tiers:
		if drift_time >= t:
			tier += 1
	return tier


func _update_drift(delta: float) -> void:
	var min_speed := maxf(top_speed_kmh * speed_mult * 0.35, 3.0)
	var moving := speed_kmh() > min_speed and forward_speed() > 0.5
	if not drifting:
		if input_drift and input_brake == 0.0 and absf(input_steer) > 0.3 and moving and is_grounded():
			drifting = true
			drift_time = 0.0
			_drift_lost = 0.0
			_drift_straight = 0.0
			_drift_dir = signf(input_steer)
			Sfx.play("swing", global_position, -8.0 if player_controlled else -16.0, 0.2)
		return
	# Keep drifting while Shift is held and we're still going (a short hop
	# or a slow patch doesn't cancel it straight away).
	if not moving or not is_grounded():
		_drift_lost += delta
	else:
		_drift_lost = 0.0
	# Allow short corrections, but only charge while carving this corner.
	var carving := input_steer * _drift_dir > 0.13
	_drift_straight = 0.0 if carving else _drift_straight + delta
	if input_brake > 0.0 or _drift_lost > 0.35 or _drift_straight > 0.32:
		_end_drift(false)
		return
	if not input_drift:
		_end_drift(_drift_lost == 0.0)
		return
	var before := drift_tier()
	if carving and _drift_lost == 0.0:
		drift_time += delta
	if player_controlled and drift_tier() > before:
		Sfx.play("drift_%d" % drift_tier(), null, -7.0, 0.0)
	var tier := drift_tier()
	var cols := [Color(0.9, 0.9, 0.9, 0.7), Color(1.0, 0.85, 0.2), Color(1.0, 0.45, 0.1), Color(0.4, 0.75, 1.0)]
	var grow := 0.6 + minf(drift_time, drift_tiers[drift_tiers.size() - 1]) * 0.9
	for i in _drift_fx.size():
		var p := _drift_fx[i]
		p.emitting = true
		p.scale_amount_min = grow * 0.6
		p.scale_amount_max = grow
		_drift_mats[i].albedo_color = cols[tier]


## Let go of a drift: boost if it charged up (released = Shift let go cleanly).
func _end_drift(released: bool) -> void:
	if not drifting:
		return
	var tier := drift_tier()
	if released and tier > 0:
		add_boost(drift_boosts[tier - 1])
		if player_controlled and nitro_enabled:
			var rm := get_tree().get_first_node_in_group("race_manager")
			if rm:
				rm.message.emit(["Drift boost!", "Super drift boost!", "ULTRA DRIFT BOOST!"][tier - 1])
	drifting = false
	drift_time = 0.0
	for p in _drift_fx:
		p.emitting = false


## Sparks and smoke at the back wheels while drifting.
func _build_drift_fx() -> void:
	var spots: Array[Vector3] = []
	var rear_z := INF
	for w in _wheels:
		rear_z = minf(rear_z, w.position.z)
	for w in _wheels:
		if absf(w.position.z - rear_z) < 0.05:
			spots.append(w.position + Vector3.DOWN * w.wheel_radius * 0.8)
	if spots.is_empty():
		spots = [Vector3(-0.3, 0.05, -0.5), Vector3(0.3, 0.05, -0.5)]
	for at in spots:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.9, 0.9, 0.9, 0.7)
		var mesh := SphereMesh.new()
		mesh.radius = 0.05
		mesh.height = 0.1
		mesh.radial_segments = 6
		mesh.rings = 3
		mesh.material = mat
		var p := CPUParticles3D.new()
		p.name = "DriftSparks"
		p.mesh = mesh
		p.amount = 40
		p.lifetime = 0.45
		p.local_coords = false
		p.emitting = false
		p.direction = Vector3(0, 0.6, -1)
		p.spread = 35.0
		p.initial_velocity_min = 1.5
		p.initial_velocity_max = 3.5
		p.gravity = Vector3(0, -3.0, 0)
		var fade := Curve.new()
		fade.add_point(Vector2(0, 1.0))
		fade.add_point(Vector2(1, 0.1))
		p.scale_amount_curve = fade
		p.position = at
		add_child(p)
		_drift_fx.append(p)
		_drift_mats.append(mat)


## Each racer's own booster loop (see DerbyDriver.boost_sound).
func _build_boost_sound() -> void:
	var sound := nitro_loop_sound
	var pitch := 1.0
	if rider and rider.boost_sound != "":
		sound = rider.boost_sound
		pitch = rider.boost_pitch
		_boost_db = rider.boost_volume_db
	if sound == "":
		return
	_nitro_loop = Sfx.make_loop(sound, self, -40.0)
	if _nitro_loop:
		_nitro_loop.bus = Sfx.MOTORS
		_nitro_loop.pitch_scale = pitch
		if not player_controlled:
			_boost_db -= 4.0 # rivals a bit quieter than you


func is_grounded() -> bool:
	for w in _wheels:
		if w.is_in_contact():
			return true
	return false


## Arcade handling help: cancel sideways sliding and keep the spin rate close
## to what the front wheels are asking for.
func _assist_grip() -> void:
	if not is_grounded():
		return
	var side := global_basis.x
	var slide := linear_velocity.dot(side)
	var grip := ride_grip_assist if riding else grip_assist
	if drifting:
		grip *= drift_grip
	apply_central_force(-side * slide * grip * mass)

	var up := global_basis.y
	var wanted_spin := forward_speed() * tan(steering) / _wheelbase
	if drifting:
		# Swing the tail out: turn tighter, and keep turning into the drift.
		var lock_in := clampf(input_steer * _drift_dir * 2.0, 0.0, 1.0)
		wanted_spin = wanted_spin * lerpf(1.0, drift_spin, lock_in) + _drift_dir * 0.42 * lock_in
	var spin := angular_velocity.dot(up)
	var state := PhysicsServer3D.body_get_direct_state(get_rid())
	var inv_i := state.inverse_inertia.y if state else 0.1
	var yaw_inertia := 1.0 / maxf(inv_i, 0.0001)
	apply_torque(up * (wanted_spin - spin) * yaw_assist * yaw_inertia)


func _stabilize() -> void:
	if stability <= 0.0:
		return
	var up := global_basis.y
	if up.dot(Vector3.UP) < 0.2:
		return # Already over: let it crash.
	var tilt_axis := up.cross(Vector3.UP)
	apply_torque(tilt_axis * stability * mass - angular_velocity.project(tilt_axis.normalized() if tilt_axis.length() > 0.001 else Vector3.UP) * mass * 0.8)


func set_riding(value: bool) -> void:
	if value == riding:
		return
	if value and not can_hop:
		return
	if value and forward_speed() < 1.5:
		return # Too slow to hop on.
	riding = value
	if riding:
		apply_central_impulse(global_basis.z * hop_kick * mass)


func _check_impacts(delta: float) -> void:
	if not has_rider() or _grace > 0.0:
		return
	var dv := _prev_velocity - linear_velocity
	var horizontal := Vector2(dv.x, dv.z).length()
	var mult := riding_damage_mult if riding else 1.0
	if horizontal > impact_threshold:
		take_damage((horizontal - impact_threshold) * impact_damage * mult, "crash")
	elif absf(dv.y) > landing_threshold:
		take_damage((absf(dv.y) - landing_threshold) * landing_damage * mult, "landing")
	if not has_rider():
		return
	if global_basis.y.dot(Vector3.UP) < 0.3:
		_flip_timer += delta
		if _flip_timer > flip_knockout_time:
			take_damage(health, "flip")
	else:
		_flip_timer = 0.0


func take_damage(amount: float, reason := "crash") -> void:
	if not has_rider() or amount <= 0.0 or on_lift or immune_time > 0.0:
		return
	# Painkillers soak up a big crash too.
	if (reason == "crash" or reason == "landing") and amount >= 12.0 and rider.has_method("absorb_hit") and rider.absorb_hit():
		return
	health = maxf(health - amount, 0.0)
	if (reason == "crash" or reason == "landing") and amount > 3.0 and _since_damage > 0.15:
		var db := clampf(-13.0 + amount * 0.37, -12.0, -1.0) - (0.0 if player_controlled else 4.0)
		Sfx.play("suspension", global_position, db, 0.12)
		if amount >= 12.0:
			Sfx.play("metal_crumple", global_position, db - 2.0, 0.18)
		if amount >= 28.0:
			Sfx.play("crash", global_position, db - 3.0, 0.12)
	_since_damage = 0.0
	damaged.emit(amount)
	if rider:
		rider.stagger(amount / 40.0)
		if reason == "crash" or reason == "landing":
			rider.hurt_limbs(amount)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		eject(reason)


func _regen(delta: float) -> void:
	_since_damage += delta
	if has_rider() and _since_damage > regen_delay and health < max_health:
		health = minf(health + regen_rate * delta, max_health)
		health_changed.emit(health, max_health)


## Knock the driver off. Uses the velocity from *before* the impact so Fred
## keeps his momentum when the cart stops dead.
func eject(reason: String, extra_velocity := Vector3.ZERO) -> void:
	if not has_rider() or ((on_lift or immune_time > 0.0) and reason != "bail"):
		return
	riding = false
	nitro_active = false
	rider.eject(_prev_velocity + extra_velocity, angular_velocity, global_position)
	rider_ejected.emit(reason)


func respawn_at(xform: Transform3D) -> void:
	global_transform = xform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	engine_force = 0.0
	steering = 0.0
	_turn = 0.0
	_brake_hold = 0.0
	riding = false
	_prev_velocity = Vector3.ZERO
	_flip_timer = 0.0
	_grace = 0.6
	health = max_health
	health_changed.emit(health, max_health)
	nitro_active = false
	_tank_lit = false
	boost_time = 0.0
	_end_drift(false)
	reset_physics_interpolation()
	if rider:
		rider.seat_on(self, anchor)
	respawned.emit()


func finish_race() -> void:
	finished = true
	riding = false
	if rider:
		rider.celebrate()
