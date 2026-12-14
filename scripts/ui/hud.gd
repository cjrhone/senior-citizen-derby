extends CanvasLayer
## Race HUD: place, lap, timer, health, speed, messages, controls hint.

@export var race: RaceManager
## Who the player is (a GameManager.ROSTER id). Set by race_setup.gd.
var character_id := "fred"

@onready var speed_label: Label = %SpeedLabel
@onready var lap_label: Label = %LapLabel
@onready var time_label: Label = %TimeLabel
@onready var place_label: Label = %PlaceLabel
@onready var health_bar: ProgressBar = %HealthBar
@onready var nitro_bar: ProgressBar = %NitroBar
@onready var message_label: Label = %MessageLabel
@onready var pause_label: Label = %PauseLabel
@onready var portrait: TextureRect = %Portrait
@onready var victory_screen: Control = %VictoryScreen
@onready var victory_title: Label = %VictoryTitle
@onready var victory_portrait: TextureRect = %VictoryPortrait
@onready var victory_detail: Label = %VictoryDetail

## Shown in the victory screen when Fred wins.
@export var victory_texture: Texture2D = preload("res://assets/ui/portraits/fred_victory.png")
## Shown when Fred loses.
@export var defeat_texture: Texture2D = preload("res://assets/ui/portraits/fred_portrait.png")

var _message_time := 0.0
var _hold_label: Label
var _hold_bar: ProgressBar
var _blink := 0.0
var _item_icon: TextureRect
var _item_name: Label
var _roll_t := 0.0
var _roll_i := 0
var _bite_label: Label
var _bite_bar: ProgressBar
var _flash := 0.0
var _standings: RichTextLabel
var _big_place: Label
var _standings_t := 0.0
var _candy_label: Label
var _pause_menu: Control
var _chassis_bar: ProgressBar
var _chassis_fill: StyleBoxFlat
var _wreck: Node
var _option_rows := {} # setting key -> [slider/check, value label]
var _first_option: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	message_label.text = ""
	pause_label.visible = false
	if race:
		race.lap_changed.connect(func(l, total):
			lap_label.text = "Race to dinner!" if race.point_to_point else "Lap %d / %d" % [l, total])
		if not race.player.nitro_enabled:
			# Slow Race: no boosters, so no nitro gauge.
			nitro_bar.visible = false
			var cap := nitro_bar.get_parent().get_node_or_null("NitroCaption") as Control
			if cap:
				cap.visible = false
		race.position_changed.connect(_on_place_changed)
		race.message.connect(_show_message)
		race.player.health_changed.connect(func(h, m):
			health_bar.max_value = m
			health_bar.value = h)
		race.player.damaged.connect(func(_a): _flash = 0.4)
		race.player.nitro_changed.connect(func(n, m):
			nitro_bar.max_value = m
			nitro_bar.value = n)
		race.race_finished.connect(_show_results)
	victory_screen.visible = false
	# Portraits and victory art follow the picked character.
	var face := GameManager.portrait_for(character_id)
	portrait.texture = face
	%PortraitFrame.visible = face != null
	victory_texture = GameManager.portrait_for(character_id, true)
	defeat_texture = face
	$Root/TopLeft/HealthCaption.text = "%s's hips" % GameManager.character(character_id)["name"]
	_build_hold_prompt()
	_build_item_slot()
	_build_bite_meter()
	_build_standings()
	_build_candy_counter()
	if race:
		race.player.item_changed.connect(_on_item_changed)
		race.player.candy_changed.connect(_on_candy_changed)
	_build_pause_menu()
	_build_chassis_bar()
	# Captions sit over the bright fence and sky: outline them so they read.
	for c in $Root/TopLeft.get_children():
		if c is Label and not c.has_theme_constant_override("outline_size"):
			c.add_theme_color_override("font_outline_color", Color.BLACK)
			c.add_theme_constant_override("outline_size", 6)
	GameManager.pause_changed.connect(_on_pause_changed)


