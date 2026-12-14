extends Node
## Title screen: an endless all-AI race round the dog park, filmed by the
## director camera, with the logo on top. Enter / Space / A opens the mode
## menu: Story (coming soon), Race, or Slow Race.

const RACE := preload("res://scenes/race/race.tscn")
const DIRECTOR := preload("res://scripts/camera/director_camera.gd")

const SHOT_NAMES := {
	"chase": "CHASE CAM", "front": "FACE CAM", "side": "SIDE CAM", "wheel": "WHEEL CAM",
	"orbit": "ORBIT CAM", "trackside": "TRACKSIDE", "tower": "TOWER CAM", "drone": "DRONE",
	"wide": "PARK CAM", "incident": "REPLAY-WORTHY",
}

var _prompt: Label
var _caption: Label
var _logo: Control
var _t := 0.0
var _leaving := false
var _fade: ColorRect
var _menu: Control
var _menu_open := false
var _menu_buttons: Array[Button] = []
var _menu_note: Label

const MODES := [
	{"id": "story", "title": "STORY", "blurb": "Coming soon", "color": Color(0.55, 0.55, 0.6)},
	{"id": "race", "title": "RACE", "blurb": "Pick your racer and tear round the dog park", "color": Color(1.0, 0.78, 0.12)},
	{"id": "slow", "title": "SLOW RACE", "blurb": "No boosters, half speed, one long nursing-home hallway", "color": Color(0.45, 0.8, 1.0)},
]


func _ready() -> void:
	var race := RACE.instantiate()
	race.demo = true
	add_child(race)
	var cam: Camera3D = DIRECTOR.new()
	cam.name = "DirectorCamera"
	cam.fov = 60.0
	add_child(cam)
	_build_ui()
	cam.shot_changed.connect(_on_shot_changed)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# Cinema bars.
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top:
			bar.offset_bottom = 70.0
		else:
			bar.offset_top = -70.0
		root.add_child(bar)

	_logo = VBoxContainer.new()
	_logo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_logo.offset_left = -900.0
	_logo.offset_right = 900.0
	_logo.offset_top = 84.0
	_logo.offset_bottom = 330.0
	_logo.add_theme_constant_override("separation", -30)
	_logo.pivot_offset = Vector2(900, 120)
	root.add_child(_logo)
	_logo.add_child(_big_label("SENIOR CITIZEN", 84, Color(1.0, 0.93, 0.75)))
	_logo.add_child(_big_label("DERBY", 170, Color(1.0, 0.78, 0.12)))

	_prompt = _big_label("PRESS ENTER TO START", 54, Color.WHITE)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -700.0
	_prompt.offset_right = 700.0
	_prompt.offset_top = -210.0
	_prompt.offset_bottom = -130.0
	root.add_child(_prompt)

	_caption = _big_label("", 30, Color(1, 1, 1, 0.9))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_caption.offset_left = 40.0
	_caption.offset_right = 1000.0
	_caption.offset_top = -124.0
	_caption.offset_bottom = -80.0
	root.add_child(_caption)

	var hint := Label.new()
	hint.text = "Enter / Space / (A): choose mode    ·    F11: fullscreen    ·    Esc: quit"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 24)
	hint.modulate = Color(1, 1, 1, 0.65)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -70.0
	root.add_child(hint)

	_build_menu(root)

	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, 1.2)


