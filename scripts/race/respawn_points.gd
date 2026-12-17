class_name RespawnPoints
extends Node3D
## Respawn checkpoints every `spacing` metres along the track's racing line.
## Each racer remembers the last one they passed (in order, so cutting across
## doesn't count), and a wiped-out racer comes back there instead of at the
## last big lap gate. A floor stripe marks each one and flashes green when the
## player passes it.
## Created by RaceManager when the track has a Track/RacingLine.

@export var spacing := 22.0
## Racers further than this from the racing line don't tick checkpoints off.
@export var max_side := 9.0

var line: Path3D
var _offsets: Array[float] = []
var _stripes: Array[MeshInstance3D] = []
var _passed := {} # vehicle instance id -> index of last point passed
var _loop := true
var _flash_mat: StandardMaterial3D
var _stripe_mat: StandardMaterial3D


func setup(racing_line: Path3D, looping: bool) -> void:
	line = racing_line
	_loop = looping
	var length := line.curve.get_baked_length()
	var n := maxi(int(length / spacing), 2)
	var step := length / n
	for i in n:
		_offsets.append(i * step)
	_stripe_mat = StandardMaterial3D.new()
	_stripe_mat.albedo_color = Color(1.0, 0.85, 0.2, 0.55)
	_stripe_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stripe_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat = _stripe_mat.duplicate()
	_flash_mat.albedo_color = Color(0.3, 1.0, 0.45, 0.8)
	_build_stripes.call_deferred()


func _physics_process(_delta: float) -> void:
	if line == null:
		return
	var rm := get_parent() as RaceManager
	if rm == null or not rm.started:
		return
	for s in rm.racers:
		var v := s.vehicle
		if not is_instance_valid(v) or not v.has_rider() or s.finished:
			continue
		var id := v.get_instance_id()
		var i := _index_at(v.global_position)
		if i < 0:
			continue
		if not _passed.has(id):
			_passed[id] = i
			continue
		var last: int = _passed[id]
		var n := _offsets.size()
		var ahead := (i - last + n) % n if _loop else i - last
		# Only step forward one or two points at a time (no shortcuts, no
		# going backwards), wrapping round on looping tracks.
		if ahead == 1 or ahead == 2:
			_passed[id] = i
			if v == rm.player and not rm.demo:
				_flash(i)


## Where to put a racer that's respawning, or `fallback` if they haven't
## passed a point yet.
func transform_for(v: DerbyVehicle, fallback: Transform3D) -> Transform3D:
	var id := v.get_instance_id()
	if line == null or not _passed.has(id):
		return fallback
	return _point_transform(_passed[id], fallback.origin.y)


func forget(v: DerbyVehicle) -> void:
	_passed.erase(v.get_instance_id())


func _index_at(pos: Vector3) -> int:
	var local := line.to_local(pos)
	var off := line.curve.get_closest_offset(local)
	var on_line := line.to_global(line.curve.sample_baked(off))
	if Vector2(on_line.x - pos.x, on_line.z - pos.z).length() > max_side:
		return -1
	var i := 0
	for k in _offsets.size():
		if _offsets[k] <= off + 0.5:
			i = k
	return i


func _point_transform(i: int, fallback_y: float) -> Transform3D:
	var c := line.curve
	var off := _offsets[i]
	var p := line.to_global(c.sample_baked(off))
	var ahead := line.to_global(c.sample_baked(minf(off + 2.0, c.get_baked_length())))
	if off + 2.0 > c.get_baked_length():
		ahead = p + (p - line.to_global(c.sample_baked(off - 2.0)))
	var fwd := ahead - p
	fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = Vector3.BACK
	var basis := Basis.looking_at(fwd.normalized(), Vector3.UP, true)
	# Drop onto whatever floor is there (stairs, ramps), from just under a ceiling.
	var y := fallback_y
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 20.0, GameManager.LAYER_WORLD)
	var hit := space.intersect_ray(q)
	if hit:
		y = hit.position.y + 0.6
	return Transform3D(basis, Vector3(p.x, y, p.z))


func _build_stripes() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(5.0, 0.02, 0.5)
	for i in _offsets.size():
		if i == 0:
			_stripes.append(null) # the start line is already marked
			continue
		var t := _point_transform(i, 0.6)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _stripe_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_transform = Transform3D(t.basis, t.origin - Vector3.UP * 0.58)
		_stripes.append(mi)


func _flash(i: int) -> void:
	if i >= _stripes.size() or _stripes[i] == null:
		return
	var mi := _stripes[i]
	mi.material_override = _flash_mat
	Sfx.play("checkpoint", null, -10.0, 0.0)
	get_tree().create_timer(1.2).timeout.connect(func():
		if is_instance_valid(mi):
			mi.material_override = _stripe_mat)
