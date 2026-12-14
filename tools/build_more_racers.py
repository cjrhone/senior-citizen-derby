#!/usr/bin/env python3
"""Writes scenes/vehicles/crutches.tscn, elliptical.tscn, mower.tscn and
bicycle.tscn (the second batch of new racers; see build_new_racers.py for
the walker, golf cart and Segway).

Shared DerbyVehicle physics, primitive meshes for looks, and a script per ride:
  crutches.tscn    scripts/vehicles/crutches.gd    vaulting gait + crutch whack
  elliptical.tscn  scripts/vehicles/elliptical.gd  working pedals/handles, kicks
  mower.tscn       scripts/vehicles/mower.gd       spinning blade bites legs
  bicycle.tscn     scripts/vehicles/bicycle.gd     leans, pedals, over-the-bars
Transform3D in .tscn is row-major.

  python3 tools/build_more_racers.py
"""
import math
import os
import sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else "."


def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return [[1, 0, 0], [0, c, -s], [0, s, c]]


def rot_z(a):
    c, s = math.cos(a), math.sin(a)
    return [[c, -s, 0], [s, c, 0], [0, 0, 1]]


def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


AXIS_X = rot_z(-math.pi / 2)  # cylinder (Y) lying along X
AXIS_Z = rot_x(math.pi / 2)   # cylinder (Y) lying along Z
IDENT = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]


def xf(pos=(0, 0, 0), m=IDENT, scale=(1, 1, 1)):
    sx, sy, sz = scale
    r = [[m[i][0] * sx, m[i][1] * sy, m[i][2] * sz] for i in range(3)]
    vals = [r[0][0], r[0][1], r[0][2], r[1][0], r[1][1], r[1][2], r[2][0], r[2][1], r[2][2], *pos]
    return "Transform3D(" + ", ".join(f"{v:.6g}" for v in vals) + ")"


def tube_between(a, b):
    """Transform for a 1 m tall cylinder stretched from a to b."""
    d = [b[i] - a[i] for i in range(3)]
    length = math.sqrt(sum(v * v for v in d))
    y = [v / length for v in d]
    ref = (1, 0, 0) if abs(y[0]) < 0.9 else (0, 0, 1)
    x = [ref[1] * y[2] - ref[2] * y[1], ref[2] * y[0] - ref[0] * y[2], ref[0] * y[1] - ref[1] * y[0]]
    n = math.sqrt(sum(v * v for v in x))
    x = [v / n for v in x]
    z = [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]]
    m = [[x[0], y[0] * length, z[0]], [x[1], y[1] * length, z[1]], [x[2], y[2] * length, z[2]]]
    mid = tuple((a[i] + b[i]) / 2 for i in range(3))
    vals = [m[0][0], m[0][1], m[0][2], m[1][0], m[1][1], m[1][2], m[2][0], m[2][1], m[2][2], *mid]
    return "Transform3D(" + ", ".join(f"{v:.6g}" for v in vals) + ")"


WHEEL = """[node name="{name}" type="VehicleWheel3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, {y}, {z})
use_as_traction = true
{steer}wheel_roll_influence = 0.05
wheel_radius = {r}
wheel_rest_length = 0.04
wheel_friction_slip = {slip}
suspension_travel = 0.06
suspension_stiffness = 85.0
suspension_max_force = 6000.0
damping_compression = 1.6
damping_relaxation = 1.8
"""


