extends "res://scripts/vehicles/walker.gd"
## Crutches Clyde. The "ride" is his pair of crutches: he vaults along on
## them (crutches plant, body swings through, plant again) with his bad leg
## in a cast held up off the ground, and instead of punching he whips one
## crutch round at whoever is beside or ahead of him.
##
## Reuses the walker's stepping (walker.gd) and attack timing; the
## crutches are Visuals/CrutchL and Visuals/CrutchR, each with its origin
## on the hand grip, so they pivot in his hands.

## How far the crutches swing fore and aft over a vault (radians).
@export var vault_swing := 0.32

var _crutches := {}
var _crutch_rest := {}
var _swing_side := "Left"
var _swing_yaw := 0.0


func _ready() -> void:
	super()
	for side in ["Left", "Right"]:
		var c := get_node_or_null("Visuals/Crutch" + side[0]) as Node3D
		if c:
			_crutches[side] = c
			_crutch_rest[side] = c.transform
	_build_cast.call_deferred()


## A plaster cast on the bad (right) leg.
func _build_cast() -> void:
	var d := rider as FredDriver
	if d == null or d.skeleton == null:
		return
	var attach := BoneAttachment3D.new()
	attach.name = "LegCast"
	attach.bone_name = FredDriver.BONE_PREFIX + "RightLeg"
	d.skeleton.add_child(attach)
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.075
	m.bottom_radius = 0.065
	m.height = 0.42
	m.radial_segments = 10
	mi.mesh = m
	mi.position = Vector3(0, 0.22, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.95, 0.9)
	mat.roughness = 1.0
	mi.material_override = mat
	attach.add_child(mi)


## No arms, no vaulting; legs matter much less (he's mostly on one anyway).
func _mobility() -> float:
	var d := rider as FredDriver
	if d == null:
		return 1.0
	var m := 1.0
	for side in ["Left", "Right"]:
		if d._loose.has(side + "Arm") or d._loose.has(side + "ForeArm"):
			m -= 0.4
	if d._loose.has("LeftLeg") or d._loose.has("LeftFoot"):
		m -= 0.2
	return maxf(m, 0.15)


func _physics_process(delta: float) -> void:
	super(delta)
	var d := rider as FredDriver
	if d and d.is_seated():
		d.pose_phase = step_phase * TAU


func _reach(d: FredDriver) -> float:
	return slam_range * (d.attack_range / 1.8) + (0.6 if d.chainsaw_time > 0.0 else 0.0)


func _grip_pos() -> Vector3:
	var c: Node3D = _crutches.get(_swing_side)
	return c.global_position if c else global_position


## Middle of the swinging crutch's lower half, where it connects.
func _impact_point() -> Vector3:
	var c: Node3D = _crutches.get(_swing_side)
	if c == null:
		return global_position + global_basis.z
	return c.global_transform * Vector3(0, -0.7, 0)


## Whoever is closest beside or ahead, swung at from the near crutch.
func _find_target(d: FredDriver, slack: float) -> FredDriver:
	var best: FredDriver
	var best_d := _reach(d) * slack
	var fwd := global_basis.z
	fwd.y = 0.0
	for o in get_tree().get_nodes_in_group("derby_drivers"):
		var other := o as FredDriver
		if other == null or other == d or not other.is_seated() or other._vehicle == self:
			continue
		var to: Vector3 = other.bones["Hips"].global_position - global_position
		var dist := to.length()
		to.y = 0.0
		if dist >= best_d or rad_to_deg(fwd.angle_to(to)) > slam_arc:
			continue
		best = other
		best_d = dist
	if best:
		var local: Vector3 = global_basis.inverse() * (best.bones["Hips"].global_position - global_position)
		_swing_side = "Left" if local.x > 0.0 else "Right"
		# Swing out toward them (yaw about the grip), capped so it stays a swing.
		_swing_yaw = clampf(atan2(local.x, maxf(local.z, 0.05)), -1.2, 1.2)
	return best


func _land_slam(d: FredDriver) -> void:
	_slam_hit = true
	var at := _impact_point()
	Sfx.play("can_clank", at, 0.0, 0.15)
	var target := _slam_target
	if not is_instance_valid(target) or not target.is_seated() or target.bones["Hips"].global_position.distance_to(global_position) > _reach(d) * 1.4:
		return # whiffed
	var hit_name := "Spine1"
	var hit_d := INF
	for n in target.bones:
		if target._loose.has(n):
			continue
		var dist: float = target.bones[n].global_position.distance_to(at)
		if dist < hit_d:
			hit_d = dist
			hit_name = n
	target.note_hit_by(d)
	var victim := target._vehicle as DerbyVehicle
	var shared_shield := victim != null and victim.rider != target and victim.rider is FredDriver and (victim.rider as FredDriver).absorb_hit()
	if target.absorb_hit() or shared_shield:
		return # painkillers
	Sfx.play("punch", at, 3.0, 0.1)
	var flat: Vector3 = target.bones["Hips"].global_position - global_position
	flat.y = 0.0
	flat = flat.normalized() if flat.length_squared() > 0.0001 else global_basis.z
	if d.chainsaw_time > 0.0:
		Sfx.play("saw_cut", at, 0.0, 0.1)
		var limbs := FredDriver.LIMB_BONES.filter(func(n): return not target._loose.has(n))
		if not limbs.is_empty():
			target.sever(hit_name if limbs.has(hit_name) else limbs.pick_random())
	target.bones[hit_name].linear_velocity += flat * 8.0 + Vector3.UP * 1.5
	target.bones["Head"].linear_velocity += flat * 3.0
	if victim:
		victim.apply_central_impulse((flat * 2.0 + Vector3.UP * 0.3) * victim.mass)
		victim.take_damage(d.punch_damage * slam_damage_mult, "crutch")
	if FredDriver.LIMB_BONES.has(hit_name):
		target.damage_limb(hit_name, d.strike_limb_damage)


## Crutches swing fore and aft with each vault; an attack whips one round.
func _animate_frame(_delta: float) -> void:
	var ph := step_phase if engine_force > 0.0 else 0.0
	# Planted for most of the step (they rotate back as he swings past
	# them), then flicked forward for the next plant.
	var gait := 0.0
	var lift := 0.0
	if ph < 0.7:
		gait = lerpf(-vault_swing, vault_swing, ph / 0.7)
	else:
		var k := (ph - 0.7) / 0.3
		gait = lerpf(vault_swing, -vault_swing, smoothstep(0.0, 1.0, k))
		lift = sin(k * PI) * 0.06
	for side in _crutches:
		var c: Node3D = _crutches[side]
		var xf: Transform3D = _crutch_rest[side]
		var pitch := gait
		var yaw := 0.0
		if _slam_t >= 0.0 and side == _swing_side:
			var t := _slam_t
			if t < 0.55:
				pitch = lerpf(gait, 0.9, smoothstep(0.0, 0.55, t)) # cock it back
				yaw = _swing_yaw * 0.3 * smoothstep(0.0, 0.55, t)
			elif t < 0.8:
				var k := smoothstep(0.55, 0.8, t)
				pitch = lerpf(0.9, -1.55, k) # whip the tip round and up
				yaw = lerpf(_swing_yaw * 0.3, _swing_yaw, k)
			else:
				var k := smoothstep(0.8, 1.0, t)
				pitch = lerpf(-1.55, gait, k)
				yaw = lerpf(_swing_yaw, 0.0, k)
		xf.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * xf.basis
		xf.origin.y += lift
		c.transform = xf
