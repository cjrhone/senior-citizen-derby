class_name Sfx
extends RefCounted
## Tiny sound helper. Sfx.play("punch", position) fires a one-shot; leave
## the position out for a flat 2D sound. Sounds live in res://assets/sfx/
## as <name>.wav, so swapping in better sounds is just replacing files.

const DIR := "res://assets/sfx/"

static var _cache := {}


static func get_stream(sound: String, looping := false) -> AudioStream:
	var key := sound + ("_loop" if looping else "")
	if _cache.has(key):
		return _cache[key]
	var path := DIR + sound + ".wav"
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStream = load(path)
	if looping and s is AudioStreamWAV:
		var w := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
		s = w
	_cache[key] = s
	return s


## One-shot. at: world position (Vector3) for 3D, or null for 2D.
static func play(sound: String, at: Variant = null, volume_db := 0.0, pitch_jitter := 0.08) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var stream := get_stream(sound)
	if stream == null:
		return
	var player: Node
	if at is Vector3:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = stream
		p3.volume_db = volume_db
		p3.unit_size = 10.0
		p3.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
		tree.root.add_child(p3)
		p3.global_position = at
		p3.finished.connect(p3.queue_free)
		p3.play()
		player = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.stream = stream
		p2.volume_db = volume_db
		p2.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
		tree.root.add_child(p2)
		p2.finished.connect(p2.queue_free)
		p2.play()
		player = p2
	# Safety net in case "finished" never fires (e.g. dummy audio driver).
	tree.create_timer(stream.get_length() + 0.5, true, false, true).timeout.connect(player.queue_free)


## A looping 3D sound attached to a node (saw blades, jet engines).
static func make_loop(sound: String, parent: Node3D, volume_db := 0.0, unit_size := 6.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = get_stream(sound, true)
	p.volume_db = volume_db
	p.unit_size = unit_size
	parent.add_child(p)
	return p