class Scene:
    def __init__(self, root_name, script):
        self.root_name, self.script = root_name, script
        self.subs, self.nodes, self.ext = [], [], []

    def mat(self, mid, color, extra=""):
        self.subs.append(f'[sub_resource type="StandardMaterial3D" id="{mid}"]\nalbedo_color = Color({color})\n{extra}')

    def res(self, rid, typ, *props):
        self.subs.append(f'[sub_resource type="{typ}" id="{rid}"]\n' + "\n".join(props) + "\n")

    def node(self, text):
        self.nodes.append(text)

    def mesh(self, name, mesh, mat, t, parent="Visuals"):
        self.node(f'[node name="{name}" type="MeshInstance3D" parent="{parent}"]\ntransform = {t}\nmesh = SubResource("{mesh}")\nsurface_material_override/0 = SubResource("{mat}")\n')

    def group(self, name, t, parent="Visuals"):
        self.node(f'[node name="{name}" type="Node3D" parent="{parent}"]\ntransform = {t}\n')

    def shape(self, name, sid, t):
        self.node(f'[node name="{name}" type="CollisionShape3D" parent="."]\ntransform = {t}\nshape = SubResource("{sid}")\n')

    def write(self, fname, props, body_nodes):
        self.subs.append('[sub_resource type="PhysicsMaterial" id="PM"]\nfriction = 0.15\nbounce = 0.15\n')
        out = [f'[gd_scene load_steps={len(self.subs) + 2} format=3]\n',
               f'[ext_resource type="Script" path="{self.script}" id="1"]\n']
        out += self.ext
        out += self.subs
        out.append(f'[node name="{self.root_name}" type="VehicleBody3D"]\ncollision_layer = 2\ncollision_mask = 15\nmass = 70.0\n'
                   f'physics_material_override = SubResource("PM")\ncenter_of_mass_mode = 1\ncenter_of_mass = Vector3(0, 0.08, 0)\n'
                   f'script = ExtResource("1")\ncan_hop = false\n{props}\n')
        out += body_nodes
        out.append('[node name="Visuals" type="Node3D" parent="."]\n')
        out += self.nodes
        with open(os.path.join(ROOT, "scenes/vehicles", fname), "w") as f:
            f.write("\n".join(out))


def wheels(xs, zf, zr, y, r, hidden=False):
    out = []
    for name, x, z, steer, slip in [("WheelFL", xs, zf, True, 1.6), ("WheelFR", -xs, zf, True, 1.6),
                                    ("WheelRL", xs, zr, False, 2.6), ("WheelRR", -xs, zr, False, 2.6)]:
        out.append(WHEEL.format(name=name, x=x, y=y, z=z, r=r, slip=slip, steer="use_as_steering = true\n" if steer else ""))
    return out


def anchor(name, pos):
    return f'[node name="{name}" type="Marker3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {pos[0]}, {pos[1]}, {pos[2]})\n'


CHROME = "metallic = 1.0\nroughness = 0.3"

def torus_wheel(s, name, mesh, mat, parent):
    s.mesh(name, mesh, mat, xf((0, 0, 0), AXIS_X), parent)


# ----------------------------------------------------------------- crutches
# Clyde stands between them; each crutch's origin is its hand grip, so it
# pivots in his hand (crutches.gd). Rolls on hidden wheels.
s = Scene("Crutches", "res://scripts/vehicles/crutches.gd")
s.mat("alu", "0.72, 0.74, 0.78, 1", CHROME)
s.mat("pad", "0.2, 0.2, 0.22, 1", "roughness = 0.95")
s.mat("foot", "0.12, 0.12, 0.12, 1", "roughness = 0.95")
s.res("tube", "CylinderMesh", "top_radius = 0.014", "bottom_radius = 0.014", "height = 1.0", "radial_segments = 8")
s.res("pad_mesh", "CapsuleMesh", "radius = 0.035", "height = 0.2", "radial_segments = 10", "rings = 4")
s.res("grip_mesh", "CylinderMesh", "top_radius = 0.022", "bottom_radius = 0.022", "height = 0.12", "radial_segments = 8")
s.res("foot_mesh", "CylinderMesh", "top_radius = 0.022", "bottom_radius = 0.03", "height = 0.06", "radial_segments = 10")
s.res("Shape_body", "BoxShape3D", "size = Vector3(0.7, 0.5, 0.4)")
for side, x in (("L", 0.3), ("R", -0.3)):
    g = f"Visuals/Crutch{side}"
    s.group(f"Crutch{side}", xf((x, 0.95, 0.22)))
    top, tip = (0.0, 0.3, -0.06), (0.03 if x > 0 else -0.03, -0.9, 0.08)
    for k, dx in (("A", 0.022), ("B", -0.022)):
        s.mesh(f"Rail{k}", "tube", "alu", tube_between((top[0], top[1], top[2] + dx), (0, -0.25, 0.02 + dx * 0.3)), g)
    s.mesh("Shaft", "tube", "alu", tube_between((0, -0.25, 0.02), tip), g)
    s.mesh("Pad", "pad_mesh", "pad", xf(top, AXIS_Z), g)
    s.mesh("Grip", "grip_mesh", "pad", xf((0, 0, 0), AXIS_Z), g)
    s.mesh("Foot", "foot_mesh", "foot", xf(tip), g)
