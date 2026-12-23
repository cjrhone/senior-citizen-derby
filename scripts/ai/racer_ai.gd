class_name RacerAI
extends Node
## Drives the parent DerbyVehicle by following a Path3D racing line.
## Add as a child of an AI vehicle (with player_controlled off).

@export var racing_line: Path3D
## How far ahead along the line (metres) to aim.
@export var look_ahead := 7.0
## Racers and hazards further away than this (m) are ignored.
@export var traffic_range := 16.7332
## Multiplier on the cart's top speed. Below 1 makes the AI easier.
@export_range(0.5, 1.2) var skill := 0.95
## Chance per second to hop on the cart on a straight.
@export var hop_chance := 0.35
## Catch-up: speed bonus/penalty per lap the AI is behind/ahead of the
## player (capped at +/-15%). 0 turns it off.
@export var rubber_band := 0.5
## How keen the AI is to drift into corners (and get the drift boost).
@export var nitro_chance := 0.8
## Chance per second to fire the nitro tank on a clear straight.
@export var tank_chance := 0.35
var _drift_turn := 0.0
var _drift_cooldown := 0.0
var _lane := 0.0
var _desired_lane := 0.0
var _preferred_lane := 0.0
var _look_timer := 0.0
var _traffic := false
var _bend := 0.0
var _length := 0.0
var _sprint := false

@onready var vehicle: DerbyVehicle = get_parent()

var _stuck_time := 0.0
var _reverse_time := 0.0
var _ride_time := 0.0
var _base_top_speed := 0.0
var _race: RaceManager
var _item_wait := -1.0


func _ready() -> void:
	vehicle.player_controlled = false
	# The vehicle's own _ready (which applies the racer's stats) runs after
	# ours, so wait for it before reading its top speed.
	if not vehicle.is_node_ready():
		await vehicle.ready
	_base_top_speed = vehicle.top_speed_kmh * skill
	vehicle.top_speed_kmh = _base_top_speed
	vehicle.respawned.connect(_reset)
	if racing_line and racing_line.curve:
		_length = racing_line.curve.get_baked_length()
		_sprint = racing_line.curve.sample_baked(0).distance_to(racing_line.curve.sample_baked(_length)) > 0.5
	_preferred_lane = float((vehicle.get_index() * 3) % 5 - 2) * (0.92 if _sprint else 1.3)


func _reset() -> void:
	vehicle.input_nitro = false
	_reverse_time = 0.0
	_stuck_time = 0.0
	_drift_turn = 0.0
	vehicle.input_drift = false
	vehicle.input_brake = 0.0
	vehicle.input_steer = 0.0
	vehicle.input_throttle = 0.0
	# Hold the grid lane through the launch, then stagger traffic checks.
	_look_timer = (2.0 if _sprint else 0.65) + 0.017 * (vehicle.get_index() % 11)
	if racing_line and _length > 0.0:
		var s := racing_line.curve.get_closest_offset(racing_line.to_local(vehicle.global_position))
		_lane = (vehicle.global_position - _point(s)).dot(vehicle.global_basis.x)
		_desired_lane = _lane


func _rubber_band() -> void:
	if _race == null:
		_race = get_tree().get_first_node_in_group("race_manager") as RaceManager
	if rubber_band <= 0.0 or _race == null or _race.player == null or _race.player == vehicle:
		return
	var gap := _race.progress_of(_race.player) - _race.progress_of(vehicle)
	vehicle.top_speed_kmh = _base_top_speed * (1.0 + clampf(gap * rubber_band, -0.15, 0.15))


func _point(distance: float) -> Vector3:
	var s := clampf(distance, 0.0, _length) if _sprint else fposmod(distance, _length)
	return racing_line.to_global(racing_line.curve.sample_baked(s, true))


func _tangent(s: float) -> Vector3:
	var dir := _point(s + 1.8) - _point(s - 1.8)
	dir.y = 0.0
	return dir.normalized()


