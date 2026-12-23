extends ColorRect
## Hold the player's own result steady while the rest of the grid finishes.
const UI := preload("res://scripts/ui/derby_style.gd")
const MID := HORIZONTAL_ALIGNMENT_CENTER
const END := HORIZONTAL_ALIGNMENT_RIGHT

var _race: RaceManager
var _names: Array[Label] = []
var _times: Array[Label] = []
var _highlights: Array[Panel] = []
var _again: Button
var _change: Button
var _refresh := 0.0


func setup(race: RaceManager, character_id: String, place: int, time: float) -> void:
	_race = race
	color = Color("100b21b8")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := UI.plate(self, Rect2(-760, -350, 836, 700), UI.PANEL, UI.CENTER, 24, 0.0, true)
	var win := place == 1
	var racer := GameManager.character(character_id)
	var title: String = (racer["name"].to_upper() + " WINS!") if win else racer.get("lose_line", "OUT-RACED!")
	UI.badge(p, "RACE FINISHED", Rect2(227, -20, 382, 71), 34)
	UI.image(p, GameManager.portrait_for(character_id, win), Rect2(218, 96, 400, 276))
	UI.label(p, title, Rect2(10, 391, 816, 75), 39 if title.length() > 23 else 48, UI.GOLD, true, MID)
	var result := "%s place    /    %s" % [RaceManager.ordinal(place), RaceManager.format_time(time)]
	UI.label(p, result, Rect2(0, 466, 836, 57), 36, UI.MINT, true, MID)
	if GameManager.mode == "story":
		# Story mode: 1st place earns this door's bingo token.
		var door: String = GameManager.adventure_track(GameManager.story_track).get("name", "")
		var note := "Finish 1st to win the %s bingo token" % door
		if place == 1 and GameManager.award_token(GameManager.story_track):
			note = "BINGO TOKEN EARNED!  (%s)" % door
		elif GameManager.has_token(GameManager.story_track):
			note = "You already hold the %s token" % door
		UI.label(p, note, Rect2(0, 521, 836, 48), 24, UI.GOLD if place == 1 else UI.PAPER, true, MID)
	_again = _button(p, 44, func(): get_tree().reload_current_scene())
	_change = _button(p, 430, func():
		if GameManager.mode == "story":
			GameManager.return_to_hub()
		else:
			GameManager.go_to(GameManager.SELECT_SCENE))

	var board := UI.plate(self, Rect2(108, -350, 652, 700), UI.PANEL, UI.CENTER, 24, 0.0, true)
	UI.stripes(board, Vector2(43, 31), 33)
	UI.label(board, "STANDINGS", Rect2(104, 15, 340, 64), 32, UI.GOLD, true)
	UI.label(board, "TIME", Rect2(458, 15, 145, 64), 24, UI.MUTED, true, END)
	for i in race.racers.size():
		var y := 92 + 48 * i
		_highlights.append(UI.plate(board, Rect2(23, y, 603, 46), Color("235353"), Vector2.ZERO, 6, -0.10))
		UI.label(board, "%02d" % (i + 1), Rect2(44, y, 55, 46), 24, UI.GOLD if i < 3 else UI.MUTED, true)
		_names.append(UI.label(board, "", Rect2(115, y, 328, 46), 25, UI.PAPER))
		_times.append(UI.label(board, "", Rect2(444, y, 158, 46), 24, UI.PAPER, false, END))
	_refresh_rows()


func _button(parent: Node, x: int, action: Callable) -> Button:
	var b := Button.new()
	UI.place(parent, b, Rect2(x, 576, 361, 76))
	UI.button(b, 24)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.pressed.connect(action)
	return b


func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh_rows()


func _refresh_rows() -> void:
	_refresh = 0.2
	_again.text = ("BACK" if GameManager.using_pad else "R") + "    RACE AGAIN"
	_change.text = ("START" if GameManager.using_pad else "ESC") + ("    SUNNY ACRES" if GameManager.mode == "story" else "    CHANGE RACER")
	var order := _race.get_standings()
	for i in order.size():
		var s := order[i]
		var me := s.vehicle == _race.player
		_highlights[i].visible = me
		_names[i].text = s.vehicle.racer_name
		_names[i].add_theme_color_override("font_color", UI.MINT if me else UI.PAPER)
		_times[i].text = RaceManager.format_time(s.finish_time) if s.finished else "Racing"
		_times[i].add_theme_color_override("font_color", UI.PAPER if s.finished else UI.MUTED)