func _process(delta: float) -> void:
	if race == null:
		return
	speed_label.text = "%d km/h" % roundi(race.player.speed_kmh())
	# Drift gauge: white, then yellow, orange and blue as the drift charges.
	if race.player.drifting:
		nitro_bar.modulate = [Color(0.8, 0.8, 0.8), Color(1.3, 1.1, 0.3), Color(1.4, 0.7, 0.2), Color(0.6, 1.1, 1.6)][race.player.drift_tier()]
	else:
		nitro_bar.modulate = Color(1.4, 1.4, 1.4) if race.player.nitro_active else Color.WHITE
	time_label.text = RaceManager.format_time(race.race_time)
	_standings_t -= delta
	if _standings_t <= 0.0:
		_standings_t = 0.2
		_refresh_standings()
	_flash = maxf(_flash - delta, 0.0)
	_update_chassis_bar()
	health_bar.modulate = Color(1, 0.3, 0.3) if _flash > 0.0 else Color.WHITE
	# Portrait reacts: red flash when hurt, greyed out while knocked out.
	if not race.player.has_rider():
		portrait.modulate = Color(0.45, 0.45, 0.45)
	elif _flash > 0.0:
		portrait.modulate = Color(1, 0.45, 0.45)
	else:
		portrait.modulate = Color.WHITE
	# Item roulette: flick through the icons until it lands.
	if race.player.item_rolling:
		_roll_t -= delta
		if _roll_t <= 0.0:
			_roll_t = 0.08
			_roll_i = (_roll_i + 1) % ItemCatalog.ITEMS.size()
			_item_icon.texture = load(ItemCatalog.ITEMS[_roll_i]["icon"])
			Sfx.play("item_tick", null, -12.0, 0.0)
			_item_name.text = "..."
	# Dog bite: mash meter.
	var bite: float = race.player.bite_escape
	_bite_label.visible = bite >= 0.0 and not victory_screen.visible
	# Nurses (and anything else that grabs) set their own prompt.
	if not _bite_label.has_meta("default_text"):
		_bite_label.set_meta("default_text", _bite_label.text)
	_bite_label.text = race.player.get_meta("grab_text", _bite_label.get_meta("default_text"))
	_bite_bar.visible = _bite_label.visible
	_bite_bar.value = maxf(bite, 0.0)
	_bite_label.modulate.a = 0.7 + 0.3 * sin(_blink * 14.0)
	# "Hold R" prompt: shows when Fred is stuck, fills while R is held.
	_blink += delta
	var holding := race.respawn_hold > 0.0
	_hold_label.visible = (race.player_stuck or holding) and not victory_screen.visible
	_hold_label.modulate.a = 1.0 if holding else 0.6 + 0.4 * sin(_blink * 6.0)
	_hold_bar.visible = holding
	_hold_bar.value = race.respawn_hold
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			message_label.text = ""


func _show_message(text: String) -> void:
	if victory_screen.visible:
		return
	message_label.text = text
	_message_time = 2.0


func _show_results(place: int, time: float) -> void:
	message_label.text = ""
	if place == 1:
		victory_title.text = "%s WINS!" % String(GameManager.character(character_id)["name"]).to_upper()
		victory_portrait.texture = victory_texture
		victory_portrait.modulate = Color.WHITE
	else:
		victory_title.text = GameManager.character(character_id).get("lose_line", "OUT-RACED!")
		victory_portrait.texture = defeat_texture
		victory_portrait.modulate = Color(0.7, 0.7, 0.75)
	victory_detail.text = "%s place · %s" % [RaceManager.ordinal(place), RaceManager.format_time(time)]
	victory_screen.visible = true
	victory_screen.modulate.a = 0.0
	create_tween().tween_property(victory_screen, "modulate:a", 1.0, 0.6).set_delay(1.0)


func _build_hold_prompt() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_top = -190.0
	box.offset_bottom = -110.0
	box.offset_left = -220.0
	box.offset_right = 220.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	$Root.add_child(box)
	_hold_label = Label.new()
	_hold_label.text = "HOLD R TO RESTART"
	_hold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hold_label.add_theme_font_size_override("font_size", 36)
	_hold_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_hold_label.add_theme_constant_override("outline_size", 10)
	box.add_child(_hold_label)
	_hold_bar = ProgressBar.new()
	_hold_bar.max_value = 1.0
	_hold_bar.show_percentage = false
	_hold_bar.custom_minimum_size = Vector2(320, 14)
	_hold_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_hold_bar)
	_hold_label.visible = false
	_hold_bar.visible = false


