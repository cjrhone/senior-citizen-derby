extends Node3D
## Builds the dog park dressing at load time: picket fence posts, trees,
## benches, hydrants, poop-bag stations and the park sign. Purely visual.

const HALF_X := 56.0
const HALF_Z := 36.0


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	_fence()
	_trees(rng)
	_benches()
	_hydrants()
	_sign()


func _mat(color: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot_y
	add_child(mi)
	return mi


func _fence() -> void:
	# One multimesh of pickets around the whole perimeter.
	var white := _mat(Color(0.97, 0.97, 0.94))
	var picket := BoxMesh.new()
	picket.size = Vector3(0.12, 1.3, 0.05)
	picket.material = white
	var spots: Array[Transform3D] = []
	var step := 0.45
	var x := -HALF_X
	while x <= HALF_X:
		for z in [-HALF_Z, HALF_Z]:
			spots.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.65, z)))
		x += step
	var z2 := -HALF_Z
	while z2 <= HALF_Z:
		for xx in [-HALF_X, HALF_X]:
			spots.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(xx, 0.65, z2)))
		z2 += step
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = picket
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)


func _tree(pos: Vector3, scale_f: float) -> void:
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.18 * scale_f
	tm.bottom_radius = 0.25 * scale_f
	tm.height = 2.2 * scale_f
	tm.material = _mat(Color(0.42, 0.28, 0.16))
	trunk.mesh = tm
	trunk.position = pos + Vector3.UP * tm.height * 0.5
	add_child(trunk)
	var leaf := _mat(Color(0.2, 0.5, 0.18))
	for k in 3:
		var blob := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = (1.3 - k * 0.25) * scale_f
		sm.height = sm.radius * 2.0
		sm.material = leaf
		blob.mesh = sm
		blob.position = pos + Vector3(0.3 * (k - 1), (2.3 + k * 0.7) * scale_f, 0.2 * k - 0.2)
		add_child(blob)


func _trees(rng: RandomNumberGenerator) -> void:
	# On the central lawn.
	for i in 9:
		_tree(Vector3(rng.randf_range(-30, 30), 1.5, rng.randf_range(-11, 11)), rng.randf_range(0.8, 1.3))
	# Outside the fence.
	for i in 30:
		var side := rng.randi() % 4
		var p := Vector3.ZERO
		match side:
			0: p = Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(40, 60))
			1: p = Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(-60, -40))
			2: p = Vector3(rng.randf_range(60, 80), 0, rng.randf_range(-40, 40))
			_: p = Vector3(rng.randf_range(-80, -60), 0, rng.randf_range(-40, 40))
		_tree(p, rng.randf_range(1.0, 1.6))


func _bench(pos: Vector3, rot_y: float) -> void:
	var wood := _mat(Color(0.55, 0.35, 0.2))
	var iron := _mat(Color(0.15, 0.15, 0.15), 0.5)
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = rot_y
	add_child(n)
	for spec in [[Vector3(1.8, 0.06, 0.45), Vector3(0, 0.45, 0), wood], [Vector3(1.8, 0.4, 0.06), Vector3(0, 0.75, -0.22), wood],
			[Vector3(0.06, 0.45, 0.45), Vector3(-0.8, 0.22, 0), iron], [Vector3(0.06, 0.45, 0.45), Vector3(0.8, 0.22, 0), iron]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = spec[0]
		bm.material = spec[2]
		mi.mesh = bm
		mi.position = spec[1]
		n.add_child(mi)


func _benches() -> void:
	# Just inside the fence, facing the track.
	for x in [-40.0, -20.0, 20.0, 40.0]:
		_bench(Vector3(x, 0, HALF_Z - 0.8), PI)
		_bench(Vector3(x, 0, -HALF_Z + 0.8), 0.0)
	# On the lawn, facing out.
	for x in [-20.0, 0.0, 20.0]:
		_bench(Vector3(x, 1.5, 13.5), 0.0)
		_bench(Vector3(x, 1.5, -13.5), PI)


func _hydrant(pos: Vector3) -> void:
	var red := _mat(Color(0.85, 0.1, 0.08), 0.4)
	var body := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.16
	c.bottom_radius = 0.2
	c.height = 0.7
	c.material = red
	body.mesh = c
	body.position = pos + Vector3.UP * 0.35
	add_child(body)
	var cap := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.17
	s.height = 0.25
	s.material = red
	cap.mesh = s
	cap.position = pos + Vector3.UP * 0.72
	add_child(cap)
	var nozzle := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.07
	nm.bottom_radius = 0.07
	nm.height = 0.5
	nm.material = red
	nozzle.mesh = nm
	nozzle.position = pos + Vector3.UP * 0.45
	nozzle.rotation.z = PI * 0.5
	add_child(nozzle)


func _hydrants() -> void:
	for p in [Vector3(55, 0, 30), Vector3(-55, 0, -30), Vector3(55, 0, -30), Vector3(-55, 0, 30), Vector3(0, 1.5, 0)]:
		_hydrant(p - Vector3(signf(p.x) * 0.6, 0, 0))


func _sign() -> void:
	var post_mat := _mat(Color(0.4, 0.27, 0.15))
	_box(Vector3(0.15, 3.2, 0.15), Vector3(-3.5, 1.6, -36.6), post_mat)
	_box(Vector3(0.15, 3.2, 0.15), Vector3(3.5, 1.6, -36.6), post_mat)
	_box(Vector3(7.6, 1.4, 0.12), Vector3(0, 2.6, -36.6), _mat(Color(0.18, 0.42, 0.2)))
	var label := Label3D.new()
	label.text = "SUNNY ACRES DOG PARK"
	label.font_size = 96
	label.pixel_size = 0.006
	label.outline_size = 16
	label.modulate = Color(1, 0.95, 0.75)
	label.position = Vector3(0, 2.75, -36.52)
	add_child(label)
	var small := Label3D.new()
	small.text = "Dogs must be on a leash. Grannies must be in a cart."
	small.font_size = 40
	small.pixel_size = 0.006
	small.outline_size = 8
	small.position = Vector3(0, 2.2, -36.52)
	add_child(small)
