extends Node
## Global game state. Registered as the "GameManager" autoload.
## Keep this small: pausing, shared constants, and anything that must
## survive scene changes (selected character, settings, etc.).

## Physics layer bits. Names match Project Settings > Layer Names > 3D Physics.
const LAYER_WORLD := 1 << 0
const LAYER_VEHICLES := 1 << 1
const LAYER_RIDERS := 1 << 2
const LAYER_PROPS := 1 << 3
const LAYER_TRIGGERS := 1 << 4

signal pause_changed(paused: bool)

const TITLE_SCENE := "res://scenes/ui/title.tscn"
const SELECT_SCENE := "res://scenes/ui/character_select.tscn"
const RACE_SCENE := "res://scenes/race/race.tscn"
const SLOW_RACE_SCENE := "res://scenes/race/slow_race.tscn"
const SUPER_RACE_SCENE := "res://scenes/race/super_race.tscn"

const HUB_SCENE := "res://scenes/adventure/hub.tscn"

## Picked on the title screen's mode menu: "story", "race", "super" or "slow".
var mode := "race"

# --- Adventure (Story mode) ---------------------------------------------------
signal tokens_changed

const ADVENTURE_PATH := "user://adventure.cfg"
## The doors around the Sunny Acres hub (scenes/adventure/hub.tscn). Each
## leads to a race; finishing 1st earns that door's bingo token. "needs" is
## how many tokens open the door. An empty "scene" means not built yet.
const ADVENTURE_TRACKS := [
	{"id": "dog_park", "name": "Dog Park", "scene": RACE_SCENE, "needs": 0,
		"blurb": "3 laps round the dog park"},
	{"id": "hallway", "name": "East Wing Hallway", "scene": SLOW_RACE_SCENE, "needs": 1,
		"blurb": "The slow race to dinner"},
	{"id": "cafeteria", "name": "Cafeteria", "scene": "", "needs": 2,
		"blurb": "Coming soon"},
	{"id": "pool", "name": "Pool Deck", "scene": "", "needs": 3,
		"blurb": "Coming soon"},
]
## The adventure door the player drove through ("" while in the hub).
var story_track := ""
## The door the player last came back through, so the hub can put them
## outside it.
var story_last_track := ""
## Set when the last race earned a new token, for the hub to celebrate.
var story_new_token := false
## Track ids whose bingo token has been won.
var bingo_tokens := {}


func adventure_track(id: String) -> Dictionary:
	for t in ADVENTURE_TRACKS:
		if t["id"] == id:
			return t
	return {}


func token_count() -> int:
	return bingo_tokens.size()


func has_token(id: String) -> bool:
	return bingo_tokens.has(id)


## A door is open when it has a race behind it and enough tokens are held.
func track_open(id: String) -> bool:
	var t := adventure_track(id)
	return not t.is_empty() and t["scene"] != "" and token_count() >= int(t["needs"])


## Returns true if the token is new.
func award_token(id: String) -> bool:
	if id == "" or bingo_tokens.has(id):
		return false
	bingo_tokens[id] = true
	story_new_token = true
	save_adventure()
	tokens_changed.emit()
	return true


func enter_track(id: String) -> void:
	if not track_open(id):
		return
	story_track = id
	go_to(adventure_track(id)["scene"])


func return_to_hub() -> void:
	story_last_track = story_track
	story_track = ""
	go_to(HUB_SCENE)


func reset_adventure() -> void:
	bingo_tokens.clear()
	save_adventure()
	tokens_changed.emit()


func save_adventure() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("adventure", "tokens", bingo_tokens.keys())
	cfg.save(ADVENTURE_PATH)


func load_adventure() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(ADVENTURE_PATH) != OK:
		return
	bingo_tokens.clear()
	for id in cfg.get_value("adventure", "tokens", []):
		if not adventure_track(str(id)).is_empty():
			bingo_tokens[str(id)] = true

