extends Node3D
## Dresses the Superspeed track at load time, following Track/RacingLine: the
## road with its kerbs, painted arrows and barriers, chevron boards round the
## bends, grandstands full of pensioners, floodlights and the start gantry.
## Purely visual: the collision lives in speedway.tscn (tools/build_speedway.py).

## Half the width of the road (m). The course map reads this too.
@export var half_width := 10.0
@export var wall_height := 1.1

const STEP := 2.0
const RED := Color(0.86, 0.13, 0.2)
const CREAM := Color(0.98, 0.95, 0.88)

var _curve: Curve3D
var _length := 0.0


func _ready() -> void:
	var line := get_node_or_null("../RacingLine") as Path3D
	if line == null or line.curve == null:
		return
	_curve = line.curve
	_length = _curve.get_baked_length()
	_road()
	_barriers()
	_arrows()
	_chevrons()
	_stands()
	_floodlights()
	_trees()
	_gantry()


# --- Helpers -------------------------------------------------------------------

func _mat(color: Color, rough := 0.85, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


func _paint() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Where the road is at a distance round the lap: x = the driver's left, z = ahead.
func _frame(s: float) -> Transform3D:
	var p := _curve.sample_baked(fposmod(s, _length))
	var fwd := _curve.sample_baked(fposmod(s + 0.6, _length)) - _curve.sample_baked(fposmod(s - 0.6, _length))
	fwd.y = 0.0
	fwd = fwd.normalized()
	return Transform3D(Basis(Vector3.UP.cross(fwd), Vector3.UP, fwd), Vector3(p.x, 0.0, p.z))


## Signed turn (radians, + = left) over the next few metres.
func _bend(s: float) -> float:
	return _frame(s - 5.0).basis.z.signed_angle_to(_frame(s + 5.0).basis.z, Vector3.UP)


func _box(size: Vector3, xf: Transform3D, mat: Material, parent: Node3D = self) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	mi.transform = xf
	parent.add_child(mi)


func _batch(mesh: Mesh, spots: Array[Transform3D], colors: Array[Color] = []) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)


## A strip that follows the road between two (sideways, height) edges.
func _ribbon(st: SurfaceTool, a: Vector2, b: Vector2, normal: Vector3, color_at: Callable) -> void:
	var n := roundi(_length / STEP)
	for i in n:
		var f0 := _frame(i * _length / n)
		var f1 := _frame((i + 1) * _length / n)
		var quad := [f0 * Vector3(a.x, a.y, 0), f0 * Vector3(b.x, b.y, 0), f1 * Vector3(b.x, b.y, 0), f1 * Vector3(a.x, a.y, 0)]
		st.set_color(color_at.call(i))
		var up := f0.basis * normal
		_tri(st, quad[0], quad[1], quad[2], up)
		_tri(st, quad[0], quad[2], quad[3], up)


## One triangle, wound so its lit side faces along the normal.
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	st.set_normal(normal)
	var order := [a, c, b] if (b - a).cross(c - a).dot(normal) > 0.0 else [a, b, c]
	for p in order:
		st.add_vertex(p)


func _finish(st: SurfaceTool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _paint()
	add_child(mi)


# --- Road ----------------------------------------------------------------------

func _road() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := half_width
	var tarmac := Color(0.23, 0.22, 0.27)
	_ribbon(st, Vector2(-w - 0.4, 0.02), Vector2(w + 0.4, 0.02), Vector3.UP, func(_i): return tarmac)
	for side in [-1.0, 1.0]:
		_ribbon(st, Vector2(side * (w - 1.0), 0.035), Vector2(side * (w + 0.2), 0.035), Vector3.UP,
				func(i): return RED if (i / 2) % 2 == 0 else CREAM)
		_ribbon(st, Vector2(side * (w - 1.35), 0.035), Vector2(side * (w - 1.2), 0.035), Vector3.UP, func(_i): return CREAM)
	_finish(st)


func _barriers() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var teal := Color(0.13, 0.42, 0.5)
	var pick := func(i): return teal if (i / 4) % 2 == 0 else CREAM
	for side: float in [-1.0, 1.0]:
		var near := side * (half_width + 0.2)
		var far := side * (half_width + 0.7)
		_ribbon(st, Vector2(near, 0), Vector2(near, wall_height), Vector3(-side, 0, 0), pick)
		_ribbon(st, Vector2(near, wall_height), Vector2(far, wall_height), Vector3.UP, pick)
		_ribbon(st, Vector2(far, 0), Vector2(far, wall_height), Vector3(side, 0, 0), pick)
	_finish(st)


## Painted arrows down the middle, streaking past underneath you.
func _arrows() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(1.0, 0.78, 0.2))
	var s := 12.0
	while s < _length - 8.0:
		var f := _frame(s)
		for x: float in [-1.0, 1.0]:
			var tip := f * Vector3(0, 0.04, 1.5)
			var tail := f * Vector3(x * 1.3, 0.04, -1.0)
			_tri(st, tip, f * Vector3(x * 1.3, 0.04, 0), tail, Vector3.UP)
			_tri(st, tip, tail, f * Vector3(0, 0.04, 0.5), Vector3.UP)
		s += 14.0
	_finish(st)


