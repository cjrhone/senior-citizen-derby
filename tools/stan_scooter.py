"""Scooter trim for build_stan.py, modelled in the game's +Y up coordinates."""
from math import cos, sin, pi

import bmesh
import bpy
from mathutils import Vector


def rgb(hexcode):
    def component(byte):
        c = byte / 255
        return c / 12.92 if c < .04045 else ((c+.055)/1.055)**2.4
    return (*(component(b) for b in bytes.fromhex(hexcode)), 1.0)


class Part:
    def __init__(self):
        self.vertices, self.faces, self.colors = [], [], []

    def add(self, vertices, faces, color):
        base = len(self.vertices)
        self.vertices.extend((x, -z, y) for x, y, z in vertices)
        self.faces.extend(tuple(base+i for i in face) for face in faces)
        self.colors.extend([rgb(color)] * len(vertices))

    def box(self, center, size, color, radius=.01, pitch=0):
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=1)
        for v in b.verts:
            v.co = Vector([v.co[i]*size[i] for i in range(3)])
        if radius:
            bmesh.ops.bevel(b, geom=list(b.edges), offset=radius, segments=2 if radius > .02 else 1,
                            affect='EDGES', profile=.5)
        b.verts.index_update()
        c, s = cos(pitch), sin(pitch)
        verts = [Vector(center)+Vector((x,y*c-z*s,z*c+y*s)) for x,y,z in [v.co for v in b.verts]]
        self.add(verts, [[v.index for v in f.verts] for f in b.faces], color)
        b.free()

    def tube(self, a, b, r, color, sides=8, end_radius=None):
        direction = (Vector(b)-Vector(a)).normalized()
        u = direction.orthogonal().normalized()
        v = direction.cross(u)
        verts, faces = [], []
        for p, radius in [(a,r),(b,end_radius or r)]:
            for i in range(sides):
                t = 2*pi*i/sides
                verts.append(Vector(p)+radius*(u*cos(t)+v*sin(t)))
        faces += [tuple(reversed(range(sides))), tuple(range(sides, 2*sides))]
        for i in range(sides):
            j = (i+1)%sides
            faces.append((i,j,sides+j,sides+i))
        self.add(verts, faces, color)

    def arch(self, x, z, color):
        verts, faces = [], []
        # Thick mudguard with two chamfers, curved over the suspension.
        cross = [(-.084,.155),(-.084,.182),(-.069,.20),(.069,.20),(.084,.182),(.084,.155)]
        n = len(cross)
        for j in range(9):
            theta = (j-4)*.34
            for dx, r in cross:
                verts.append((x+dx,.11+r*cos(theta),z+r*sin(theta)))
            if j:
                for k in range(n):
                    a = j*n+k
                    b = j*n+(k+1)%n
                    faces.append((a-n,b-n,b,a))
        faces += [tuple(range(n)),tuple(reversed(range(8*n,9*n)))]
        self.add(verts, faces, color)

    def export(self, name, path):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.update()
        assert not mesh.validate()
        b = bmesh.new()
        b.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(b, faces=list(b.faces))
        b.to_mesh(mesh)
        b.free()
        col = mesh.color_attributes.new(name='Paint', type='FLOAT_COLOR', domain='POINT')
        for d, color in zip(col.data, self.colors):
            d.color = color
        mat = bpy.data.materials.new(name+'Paint')
        mat.use_nodes = True
        vcol = mat.node_tree.nodes.new('ShaderNodeVertexColor')
        vcol.layer_name = 'Paint'
        bsdf = mat.node_tree.nodes.get('Principled BSDF')
        mat.node_tree.links.new(vcol.outputs['Color'], bsdf.inputs['Base Color'])
        bsdf.inputs['Roughness'].default_value = .48
        bsdf.inputs['Metallic'].default_value = .14
        mesh.materials.append(mat)
        obj = bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(obj)
        bpy.ops.object.select_all(action='DESELECT')
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, export_vertex_color='ACTIVE',
                                  export_animations=False, export_format='GLB')
        mesh.calc_loop_triangles()
        print(f'{name}: {len(mesh.loop_triangles)} triangles')
        return obj


