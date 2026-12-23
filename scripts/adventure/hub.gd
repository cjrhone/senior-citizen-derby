extends Node3D
## Adventure hub: the grounds of Sunny Acres. The player drives their picked
## racer around freely; each door leads to a race (GameManager.ADVENTURE_TRACKS)
## and opens once enough bingo tokens are held. Winning a race earns its token.
##
## Everything here is built in code from boxes and labels (placeholder art),
## so the layout lives in DOORS and the _build_* functions below.

const RACE := preload("res://scenes/race/race.tscn")
const BALL := preload("res://scenes/props/ball.tscn")
const CRATE := preload("res://scenes/props/crate.tscn")

## Half the width of the square grounds (m).
const HALF := 60.0
## Where each door stands: "at" is the middle of the doorway on the ground,
## "out" points away from the wall it is set in.
const DOORS := {
	"dog_park": {"at": Vector3(HALF - 1.0, 0, 0), "out": Vector3(-1, 0, 0), "color": Color(0.35, 0.75, 0.3)},
	"hallway": {"at": Vector3(-18, 0, -46.0), "out": Vector3(0, 0, 1), "color": Color(0.45, 0.8, 1.0)},
	"cafeteria": {"at": Vector3(18, 0, -46.0), "out": Vector3(0, 0, 1), "color": Color(1.0, 0.6, 0.25)},
	"pool": {"at": Vector3(-HALF + 1.0, 0, 0), "out": Vector3(1, 0, 0), "color": Color(0.3, 0.55, 1.0)},
}
const SPAWN := Vector3(0, 0.6, 30)
## Seconds after a wipeout before the racer is put back on their ride.
@export var respawn_delay := 2.5
## Doors closer than this (m) show their details on screen.
@export var prompt_range := 14.0

var player: DerbyVehicle
var _safe: Transform3D
var _safe_t := 0.0
var _respawn_t := -1.0
var _leaving := false
var _tokens_label: Label
var _prompt: Label
var _message: Label
var _message_t := 0.0
var _fade: ColorRect
var _bonk_cd := 0.0


func _ready() -> void:
	_build_world()
	for id in DOORS:
		_build_door(id)
	_build_props()
	_spawn_player()
	_build_ui()
	if GameManager.story_new_token:
		GameManager.story_new_token = false
		_say("BINGO TOKEN EARNED!  %d / %d" % [GameManager.token_count(), GameManager.ADVENTURE_TRACKS.size()], 4.0)
		Sfx.play("fanfare", null, -4.0, 0.0)
	else:
		_say("Welcome to Sunny Acres", 3.0)


# --- Player -------------------------------------------------------------------

## The racers live in race.tscn, so borrow the picked one from a spare copy
## of it (that keeps every racer's own setup in one place).
func _spawn_player() -> void:
	var race := RACE.instantiate()
	var pick: Dictionary = GameManager.character()
	var v := race.get_node_or_null(NodePath(pick["node"])) as DerbyVehicle
	if v == null:
		v = race.get_node("Player") as DerbyVehicle
	race.remove_child(v)
	v.owner = null
	race.free()
	var ai := v.get_node_or_null("AI")
	if ai:
		v.remove_child(ai)
		ai.free()
	v.player_controlled = true
	# Start outside the door they just came back through, else at the gate.
	var start := _facing(SPAWN, Vector3(0, 0, -1))
	if DOORS.has(GameManager.story_last_track):
		var d: Dictionary = DOORS[GameManager.story_last_track]
		start = _facing(d["at"] + d["out"] * 9.0 + Vector3.UP * 0.6, d["out"])
	v.transform = start
	add_child(v)
	player = v
	_safe = start
	v.rider_ejected.connect(func(_reason): _respawn_t = respawn_delay)
	var cam := ChaseCamera.new()
	cam.name = "ChaseCamera"
	cam.fov = 70.0
	cam.vehicle = v
	add_child(cam)
	cam.global_position = start.origin - start.basis.z * 5.0 + Vector3.UP * 2.5
	cam.current = true


## A transform at `at` whose forward (+Z, the way rides drive) is `fwd`.
static func _facing(at: Vector3, fwd: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)), at)


