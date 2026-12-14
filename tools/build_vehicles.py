#!/usr/bin/env python3
"""Writes scenes/vehicles/wheelchair.tscn and stretcher.tscn.

Both share the shopping cart's physics (same mass, wheels, suspension) so
they handle alike; only the looks, collision shapes and driver anchor change.
Visuals are simple primitive meshes. Transform3D in .tscn is row-major.
"""
import os, sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else "."

def xf(x=0, y=0, z=0, rot=None, scale=(1, 1, 1)):
    # rot: 'x90' = cylinder lying along X, 'z90' etc.
    sx, sy, sz = scale
    m = [[sx, 0, 0], [0, sy, 0], [0, 0, sz]]
    if rot == "x":  # cylinder axis (Y) -> X
        m = [[0, -sy, 0], [sx, 0, 0], [0, 0, sz]]
    elif rot == "z":  # cylinder axis (Y) -> Z
        m = [[sx, 0, 0], [0, 0, -sz], [0, sy, 0]]
    elif isinstance(rot, tuple) and rot[0] == "tiltx":  # rotate about X by angle
        import math
        c, s = math.cos(rot[1]), math.sin(rot[1])
        m = [[sx, 0, 0], [0, c * sy, -s * sz], [0, s * sy, c * sz]]
    vals = [m[0][0], m[0][1], m[0][2], m[1][0], m[1][1], m[1][2], m[2][0], m[2][1], m[2][2], x, y, z]
    return "Transform3D(" + ", ".join(f"{v:g}" for v in vals) + ")"

WHEEL = """
[node name="{name}" type="VehicleWheel3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0.15, {z})
use_as_traction = true
{steer}wheel_roll_influence = 0.05
wheel_radius = 0.11
wheel_rest_length = 0.04
wheel_friction_slip = {slip}
suspension_travel = 0.06
suspension_stiffness = 85.0
suspension_max_force = 6000.0
damping_compression = 1.6
damping_relaxation = 1.8
"""

def build(fname, root_name, mats, meshes, shapes, visuals, anchor, wheels_z, extra_props):
    subs = []
    for mid, col, extra in mats:
        subs.append(f'[sub_resource type="StandardMaterial3D" id="{mid}"]\nalbedo_color = Color({col})\n{extra}')
    for mid, typ, props in meshes:
        subs.append(f'[sub_resource type="{typ}" id="{mid}"]\n' + "\n".join(props))
    for sid, typ, props in shapes:
        subs.append(f'[sub_resource type="{typ}" id="{sid}"]\n' + "\n".join(props))
    subs.append('[sub_resource type="PhysicsMaterial" id="PM"]\nfriction = 0.15\nbounce = 0.15')
    out = [f'[gd_scene load_steps={len(subs) + 2} format=3]\n',
           '[ext_resource type="Script" path="res://scripts/vehicles/derby_vehicle.gd" id="1"]\n']
    out += [s + "\n" for s in subs]
    out.append(f'''[node name="{root_name}" type="VehicleBody3D"]
collision_layer = 2
collision_mask = 15
mass = 70.0
physics_material_override = SubResource("PM")
center_of_mass_mode = 1
center_of_mass = Vector3(0, 0.1, 0.0)
script = ExtResource("1")
can_hop = false
{extra_props}
''')
    for name, sid, t in [(s[0], s[1], s[2]) for s in [(v[0], v[1], v[2]) for v in shapes_nodes[fname]]]:
        out.append(f'[node name="{name}" type="CollisionShape3D" parent="."]\ntransform = {t}\nshape = SubResource("{sid}")\n')
    out.append('[node name="Visuals" type="Node3D" parent="."]\n')
    for name, mesh, mat, t in visuals:
        out.append(f'[node name="{name}" type="MeshInstance3D" parent="Visuals"]\ntransform = {t}\nmesh = SubResource("{mesh}")\nsurface_material_override/0 = SubResource("{mat}")\n')
    out.append(f'[node name="DriverAnchor" type="Marker3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {anchor})\n')
    zf, zr = wheels_z
    for name, x, z, steer, slip in [("WheelFL", 0.24, zf, True, 1.6), ("WheelFR", -0.24, zf, True, 1.6), ("WheelRL", 0.24, zr, False, 2.6), ("WheelRR", -0.24, zr, False, 2.6)]:
        out.append(WHEEL.format(name=name, x=x, z=z, steer="use_as_steering = true\n" if steer else "", slip=slip))
    with open(os.path.join(ROOT, "scenes/vehicles", fname), "w") as f:
        f.write("\n".join(out))