def write_scooter(directory):
    red, berry, dark, trim, pad = 'c22938', '841730', '302632', 'e4cab0', '514353'
    scooter = Part()
    scooter.box((0,.228,.038),(.548,.108,1.086), red,.035)
    scooter.box((0,.28,.099),(.504,.033,.641),dark,.014)
    scooter.box((0,.311,-.356),(.50,.294,.417),berry,.047)
    scooter.box((0,.431,-.356),(.528,.085,.40),red,.033)
    scooter.box((0,.279,.46),(.54,.19,.304),red,.051)
    scooter.box((0,.222,.601),(.33,.097,.093),dark,.024)
    for sign in (-1,1):
        x = .24*sign
        for z in (-.36,.36):
            scooter.arch(x,z,red)
        scooter.box((x*.78,.324,.604),(.116,.085,.032),berry,.013)
        scooter.box((x*.78,.323,.622),(.094,.064,.024),'fff2c6',.011)
        scooter.box((x*.82,.39,-.565),(.095,.074,.027),'ff6345',.012)
        scooter.box((x*1.14,.241,.0),(.008,.018,.37),trim,.003)
        scooter.tube((x*.56,.306,-.55),(x*.56,.306,-.613),.054,dark,10,.049)
        scooter.tube((x*.56,.306,-.607),(x*.56,.306,-.615),.040,'140f19',10)
    scooter.tube((0,.404,-.2),(0,.651,-.2),.05,dark)
    scooter.box((0,.65,-.24),(.56,.116,.5),dark,.048)
    scooter.box((0,.698,-.244),(.55,.038,.48),pad,.018)
    scooter.box((0,.939,-.53),(.534,.47,.116),dark,.053,-.15)
    scooter.box((0,.96,-.593),(.443,.349,.037),pad,.017,-.15)
    for i in range(3):
        scooter.box((0,.88+i*.041,-.61-i*.006),(.321,.014,.012),dark,.004,-.15)
    scooter.box((0,1.065,-.627),(.124,.031,.015),trim,.005,-.15)
    # Tiller, basket and the high-visibility pennant inherited from the original ride.
    scooter.tube((0,.35,.575),(0,1.141,.282),.053,red,8,.044)
    scooter.tube((-.279,1.144,.285),(.279,1.144,.285),.035,dark,10)
    scooter.box((0,1.123,.29),(.143,.081,.111),red,.029)
    scooter.box((0,.505,.68),(.338,.022,.198),dark,.009)
    for level in range(4):
        x, r, y = .166+level*.013,.095+level*.009,.51+level*.062
        for s in (-1,1):
            scooter.tube((-x,y,.68+s*r),(x,y,.68+s*r),.009,dark,6)
            scooter.tube((s*x,y,.68-r),(s*x,y,.68+r),.009,dark,6)
    for s in (-1,1):
        for x in (-1,-.5,0,.5,1):
            scooter.tube((x*.166,.51,.68+s*.095),(x*.205,.696,.68+s*.122),.008,dark,6)
        scooter.tube((s*.166,.51,.68),(s*.205,.696,.68),.008,dark,6)
    scooter.tube((-.24,.454,-.536),(-.276,1.67,-.61),.009,pad,6)
    scooter.box((-.37,1.588,-.613),(.207,.135,.016),'ff8927',.007)
    scooter.box((-.372,1.61,-.621),(.201,.023,.005),'fff0c6',.002)
    body = scooter.export('Scooter', directory/'scooter.glb')

    wheel = Part()
    wheel.tube((-.04,0,0),(.04,0,0),.114,'201d28',16)
    for s in (-1,1):
        def ring(a,b,r,color,r2=None):
            wheel.tube((s*a,0,0),(s*b,0,0),r,color,16,r2)
        ring(.04,.056,.114,'302b37',.10)
        ring(.056,.059,.064,trim)
        ring(.059,.063,.052,'988786')
        ring(.063,.074,.035,trim,.028)
    tyre = wheel.export('Wheel',directory/'wheel.glb')
    # Keep an assembled, editable reference beside the rig in the .blend.
    for i,(x,z) in enumerate([(-.24,-.36),(-.24,.36),(.24,-.36),(.24,.36)]):
        w = tyre if i == 0 else tyre.copy()
        if i:
            bpy.context.collection.objects.link(w)
        w.parent = body
        w.location = (x,-z,.11)
    bpy.ops.object.select_all(action='DESELECT')
    seat_preview()


