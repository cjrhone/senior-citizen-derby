extends Control
## Character select. Portraits of everyone in GameManager.ROSTER sit in a
## grid on the left (it grows with the roster), the highlighted racer's
## details are in the middle, and on the right they drive along on a
## turning pedestal so you can see them in motion.
## A/D/W/S, arrows, stick or mouse choose; Enter / Space / (A) races.

const RacerStats := preload("res://scripts/characters/racer_stats.gd")
const UI := preload("res://scripts/ui/derby_style.gd")

## Camera turns per second (radians) around the racer.
@export var spin_speed := 0.34
## Gap between the racers' lanes in the preview studio (m).
@export var lane_spacing := 60.0
## How hard the previewed racer pushes (0 = stands still, 1 = flat out).
@export_range(0.0, 1.0) var preview_throttle := 1.0
## Preview camera: field of view, and how much room to leave round the racer.
@export var camera_fov := 38.0
@export var camera_padding := 1.08
## Size (px) of the portraits rendered from the 3D models.
@export var portrait_size := 256
@export var portrait_backdrop := Color(0.2, 0.14, 0.34)

const GOLD := UI.GOLD

## Road stripes that stay put in the world, so they slide under the racer
## as the pedestal travels with them.
const PEDESTAL_SHADER := """
shader_type spatial;
uniform vec3 base : source_color = vec3(0.18, 0.12, 0.27);
uniform vec3 stripe : source_color = vec3(0.28, 0.20, 0.39);
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float band = step(0.5, fract(world_pos.z * 0.55));
	float dash = step(0.92, fract(world_pos.x * 0.5 + 0.46));
	ALBEDO = mix(mix(base, stripe, band), vec3(0.9, 0.75, 0.3), dash * band);
	ROUGHNESS = 0.7;
}
"""

var _index := 0
var _vehicles: Array[DerbyVehicle] = []
## Per racer: where their visual middle is relative to the vehicle, how
## big they are and how tall (measured once they have settled).
var _centres: Array[Vector3] = []
var _radii: Array[float] = []
var _heights: Array[float] = []
var _viewport: SubViewport
var _pivot: Node3D
var _camera: Camera3D
var _pedestal: MeshInstance3D
var _busy := false
## False until the racers have settled and had their portraits taken.
var _rolling := false

var _name: Label
var _tagline: Label
var _ride: Label
var _weapon_icon: TextureRect
var _weapon_name: Label
var _weapon_desc: Label
var _stat_nums := {}
var _tiles: Array[Button] = []
var _tile_faces: Array[TextureRect] = []
var _columns := 3
var _fade: ColorRect
var _spin_wait := 0.0
var _dragging := false
var _hint: Label
var _start_button: Button
var _rotate_hint: Label


func _ready() -> void:
	for i in GameManager.ROSTER.size():
		if GameManager.ROSTER[i]["id"] == GameManager.selected_character:
			_index = i
	_build_ui()
	_build_studio()
	_show(_index, false)
	create_tween().tween_property(_fade, "color:a", 0.0, 0.4)
	_settle_and_shoot()


# --- 3D preview ------------------------------------------------------

