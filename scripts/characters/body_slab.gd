extends RigidBody3D
## One half of a racer who got split down the middle (FredDriver.slice_vertical).
## A frozen copy of their mesh, posed the way they were at the moment of the
## cut, with everything on the far side of the cut plane thrown away by a
## shader. The insides of the mesh show through the open cut, drawn as gore.
## It's a plain rigid body: it topples, slides and gets shoved about.

const SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform bool use_tex = false;
uniform bool use_vertex_color = false;
uniform vec4 tint = vec4(0.0);
uniform vec4 gore : source_color = vec4(0.62, 0.03, 0.04, 1.0);
uniform vec3 plane_point;
uniform vec3 plane_normal = vec3(1.0, 0.0, 0.0);
varying vec3 local_pos;
void vertex() {
	local_pos = VERTEX;
}
void fragment() {
	if (dot(local_pos - plane_point, plane_normal) < 0.0) {
		discard;
	}
	if (FRONT_FACING) {
		vec4 c = albedo;
		if (use_vertex_color) {
			c *= COLOR;
		}
		if (use_tex) {
			c *= texture(albedo_tex, UV);
		}
		ALBEDO = mix(c.rgb, tint.rgb, tint.a);
		ROUGHNESS = 0.85;
	} else {
		// Looking into the hollow mesh through the cut: raw meat.
		ALBEDO = gore.rgb;
		ROUGHNESS = 0.25;
		SPECULAR = 0.8;
	}
}
"""

static var _shader: Shader

## Who this half came from, and the copy's skeleton.
var driver: Node3D
var skel: Skeleton3D


## Build one half. keep_dir (world space, unit) points at the side to keep;
## the cut plane goes through `at`.
static func create(from_model: Node3D, from_skeleton: Skeleton3D, at: Vector3, keep_dir: Vector3,
		body_mat: Material, tint: Color, bone_points: Array) -> RigidBody3D:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	var slab: RigidBody3D = load("res://scripts/characters/body_slab.gd").new()
	slab.name = "SlicedHalf"
	slab.collision_layer = GameManager.LAYER_PROPS
	slab.collision_mask = GameManager.LAYER_WORLD | GameManager.LAYER_VEHICLES | GameManager.LAYER_PROPS
	slab.mass = 25.0
	slab.continuous_cd = true
	var copy: Node3D = load(from_model.scene_file_path).instantiate()
	for ap in copy.find_children("*", "AnimationPlayer", true, false):
		ap.queue_free()
	slab.add_child(copy)
	slab.skel = copy.find_children("*", "Skeleton3D", true, false)[0]
	# Same pose as the body right now (cut-off limbs stay shrunk away).
	for i in from_skeleton.get_bone_count():
		slab.skel.set_bone_pose(i, from_skeleton.get_bone_pose(i))
	var src_meshes := from_model.find_children("*", "MeshInstance3D", true, false)
	var dst_meshes := copy.find_children("*", "MeshInstance3D", true, false)
	slab.set_meta("pending_meshes", [src_meshes, dst_meshes, at, keep_dir, body_mat, tint])
	slab.set_meta("bone_points", bone_points)
	slab.set_meta("model_xform", from_model.global_transform)
	return slab


func _ready() -> void:
	top_level = true
	var model_xform: Transform3D = get_meta("model_xform")
	var at: Vector3 = get_meta("pending_meshes")[2]
	var keep_dir: Vector3 = get_meta("pending_meshes")[3]
	# The body sits at the cut, the mesh keeps its world placement.
	global_transform = Transform3D(Basis.IDENTITY, at)
	var copy := get_child(0) as Node3D
	copy.global_transform = model_xform
	_clip_meshes()
	_build_shape(at, keep_dir)


func _clip_meshes() -> void:
	var info: Array = get_meta("pending_meshes")
	var src: Array = info[0]
	var dst: Array = info[1]
	var at: Vector3 = info[2]
	var keep_dir: Vector3 = info[3]
	var body_mat: Material = info[4]
	var tint: Color = info[5]
	for k in dst.size():
		var mesh := dst[k] as MeshInstance3D
		var from: MeshInstance3D = src[k] as MeshInstance3D if k < src.size() else null
		mesh.extra_cull_margin = 4.0
		# The cut plane in this mesh's own (skinned) space.
		var inv := mesh.global_transform.affine_inverse()
		var p_local := inv * at
		var n_local := (inv.basis * keep_dir).normalized()
		mesh.material_overlay = null
		for s in mesh.mesh.get_surface_count():
			var src_mat: Material = body_mat
			if src_mat == null and from:
				src_mat = from.material_override
				if src_mat == null:
					src_mat = from.get_surface_override_material(s)
				if src_mat == null:
					src_mat = from.mesh.surface_get_material(s)
			var m := ShaderMaterial.new()
			m.shader = _shader
			if src_mat is BaseMaterial3D:
				var b := src_mat as BaseMaterial3D
				m.set_shader_parameter("albedo", b.albedo_color)
				m.set_shader_parameter("use_vertex_color", b.vertex_color_use_as_albedo)
				if b.albedo_texture:
					m.set_shader_parameter("albedo_tex", b.albedo_texture)
					m.set_shader_parameter("use_tex", true)
			m.set_shader_parameter("tint", tint if tint.a > 0.0 else Color(0, 0, 0, 0))
			m.set_shader_parameter("plane_point", p_local)
			m.set_shader_parameter("plane_normal", n_local)
			mesh.set_surface_override_material(s, m)
		mesh.material_override = null


## A box round the bones on our side of the cut, so the half lies flat and
## tumbles about roughly the right size.
func _build_shape(at: Vector3, keep_dir: Vector3) -> void:
	var pts: Array = get_meta("bone_points")
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var count := 0
	for p: Vector3 in pts:
		if (p - at).dot(keep_dir) < -0.02:
			continue
		var l := p - at
		lo = lo.min(l)
		hi = hi.max(l)
		count += 1
	if count == 0:
		lo = Vector3(-0.1, -0.5, -0.1)
		hi = Vector3(0.1, 0.5, 0.1)
	lo -= Vector3.ONE * 0.08
	hi += Vector3.ONE * 0.08
	var size := (hi - lo).max(Vector3.ONE * 0.14)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = (lo + hi) * 0.5
	add_child(shape)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = shape.position