s.write("crutches.tscn",
        "step_rate = 1.1\nstep_kick = 1.8\nbetween_steps = 0.06\npush_drag = 0.9\nslam_range = 1.9\nslam_arc = 120.0\nslam_time = 0.5\nslam_damage_mult = 1.25\n"
        "nitro_flame_points = PackedVector3Array(0.2, 0.9, -0.2, -0.2, 0.9, -0.2)\nnitro_flame_scale = 0.6",
        [f'[node name="BodyShape" type="CollisionShape3D" parent="."]\ntransform = {xf((0, 0.35, 0.12))}\nshape = SubResource("Shape_body")\n',
         anchor("DriverAnchor", (0, 0.01, -0.05))] + wheels(0.3, 0.25, -0.2, 0.1, 0.06))

# --------------------------------------------------------------- elliptical
# A cross-trainer on casters: rails, flywheel up front, foot pedals and
# swinging handles animated by elliptical.gd. Elaine stands on the pedals.
s = Scene("Elliptical", "res://scripts/vehicles/elliptical.gd")
s.mat("frame", "0.2, 0.2, 0.23, 1", "metallic = 0.5\nroughness = 0.4")
s.mat("shell", "0.85, 0.86, 0.88, 1", "roughness = 0.35")
s.mat("accent", "0.95, 0.35, 0.6, 1", "roughness = 0.5")
s.mat("rubber", "0.08, 0.08, 0.08, 1", "roughness = 0.95")
s.mat("screen", "0.3, 0.9, 0.6, 1", "emission_enabled = true\nemission = Color(0.3, 0.95, 0.6, 1)\nemission_energy_multiplier = 1.2")
s.res("rail", "BoxMesh", "size = Vector3(0.12, 0.08, 1.25)")
s.res("foot_bar", "BoxMesh", "size = Vector3(0.62, 0.06, 0.08)")
s.res("tube", "CylinderMesh", "top_radius = 0.022", "bottom_radius = 0.022", "height = 1.0", "radial_segments = 8")
s.res("housing", "CylinderMesh", "top_radius = 0.24", "bottom_radius = 0.24", "height = 0.16", "radial_segments = 20")
s.res("spoke", "BoxMesh", "size = Vector3(0.17, 0.4, 0.04)")
s.res("console", "BoxMesh", "size = Vector3(0.3, 0.18, 0.06)")
s.res("lcd", "BoxMesh", "size = Vector3(0.2, 0.08, 0.01)")
s.res("pad_mesh", "BoxMesh", "size = Vector3(0.13, 0.035, 0.34)")
s.res("grip_mesh", "CylinderMesh", "top_radius = 0.026", "bottom_radius = 0.026", "height = 0.16", "radial_segments = 8")
s.res("Shape_base", "BoxShape3D", "size = Vector3(0.62, 0.3, 1.3)")
s.res("Shape_column", "BoxShape3D", "size = Vector3(0.36, 0.9, 0.18)")
s.mesh("Rail", "rail", "frame", xf((0, 0.1, 0.05)))
s.mesh("FootBarF", "foot_bar", "frame", xf((0, 0.08, 0.62)))
s.mesh("FootBarB", "foot_bar", "frame", xf((0, 0.08, -0.55)))
s.mesh("Housing", "housing", "shell", xf((0, 0.32, 0.6), AXIS_X))
s.group("Flywheel", xf((0, 0.32, 0.6)))
s.mesh("Spoke", "spoke", "accent", xf((0.0, 0, 0)), "Visuals/Flywheel")
s.mesh("Column", "tube", "frame", tube_between((0, 0.45, 0.6), (0, 1.2, 0.5)))
s.mesh("Console", "console", "shell", xf((0, 1.25, 0.48), rot_x(-0.5)))
s.mesh("Lcd", "lcd", "screen", xf((0, 1.26, 0.445), rot_x(-0.5)))
for side, x in (("L", 0.12), ("R", -0.12)):
    s.group(f"Pedal{side}", xf((x, 0.27, -0.02)))
    s.mesh("Pad", "pad_mesh", "rubber", xf((0, 0, 0)), f"Visuals/Pedal{side}")
    s.mesh("Arm", "tube", "frame", tube_between((0, -0.01, 0.15), (-x * 0.6, 0.05, 0.55)), f"Visuals/Pedal{side}")
    s.group(f"Handle{side}", xf((x * 1.9, 0.4, 0.5)))
    s.mesh("Pole", "tube", "frame", tube_between((0, 0, 0), (x * 0.3, 0.9, -0.12)), f"Visuals/Handle{side}")
    s.mesh("Grip", "grip_mesh", "accent", xf((x * 0.3, 0.98, -0.13)), f"Visuals/Handle{side}")
