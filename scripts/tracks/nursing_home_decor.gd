extends Node3D
## Dresses the Slow Race hallway at load time: checkerboard lino, skirting,
## grab rails, numbered room doors, paintings, ceiling lights (one of them
## flickering), signs, wet-floor signs, plants, the start line and the
## "DINNER IS SERVED" finish. Purely visual: the collision lives in
## nursing_home.tscn (tools/build_nursing_home.py).

@export var length := 120.0
@export var half_width := 6.0
@export var height := 4.5
@export var head := 10.0
@export var tail := 22.0

var _rng := RandomNumberGenerator.new()
var _flicker: Array[OmniLight3D] = []
var _flicker_panels: Array[StandardMaterial3D] = []
var _t := 0.0


## In local space so the whole track can be moved or rotated. Leave room
## for rails, the camera near plane and the hanging signs above the lane.
func camera_volume() -> AABB:
	var low := Vector3(-half_width + 0.55, 0.35, -head + 0.5)
	var high := Vector3(half_width - 0.55, height - 1.5, length + tail - 0.5)
	return AABB(low, high - low)


func _ready() -> void:
	_rng.seed = 77
	_floor()
	_walls()
	_doors()
	_lights()
	_signs()
	_clutter()
	_start_and_finish()
	_dining_hall()


func _process(delta: float) -> void:
	_t += delta
	# A dodgy fluorescent tube or two.
	for i in _flicker.size():
		var on := fmod(_t * (1.7 + i * 0.6), 3.0) > 0.25 and sin(_t * 37.0 + i) > -0.85
		_flicker[i].light_energy = 1.4 if on else 0.15
		_flicker_panels[i].emission_energy_multiplier = 2.5 if on else 0.2


# --- Helpers -------------------------------------------------------------------

