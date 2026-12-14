#!/usr/bin/env python3
"""Generates the Slow Race track and race scene.

  scenes/tracks/nursing_home.tscn  one long hallway in Sunny Acres Nursing
                                   Home: start at the lounge end, finish at
                                   the dining hall. Collision geometry,
                                   checkpoints, racing line, pill boxes and
                                   a few laundry carts. The decor (doors,
                                   rails, lights, signs) is built at load time
                                   by scripts/tracks/nursing_home_decor.gd.
  scenes/race/slow_race.tscn       a copy of race.tscn on that track, with
                                   slow_race on and a one-way finish.

Re-run after changing race.tscn so Slow Race keeps the same racers:
  python3 tools/build_nursing_home.py
"""
import math
import re

LENGTH = 230.0   # start line (z=0) to the finish line
HALF_W = 6.0     # hallway is 12 m wide
HEIGHT = 4.5
TAIL = 22.0      # dining hall past the finish
HEAD = 10.0      # lounge behind the start line

mats = {
    "Mat_floor": (0.86, 0.84, 0.78),
    "Mat_wall": (0.93, 0.89, 0.76),
    "Mat_ceiling": (0.95, 0.95, 0.93),
    "Mat_dining": (0.75, 0.55, 0.38),
}
subs = []
for k, (r, g, b) in mats.items():
    subs.append(f'[sub_resource type="StandardMaterial3D" id="{k}"]\nalbedo_color = Color({r}, {g}, {b}, 1)\nroughness = 0.8\n')
subs.append('[sub_resource type="Environment" id="Env"]\nbackground_mode = 1\nbackground_color = Color(0.1, 0.09, 0.08, 1)\n'
            'ambient_light_source = 2\nambient_light_color = Color(1, 0.95, 0.85, 1)\nambient_light_energy = 0.55\n'
            'tonemap_mode = 2\nssao_enabled = true\nglow_enabled = true\n')

# Racing line: straight down the middle, on past the finish into the dining hall.
pts = [(0.0, -4.0), (0.0, LENGTH * 0.5), (0.0, LENGTH + TAIL - 4.0)]
pv = []
for x, z in pts:
    pv += ["0", "0", "0", "0", "0", "0", f"{x:.3f}", "0.3", f"{z:.3f}"]
subs.append('[sub_resource type="Curve3D" id="RacingCurve"]\n_data = {\n"points": PackedVector3Array(%s),\n"tilts": PackedFloat32Array(%s)\n}\npoint_count = %d\n'
            % (", ".join(pv), ", ".join(["0"] * len(pts)), len(pts)))


def T(cols=((1, 0, 0), (0, 1, 0), (0, 0, 1)), pos=(0, 0, 0)):
    # Godot's Transform3D in .tscn is row-major; cols are the basis columns.
    X, Y, Z = cols
    rows = (X[0], Y[0], Z[0], X[1], Y[1], Z[1], X[2], Y[2], Z[2])
    return "Transform3D(%s)" % ", ".join(str(round(v, 6)) for v in (*rows, *pos))