s.write("elliptical.tscn",
        "nitro_flame_points = PackedVector3Array(0.15, 0.2, -0.62, -0.15, 0.2, -0.62)\nnitro_flame_scale = 0.8",
        [f'[node name="BaseShape" type="CollisionShape3D" parent="."]\ntransform = {xf((0, 0.2, 0.05))}\nshape = SubResource("Shape_base")\n',
         f'[node name="ColumnShape" type="CollisionShape3D" parent="."]\ntransform = {xf((0, 0.8, 0.55))}\nshape = SubResource("Shape_column")\n',
         anchor("DriverAnchor", (0, 0.26, -0.08))] + wheels(0.28, 0.5, -0.45, 0.12, 0.08))

# -------------------------------------------------------------------- mower
# Ride-on mower: Merle sits over the back wheels, the blade spins under the
# deck (mower.gd). Wheel meshes are Visuals/Wheel* groups that mower.gd spins.
s = Scene("Mower", "res://scripts/vehicles/mower.gd")
s.mat("paint", "0.2, 0.55, 0.2, 1", "roughness = 0.4")
s.mat("yellow", "0.95, 0.8, 0.15, 1", "roughness = 0.5")
s.mat("seat", "0.12, 0.12, 0.12, 1", "roughness = 0.7")
s.mat("tyre", "0.07, 0.07, 0.07, 1", "roughness = 0.95")
s.mat("hub", "0.95, 0.8, 0.15, 1", "roughness = 0.5")
s.mat("steel", "0.7, 0.72, 0.75, 1", CHROME)
s.mat("lamp", "1, 0.95, 0.7, 1", "emission_enabled = true\nemission = Color(1, 0.9, 0.6, 1)\nemission_energy_multiplier = 1.5")
s.res("hood", "BoxMesh", "size = Vector3(0.6, 0.32, 0.62)")
s.res("chassis", "BoxMesh", "size = Vector3(0.62, 0.14, 1.4)")
s.res("deck", "BoxMesh", "size = Vector3(1.0, 0.1, 0.72)")
s.res("seat_pan", "BoxMesh", "size = Vector3(0.46, 0.08, 0.4)")
s.res("seat_back", "BoxMesh", "size = Vector3(0.46, 0.3, 0.07)")
s.res("fender", "BoxMesh", "size = Vector3(0.2, 0.06, 0.5)")
s.res("chute", "BoxMesh", "size = Vector3(0.22, 0.12, 0.3)")
s.res("tube", "CylinderMesh", "top_radius = 0.02", "bottom_radius = 0.02", "height = 1.0", "radial_segments = 8")
s.res("steer", "TorusMesh", "inner_radius = 0.1", "outer_radius = 0.13", "rings = 16", "ring_segments = 6")
s.res("rear_wheel", "CylinderMesh", "top_radius = 0.25", "bottom_radius = 0.25", "height = 0.18", "radial_segments = 16")
s.res("front_wheel", "CylinderMesh", "top_radius = 0.14", "bottom_radius = 0.14", "height = 0.1", "radial_segments = 14")
s.res("hub_mesh", "BoxMesh", "size = Vector3(0.19, 0.14, 0.14)")
s.res("blade", "BoxMesh", "size = Vector3(0.9, 0.012, 0.09)")
s.res("lamp_disc", "CylinderMesh", "top_radius = 0.045", "bottom_radius = 0.045", "height = 0.02", "radial_segments = 12")
s.res("Shape_body", "BoxShape3D", "size = Vector3(1.0, 0.5, 1.45)")
s.mesh("Chassis", "chassis", "paint", xf((0, 0.27, 0.0)))
s.mesh("Hood", "hood", "paint", xf((0, 0.48, 0.42)))
s.mesh("HoodStripe", "hood", "yellow", xf((0, 0.48, 0.42), IDENT, (1.01, 0.2, 1.01)))
s.mesh("Deck", "deck", "paint", xf((0, 0.18, 0.08)))
s.mesh("Chute", "chute", "yellow", xf((-0.58, 0.18, 0.05), rot_z(0.3)))
s.mesh("SeatPan", "seat_pan", "seat", xf((0, 0.6, -0.3)))
s.mesh("SeatBack", "seat_back", "seat", xf((0, 0.78, -0.5), rot_x(-0.15)))
s.mesh("SeatPost", "tube", "steel", tube_between((0, 0.34, -0.3), (0, 0.56, -0.3)))
for side, x in (("L", 0.4), ("R", -0.4)):
    s.mesh(f"Fender{side}", "fender", "paint", xf((x, 0.58, -0.38)))
    s.mesh(f"Lamp{side}", "lamp_disc", "lamp", xf((x * 0.45, 0.5, 0.735), AXIS_Z))
    for end, z, mesh, y in (("B", -0.38, "rear_wheel", 0.25), ("F", 0.5, "front_wheel", 0.14)):
        s.group(f"Wheel{side}{end}", xf((x * (1.05 if end == "B" else 0.85), y, z)))
        s.mesh("Tyre", mesh, "tyre", xf((0, 0, 0), AXIS_X), f"Visuals/Wheel{side}{end}")
        s.mesh("Hub", "hub_mesh", "hub", xf((0, 0, 0), IDENT, (1.0, 0.6 if end == "F" else 1.0, 0.6 if end == "F" else 1.0)), f"Visuals/Wheel{side}{end}")
