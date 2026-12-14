extends Node3D
## A weekly pill organiser floating over the road. Drive through it and it
## pops, and the racer gets a random item (after a roulette spin). It comes
## back after a few seconds.

@export var respawn_time := 4.0
@export var spin_speed := 1.5
## Seconds for the colours to go once round the rainbow.
@export var color_cycle := 2.5

const DAYS := ["S", "M", "T", "W", "T", "F", "S"]
const LID_COLORS := [Color(0.95, 0.3, 0.3), Color(0.98, 0.6, 0.2), Color(0.98, 0.9, 0.25), Color(0.4, 0.85, 0.35), Color(0.3, 0.7, 0.95), Color(0.5, 0.45, 0.95), Color(0.9, 0.45, 0.85)]

var _visual: Node3D
var _area: Area3D
var _t := 0.0
var _hidden := 0.0
var _lid_mats: Array[StandardMaterial3D] = []
var _tray_mat: StandardMaterial3D
var _q: MeshInstance3D
var _q_mat: StandardMaterial3D
var _q_back: MeshInstance3D
var _glow: OmniLight3D


func _ready() -> void:
	_t = randf() * TAU
	_build()


func _process(delta: float) -> void:
	_t += delta
	_visual.rotation.y += spin_speed * delta
	_visual.position.y = 0.9 + sin(_t * 2.0) * 0.12
	_cycle_colors()
	if _hidden > 0.0:
		_hidden -= delta
		if _hidden <= 0.0:
			_visual.visible = true
			_q.visible = true
			_glow.visible = true
			_visual.scale = Vector3.ONE * 0.1
			create_tween().tween_property(_visual, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK)


func _build() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var tray := StandardMaterial3D.new()
	_tray_mat = tray
	tray.emission_enabled = true
	tray.albedo_color = Color(0.92, 0.95, 1.0, 0.55)
	tray.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tray.roughness = 0.1
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 0.28, 0.3)
	bm.material = tray
	base.mesh = bm
	_visual.add_child(base)
	var pill := StandardMaterial3D.new()
	pill.albedo_color = Color(1, 1, 1)
	for i in 7:
		var x := -0.6 + i * 0.2
		var lid := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.18, 0.05, 0.3)
		var m := StandardMaterial3D.new()
		m.albedo_color = LID_COLORS[i]
		m.roughness = 0.3
		m.emission_enabled = true
		_lid_mats.append(m)
		lm.material = m
		lid.mesh = lm
		lid.position = Vector3(x, 0.165, 0)
		_visual.add_child(lid)
		var label := Label3D.new()
		label.text = DAYS[i]
		label.font_size = 48
		label.pixel_size = 0.003
		label.outline_size = 8
		label.position = Vector3(x, 0.03, 0.155)
		_visual.add_child(label)
		var back := label.duplicate() as Label3D
		back.position.z = -0.155
		back.rotation.y = PI
		_visual.add_child(back)
		# A pill rattling inside each compartment.
		var p := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.035
		cap.height = 0.13
		cap.material = pill
		p.mesh = cap
		p.position = Vector3(x, 0.0, 0)
		p.rotation.z = PI * 0.5
		_visual.add_child(p)
	# A big chunky 3D "?" so it reads as an item box from far away. It sits
	# outside the spinning tray and always turns to face the camera.
	_q_mat = StandardMaterial3D.new()
	_q_mat.emission_enabled = true
	_q_mat.emission_energy_multiplier = 1.0
	_q_mat.roughness = 0.2
	var tm := TextMesh.new()
	tm.text = "?"
	tm.font_size = 64
	tm.pixel_size = 0.012
	tm.depth = 0.14
	tm.material = _q_mat
	_q = MeshInstance3D.new()
	_q.mesh = tm
	add_child(_q)
	# A dark outline copy just behind, so it pops against sky and grass.
	var outline := StandardMaterial3D.new()
	outline.albedo_color = Color(0.08, 0.05, 0.15)
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var om := tm.duplicate() as TextMesh
	om.material = outline
	om.depth = 0.1
	_q_back = MeshInstance3D.new()
	_q_back.mesh = om
	_q_back.scale = Vector3(1.18, 1.12, 1.0)
	_q_back.position = Vector3(0, -0.02, -0.08)
	_q.add_child(_q_back)
	_glow = OmniLight3D.new()
	_glow.omni_range = 3.5
	_glow.light_energy = 1.2
	_glow.position.y = 1.3
	add_child(_glow)
	_cycle_colors()

	_area = Area3D.new()
	_area.collision_layer = GameManager.LAYER_TRIGGERS
	_area.collision_mask = GameManager.LAYER_VEHICLES
	_area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 2.0, 1.2)
	shape.shape = box
	shape.position.y = 1.0
	_area.add_child(shape)
	add_child(_area)
	_area.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _hidden > 0.0 or not body is DerbyVehicle:
		return
	var v := body as DerbyVehicle
	if not v.has_rider():
		return
	v.roll_item()
	Sfx.play("box_pop", global_position, -2.0 if v.player_controlled else -10.0)
	_hidden = respawn_time
	_visual.visible = false
	_q.visible = false
	_glow.visible = false
	_burst()


func _burst() -> void:
	var fx := CPUParticles3D.new()
	add_child(fx)
	fx.position.y = 0.9
	fx.one_shot = true
	fx.explosiveness = 1.0
	fx.amount = 30
	fx.lifetime = 0.8
	fx.spread = 180.0
	fx.initial_velocity_min = 2.0
	fx.initial_velocity_max = 4.5
	fx.gravity = Vector3(0, -9.8, 0)
	var cap := CapsuleMesh.new()
	cap.radius = 0.03
	cap.height = 0.1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1)
	cap.material = m
	fx.mesh = cap
	fx.color = LID_COLORS.pick_random()
	fx.emitting = true
	get_tree().create_timer(1.2).timeout.connect(fx.queue_free)


## Rainbow wave across the lids, tray, "?" and glow.
func _cycle_colors() -> void:
	var h := fmod(_t / color_cycle, 1.0)
	for i in _lid_mats.size():
		var c := Color.from_hsv(fmod(h + i / 7.0, 1.0), 0.75, 1.0)
		_lid_mats[i].albedo_color = c
		_lid_mats[i].emission = c * 0.5
	var main := Color.from_hsv(h, 0.8, 1.0)
	_tray_mat.albedo_color = Color(main.r, main.g, main.b, 0.55).lerp(Color(1, 1, 1, 0.55), 0.4)
	_tray_mat.emission = main * 0.3
	var qc := Color.from_hsv(fmod(h + 0.5, 1.0), 0.95, 1.0)
	_q_mat.albedo_color = qc
	_q_mat.emission = qc * 0.6
	_glow.light_color = main
	# Bob, pulse and face the camera.
	_q.position = Vector3(0, _visual.position.y + 0.72 + sin(_t * 3.0) * 0.06, 0)
	_q.scale = Vector3.ONE * (1.0 + 0.1 * sin(_t * 6.0))
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		var to := cam.global_position - _q.global_position
		to.y = 0.0
		if to.length() > 0.1:
			_q.global_rotation = Vector3(0, atan2(to.x, to.z), 0) + Vector3(0, 0, sin(_t * 2.5) * 0.15)
