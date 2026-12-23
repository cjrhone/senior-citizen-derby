"""Build Scooter Stan using Blender's mesh API, keeping the exact game bind pose.
Run with blender -b --factory-startup --python tools/build_stan.py.
"""
from pathlib import Path
from math import sin, cos, pi, atan2
import json
import runpy
import struct

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
CHARS = ROOT / 'assets/models/characters'
OUT = CHARS / 'stan/stan.glb'
SOURCE = ROOT / 'docs/concept/cast/stan.blend'
assert bpy.app.background, "Run as a background job, not in an open file"
bpy.ops.wm.read_factory_settings(use_empty=True)

# Game space in metres (+Y up, +Z forward). Extract landmarks directly
# from the skin so the procedural poses can still use Fred's joint offsets.
data = (CHARS / 'fred/fred.glb').read_bytes()
end = 20 + struct.unpack_from('<I', data, 12)[0]
gltf = json.loads(data[20:end])
binary = data[end + 8:]
skin = gltf['skins'][0]
bind_view = gltf['accessors'][skin['inverseBindMatrices']]['bufferView']
joints = {}
points = {}
for i, node in enumerate(skin['joints']):
    name = gltf['nodes'][node]['name'].split(':')[-1]
    joints[name] = i
    flat = struct.unpack_from('<16f', binary, gltf['bufferViews'][bind_view]['byteOffset'] + i * 64)
    points[name] = Matrix([flat[k:k+4] for k in range(0,16,4)]).transposed().inverted().translation

# Distinct shells with rigid weights let the ragdoll drop any segment cleanly.
verts, faces, bones, colors = [], [], [], []
UP = Vector((0, 1, 0))
FRONT = Vector((0, 0, 1))
X = Vector((1, 0, 0))
skin_tone, highlight, crease = '803f28', '9c5033', '5a251d'
gold, honey, ivory = 'f4a928', 'cb6b17', 'fff0cb'
denim, cuff, oxblood, sole = '243251', '405071', '8f3834', '401f29'
silver, white, ash, charcoal, band = 'aaa4aa', 'd1cbd0', '827f8a', '393343', '221e2c'
black = '1c1019'

def vertex(p, color, joint):
    verts.append(tuple(p))
    bones.append(joints[joint])
    colors.append(color)
    return len(verts)-1


def loft(joint, rings, color, n=12, axis=UP, tilt=0):
    """Rings from base to tip, each a center and two radii. Smooth sides."""
    axis = Vector(axis).normalized()
    u = (axis.cross(FRONT) if abs(axis.z) < .94 else X.cross(axis)).normalized()
    u = Matrix.Rotation(tilt, 3, axis) @ u
    v = axis.cross(u)
    prev = []
    for center, rx, rz in rings:
        ring = []
        for i in range(n):
            a = 2*pi*i/n
            p = Vector(center) + u*(rx*cos(a)) + v*(rz*sin(a))
            ring.append(vertex(p, color, joint))
        if prev:
            for i in range(n):
                faces.append((prev[i-1],prev[i],ring[i],ring[i-1]))
        else:
            faces.append(tuple(reversed(ring)))
        prev = ring
    faces.append(tuple(prev))


def ball(j, p, size, color, n=9, bands=5, angle=0):
    # Axis rotated in the plane of the face.
    axis = Vector((-sin(angle), cos(angle), 0))
    x,y,z = size
    rings = []
    for i in range(bands):
        a = (i/(bands-1)-.5)*2.91
        rings.append((Vector(p)+axis*(sin(a)*y),x*cos(a),z*cos(a)))
    loft(j,rings,color,n,axis)


def limb(j, a, b, profile, color, n=10):
    d = Vector(b)-Vector(a)
    loft(j,[(Vector(a)+d*t,r,r) for t,r in profile],color,n,d)


def tuft(p, q, r, color, bend=(0,0,0), n=6):
    a,b = Vector(p),Vector(q)
    mid = a.lerp(b,.52)+Vector(bend)
    loft('Head',[(a,r*.68,r*.52),(mid,r,r*.73),(b,.0015,.0015)],color,n,b-a)


