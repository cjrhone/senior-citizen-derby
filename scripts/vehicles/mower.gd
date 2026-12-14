extends DerbyVehicle
## Mower Merle's ride-on lawn mower. Merle doesn't throw a punch: the
## spinning blade under the deck is the weapon. Drive into someone and it
## chews their ride and their legs a bite at a time (legs come off), and
## anyone lying on the ground after a wipeout loses a limb outright.
##
## Visuals/Blade spins under the deck; the blade's reach scales with the
## Reach stat and how fast it bites with Attack Speed.

## Radius (m) of the blade's bite around the deck, at Reach 1.8.
@export var blade_range := 1.15
## Seconds between bites on the same racer, as a share of attack_cooldown.
@export var bite_share := 0.45
## Damage per bite as a share of punch_damage (ride) and strike_limb_damage (legs).
@export var ride_damage_share := 0.45
@export var leg_damage_share := 0.6
## Blade spin (radians per second).
@export var blade_spin := 40.0

const LEG_BONES := ["LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]

var _blade: Node3D
var _cooldowns := {}
var _clippings: CPUParticles3D
var _wheel_vis: Array[Node3D] = []
var _wheel_r: Array[float] = []
var _roll := 0.0


func _ready() -> void:
	super()
	_blade = get_node_or_null("Visuals/Blade")
	for c in get_node("Visuals").get_children():
		if c.name.begins_with("Wheel") and c is Node3D:
			_wheel_vis.append(c)
			_wheel_r.append(0.25 if c.name.ends_with("B") else 0.14)
	_build_clippings()


func _build_clippings() -> void:
	_clippings = CPUParticles3D.new()
	_clippings.name = "Clippings"
	_clippings.emitting = false
	_clippings.amount = 40
	_clippings.lifetime = 0.7
	_clippings.one_shot = false
	_clippings.explosiveness = 0.0
	_clippings.direction = Vector3(0, 0.6, -1)
	_clippings.spread = 35.0
	_clippings.initial_velocity_min = 2.0
	_clippings.initial_velocity_max = 4.5
	_clippings.gravity = Vector3(0, -9.8, 0)
	_clippings.scale_amount_min = 0.5
	_clippings.scale_amount_max = 1.0
	var m := BoxMesh.new()
	m.size = Vector3(0.03, 0.01, 0.06)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.75, 0.2)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	_clippings.mesh = m
	_clippings.position = Vector3(0, 0.12, -0.6) # spat out the side chute at the back
	add_child(_clippings)


func _blade_pos() -> Vector3:
	return _blade.global_position if _blade else global_position


func _physics_process(delta: float) -> void:
	super(delta)
	var d := rider as FredDriver
	var on := d != null and has_rider() and not finished
	if _blade and on:
		_blade.rotation.y = fmod(_blade.rotation.y + blade_spin * delta, TAU)
	_roll += forward_speed() * delta
	for i in _wheel_vis.size():
		_wheel_vis[i].rotation.x = _roll / _wheel_r[i]
	if _clippings:
		_clippings.emitting = on and absf(forward_speed()) > 1.0
	for k in _cooldowns.keys():
		_cooldowns[k] -= delta
	if not on or locked:
		return
	var reach := blade_range * (d.attack_range / 1.8) + (0.4 if d.chainsaw_time > 0.0 else 0.0)
	var interval := d.attack_cooldown * bite_share * (0.5 if d.prune_time > 0.0 else 1.0)
	var at := _blade_pos()
	for o in get_tree().get_nodes_in_group("derby_drivers"):
		var other := o as FredDriver
		if other == null or other == d or other._vehicle == self:
			continue
		if _cooldowns.get(other, 0.0) > 0.0:
			continue
		# Closest leg bone (or any bone, for someone lying on the ground).
		var best := ""
		var best_d := INF
		for n in other.bones:
			if other._loose.has(n):
				continue
			if other.is_seated() and not LEG_BONES.has(n) and n != "Hips":
				continue
			var p: Vector3 = other.bones[n].global_position
			if p.y - at.y > (1.0 if other.is_seated() else 0.5):
				continue
			var flat := p - at
			flat.y = 0.0
			var dist := flat.length()
			if dist < best_d:
				best_d = dist
				best = n
		if best == "" or best_d > reach:
			continue
		_cooldowns[other] = interval if other.is_seated() else maxf(interval, 1.0)
		if other.is_seated():
			_bite_rider(d, other, best)
		else:
			_bite_ragdoll(d, other)


## Chew on a racer who's still riding: their ride takes damage and the
## nearest leg gets mangled.
func _bite_rider(d: FredDriver, other: FredDriver, bone: String) -> void:
	var victim := other._vehicle as DerbyVehicle
	if victim == null or victim.on_lift or victim.immune_time > 0.0:
		return
	other.note_hit_by(d)
	var shared_shield := victim.rider != other and victim.rider is FredDriver and (victim.rider as FredDriver).absorb_hit()
	if other.absorb_hit() or shared_shield:
		return # painkillers
	var at: Vector3 = other.bones[bone].global_position
	Sfx.play("saw_cut", at, -2.0, 0.15)
	_burst(at)
	var away: Vector3 = victim.global_position - global_position
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.0001 else global_basis.x
	victim.apply_central_impulse((away * 1.2 + Vector3.UP * 0.4) * victim.mass)
	other.bones[bone].linear_velocity += away * 4.0 + Vector3.UP * 3.0
	victim.take_damage(d.punch_damage * ride_damage_share, "mower")
	var limb := bone if FredDriver.LIMB_BONES.has(bone) else ""
	if limb == "":
		return
	if d.chainsaw_time > 0.0:
		other.sever(limb)
	else:
		other.damage_limb(limb, d.strike_limb_damage * leg_damage_share)


## Someone lying in the way: something comes off.
func _bite_ragdoll(d: FredDriver, other: FredDriver) -> void:
	var limbs := FredDriver.LIMB_BONES.filter(func(n): return not other._loose.has(n))
	if limbs.is_empty():
		return
	var at: Vector3 = other.bones["Hips"].global_position
	Sfx.play("saw_cut", at, 0.0, 0.15)
	_burst(at)
	other.note_hit_by(d)
	other.sever(limbs.pick_random())
	other.bones["Hips"].linear_velocity += Vector3.UP * 4.0 + global_basis.x * randf_range(-2.0, 2.0)


## A puff of clippings and red mist at the bite.
func _burst(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 24
	p.lifetime = 0.6
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -9.8, 0)
	var m := BoxMesh.new()
	m.size = Vector3(0.04, 0.02, 0.05)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.05, 0.05) if randf() < 0.5 else Color(0.35, 0.75, 0.2)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	get_tree().current_scene.add_child(p)
	p.global_position = at
	get_tree().create_timer(1.2, false).timeout.connect(p.queue_free)