shapes_nodes = {}

# ---------------------------------------------------------------- wheelchair
mats = [
    ("chrome", "0.75, 0.77, 0.8, 1", "metallic = 1.0\nroughness = 0.3"),
    ("seat", "0.12, 0.2, 0.45, 1", "roughness = 0.9"),
    ("tyre", "0.08, 0.08, 0.08, 1", "roughness = 0.9"),
    ("jet", "0.55, 0.57, 0.6, 1", "metallic = 0.8\nroughness = 0.4"),
    ("nozzle", "0.2, 0.2, 0.22, 1", "metallic = 0.6\nroughness = 0.5"),
    ("glow", "1, 0.45, 0.1, 1", "emission_enabled = true\nemission = Color(1, 0.4, 0.05, 1)\nemission_energy_multiplier = 2.0"),
    ("can", "0.85, 0.1, 0.1, 1", "roughness = 0.6"),
]
meshes = [
    ("big_wheel", "TorusMesh", ["inner_radius = 0.26", "outer_radius = 0.31", "rings = 24", "ring_segments = 8"]),
    ("spoke", "CylinderMesh", ["top_radius = 0.012", "bottom_radius = 0.012", "height = 0.54", "radial_segments = 6"]),
    ("caster", "CylinderMesh", ["top_radius = 0.08", "bottom_radius = 0.08", "height = 0.04", "radial_segments = 12"]),
    ("seat_box", "BoxMesh", ["size = Vector3(0.5, 0.07, 0.46)"]),
    ("back_box", "BoxMesh", ["size = Vector3(0.5, 0.48, 0.05)"]),
    ("tube", "CylinderMesh", ["top_radius = 0.016", "bottom_radius = 0.016", "height = 1.0", "radial_segments = 8"]),
    ("foot_plate", "BoxMesh", ["size = Vector3(0.36, 0.02, 0.14)"]),
    ("jet_body", "CylinderMesh", ["top_radius = 0.11", "bottom_radius = 0.13", "height = 0.6", "radial_segments = 16"]),
    ("jet_nozzle", "CylinderMesh", ["top_radius = 0.13", "bottom_radius = 0.17", "height = 0.12", "radial_segments = 16"]),
    ("jet_glow", "CylinderMesh", ["top_radius = 0.12", "bottom_radius = 0.12", "height = 0.02", "radial_segments = 16"]),
    ("soup", "CylinderMesh", ["top_radius = 0.04", "bottom_radius = 0.04", "height = 0.1", "radial_segments = 10"]),
]
shapes = [
    ("Shape_seat", "BoxShape3D", ["size = Vector3(0.6, 0.35, 0.7)"]),
    ("Shape_back", "BoxShape3D", ["size = Vector3(0.5, 0.5, 0.12)"]),
]
shapes_nodes["wheelchair.tscn"] = [
    ("SeatShape", "Shape_seat", xf(0, 0.33, 0)),
    ("BackShape", "Shape_back", xf(0, 0.75, -0.3)),
]
vis = []
for side, x in (("L", 0.31), ("R", -0.31)):
    vis.append((f"BigWheel{side}", "big_wheel", "tyre", xf(x, 0.31, -0.08, "x")))
    vis.append((f"Spoke{side}1", "spoke", "chrome", xf(x, 0.31, -0.08)))
    vis.append((f"Spoke{side}2", "spoke", "chrome", xf(x, 0.31, -0.08, "z")))
    vis.append((f"Caster{side}", "caster", "tyre", xf(x * 0.8, 0.08, 0.36, "x")))
    vis.append((f"Rail{side}", "tube", "chrome", xf(x * 0.85, 0.52, 0.02, "z", (1, 0.5, 1))))       # armrest
    vis.append((f"Post{side}", "tube", "chrome", xf(x * 0.85, 0.6, -0.27, None, (1, 0.7, 1))))      # back post
    vis.append((f"Leg{side}", "tube", "chrome", xf(x * 0.6, 0.28, 0.3, ("tiltx", -0.5), (1, 0.4, 1))))