func _build_item_slot() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -150.0
	panel.offset_right = -24.0
	panel.offset_top = 24.0
	panel.offset_bottom = 180.0
	$Root.add_child(panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)
	_item_icon = TextureRect.new()
	_item_icon.custom_minimum_size = Vector2(104, 104)
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(_item_icon)
	_item_name = Label.new()
	_item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_name.add_theme_font_size_override("font_size", 16)
	_item_name.text = "no item"
	box.add_child(_item_name)
	_item_icon.pivot_offset = Vector2(52, 52)


func _on_item_changed(item_id: String, rolling: bool) -> void:
	if rolling:
		_roll_t = 0.0
		return
	if item_id == "":
		_item_icon.texture = null
		_item_name.text = "no item"
		return
	_item_icon.texture = ItemCatalog.icon(item_id)
	_item_name.text = ItemCatalog.get_item(item_id).get("name", "")
	Sfx.play("item_get", null, -4.0, 0.0)
	_item_icon.scale = Vector2.ONE * 1.4
	create_tween().tween_property(_item_icon, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	_show_message("Got %s! Press Q to use" % _item_name.text)


## Candy jar under the item slot: count and the speed it's worth.
func _build_candy_counter() -> void:
	_candy_label = Label.new()
	_candy_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_candy_label.offset_left = -260.0
	_candy_label.offset_right = -24.0
	_candy_label.offset_top = 188.0
	_candy_label.offset_bottom = 260.0
	_candy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_candy_label.add_theme_font_size_override("font_size", 26)
	_candy_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.8))
	_candy_label.add_theme_color_override("font_outline_color", Color(0.15, 0.02, 0.1))
	_candy_label.add_theme_constant_override("outline_size", 8)
	$Root.add_child(_candy_label)
	_on_candy_changed(0, DerbyVehicle.CANDY_MAX, false)


func _on_candy_changed(count: int, max_count: int, pulse := true) -> void:
	_candy_label.text = "Candy %d / %d\n+%d%% speed" % [count, max_count, roundi(count * DerbyVehicle.CANDY_BOOST * 100.0)]
	if count >= max_count:
		_candy_label.text = "Candy %d / %d  MAX\n+%d%% speed" % [count, max_count, roundi(count * DerbyVehicle.CANDY_BOOST * 100.0)]
	if pulse:
		_candy_label.pivot_offset = _candy_label.size * Vector2(1.0, 0.0)
		_candy_label.scale = Vector2.ONE * 1.25
		create_tween().tween_property(_candy_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)


func _build_bite_meter() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.offset_left = -260.0
	box.offset_right = 260.0
	box.offset_top = 60.0
	box.offset_bottom = 240.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	$Root.add_child(box)
	_bite_label = Label.new()
	_bite_label.text = "DOG BITE! SHAKE IT OFF!"
	_bite_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bite_label.add_theme_font_size_override("font_size", 34)
	_bite_label.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	_bite_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_bite_label.add_theme_constant_override("outline_size", 10)
	box.add_child(_bite_label)
	_bite_bar = ProgressBar.new()
	_bite_bar.max_value = 1.0
	_bite_bar.show_percentage = false
	_bite_bar.custom_minimum_size = Vector2(380, 18)
	_bite_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_bite_bar)
	# Wiggling A/D keycaps (or a stick flick on gamepad) under the meter.
	var wiggle := WigglePrompt.new()
	wiggle.follow = _bite_bar
	box.add_child(wiggle)
	_bite_label.visible = false
	_bite_bar.visible = false


