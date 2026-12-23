extends CanvasLayer
## Keep racing information on the edges. The full order is available on hold.
const UI := preload("res://scripts/ui/derby_style.gd")
const PAUSE := preload("res://scripts/ui/race_pause.gd")
const RESULTS := preload("res://scripts/ui/race_results.gd")
const MID := HORIZONTAL_ALIGNMENT_CENTER
const END := HORIZONTAL_ALIGNMENT_RIGHT
const TIER_COLORS := [UI.PAPER, UI.GOLD, UI.ORANGE, UI.MINT]

@export var race: RaceManager
var character_id := "fred"
@onready var root: Control = $Root
var _v: DerbyVehicle
var _panels: Control
var _place: Label
var _lap: Label
var _clock: Label
var _speed: Label
var _power: Label
var _health: ProgressBar
var _charge: Array[ProgressBar] = []
var _tank: ProgressBar
var _tank_label: Label
var _portrait: TextureRect
var _candy: Label
var course_map: CourseMap
var _item: TextureRect
var _item_title: Label
var _item_use: Label
var _empty: Label
var _roll_time := 0.0
var _roll_index := 0
var _flash := 0.0
var _standings: Panel
var _rows: Array[Label] = []
var _ranks_time := 0.0
var _message: Label
var _message_time := 0.0
var _after_cut := ""
var _hint: Label
var _hold: ProgressBar
var _bite: Label
var _escape: ProgressBar
var _cutaway: Label
var _results: RESULTS
var _intro: Label
var _launch: ProgressBar


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if race == null:
		return
	_v = race.player
	_panels = Control.new()
	root.add_child(_panels)
	_panels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_rank()
	_build_status()
	_build_pickups()
	_build_map()
	_build_speed()
	_build_prompts()
	root.add_child(PAUSE.new())
	race.position_changed.connect(_on_position)
	race.lap_changed.connect(_on_lap)
	race.message.connect(_show_message)
	race.race_finished.connect(_show_results)
	_v.damaged.connect(func(_a): _flash = 0.32)
	_v.item_changed.connect(_on_item)
	_v.candy_changed.connect(_on_candy)
	_on_position(race.get_place(_v), race.racers.size())
	_on_lap(1, race.laps_to_win)
	_on_item(_v.current_item, _v.item_rolling)
	_on_candy(_v.candy, _v.CANDY_MAX)


func _build_rank() -> void:
	var card := UI.plate(_panels, Rect2(49, 36, 347, 108), UI.PANEL, Vector2.ZERO, 12, -0.12, true)
	_place = UI.badge(card, "", Rect2(-5, 0, 152, 108), 58)
	_place.pivot_offset = Vector2(76, 54)
	_lap = UI.label(card, "", Rect2(166, 9, 170, 43), 27, UI.MINT, true)
	_clock = UI.label(card, "", Rect2(162, 50, 180, 47), 31, UI.PAPER, true)
	_standings = UI.plate(_panels, Rect2(36, 162, 360, 60 + race.racers.size() * 43), UI.PANEL)
	_standings.hide()
	UI.label(_standings, "RACE ORDER", Rect2(22, 7, 270, 43), 25, UI.GOLD, true)
	UI.stripes(_standings, Vector2(293, 16), 25)
	for i in race.racers.size():
		_rows.append(UI.label(_standings, "", Rect2(20, 44 + i * 43, 326, 43), 23))


func _build_status() -> void:
	var p := UI.plate(_panels, Rect2(42, -181, 421, 141), UI.PANEL, Vector2.DOWN, 14, -0.07, true)
	_portrait = UI.image(p, GameManager.portrait_for(character_id), Rect2(14, 14, 113, 113))
	UI.label(p, GameManager.character(character_id)["name"].to_upper(), Rect2(149, 6, 265, 44), 26, UI.PAPER, true)
	UI.label(p, "HIPS", Rect2(148, 68, 76, 36), 18, UI.MINT)
	_health = UI.meter(p, Rect2(219, 76, 174, 18), UI.MINT)