vis += [
    ("Seat", "seat_box", "seat", xf(0, 0.5, 0.0)),
    ("Back", "back_box", "seat", xf(0, 0.78, -0.27)),
    ("FootPlate", "foot_plate", "chrome", xf(0, 0.12, 0.42)),
    ("JetBody", "jet_body", "jet", xf(0, 0.68, -0.43, ("tiltx", -0.25))),
    ("JetNozzle", "jet_nozzle", "nozzle", xf(0, 0.38, -0.51, ("tiltx", -0.25))),
    ("JetGlow", "jet_glow", "glow", xf(0, 0.315, -0.53, ("tiltx", -0.25))),
    ("SoupCan1", "soup", "can", xf(0.12, 0.08, 0.42)),
    ("SoupCan2", "soup", "can", xf(-0.1, 0.08, 0.44)),
]
build("wheelchair.tscn", "Wheelchair", mats, meshes, shapes, vis, "0, -0.24, -0.02", (0.36, -0.36),
      'nitro_force_mult = 3.0\nnitro_top_speed_mult = 1.9\nnitro_burn = 26.0\n'
      'nitro_flame_points = PackedVector3Array(0, 0.3, -0.58)\nnitro_flame_scale = 2.2')

# ----------------------------------------------------------------- stretcher
mats = [
    ("chrome", "0.75, 0.77, 0.8, 1", "metallic = 1.0\nroughness = 0.3"),
    ("mattress", "0.85, 0.88, 0.9, 1", "roughness = 0.95"),
    ("blanket", "0.45, 0.7, 0.8, 1", "roughness = 0.95"),
    ("tyre", "0.08, 0.08, 0.08, 1", "roughness = 0.9"),
    ("red", "0.85, 0.1, 0.1, 1", ""),
]
meshes = [
    ("mat_box", "BoxMesh", ["size = Vector3(0.6, 0.1, 1.5)"]),
    ("pillow_box", "BoxMesh", ["size = Vector3(0.56, 0.1, 0.62)"]),
    ("tube", "CylinderMesh", ["top_radius = 0.018", "bottom_radius = 0.018", "height = 1.0", "radial_segments = 8"]),
    ("caster", "CylinderMesh", ["top_radius = 0.08", "bottom_radius = 0.08", "height = 0.04", "radial_segments = 12"]),
    ("pillow", "CapsuleMesh", ["radius = 0.09", "height = 0.46", "radial_segments = 12", "rings = 4"]),
    ("cross", "BoxMesh", ["size = Vector3(0.02, 0.16, 0.05)"]),
]
shapes = [
    ("Shape_bed", "BoxShape3D", ["size = Vector3(0.62, 0.3, 1.9)"]),
]
shapes_nodes["stretcher.tscn"] = [
    ("BedShape", "Shape_bed", xf(0, 0.38, 0)),
]
vis = [
    ("Mattress", "mat_box", "mattress", xf(0, 0.5, 0.18)),
    # Gary has the IV pole (he's jousting with it), so the head end just
    # gets a raised backrest, a pillow and a push handle.
    ("Backrest", "pillow_box", "mattress", xf(0, 0.66, -0.5, ("tiltx", -0.55))),
    ("Pillow", "pillow", "mattress", xf(0, 0.86, -0.7, "x")),
    ("Blanket", "mat_box", "blanket", xf(0, 0.53, 0.45, None, (1.02, 0.6, 0.55))),
    ("Handle", "tube", "chrome", xf(0, 0.78, -0.92, "x", (1, 0.56, 1))),
    ("HandlePostL", "tube", "chrome", xf(0.27, 0.68, -0.86, ("tiltx", 0.5), (1, 0.24, 1))),
    ("HandlePostR", "tube", "chrome", xf(-0.27, 0.68, -0.86, ("tiltx", 0.5), (1, 0.24, 1))),
    ("CrossV", "cross", "red", xf(-0.31, 0.42, 0.0)),
    ("CrossH", "cross", "red", xf(-0.31, 0.42, 0.0, ("tiltx", 1.5708))),
]
for side, x in (("L", 0.29), ("R", -0.29)):
    vis.append((f"Rail{side}", "tube", "chrome", xf(x, 0.6, 0.15, "z", (1, 1.5, 1))))
    for end, z in (("F", 0.75), ("B", -0.75)):
        vis.append((f"Leg{side}{end}", "tube", "chrome", xf(x * 0.85, 0.3, z, None, (1, 0.4, 1))))
        vis.append((f"Caster{side}{end}", "caster", "tyre", xf(x * 0.85, 0.08, z, "x")))
build("stretcher.tscn", "Stretcher", mats, meshes, shapes, vis, "0, -0.14, -0.12", (0.6, -0.6),
      'max_steer_angle = 0.45\nnitro_flame_points = PackedVector3Array(0.2, 0.3, -0.95, -0.2, 0.3, -0.95)')