func _physics_process(delta: float) -> void:
	if _length <= 0.0 or vehicle.locked or vehicle.finished or not vehicle.has_rider():
		return
	_rubber_band()
	var offset := racing_line.curve.get_closest_offset(racing_line.to_local(vehicle.global_position))
	var speed := maxf(vehicle.forward_speed(), 0.0)
	# Slow carts need a close target for precise passing. Fast ones need
	# time to line up a turn, especially while boosted.
	var aim := look_ahead * clampf(0.55 + speed * 0.07, 0.58, 1.55)
	var heading := _tangent(offset)
	var exit := _tangent(offset + aim)
	_bend = heading.signed_angle_to(_tangent(offset + aim * 1.75), Vector3.UP)
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = 0.18
		_choose_lane(heading, _point(offset), aim, speed)
	_lane = move_toward(_lane, _desired_lane, delta * clampf(speed * 0.65, 1.3, 4.4))
	var target := _point(offset + aim) + Vector3.UP.cross(exit) * _lane
	var to := target - vehicle.global_position
	to.y = 0.0
	var fwd := vehicle.global_basis.z
	fwd.y = 0.0
	var angle := fwd.signed_angle_to(to, Vector3.UP)
	if _recover(delta, angle):
		return

	# Ease off before the apex. Only use the brake when well over target
	# speed or facing away from the course, so we don't reverse on a bend.
	var turn := clampf(absf(_bend) / 1.25, 0.0, 1.0)
	var cruise := vehicle.top_speed_kmh * vehicle.speed_mult * vehicle.candy_mult() / 3.6
	var limit := cruise * (1.0 - turn * vehicle.turn_in_seconds)
	if _traffic and not _sprint:
		limit *= 0.80
	if absf(angle) > 0.8:
		limit *= 0.64
	vehicle.input_brake = 0.0
	vehicle.input_throttle = clampf((limit - speed) * 2.0 + 0.45, 0.0, 1.0)
	if not _sprint and speed > maxf(limit * 1.32, 1.4) and (absf(angle) > 0.62 or _traffic):
		vehicle.input_brake = 0.40
		vehicle.input_throttle = 0.0
	var steer := clampf(angle * 2.05, -1.0, 1.0)
	_drift_cooldown = maxf(0.0, _drift_cooldown - delta)
	if vehicle.input_drift:
		if angle * _drift_turn < 0.055 or _bend * _drift_turn < 0.16 or vehicle.input_brake > 0.0:
			vehicle.input_drift = false
			_drift_cooldown = 0.7
		else:
			# The tail swings out on its own. Don't over-correct with full lock.
			steer = _drift_turn * clampf(absf(angle) * 0.90, 0.145, 0.65)
	elif _drift_cooldown <= 0.0 and absf(_bend) > 0.60 and angle * signf(_bend) > 0.16 \
			and speed > 3.0 and not _traffic and vehicle.input_brake == 0.0:
		if randf() < nitro_chance:
			vehicle.input_drift = true
			_drift_turn = signf(_bend)
		else:
			_drift_cooldown = 1.1
	vehicle.input_steer = move_toward(vehicle.input_steer, steer, delta * 6.5)
	_think_item(delta)
	_think_nitro(delta, angle)
	if vehicle.riding:
		_ride_time -= delta
		if _ride_time <= 0.0 or turn > 0.15 or _traffic:
			vehicle.input_hop = true
	elif vehicle.can_hop and turn < 0.08 and absf(angle) < 0.08 and not _traffic \
			and speed > cruise * 0.93 and randf() < hop_chance * delta:
		vehicle.input_hop = true
		_ride_time = randf_range(0.6, 1.1)


