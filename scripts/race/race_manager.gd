class_name RaceManager
extends Node
## Countdown, checkpoints, laps, positions and respawning for every vehicle
## in the "racers" group (DerbyVehicle adds itself).

signal lap_changed(lap: int, total: int)
signal position_changed(place: int, total: int)
signal race_finished(place: int, time: float)
signal message(text: String)

@export var player: DerbyVehicle
## Parent node whose children are Checkpoint gates.
@export var checkpoints_root: Node3D
@export var laps_to_win := 3
## A one-way sprint (Slow Race hallway): the last checkpoint is the finish
## line instead of looping back to checkpoint 0.
@export var point_to_point := false
## Seconds after a knockout before automatically respawning. 0 = manual only.
@export var auto_respawn_delay := 3.0
## Side-by-side spacing of racers on the start line and when respawning.
@export var lane_spacing := 3.0
## Start grid rows (racers fill each row side by side, then the next row back).
@export var grid_rows := 1
## Gap between grid rows (m).
@export var row_spacing := 4.0
@export var countdown_seconds := 3
## Slow-motion when the player gets wiped out (0 = off).
@export var wipeout_slowmo := 0.3
@export var wipeout_slowmo_seconds := 0.6
## Slow-mo and action cam when a limb comes off near the player.
@export var limb_slowmo := 0.25
@export var limb_slowmo_seconds := 1.1
## Limb losses further than this (m) from the player don't trigger it.
@export var limb_cam_range := 18.0
## Seconds R must be held to respawn mid-race.
@export var respawn_hold_time := 0.8
## Seconds of being unable to move before the "hold R" prompt shows
## (and before an AI racer is respawned automatically).
@export var stuck_time := 2.0
## Title-screen demo: everyone is AI, no countdown, the race never ends and
## nothing listens to the player's keys.
@export var demo := false

class RacerState:
	var vehicle: DerbyVehicle
	var lap := 1
	var next := 1
	var last := 0
	var lane := 0.0
	var row := 0
	var respawn_timer := -1.0
	var stuck := 0.0
	var finished := false
	var finish_time := 0.0

var checkpoints: Array[Checkpoint] = []
var racers: Array[RacerState] = []
var race_time := 0.0
var started := false
var _finish_order: Array[DerbyVehicle] = []
var _last_place := 0
## 0..1 while R is held down (for the HUD).
var respawn_hold := 0.0
## True when the player can't get going and should hold R.
var player_stuck := false
var _hold_spent := false
var _since_killcam := 1000.0
var _slowmo_left := 0.0
var launch_window := false
var launch_progress := 0.0
var _pedal_released := false
var _music: AudioStreamPlayer
## Respawn checkpoints along the racing line (see RespawnPoints).
var respawn_points: RespawnPoints

const KNOCKOUT_LINES := {
	"crash": "BONK!",
	"landing": "Hip replacement incoming!",
	"flip": "Topsy-turvy!",
	"bail": "YEET!",
	"snag": "Lost grip!",
	"punch": "Knuckle sandwich!",
	"kick": "Booted off!",
	"can": "Souped!",
	"prune": "Prune-powered!",
	"blast": "AIRBORNE!",
	"bite": "Chomped!",
	"lance": "Jousted!",
	"leg": "Legged it!",
	"walker": "Walkered!",
	"topple": "TIMBER!",
	"crutch": "Crutched!",
	"mower": "Mulched!",
	"explode": "KABOOM!",
	"sliced": "SLICED!",
}

const LIMB_LINES := {
	"Arm": ["There goes an arm!", "Armed and... not anymore!", "Who needs two arms?"],
	"ForeArm": ["Lost a hand!", "Hand's off!", "Need a hand?"],
	"UpLeg": ["Leg's gone!", "One less pedal!", "That leg was a rental!"],
	"Leg": ["Lost a leg!", "Shin-dig!", "Kneed for speed!"],
	"Foot": ["Shoe and all!", "Footloose!", "Lost a shoe!"],
	"Head": ["Mind your head!", "Heads up!", "Head over wheels!"],
	"Spine1": ["Cut in half!", "Waist not, want not!", "Half off!"],
	"Half": ["Split down the middle!", "Two for the price of one!", "Halved!"],
}