func _build_studio() -> void:
	var stage := Node3D.new()
	_viewport.add_child(stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 1.0)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)

	# One endless invisible floor; each racer gets their own lane on it.
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	stage.add_child(floor_body)

	for i in GameManager.ROSTER.size():
		var c: Dictionary = GameManager.ROSTER[i]
		var v := load(c["vehicle"]).instantiate() as DerbyVehicle
		v.player_controlled = false
		v.locked = true
		v.racer_name = c["name"]
		v.driver_scene = load(c["driver"])
		v.position = Vector3(i * lane_spacing, 0.45, 0)
		stage.add_child(v)
		_vehicles.append(v)
		_centres.append(Vector3.ZERO)
		_radii.append(1.4)
		_heights.append(1.8)
		# The name is already on the panel; no floating tag needed here.
		for tag in v.find_children("*", "Label3D", true, false):
			tag.visible = false

	# The pedestal is only a picture: it glides along under whoever is
	# being previewed.
	_pedestal = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.08
	disc.height = 0.3
	disc.radial_segments = 64
	var shader := Shader.new()
	shader.code = PEDESTAL_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	disc.material = mat
	_pedestal.mesh = disc
	stage.add_child(_pedestal)

	_pivot = Node3D.new()
	stage.add_child(_pivot)
	_camera = Camera3D.new()
	_camera.fov = camera_fov
	_camera.far = 40.0
	_pivot.add_child(_camera)
	_camera.current = true
	# Lights ride with the camera, so it reads as the racer turning.
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 35, 0)
	key.light_energy = 0.85
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 20.0
	_pivot.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, -150, 0)
	rim.light_color = Color(0.6, 0.75, 1.0)
	rim.light_energy = 0.6
	_pivot.add_child(rim)


func _physics_process(delta: float) -> void:
	if _pivot == null:
		return
	_hint.text = "D-PAD    Choose       B    Back" if GameManager.using_pad else "W A S D  /  Arrows    Choose       ESC    Back"
	_rotate_hint.text = "Right stick to rotate" if GameManager.using_pad else "Drag to rotate"
	_start_button.text = "A     START RACE" if GameManager.using_pad else "ENTER     START RACE"
	# Drive the racer being previewed straight down their lane; everyone
	# else waits with the brakes on.
	for i in _vehicles.size():
		var v := _vehicles[i]
		var go := _rolling and i == _index and not _busy
		v.locked = not go
		if not go:
			v.input_throttle = 0.0
			v.input_steer = 0.0
			continue
		var ahead := Vector3(i * lane_spacing, v.global_position.y, v.global_position.z + 8.0)
		var to := ahead - v.global_position
		var fwd := v.global_basis.z
		fwd.y = 0.0
		v.input_throttle = preview_throttle
		v.input_brake = 0.0
		v.input_steer = clampf(fwd.signed_angle_to(to, Vector3.UP) * 2.5, -1.0, 1.0)
	if not _busy:
		_spin_wait = maxf(0.0, _spin_wait - delta)
		var pads := Input.get_connected_joypads()
		var stick := Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_X) if not pads.is_empty() else 0.0
		if absf(stick) > 0.22:
			_pivot.rotation.y += delta * stick * 3.5
			_spin_wait = 3.0
		elif not _dragging and _spin_wait == 0.0:
			_pivot.rotation.y += spin_speed * delta
	_frame_racer(false)


func _rotate_preview(event: InputEvent) -> void:
	if _busy:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_pivot.rotation.y += event.relative.x * 0.011
		_spin_wait = 3.0


## Keep the camera and pedestal centred on the racer (not on the ride's
## origin, which for pushers like Fred is well ahead of the driver).
func _frame_racer(snap: bool) -> void:
	var v := _vehicles[_index]
	var centre := v.global_transform * _centres[_index]
	centre.y = 0.0
	var radius := _radii[_index]
	var height := _heights[_index]
	_pedestal.position = centre + Vector3.DOWN * 0.15
	_pedestal.scale = Vector3(radius + 0.45, 1.0, radius + 0.45)
	_pivot.position = centre
	# Far enough back to fit the racer's length and height in the window.
	var aspect := float(_viewport.size.x) / maxf(_viewport.size.y, 1.0)
	var half_v := tan(deg_to_rad(camera_fov) * 0.5)
	var need := maxf((radius + 0.3) / (half_v * aspect), (height * 0.5 + 0.35) / half_v)
	var dist := need * camera_padding + (radius + 0.3) * 0.65 # the near rim looms larger
	var look := Vector3(0, height * 0.35, 0)
	var from := Vector3(0, height * 0.35 + dist * 0.22, dist)
	_camera.transform = Transform3D(Basis.looking_at(look - from), from)
	if snap:
		for n: Node3D in [_pedestal, _pivot, _camera]:
			n.reset_physics_interpolation()