## Arrow boards on the outside of every bend, pointing the way round.
func _chevrons() -> void:
	var board := _mat(Color(0.1, 0.07, 0.16))
	var glow := _mat(Color(1.0, 0.72, 0.12), 0.5, 1.3)
	var s := 0.0
	while s < _length:
		var turn := _bend(s)
		if absf(turn) > 0.2:
			var out := -signf(turn)
			var f := _frame(s)
			# Stand behind the barrier, facing the oncoming racers.
			var n := Node3D.new()
			n.transform = Transform3D(f.basis.rotated(Vector3.UP, out * 0.6), f * Vector3(out * (half_width + 1.6), 0, 0))
			add_child(n)
			_box(Vector3(2.6, 1.7, 0.12), Transform3D(Basis.IDENTITY, Vector3(0, 2.2, 0)), board, n)
			_box(Vector3(0.14, 1.6, 0.14), Transform3D(Basis.IDENTITY, Vector3(0, 0.7, 0.05)), board, n)
			for k: float in [-0.55, 0.55]:
				for up: float in [-1.0, 1.0]:
					# Two slanted bars make a ">" pointing into the bend.
					_box(Vector3(0.85, 0.2, 0.06), Transform3D(Basis(Vector3.BACK, up * out * 0.8), Vector3(k, 2.2 + up * 0.28, -0.09)), glow, n)
		s += 9.0


# --- Around the track ------------------------------------------------------------

func _stand(xf: Transform3D, seats: int, people: Array[Transform3D], shirts: Array[Color], rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.transform = xf
	add_child(n)
	var concrete := _mat(Color(0.62, 0.58, 0.62))
	var width := seats * 0.95 + 1.0
	for row in 5:
		_box(Vector3(width, 0.8, 1.3), Transform3D(Basis.IDENTITY, Vector3(0, 0.6 + row * 0.8, row * 1.3)), concrete, n)
		_box(Vector3(width, 0.6 + row * 0.8, 1.3), Transform3D(Basis.IDENTITY, Vector3(0, (0.2 + row * 0.8) * 0.5, row * 1.3)), concrete, n)
		for i in seats:
			if rng.randf() < 0.2:
				continue
			people.append(xf * Transform3D(Basis.IDENTITY, Vector3((i - (seats - 1) * 0.5) * 0.95 + rng.randf_range(-0.12, 0.12), 1.35 + row * 0.8, row * 1.3)))
			shirts.append(Color.from_hsv(rng.randf(), rng.randf_range(0.35, 0.8), rng.randf_range(0.6, 0.95)))
	_box(Vector3(width + 0.6, 0.2, 7.6), Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, 7.2, 2.8)), _mat(Color(0.8, 0.2, 0.36)), n)
	for x: float in [-width * 0.5, width * 0.5]:
		_box(Vector3(0.2, 7.0, 0.2), Transform3D(Basis.IDENTITY, Vector3(x, 3.5, 5.8)), concrete, n)
		_box(Vector3(0.14, 7.2, 0.14), Transform3D(Basis.IDENTITY, Vector3(x, 3.6, -0.5)), concrete, n)