func _ready() -> void:
	add_to_group("race_manager")
	if not demo:
		_music = AudioStreamPlayer.new()
		_music.name = "RaceMusic"
		_music.bus = Sfx.MUSIC
		var track := load("res://assets/audio/music/The Ringmaster's Escape.wav") as AudioStreamWAV
		track.loop_mode = AudioStreamWAV.LOOP_FORWARD
		track.loop_end = roundi(track.get_length() * track.mix_rate)
		_music.stream = track
		add_child(_music)
	for child in checkpoints_root.get_children():
		if child is Checkpoint:
			checkpoints.append(child)
			child.vehicle_entered.connect(_on_checkpoint)
	checkpoints.sort_custom(func(a, b): return a.index < b.index)
	var line := checkpoints_root.get_parent().get_node_or_null("RacingLine") as Path3D
	if line and line.curve:
		respawn_points = RespawnPoints.new()
		respawn_points.name = "RespawnPoints"
		add_child(respawn_points)
		respawn_points.setup(line, not point_to_point)

	var vehicles := get_tree().get_nodes_in_group("racers")
	for i in vehicles.size():
		var s := RacerState.new()
		s.vehicle = vehicles[i]
		var cols := ceili(vehicles.size() / float(maxi(grid_rows, 1)))
		var in_row := mini(cols, vehicles.size() - (i / cols) * cols)
		s.row = i / cols
		s.lane = (i % cols - (in_row - 1) * 0.5) * lane_spacing
		racers.append(s)
		s.vehicle.rider_ejected.connect(_on_rider_ejected.bind(s))
		for occupant in s.vehicle.get_riders():
			occupant.limb_lost.connect(_on_limb_lost.bind(s, occupant))
		s.vehicle.locked = true
	_start_race.call_deferred()


func _start_race() -> void:
	for s in racers:
		_respawn(s)
		s.vehicle.locked = true
	lap_changed.emit(1, laps_to_win)
	if demo:
		laps_to_win = 1000000
		started = true
		for s in racers:
			s.vehicle.locked = false
		return
	for i in range(countdown_seconds, 0, -1):
		message.emit(str(i))
		Sfx.play("grid_tick", null, -6.0, 0.0)
		if i == 1:
			var cue := create_tween()
			cue.tween_property(self, "launch_progress", 1.0, 0.64)
			await get_tree().create_timer(0.64, false).timeout
			launch_window = true
			# Sample the same window the HUD shows. A separate hold timer can
			# round up by a physics tick and reject the first green frame.
			_pedal_released = Input.get_action_strength("accelerate") < 0.65
			await get_tree().create_timer(0.36, false).timeout
		else:
			await get_tree().create_timer(1.0, false).timeout
	launch_window = false
	var launch := _pedal_released and player.player_controlled and player.nitro_enabled \
			and Input.get_action_strength("accelerate") >= 0.65 and not Input.is_action_pressed("brake")
	message.emit("PERFECT START!" if launch else "GO!")
	Sfx.play("grid_go", null, -5.0, 0.0)
	_music.play()
	started = true
	for s in racers:
		s.vehicle.locked = false
	if launch:
		player.add_boost(0.8)


func _physics_process(delta: float) -> void:
	if launch_window and Input.get_action_strength("accelerate") < 0.65:
		_pedal_released = true
	var real_delta := delta / maxf(Engine.time_scale, 0.01)
	_since_killcam += real_delta
	if _slowmo_left > 0.0:
		_slowmo_left -= real_delta
		if _slowmo_left <= 0.0:
			Engine.time_scale = 1.0
	# Freeze each driver's time at the line. Keep the clock running for
	# the rest of the field while the player looks at the results.
	if started and _finish_order.size() < racers.size():
		race_time += delta
		if _music and not player.finished:
			# Let the hit and the cutaway sound through without changing tempo.
			var duck := -9.0 if _slowmo_left > 0.0 else 0.0
			_music.volume_db = move_toward(_music.volume_db, duck, real_delta * (65.0 if duck < 0.0 else 20.0))
	for s in racers:
		if s.respawn_timer >= 0.0:
			s.respawn_timer -= delta
			if s.respawn_timer < 0.0:
				_respawn(s)
	_update_stuck(delta)
	if demo:
		return
	if Input.is_action_just_pressed("respawn") and _state(player).finished:
		get_tree().reload_current_scene()
	elif Input.is_action_pressed("respawn") and started and not _state(player).finished and not _hold_spent:
		respawn_hold = minf(respawn_hold + delta / respawn_hold_time, 1.0)
		if respawn_hold >= 1.0:
			_hold_spent = true
			respawn_hold = 0.0
			_respawn(_state(player))
	else:
		respawn_hold = 0.0
		if not Input.is_action_pressed("respawn"):
			_hold_spent = false
	var place := get_place(player)
	if place != _last_place:
		_last_place = place
		position_changed.emit(place, racers.size())


