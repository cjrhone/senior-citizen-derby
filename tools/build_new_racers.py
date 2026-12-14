#!/usr/bin/env python3
"""Writes scenes/vehicles/walker.tscn, golf_cart.tscn and segway.tscn.

Same idea as build_vehicles.py: shared DerbyVehicle physics, primitive
meshes for looks. Each one has its own script on top of DerbyVehicle:
  walker.tscn     scripts/vehicles/walker.gd     shuffle steps + walker slam
  golf_cart.tscn  scripts/vehicles/golf_cart.gd  two seats, passenger swings a club
  segway.tscn     scripts/vehicles/segway.gd     lean steering, topples when hit
Transform3D in .tscn is row-major.

  python3 tools/build_new_racers.py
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

# ------------------------------------------------------------------- walker
# Wilma walks behind it like Fred behind his cart: the grips are where the
# cart handle would be (0.33 m ahead of and 0.89 m above the anchor).
s = Scene("Walker", "res://scripts/vehicles/walker.gd")
s.mat("alu", "0.78, 0.8, 0.84, 1", CHROME)
s.mat("grip", "0.32, 0.42, 0.62, 1", "roughness = 0.9")
s.mat("ball", "0.8, 0.95, 0.2, 1", "roughness = 0.95")
s.mat("tyre", "0.1, 0.1, 0.1, 1", "roughness = 0.9")
s.res("tube", "CylinderMesh", "top_radius = 0.016", "bottom_radius = 0.016", "height = 1.0", "radial_segments = 8")
s.res("grip_mesh", "CylinderMesh", "top_radius = 0.028", "bottom_radius = 0.028", "height = 0.16", "radial_segments = 10")
s.res("ball_mesh", "SphereMesh", "radius = 0.05", "height = 0.1", "radial_segments = 12", "rings = 6")
s.res("caster", "CylinderMesh", "top_radius = 0.06", "bottom_radius = 0.06", "height = 0.035", "radial_segments = 12")
s.res("Shape_frame", "BoxShape3D", "size = Vector3(0.6, 0.7, 0.55)")
GRIP = (0, 0.9, -0.2)
s.group("Frame", xf(GRIP))
for side, x in (("L", 0.26), ("R", -0.26)):
    s.mesh(f"BackLeg{side}", "tube", "alu", tube_between((x, 0.02, 0.0), (x * 1.05, -0.84, -0.02)), "Visuals/Frame")
    s.mesh(f"FrontLeg{side}", "tube", "alu", tube_between((x, 0.02, 0.42), (x * 1.08, -0.84, 0.48)), "Visuals/Frame")
    s.mesh(f"TopRail{side}", "tube", "alu", tube_between((x, 0.02, -0.04), (x, 0.02, 0.43)), "Visuals/Frame")
    s.mesh(f"Brace{side}", "tube", "alu", tube_between((x * 1.03, -0.45, 0.0), (x * 1.05, -0.45, 0.45)), "Visuals/Frame")
    s.mesh(f"Grip{side}", "grip_mesh", "grip", xf((x, 0.04, 0.02), AXIS_Z), "Visuals/Frame")
    s.mesh(f"Ball{side}", "ball_mesh", "ball", xf((x * 1.05, -0.86, -0.02)), "Visuals/Frame")
    s.mesh(f"Caster{side}", "caster", "tyre", xf((x * 1.08, -0.84, 0.48), AXIS_X), "Visuals/Frame")
s.mesh("CrossBar", "tube", "alu", tube_between((0.27, -0.3, 0.44), (-0.27, -0.3, 0.44)), "Visuals/Frame")
s.write("walker.tscn",
        "step_rate = 1.7\npush_drag = 0.9\nnitro_flame_points = PackedVector3Array(0.25, 0.12, -0.25, -0.25, 0.12, -0.25)\nnitro_flame_scale = 0.7",
        [f'[node name="FrameShape" type="CollisionShape3D" parent="."]\ntransform = {xf((0, 0.42, 0.05))}\nshape = SubResource("Shape_frame")\n',
         anchor("DriverAnchor", (0, 0.01, -0.53))] + wheels(0.27, 0.27, -0.2, 0.1, 0.06))

# ---------------------------------------------------------------- golf cart
# Kiddie-sized: two seats squeezed side by side, Carl driving on the left
# (+X), Mavis on the right with her club.
s = Scene("GolfCart", "res://scripts/vehicles/golf_cart.gd")
s.ext.append('[ext_resource type="PackedScene" path="res://scenes/characters/golf_mavis.tscn" id="2"]\n')
s.mat("body", "0.95, 0.95, 0.9, 1", "roughness = 0.4")
s.mat("trim", "0.12, 0.42, 0.22, 1", "roughness = 0.6")
s.mat("seat", "0.55, 0.12, 0.1, 1", "roughness = 0.8")
s.mat("chrome", "0.75, 0.77, 0.8, 1", CHROME)
s.mat("tyre", "0.08, 0.08, 0.08, 1", "roughness = 0.9")
s.mat("bag", "0.2, 0.25, 0.55, 1", "roughness = 0.7")
s.mat("lamp", "1, 0.95, 0.7, 1", "emission_enabled = true\nemission = Color(1, 0.9, 0.6, 1)\nemission_energy_multiplier = 1.5")
s.res("tub", "BoxMesh", "size = Vector3(0.88, 0.26, 1.24)")
s.res("cowl", "BoxMesh", "size = Vector3(0.86, 0.28, 0.32)")
s.res("bench", "BoxMesh", "size = Vector3(0.84, 0.1, 0.42)")
s.res("back", "BoxMesh", "size = Vector3(0.84, 0.36, 0.08)")
s.res("roof", "BoxMesh", "size = Vector3(0.96, 0.05, 1.2)")
s.res("tube", "CylinderMesh", "top_radius = 0.02", "bottom_radius = 0.02", "height = 1.0", "radial_segments = 8")
s.res("wheel", "CylinderMesh", "top_radius = 0.12", "bottom_radius = 0.12", "height = 0.1", "radial_segments = 14")
s.res("steer", "TorusMesh", "inner_radius = 0.1", "outer_radius = 0.125", "rings = 16", "ring_segments = 6")
s.res("bag_mesh", "CylinderMesh", "top_radius = 0.1", "bottom_radius = 0.1", "height = 0.6", "radial_segments = 12")
s.res("club_head", "BoxMesh", "size = Vector3(0.06, 0.05, 0.1)")
s.res("lamp_disc", "CylinderMesh", "top_radius = 0.05", "bottom_radius = 0.05", "height = 0.02", "radial_segments = 12")
s.res("Shape_body", "BoxShape3D", "size = Vector3(0.9, 0.45, 1.26)")
s.mesh("Tub", "tub", "body", xf((0, 0.3, 0)))
s.mesh("Cowl", "cowl", "body", xf((0, 0.5, 0.46)))
s.mesh("Stripe", "tub", "trim", xf((0, 0.3, 0), IDENT, (1.01, 0.25, 1.01)))
s.mesh("Bench", "bench", "seat", xf((0, 0.48, -0.12)))
s.mesh("Back", "back", "seat", xf((0, 0.7, -0.34), rot_x(-0.12)))
s.mesh("Roof", "roof", "trim", xf((0, 1.62, 0.02)))
for side, x in (("L", 0.42), ("R", -0.42)):
    s.mesh(f"PostF{side}", "tube", "chrome", tube_between((x, 0.6, 0.55), (x, 1.6, 0.42)))
    s.mesh(f"PostB{side}", "tube", "chrome", tube_between((x, 0.5, -0.42), (x, 1.6, -0.38)))
    s.mesh(f"Lamp{side}", "lamp_disc", "lamp", xf((x * 0.7, 0.5, 0.63), AXIS_Z))
    for end, z in (("F", 0.42), ("B", -0.42)):
        s.mesh(f"Wheel{side}{end}", "wheel", "tyre", xf((x * 0.92, 0.12, z), AXIS_X))
s.mesh("Column", "tube", "chrome", tube_between((0.21, 0.55, 0.5), (0.21, 0.88, 0.3)))
s.mesh("SteeringWheel", "steer", "tyre", xf((0.21, 0.89, 0.29), rot_x(-1.0)))
s.mesh("GolfBag", "bag_mesh", "bag", xf((0.22, 0.62, -0.56), rot_x(-0.35)))
for i, x in enumerate((0.17, 0.22, 0.27)):
    s.mesh(f"Club{i}", "club_head", "chrome", xf((x, 0.98, -0.68)))
s.write("golf_cart.tscn",
        'passenger_scene = ExtResource("2")\nnitro_flame_points = PackedVector3Array(0.25, 0.22, -0.66, -0.25, 0.22, -0.66)',
        [f'[node name="BodyShape" type="CollisionShape3D" parent="."]\ntransform = {xf((0, 0.38, 0))}\nshape = SubResource("Shape_body")\n',
         anchor("DriverAnchor", (0.21, -0.3, -0.1)), anchor("PassengerAnchor", (-0.21, -0.3, -0.1))]
        + wheels(0.38, 0.42, -0.42, 0.16, 0.12))

# ------------------------------------------------------------------- segway
# Rolls on four hidden small wheels set close together; the two big ones are
# for show and spin with speed (segway.gd). Stalk pivots at the platform.
s = Scene("Segway", "res://scripts/vehicles/segway.gd")
s.mat("body", "0.15, 0.15, 0.17, 1", "metallic = 0.4\nroughness = 0.4")
s.mat("deck", "0.3, 0.3, 0.32, 1", "roughness = 0.9")
s.mat("tyre", "0.06, 0.06, 0.06, 1", "roughness = 0.9")
s.mat("hub", "0.85, 0.2, 0.15, 1", "metallic = 0.5\nroughness = 0.4")
s.mat("chrome", "0.75, 0.77, 0.8, 1", CHROME)
s.mat("grip", "0.1, 0.1, 0.1, 1", "roughness = 0.9")
s.res("base", "BoxMesh", "size = Vector3(0.48, 0.1, 0.32)")
s.res("mat", "BoxMesh", "size = Vector3(0.42, 0.012, 0.28)")
s.res("wheel", "CylinderMesh", "top_radius = 0.22", "bottom_radius = 0.22", "height = 0.09", "radial_segments = 20")
s.res("hub_mesh", "BoxMesh", "size = Vector3(0.1, 0.32, 0.06)")
s.res("column", "CylinderMesh", "top_radius = 0.025", "bottom_radius = 0.035", "height = 1.0", "radial_segments = 10")
s.res("bar", "CylinderMesh", "top_radius = 0.018", "bottom_radius = 0.018", "height = 0.56", "radial_segments = 8")
s.res("grip_mesh", "CylinderMesh", "top_radius = 0.025", "bottom_radius = 0.025", "height = 0.11", "radial_segments = 8")
s.res("Shape_base", "BoxShape3D", "size = Vector3(0.66, 0.3, 0.42)")
s.res("Shape_column", "BoxShape3D", "size = Vector3(0.12, 0.8, 0.12)")
s.mesh("Base", "base", "body", xf((0, 0.2, 0)))
s.mesh("Mat", "mat", "deck", xf((0, 0.256, 0)))
for side, x in (("L", 0.31), ("R", -0.31)):
    s.group(f"Wheel{side}", xf((x, 0.22, 0)))
    s.mesh("Tyre", "wheel", "tyre", xf((0, 0, 0), AXIS_X), f"Visuals/Wheel{side}")
    s.mesh("Hub", "hub_mesh", "hub", xf((0.0, 0, 0)), f"Visuals/Wheel{side}")
s.group("Stalk", xf((0, 0.25, 0.1)))
COL_TOP = (0, 0.92, 0.2)
s.mesh("Column", "column", "body", tube_between((0, 0.0, 0.0), COL_TOP), "Visuals/Stalk")
s.mesh("Bar", "bar", "chrome", xf(COL_TOP, AXIS_X), "Visuals/Stalk")
for side, x in (("L", 0.23), ("R", -0.23)):
    s.mesh(f"Grip{side}", "grip_mesh", "grip", xf((x, COL_TOP[1], COL_TOP[2]), AXIS_X), "Visuals/Stalk")
s.write("segway.tscn",
        "nitro_flame_points = PackedVector3Array(0.1, 0.18, -0.2, -0.1, 0.18, -0.2)\nnitro_flame_scale = 0.8",
        [f'[node name="BaseShape" type="CollisionShape3D" parent="."]\ntransform = {xf((0, 0.24, 0))}\nshape = SubResource("Shape_base")\n',
         f'[node name="ColumnShape" type="CollisionShape3D" parent="."]\ntransform = {xf((0, 0.75, 0.2))}\nshape = SubResource("Shape_column")\n',
         anchor("DriverAnchor", (0, 0.27, -0.04))] + wheels(0.24, 0.15, -0.15, 0.14, 0.1))
print("wrote walker.tscn, golf_cart.tscn, segway.tscn")