## Top-left: everyone's place. Bottom-left (beside the portrait): the
## player's own place, big.
func _build_standings() -> void:
	place_label.visible = false
	_standings = RichTextLabel.new()
	_standings.bbcode_enabled = true
	_standings.fit_content = true
	_standings.scroll_active = false
	_standings.autowrap_mode = TextServer.AUTOWRAP_OFF
	_standings.custom_minimum_size = Vector2(380, 0)
	_standings.add_theme_font_size_override("normal_font_size", 26)
	_standings.add_theme_font_size_override("bold_font_size", 30)
	_standings.add_theme_color_override("font_outline_color", Color.BLACK)
	_standings.add_theme_constant_override("outline_size", 8)
	place_label.get_parent().add_child(_standings)
	place_label.get_parent().move_child(_standings, 0)
	_big_place = Label.new()
	_big_place.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_big_place.offset_left = 268.0
	_big_place.offset_right = 620.0
	_big_place.offset_top = -250.0
	_big_place.offset_bottom = -90.0
	_big_place.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_big_place.add_theme_font_size_override("font_size", 120)
	_big_place.add_theme_color_override("font_outline_color", Color.BLACK)
	_big_place.add_theme_constant_override("outline_size", 18)
	_big_place.pivot_offset = Vector2(60, 140)
	$Root.add_child(_big_place)
	_big_place.text = "1st"


const PLACE_COLORS := [Color(1, 0.84, 0.2), Color(0.85, 0.88, 0.95), Color(0.85, 0.55, 0.3)]


func _on_place_changed(p: int, total: int) -> void:
	place_label.text = "%s / %d" % [RaceManager.ordinal(p), total]
	_big_place.text = RaceManager.ordinal(p)
	_big_place.add_theme_color_override("font_color", PLACE_COLORS[p - 1] if p <= 3 else Color.WHITE)
	_big_place.scale = Vector2.ONE * 1.25
	create_tween().tween_property(_big_place, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK)
	_refresh_standings()


func _refresh_standings() -> void:
	if race == null or _standings == null:
		return
	var lines := PackedStringArray()
	var list := race.get_standings()
	for i in list.size():
		var s: RaceManager.RacerState = list[i]
		var v := s.vehicle
		var tag := ""
		if s.finished:
			tag = "  [color=#9be37a]FIN[/color]"
		elif not v.has_rider():
			tag = "  [color=#ff6a5a]KO[/color]"
		var col := "#ffd84a" if v == race.player else "#ffffff"
		var line := "[color=%s]%s  %s[/color]%s" % [col, RaceManager.ordinal(i + 1), v.racer_name, tag]
		if v == race.player:
			line = "[b]> %s[/b]" % line
		lines.append(line)
	_standings.text = "\n".join(lines)


# --- Pause menu ------------------------------------------------------------------

## [setting key, label, min, max, step, how to show the value]
const PAUSE_OPTIONS := [
	["cam_distance", "Camera distance", 0.6, 1.8, 0.05, "mult"],
	["cam_height", "Camera height", 0.5, 2.0, 0.05, "mult"],
	["cam_fov", "Field of view", 55.0, 100.0, 1.0, "deg"],
	["cam_shake", "Screen shake", 0.0, 2.0, 0.1, "pct"],
	["killcam", "Limb killcam", 0, 3, 1, "killcam"],
	["wipeout_slowmo", "Wipeout slow-mo", 0, 1, 1, "toggle"],
]


func _build_pause_menu() -> void:
	pause_label.visible = false
	_pause_menu = Control.new()
	_pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_menu.visible = false
	$Root.add_child(_pause_menu)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_menu.add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.07, 0.16, 0.95)
	sb.border_color = Color(1.0, 0.78, 0.12)
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(20)
	sb.set_content_margin_all(32)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(780, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pause_menu.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 60)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 12)
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)
	for o in PAUSE_OPTIONS:
		var key: String = o[0]
		var name_l := Label.new()
		name_l.text = o[1]
		name_l.add_theme_font_size_override("font_size", 28)
		name_l.custom_minimum_size = Vector2(260, 0)
		grid.add_child(name_l)
		var ctl: Control
		if o[5] == "toggle":
			var cb := CheckButton.new()
			cb.toggled.connect(func(on): GameManager.set_setting(key, on); _refresh_option(key))
			ctl = cb
		else:
			var sl := HSlider.new()
			sl.min_value = o[2]
			sl.max_value = o[3]
			sl.step = o[4]
			sl.custom_minimum_size = Vector2(300, 32)
			sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sl.value_changed.connect(func(v): GameManager.set_setting(key, int(v) if o[5] == "killcam" else v); _refresh_option(key))
			ctl = sl
		ctl.focus_mode = Control.FOCUS_ALL
		var fs := StyleBoxFlat.new()
		fs.draw_center = false
		fs.border_color = Color(1.0, 0.85, 0.3)
		fs.set_border_width_all(3)
		fs.set_corner_radius_all(8)
		fs.set_expand_margin_all(6)
		ctl.add_theme_stylebox_override("focus", fs)
		grid.add_child(ctl)
		var val := Label.new()
		val.add_theme_font_size_override("font_size", 28)
		val.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		val.custom_minimum_size = Vector2(150, 0)
		grid.add_child(val)
		_option_rows[key] = [ctl, val, o[5]]
		if _first_option == null:
			_first_option = ctl
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 18)
	box.add_child(buttons)
	for b in [["Resume", func(): GameManager.set_paused(false)],
			["Reset to defaults", func(): GameManager.reset_settings(); _sync_options()],
			["Quit to title", func(): GameManager.go_to(GameManager.TITLE_SCENE)]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.add_theme_font_size_override("font_size", 26)
		btn.custom_minimum_size = Vector2(0, 52)
		btn.pressed.connect(b[1])
		buttons.add_child(btn)
	var hint := Label.new()
	hint.text = "Up/Down: pick  ·  Left/Right: adjust  ·  Esc: resume  ·  Q: title screen"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 20)
	hint.modulate = Color(1, 1, 1, 0.6)
	box.add_child(hint)