## Find the visual middle, size and height of racer i from their meshes.
func _measure(i: int) -> void:
	var v := _vehicles[i]
	var box := AABB()
	var first := true
	for n in v.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g is Label3D or g is CPUParticles3D or g is GPUParticles3D or not g.is_visible_in_tree():
			continue
		var b := g.global_transform * g.get_aabb()
		if b.size.length() > 8.0:
			continue # something huge and not part of the racer
		box = b if first else box.merge(b)
		first = false
	# The driver's skinned mesh reports a rest-pose box, so go by where
	# their body parts really are.
	for n in v.find_children("*", "PhysicalBone3D", true, false):
		var at := (n as PhysicalBone3D).global_position
		var b := AABB(at - Vector3.ONE * 0.2, Vector3.ONE * 0.4)
		box = b if first else box.merge(b)
		first = false
	if first:
		return
	var mid := box.get_center()
	mid.y = v.global_position.y
	_centres[i] = v.global_transform.affine_inverse() * mid
	_radii[i] = clampf(maxf(box.size.x, box.size.z) * 0.5, 0.8, 3.0)
	_heights[i] = clampf(box.end.y, 1.2, 3.0)


## Let everyone settle into their seats, measure them, take portraits of
## anyone without one, then set the previewed racer rolling.
func _settle_and_shoot() -> void:
	await get_tree().create_timer(0.6).timeout
	for i in _vehicles.size():
		_measure(i)
	_frame_racer(true)
	var missing: Array[int] = []
	for i in GameManager.ROSTER.size():
		var id: String = GameManager.ROSTER[i]["id"]
		if GameManager.portrait_for(id) == null:
			missing.append(i)
	if not missing.is_empty():
		var booth := SubViewport.new()
		booth.size = Vector2i(portrait_size, portrait_size)
		booth.transparent_bg = true
		booth.msaa_3d = Viewport.MSAA_4X
		booth.world_3d = _viewport.find_world_3d()
		booth.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(booth)
		var cam := Camera3D.new()
		cam.fov = 30.0
		cam.far = 40.0
		booth.add_child(cam)
		cam.current = true
		for i in missing:
			var head := _head_position(_vehicles[i])
			var front := _vehicles[i].global_basis.z
			var side := _vehicles[i].global_basis.x
			cam.look_at_from_position(head + front * 2.0 + side * 0.7 + Vector3.UP * 0.4, head + Vector3.UP * 0.04)
			cam.reset_physics_interpolation()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := booth.get_texture().get_image()
			if img == null or img.is_empty():
				continue
			img.convert(Image.FORMAT_RGBA8)
			var card := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
			card.fill(portrait_backdrop)
			card.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
			var id: String = GameManager.ROSTER[i]["id"]
			GameManager.preview_portraits[id] = ImageTexture.create_from_image(card)
			_set_tile_face(i)
		booth.queue_free()
	_rolling = true


func _head_position(v: DerbyVehicle) -> Vector3:
	if v.rider == null:
		return v.global_position + Vector3.UP * 1.3
	for n in v.rider.find_children("*", "PhysicalBone3D", true, false):
		if String((n as PhysicalBone3D).bone_name).ends_with("Head"):
			return (n as PhysicalBone3D).global_position
	return v.rider.get_focus_body().global_position + Vector3.UP * 0.45


# --- UI ----------------------------------------------------------------