# ------------------------------------------------------------ mobility scooter
mats = [
    ("body", "0.8, 0.12, 0.1, 1", "metallic = 0.3\nroughness = 0.35"),
    ("seat", "0.12, 0.12, 0.14, 1", "roughness = 0.8"),
    ("chrome", "0.75, 0.77, 0.8, 1", "metallic = 1.0\nroughness = 0.3"),
    ("tyre", "0.08, 0.08, 0.08, 1", "roughness = 0.9"),
    ("basket", "0.25, 0.25, 0.27, 1", "metallic = 0.5\nroughness = 0.5"),
    ("flag", "1, 0.5, 0.05, 1", "roughness = 0.8"),
    ("lamp", "1, 0.95, 0.7, 1", "emission_enabled = true\nemission = Color(1, 0.9, 0.6, 1)\nemission_energy_multiplier = 1.5"),
]
meshes = [
    ("deck", "BoxMesh", ["size = Vector3(0.52, 0.12, 1.15)"]),
    ("hood", "BoxMesh", ["size = Vector3(0.46, 0.22, 0.18)"]),
    ("rear", "BoxMesh", ["size = Vector3(0.52, 0.22, 0.32)"]),
    ("seat_box", "BoxMesh", ["size = Vector3(0.46, 0.1, 0.42)"]),
    ("back_box", "BoxMesh", ["size = Vector3(0.44, 0.4, 0.08)"]),
    ("tube", "CylinderMesh", ["top_radius = 0.022", "bottom_radius = 0.022", "height = 1.0", "radial_segments = 8"]),
    ("wheel", "CylinderMesh", ["top_radius = 0.12", "bottom_radius = 0.12", "height = 0.08", "radial_segments = 14"]),
    ("basket_box", "BoxMesh", ["size = Vector3(0.36, 0.2, 0.22)"]),
    ("flag_box", "BoxMesh", ["size = Vector3(0.01, 0.14, 0.2)"]),
    ("lamp_disc", "CylinderMesh", ["top_radius = 0.05", "bottom_radius = 0.05", "height = 0.02", "radial_segments = 12"]),
]
shapes = [
    ("Shape_deck", "BoxShape3D", ["size = Vector3(0.56, 0.3, 1.2)"]),
    ("Shape_seat", "BoxShape3D", ["size = Vector3(0.46, 0.5, 0.45)"]),
]
shapes_nodes["mobility_scooter.tscn"] = [
    ("DeckShape", "Shape_deck", xf(0, 0.28, 0.05)),
    ("SeatShape", "Shape_seat", xf(0, 0.62, -0.2)),
]
vis = [
    ("Deck", "deck", "body", xf(0, 0.24, 0.05)),
    ("Hood", "hood", "body", xf(0, 0.36, 0.6)),
    ("Rear", "rear", "body", xf(0, 0.36, -0.42)),
    ("SeatPost", "tube", "chrome", xf(0, 0.46, -0.2, None, (1.6, 0.3, 1.6))),
    ("Seat", "seat_box", "seat", xf(0, 0.65, -0.2)),
    ("Backrest", "back_box", "seat", xf(0, 0.9, -0.42, ("tiltx", -0.15))),
    ("Tiller", "tube", "chrome", xf(0, 0.72, 0.5, ("tiltx", -0.35), (1.3, 0.72, 1.3))),
    ("Bars", "tube", "chrome", xf(0, 1.05, 0.38, "x", (1, 0.5, 1))),
    ("Basket", "basket_box", "basket", xf(0, 0.6, 0.76)),
    ("Lamp", "lamp_disc", "lamp", xf(0, 0.4, 0.7, "z")),
    ("FlagPole", "tube", "chrome", xf(-0.22, 1.05, -0.5, None, (0.4, 1.2, 0.4))),
    ("Flag", "flag_box", "flag", xf(-0.22, 1.55, -0.6)),
]
for side, x in (("L", 0.26), ("R", -0.26)):
    for end, z in (("F", 0.42), ("B", -0.36)):
        vis.append((f"Wheel{side}{end}", "wheel", "tyre", xf(x, 0.12, z, "x")))
build("mobility_scooter.tscn", "MobilityScooter", mats, meshes, shapes, vis, "0, -0.15, -0.2", (0.36, -0.36),
      'nitro_flame_points = PackedVector3Array(0.12, 0.3, -0.62, -0.12, 0.3, -0.62)')
print("ok")
