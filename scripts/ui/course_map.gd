class_name CourseMap
extends Panel
## The course seen from above, with every racer's face where they are on it
## right now. Built from Track/RacingLine, so any track with a racing line
## gets a map. The player has a gold ring and is always drawn on top.

const UI := preload("res://scripts/ui/derby_style.gd")
const RacerStats := preload("res://scripts/characters/racer_stats.gd")
## The biggest the course itself is drawn (px), inside MARGIN of padding.
const LOOP_SIZE := Vector2(300, 210)
const SPRINT_SIZE := Vector2(120, 320)
const MARGIN := 27.0
const FACE := 13.0
const PLAYER_FACE := 18.0

var _race: RaceManager
var _line: Path3D
var _half_width := 10.0
var _scale := 1.0
var _middle := Vector2.ZERO # centre of the course, in map metres
var _flip := 1.0
var _course := PackedVector2Array()
var _faces := {} # DerbyVehicle -> Texture2D
var _dots: Control
var _t := 0.0


## Returns false if this track has no racing line to draw.
func setup(race: RaceManager) -> bool:
	_race = race
	var track := race.checkpoints_root.get_parent()
	_line = track.get_node_or_null("RacingLine") as Path3D
	if _line == null or _line.curve == null or _line.curve.point_count < 2:
		return false
	var decor := track.get_node_or_null("Decor")
	if decor and "half_width" in decor:
		_half_width = decor.half_width
	# A sprint runs up the map, from the start at the bottom to the finish.
	_flip = -1.0 if race.point_to_point else 1.0
	var from := 0.0
	var to := _line.curve.get_baked_length()
	if race.point_to_point:
		# The racing line overshoots the finish. Stop the map at the line.
		var gates := race.checkpoints
		from = _offset_of(gates[0].global_position)
		to = _offset_of(gates[-1].global_position)
	var metres := PackedVector2Array()
	var n := maxi(ceili((to - from) / 1.5), 2)
	for i in n + 1:
		metres.append(_flat(_line.to_global(_line.curve.sample_baked(lerpf(from, to, float(i) / n)))))
	var bounds := Rect2(metres[0], Vector2.ZERO)
	for p in metres:
		bounds = bounds.expand(p)
	bounds = bounds.grow(_half_width)
	var room := SPRINT_SIZE if race.point_to_point else LOOP_SIZE
	_scale = minf(room.x / bounds.size.x, room.y / bounds.size.y)
	_middle = bounds.get_center()
	custom_minimum_size = bounds.size * _scale + Vector2.ONE * MARGIN * 2.0
	size = custom_minimum_size
	for p in metres:
		_course.append(_place(p))
	add_theme_stylebox_override("panel", UI.box(UI.PANEL, 14))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s in race.racers:
		_faces[s.vehicle] = GameManager.portrait_for(RacerStats.id_for(s.vehicle.rider))
	# The faces move every frame. The course underneath is drawn only once.
	_dots = Control.new()
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dots.draw.connect(_draw_racers)
	add_child(_dots)
	return true


func _offset_of(pos: Vector3) -> float:
	return _line.curve.get_closest_offset(_line.to_local(pos))


func _flat(pos: Vector3) -> Vector2:
	return Vector2(pos.x, pos.z) * _flip


func _place(metres: Vector2) -> Vector2:
	return (metres - _middle) * _scale + size * 0.5


## Where a spot in the world is on the map, kept inside the panel.
func map_point(pos: Vector3) -> Vector2:
	return _place(_flat(pos)).clamp(Vector2.ONE * PLAYER_FACE, size - Vector2.ONE * PLAYER_FACE)


func _process(delta: float) -> void:
	if _dots and is_visible_in_tree():
		_t += delta / maxf(Engine.time_scale, 0.01)
		_dots.queue_redraw()


func _draw() -> void:
	if _course.is_empty():
		return
	var road := _half_width * _scale
	for layer in [[road + 3.0, UI.PAPER], [road, Color("5a4a6b")]]:
		for p in _course:
			draw_circle(p, layer[0], layer[1], true, -1.0, true)
	# Chequered line at the start/finish (at the top of a sprint).
	var i := _course.size() - 2 if _race.point_to_point else 0
	var way := (_course[i + 1] - _course[i]).normalized()
	var across := way.orthogonal()
	var cell := road / 3.0
	for row in 2:
		for k in 6:
			var c := _course[i] + across * (k - 2.5) * cell + way * (row - 0.5) * cell
			draw_set_transform(c, way.angle())
			draw_rect(Rect2(Vector2.ONE * cell * -0.5, Vector2.ONE * cell), UI.PAPER if (k + row) % 2 else UI.INK)
	draw_set_transform(Vector2.ZERO)
	if _race.point_to_point:
		return
	# Which way round: arrowheads down the middle of the road.
	var gap := _course.size() / 6
	for k in range(gap / 2, _course.size() - 1, gap):
		var d := (_course[k + 1] - _course[k]).normalized() * minf(road * 0.7, 9.0)
		draw_colored_polygon(PackedVector2Array([_course[k] + d, _course[k] - d * 0.6 + d.orthogonal(), _course[k] - d * 0.6 - d.orthogonal()]), Color(UI.GOLD, 0.55))


func _draw_racers() -> void:
	var order := _race.get_standings()
	order.reverse() # leaders over the pack
	for s in order:
		if s.vehicle != _race.player:
			_face(s.vehicle, FACE, UI.PAPER)
	if is_instance_valid(_race.player):
		_face(_race.player, PLAYER_FACE + sin(_t * 5.0) * 0.8, UI.GOLD)


func _face(v: DerbyVehicle, radius: float, ring: Color) -> void:
	var at := map_point(v.get_global_transform_interpolated().origin)
	var out := not v.has_rider()
	_dots.draw_circle(at, radius + 3.0, UI.INK, true, -1.0, true)
	_dots.draw_circle(at, radius + 2.0, ring.darkened(0.5) if out else ring, true, -1.0, true)
	var tex: Texture2D = _faces.get(v)
	if tex == null:
		_dots.draw_circle(at, radius, UI.PINK, true, -1.0, true)
		return
	# Cut the portrait into a circle. Atlas portraits need their own corner
	# of the sheet, as polygons ignore AtlasTexture regions.
	var region := Rect2(Vector2.ZERO, tex.get_size())
	if tex is AtlasTexture:
		region = tex.region
		tex = tex.atlas
	var shape := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 24:
		var d := Vector2.from_angle(TAU * i / 24.0)
		shape.append(at + d * radius)
		uvs.append((region.get_center() + d * region.size * 0.5) / tex.get_size())
	_dots.draw_colored_polygon(shape, Color(0.45, 0.4, 0.5) if out else Color.WHITE, uvs, tex)