func get_place(vehicle: DerbyVehicle) -> int:
	var sorted := get_standings()
	for i in sorted.size():
		if sorted[i].vehicle == vehicle:
			return i + 1
	return 0


## Every racer, leader first.
func get_standings() -> Array[RacerState]:
	var sorted: Array[RacerState] = racers.duplicate()
	sorted.sort_custom(func(a, b): return _progress(a) > _progress(b))
	return sorted


## Laps completed as a float (e.g. 1.5 = halfway round lap 2). Used by the AI
## to rubber-band against the player.
func progress_of(vehicle: DerbyVehicle) -> float:
	var s := _state(vehicle)
	if s == null or checkpoints.is_empty():
		return 0.0
	if s.finished:
		return 1.0 if point_to_point else float(laps_to_win)
	var sections := checkpoints.size() - 1 if point_to_point else checkpoints.size()
	return _progress(s) / maxi(sections, 1)


func _progress(s: RacerState) -> float:
	if s.finished:
		return 1000000.0 - _finish_order.find(s.vehicle)
	var n := checkpoints.size()
	var passed := (s.lap - 1) * n + s.last
	var from := checkpoints[s.last].global_position
	var to := checkpoints[s.next].global_position
	var seg := maxf(from.distance_to(to), 0.1)
	var frac := clampf(1.0 - s.vehicle.global_position.distance_to(to) / seg, 0.0, 1.0)
	return passed + frac


func _state(vehicle: DerbyVehicle) -> RacerState:
	for s in racers:
		if s.vehicle == vehicle:
			return s
	return null


## Spot racers that can't move: no hands, or pinned in place.
func _update_stuck(delta: float) -> void:
	player_stuck = false
	if not started:
		return
	for s in racers:
		var v := s.vehicle
		if s.finished or not v.has_rider() or v.locked:
			s.stuck = 0.0
			continue
		var trying := v.input_throttle > 0.3 or v.input_drift
		var cant := v.rider.get_mobility() < 0.3 or (trying and v.speed_kmh() < 1.5)
		s.stuck = s.stuck + delta if cant else 0.0
		if v == player and not demo:
			player_stuck = s.stuck > stuck_time or v.rider.get_mobility() < 0.3
		elif s.stuck > stuck_time * 1.5:
			_respawn(s)


func _respawn(s: RacerState) -> void:
	if s.vehicle == player and not demo:
		end_slowmo()
	s.respawn_timer = -1.0
	s.stuck = 0.0
	if checkpoints.is_empty():
		return
	var xform := checkpoints[s.last].get_respawn_transform()
	if respawn_points and started:
		xform = respawn_points.transform_for(s.vehicle, xform)
	# Stay near the racing line mid-race (the full start-grid spread can
	# put the outside lanes in a hedge).
	xform.origin += xform.basis.x * (clampf(s.lane, -2.5, 2.5) if started else s.lane)
	if not started:
		xform.origin -= xform.basis.z * s.row * row_spacing # start grid: back rows
	s.vehicle.respawn_at(xform)
	# Mid-race: a nurse gives them a push and a few seconds' immunity.
	if started and not s.finished:
		HallNurse.escort_racer(s.vehicle)


func player_finished() -> bool:
	var s := _state(player)
	return s != null and s.finished