# Denim, socks with rolled cuffs, two-piece leather loafers.
ball('Hips',(0,.839,.012),(.241,.151,.204),denim,16)
for sign, side in ((1,'Left'),(-1,'Right')):
    thigh, leg, foot = [side+s for s in ('UpLeg','Leg','Foot')]
    a,b,c = [points[j].copy() for j in (thigh,leg,foot)]
    limb(thigh,a,b,[(-.21,.077),(.04,.124),(.58,.118),(.84,.103)],denim,12)
    limb(thigh,a,b,[(.72,.112),(.76,.118),(.87,.113),(.88,.096)],cuff,12)
    limb(leg,b,c,[(-.22,.04),(-.12,.089),(.1,.091),(.42,.077),(.78,.052)],skin_tone)
    limb(leg,b,c,[(.41,.074),(.44,.081),(.52,.077),(.56,.067),(.93,.06),(1.1,.066)],ivory)
    toe = points[side+'ToeBase']-c
    toe.y = 0
    toe.normalize()
    base = Vector((c.x,.014,c.z))+toe*.055
    yaw = atan2(toe.x,toe.z)
    loft(foot,[(base+UP*y,x,z) for y,x,z in [(0,.09,.153),(.014,.105,.17),(.05,.106,.17)]],sole,12,UP,yaw)
    loft(foot,[(base+UP*y-toe*k,x,z) for y,x,z,k in [(.046,.104,.166,0),(.09,.1,.163,0),(.123,.09,.133,.012),(.157,.072,.082,.056)]],oxblood,12,UP,yaw)
    loft(foot,[(base+UP*y+toe*.012,x,.033) for y,x in [(.097,.103),(.132,.086),(.142,.072)]],'b0513e',8,UP,yaw)
    # Oversized short sleeves, rolled hem and clenched hand.
    arm, fore, hand = [side+s for s in ('Arm','ForeArm','Hand')]
    a,b,c = [points[j] for j in (arm,fore,hand)]
    limb(arm,a,b,[(-.38,.046),(-.21,.108),(.17,.126),(.63,.114),(.77,.10)],gold,12)
    limb(arm,a,b,[(.6,.113),(.64,.12),(.79,.116),(.805,.091)],honey,12)
    limb(arm,a,b,[(.66,.12),(.77,.118)],'ffbd48',12)
    limb(arm,a,b,[(.71,.094),(1.03,.09)],skin_tone)
    limb(fore,b,c,[(-.25,.04),(-.1,.09),(.21,.1),(.56,.086),(.98,.066)],skin_tone,12)
    d = (c-b).normalized()
    palm = c+d*.049
    ball(fore,palm,(.092,.099,.092),skin_tone)
    row = Vector((sign*.87,.49,-.12))
    for i in range(4):
        ball(fore,palm+row*((i-1.5)*.036)+d*.059+FRONT*.018,(.029,.044,.044),highlight,6,4)
    ball(fore,palm+FRONT*.071-row*.03,(.047,.059,.038),highlight,8,5,sign*.5)

# Bowling shirt. The curved stripe, placket and buttons follow the belly profile.
torso = 'Spine1'
shirt = [(.759,.243,.214,.036),(.798,.291,.25,.044),(.899,.323,.287,.052),
         (1.005,.317,.28,.05),(1.114,.28,.233,.038),(1.228,.243,.179,.016),
         (1.275,.195,.131,.012),(1.3,.108,.108,.01)]
loft(torso,[((0,y,k),x,z) for y,x,z,k in shirt],gold,22)
def shirt_point(t, a, depth=.004):
    i = min(int(t),len(shirt)-2)
    y,x,z,k = [v+(w-v)*(t-i) for v,w in zip(shirt[i],shirt[i+1])]
    return Vector(((x+depth)*sin(a),y,k+(z+depth)*cos(a)))