s.mesh("Column", "tube", "steel", tube_between((0, 0.6, 0.25), (0, 0.92, 0.05)))
s.mesh("SteeringWheel", "steer", "seat", xf((0, 0.93, 0.04), rot_x(-0.9)))
s.group("Blade", xf((0, 0.11, 0.08)))
s.mesh("BladeA", "blade", "steel", xf((0, 0, 0)), "Visuals/Blade")
s.mesh("BladeB", "blade", "steel", xf((0, 0, 0), [[0, 0, 1], [0, 1, 0], [-1, 0, 0]]), "Visuals/Blade")
s.write("mower.tscn",
        "nitro_flame_points = PackedVector3Array(0.2, 0.3, -0.72, -0.2, 0.3, -0.72)",
        [f'[node name="BodyShape" type="CollisionShape3D" parent="."]\ntransform = {xf((0, 0.42, 0.05))}\nshape = SubResource("Shape_body")\n',
         anchor("DriverAnchor", (0, -0.2, -0.3))] + wheels(0.4, 0.5, -0.38, 0.2, 0.14))

# ------------------------------------------------------------------ bicycle
# Everything you see is under Visuals/Bike, which leans as one (bicycle.gd)
# about the ground. Rolls on four small hidden wheels set close together.
s = Scene("Bicycle", "res://scripts/vehicles/bicycle.gd")
s.mat("frame", "0.85, 0.12, 0.15, 1", "metallic = 0.6\nroughness = 0.35")
s.mat("tyre", "0.06, 0.06, 0.06, 1", "roughness = 0.9")
s.mat("chrome", "0.78, 0.8, 0.84, 1", CHROME)
s.mat("saddle", "0.1, 0.1, 0.1, 1", "roughness = 0.7")
s.mat("basket", "0.62, 0.45, 0.25, 1", "roughness = 0.95")
s.res("tyre_mesh", "TorusMesh", "inner_radius = 0.29", "outer_radius = 0.33", "rings = 24", "ring_segments = 6")
s.res("tube", "CylinderMesh", "top_radius = 0.018", "bottom_radius = 0.018", "height = 1.0", "radial_segments = 8")
s.res("spoke", "CylinderMesh", "top_radius = 0.004", "bottom_radius = 0.004", "height = 0.58", "radial_segments = 4")
s.res("saddle_mesh", "BoxMesh", "size = Vector3(0.14, 0.05, 0.26)")
s.res("crank_arm", "BoxMesh", "size = Vector3(0.02, 0.36, 0.03)")
s.res("chainring", "CylinderMesh", "top_radius = 0.09", "bottom_radius = 0.09", "height = 0.012", "radial_segments = 16")
s.res("pedal", "BoxMesh", "size = Vector3(0.09, 0.02, 0.1)")
s.res("grip_mesh", "CylinderMesh", "top_radius = 0.02", "bottom_radius = 0.02", "height = 0.1", "radial_segments = 8")
s.res("basket_mesh", "BoxMesh", "size = Vector3(0.3, 0.18, 0.22)")
s.res("Shape_body", "BoxShape3D", "size = Vector3(0.3, 0.55, 1.3)")
B = "Visuals/Bike"
s.group("Bike", xf((0, 0, 0)))
CRANK, SEAT, HEAD_T, HEAD_B, REAR = (0, 0.33, -0.05), (0, 0.88, -0.22), (0, 0.9, 0.38), (0, 0.66, 0.44), (0, 0.33, -0.5)
s.mesh("SeatTube", "tube", "frame", tube_between(CRANK, SEAT), B)
s.mesh("TopTube", "tube", "frame", tube_between((0, 0.86, -0.2), HEAD_T), B)
s.mesh("DownTube", "tube", "frame", tube_between(CRANK, HEAD_B), B)
s.mesh("HeadTube", "tube", "frame", tube_between(HEAD_B, HEAD_T), B)
for side, x in (("L", 0.05), ("R", -0.05)):
    s.mesh(f"ChainStay{side}", "tube", "frame", tube_between((x * 0.5, 0.33, -0.05), (x, 0.33, -0.5)), B)
    s.mesh(f"SeatStay{side}", "tube", "frame", tube_between((x * 0.5, 0.84, -0.2), (x, 0.33, -0.5)), B)
