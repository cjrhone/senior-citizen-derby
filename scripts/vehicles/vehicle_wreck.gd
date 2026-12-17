extends Node
## Vehicle wear and tear. Added to every racer's vehicle by race_setup.gd.
## Every hit the vehicle takes (DerbyVehicle.damaged) also wears down its
## chassis, which never heals mid-race. Below blink_below the vehicle flashes
## red, faster the closer it is to blowing. At critical_below a countdown
## starts, then it explodes: the rider is blasted off, anyone close by gets
## thrown, and the vehicle comes back fixed when it respawns.

signal chassis_changed(value: float, max_value: float)
signal countdown_started
signal exploded

@export var max_chassis := 220.0
## Fraction of max_chassis where the red blinking starts.
@export var blink_below := 0.6
## Fraction where the countdown starts.
@export var critical_below := 0.15
@export var countdown_seconds := 3
## Blink rate (flashes per second) just under blink_below, and at critical.
@export var blink_rate_min := 0.8
@export var blink_rate_max := 7.0
@export var blast_radius := 4.0
@export var blast_damage := 22.0

var chassis := 220.0
var counting := false
var _vehicle: DerbyVehicle
var _phase := 0.0
var _count_left := 0.0
var _last_beep := -1
var _overlay: StandardMaterial3D
var _meshes: Array[MeshInstance3D] = []
var _label: Label3D


func _ready() -> void:
	_vehicle = get_parent() as DerbyVehicle
	chassis = max_chassis
	_overlay = StandardMaterial3D.new()
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.albedo_color = Color(1, 0.05, 0.02, 0.0)
	_vehicle.damaged.connect(_on_damaged)
	_vehicle.respawned.connect(_repair)
	_collect_meshes.call_deferred()
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 96
	_label.outline_size = 22
	_label.pixel_size = 0.004
	_label.visibility_range_begin = 1.6
	_label.modulate = Color(1, 0.2, 0.1)
	_label.position = Vector3(0, 2.6, 0)
	_label.visible = false
	_vehicle.add_child.call_deferred(_label)


func _exit_tree() -> void:
	# Release the shared damage overlay while the meshes and their surface
	# materials are still alive, even when quitting mid-flash.
	_set_overlay(false)


## The vehicle's own meshes (not the rider's).
func _collect_meshes() -> void:
	_meshes.clear()
	for m in _vehicle.find_children("*", "MeshInstance3D", true, false):
		var n: Node = m
		var is_rider := false
		while n and n != _vehicle:
			if n is DerbyDriver:
				is_rider = true
				break
			n = n.get_parent()
		if not is_rider:
			_meshes.append(m)


func _on_damaged(amount: float) -> void:
	if counting or amount <= 0.0:
		return
	chassis = maxf(chassis - amount, 0.0)
	chassis_changed.emit(chassis, max_chassis)
	if chassis <= max_chassis * critical_below:
		_start_countdown()


func _start_countdown() -> void:
	counting = true
	_count_left = float(countdown_seconds)
	_last_beep = -1
	_label.visible = not _vehicle.player_controlled
	countdown_started.emit()
	var rm := get_tree().get_first_node_in_group("race_manager")
	if rm and _vehicle == rm.get("player"):
		rm.message.emit("Your ride's gonna blow! Get clear!")


func _process(delta: float) -> void:
	if _vehicle == null:
		return
	var frac := chassis / max_chassis
	var rate := 0.0
	if counting:
		rate = blink_rate_max * 1.5
	elif frac < blink_below:
		# Faster the closer it is to the critical point.
		var k := inverse_lerp(blink_below, critical_below, frac)
		rate = lerpf(blink_rate_min, blink_rate_max, clampf(k, 0.0, 1.0) ** 1.5)
	if rate > 0.0:
		_phase = fmod(_phase + delta * rate, 1.0)
		var on := _phase < 0.5
		_overlay.albedo_color.a = 0.7 if on else 0.0
		_set_overlay(true)
	else:
		_set_overlay(false)
	if counting:
		_count_left -= delta
		var n := ceili(_count_left)
		if n != _last_beep and n > 0:
			_last_beep = n
			_label.text = str(n)
			_label.scale = Vector3.ONE * 1.4
			create_tween().tween_property(_label, "scale", Vector3.ONE, 0.3)
			Sfx.play("beep", _vehicle.global_position, 2.0, 0.0)
		if _count_left <= 0.0:
			_explode()


