class_name SoupCan
extends RigidBody3D
## A can of soup lobbed by Gail. Bonks the first racer it hits (cart or
## body), then bounces around and disappears.

## Seconds before a thrown can vanishes.
@export var lifetime := 4.0
## Homing: how fast (rad/s) the can can turn toward its target in flight.
## Low enough that a hard swerve still dodges it.
@export var turn_rate := 1.5
## Stops homing this close to the target (m), so a late swerve escapes it.
@export var commit_distance := 2.5

var target: FredDriver
var thrower: FredDriver
var damage := 12.0
var _spent := false
var _age := 0.0


func setup(by: FredDriver, dmg: float) -> void:
	thrower = by
	damage = dmg
	# Don't hit Gail or her own chair on the way out.
	for b in by.bones.values():
		add_collision_exception_with(b)
	if by._vehicle:
		add_collision_exception_with(by._vehicle)


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_age += delta
	_home(delta)
	if _age > lifetime:
		queue_free()
	elif _age > lifetime - 0.5:
		scale = Vector3.ONE * maxf((lifetime - _age) / 0.5, 0.05)


## Bend the can's sideways path toward the target, a little at a time.
func _home(delta: float) -> void:
	if _spent or target == null or not is_instance_valid(target) or not target.is_seated():
		return
	var to: Vector3 = target.bones["Spine1"].global_position - global_position
	to.y = 0.0
	var v := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	if to.length() < commit_distance or v.length() < 1.0:
		target = null # committed: no more corrections
		return
	if v.dot(to) < 0.0:
		target = null # flew past
		return
	var angle := v.signed_angle_to(to, Vector3.UP)
	var turn := clampf(angle, -turn_rate * delta, turn_rate * delta)
	v = v.rotated(Vector3.UP, turn)
	linear_velocity = Vector3(v.x, linear_velocity.y, v.z)


func _on_body_entered(body: Node) -> void:
	if _spent:
		return
	var victim_vehicle: DerbyVehicle
	var victim_driver: FredDriver
	if body is DerbyVehicle:
		victim_vehicle = body
		victim_driver = victim_vehicle.rider as FredDriver
	elif body is PhysicalBone3D:
		var n := body.get_parent()
		while n and not n is FredDriver:
			n = n.get_parent()
		victim_driver = n as FredDriver
		if victim_driver:
			victim_vehicle = victim_driver._vehicle as DerbyVehicle
	if victim_vehicle == null or victim_driver == thrower:
		_spent = true # hit the ground or a wall: now it's just litter
		Sfx.play("can_clank", global_position, -10.0, 0.2)
		return
	_spent = true
	Sfx.play("can_clank", global_position, 2.0, 0.1)
	if victim_driver:
		victim_driver.note_hit_by(thrower)
		if victim_driver.absorb_hit():
			linear_velocity = -linear_velocity * 0.4 + Vector3.UP * 3.0
			return
	var push := linear_velocity
	push.y = 0.0
	if victim_vehicle.has_rider():
		victim_vehicle.take_damage(damage, "can")
		victim_vehicle.apply_central_impulse(push.normalized() * victim_vehicle.mass * 0.6)
	if body is PhysicalBone3D and victim_driver:
		(body as PhysicalBone3D).linear_velocity += push.normalized() * 2.0
		var short_name := String((body as PhysicalBone3D).bone_name).trim_prefix(FredDriver.BONE_PREFIX)
		if FredDriver.LIMB_BONES.has(short_name):
			victim_driver.damage_limb(short_name, damage)
		victim_driver.stagger(0.25)
	linear_velocity = -linear_velocity * 0.3 + Vector3.UP * 2.0