## Rate five lanes. A small lane-change cost prevents two carts repeatedly
## deciding to pass each other on the same side.
func _choose_lane(heading: Vector3, centre: Vector3, aim: float, speed: float) -> void:
	var left := Vector3.UP.cross(heading)
	var spacing := 1.82 if _sprint else 1.95
	var preferred := lerpf(_preferred_lane, signf(_bend) * spacing, clampf(absf(_bend) * 0.48, 0.0, 0.68))
	var scores := PackedFloat32Array()
	for i in 5:
		var lane := (i - 2) * spacing
		scores.append(absf(lane - preferred) * 0.32 + absf(lane - _desired_lane) * (0.46 if _sprint else 0.20))
	var traffic := get_tree().get_nodes_in_group("racers")
	traffic.append_array(get_tree().get_nodes_in_group("road_hazards"))
	for obj in traffic:
		if obj == vehicle or not obj is Node3D:
			continue
		var other := obj as DerbyVehicle
		var pos: Vector3 = obj.global_position
		var along := (pos - vehicle.global_position).dot(heading)
		if along < -0.8 or along > aim * 1.65 or pos.distance_squared_to(vehicle.global_position) > traffic_range * traffic_range:
			continue
		var vel := other.linear_velocity if other else Vector3.ZERO
		if obj is CharacterBody3D:
			vel = obj.velocity
		if other and along > 2.7 and vel.dot(heading) >= speed + 0.35:
			continue
		var predicted := pos + vel * clampf(along / maxf(speed, 1.0), 0.0, 0.65)
		var across := (predicted - centre).dot(left)
		var weight := (3.6 if other else 7.0) * clampf(1.2 - along / (aim * 1.8), 0.18, 1.0)
		for i in 5:
			var clearance := absf((i - 2) * spacing - across)
			scores[i] += weight * clampf(1.0 - clearance / 2.15, 0.0, 1.0)
	var best := 0
	for i in range(1, 5):
		if scores[i] < scores[best]:
			best = i
	_desired_lane = (best - 2) * spacing
	_traffic = scores[best] > 3.4


func _recover(delta: float, angle: float) -> bool:
	if _reverse_time > 0.0:
		_reverse_time -= delta
		vehicle.input_drift = false
		vehicle.input_nitro = false
		vehicle.input_throttle = 0.0
		vehicle.input_brake = 1.0
		vehicle.input_steer = -signf(angle)
		return true
	_stuck_time = _stuck_time + delta if vehicle.speed_kmh() < 1.5 else 0.0
	if _stuck_time > 1.35:
		_stuck_time = 0.0
		_reverse_time = 0.95 + vehicle.reverse_delay
	return false


## Fire the tank on a clear straight once it's fairly full, and let go for a
## bend, traffic or the last of the fuel.
func _think_nitro(delta: float, angle: float) -> void:
	var clear := not _traffic and absf(_bend) < 0.3 and absf(angle) < 0.2 and vehicle.input_brake == 0.0
	if vehicle.input_nitro:
		vehicle.input_nitro = clear and vehicle.nitro > 4.0
	elif clear and vehicle.nitro_tank_enabled and vehicle.boost_time <= 0.0 and vehicle.nitro > vehicle.nitro_capacity * 0.6:
		vehicle.input_nitro = randf() < tank_chance * delta


## Hang on to a fresh item for a moment, then use it when it makes sense.
func _think_item(delta: float) -> void:
	if vehicle.current_item == "" or vehicle.item_rolling or vehicle.locked:
		_item_wait = -1.0
		return
	if _item_wait < 0.0:
		_item_wait = randf_range(0.8, 3.5)
	_item_wait -= delta
	if _item_wait > 0.0:
		return
	var d := vehicle.rider as FredDriver
	var use := true
	match vehicle.current_item:
		"nitro":
			use = not _traffic and absf(_bend) < 0.28 and not vehicle.nitro_active
		"chainsaw_cane":
			use = _nearest_racer() < 5.5
		"prosthetic":
			# Fix yourself up, or lob the spare leg at someone close.
			use = d != null and (not d._loose.is_empty() or _nearest_racer() < 15.0)
		"painkillers":
			use = d != null and not d.shielded
	if use:
		vehicle.use_item()
	else:
		_item_wait = 0.5 # check again shortly


func _nearest_racer() -> float:
	var best := INF
	for other in get_tree().get_nodes_in_group("racers"):
		if other != vehicle and other.has_rider():
			best = minf(best, other.global_position.distance_to(vehicle.global_position))
	return best