func _stands() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 65
	var people: Array[Transform3D] = []
	var shirts: Array[Color] = []
	# Distance round the lap, side (+1 = the driver's left), seats per row.
	for spec in [[-30.0, 1.0, 26], [24.0, 1.0, 26], [_length * 0.57, 1.0, 26], [_length * 0.45, 1.0, 16]]:
		var f := _frame(spec[0])
		var side: float = spec[1]
		# Local +Z points away from the road.
		var away := f.basis.x * side
		_stand(Transform3D(Basis(Vector3.UP.cross(away), Vector3.UP, away), f * Vector3(side * (half_width + 5.0), 0, 0)), spec[2], people, shirts, rng)
	var shirt := StandardMaterial3D.new()
	shirt.vertex_color_use_as_albedo = true
	var body := CapsuleMesh.new()
	body.radius = 0.27
	body.height = 0.95
	body.radial_segments = 8
	body.rings = 2
	body.material = shirt
	_batch(body, people, shirts)
	# Every last head of hair is grey.
	var hair := SphereMesh.new()
	hair.radius = 0.2
	hair.height = 0.4
	hair.radial_segments = 8
	hair.rings = 4
	hair.material = _mat(Color(0.88, 0.87, 0.9))
	var heads: Array[Transform3D] = []
	for p in people:
		heads.append(p.translated(Vector3.UP * 0.6))
	_batch(hair, heads)


func _floodlights() -> void:
	var pole := _mat(Color(0.3, 0.3, 0.36), 0.5)
	var lamp := _mat(Color(1.0, 0.93, 0.75), 0.4, 3.0)
	var n := 12
	for i in n:
		var f := _frame((i + 0.4) * _length / n)
		var x := half_width + 3.0
		_box(Vector3(0.3, 11.0, 0.3), Transform3D(Basis.IDENTITY, f * Vector3(-x, 5.5, 0)), pole)
		_box(Vector3(0.4, 1.2, 3.0), Transform3D(f.basis, f * Vector3(-x + 0.4, 11.0, 0)), lamp)


## Trees in the infield and all round the outside, well clear of the road.
func _trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90
	var trunks: Array[Transform3D] = []
	var leaves: Array[Transform3D] = []
	for i in 260:
		var p := Vector3(rng.randf_range(-190, 190), 0, rng.randf_range(-140, 150))
		if _curve.get_closest_point(p).distance_to(p) < half_width + 18.0:
			continue
		var size := rng.randf_range(1.1, 2.2)
		trunks.append(Transform3D(Basis.from_scale(Vector3.ONE * size), p + Vector3.UP * size))
		for k in 3:
			var blob := size * (1.35 - k * 0.27)
			leaves.append(Transform3D(Basis.from_scale(Vector3.ONE * blob), p + Vector3(0.2 * (k - 1), 2.3 + k * 0.75, 0.1 * k) * size))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.17
	trunk.bottom_radius = 0.24
	trunk.radial_segments = 8
	trunk.material = _mat(Color(0.36, 0.25, 0.2))
	_batch(trunk, trunks)
	var leaf := SphereMesh.new()
	leaf.radius = 1.0
	leaf.height = 2.0
	leaf.radial_segments = 14
	leaf.rings = 7
	leaf.material = _mat(Color(0.2, 0.42, 0.27))
	_batch(leaf, leaves)


func _gantry() -> void:
	var f := _frame(0.0)
	var dark := _mat(Color(0.13, 0.08, 0.2))
	var n := Node3D.new()
	n.transform = f
	add_child(n)
	for x: float in [-half_width - 1.3, half_width + 1.3]:
		_box(Vector3(0.6, 9.0, 0.6), Transform3D(Basis.IDENTITY, Vector3(x, 4.5, 1.0)), dark, n)
	_box(Vector3(half_width * 2.0 + 3.2, 2.4, 0.5), Transform3D(Basis.IDENTITY, Vector3(0, 7.8, 1.0)), dark, n)
	for spec in [["GOLDEN YEARS SPEEDWAY", 150, 8.15, Color(1.0, 0.85, 0.3)], ["PLEASE KEEP YOUR TEETH IN AT ALL TIMES", 62, 7.1, Color(0.5, 1.0, 0.85)]]:
		var l := Label3D.new()
		l.text = spec[0]
		l.font_size = spec[1]
		l.pixel_size = 0.0085
		l.outline_size = 16
		l.modulate = spec[3]
		# Facing the racers as they come to the line.
		l.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, spec[2], 0.7))
		n.add_child(l)
	# Chequered start line.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := half_width * 0.1
	for row in 3:
		for i in 20:
			st.set_color(Color(0.06, 0.06, 0.08) if (i + row) % 2 else Color.WHITE)
			var x := half_width * (i / 10.0 - 1.0)
			var z := row * 0.8
			var near := f * Vector3(x, 0.045, z)
			var far := f * Vector3(x + w, 0.045, z + 0.8)
			_tri(st, near, f * Vector3(x + w, 0.045, z), far, Vector3.UP)
			_tri(st, near, far, f * Vector3(x, 0.045, z + 0.8), Vector3.UP)
	_finish(st)