func _build_ui() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color("241533"))
	grad.add_point(0.46, Color("593461"))
	grad.set_color(2, Color("164252"))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 1)
	var bg_tex := TextureRect.new()
	bg_tex.texture = gt
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(bg_tex)

	UI.stripes(self, Vector2(50, 58), 62)
	UI.label(self, "CHOOSE YOUR RACER", Rect2(111, 28, 1226, 112), 70, UI.PAPER, true)
	var race_name: String = {"slow": "SLOW RACE", "super": "SUPERSPEED"}.get(GameManager.mode, "DOG PARK DERBY")
	UI.badge(self, race_name, Rect2(-474, 55, 417, 65), 32, UI.MINT, UI.RIGHT)
	for i in 5:
		UI.plate(self, Rect2(620 + i * 116, 175, 80, 694), Color("ffe2ee0d"), Vector2.ZERO, 4, -0.28)

	_build_portrait_grid()

	# Live preview in the middle, between the roster and the racer card.
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.anchor_right = 1.0
	holder.offset_left = 501
	holder.offset_right = -729
	holder.anchor_top = 0.15
	holder.anchor_bottom = 0.84
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.size = Vector2i(720, 832)
	holder.add_child(_viewport)
	var drag := Control.new()
	drag.anchor_right = 1.0
	drag.offset_left = 501
	drag.offset_right = -729
	drag.anchor_top = 0.15
	drag.anchor_bottom = 0.88
	drag.mouse_default_cursor_shape = Control.CURSOR_DRAG
	drag.gui_input.connect(_rotate_preview)
	add_child(drag)
	_rotate_hint = UI.label(drag, "", Rect2(-220, -48, 440, 43), 23, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER, UI.FOOT)

	# Info panel (right).
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -715
	panel.offset_right = -46
	panel.anchor_top = 0.15
	panel.anchor_bottom = 0.88
	var style := StyleBoxFlat.new()
	style.bg_color = UI.PANEL
	style.border_color = UI.EDGE
	style.set_border_width_all(3)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(30)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	_name = _label("", 60, GOLD, 0)
	_name.clip_text = true
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_name)
	_tagline = _label("", 30, Color(1, 0.93, 0.75), 6)
	_tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tagline.custom_minimum_size = Vector2(0, 84)
	box.add_child(_tagline)
	_ride = _label("", 27, UI.MINT, 0)
	_ride.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_ride)
	# Weapon: a picture of what they fight with, its name and what it does.
	var weapon := HBoxContainer.new()
	weapon.add_theme_constant_override("separation", 18)
	box.add_child(weapon)
	_weapon_icon = TextureRect.new()
	_weapon_icon.custom_minimum_size = Vector2(112, 112)
	_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weapon_icon.pivot_offset = Vector2(56, 56)
	weapon.add_child(_weapon_icon)
	var wtext := VBoxContainer.new()
	wtext.alignment = BoxContainer.ALIGNMENT_CENTER
	wtext.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weapon.add_child(wtext)
	var wcap := _label("WEAPON", 20, Color(1.0, 0.78, 0.12), 5)
	wcap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	wtext.add_child(wcap)
	_weapon_name = _label("", 32, Color.WHITE, 7)
	_weapon_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	wtext.add_child(_weapon_name)
	_weapon_desc = _label("", 22, Color(1, 1, 1, 0.85), 5)
	_weapon_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_weapon_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wtext.add_child(_weapon_desc)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	box.add_child(gap)
	# Stats: icon, name and a 1-10 rating, in two columns.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for entry in RacerStats.LABELS:
		var stat: String = entry[0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.tooltip_text = entry[1]
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(44, 44)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var icon_path := RacerStats.icon_path(stat)
		if ResourceLoader.exists(icon_path):
			icon.texture = load(icon_path)
		row.add_child(icon)
		var l := _label(stat, 23, Color.WHITE, 6)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var num := _label("", 38, Color(1.0, 0.82, 0.2), 8)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		num.custom_minimum_size = Vector2(46, 0)
		row.add_child(num)
		var out_of := _label("/10", 18, Color(1, 1, 1, 0.55), 4)
		out_of.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		out_of.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(out_of)
		grid.add_child(row)
		_stat_nums[stat] = num

	var footer := UI.plate(self, Rect2(0, -104, 0, 104), UI.PANEL, Vector2.DOWN, 0)
	footer.anchor_right = 1.0
	_hint = UI.label(footer, "", Rect2(53, 8, 1100, 84), 26, UI.PAPER)
	_start_button = Button.new()
	UI.place(footer, _start_button, Rect2(-520, 15, 467, 73), UI.RIGHT)
	UI.button(_start_button, 30)
	_start_button.add_theme_stylebox_override("normal", UI.box(GOLD, 9, 0, UI.EDGE, -0.13))
	_start_button.add_theme_stylebox_override("hover", UI.box(UI.PAPER, 9, 0, UI.EDGE, -0.13))
	_start_button.add_theme_color_override("font_color", UI.INK)
	_start_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_start_button.focus_mode = Control.FOCUS_NONE
	_start_button.pressed.connect(_confirm)

	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


func _label(text: String, size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UI.font(size >= 36))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.04, 0.02))
	l.add_theme_constant_override("outline_size", mini(2, outline))
	return l