func _physics_process(delta: float) -> void:
	if player == null or _leaving:
		return
	_bonk_cd = maxf(_bonk_cd - delta, 0.0)
	# Remember the last place they were driving happily, to respawn there.
	_safe_t += delta
	if _safe_t > 1.0 and player.has_rider() and player.is_grounded() and player.global_basis.y.y > 0.8:
		_safe_t = 0.0
		_safe = _facing(player.global_position + Vector3.UP * 0.3, player.global_basis.z * Vector3(1, 0, 1))
	if _respawn_t >= 0.0:
		_respawn_t -= delta
		if _respawn_t < 0.0:
			player.respawn_at(_safe)
	if Input.is_action_just_pressed("respawn") or player.global_position.y < -8.0:
		_respawn_t = -1.0
		player.respawn_at(_safe if player.global_position.y > -8.0 else _facing(SPAWN, Vector3(0, 0, -1)))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave(func(): GameManager.go_to(GameManager.TITLE_SCENE))


func _leave(then: Callable) -> void:
	if _leaving:
		return
	_leaving = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	tw.tween_callback(then)


# --- Doors --------------------------------------------------------------------

func _build_door(id: String) -> void:
	var track: Dictionary = GameManager.adventure_track(id)
	var d: Dictionary = DOORS[id]
	var open := GameManager.track_open(id)
	var col: Color = d["color"]
	var root := Node3D.new()
	root.name = "Door_" + id
	root.transform = _facing(d["at"], d["out"])
	add_child(root)
	# Frame: two posts and a lintel, in the door's colour.
	var frame := _mat(col)
	for x in [-3.6, 3.6]:
		_box(root, Vector3(0.8, 6.0, 0.8), Vector3(x, 3.0, 0.2), frame, true)
	_box(root, Vector3(8.0, 1.2, 0.8), Vector3(0, 6.2, 0.2), frame, true)
	# The doorway itself: a glowing opening, or a shut grey door you bonk off.
	var panel_mat := _mat(col.lightened(0.3), true) if open else _mat(Color(0.32, 0.32, 0.36))
	_box(root, Vector3(6.4, 5.6, 0.3), Vector3(0, 2.8, -0.1), panel_mat, true)
	if not open:
		_box(root, Vector3(0.5, 0.5, 0.2), Vector3(0, 2.6, 0.15), _mat(Color(0.9, 0.75, 0.2))) # padlock
	_label(root, String(track["name"]).to_upper(), Vector3(0, 7.9, 0.3), 220, Color.WHITE)
	var status := "OPEN"
	var status_col := Color(0.6, 1.0, 0.5)
	if GameManager.has_token(id):
		status = "TOKEN WON"
		status_col = Color(1.0, 0.85, 0.2)
	elif track["scene"] == "":
		status = "COMING SOON"
		status_col = Color(0.8, 0.8, 0.85)
	elif not open:
		status = "NEEDS %d BINGO TOKEN%s" % [track["needs"], "" if track["needs"] == 1 else "S"]
		status_col = Color(1.0, 0.5, 0.4)
	_label(root, status, Vector3(0, 6.2, 0.65), 120, status_col)
	# Driving up to the door: go racing, or get told why not.
	var area := Area3D.new()
	area.collision_layer = GameManager.LAYER_TRIGGERS
	area.collision_mask = GameManager.LAYER_VEHICLES
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 4.0, 2.4)
	shape.shape = box
	area.position = Vector3(0, 2.0, 1.6)
	area.add_child(shape)
	root.add_child(area)
	area.body_entered.connect(_on_door.bind(id))


func _on_door(body: Node3D, id: String) -> void:
	if body != player or _leaving:
		return
	var track: Dictionary = GameManager.adventure_track(id)
	if GameManager.track_open(id):
		Sfx.play("item_get", null, -3.0, 0.0)
		_say("%s!" % String(track["name"]).to_upper(), 2.0)
		_leave(func(): GameManager.enter_track(id))
		return
	if _bonk_cd > 0.0:
		return
	_bonk_cd = 1.5
	Sfx.play("can_clank", null, -6.0, 0.1)
	if track["scene"] == "":
		_say("%s isn't open yet. Coming soon!" % track["name"], 2.5)
	else:
		var short: int = int(track["needs"]) - GameManager.token_count()
		_say("Locked: %d more bingo token%s needed" % [short, "" if short == 1 else "s"], 2.5)


# --- World --------------------------------------------------------------------