## Everyone you can pick on the character select screen. "node" is the
## racer's node name in race.tscn. Portraits are optional: racers without
## one get a snapshot of their 3D preview instead.
const ROSTER := [
	{
		"id": "fred", "name": "Fred", "node": "Player",
		"tagline": "Tinfoil hat. Shopping cart. Zero patience.",
		"vehicle": "res://scenes/vehicles/shopping_cart.tscn",
		"driver": "res://scenes/characters/fred.tscn",
		"ride": "Shopping cart",
		"perk": "Hop on and coast (Space)",
		"stats": {"Speed": 0.6, "Nitro": 0.6, "Handling": 0.8, "Brawling": 0.7},
		"portrait": "res://assets/ui/portraits/fred_portrait.png",
		"victory": "res://assets/ui/portraits/fred_victory.png",
		"lose_line": "OUT-FREDDED!",
	},
	{
		"id": "gail", "name": "Gail", "node": "Gail",
		"tagline": "Jet-powered wheelchair. Hold on to your soup.",
		"vehicle": "res://scenes/vehicles/wheelchair.tscn",
		"driver": "res://scenes/characters/gail.tscn",
		"ride": "Jet wheelchair",
		"perk": "Monster jet nitro, lobs soup cans",
		"stats": {"Speed": 0.6, "Nitro": 1.0, "Handling": 0.7, "Brawling": 0.5},
		"lose_line": "GROUNDED!",
	},
	{
		"id": "gary", "name": "Gurney Gary", "node": "Gary",
		"tagline": "Escaped the ward. Took the bed with him.",
		"vehicle": "res://scenes/vehicles/stretcher.tscn",
		"driver": "res://scenes/characters/gary.tscn",
		"ride": "Runaway stretcher",
		"perk": "Full body cast, jousts with his IV pole",
		"stats": {"Speed": 0.6, "Nitro": 0.6, "Handling": 0.5, "Brawling": 0.9},
		"lose_line": "BACK TO BED!",
	},
	{
		"id": "stan", "name": "Scooter Stan", "node": "Stan",
		"tagline": "Four mph of pure menace. Basket included.",
		"vehicle": "res://scenes/vehicles/mobility_scooter.tscn",
		"driver": "res://scenes/characters/stan.tscn",
		"ride": "Mobility scooter",
		"perk": "Rock-steady handling",
		"stats": {"Speed": 0.6, "Nitro": 0.5, "Handling": 0.9, "Brawling": 0.7},
		"lose_line": "BATTERY FLAT!",
	},
	{
		"id": "wilma", "name": "Walker Wilma", "node": "Wilma",
		"tagline": "Never misses her daily steps. Or your face.",
		"vehicle": "res://scenes/vehicles/walker.tscn",
		"driver": "res://scenes/characters/walker_wilma.tscn",
		"ride": "Zimmer frame (on foot!)",
		"perk": "Shuffle-step lunges, slams her walker down on rivals",
		"lose_line": "SHE'S FALLEN AND CAN'T GET UP!",
	},
	{
		"id": "golf", "name": "Carl & Mavis", "node": "GolfCart",
		"tagline": "Fifty years married. Still fighting over the clubs.",
		"vehicle": "res://scenes/vehicles/golf_cart.tscn",
		"driver": "res://scenes/characters/golf_carl.tscn",
		"ride": "Tiny two-seat golf cart",
		"perk": "Carl drives, Mavis swings a golf club",
		"lose_line": "OUT OF BOUNDS!",
	},
	{
		"id": "sid", "name": "Segway Sid", "node": "Sid",
		"tagline": "Leads the mall tour. Leans into every corner.",
		"vehicle": "res://scenes/vehicles/segway.tscn",
		"driver": "res://scenes/characters/segway_sid.tscn",
		"ride": "Segway",
		"perk": "Lean steering, but one good hit and he's over",
		"lose_line": "TOUR CANCELLED!",
	},
	{
		"id": "clyde", "name": "Crutches Clyde", "node": "Clyde",
		"tagline": "Broke his leg skydiving. Still not slowing down.",
		"vehicle": "res://scenes/vehicles/crutches.tscn",
		"driver": "res://scenes/characters/crutches_clyde.tscn",
		"ride": "Crutches",
		"perk": "Vaults along on crutches and is very hard to break",
		"lose_line": "BENCHED!",
	},
	{
		"id": "elaine", "name": "Elliptical Elaine", "node": "Elaine",
		"tagline": "Never skipped leg day. Never skipped any day.",
		"vehicle": "res://scenes/vehicles/elliptical.tscn",
		"driver": "res://scenes/characters/elliptical_elaine.tscn",
		"ride": "Elliptical",
		"perk": "Kicks only, but every kick sends a ride skidding",
		"lose_line": "CARDIO FAIL!",
	},
	{
		"id": "merle", "name": "Mower Merle", "node": "Merle",
		"tagline": "Get off his lawn. Get off ANY lawn.",
		"vehicle": "res://scenes/vehicles/mower.tscn",
		"driver": "res://scenes/characters/mower_merle.tscn",
		"ride": "Ride-on mower",
		"perk": "Heavy tank with a leg-chewing blade, no fists",
		"lose_line": "MOWED DOWN!",
	},
	{
		"id": "cyril", "name": "Cyclin' Cyril", "node": "Cyril",
		"tagline": "Forty years of club rides. Still wears the lycra.",
		"vehicle": "res://scenes/vehicles/bicycle.tscn",
		"driver": "res://scenes/characters/bike_cyril.tscn",
		"ride": "Bicycle",
		"perk": "Fastest on the grid, but a big crash sends him over the bars",
		"lose_line": "PUNCTURED!",
	},
]