func _build_pickups() -> void:
	var p := UI.plate(_panels, Rect2(-409, 36, 364, 108), UI.PANEL, UI.RIGHT, 12, -0.10, true)
	UI.plate(p, Rect2(14, 12, 85, 84), UI.TRACK, Vector2.ZERO, 9)
	_empty = UI.label(p, "?", Rect2(14, 8, 85, 90), 54, UI.EDGE, true, MID)
	_item = UI.image(p, null, Rect2(18, 16, 77, 77))
	_item.pivot_offset = Vector2(39, 39)
	_item_title = UI.label(p, "", Rect2(121, 13, 232, 46), 23, UI.PAPER, true)
	_item_use = UI.label(p, "", Rect2(117, 57, 238, 36), 20, UI.MINT)
	var jar := UI.plate(p, Rect2(52, 116, 299, 46), UI.PANEL, Vector2.ZERO, 8, -0.12)
	UI.label(jar, "CANDY", Rect2(15, 0, 84, 46), 19, UI.PINK, true)
	_candy = UI.label(jar, "", Rect2(95, 0, 190, 46), 19, UI.PAPER, false, END)
	_candy.pivot_offset = Vector2(95, 23)


## The course from above, under the item slot.
func _build_map() -> void:
	course_map = CourseMap.new()
	if not course_map.setup(race):
		course_map.free()
		course_map = null
		return
	UI.place(_panels, course_map, Rect2(Vector2(-48 - course_map.size.x, 218), course_map.size), UI.RIGHT)


func _build_speed() -> void:
	var tank := _v.nitro_tank_enabled
	var p := UI.plate(_panels, Rect2(-404, -226 if tank else -188, 356, 186 if tank else 148), UI.PANEL, Vector2.ONE, 14, -0.12, true)
	if tank:
		_tank_label = UI.label(p, "", Rect2(17, 140, 150, 36), 19, UI.ORANGE, true)
		_tank = UI.meter(p, Rect2(170, 150, 164, 16), UI.ORANGE, -0.27)
	UI.stripes(p, Vector2(39, 25), 38, UI.GOLD)
	_speed = UI.label(p, "", Rect2(71, -7, 155, 95), 66, UI.PAPER, true, END)
	UI.label(p, "KM/H", Rect2(237, 30, 115, 43), 25, UI.GOLD, true)
	_power = UI.label(p, "", Rect2(18, 76, 309, 37), 20, UI.PAPER, true, MID)
	for i in 3:
		_charge.append(UI.meter(p, Rect2(19 + 103 * i, 117, 97, 15), TIER_COLORS[i+1], -0.27))


func _build_prompts() -> void:
	_message = UI.label(root, "", Rect2(-530, 56, 1060, 120), 47, UI.GOLD, true, MID, UI.TOP)
	_message.add_theme_color_override("font_outline_color", UI.INK)
	_message.add_theme_constant_override("outline_size", 15)
	_message.add_theme_color_override("font_shadow_color", UI.INK)
	_message.add_theme_constant_override("shadow_offset_y", 5)
	_message.pivot_offset = Vector2(530, 60)
	_intro = UI.badge(_panels, "", Rect2(-303, -215, 606, 67), 27, UI.GOLD, UI.FOOT)
	_launch = UI.meter(_intro.get_parent(), Rect2(10, 61, 586, 9), UI.MINT)
	_hint = UI.label(_panels, "", Rect2(-385, -98, 770, 54), 23, UI.PAPER, false, MID, UI.FOOT)
	_hint.add_theme_stylebox_override("normal", UI.box(UI.PANEL, 10, 0, UI.EDGE, -0.12))
	_hold = UI.meter(_hint, Rect2(0, 49, 766, 9), UI.GOLD)
	_bite = UI.badge(_panels, "", Rect2(-285, 125, 570, 60), 26, UI.GOLD, UI.CENTER)
	_escape = UI.meter(_bite.get_parent(), Rect2(79, 73, 412, 18), UI.MINT)
	var wiggle := WigglePrompt.new()
	UI.place(_panels, wiggle, Rect2(-150, 226, 300, 74), UI.CENTER)
	wiggle.follow = _escape
	_cutaway = UI.label(root, "", Rect2(-210, -103, 420, 56), 24, UI.PAPER, true, MID, UI.FOOT)
	_cutaway.add_theme_stylebox_override("normal", UI.box(UI.PANEL, 8, 0, UI.EDGE, -0.13))