func _build_world() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.55, 0.85)
	sky_mat.sky_horizon_color = Color(0.75, 0.82, 0.9)
	sky_mat.ground_bottom_color = Color(0.3, 0.3, 0.3)
	sky_mat.ground_horizon_color = Color(0.75, 0.82, 0.9)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)

	var geo := Node3D.new()
	geo.name = "Geometry"
	add_child(geo)
	var lawn := _mat(Color(0.36, 0.62, 0.3))
	var path := _mat(Color(0.56, 0.53, 0.48))
	var hedge := _mat(Color(0.18, 0.42, 0.2))
	var brick := _mat(Color(0.8, 0.62, 0.5))
	_box(geo, Vector3(HALF * 2 + 40, 1, HALF * 2 + 40), Vector3(0, -0.5, 0), lawn, true)
	# Paths: a cross from the gate to the building and between the side
	# gates, and a ring round the fountain (visual only, just above the lawn).
	_box(geo, Vector3(8, 0.04, 82), Vector3(0, 0.02, -5), path)
	_box(geo, Vector3(HALF * 2 - 2, 0.04, 8), Vector3(0, 0.025, 0), path)
	_box(geo, Vector3(56, 0.04, 6), Vector3(0, 0.03, -41), path)
	var ring := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 12.0
	disc.bottom_radius = 12.0
	disc.height = 0.04
	disc.material = path
	ring.mesh = disc
	ring.position = Vector3(0, 0.035, 0)
	geo.add_child(ring)
	# Hedges round the edge (the side gates are set into them).
	for side in [-1.0, 1.0]:
		_box(geo, Vector3(2, 3, HALF * 2), Vector3(side * HALF, 1.5, 0), hedge, true)
		_box(geo, Vector3(HALF * 2, 3, 2), Vector3(0, 1.5, side * HALF), hedge, true)
	# The main building along the north side.
	_box(geo, Vector3(84, 11, 12), Vector3(0, 5.5, -52.3), brick, true)
	_box(geo, Vector3(86, 1.0, 14), Vector3(0, 11.5, -52.3), _mat(Color(0.45, 0.25, 0.2)))
	_label(geo, "SUNNY ACRES", Vector3(0, 9.6, -46.2), 420, Color(1.0, 0.85, 0.3))
	_label(geo, "RETIREMENT COMMUNITY", Vector3(0, 8.3, -46.2), 130, Color.WHITE)
	for x in [-34, -8, 8, 34]:
		_box(geo, Vector3(4, 3, 0.2), Vector3(x, 3.5, -46.25), _mat(Color(0.6, 0.8, 0.95), true)) # windows
	# Fountain in the middle.
	_cylinder(geo, 4.5, 0.9, Vector3(0, 0.45, 0), _mat(Color(0.75, 0.75, 0.78)), true)
	_cylinder(geo, 3.9, 0.2, Vector3(0, 0.9, 0), _mat(Color(0.35, 0.65, 0.95), true))
	_cylinder(geo, 0.6, 3.0, Vector3(0, 1.5, 0), _mat(Color(0.75, 0.75, 0.78)), true)
	# Trees.
	var trunk := _mat(Color(0.42, 0.28, 0.18))
	var leaves := _mat(Color(0.22, 0.5, 0.22))
	for p in [Vector3(-30, 0, 28), Vector3(30, 0, 30), Vector3(-42, 0, -22), Vector3(42, 0, -24),
			Vector3(-24, 0, -18), Vector3(26, 0, 14), Vector3(-44, 0, 44), Vector3(46, 0, 46)]:
		_cylinder(geo, 0.5, 4.0, p + Vector3.UP * 2.0, trunk, true)
		var crown := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 3.0
		ball.height = 5.0
		ball.material = leaves
		crown.mesh = ball
		crown.position = p + Vector3.UP * 5.5
		geo.add_child(crown)
	# A couple of ramps to mess about on.
	var ramp := _mat(Color(0.2, 0.45, 0.85))
	for spec in [[Vector3(-22, 0.55, 36), 0.0], [Vector3(30, 0.55, -8), PI * 0.5]]:
		var r := _box(geo, Vector3(5, 0.3, 7), spec[0], ramp, true)
		r.rotation = Vector3(-0.2, spec[1], 0)
	# Front gate behind the start.
	for x in [-5.0, 5.0]:
		_box(geo, Vector3(1.2, 5, 1.2), Vector3(x, 2.5, HALF - 1.5), brick, true)
	_box(geo, Vector3(11.2, 1.0, 1.2), Vector3(0, 5.5, HALF - 1.5), brick)
	var welcome := _label(geo, "WELCOME", Vector3(0, 5.5, HALF - 2.2), 130, Color.WHITE)
	welcome.rotation.y = PI