func _set_overlay(on: bool) -> void:
	for m in _meshes:
		if is_instance_valid(m):
			m.material_overlay = _overlay if on else null


func _explode() -> void:
	counting = false
	_label.visible = false
	var at := _vehicle.global_position
	Sfx.play("crash", at, 10.0, 0.0)
	Sfx.play("boost_start", at, 8.0, 0.0)
	Sfx.play("can_clank", at, 4.0, 0.2)
	_fireball(at)
	exploded.emit()
	# Blow the rider sky high and kick the wreck about.
	var up := Vector3.UP * 11.0 + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
	_vehicle.apply_central_impulse(up * _vehicle.mass * 0.5)
	_vehicle.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _vehicle.mass * 3.0)
	_vehicle.eject("explode", up)
	var by := _vehicle.rider as FredDriver
	for other in get_tree().get_nodes_in_group("racers"):
		var o := other as DerbyVehicle
		if o == null or o == _vehicle or not o.has_rider():
			continue
		var to := o.global_position - at
		var dist := to.length()
		if dist > blast_radius:
			continue
		var od := o.rider as FredDriver
		if od:
			od.note_hit_by(by)
			if od.absorb_hit():
				continue
		to.y = 0.0
		var dir := to.normalized() if to.length() > 0.1 else Vector3.FORWARD
		var power := lerpf(1.0, 0.4, dist / blast_radius)
		o.apply_central_impulse((dir * 9.0 + Vector3.UP * 5.0) * power * o.mass)
		o.take_damage(blast_damage * power, "explode")
	chassis = 0.0
	chassis_changed.emit(chassis, max_chassis)


func _repair() -> void:
	counting = false
	chassis = max_chassis
	_phase = 0.0
	if _label:
		_label.visible = false
	_set_overlay(false)
	chassis_changed.emit(chassis, max_chassis)


func _fireball(at: Vector3) -> void:
	var parent := get_tree().current_scene if get_tree().current_scene else get_tree().root
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = at + Vector3.UP * 0.6
	for i in 3:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = [Color(1, 0.95, 0.5, 0.9), Color(1, 0.55, 0.1, 0.8), Color(0.25, 0.22, 0.2, 0.7)][i]
		sm.material = mat
		mi.mesh = sm
		mi.scale = Vector3.ONE * 0.3
		root.add_child(mi)
		var tw := mi.create_tween().set_parallel()
		var size: float = [2.2, 3.0, 4.0][i]
		var t: float = [0.35, 0.55, 1.1][i]
		tw.tween_property(mi, "scale", Vector3.ONE * size, t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(mi, "position", Vector3.UP * (0.5 + i * 0.8), t)
		tw.tween_property(mat, "albedo_color:a", 0.0, t).set_delay(t * 0.3)
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.6, 0.2)
	light.light_energy = 8.0
	light.omni_range = 12.0
	root.add_child(light)
	light.create_tween().tween_property(light, "light_energy", 0.0, 0.6)
	var fx := CPUParticles3D.new()
	root.add_child(fx)
	fx.one_shot = true
	fx.explosiveness = 1.0
	fx.amount = 40
	fx.lifetime = 1.2
	fx.spread = 180.0
	fx.initial_velocity_min = 5.0
	fx.initial_velocity_max = 11.0
	fx.gravity = Vector3(0, -14, 0)
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.12
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.2, 0.2, 0.22)
	box.material = dm
	fx.mesh = box
	fx.emitting = true
	get_tree().create_timer(2.0).timeout.connect(root.queue_free)