func _mat(color: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, rot_y := 0.0, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi


func _label(text: String, pos: Vector3, size: int, color: Color, rot_y := 0.0, outline := 10) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = color
	l.outline_size = outline
	l.outline_modulate = Color(0.1, 0.08, 0.06)
	l.position = pos
	l.rotation.y = rot_y
	l.double_sided = false
	add_child(l)
	return l


## Both walls face inward: left wall (+X) faces -X, right wall (-X) faces +X.
func _wall_rot(side: float) -> float:
	return -PI * 0.5 if side > 0.0 else PI * 0.5


# --- Pieces ----------------------------------------------------------------------

func _floor() -> void:
	# Checkerboard lino from a tiny nearest-filtered texture.
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	var a := Color(0.88, 0.86, 0.8)
	var b := Color(0.45, 0.6, 0.62)
	img.set_pixel(0, 0, a)
	img.set_pixel(1, 1, a)
	img.set_pixel(1, 0, b)
	img.set_pixel(0, 1, b)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 0.25
	m.metallic_specular = 0.7
	var span := length + head + tail
	m.uv1_scale = Vector3(half_width * 2.0 / 1.2, span / 1.2, 1.0)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(half_width * 2.0, span)
	pm.material = m
	mi.mesh = pm
	mi.position = Vector3(0, 0.005, (length + tail - head) * 0.5)
	add_child(mi)


func _walls() -> void:
	var span := length + head + tail
	var mid := (length + tail - head) * 0.5
	var skirting := _mat(Color(0.35, 0.25, 0.18))
	var lower := _mat(Color(0.55, 0.72, 0.68))
	var rail := _mat(Color(0.85, 0.85, 0.88), 0.3)
	rail.metallic = 0.6
	for side in [1.0, -1.0]:
		var x: float = side * (half_width - 0.02)
		# Two-tone wall: minty dado below a wooden chair rail.
		_box(Vector3(0.04, 1.1, span), Vector3(x, 0.55, mid), lower)
		_box(Vector3(0.06, 0.18, span), Vector3(x - side * 0.01, 0.09, mid), skirting)
		_box(Vector3(0.07, 0.06, span), Vector3(x - side * 0.02, 1.12, mid), skirting)
		# Steel grab rail.
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.035
		cyl.bottom_radius = 0.035
		cyl.height = span
		cyl.material = rail
		var r := MeshInstance3D.new()
		r.mesh = cyl
		r.rotation.x = PI * 0.5
		r.position = Vector3(x - side * 0.12, 0.92, mid)
		add_child(r)


func _doors() -> void:
	var door_cols := [Color(0.55, 0.36, 0.2), Color(0.45, 0.55, 0.7), Color(0.6, 0.45, 0.3)]
	var frame := _mat(Color(0.95, 0.95, 0.92))
	var knob := _mat(Color(0.85, 0.7, 0.25), 0.3)
	knob.metallic = 1.0
	var room := 101
	var z := 6.0
	while z < length - 4.0:
		for side in [1.0, -1.0]:
			var x: float = side * (half_width - 0.03)
			var rot := _wall_rot(side)
			var zz: float = z + (0.0 if side > 0.0 else 3.5)
			_box(Vector3(1.5, 2.6, 0.08), Vector3(x, 1.3, zz), frame, rot)
			_box(Vector3(1.25, 2.45, 0.1), Vector3(x - side * 0.02, 1.23, zz), _mat(door_cols[room % 3]), rot)
			_box(Vector3(0.08, 0.08, 0.12), Vector3(x - side * 0.08, 1.15, zz + 0.45), knob, rot)
			_label(str(room), Vector3(x - side * 0.09, 2.2, zz), 48, Color(1, 1, 0.9), rot)
			room += 1
			# Paintings between the doors.
			if _rng.randf() < 0.75:
				var pz: float = zz + 4.0
				_box(Vector3(1.3, 0.95, 0.06), Vector3(x, 2.3, pz), _mat(Color(0.55, 0.4, 0.15), 0.5), rot)
				var canvas := _mat(Color.from_hsv(_rng.randf(), 0.45, 0.85))
				_box(Vector3(1.1, 0.75, 0.07), Vector3(x - side * 0.01, 2.3, pz), canvas, rot)
				# A blobby "landscape": a sun and some hills.
				_box(Vector3(1.1, 0.25, 0.08), Vector3(x - side * 0.015, 2.05, pz), _mat(Color(0.35, 0.6, 0.3)), rot)
				var sun := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.1
				sm.height = 0.2
				sm.material = _mat(Color(1.0, 0.85, 0.3))
				sun.mesh = sm
				sun.scale = Vector3(1, 1, 0.2)
				sun.position = Vector3(x - side * 0.03, 2.45, pz + 0.25)
				add_child(sun)
		z += 11.0


func _lights() -> void:
	var z := -head + 6.0
	var i := 0
	while z < length + tail - 2.0:
		var panel := StandardMaterial3D.new()
		panel.albedo_color = Color(1, 1, 0.95)
		panel.emission_enabled = true
		panel.emission = Color(1, 0.97, 0.88)
		panel.emission_energy_multiplier = 2.5
		_box(Vector3(1.4, 0.06, 2.4), Vector3(0, height - 0.03, z), panel)
		var light := OmniLight3D.new()
		light.position = Vector3(0, height - 0.5, z)
		light.omni_range = 13.0
		light.light_energy = 1.4
		light.light_color = Color(1, 0.95, 0.85)
		add_child(light)
		if i == 4 or i == 11:
			_flicker.append(light)
			_flicker_panels.append(panel)
		z += 12.0
		i += 1


func _signs() -> void:
	var board := _mat(Color(0.12, 0.3, 0.55))
	var texts := ["NO RUNNING", "BINGO TONIGHT 7PM", "DINING HALL  →", "VISITING HOURS 2-4", "PLEASE WALK", "JELLO WEDNESDAY", "DINING HALL  →", "QUIET PLEASE"]
	var z := 16.0
	var i := 0
	while z < length - 10.0:
		# Hanging overhead signs facing the racers.
		var at := Vector3(0, height - 0.9, z)
		_box(Vector3(4.2, 0.7, 0.08), at, board)
		_box(Vector3(0.04, 0.5, 0.04), at + Vector3(-1.6, 0.6, 0), board)
		_box(Vector3(0.04, 0.5, 0.04), at + Vector3(1.6, 0.6, 0), board)
		_label(texts[i % texts.size()], at + Vector3(0, 0, -0.05), 52, Color.WHITE, PI, 6)
		z += 27.0
		i += 1


func _clutter() -> void:
	var yellow := _mat(Color(1.0, 0.85, 0.1))
	var pot := _mat(Color(0.65, 0.35, 0.2))
	var leaf := _mat(Color(0.2, 0.5, 0.2))
	var z := 12.0
	while z < length - 6.0:
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var x := side * (half_width - 0.6)
		if _rng.randf() < 0.5:
			# Wet-floor A-frame.
			var root := Node3D.new()
			root.position = Vector3(x, 0, z)
			root.rotation.y = _rng.randf_range(-0.6, 0.6)
			add_child(root)
			for k in [-1.0, 1.0]:
				var leg := _box(Vector3(0.45, 0.75, 0.02), Vector3(0, 0.36, k * 0.1), yellow, 0.0, root)
				leg.rotation.x = k * 0.25
			var l := Label3D.new()
			l.text = "CAUTION\nWET FLOOR"
			l.font_size = 22
			l.pixel_size = 0.004
			l.modulate = Color(0.1, 0.1, 0.1)
			l.outline_size = 0
			l.position = Vector3(0, 0.45, -0.13)
			l.rotation = Vector3(-0.25, PI, 0)
			root.add_child(l)
		else:
			# Potted plant.
			var p := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.3
			cm.bottom_radius = 0.22
			cm.height = 0.55
			cm.material = pot
			p.mesh = cm
			p.position = Vector3(x, 0.28, z)
			add_child(p)
			for k in 3:
				var blob := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.35 - k * 0.07
				sm.height = sm.radius * 2.0
				sm.material = leaf
				blob.mesh = sm
				blob.position = Vector3(x, 0.75 + k * 0.32, z)
				add_child(blob)
		z += _rng.randf_range(14.0, 22.0)


func _start_and_finish() -> void:
	var white := _mat(Color(1, 1, 1))
	var black := _mat(Color(0.05, 0.05, 0.05))
	# Chequered lines across the floor.
	for at in [0.0, length]:
		var n := 16
		var w := half_width * 2.0 / n
		for row in 2:
			for i in n:
				var m: Material = white if (i + row) % 2 == 0 else black
				_box(Vector3(w, 0.01, 0.5), Vector3(-half_width + w * (i + 0.5), 0.012, at + row * 0.5 - 0.25), m)
	_label("LOUNGE", Vector3(0, 3.2, -head + 0.3), 120, Color(1, 0.95, 0.8), 0.0)
	# Finish banner.
	var banner := _mat(Color(0.8, 0.12, 0.12))
	_box(Vector3(half_width * 2.0 - 0.4, 0.9, 0.1), Vector3(0, height - 0.75, length), banner)
	_label("DINNER IS SERVED", Vector3(0, height - 0.75, length - 0.07), 90, Color(1, 0.95, 0.7), PI, 12)


func _dining_hall() -> void:
	var table := _mat(Color(0.95, 0.95, 0.92))
	var cloth := _mat(Color(0.85, 0.3, 0.3))
	for i in 3:
		for side in [-1.0, 1.0]:
			var at := Vector3(side * 3.2, 0, length + 7.0 + i * 5.0)
			_box(Vector3(2.0, 0.08, 1.2), at + Vector3(0, 0.78, 0), cloth)
			_box(Vector3(0.1, 0.75, 0.1), at + Vector3(0, 0.38, 0), table)
			var jello := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.1
			cm.bottom_radius = 0.14
			cm.height = 0.15
			var green := _mat(Color(0.3, 0.9, 0.3, 0.7), 0.1)
			green.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			cm.material = green
			jello.mesh = cm
			jello.position = at + Vector3(0.4, 0.9, 0)
			add_child(jello)
	_label("DINING HALL", Vector3(0, 3.2, length + tail - 0.3), 120, Color(1, 0.95, 0.8), PI)