## Things to smash into: giant tennis balls and crates.
func _build_props() -> void:
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)
	for p in [Vector3(-12, 1.2, 16), Vector3(14, 1.2, 20), Vector3(-34, 1.2, 8), Vector3(36, 1.2, -34), Vector3(-10, 1.2, -30)]:
		var b := BALL.instantiate() as Node3D
		b.position = p
		props.add_child(b)
	for stack in [Vector3(18, 0, -22), Vector3(-36, 0, -36), Vector3(40, 0, 22)]:
		for i in 6:
			var c := CRATE.instantiate() as Node3D
			c.position = stack + Vector3((i % 3 - 1) * 0.85, 0.45 + (i / 3) * 0.85, 0)
			props.add_child(c)


func _mat(color: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.6
	return m


## A box mesh, with a static collider when `solid`.
func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material, solid := false) -> Node3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	if not solid:
		mi.position = at
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.collision_layer = GameManager.LAYER_WORLD
	body.position = at
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	body.add_child(mi)
	parent.add_child(body)
	return body


func _cylinder(parent: Node3D, radius: float, height: float, at: Vector3, mat: Material, solid := false) -> Node3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.material = mat
	mi.mesh = mesh
	if not solid:
		mi.position = at
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.collision_layer = GameManager.LAYER_WORLD
	body.position = at
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius
	cs.height = height
	shape.shape = cs
	body.add_child(shape)
	body.add_child(mi)
	parent.add_child(body)
	return body


func _label(parent: Node3D, text: String, at: Vector3, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = maxi(size / 6, 12)
	l.pixel_size = 0.005
	l.modulate = color
	l.outline_modulate = Color(0.1, 0.05, 0.02)
	l.position = at
	parent.add_child(l)
	return l


# --- UI -----------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var top := VBoxContainer.new()
	top.position = Vector2(36, 28)
	root.add_child(top)
	top.add_child(_ui_label("SUNNY ACRES", 44, Color(1.0, 0.85, 0.3)))
	_tokens_label = _ui_label("", 32, Color.WHITE)
	top.add_child(_tokens_label)
	_refresh_tokens()
	GameManager.tokens_changed.connect(_refresh_tokens)

	_message = _ui_label("", 64, Color(1.0, 0.93, 0.75))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_message.offset_left = -900.0
	_message.offset_right = 900.0
	_message.offset_top = 150.0
	root.add_child(_message)

	_prompt = _ui_label("", 34, Color.WHITE)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -800.0
	_prompt.offset_right = 800.0
	_prompt.offset_top = -190.0
	_prompt.offset_bottom = -90.0
	root.add_child(_prompt)

	var hint := _ui_label("Drive into a door to race  ·  W/S A/D drive  ·  Shift drift  ·  R reset  ·  C camera  ·  Esc title", 22, Color(1, 1, 1, 0.75))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -56.0
	root.add_child(hint)

	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, 0.6)


func _ui_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", maxi(size / 5, 6))
	return l


func _refresh_tokens() -> void:
	_tokens_label.text = "Bingo tokens: %d / %d" % [GameManager.token_count(), GameManager.ADVENTURE_TRACKS.size()]


func _say(text: String, seconds: float) -> void:
	if _message == null:
		return
	_message.text = text
	_message_t = seconds


func _process(delta: float) -> void:
	if _message_t > 0.0:
		_message_t -= delta
		_message.modulate.a = clampf(_message_t * 2.0, 0.0, 1.0)
		if _message_t <= 0.0:
			_message.text = ""
	if player == null:
		return
	# Details of the nearest door, when close.
	var best := ""
	var best_d := prompt_range
	for id in DOORS:
		var dist: float = player.global_position.distance_to(DOORS[id]["at"])
		if dist < best_d:
			best = id
			best_d = dist
	if best == "":
		_prompt.text = ""
		return
	var track: Dictionary = GameManager.adventure_track(best)
	var line := String(track["blurb"])
	if GameManager.track_open(best):
		line += "  ·  drive in to race"
		if GameManager.has_token(best):
			line += " again (token won)"
		else:
			line += " (finish 1st for the bingo token)"
	elif track["scene"] != "":
		line = "Locked: needs %d bingo token%s" % [track["needs"], "" if track["needs"] == 1 else "s"]
	_prompt.text = "%s\n%s" % [String(track["name"]).to_upper(), line]