for left,right,color in [(-.705,-.402,ivory),(-.022,.022,honey)]:
    for i in range(7):
        a = vertex(shirt_point(i,left),color,torso)
        vertex(shirt_point(i,right),color,torso)
        vertex(shirt_point(i+1,right),color,torso)
        vertex(shirt_point(i+1,left),color,torso)
        faces.append((a,a+1,a+2,a+3))
for t in (1.17,2.24,3.24,4.19):
    ball(torso,shirt_point(t,0,.009),(.018,.018,.011),ivory,8,4)
ball(torso,(.135,1.122,.238),(.067,.06,.016),honey,8,4)
ball(torso,(.135,1.119,.245),(.064,.058,.015),gold,8,4)
ball(torso,(0,1.295,.045),(.13,.123,.127),skin_tone)
for s in (-1,1):
    ball(torso,(s*.106,1.239,.163),(.071,.111,.024),'ffc250',6,4,s*.42)

# Head. Carved cheek planes, asymmetric squint, brows and individual beard locks.
h = 'Head'
ball(h,(0,1.458,.047),(.215,.212,.197),skin_tone,16,8)
ball(h,(0,1.376,.107),(.201,.138,.162),skin_tone,14)
for s in (-1,1):
    ball(h,(s*.211,1.422,.044),(.047,.067,.033),highlight)
    ball(h,(s*.227,1.425,.068),(.021,.04,.012),crease,7,4)
    ball(h,(s*.112,1.412,.187),(.086,.062,.047),highlight)
    ball(h,(s*.081,1.463,.212),(.071,.059,.036),crease,10,5,s*.27)
    ball(h,(s*.08,1.463,.223),(.064,.048 if s>0 else .039,.037),ivory,10,6,s*.26)
    ball(h,(s*.061,1.462,.257),(.028,.031,.012),'6e341a')
    ball(h,(s*.061,1.462,.266),(.018,.023,.009),black,9,5)
    ball(h,(s*.061+.006,1.472,.275),(.006,.007,.004),'ffffff',6,4)
    ball(h,(s*.086,1.509,.241),(.098,.034,.032),silver,10,5,s*.41)
    tuft((s*.08,1.51,.251),(s*.198,1.556,.21),.027,white)
    # Silhouette-breaking flyaway side tufts.
    for i in range(3):
        tuft((s*.172,1.552-i*.052,.007),(s*(.312-i*.018),1.571-i*.067,-.065),
             .052,[white,silver,ash][i],(0,-.025,0))
    tuft((s*.167,1.511,.1),(s*.187,1.365,.136),.036,silver)
    ball(h,(s*.13,1.362,.197),(.05,.084,.034),ash,9,5,-s*.36)
    tuft((s*.15,1.396,.186),(s*.206,1.273,.184),.046,silver)
    tuft((s*.138,1.358,.2),(s*.16,1.229,.218),.055,white)
    tuft((s*.097,1.298,.201),(s*.109,1.192,.246),.05,ash)
    tuft((s*.05,1.298,.221),(s*.061,1.179,.27),.053,silver)
    ball(h,(s*.069,1.37,.261),(.079,.024,.029),silver,9,5,-s*.31)
# Grumbling scowl, lip and teeth
ball(h,(0,1.323,.254),(.117,.048,.021),black,14,6)
ball(h,(0,1.332,.265),(.092,.027,.015),ivory,12,5)
ball(h,(0,1.299,.267),(.106,.022,.022),highlight)
for s in (-1,1):
    ball(h,(s*.093,1.307,.273),(.037,.014,.01),crease,8,4,-s*.63)
ball(h,(0,1.412,.263),(.063,.051,.057),'b9613c',12,7)
for s in (-1,1):
    ball(h,(s*.035,1.391,.301),(.014,.007,.006),crease,7,4)
tuft((0,1.295,.251),(.012,1.161,.27),.057,white,(0,0,.021))
# Back fringe and charcoal driving cap
ball(h,(0,1.466,-.084),(.221,.127,.124),ash,14)
for i in range(-4,5):
    a=i*.33
    tuft((.19*sin(a),1.52,-.171*cos(a)),(.254*sin(a+.16),1.349+.008*(i%3),-.228*cos(a+.16)),
         .055,silver if i%2 else white,(0,0,-.015))