# A settled frame of the Godot ragdoll, in Blender space. Each physical
# joint has a head position (metres) and a world-space rotation from bind
# (w, x, y, z). The game continues to generate this pose procedurally.
SEATED = {
    'Head': ((-0.00387, 0.10953, 1.33822), (0.99991, 0.01290, 0.00192, 0.00352)),
    'Hips': ((0.00343, 0.16474, 0.87026), (0.99875, -0.04758, -0.00284, -0.01529)),
    'LeftArm': ((0.18798, 0.17998, 1.23422), (0.86441, -0.35507, 0.07775, -0.34739)),
    'LeftFoot': ((0.12784, 0.03634, 0.48021), (0.99351, -0.01841, -0.06886, -0.08865)),
    'LeftForeArm': ((0.21165, -0.00018, 1.10261), (0.79578, -0.46920, 0.05424, -0.37900)),
    'LeftLeg': ((0.05881, -0.16392, 0.74690), (0.98870, 0.12805, -0.02826, -0.07259)),
    'LeftUpLeg': ((0.10478, 0.15405, 0.79055), (0.79011, -0.59736, 0.09244, -0.10169)),
    'RightArm': ((-0.20001, 0.17823, 1.23859), (0.86766, -0.35687, -0.09467, 0.33293)),
    'RightFoot': ((-0.11356, -0.03548, 0.46123), (0.99392, 0.02616, 0.07293, 0.07822)),
    'RightForeArm': ((-0.22459, -0.00690, 1.10230), (0.79966, -0.48131, -0.06689, 0.35271)),
    'RightLeg': ((-0.05814, -0.15916, 0.74109), (0.98813, 0.13594, 0.02533, 0.06698)),
    'RightUpLeg': ((-0.10755, 0.16047, 0.78903), (0.79206, -0.59177, -0.10076, 0.11093)),
    'Spine1': ((0.00015, 0.18585, 1.09121), (0.98881, 0.14915, 0.00138, 0.00061)),
}


def seat_preview():
    # Set up the editable source only, after the three game exports.
    from mathutils import Matrix, Quaternion

    sc = bpy.context.scene
    rig = bpy.data.objects['ScooterStan'].parent
    rig.animation_data.action = None
    for bone in rig.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    # Parents before children. Nonphysical bones inherit the nearest joint.
    poses = sorted(rig.pose.bones, key=lambda bone: len(bone.parent_recursive))
    for bone in poses:
        name = bone.name.split(':')[-1]
        if name not in SEATED:
            continue
        pos, turn = SEATED[name]
        # Settle the contact points that bounce slightly during live play.
        rotation = Quaternion(turn).normalized()
        if name.endswith('Foot'):
            rotation = Quaternion((0, 0, 1), rotation.to_euler().z)
            pos = (pos[0], pos[1], .2965 + bone.bone.head_local.z - .014)
        if name.endswith('ForeArm'):
            rotation = Quaternion((1, 0, 0), -.163) @ rotation
        matrix = rotation.to_matrix().to_4x4() @ bone.bone.matrix_local
        matrix.translation = pos
        bone.matrix = matrix
        bpy.context.view_layer.update()
    for bone in poses:
        for path in ('location', 'rotation_quaternion', 'scale'):
            bone.keyframe_insert(data_path=path, frame=1, group=bone.name)
    rig.animation_data.action.name = 'Scooter Seat (preview)'
    sc.frame_set(1)
    look = Vector((0, -0.03, 0.82))
    view = Vector((3, -4.5, 1.35)).to_track_quat('Z', 'Y')
    for area in bpy.context.screen.areas:
        if area.type != 'VIEW_3D':
            continue
        space = area.spaces.active
        space.overlay.show_overlays = False
        space.shading.type = 'SOLID'
        space.shading.color_type = 'VERTEX'
        space.shading.show_cavity = True
        space.shading.cavity_type = 'WORLD'
        region = space.region_3d
        region.view_location = look
        region.view_distance = 3.9
        region.view_rotation = view
        region.view_perspective = 'ORTHO'
    bpy.context.view_layer.objects.active = bpy.data.objects['ScooterStan']