## Who the player picked on the character select screen (a ROSTER id).
var selected_character := "fred"
var using_pad := false
## Snapshots of the 3D previews, by character id (see character_select.gd).
var preview_portraits := {}


## Start the game fullscreen (F11 or Alt+Enter toggles).
@export var start_fullscreen := true

# --- Player settings (pause menu), saved to user://settings.cfg ---------------
signal settings_changed

const SETTINGS_PATH := "user://settings.cfg"
## Killcam (slow-mo limb cam) levels: name, chance per limb, seconds between.
const KILLCAM_LEVELS := [
	{"name": "Off", "chance": 0.0, "cooldown": 0.0},
	{"name": "Rare", "chance": 0.25, "cooldown": 20.0},
	{"name": "Sometimes", "chance": 0.5, "cooldown": 10.0},
	{"name": "Always", "chance": 1.0, "cooldown": 0.0},
]
const SETTING_DEFAULTS := {
	"cam_distance": 1.0, # x the chase view's distance behind
	"cam_height": 1.0, # x its height
	"cam_fov": 70.0,
	"cam_shake": 1.0, # x screen shake
	"killcam": 2, # KILLCAM_LEVELS index: Sometimes
	"wipeout_slowmo": true, # slow-mo when you get knocked off
	"effects_volume": 0.85,
	"motor_volume": 0.80,
	"cue_volume": 0.90,
	"music_volume": 0.45,
}
var settings := SETTING_DEFAULTS.duplicate()


func setting(key: String) -> Variant:
	return settings.get(key, SETTING_DEFAULTS.get(key))


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	settings_changed.emit()
	save_settings()


func reset_settings() -> void:
	settings = SETTING_DEFAULTS.duplicate()
	settings_changed.emit()
	save_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in settings:
		cfg.set_value("game", k, settings[k])
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for k in SETTING_DEFAULTS:
		settings[k] = cfg.get_value("game", k, SETTING_DEFAULTS[k])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	load_adventure()
	Sfx.setup_mix()
	settings_changed.connect(_update_mix)
	_update_mix()
	_add_item_action()
	_add_boost_action()
	_add_standings_action()
	# Godot's default focus directions include a pad, but the default
	# accept/cancel bindings here are keyboard-only. Include GUI buttons.
	_add_pad_binding("ui_accept", JOY_BUTTON_A)
	_add_pad_binding("ui_cancel", JOY_BUTTON_B)
	if start_fullscreen and not OS.has_feature("editor_hint") and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


## "use_item" (Q / Right Ctrl / gamepad X), added here so the input map in
## project.godot doesn't have to be touched. Rebind in the Input Map if you
## add it there yourself.
func _add_item_action() -> void:
	if InputMap.has_action("use_item"):
		return
	InputMap.add_action("use_item", 0.2)
	for key in [KEY_Q, KEY_CTRL]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event("use_item", ev)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_X
	InputMap.action_add_event("use_item", pad)