func _process(delta: float) -> void:
	if race == null or get_tree().paused or _results:
		return
	var dt := delta / maxf(Engine.time_scale, 0.01)
	var cam := get_viewport().get_camera_3d() as ChaseCamera
	var cut := cam and cam.in_action_shot()
	if not cut and not _after_cut.is_empty():
		_show_message(_after_cut)
		_after_cut = ""
	_panels.modulate.a = move_toward(_panels.modulate.a, 0.0 if cut else 1.0, dt * 8.0)
	_cutaway.visible = cut
	_cutaway.text = "B   SKIP CAMERA" if GameManager.using_pad else "C   SKIP CAMERA"
	_clock.text = RaceManager.format_time(race.race_time)
	_flash = maxf(_flash - dt, 0.0)
	_health.value = _v.health / _v.max_health
	_health.modulate = UI.PINK if _flash > 0.0 else Color.WHITE
	_portrait.modulate = Color("70667b") if not _v.has_rider() else (Color("ff8888") if _flash > 0.0 else Color.WHITE)
	_standings.visible = Input.is_action_pressed("standings")
	if _standings.visible:
		_ranks_time -= dt
		if _ranks_time <= 0.0:
			_refresh_standings()
			_ranks_time = 0.15
	else:
		_ranks_time = 0.0
	_update_speed()
	_update_item(delta)
	_update_prompts(dt)


func _on_position(place: int, _total: int) -> void:
	_place.add_theme_font_size_override("font_size", 49 if place >= 10 else 58)
	_place.text = RaceManager.ordinal(maxi(place, 1)).to_upper()


func _on_lap(current: int, total: int) -> void:
	_lap.text = "SPRINT" if race.point_to_point else "LAP  %d / %d" % [current, total]


func _refresh_standings() -> void:
	var order := race.get_standings()
	for i in order.size():
		var v := order[i].vehicle
		var state := "   FIN" if order[i].finished else ("   KO" if not v.has_rider() else "")
		_rows[i].text = "%02d   %s%s" % [i + 1, v.racer_name, state]
		_rows[i].add_theme_color_override("font_color", UI.GOLD if v == _v else UI.PAPER)


func _update_speed() -> void:
	var reverse := _v.forward_speed() < -0.4
	_speed.text = ("−" if reverse else "") + str(roundi(_v.speed_kmh()) if race.started else 0)
	var drifting := _v.drifting
	var tier := _v.drift_tier()
	_power.add_theme_color_override("font_color", TIER_COLORS[tier] if drifting else UI.MINT)
	if drifting:
		_power.text = "RELEASE   +%.1f s" % _v.drift_boosts[tier - 1] if tier else "HOLD THE TURN"
	elif _v._tank_lit:
		_power.text = "NITRO!"
	elif _v.nitro_active:
		_power.text = "BOOST   %.1f s" % _v.boost_time
	elif reverse:
		_power.text = "REVERSE"
	elif _v.riding:
		_power.text = "COASTING"
	else:
		_power.text = "RB   DRIFT" if GameManager.using_pad else "SHIFT   DRIFT"
	if _tank:
		_tank.value = _v.nitro / _v.nitro_capacity
		_tank_label.text = "STICK  NITRO" if GameManager.using_pad else "F   NITRO"
		_tank_label.modulate.a = 1.0 if _v._tank_lit or _v.nitro >= _v.nitro_min_start else 0.45
	for i in _charge.size():
		var start := _v.drift_tiers[i-1] if i > 0 else 0.0
		if drifting:
			_charge[i].value = inverse_lerp(start, _v.drift_tiers[i], _v.drift_time)
		else:
			_charge[i].value = _v.boost_time * 3.0 / _v.drift_boosts[-1] - i


func _on_candy(count: int, maximum: int) -> void:
	_candy.text = "%d/%d    +%d%% speed" % [count, maximum, roundi((_v.candy_mult() - 1.0) * 100.0)]
	if count:
		_candy.scale = Vector2.ONE * 1.10
		create_tween().tween_property(_candy, "scale", Vector2.ONE, 0.24)


