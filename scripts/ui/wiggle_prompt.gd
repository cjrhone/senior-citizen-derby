class_name WigglePrompt
extends Control
## "Mash left/right" button prompt for shake-offs (dog bites, nurse grabs,
## dentures). Keyboard: A and D keycaps with arrows that wiggle and flash in
## turn. Gamepad: a left stick that flicks side to side. Switches to whichever
## device the player touched last.
##
## Set follow to a CanvasItem and the prompt shows and hides with it.

var follow: CanvasItem
var gamepad := false

var _t := 0.0
var _keys: Control
var _key_a: Panel
var _key_d: Panel
var _arrow_l: Control
var _arrow_r: Control
var _pad: Control
var _knob: Panel
var _pad_arrow_l: Control
var _pad_arrow_r: Control

const KEY_SIZE := Vector2(56, 56)
const IDLE_COL := Color(0.95, 0.95, 0.95)
const HOT_COL := Color(1.0, 0.82, 0.25)


func _ready() -> void:
	custom_minimum_size = Vector2(300, 74)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	gamepad = not Input.get_connected_joypads().is_empty()
	_build_keys()
	_build_pad()
	visible = false


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		gamepad = false
	elif event is InputEventJoypadButton:
		gamepad = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.4:
		gamepad = true


func _process(delta: float) -> void:
	if follow:
		visible = follow.visible
	if not visible:
		_t = 0.0
		return
	_t += delta
	_keys.visible = not gamepad
	_pad.visible = gamepad
	# Flip side ~6 times a second, with a little ease so it reads as a wiggle.
	var s := sin(_t * TAU * 3.0)
	var left := s > 0.0
	var w := signf(s) * pow(absf(s), 0.5)
	var c := size * 0.5
	if not gamepad:
		_keys.position = Vector2(c.x - _keys.size.x * 0.5 - w * 10.0, c.y - _keys.size.y * 0.5)
		_press(_key_a, left)
		_press(_key_d, not left)
		_arrow_l.modulate = HOT_COL if left else Color(1, 1, 1, 0.45)
		_arrow_r.modulate = HOT_COL if not left else Color(1, 1, 1, 0.45)
		_arrow_l.position.x = 66 - (8.0 if left else 0.0)
		_arrow_r.position.x = 128 + (8.0 if not left else 0.0)
	else:
		_pad.position = Vector2(c.x - _pad.size.x * 0.5, c.y - _pad.size.y * 0.5)
		_knob.position.x = _pad.size.x * 0.5 - _knob.size.x * 0.5 - w * 16.0
		_pad_arrow_l.modulate = HOT_COL if left else Color(1, 1, 1, 0.45)
		_pad_arrow_r.modulate = HOT_COL if not left else Color(1, 1, 1, 0.45)


func _press(key: Panel, down: bool) -> void:
	var sb := key.get_theme_stylebox("panel") as StyleBoxFlat
	sb.bg_color = HOT_COL if down else IDLE_COL
	sb.shadow_offset = Vector2(0, 1 if down else 5)
	key.position.y = 4.0 if down else 0.0


# --- Build --------------------------------------------------------------------

func _build_keys() -> void:
	_keys = Control.new()
	_keys.size = Vector2(250, 64)
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_keys)
	_key_a = _keycap("A", Vector2(0, 0))
	_key_d = _keycap("D", Vector2(194, 0))
	_arrow_l = _arrow(-1.0, Vector2(66, 6))
	_arrow_r = _arrow(1.0, Vector2(128, 6))
	_keys.add_child(_arrow_l)
	_keys.add_child(_arrow_r)


func _keycap(letter: String, pos: Vector2) -> Panel:
	var p := Panel.new()
	p.size = KEY_SIZE
	p.position = pos
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = IDLE_COL
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.1, 0.1, 0.12)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(0, 5)
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = letter
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.add_theme_font_size_override("font_size", 32)
	l.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	p.add_child(l)
	_keys.add_child(p)
	return p


## A chunky triangle arrow (drawn, so it doesn't depend on font glyphs).
func _arrow(dir: float, pos: Vector2) -> Control:
	var c := Control.new()
	c.position = pos
	c.size = Vector2(40, 44)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pts := func(grow: float) -> PackedVector2Array:
		var tip := 20.0 + dir * (18.0 + grow)
		var back := 20.0 - dir * (14.0 + grow)
		return PackedVector2Array([Vector2(tip, 22), Vector2(back, 22 - 18 - grow), Vector2(back, 22 + 18 + grow)])
	var outline := Polygon2D.new()
	outline.polygon = pts.call(4.0)
	outline.color = Color.BLACK
	c.add_child(outline)
	var fill := Polygon2D.new()
	fill.polygon = pts.call(0.0)
	c.add_child(fill)
	return c


func _build_pad() -> void:
	_pad = Control.new()
	_pad.size = Vector2(220, 70)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pad)
	# Stick well.
	var base := Panel.new()
	base.size = Vector2(70, 70)
	base.position = Vector2(75, 0)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.15, 0.15, 0.18, 0.9)
	sb.set_corner_radius_all(35)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.85, 0.85, 0.85)
	base.add_theme_stylebox_override("panel", sb)
	_pad.add_child(base)
	# Thumb knob with an "L".
	_knob = Panel.new()
	_knob.size = Vector2(44, 44)
	_knob.position = Vector2(88, 13)
	_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kb := StyleBoxFlat.new()
	kb.bg_color = IDLE_COL
	kb.set_corner_radius_all(22)
	kb.set_border_width_all(3)
	kb.border_color = Color(0.1, 0.1, 0.12)
	_knob.add_theme_stylebox_override("panel", kb)
	var l := Label.new()
	l.text = "L"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	_knob.add_child(l)
	_pad.add_child(_knob)
	_pad_arrow_l = _arrow(-1.0, Vector2(14, 8))
	_pad_arrow_r = _arrow(1.0, Vector2(170, 8))
	_pad.add_child(_pad_arrow_l)
	_pad.add_child(_pad_arrow_r)
	_pad.visible = false