## Portraits down the left: as many columns as it takes to fit everyone.
func _build_portrait_grid() -> void:
	var count := GameManager.ROSTER.size()
	# Room for the grid, in the 1920x1080 design space.
	var area := Vector2(450, 800)
	var gap := 12.0
	var name_h := 30.0
	var best := 0.0
	for cols in range(1, 7):
		var rows := ceili(count / float(cols))
		var side := minf((area.x - gap * (cols - 1)) / cols, (area.y - gap * (rows - 1)) / rows - name_h)
		if side > best:
			best = side
			_columns = cols
	best = minf(best, 210.0)
	var grid := GridContainer.new()
	grid.columns = _columns
	grid.add_theme_constant_override("h_separation", int(gap))
	grid.add_theme_constant_override("v_separation", int(gap))
	var grid_w := _columns * best + (_columns - 1) * gap
	grid.position = Vector2(43 + (area.x - grid_w) * 0.5, 162)
	add_child(grid)
	for i in count:
		var c: Dictionary = GameManager.ROSTER[i]
		var tile := Button.new()
		tile.focus_mode = Control.FOCUS_NONE
		tile.custom_minimum_size = Vector2(best, best + name_h)
		tile.pressed.connect(_on_tile.bind(i))
		tile.pivot_offset = tile.custom_minimum_size * 0.5
		grid.add_child(tile)
		var face := TextureRect.new()
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.position = Vector2(6, 6)
		face.size = Vector2(best - 12, best - 12)
		tile.add_child(face)
		var short_name: String = c["name"].get_slice(" ", c["name"].count(" ")) if c["id"] != "golf" else "Carl & Mavis"
		var tag := _label(short_name, 19, UI.PAPER, 0)
		tag.clip_text = true
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.position = Vector2(2, best - 6)
		tag.size = Vector2(best - 4, name_h)
		tile.add_child(tag)
		_tiles.append(tile)
		_tile_faces.append(face)
		_set_tile_face(i)


func _set_tile_face(i: int) -> void:
	var tex := GameManager.portrait_for(GameManager.ROSTER[i]["id"])
	_tile_faces[i].texture = tex
	if tex:
		_tile_faces[i].modulate.a = 0.0
		create_tween().tween_property(_tile_faces[i], "modulate:a", 1.0, 0.25)


func _tile_style(selected: bool) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color("583250") if selected else UI.PANEL
	st.border_color = GOLD if selected else Color(1, 1, 1, 0.25)
	st.set_border_width_all(5 if selected else 2)
	st.set_corner_radius_all(12)
	return st