s.mesh("Saddle", "saddle_mesh", "saddle", xf((0, 0.92, -0.24)), B)
s.group("WheelR", xf(REAR), B)
torus_wheel(s, "Tyre", "tyre_mesh", "tyre", B + "/WheelR")
for i in range(4):
    a = i * math.pi / 4
    s.mesh(f"Spoke{i}", "spoke", "chrome", xf((0, 0, 0), rot_x(a)), B + "/WheelR")
# Fork pivots on the head tube; the front wheel hangs off it.
s.group("Fork", xf((0, 0.33, 0.5)), B)
F = B + "/Fork"
s.group("WheelF", xf((0, 0, 0)), F)
torus_wheel(s, "Tyre", "tyre_mesh", "tyre", F + "/WheelF")
for i in range(4):
    a = i * math.pi / 4
    s.mesh(f"Spoke{i}", "spoke", "chrome", xf((0, 0, 0), rot_x(a)), F + "/WheelF")
for side, x in (("L", 0.04), ("R", -0.04)):
    s.mesh(f"Blade{side}", "tube", "chrome", tube_between((x, 0, 0), (0, 0.34, -0.06)), F)
s.mesh("Stem", "tube", "chrome", tube_between((0, 0.34, -0.06), (0, 0.72, -0.14)), F)
s.mesh("Bar", "tube", "chrome", xf((0, 0.72, -0.14), AXIS_X, (1, 0.52, 1)), F)
for side, x in (("L", 0.24), ("R", -0.24)):
    s.mesh(f"Grip{side}", "grip_mesh", "saddle", xf((x, 0.72, -0.14), AXIS_X), F)
s.mesh("Basket", "basket_mesh", "basket", xf((0, 0.55, 0.05)), F)
s.group("Crank", xf(CRANK), B)
s.mesh("Ring", "chainring", "chrome", xf((0.04, 0, 0), AXIS_X), B + "/Crank")
s.mesh("Arm", "crank_arm", "chrome", xf((0.0, 0, 0)), B + "/Crank")
s.group("PedalL", xf((0.11, 0.17, 0)), B + "/Crank")
s.mesh("Pad", "pedal", "saddle", xf((0, 0, 0)), B + "/Crank/PedalL")
s.group("PedalR", xf((-0.11, -0.17, 0)), B + "/Crank")
s.mesh("Pad", "pedal", "saddle", xf((0, 0, 0)), B + "/Crank/PedalR")
s.write("bicycle.tscn",
        "nitro_flame_points = PackedVector3Array(0.06, 0.4, -0.85, -0.06, 0.4, -0.85)\nnitro_flame_scale = 0.7",
        [f'[node name="BodyShape" type="CollisionShape3D" parent="."]\ntransform = {xf((0, 0.55, 0))}\nshape = SubResource("Shape_body")\n',
         anchor("DriverAnchor", (0, 0.1, -0.24))] + wheels(0.14, 0.42, -0.42, 0.16, 0.12))
print("wrote crutches.tscn, elliptical.tscn, mower.tscn, bicycle.tscn")