func _on_item(id: String, rolling: bool) -> void:
	_roll_time = 0.0
	_empty.visible = not rolling and id.is_empty()
	_item.texture = ItemCatalog.icon(id) if id else null
	_item_title.text = "ROLLING..." if rolling else "ITEM SLOT"
	_item_use.text = "Pick up a pill box" if not rolling else ""
	if id and not rolling:
		_item_title.text = ItemCatalog.get_item(id)["name"].to_upper()
		Sfx.play("item_ready", null, -5.0, 0.0)
		_item.scale = Vector2.ONE * 1.33
		create_tween().tween_property(_item, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK)


func _update_item(delta: float) -> void:
	if _v.item_rolling:
		_roll_time -= delta
		if _roll_time <= 0.0:
			_roll_time = 0.10
			_roll_index = (_roll_index + 1) % ItemCatalog.ITEMS.size()
			_item.texture = load(ItemCatalog.ITEMS[_roll_index]["icon"])
			Sfx.play("item_tick", null, -14.0, 0.0)
	elif _v.current_item:
		_item_use.text = "X   USE ITEM" if GameManager.using_pad else "Q   USE ITEM"


func _show_message(text: String) -> void:
	if _results:
		return
	var cam := get_viewport().get_camera_3d() as ChaseCamera
	if cam and cam.in_action_shot():
		_after_cut = text
		return
	var countdown := text.is_valid_int()
	_message.text = text.to_upper()
	_message.add_theme_font_size_override("font_size", 85 if countdown else (35 if text.length() > 33 else 46))
	_message.add_theme_color_override("font_color", UI.MINT if text == "PERFECT START!" else UI.GOLD)
	_message_time = 0.95 if countdown else 1.42
	_message.scale = Vector2.ONE * 1.14
	create_tween().set_ignore_time_scale(true).tween_property(_message, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK)


func _update_prompts(dt: float) -> void:
	_message_time = maxf(_message_time - dt, 0.0)
	_message.modulate.a = clampf(_message_time / 0.18, 0.0, 1.0)
	var pad := GameManager.using_pad
	var accel := "RT" if pad else "W"
	_intro.get_parent().visible = not race.started
	if not race.started:
		_intro.text = "PRESS  %s  NOW!" % accel if race.launch_window else "PRESS  %s  ON GREEN FOR A BOOST" % accel
		_intro.get_parent().get_theme_stylebox("panel").bg_color = UI.MINT if race.launch_window else UI.GOLD
		_launch.value = race.launch_progress
	var bite := _v.bite_escape
	_bite.get_parent().visible = bite >= 0.0
	_escape.visible = bite >= 0.0
	_bite.text = _v.get_meta("grab_text", "DOG BITE! SHAKE IT OFF!")
	_escape.value = maxf(bite, 0.0)
	_hold.visible = race.respawn_hold > 0.0
	_hold.value = race.respawn_hold
	_hint.text = ""
	if _hold.visible or race.player_stuck:
		_hint.text = "HOLD  %s  TO RESPAWN" % ("BACK" if pad else "R")
	elif bite < 0.0 and not _v.has_rider():
		_hint.text = "KNOCKED OUT   ·   HOLD  %s  TO RESPAWN" % ("BACK" if pad else "R")
	elif bite < 0.0 and race.race_time < 5.0:
		_hint.text = "RT  Accelerate     LT  Brake     STICK CLICK  Nitro     START  Pause" if pad else "W  Gas     S  Brake     A / D  Steer     F  Nitro     ESC  Pause"
	if _tank == null:
		_hint.text = _hint.text.replace("STICK CLICK  Nitro", "LB  Standings").replace("F  Nitro", "TAB  Standings")
	_hint.visible = not _hint.text.is_empty()


func _show_results(place: int, time: float) -> void:
	_panels.hide()
	_cutaway.hide()
	_message.hide()
	_results = RESULTS.new()
	root.add_child(_results)
	_results.setup(race, character_id, place, time)
	_results.modulate.a = 0.0
	create_tween().tween_property(_results, "modulate:a", 1.0, 0.38).set_delay(0.45)
