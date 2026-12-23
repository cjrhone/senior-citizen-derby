extends RefCounted
## Shared typography, panel shapes and colors for the 1920 x 1080 canvas.
const INK := Color("21132f")
const PANEL := Color("21162ff5")
const EDGE := Color("59425e")
const PAPER := Color("fff5d9")
const MUTED := Color("cebfd6")
const GOLD := Color("ffd233")
const MINT := Color("59f5cf")
const PINK := Color("ff598d")
const ORANGE := Color("ff9348")
const TRACK := Color("100d22")
const CENTER := Vector2(0.5, 0.5)
const TOP := Vector2(0.5, 0.0)
const RIGHT := Vector2(1.0, 0.0)
const FOOT := Vector2(0.5, 1.0)
static var _fonts := {}


static func font(italic := false) -> Font:
	if not _fonts.has(italic):
		var f := FontVariation.new()
		f.base_font = ThemeDB.fallback_font
		f.variation_embolden = 0.96 if italic else 0.54
		if italic:
			f.variation_transform = Transform2D(Vector2(1, 0.18), Vector2.DOWN, Vector2.ZERO)
		_fonts[italic] = f
	return _fonts[italic]


static func box(color: Color, radius := 10, stroke := 0, rim := EDGE, slant := 0.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(stroke)
	style.border_color = rim
	style.skew = Vector2(-slant, 0)
	return style


static func place(parent: Node, c: Control, rect: Rect2, anchor := Vector2.ZERO) -> void:
	parent.add_child(c)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.anchor_left = anchor.x
	c.anchor_top = anchor.y
	c.anchor_right = anchor.x
	c.anchor_bottom = anchor.y
	c.offset_left = rect.position.x
	c.offset_top = rect.position.y
	c.offset_right = rect.end.x
	c.offset_bottom = rect.end.y


static func plate(parent: Node, rect: Rect2, color := PANEL, anchor := Vector2.ZERO,
		radius := 12, slant := 0.0, shadow := false) -> Panel:
	var p := Panel.new()
	var st := box(color, radius, 0, EDGE, slant)
	if shadow:
		st.shadow_color = Color("10062170")
		st.shadow_offset = Vector2(1, 5)
		st.shadow_size = 5
	p.add_theme_stylebox_override("panel", st)
	place(parent, p, rect, anchor)
	return p


static func label(parent: Node, text: String, rect: Rect2, size: int, color := PAPER,
		italic := false, align := HORIZONTAL_ALIGNMENT_LEFT, anchor := Vector2.ZERO) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(italic))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	l.clip_text = true
	place(parent, l, rect, anchor)
	return l


static func badge(parent: Node, text: String, rect: Rect2, size: int, color := GOLD,
		anchor := Vector2.ZERO) -> Label:
	var bg := plate(parent, rect, color, anchor, 7, -0.13)
	return label(bg, text, Rect2(Vector2.ZERO, rect.size), size, INK, true, HORIZONTAL_ALIGNMENT_CENTER)


static func image(parent: Node, tex: Texture2D, rect: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture = tex
	place(parent, t, rect)
	return t


static func meter(parent: Node, rect: Rect2, color: Color, skew := -0.18) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", box(TRACK, 4, 0, EDGE, skew))
	bar.add_theme_stylebox_override("fill", box(color, 4, 0, EDGE, skew))
	place(parent, bar, rect)
	return bar


static func stripes(parent: Node, pos: Vector2, height: float, color := GOLD) -> void:
	for i in 3:
		plate(parent, Rect2(pos.x + i * 13, pos.y, 8, height), color, Vector2.ZERO, 1, -0.32)


static func button(b: Button, size := 24) -> void:
	b.add_theme_font_override("font", font(true))
	b.add_theme_font_size_override("font_size", size)
	for state in ["normal", "hover", "focus", "pressed"]:
		var on: bool = state != "normal"
		var st := box(GOLD if on else Color("403052"), 9, 2, PAPER if on else EDGE, -0.085)
		st.set_content_margin_all(12)
		if state == "focus":
			st.draw_center = false
			st.border_color = GOLD
			st.set_border_width_all(4)
			st.set_expand_margin_all(4)
		b.add_theme_stylebox_override(state, st)
	b.add_theme_color_override("font_color", PAPER)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