func _on_pause_changed(paused: bool) -> void:
	_pause_menu.visible = paused
	if paused:
		_sync_options()
		_first_option.grab_focus()
	else:
		get_viewport().gui_release_focus()


## Put the controls to the saved values (without saving again).
func _sync_options() -> void:
	for key in _option_rows:
		var ctl: Control = _option_rows[key][0]
		if ctl is CheckButton:
			(ctl as CheckButton).set_pressed_no_signal(bool(GameManager.setting(key)))
		else:
			(ctl as Range).set_value_no_signal(float(GameManager.setting(key)))
		_refresh_option(key)


func _refresh_option(key: String) -> void:
	var row: Array = _option_rows[key]
	var v: Variant = GameManager.setting(key)
	var text := ""
	match row[2]:
		"mult": text = "%d%%" % roundi(float(v) * 100.0)
		"pct": text = "%d%%" % roundi(float(v) * 100.0)
		"deg": text = "%d°" % roundi(float(v))
		"killcam": text = GameManager.KILLCAM_LEVELS[clampi(int(v), 0, 3)]["name"]
		"toggle": text = "On" if v else "Off"
	(row[1] as Label).text = text


# --- Vehicle wear (vehicle_wreck.gd) ------------------------------------------------

func _build_chassis_bar() -> void:
	if race == null:
		return
	_wreck = race.player.get_node_or_null("Wreck")
	if _wreck == null:
		return
	var top := health_bar.get_parent()
	var cap := Label.new()
	cap.text = "%s condition" % GameManager.character(character_id).get("ride", "Ride")
	cap.add_theme_font_size_override("font_size", 22)
	top.add_child(cap)
	top.move_child(cap, health_bar.get_index() + 1)
	_chassis_bar = ProgressBar.new()
	_chassis_bar.custom_minimum_size = Vector2(320, 18)
	_chassis_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_chassis_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bg.set_corner_radius_all(4)
	_chassis_fill = StyleBoxFlat.new()
	_chassis_fill.bg_color = Color(0.95, 0.65, 0.2)
	_chassis_fill.set_corner_radius_all(4)
	_chassis_bar.add_theme_stylebox_override("background", bg)
	_chassis_bar.add_theme_stylebox_override("fill", _chassis_fill)
	top.add_child(_chassis_bar)
	top.move_child(_chassis_bar, cap.get_index() + 1)
	_chassis_bar.max_value = _wreck.max_chassis
	_chassis_bar.value = _wreck.chassis


func _update_chassis_bar() -> void:
	if _chassis_bar == null or not is_instance_valid(_wreck):
		return
	_chassis_bar.value = _wreck.chassis
	var frac: float = _wreck.chassis / _wreck.max_chassis
	var col := Color(0.95, 0.65, 0.2)
	if _wreck.counting or frac < _wreck.blink_below:
		# Blink in step with the vehicle.
		col = Color(1, 0.15, 0.1) if _wreck._phase < 0.5 else Color(0.5, 0.1, 0.05)
	_chassis_fill.bg_color = col
