extends Node3D
## A set of chattering dentures fired forward by the Dentures item. Homes in
## on a racer like a heat-seeking pair of teeth, then clamps onto an arm or
## leg just like the park dog: shake it off (mash A/D or nitro) or lose it.

## Flight speed (m/s). Faster than anyone without nitro.
const SPEED := 21.0
## How quickly it turns toward the target (rad/s).
const TURN := 4.0
## Seconds before an unlucky set of dentures gives up.
const LIFETIME := 6.0
const BITE_TIME := 2.6
const WIGGLES_NEEDED := 9
const AI_ESCAPE_CHANCE := 0.5
const BITE_DAMAGE := 8.0
const BITE_BONES := ["LeftFoot", "RightFoot", "LeftLeg", "RightLeg", "LeftForeArm", "RightForeArm", "LeftArm", "RightArm"]

var owner_vehicle: DerbyVehicle
var owner_driver: FredDriver
var target: DerbyVehicle

var _dir := Vector3.FORWARD
var _age := 0.0
var _biting := false
var _bone := ""
var _bite_t := 0.0
var _wiggle_start := 0
var _ai_escapes := false
var _chatter := 0.0
var _top: Node3D
var _bottom: Node3D


func launch(by_vehicle: DerbyVehicle, by_driver: FredDriver, at: DerbyVehicle) -> void:
	owner_vehicle = by_vehicle
	owner_driver = by_driver
	target = at
	_dir = by_vehicle.global_basis.z
	_dir.y = 0.0
	_dir = _dir.normalized()


func _ready() -> void:
	_build()
	Sfx.play("chomp", global_position, -2.0, 0.1)


func _physics_process(delta: float) -> void:
	_age += delta
	_chatter += delta * (30.0 if _biting else 18.0)
	var open := (sin(_chatter) * 0.5 + 0.5) * 0.5
	_top.rotation.x = -open
	_bottom.rotation.x = open * 0.6
	if _biting:
		_bite(delta)
		return
	if _age > LIFETIME:
		_fizzle()
		return
	if not _valid_target():
		target = null
	var drv: FredDriver = (target.rider as FredDriver) if target else null
	if drv:
		var bone := _nearest_bone(drv)
		var aim: Vector3 = drv.bones[bone].global_position if bone != "" else target.global_position
		var to := aim - global_position
		var flat := Vector3(to.x, 0.0, to.z)
		if flat.length() > 0.05:
			var want := flat.normalized()
			var ang := _dir.signed_angle_to(want, Vector3.UP)
			_dir = _dir.rotated(Vector3.UP, clampf(ang, -TURN * delta, TURN * delta))
		# Hug the ground, rising to whatever limb it's going for.
		global_position.y = lerpf(global_position.y, aim.y, 1.0 - exp(-6.0 * delta))
		if bone != "" and to.length() < 0.8:
			_start_bite(drv, bone)
			return
	global_position += _dir * SPEED * delta
	look_at(global_position + _dir, Vector3.UP)


func _valid_target() -> bool:
	# Don't pass a freed physics body through a typed function argument.
	return is_instance_valid(target) and target.has_rider() and target.rider is FredDriver and not target.finished


func _nearest_bone(drv: FredDriver) -> String:
	var best := ""
	var best_d := INF
	for b in BITE_BONES:
		if drv._loose.has(b) or not drv.bones.has(b):
			continue
		var d: float = drv.bones[b].global_position.distance_to(global_position)
		if d < best_d:
			best = b
			best_d = d
	return best


func _start_bite(drv: FredDriver, bone: String) -> void:
	if is_instance_valid(owner_driver):
		drv.note_hit_by(owner_driver)
	if drv.absorb_hit():
		_fizzle()
		return
	if target.bite_escape >= 0.0:
		# Already has a dog hanging off: just take a chunk and drop.
		target.take_damage(BITE_DAMAGE * 2.0, "bite")
		Sfx.play("chomp", global_position, 2.0, 0.1)
		_fizzle()
		return
	_biting = true
	_bone = bone
	_bite_t = 0.0
	_wiggle_start = target.wiggle_count
	_ai_escapes = randf() < AI_ESCAPE_CHANCE
	target.bite_escape = 0.0
	target.take_damage(BITE_DAMAGE, "bite")
	Sfx.play("chomp", global_position, 3.0, 0.1)
	_tell(target, "DENTURES! SHAKE THEM OFF!")
	if is_instance_valid(owner_vehicle) and owner_vehicle.player_controlled:
		_tell(owner_vehicle, "Chomp! Got %s!" % target.racer_name)


