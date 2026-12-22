extends Node
## Local feedback only. Eleven extra rolling loops would mask the opponents'
## direction and the player's grip changes.
const RacerStats := preload("res://scripts/characters/racer_stats.gd")

var _ride: DerbyVehicle
var _wheels: AudioStreamPlayer3D
var _tires: AudioStreamPlayer3D
var _motorized := false


func _ready() -> void:
	_ride = get_parent() as DerbyVehicle
	var id := RacerStats.id_for(_ride.rider)
	_motorized = id in ["stan", "sid", "golf", "merle"]
	if id not in ["wilma", "clyde"]:
		_wheels = _loop("scooter_motor" if _motorized else "casters")
	_tires = _loop("tire_scrub")


func _loop(sound: String) -> AudioStreamPlayer3D:
	var p := Sfx.make_loop(sound, _ride, -60.0, 9.0)
	p.bus = Sfx.MOTORS
	return p


func _physics_process(delta: float) -> void:
	var speed := absf(_ride.forward_speed())
	var rolling := _ride.has_rider() and _ride.is_grounded() and not _ride.locked
	var ratio := clampf(speed * 3.6 / _ride.top_speed_kmh, 0.0, 1.45)
	if _wheels:
		var level := -60.0
		if rolling and speed > 0.22:
			level = lerpf(-31.0, -17.0 if _motorized else -14.0, minf(ratio, 1.0))
			if _ride.nitro_active:
				level -= 6.0
		var load_pitch := _ride.input_throttle * 0.07 if _motorized else 0.0
		_fade(_wheels, level, 0.61 + ratio * 0.61 + load_pitch, delta)
	var slide := absf(_ride.linear_velocity.dot(_ride.global_basis.x))
	var skid := maxf(slide * 0.36, _ride.input_brake * ratio)
	if _ride.drifting:
		skid = maxf(skid, 0.55 + _ride.drift_tier() * 0.1)
	var scrub := -60.0
	if rolling and skid > 0.28 and _ride.speed_kmh() > 3.0:
		scrub = lerpf(-22.0, -10.0, minf(skid, 1.0))
	_fade(_tires, scrub, 0.74 + ratio * 0.31, delta)


func _fade(p: AudioStreamPlayer3D, db: float, pitch: float, delta: float) -> void:
	if not p.playing and db > -60.0:
		p.play()
	p.volume_db = move_toward(p.volume_db, db, delta * (245.0 if db > p.volume_db else 152.0))
	p.pitch_scale = lerpf(p.pitch_scale, pitch, 1.0 - exp(-10.0 * delta))
	if p.playing and p.volume_db <= -59.0:
		p.stop()
