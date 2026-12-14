import math
mats = {"Mat_ground":(0.33,0.58,0.24),"Mat_road":(0.58,0.45,0.3),"Mat_wall":(0.95,0.95,0.92),"Mat_ramp":(0.2,0.45,0.85),"Mat_island":(0.38,0.64,0.28),"Mat_bump":(0.95,0.55,0.15)}
subs = []
for k,(r,g,b) in mats.items():
    subs.append(f'[sub_resource type="StandardMaterial3D" id="{k}"]\nalbedo_color = Color({r}, {g}, {b}, 1)\nroughness = 0.9\n')
subs.append('[sub_resource type="ProceduralSkyMaterial" id="SkyMat"]\nsky_top_color = Color(0.35, 0.55, 0.85, 1)\nsky_horizon_color = Color(0.75, 0.82, 0.9, 1)\nground_bottom_color = Color(0.3, 0.3, 0.3, 1)\nground_horizon_color = Color(0.75, 0.82, 0.9, 1)\n')
subs.append('[sub_resource type="Sky" id="Sky"]\nsky_material = SubResource("SkyMat")\n')
subs.append('[sub_resource type="Environment" id="Env"]\nbackground_mode = 2\nsky = SubResource("Sky")\nambient_light_source = 3\ntonemap_mode = 2\nssao_enabled = true\nglow_enabled = true\n')

# Racing line: centre of the ring, rounded corners, counter-clockwise from the start line (heading +X).
pts = []
def arc(cx, cz, r, a0, a1, n=6):
    for i in range(n+1):
        a = math.radians(a0 + (a1-a0)*i/n)
        pts.append((cx + r*math.cos(a), cz + r*math.sin(a)))
pts.append((0,-25))
arc(35,-15,10,-90,0)    # SE corner -> heading +Z
arc(35,15,10,0,90)      # NE corner -> heading -X
arc(-35,15,10,90,180)   # NW corner -> heading -Z
arc(-35,-15,10,180,270) # SW corner -> heading +X
pv = []
for x,z in pts:
    pv += ["0","0","0","0","0","0",f"{x:.3f}","0.3",f"{z:.3f}"]
pv += ["0","0","0","0","0","0","0","0.3","-25"]  # close loop
subs.append('[sub_resource type="Curve3D" id="RacingCurve"]\n_data = {\n"points": PackedVector3Array(%s),\n"tilts": PackedFloat32Array(%s)\n}\npoint_count = %d\n' % (", ".join(pv), ", ".join(["0"]*(len(pts)+1)), len(pts)+1))

# Godot's Transform3D(...) in .tscn is row-major: (r0c0, r0c1, r0c2, r1c0, ...). We define column bases and transpose.
def T(cols=((1,0,0),(0,1,0),(0,0,1)), pos=(0,0,0)):
    X,Y,Z = cols
    rows = (X[0],Y[0],Z[0], X[1],Y[1],Z[1], X[2],Y[2],Z[2])
    return "Transform3D(%s)" % ", ".join(str(round(v,6)) for v in (*rows,*pos))