func _bite(delta: float) -> void:
	var drv: FredDriver = (target.rider as FredDriver) if _valid_target() else null
	if drv == null or drv._loose.has(_bone):
		_release(false)
		return
	_bite_t += delta
	var pb: PhysicalBone3D = drv.bones[_bone]
	global_position = pb.global_position
	var face := target.global_basis.z
	face.y = 0.0
	look_at(global_position - face.normalized(), Vector3.UP)
	pb.linear_velocity += Vector3(sin(_chatter), 0.3, cos(_chatter * 0.7)) * 1.2
	target.apply_central_force(-target.linear_velocity * target.mass * 0.4)
	if fmod(_bite_t, 0.7) < delta:
		Sfx.play("chomp", global_position, -4.0, 0.15)
	var progress := clampf(float(target.wiggle_count - _wiggle_start) / float(WIGGLES_NEEDED), 0.0, 1.0)
	if not target.player_controlled:
		progress = clampf(_bite_t / BITE_TIME * (1.25 if _ai_escapes else 0.8), 0.0, 1.0)
	target.bite_escape = progress
	if target.nitro_active or progress >= 1.0:
		_release(true)
	elif _bite_t >= BITE_TIME:
		target.bite_escape = -1.0
		if is_instance_valid(owner_driver):
			drv.note_hit_by(owner_driver)
		_tell(target, ["They took my arm... with TEETH!", "Gummed clean off!", "Who's dentures are these?!"].pick_random())
		drv.sever(_bone)
		Sfx.play("chomp", global_position, 4.0, 0.0)
		_fizzle()


func _release(escaped: bool) -> void:
	if is_instance_valid(target):
		target.bite_escape = -1.0
		if escaped:
			_tell(target, ["Shook 'em off!", "Keep your teeth to yourself!"].pick_random())
	_fizzle()


## Pop off and tumble away, then vanish.
func _fizzle() -> void:
	set_physics_process(false)
	var tw := create_tween()
	tw.tween_property(self, "global_position", global_position + Vector3.UP * 1.2 - _dir * 1.5, 0.35).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "rotation:z", rotation.z + TAU, 0.35)
	tw.tween_property(self, "scale", Vector3.ONE * 0.05, 0.2)
	tw.tween_callback(queue_free)


func _tell(v: DerbyVehicle, text: String) -> void:
	var rm := get_tree().get_first_node_in_group("race_manager")
	if rm and is_instance_valid(v) and v == rm.player:
		rm.message.emit(text)


func _build() -> void:
	var gum := StandardMaterial3D.new()
	gum.albedo_color = Color(0.95, 0.45, 0.55)
	gum.roughness = 0.35
	var tooth := StandardMaterial3D.new()
	tooth.albedo_color = Color(0.98, 0.96, 0.85)
	tooth.roughness = 0.2
	# Hinged at the back so the jaws chatter open at the front (-Z faces travel).
	_top = Node3D.new()
	_top.position = Vector3(0, 0.03, 0.12)
	add_child(_top)
	_bottom = Node3D.new()
	_bottom.position = Vector3(0, -0.03, 0.12)
	add_child(_bottom)
	for jaw in [_top, _bottom]:
		var up := 1.0 if jaw == _top else -1.0
		var g := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(0.34, 0.07, 0.26)
		gm.material = gum
		g.mesh = gm
		g.position = Vector3(0, 0.03 * up, -0.13)
		jaw.add_child(g)
		for i in 6:
			var t := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.045, 0.06, 0.04)
			tm.material = tooth
			t.mesh = tm
			# Teeth around the front arch.
			var a := lerpf(-1.1, 1.1, i / 5.0)
			t.position = Vector3(sin(a) * 0.14, -0.02 * up, -0.13 - cos(a) * 0.11)
			jaw.add_child(t)
	scale = Vector3.ONE * 1.4
