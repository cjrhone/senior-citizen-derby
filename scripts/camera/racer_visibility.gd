extends RefCounted
## Briefly fade a kart crossing the sightline. This leaves the physics, lights,
## collision feedback and shared materials untouched.
class Fade:
	var amount := 0.0
	var original := {}

	func apply(value: float) -> void:
		amount = value
		for mesh in original:
			if is_instance_valid(mesh):
				mesh.transparency = lerpf(original[mesh], 1.0, amount)


var _fades := {}


func update(racers: Array[Node], subject: DerbyVehicle, eye: Vector3, target: Vector3, dt: float) -> void:
	var length := eye.distance_to(target)
	var axis := eye.direction_to(target)
	for racer in racers:
		var ride := racer as DerbyVehicle
		if not ride:
			continue
		var fade: Fade = _fades.get(ride)
		var goal := 0.0
		if ride != subject and ride.global_position.distance_squared_to(eye) < (length + 3.0) ** 2:
			goal = _overlap(ride.global_position + Vector3.UP * 0.56, eye, axis, length)
			if ride.has_rider():
				var hips := ride.rider.get_focus_body()
				if hips:
					goal = maxf(goal, _overlap(hips.global_position + Vector3.UP * 0.36, eye, axis, length))
		if not fade:
			if goal <= 0.0:
				continue
			# Collect only on entry, not every frame in the middle of a pack.
			fade = Fade.new()
			for mesh in ride.find_children("*", "GeometryInstance3D", true, false):
				if mesh is MeshInstance3D or mesh is Label3D:
					fade.original[mesh] = mesh.transparency
			_fades[ride] = fade
		fade.apply(move_toward(fade.amount, goal, dt * (12.0 if goal > fade.amount else 6.0)))
		if fade.amount == 0.0:
			_fades.erase(ride)


func _overlap(point: Vector3, eye: Vector3, axis: Vector3, length: float) -> float:
	var along := (point - eye).dot(axis)
	if along < -0.25 or along >= length:
		return 0.0
	var distance := point.distance_to(eye + axis * along)
	return 0.89 * (1.0 - smoothstep(0.35, 0.93, distance)) * smoothstep(0.0, 0.6, length - along)


func reset() -> void:
	for fade in _fades.values():
		fade.apply(0.0)
	_fades.clear()
