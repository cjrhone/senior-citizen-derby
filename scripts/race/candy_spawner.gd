extends Node3D
## Lines candy up along a track's racing line (Track/RacingLine), so any
## track with a racing line gets candy without placing it by hand. Runs of
## a few candies alternate between straight lines down the middle, lines
## off to either side and zig-zags. Added to the race by race_setup.gd.

const CANDY := preload("res://scripts/props/candy.gd")

@export var racing_line: Path3D
## Metres between the starts of two runs of candy.
@export var run_spacing := 26.0
## Candies per run, and metres between them.
@export var run_length := 5
@export var candy_gap := 2.2
## No candy this close (m) to the start/finish line.
@export var start_clearance := 14.0
## Height above the ground the candy floats at.
@export var hover := 0.75
@export var seed_value := 7


func _ready() -> void:
	if racing_line == null or racing_line.curve == null:
		return
	# Wait for the track's colliders so the ground rays hit something.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn()


func _spawn() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var curve := racing_line.curve
	var length := curve.get_baked_length()
	if length < start_clearance * 2.0:
		return
	var space := get_world_3d().direct_space_state
	var patterns := ["middle", "left", "zigzag", "right", "middle", "weave"]
	var start := start_clearance
	var run := 0
	while start + run_length * candy_gap < length - start_clearance:
		var pattern: String = patterns[run % patterns.size()]
		var side := rng.randf_range(1.4, 2.0)
		for i in run_length:
			var off := start + i * candy_gap
			var xf := _frame_at(curve, off, length)
			var lateral := 0.0
			match pattern:
				"left": lateral = side
				"right": lateral = -side
				"zigzag": lateral = side * (1.0 if i % 2 == 0 else -1.0)
				"weave": lateral = side * sin(float(i) / (run_length - 1) * PI * 2.0)
			var pos: Vector3 = xf.origin + xf.basis.x * lateral
			pos = _ground(space, pos) + Vector3.UP * hover
			var c := CANDY.new()
			c.name = "Candy%d_%d" % [run, i]
			add_child(c)
			c.global_position = pos
		start += run_spacing
		run += 1


## Global position and sideways axis of the racing line at a distance.
func _frame_at(curve: Curve3D, off: float, length: float) -> Transform3D:
	var p := racing_line.to_global(curve.sample_baked(fmod(off, length), true))
	var ahead := racing_line.to_global(curve.sample_baked(fmod(off + 1.0, length), true))
	var fwd := ahead - p
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	return Transform3D(Basis(right, Vector3.UP, -fwd), p)


func _ground(space: PhysicsDirectSpaceState3D, pos: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 4.0, pos + Vector3.DOWN * 6.0, GameManager.LAYER_WORLD)
	var hit := space.intersect_ray(q)
	return hit.position if hit else pos