func _show(index: int, with_sound := true) -> void:
	_index = wrapi(index, 0, GameManager.ROSTER.size())
	var c: Dictionary = GameManager.ROSTER[_index]
	_name.text = String(c["name"]).to_upper()
	var size := 60
	while size > 36 and UI.font(true).get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > 586.0:
		size -= 2
	_name.add_theme_font_size_override("font_size", size)
	_tagline.text = c["tagline"]
	_ride.text = c["ride"].to_upper()
	var w := RacerStats.weapon_for(c["id"])
	_weapon_name.text = w.get("name", "")
	_weapon_desc.text = w.get("desc", "")
	_weapon_icon.texture = load(w["icon"]) if ResourceLoader.exists(w.get("icon", "")) else null
	_weapon_icon.scale = Vector2.ONE * 0.8
	create_tween().tween_property(_weapon_icon, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
	var stats := RacerStats.stats_for(c["id"])
	for stat in _stat_nums:
		var rating := RacerStats.rating(float(stats.get(stat, 0.5)))
		var num: Label = _stat_nums[stat]
		num.text = str(rating)
		# Gold for strengths, white for middling, red-ish for weak spots.
		var col := Color(1.0, 0.82, 0.2) if rating >= 7 else (Color(1.0, 0.45, 0.4) if rating <= 3 else Color.WHITE)
		num.add_theme_color_override("font_color", col)
	for i in _tiles.size():
		var on := i == _index
		for state in ["normal", "hover", "pressed"]:
			_tiles[i].add_theme_stylebox_override(state, _tile_style(on))
		_tiles[i].modulate = Color.WHITE if on else Color(0.8, 0.8, 0.85)
		_tiles[i].z_index = 1 if on else 0
		_tiles[i].scale = Vector2.ONE
	if with_sound:
		_tiles[_index].scale = Vector2.ONE * 1.12
		create_tween().tween_property(_tiles[_index], "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
	if _pivot:
		_spin_wait = 2.6
		_pivot.rotation.y = 0.56
		_frame_racer(true)
	if with_sound:
		Sfx.play("ui_move", null, -6.0, 0.0)
		_name.pivot_offset = Vector2(0, _name.size.y * 0.5)
		_name.scale = Vector2.ONE * 1.12
		create_tween().tween_property(_name, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)


func _on_tile(i: int) -> void:
	if _busy:
		return
	if i == _index:
		_confirm()
	else:
		_show(i)


func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if event.is_action_pressed("ui_cancel"):
		_busy = true
		Sfx.play("ui_back", null, -6.0, 0.0)
		GameManager.go_to(GameManager.TITLE_SCENE)
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("hop"):
		_confirm()
	elif event.is_action_pressed("ui_left") or (event is InputEventKey and event.is_action_pressed("steer_left")):
		_show(_index - 1)
	elif event.is_action_pressed("ui_right") or (event is InputEventKey and event.is_action_pressed("steer_right")):
		_show(_index + 1)
	elif event.is_action_pressed("ui_up") or (event is InputEventKey and event.is_action_pressed("accelerate")):
		_step_rows(-1)
	elif event.is_action_pressed("ui_down") or (event is InputEventKey and event.is_action_pressed("brake")):
		_step_rows(1)


## Up/down in the portrait grid, wrapping within the column.
func _step_rows(dir: int) -> void:
	var count := GameManager.ROSTER.size()
	var next := _index + dir * _columns
	if next < 0:
		# Wrap to the bottom of this column.
		next = _index
		while next + _columns < count:
			next += _columns
	elif next >= count:
		next = _index % _columns
	if next != _index:
		_show(next)


## Hero pose, snapshot for the HUD portrait, then off to the race.
func _confirm() -> void:
	if _busy:
		return
	_busy = true
	var c: Dictionary = GameManager.ROSTER[_index]
	GameManager.selected_character = c["id"]
	Sfx.play("ui_accept", null, -3.0, 0.0)
	var v := _vehicles[_index]
	if v.rider:
		v.rider.celebrate()
	# Swing round to the front, the short way.
	var to := 0.45
	var from := wrapf(_pivot.rotation.y, to - PI, to + PI)
	_pivot.rotation.y = from
	var tw := create_tween()
	tw.tween_property(_pivot, "rotation:y", to, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_name.pivot_offset = Vector2(0, _name.size.y * 0.5)
	create_tween().tween_property(_name, "scale", Vector2.ONE * 1.15, 0.3).set_trans(Tween.TRANS_BACK)
	await get_tree().create_timer(0.9).timeout
	var out := create_tween()
	out.tween_property(_fade, "color:a", 1.0, 0.3)
	await out.finished
	GameManager.go_to(GameManager.race_scene())
