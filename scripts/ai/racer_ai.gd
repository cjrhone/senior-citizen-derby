class_name RacerAI
extends Node
## Drives the parent DerbyVehicle by following a Path3D racing line.
## Add as a child of an AI vehicle (with player_controlled off).

@export var racing_line: Path3D
## How far ahead along the line (metres) to aim.
@export var look_ahead := 7.0
## Multiplier on the cart's top speed. Below 1 makes the AI easier.
@export_range(0.5, 1.2) var skill := 0.95
## Chance per second to hop on the cart on a straight.
@export var hop_chance := 0.35
## Catch-up: speed bonus/penalty per lap the AI is behind/ahead of the
## player (capped at +/-15%). 0 turns it off.
@export var rubber_band := 0.5
## How keen the AI is to drift into corners (and get the drift boost).
@export var nitro_chance := 0.8
var _drift_hold := 1.0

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


func _rubber_band() -> void:
	if _race == null:
		_race = get_tree().get_first_node_in_group("race_manager") as RaceManager
	if rubber_band <= 0.0 or _race == null or _race.player == null or _race.player == vehicle:
		return
	var gap := _race.progress_of(_race.player) - _race.progress_of(vehicle)
	vehicle.top_speed_kmh = _base_top_speed * (1.0 + clampf(gap * rubber_band, -0.15, 0.15))


func _physics_process(delta: float) -> void:
	if racing_line == null or not vehicle.has_rider():
		return
	_rubber_band()
	var curve := racing_line.curve
	var length := curve.get_baked_length()
	var local := racing_line.to_local(vehicle.global_position)
	var offset := curve.get_closest_offset(local)
	var target := racing_line.to_global(curve.sample_baked(fmod(offset + look_ahead, length), true))
	var to := target - vehicle.global_position
	to.y = 0.0
	var fwd := vehicle.global_basis.z
	fwd.y = 0.0
	var angle := fwd.signed_angle_to(to, Vector3.UP) # + = target is to the left

	vehicle.input_steer = clampf(angle * 2.5, -1.0, 1.0)
	vehicle.input_throttle = 1.0 if absf(angle) < 0.5 else 0.6
	vehicle.input_brake = 0.0

	# Drift through corners, let go on the way out for the boost.
	if vehicle.input_drift:
		# Hold until the planned charge is reached and the car points down the line.
		var charged: bool = vehicle.drifting and vehicle.drift_time >= _drift_hold
		if (vehicle.drifting and (charged and absf(angle) < 0.3 or vehicle.drift_time > 2.6)) \
				or (not vehicle.drifting and absf(angle) < 0.1):
			vehicle.input_drift = false
	elif absf(angle) > 0.2 and randf() < nitro_chance * delta * 4.0:
		vehicle.input_drift = true
		_drift_hold = randf_range(0.7, 2.4)

	_think_item(delta)

	# Hop on for a short coast on straights, then hop off to push again.
	if vehicle.riding:
		_ride_time -= delta
		if _ride_time <= 0.0 or absf(angle) > 0.35:
			vehicle.input_hop = true
	elif absf(angle) < 0.08 and vehicle.speed_kmh() > vehicle.top_speed_kmh * vehicle.speed_mult * 0.9 and randf() < hop_chance * delta:
		vehicle.input_hop = true
		_ride_time = randf_range(0.8, 1.6)

	# Unstick: back up with the wheel turned the other way.
	if _reverse_time > 0.0:
		_reverse_time -= delta
		vehicle.input_throttle = 0.0
		vehicle.input_brake = 1.0
		vehicle.input_steer = -signf(angle)
		return
	if vehicle.speed_kmh() < 1.5 and not vehicle.locked and not vehicle.finished:
		_stuck_time += delta
		if _stuck_time > 1.5:
			_stuck_time = 0.0
			_reverse_time = 1.0
	else:
		_stuck_time = 0.0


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
		"prosthetic":
			# Fix yourself up, or lob the spare leg at someone close.
			use = d != null and (not d._loose.is_empty() or _nearest_racer() < 15.0)
		"airborne":
			use = _nearest_racer() < 3.5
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
