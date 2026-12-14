extends Node3D
## A spare prosthetic leg lobbed at the nearest racer when the thrower already
## has all their limbs. It flies in a high, slow arc, and a red ring on the
## floor shows where it will come down, so the target can see it coming and
## steer out of the way.

## Height of the arc above the higher of the two ends (m).
const APEX := 3.2
const MIN_FLIGHT := 0.9
const MAX_FLIGHT := 1.6
const DAMAGE := 16.0
const LIMB_DAMAGE := 30.0
## How close (m) it has to pass to a racer's body to hit them.
const HIT_RADIUS := 0.75

var thrower_vehicle: DerbyVehicle
var thrower: FredDriver

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _flight := 1.2
var _t := 0.0
var _done := false
var _leg: Node3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D


## Aim at where the target will be when the leg lands.
func launch(by_vehicle: DerbyVehicle, by_driver: FredDriver, target: DerbyVehicle) -> void:
	thrower_vehicle = by_vehicle
	thrower = by_driver
	_from = global_position
	var aim: Vector3
	if target:
		var dist := _from.distance_to(target.global_position)
		_flight = clampf(dist / 10.0, MIN_FLIGHT, MAX_FLIGHT)
		aim = target.global_position + target.linear_velocity * _flight
	else:
		var fwd := by_vehicle.global_basis.z
		fwd.y = 0.0
		aim = by_vehicle.global_position + fwd.normalized() * 12.0 + by_vehicle.linear_velocity * MIN_FLIGHT
		_flight = MIN_FLIGHT * 1.3
	_to = Vector3(aim.x, maxf(aim.y, 0.0) + 0.8, aim.z)
	_place_ring()


func _ready() -> void:
	_build()


func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	var k := clampf(_t / _flight, 0.0, 1.0)
	var top := maxf(_from.y, _to.y) + APEX
	# Quadratic Bezier through a high control point: a nice readable lob.
	var ctrl := (_from + _to) * 0.5
	ctrl.y = 2.0 * top - (_from.y + _to.y) * 0.5
	var a := _from.lerp(ctrl, k)
	var b := ctrl.lerp(_to, k)
	global_position = a.lerp(b, k)
	_leg.rotation.x += delta * 9.0
	_leg.rotation.z += delta * 4.0
	if _ring:
		var pulse := 0.5 + 0.5 * sin(_t * 18.0)
		_ring_mat.albedo_color.a = lerpf(0.35, 0.9, pulse)
		var s := lerpf(1.6, 1.0, k)
		_ring.scale = Vector3(s, 0.05, s)
	if k > 0.3 and _check_hit():
		return
	if k >= 1.0:
		_land()


func _check_hit() -> bool:
	for v in get_tree().get_nodes_in_group("racers"):
		var dv := v as DerbyVehicle
		if dv == null or dv == thrower_vehicle or not dv.has_rider():
			continue
		var drv := dv.rider as FredDriver
		if drv == null:
			continue
		var best := ""
		var best_d := HIT_RADIUS
		for n in drv.bones:
			if drv._loose.has(n):
				continue
			var d: float = drv.bones[n].global_position.distance_to(global_position)
			if d < best_d:
				best = n
				best_d = d
		if best == "":
			continue
		_hit(dv, drv, best)
		return true
	return false


func _hit(dv: DerbyVehicle, drv: FredDriver, bone: String) -> void:
	_done = true
	drv.note_hit_by(thrower)
	if not drv.absorb_hit():
		Sfx.play("kick", global_position, 2.0, 0.1)
		Sfx.play("can_clank", global_position, 0.0, 0.2)
		var push := _to - _from
		push.y = 0.0
		push = push.normalized()
		drv.bones[bone].linear_velocity += push * 6.0 + Vector3.UP * 2.0
		dv.apply_central_impulse(push * dv.mass * 1.6)
		dv.take_damage(DAMAGE, "leg")
		if FredDriver.LIMB_BONES.has(bone):
			drv.damage_limb(bone, LIMB_DAMAGE)
		drv.stagger(0.4)
		var rm := get_tree().get_first_node_in_group("race_manager")
		if rm and dv == rm.player:
			rm.message.emit(["Legged it!", "Spare leg to the face!", "Who throws a LEG?!"].pick_random())
		elif rm and thrower_vehicle == rm.player:
			rm.message.emit("Leg-endary throw!")
	_finish()


func _land() -> void:
	_done = true
	Sfx.play("can_clank", global_position, -4.0, 0.2)
	_finish()


## Clatter away and vanish.
func _finish() -> void:
	set_physics_process(false)
	if _ring:
		_ring.queue_free()
		_ring = null
	var tw := create_tween()
	var bounce := global_position + Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1))
	tw.tween_property(self, "global_position", bounce, 0.25).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_leg, "rotation:x", _leg.rotation.x + TAU, 0.5)
	tw.tween_property(self, "global_position:y", 0.2, 0.25).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.8)
	tw.tween_property(self, "scale", Vector3.ONE * 0.05, 0.25)
	tw.tween_callback(queue_free)


func _place_ring() -> void:
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.75
	tm.outer_radius = 0.95
	tm.rings = 32
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(1.0, 0.15, 0.1, 0.8)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.material = _ring_mat
	_ring.mesh = tm
	_ring.scale = Vector3(1, 0.05, 1)
	_ring.top_level = true
	add_child(_ring)
	_ring.global_position = Vector3(_to.x, 0.05, _to.z)


func _build() -> void:
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color(0.82, 0.85, 0.9)
	chrome.metallic = 1.0
	chrome.roughness = 0.25
	var socket := StandardMaterial3D.new()
	socket.albedo_color = Color(0.9, 0.75, 0.62)
	var shoe := StandardMaterial3D.new()
	shoe.albedo_color = Color(0.3, 0.2, 0.12)
	_leg = Node3D.new()
	add_child(_leg)
	var top := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.11
	tm.bottom_radius = 0.07
	tm.height = 0.3
	tm.material = socket
	top.mesh = tm
	top.position = Vector3(0, 0.35, 0)
	_leg.add_child(top)
	var rod := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.025
	rm.bottom_radius = 0.025
	rm.height = 0.5
	rm.material = chrome
	rod.mesh = rm
	rod.position = Vector3(0, -0.05, 0)
	_leg.add_child(rod)
	var foot := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.1, 0.08, 0.26)
	fm.material = shoe
	foot.mesh = fm
	foot.position = Vector3(0, -0.32, 0.07)
	_leg.add_child(foot)
	scale = Vector3.ONE * 1.3