func _build_menu(root: Control) -> void:
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.visible = false
	root.add_child(_menu)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.07, 0.16, 0.95)
	sb.border_color = Color(1.0, 0.78, 0.12)
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(24)
	sb.set_content_margin_all(36)
	sb.shadow_size = 18
	sb.shadow_color = Color(0, 0, 0, 0.5)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(900, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)
	box.add_child(_big_label("CHOOSE YOUR MODE", 56, Color(1.0, 0.93, 0.75)))
	for m in MODES:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 120)
		b.focus_mode = Control.FOCUS_ALL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var col: Color = m["color"]
		for state in ["normal", "hover", "focus", "pressed"]:
			var st := StyleBoxFlat.new()
			var lit: bool = state == "focus" or state == "hover" or state == "pressed"
			st.bg_color = col.darkened(0.55) if lit else Color(0.16, 0.13, 0.22)
			st.border_color = col if lit else Color(0.3, 0.27, 0.36)
			st.set_border_width_all(5 if lit else 2)
			st.set_corner_radius_all(16)
			st.set_content_margin_all(18)
			b.add_theme_stylebox_override(state, st)
		var row := VBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 28.0
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", -6)
		var t := _big_label(m["title"], 54, col)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(t)
		var blurb := Label.new()
		blurb.text = m["blurb"]
		blurb.add_theme_font_size_override("font_size", 26)
		blurb.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
		blurb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(blurb)
		b.add_child(row)
		b.pressed.connect(_pick_mode.bind(m["id"], b))
		b.focus_entered.connect(func(): Sfx.play("item_tick", null, -10.0, 0.0))
		b.mouse_entered.connect(b.grab_focus)
		box.add_child(b)
		_menu_buttons.append(b)
	_menu_note = Label.new()
	_menu_note.text = "W/S or arrows: choose  ·  Enter / (A): go  ·  Esc / (B): back"
	_menu_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_note.add_theme_font_size_override("font_size", 22)
	_menu_note.modulate = Color(1, 1, 1, 0.6)
	box.add_child(_menu_note)


func _open_menu() -> void:
	_menu_open = true
	_menu.visible = true
	_prompt.visible = false
	_menu.modulate.a = 0.0
	_menu.scale = Vector2.ONE * 0.92
	_menu.pivot_offset = get_viewport().get_visible_rect().size * 0.5
	var tw := create_tween().set_ignore_time_scale(true).set_parallel()
	tw.tween_property(_menu, "modulate:a", 1.0, 0.18)
	tw.tween_property(_menu, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var pick := 2 if GameManager.mode == "slow" else 1
	_menu_buttons[pick].grab_focus()
	Sfx.play("item_get", null, -6.0, 0.0)


func _close_menu() -> void:
	_menu_open = false
	_menu.visible = false
	_prompt.visible = true
	get_viewport().gui_release_focus()


func _pick_mode(id: String, b: Button) -> void:
	if _leaving:
		return
	if id == "story":
		# Not built yet: wobble the button.
		Sfx.play("can_clank", null, -8.0, 0.1)
		var tw := create_tween().set_ignore_time_scale(true)
		var x := b.position.x
		for k in 4:
			tw.tween_property(b, "position:x", x + (12.0 if k % 2 == 0 else -12.0), 0.04)
		tw.tween_property(b, "position:x", x, 0.04)
		return
	GameManager.mode = id
	_leaving = true
	Sfx.play("item_get", null, -4.0, 0.0)
	var out := create_tween().set_ignore_time_scale(true)
	out.tween_property(_fade, "color:a", 1.0, 0.35)
	out.tween_callback(func(): GameManager.go_to(GameManager.SELECT_SCENE))


func _big_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.02))
	l.add_theme_constant_override("outline_size", maxi(size / 5, 8))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", maxi(size / 20, 2))
	l.add_theme_constant_override("shadow_offset_y", maxi(size / 14, 3))
	l.add_theme_constant_override("shadow_outline_size", maxi(size / 5, 8))
	return l


func _process(delta: float) -> void:
	_t += delta / maxf(Engine.time_scale, 0.05) # keep the UI at normal speed in slow-mo
	_prompt.modulate.a = 0.55 + 0.45 * sin(_t * 4.0)
	_logo.rotation = sin(_t * 0.9) * 0.012 - 0.03
	_logo.scale = Vector2.ONE * (1.0 + sin(_t * 1.6) * 0.012)


func _on_shot_changed(vehicle: DerbyVehicle, shot: String) -> void:
	var who := vehicle.racer_name.to_upper()
	if shot == "wide":
		who = "DOG PARK DERBY"
	_caption.text = "●  %s  ·  %s" % [SHOT_NAMES.get(shot, "LIVE"), who]


func _unhandled_input(event: InputEvent) -> void:
	if _leaving:
		return
	if _menu_open:
		if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
			_close_menu()
		elif event is InputEventKey and event.pressed and not event.echo:
			# W/S as well as the arrows.
			var i := _menu_buttons.find(get_viewport().gui_get_focus_owner())
			var k := (event as InputEventKey).keycode
			if k == KEY_W or k == KEY_S:
				_menu_buttons[clampi(i + (1 if k == KEY_S else -1), 0, _menu_buttons.size() - 1)].grab_focus()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("hop") \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START):
		get_viewport().set_input_as_handled()
		_open_menu()