def yaw(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return ((c, 0, -s), (0, 1, 0), (s, 0, c))


nodes = []


def box(name, size, pos, mat, collide=True):
    nodes.append(f'[node name="{name}" type="CSGBox3D" parent="Geometry"]\ntransform = {T(pos=pos)}\n'
                 f'use_collision = {"true" if collide else "false"}\nsize = Vector3{size}\nmaterial = SubResource("{mat}")\n')


z0, z1 = -HEAD, LENGTH + TAIL
mid, span = (z0 + z1) * 0.5, z1 - z0
nodes.append('[node name="NursingHome" type="Node3D"]\n')
nodes.append('[node name="WorldEnvironment" type="WorldEnvironment" parent="."]\nenvironment = SubResource("Env")\n')
nodes.append('[node name="Geometry" type="Node3D" parent="."]\n')
box("Floor", (HALF_W * 2 + 2, 1, span + 2), (0, -0.5, mid), "Mat_floor")
box("WallLeft", (0.4, HEIGHT, span), (HALF_W + 0.2, HEIGHT / 2, mid), "Mat_wall")
box("WallRight", (0.4, HEIGHT, span), (-HALF_W - 0.2, HEIGHT / 2, mid), "Mat_wall")
box("WallStart", (HALF_W * 2 + 0.8, HEIGHT, 0.4), (0, HEIGHT / 2, z0 - 0.2), "Mat_wall")
box("WallEnd", (HALF_W * 2 + 0.8, HEIGHT, 0.4), (0, HEIGHT / 2, z1 + 0.2), "Mat_dining")
box("Ceiling", (HALF_W * 2 + 0.8, 0.3, span), (0, HEIGHT + 0.15, mid), "Mat_ceiling")

nodes.append('[node name="Decor" type="Node3D" parent="."]\nscript = ExtResource("decor")\n'
             f'length = {LENGTH}\nhalf_width = {HALF_W}\nheight = {HEIGHT}\nhead = {HEAD}\ntail = {TAIL}\n')

# Laundry carts parked along the walls: knock them about.
nodes.append('[node name="Props" type="Node3D" parent="."]\n')
for i, (x, z) in enumerate([(4.6, 28), (-4.8, 61), (4.4, 97), (-4.5, 133), (4.7, 171), (-4.6, 204)]):
    nodes.append(f'[node name="Laundry{i+1}" parent="Props" instance=ExtResource("crate")]\ntransform = {T(pos=(x, 0.45, z))}\n')

nodes.append('[node name="ItemBoxes" type="Node3D" parent="."]\n')
k = 0
for z in (38.0, 92.0, 148.0, 196.0):
    for off in (-4.0, -2.0, 0.0, 2.0, 4.0):
        k += 1
        nodes.append(f'[node name="PillBox{k}" parent="ItemBoxes" instance=ExtResource("pillbox")]\ntransform = {T(pos=(off, 0.0, z))}\n')

# Nurses at their posts along the walls: they chase, grab and drag racers
# back until shaken off (scripts/hazards/nurse.gd).
NURSES = [  # (x, z, scrubs rgb, hair rgb, name)
    (5.2, 48.0, (0.42, 0.72, 0.78), (0.35, 0.22, 0.12), "Nurse Pam"),
    (-5.2, 82.0, (0.92, 0.6, 0.72), (0.85, 0.75, 0.45), "Nurse Doris"),
    (5.2, 120.0, (0.66, 0.58, 0.85), (0.15, 0.1, 0.08), "Nurse Bev"),
    (-5.2, 158.0, (0.4, 0.55, 0.85), (0.6, 0.6, 0.6), "Nurse Agnes"),
    (5.2, 186.0, (0.5, 0.78, 0.55), (0.55, 0.25, 0.12), "Nurse Wanda"),
]
nurse_nodes = ['[node name="Nurses" type="Node3D" parent="."]\n']
for i, (x, z, sc, hc, nm) in enumerate(NURSES):
    nurse_nodes.append(f'[node name="Nurse{i+1}" parent="Nurses" instance=ExtResource("nurse")]\n'
                       f'transform = {T(yaw(-90.0 if x > 0 else 90.0), (x, 0.0, z))}\n'
                       f'nurse_name = "{nm}"\nscrubs_color = Color({sc[0]}, {sc[1]}, {sc[2]}, 1)\n'
                       f'hair_color = Color({hc[0]}, {hc[1]}, {hc[2]}, 1)\n')

# Stair lift boosters on the wall rails, each carrying riders up and over a
# parked laundry cart (scripts/props/stair_lift.gd).
nodes.append('[node name="StairLifts" type="Node3D" parent="."]\n')
for i, (x, z0_, side) in enumerate([(4.6, 17.0, 1), (-4.6, 122.0, -1), (4.6, 158.0, 1)]):
    nodes.append(f'[node name="StairLift{i+1}" parent="StairLifts" instance=ExtResource("stairlift")]\ntransform = {T(pos=(x, 0.0, z0_))}\nlength = {20.0 if i == 2 else 22.0}\nwall_side = {float(side)}\n')

nodes.append('[node name="Checkpoints" type="Node3D" parent="."]\n')
gates = [0.0, 58.0, 116.0, 174.0, LENGTH]
for idx, z in enumerate(gates):
    nodes.append(f'[node name="Checkpoint{idx}" parent="Checkpoints" instance=ExtResource("checkpoint")]\ntransform = {T(yaw(0), (0, 0, z))}\nindex = {idx}\n')
nodes.append('[node name="RacingLine" type="Path3D" parent="."]\ncurve = SubResource("RacingCurve")\n')

ext = [
    '[ext_resource type="PackedScene" path="res://scenes/props/crate.tscn" id="crate"]',
    '[ext_resource type="PackedScene" path="res://scenes/props/pill_box.tscn" id="pillbox"]',
    '[ext_resource type="Script" path="res://scripts/tracks/nursing_home_decor.gd" id="decor"]',
    '[ext_resource type="PackedScene" path="res://scenes/race/checkpoint.tscn" id="checkpoint"]',
    '[ext_resource type="PackedScene" path="res://scenes/props/stair_lift.tscn" id="stairlift"]',
    '[ext_resource type="PackedScene" path="res://scenes/hazards/nurse.tscn" id="nurse"]',
]
out = f'[gd_scene load_steps={len(ext)+len(subs)+1} format=3]\n\n' + "\n".join(ext) + "\n\n" + "\n".join(subs) + "\n" + "\n".join(nodes) + "\n" + "\n".join(nurse_nodes)
open("scenes/tracks/nursing_home.tscn", "w").write(out)

# --- slow_race.tscn: race.tscn on the hallway ---------------------------------
race = open("scenes/race/race.tscn").read()
race = race.replace("res://scenes/tracks/dog_park.tscn", "res://scenes/tracks/nursing_home.tscn")
# Drop the scene's own uid so Godot gives the copy its own.
race = re.sub(r'^(\[gd_scene[^\]]*?) uid="[^"]*"', r'\1', race, count=1)
race = race.replace('[node name="Race" type="Node3D"]\nscript = ExtResource("13")\n',
                    '[node name="SlowRace" type="Node3D"]\nscript = ExtResource("13")\nslow_race = true\n', 1)
race = race.replace('checkpoints_root = NodePath("../Track/Checkpoints")\n',
                    'checkpoints_root = NodePath("../Track/Checkpoints")\nlaps_to_win = 1\npoint_to_point = true\n', 1)
race = re.sub(r'lane_spacing = [0-9.]+\n', 'lane_spacing = 1.45\n', race, count=1)
assert "slow_race = true" in race and "point_to_point = true" in race
open("scenes/race/slow_race.tscn", "w").write(race)
print("wrote scenes/tracks/nursing_home.tscn and scenes/race/slow_race.tscn")