loft(h,[((0,1.532,.02),.227,.215),((0,1.586,.02),.241,.22)],band,18)
ball(h,(0,1.557,.181),(.219,.033,.129),band,16,5)
loft(h,[((0,1.55,.047),.231,.235),((-.012,1.589,.057),.264,.242),
        ((-.016,1.649,.026),.219,.196),((-.012,1.688,.011),.112,.106),
        ((-.006,1.7,.008),.035,.031)],charcoal,16)
ball(h,(0,1.7,.008),(.03,.015,.029),'544b55',8,4)

# Tessellate and smooth each shell independently. Pack one draw surface with
# per-vertex albedo. Copy the original animation and bind buffers verbatim
# rather than round-tripping Mixamo through a second bone-axis conversion.
mesh = bpy.data.meshes.new("Stan")
mesh.from_pydata(verts, [], faces)
mesh.update()
assert not mesh.validate()
mesh.calc_loop_triangles()
indices = [i for tri in mesh.loop_triangles for i in tri.vertices]
normals = [tuple(v.normal) for v in mesh.vertices]
print(f'Stan: {len(verts)} vertices, {len(indices)//3} triangles')


def linear(channel):
    s = channel / 255
    return ((s+.055)/1.055)**2.4 if s > .04045 else s/12.92


assert bind_view == 7 and gltf['images'][0]['bufferView'] == 6
prim = gltf['meshes'][0]['primitives'][0]
assert prim['attributes'].pop('TEXCOORD_0') == 2
prim['attributes']['COLOR_0'] = 2
gltf['nodes'][28]['name'] = gltf['meshes'][0]['name'] = "ScooterStan"
for key in ('textures','images','samplers'):
    gltf.pop(key)
gltf['materials'] = [dict(name="Stan", pbrMetallicRoughness=dict(metallicFactor=0,roughnessFactor=.83))]
views = gltf['bufferViews']
out = bytearray()


def pack(slot, fmt, values):
    acc = gltf['accessors'][slot]
    assert acc['bufferView'] == slot
    acc['count'] = len(values)
    buf = b''.join(struct.pack('<'+fmt,*row) for row in values)
    views[slot].update(byteLength=len(buf), byteOffset=len(out))
    out.extend(buf)
    out.extend(bytes(-len(out)%4))


pack(0,'3f',verts)
gltf['accessors'][0].update(min=list(map(min,zip(*verts))),max=list(map(max,zip(*verts))))
pack(1,'3f',normals)
pack(2,'3f',[tuple(map(linear,bytes.fromhex(c))) for c in colors])
gltf['accessors'][2]['type']='VEC3'
pack(3,'4B',[(j,0,0,0) for j in bones])
pack(4,'4f',[(1.,0.,0.,0.)]*len(verts))
pack(5,'H',[(i,) for i in indices])
start = views[bind_view]['byteOffset']
views.pop(6)
for a in gltf['accessors'][6:]:
    a['bufferView'] -= 1
for v in views[6:]:
    v['byteOffset'] += len(out)-start
out.extend(binary[start:])
gltf['buffers'][0]['byteLength'] = len(out)
meta = json.dumps(gltf,separators=(',',':')).encode()
meta += b' '*(-len(meta)%4)
OUT.parent.mkdir(exist_ok=True)
OUT.write_bytes(struct.pack('<4sIII4s', b'glTF',2,28+len(meta)+len(out),len(meta),b'JSON')
                +meta+struct.pack('<I4s',len(out),b'BIN\0')+out)
bpy.data.meshes.remove(mesh)
bpy.ops.import_scene.gltf(filepath=str(OUT))
runpy.run_path(str(ROOT / 'tools' / 'stan_scooter.py'))['write_scooter'](OUT.parent)
bpy.context.preferences.filepaths.save_version = 0
SOURCE.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE),compress=True)