def yaw(deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    return ((c,0,-s),(0,1,0),(s,0,c))  # rotation about +Y; forward (+Z) -> (sin, 0, cos)
def ramp(heading_deg, pitch_deg=15):
    p = math.radians(pitch_deg)
    X,Y,Z = (1,0,0),(0,math.cos(p),-math.sin(p)),(0,math.sin(p),math.cos(p))
    R = yaw(heading_deg)
    def rot(v): return tuple(sum(R[k][i]*v[k] for k in range(3)) for i in range(3))
    return (rot(X),rot(Y),rot(Z))
nodes = []
def box(name, parent, size, pos, mat, cols=((1,0,0),(0,1,0),(0,0,1))):
    nodes.append(f'[node name="{name}" type="CSGBox3D" parent="{parent}"]\ntransform = {T(cols,pos)}\nuse_collision = true\nsize = Vector3{size}\nmaterial = SubResource("{mat}")\n')
def bump(name, pos):
    # Low rounded speed bump: a cylinder lying across the road, mostly buried.
    nodes.append(f'[node name="{name}" type="CSGCylinder3D" parent="Geometry"]\ntransform = {T(((1,0,0),(0,0,1),(0,-1,0)), pos)}\nuse_collision = true\nradius = 1.0\nheight = 20.0\nsides = 32\nmaterial = SubResource("Mat_bump")\n')

nodes.append('[node name="DogPark" type="Node3D"]\n')
nodes.append('[node name="WorldEnvironment" type="WorldEnvironment" parent="."]\nenvironment = SubResource("Env")\n')
sun = ((0.866025,0.25,0.433013),(0,0.866025,-0.5),(-0.5,0.433013,0.75))
nodes.append(f'[node name="Sun" type="DirectionalLight3D" parent="."]\ntransform = {T(sun,(0,30,0))}\nshadow_enabled = true\ndirectional_shadow_max_distance = 120.0\n')
nodes.append('[node name="Geometry" type="Node3D" parent="."]\n')
box("Ground","Geometry",(300,1,300),(0,-0.5,0),"Mat_ground")
box("RoadSouth","Geometry",(112,0.02,20),(0,0.01,-25),"Mat_road")
box("RoadNorth","Geometry",(112,0.02,20),(0,0.01,25),"Mat_road")
box("RoadEast","Geometry",(20,0.02,72),(45,0.01,0),"Mat_road")
box("RoadWest","Geometry",(20,0.02,72),(-45,0.01,0),"Mat_road")
box("Island","Geometry",(70,1.5,30),(0,0.75,0),"Mat_island")
# White picket fence all round (the rails; posts and pickets come from the decor script).
box("FenceNorth","Geometry",(113,1.0,0.2),(0,0.5,36),"Mat_wall")
box("FenceSouth","Geometry",(113,1.0,0.2),(0,0.5,-36),"Mat_wall")
box("FenceEast","Geometry",(0.2,1.0,72),(56,0.5,0),"Mat_wall")
box("FenceWest","Geometry",(0.2,1.0,72),(-56,0.5,0),"Mat_wall")
box("RampEast","Geometry",(8,0.5,10),(45,1.0,-5),"Mat_ramp",ramp(0))
box("RampWest","Geometry",(8,0.5,10),(-45,1.0,5),"Mat_ramp",ramp(180))
bump("SpeedBump1",(20,-0.94,-25))
bump("SpeedBump2",(26,-0.94,-25))

nodes.append('[node name="Decor" type="Node3D" parent="."]\nscript = ExtResource("decor")\n')
nodes.append('[node name="Props" type="Node3D" parent="."]\n')
# Giant rubber balls to knock about on the north straight.
i=0
for x in (-12,-6,0,6,12):
    for z in (22,28):
        i+=1
        nodes.append(f'[node name="Ball{i}" parent="Props" instance=ExtResource("ball")]\ntransform = {T(pos=(x+(i%2)*1.5,0.6,z))}\n')

nodes.append('[node name="ItemBoxes" type="Node3D" parent="."]\n')
# Rows of pill organisers across the road: drive through for a random item.
rows = [(0,(45,0,-20)),(-90,(18,0,25)),(180,(-45,0,20)),(90,(-26,0,-25))]
k=0
for heading,(cx,cy,cz) in rows:
    R = yaw(heading)
    side = R[0]  # local X in world
    for off in (-4.0,-2.0,0.0,2.0,4.0):
        k+=1
        pos=(cx+side[0]*off, 0.0, cz+side[2]*off)
        nodes.append(f'[node name="PillBox{k}" parent="ItemBoxes" instance=ExtResource("pillbox")]\ntransform = {T(R,pos)}\n')

nodes.append(f'[node name="Dog" parent="." instance=ExtResource("dog")]\ntransform = {T(pos=(40,0.05,27))}\n')
# Second dog on the far (NW) corner: a black-and-white mutt.
nodes.append(f'[node name="Dog2" parent="." instance=ExtResource("dog")]\ntransform = {T(pos=(-40,0.05,27))}\ndog_name = "Biscuit"\nfur_color = Color(0.12, 0.12, 0.13, 1)\npatch_color = Color(0.95, 0.95, 0.95, 1)\n')

nodes.append('[node name="Hazards" type="Node3D" parent="."]\n')
# Floor saws, a few metres off the racing line: dodge them or lose a limb.
for i,(heading,pos) in enumerate([(90,(12,0,-29)),(90,(-16,0,-21)),(0,(49,0,14)),(-90,(24,0,29)),(180,(-41,0,-12))]):
    nodes.append(f'[node name="Saw{i+1}" parent="Hazards" instance=ExtResource("saw")]\ntransform = {T(yaw(heading),pos)}\n')

# Stair lift boosters along the island wall: one over the speed bumps on the
# south straight, one past the ball pit on the north straight.
nodes.append('[node name="StairLifts" type="Node3D" parent="."]\n')
for i,(heading,pos,length) in enumerate([(90,(8,0,-16.7),24.0),(-90,(14,0,16.7),26.0)]):
    nodes.append(f'[node name="StairLift{i+1}" parent="StairLifts" instance=ExtResource("stairlift")]\ntransform = {T(yaw(heading),pos)}\nlength = {length}\nwall_side = -1.0\n')

nodes.append('[node name="Checkpoints" type="Node3D" parent="."]\n')
for idx,heading,p in [(0,90,(0,0,-25)),(1,0,(45,0,10)),(2,-90,(0,0,25)),(3,180,(-45,0,-10))]:
    nodes.append(f'[node name="Checkpoint{idx}" parent="Checkpoints" instance=ExtResource("checkpoint")]\ntransform = {T(yaw(heading),p)}\nindex = {idx}\n')
nodes.append('[node name="RacingLine" type="Path3D" parent="."]\ncurve = SubResource("RacingCurve")\n')

ext = ['[ext_resource type="PackedScene" path="res://scenes/props/saw.tscn" id="saw"]','[ext_resource type="PackedScene" path="res://scenes/props/ball.tscn" id="ball"]','[ext_resource type="PackedScene" path="res://scenes/props/pill_box.tscn" id="pillbox"]','[ext_resource type="PackedScene" path="res://scenes/hazards/dog.tscn" id="dog"]','[ext_resource type="Script" path="res://scripts/tracks/dog_park_decor.gd" id="decor"]','[ext_resource type="PackedScene" path="res://scenes/race/checkpoint.tscn" id="checkpoint"]','[ext_resource type="PackedScene" path="res://scenes/props/stair_lift.tscn" id="stairlift"]']
out = f'[gd_scene load_steps={len(ext)+len(subs)+1} format=3]\n\n' + "\n".join(ext) + "\n\n" + "\n".join(subs) + "\n" + "\n".join(nodes)
open("scenes/tracks/dog_park.tscn","w").write(out)