func _on_rider_ejected(reason: String, s: RacerState) -> void:
	if s.vehicle == player and not demo:
		message.emit(KNOCKOUT_LINES.get(reason, "Oof!"))
		if reason != "bail" and GameManager.setting("wipeout_slowmo"):
			_slowmo(wipeout_slowmo, wipeout_slowmo_seconds)
	if auto_respawn_delay > 0.0:
		s.respawn_timer = auto_respawn_delay


func _on_limb_lost(limb: String, s: RacerState, occupant: DerbyDriver) -> void:
	if demo or player_finished():
		return # The title screen's director camera does its own thing.
	# Only make a fuss when it's the player's limb, or the player tore it off.
	var by_player := false
	var d := occupant as FredDriver
	if d and is_instance_valid(player) and d.blame() == player:
		by_player = true
	if s.vehicle != player and not by_player:
		return
	if s.vehicle == player:
		var part := limb.trim_prefix("Left").trim_prefix("Right")
		var lines: Array = LIMB_LINES.get(part, ["Oof!"])
		message.emit(lines.pick_random())
	else:
		message.emit(["Tore it clean off!", "%s's coming apart!" % s.vehicle.racer_name, "Some assembly required!"].pick_random())
	# Brief slow-mo action cam on the flying limb, as often as the player's
	# killcam setting allows.
	var level: Dictionary = GameManager.KILLCAM_LEVELS[clampi(int(GameManager.setting("killcam")), 0, GameManager.KILLCAM_LEVELS.size() - 1)]
	if player.global_position.distance_to(s.vehicle.global_position) > limb_cam_range:
		return
	if limb_slowmo_seconds <= 0.0 or randf() >= level["chance"] or _since_killcam < level["cooldown"]:
		return
	var cam := get_viewport().get_camera_3d()
	var node := occupant.get_limb_node(limb)
	if cam and cam.has_method("action_shot") and node and not cam.in_action_shot():
		_since_killcam = 0.0
		cam.action_shot(node, limb_slowmo_seconds, s.vehicle)
		Sfx.play("cutaway", null, -5.0, 0.02)
		_slowmo(limb_slowmo, limb_slowmo_seconds)


func _slowmo(scale: float, seconds: float) -> void:
	if scale <= 0.0 or seconds <= 0.0:
		return
	# A knockout and a dismemberment can happen on the same tick. Keep
	# a single pause-aware clock so one never cuts the other short.
	Engine.time_scale = minf(Engine.time_scale, scale)
	_slowmo_left = maxf(_slowmo_left, seconds)


func end_slowmo() -> void:
	if _slowmo_left > 0.0:
		Engine.time_scale = 1.0
		_slowmo_left = 0.0


func _exit_tree() -> void:
	end_slowmo()


func _on_checkpoint(cp: Checkpoint, v: DerbyVehicle) -> void:
	var s := _state(v)
	if s == null or s.finished or not started or not v.has_rider():
		return
	if cp.index != checkpoints[s.next].index:
		return
	s.last = s.next
	s.next = (s.next + 1) % checkpoints.size()
	if point_to_point:
		if s.last == checkpoints.size() - 1:
			s.lap += 1
			_finish(s)
		return
	if s.last != 0:
		return
	s.lap += 1
	if s.lap > laps_to_win:
		_finish(s)
	elif v == player:
		lap_changed.emit(s.lap, laps_to_win)
		message.emit("Final lap!" if s.lap == laps_to_win else "Lap %d" % s.lap)


func _finish(s: RacerState) -> void:
	if s.finished:
		return
	var v := s.vehicle
	s.finished = true
	s.finish_time = race_time
	_finish_order.append(v)
	v.finish_race()
	var place := _finish_order.size()
	if v == player:
		end_slowmo()
		if _music:
			var fade := create_tween()
			fade.tween_property(_music, "volume_db", -45.0, 0.75)
			fade.tween_callback(_music.stop)
		Sfx.play("fanfare", null, -2.0, 0.0)
		race_finished.emit(place, race_time)
	else:
		message.emit("%s finished %s!" % [v.racer_name, ordinal(place)])


static func ordinal(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		match n % 10:
			1: suffix = "st"
			2: suffix = "nd"
			3: suffix = "rd"
	return "%d%s" % [n, suffix]


static func format_time(t: float) -> String:
	return "%d:%05.2f" % [floori(t / 60.0), fmod(t, 60.0)]