## "boost" (F / click either gamepad stick) fires the nitro tank. The action
## called "nitro" in project.godot is the drift button.
func _add_boost_action() -> void:
	if InputMap.has_action("boost"):
		return
	InputMap.add_action("boost", 0.5)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	InputMap.action_add_event("boost", key)
	for stick in [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = stick
		InputMap.action_add_event("boost", pad)


func _update_mix() -> void:
	Sfx.set_gain(Sfx.WORLD, float(setting("effects_volume")))
	Sfx.set_gain(Sfx.MOTORS, float(setting("motor_volume")))
	Sfx.set_gain(Sfx.CUES, float(setting("cue_volume")))
	Sfx.set_gain(Sfx.MUSIC, float(setting("music_volume")))


func _add_pad_binding(action: StringName, index: JoyButton) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton:
			return
	var button := InputEventJoypadButton.new()
	button.button_index = index
	InputMap.action_add_event(action, button)


func _add_standings_action() -> void:
	if InputMap.has_action("standings"):
		return
	InputMap.add_action("standings")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_TAB
	InputMap.action_add_event("standings", key)
	_add_pad_binding("standings", JOY_BUTTON_LEFT_SHOULDER)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_F11 or (k.keycode == KEY_ENTER and k.alt_pressed):
			toggle_fullscreen()
			return
	# Pausing only makes sense mid-race (not on the menus or the title demo).
	var race := get_tree().get_first_node_in_group("race_manager")
	if race == null or race.get("demo"):
		return
	if get_tree().paused and event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_Q:
		go_to(TITLE_SCENE)
	elif get_tree().paused and event.is_action_pressed("ui_cancel"):
		set_paused(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		if race.player_finished():
			if mode == "story":
				return_to_hub()
			else:
				go_to(SELECT_SCENE)
		else:
			set_paused(not get_tree().paused)


func set_paused(value: bool) -> void:
	get_tree().paused = value
	pause_changed.emit(value)


func toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


## Change scene, undoing any pause or slow-mo left over from the last one.
func go_to(scene_path: String) -> void:
	Engine.time_scale = 1.0
	if get_tree().paused:
		set_paused(false)
	get_tree().change_scene_to_file(scene_path)


## The scene that follows character select for the current mode (Story
## starts in the Sunny Acres hub).
func race_scene() -> String:
	if mode == "story":
		return HUB_SCENE
	return {"slow": SLOW_RACE_SCENE, "super": SUPER_RACE_SCENE}.get(mode, RACE_SCENE)


func character(id: String = selected_character) -> Dictionary:
	for c in ROSTER:
		if c["id"] == id:
			return c
	return ROSTER[0]


## The concept gallery doubles as a portrait atlas for the roster and HUD.
const PORTRAITS := {
	"fred": Rect2(78, 160, 166, 166), "gail": Rect2(342, 165, 160, 160),
	"gary": Rect2(582, 173, 147, 147), "stan": Rect2(806, 174, 167, 167),
	"wilma": Rect2(1034, 169, 162, 162), "golf": Rect2(1322, 205, 142, 142),
	"sid": Rect2(51, 673, 157, 157), "clyde": Rect2(336, 666, 160, 160),
	"elaine": Rect2(539, 645, 160, 160), "merle": Rect2(789, 694, 150, 150),
	"cyril": Rect2(1070, 674, 154, 154), "doppel": Rect2(1288, 674, 168, 168),
}


func portrait_for(id: String, victory := false) -> Texture2D:
	var c := character(id)
	if PORTRAITS.has(id) and not (victory and c.has("victory")):
		if not preview_portraits.has(id):
			var face := AtlasTexture.new()
			face.atlas = load("res://assets/ui/portraits/cast.png")
			face.region = PORTRAITS[id]
			face.filter_clip = true
			preview_portraits[id] = face
		return preview_portraits[id]
	var key := "victory" if victory and c.has("victory") else "portrait"
	if c.has(key) and ResourceLoader.exists(c[key]):
		return load(c[key])
	return preview_portraits.get(id)
