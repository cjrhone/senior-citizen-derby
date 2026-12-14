extends Node
## Running people over. Any ride rolling over a racer who's down on the
## ground crushes whatever it goes over: arms and legs tear off, a head
## pops, and going over the middle tears them in half at the waist.
## Added to the race by race_setup.gd.

## Slower than this (m/s) and a ride just bumps over a body.
@export var min_speed := 2.0
## At this speed and up a wheel always tears off what it goes over; in
## between it's a chance.
@export var sure_speed := 5.0
## Seconds before the same ride can crush the same bone again.
@export var cooldown := 0.6
## How far past the wheels a body still counts as under the ride (m).
@export var margin := 0.12
## How high off the ground a bone can be and still get run over (m).
@export var max_height := 0.45

const WAIST := ["Hips", "Spine1"]

var _footprints := {} # vehicle id -> [min x, max x, min z, max z, ground y]
var _last := {} # "vehicle:driver:bone" -> time
var _time := 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	var drivers := get_tree().get_nodes_in_group("derby_drivers")
	var downed: Array[FredDriver] = []
	for d in drivers:
		if d is FredDriver and not d.is_seated() and not d.sliced and not d.bones.is_empty():
			downed.append(d)
	if downed.is_empty():
		return
	for node in get_tree().get_nodes_in_group("racers"):
		var v := node as DerbyVehicle
		if v == null:
			continue
		var speed := v.linear_velocity.length()
		if speed < min_speed:
			continue
		var fp := _footprint(v)
		var inv := v.global_transform.affine_inverse()
		for d in downed:
			if d._vehicle == v:
				continue # not your own ride
			for n in d.bones:
				if d._loose.has(n) or d.sliced:
					continue
				var p: Vector3 = inv * (d.bones[n] as Node3D).global_position
				if p.x < fp[0] - margin or p.x > fp[1] + margin or p.z < fp[2] - margin or p.z > fp[3] + margin:
					continue
				if p.y - fp[4] > max_height:
					continue
				var key := "%d:%d:%s" % [v.get_instance_id(), d.get_instance_id(), n]
				if _time - _last.get(key, -100.0) < cooldown:
					continue
				_last[key] = _time
				_crush(v, d, n, speed)


## The ride's outline from its wheels, in its own space.
func _footprint(v: DerbyVehicle) -> Array:
	var id := v.get_instance_id()
	if _footprints.has(id):
		return _footprints[id]
	var fp := [-0.3, 0.3, -0.5, 0.5, -0.1]
	var wheels := v.find_children("*", "VehicleWheel3D", false, false)
	if not wheels.is_empty():
		fp = [INF, -INF, INF, -INF, INF]
		for w: VehicleWheel3D in wheels:
			fp[0] = minf(fp[0], w.position.x - 0.05)
			fp[1] = maxf(fp[1], w.position.x + 0.05)
			fp[2] = minf(fp[2], w.position.z - w.wheel_radius)
			fp[3] = maxf(fp[3], w.position.z + w.wheel_radius)
			fp[4] = minf(fp[4], w.position.y - w.wheel_radius - w.suspension_travel * 0.5)
	_footprints[id] = fp
	return fp


func _crush(v: DerbyVehicle, d: FredDriver, bone: String, speed: float) -> void:
	var at: Vector3 = d.bones[bone].global_position
	var chance := clampf((speed - min_speed) / maxf(sure_speed - min_speed, 0.01), 0.25, 1.0)
	if v.rider is FredDriver:
		d.note_hit_by(v.rider as FredDriver)
	Sfx.play("crunch", at, 4.0, 0.15)
	# Squash it into the ground and shove it along.
	var pb: PhysicalBone3D = d.bones[bone]
	var push := v.linear_velocity * 0.4
	push.y = -2.5
	pb.linear_velocity += push
	if randf() > chance:
		if FredDriver.LIMB_BONES.has(bone):
			d.damage_limb(bone, d.limb_health * 0.5)
		return
	if d.absorb_hit():
		return # painkillers
	if bone == "Head":
		d.sever("Head")
	elif WAIST.has(bone):
		d.sever("Spine1")
	elif FredDriver.LIMB_BONES.has(bone):
		d.sever(bone)
	v.take_damage(2.0, "crash") # a bit of a jolt for the ride too
