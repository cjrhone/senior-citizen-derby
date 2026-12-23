extends Control
## Always processes so a controller can navigate the sliders while physics stops.
const UI := preload("res://scripts/ui/derby_style.gd")
const OPTIONS := [
	["cam_distance", "Distance", 0.6, 1.8, 0.05],
	["cam_height", "Height", 0.5, 2.0, 0.05],
	["cam_fov", "Field of view", 55.0, 100.0, 1.0],
	["cam_shake", "Screen shake", 0.0, 2.0, 0.1],
	["killcam", "Limb camera", 0, 3, 1],
	["wipeout_slowmo", "Wipeout slow motion", 0, 1, 1],
	["music_volume", "Race music", 0.0, 1.0, 0.05],
	["effects_volume", "Impacts & effects", 0.0, 1.0, 0.05],
	["motor_volume", "Vehicle sounds", 0.0, 1.0, 0.05],
	["cue_volume", "Menu & race cues", 0.0, 1.0, 0.05],
]
const CONTROLS := [
	["Accelerate", "W", "RT"], ["Brake / hold to reverse", "S", "LT"],
	["Steer", "A / D", "L stick"], ["Drift while steering", "Shift", "RB"],
	["Nitro", "F", "Stick click"], ["Use item", "Q", "X"], ["Hop on / off", "Space", "A"],
	["Bail out", "E", "Y"], ["Camera / skip shot", "C", "B"],
	["Standings", "Tab", "LB"], ["Hold to respawn", "R", "Back"],
	["Resume", "Esc", "Start"],
]

var _rows := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "RacePause"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	GameManager.pause_changed.connect(_on_pause)
	var dim := ColorRect.new()
	dim.color = Color("130b20bf")
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := UI.plate(self, Rect2(-763, -461, 1526, 922), UI.PANEL, UI.CENTER, 22, 0.0, true)
	UI.badge(p, "PAUSED", Rect2(51, -24, 336, 94), 48)
	UI.stripes(p, Vector2(1437, 42), 36, UI.GOLD)
	UI.label(p, "CAMERA", Rect2(48, 100, 582, 48), 28, UI.MINT, true)
	UI.label(p, "SOUND", Rect2(48, 499, 582, 48), 28, UI.MINT, true)
	for i in OPTIONS.size():
		_add_row(p, OPTIONS[i], 153.0 + i * 54.0 + (73.0 if i >= 6 else 0.0))
	UI.plate(p, Rect2(817, 113, 2, 636), UI.EDGE)
	UI.label(p, "CONTROLS", Rect2(866, 100, 252, 48), 28, UI.MINT, true)
	UI.label(p, "KEYS", Rect2(1194, 100, 132, 48), 20, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(p, "PAD", Rect2(1341, 100, 132, 48), 20, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
	for i in CONTROLS.size():
		var y := 153 + i * 54
		UI.label(p, CONTROLS[i][0], Rect2(866, y, 330, 45), 23)
		for k in 2:
			UI.label(p, CONTROLS[i][k+1], Rect2(1194 + k * 147, y, 132, 45), 23, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	var buttons := HBoxContainer.new()
	UI.place(p, buttons, Rect2(50, 806, 1426, 71))
	buttons.add_theme_constant_override("separation", 25)
	for entry in [["RESUME", func(): GameManager.set_paused(false)],
			["RESET SETTINGS", func(): GameManager.reset_settings(); _sync()],
			["BACK TO SUNNY ACRES", func(): GameManager.return_to_hub()] if GameManager.mode == "story"
				else ["QUIT TO TITLE", func(): GameManager.go_to(GameManager.TITLE_SCENE)]]:
		var b := Button.new()
		b.text = entry[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(entry[1])
		UI.button(b, 26)
		buttons.add_child(b)


func _add_row(parent: Control, option: Array, y: float) -> void:
	var key: String = option[0]
	UI.label(parent, option[1], Rect2(49, y, 284, 45), 23)
	var slider := HSlider.new()
	UI.place(parent, slider, Rect2(346, y + 4, 276, 36))
	slider.mouse_filter = Control.MOUSE_FILTER_STOP
	slider.focus_mode = Control.FOCUS_ALL
	slider.min_value = option[2]
	slider.max_value = option[3]
	slider.step = option[4]
	slider.add_theme_stylebox_override("slider", UI.box(UI.EDGE, 4, 4, UI.EDGE))
	slider.add_theme_stylebox_override("grabber_area", UI.box(UI.GOLD, 4, 4, UI.GOLD))
	slider.add_theme_stylebox_override("grabber_area_highlight", UI.box(UI.MINT, 4, 4, UI.MINT))
	var outline := UI.box(Color.TRANSPARENT, 8, 3, UI.GOLD)
	outline.set_expand_margin_all(5)
	slider.add_theme_stylebox_override("focus", outline)
	var value := UI.label(parent, "", Rect2(626, y, 159, 45), 22, UI.GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_rows[key] = [slider, value]
	slider.value_changed.connect(_on_change.bind(key))


func _on_pause(on: bool) -> void:
	visible = on
	if on:
		_sync()
		_rows["cam_distance"][0].grab_focus()
	else:
		get_viewport().gui_release_focus()


func _on_change(v: float, key: String) -> void:
	match key:
		"killcam": GameManager.set_setting(key, int(v))
		"wipeout_slowmo": GameManager.set_setting(key, v > 0.5)
		_: GameManager.set_setting(key, v)
	_refresh(key)


func _sync() -> void:
	for key in _rows:
		_rows[key][0].set_value_no_signal(float(GameManager.setting(key)))
		_refresh(key)


func _refresh(key: String) -> void:
	var value: Variant = GameManager.setting(key)
	var caption: String
	match key:
		"cam_fov": caption = "%d°" % int(value)
		"killcam": caption = GameManager.KILLCAM_LEVELS[clampi(int(value), 0, 3)]["name"]
		"wipeout_slowmo": caption = "On" if value else "Off"
		_: caption = "%d%%" % roundi(float(value) * 100.0)
	_rows[key][1].text = caption
