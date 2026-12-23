#!/usr/bin/env python3
"""Generates the Superspeed track and race scene.

  scenes/tracks/speedway.tscn   Golden Years Speedway: a long, wide circuit
                                with sweeping bends, sized for racers going
                                twice as fast as in the dog park. Collision
                                walls, checkpoints, racing line, pill boxes,
                                saws, a ramp and stair lifts. The looks (road,
                                kerbs, barriers, grandstands) are built at load
                                time by scripts/tracks/speedway_decor.gd.
  scenes/race/super_race.tscn   a copy of race.tscn on that track, with
                                super_race on.

Re-run after changing race.tscn so Superspeed keeps the same racers:
  python3 tools/build_speedway.py
"""
import math
import re

HALF_W = 10.0     # the road is 20 m wide, like the checkpoint gates
WALL_H = 1.1
# Corners of the circuit (x, z, bend radius), driven in this order. The start
# line is on the first straight, heading +X.
CORNERS = [
    (-104, -62, 30), (104, -62, 30), (110, 22, 30), (24, 6, 26),
    (18, 74, 28), (-106, 70, 30), (-72, 4, 34),
]


# --- Racing line --------------------------------------------------------------

def fillet(prev, cur, nxt):
    """Points round one rounded corner, every few degrees."""
    x, z, r = cur
    ax, az = prev[0] - x, prev[1] - z
    bx, bz = nxt[0] - x, nxt[1] - z
    la, lb = math.hypot(ax, az), math.hypot(bx, bz)
    ax, az, bx, bz = ax / la, az / la, bx / lb, bz / lb
    half = math.acos(max(-1.0, min(1.0, ax * bx + az * bz))) / 2
    cut = r / math.tan(half)
    assert cut < min(la, lb), f"corner {cur} doesn't fit"
    mx, mz = ax + bx, az + bz
    lm = math.hypot(mx, mz)
    cx, cz = x + mx / lm * r / math.sin(half), z + mz / lm * r / math.sin(half)
    a0 = math.atan2(z + az * cut - cz, x + ax * cut - cx)
    a1 = math.atan2(z + bz * cut - cz, x + bx * cut - cx)
    sweep = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
    n = max(2, math.ceil(abs(math.degrees(sweep)) / 6))
    return cut, [(cx + r * math.cos(a0 + sweep * i / n), cz + r * math.sin(a0 + sweep * i / n)) for i in range(n + 1)]


loop, cuts = [], []
for i, c in enumerate(CORNERS):
    cut, arc = fillet(CORNERS[i - 1], c, CORNERS[(i + 1) % len(CORNERS)])
    cuts.append(cut)
    loop.append(arc)
for i in range(len(CORNERS)):
    a, b = CORNERS[i], CORNERS[(i + 1) % len(CORNERS)]
    gap = math.hypot(a[0] - b[0], a[1] - b[1]) - cuts[i] - cuts[(i + 1) % len(CORNERS)]
    assert gap > 0, f"bends {i} and {i + 1} overlap by {-gap:.1f} m"
pts = [(0.0, -62.0)]
for i in range(1, len(CORNERS) + 1):
    pts += loop[i % len(CORNERS)]
pts.append(pts[0])
seg = [math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1)]
LENGTH = sum(seg)


def at(s, side=0.0):
    """Position and heading (degrees) at a distance round the lap. side is
    metres to the left of the racing line, as the driver sees it."""
    s %= LENGTH
    for i, l in enumerate(seg):
        if s <= l:
            break
        s -= l
    (x0, z0), (x1, z1) = pts[i], pts[i + 1]
    dx, dz = (x1 - x0) / l, (z1 - z0) / l
    return (x0 + dx * s + dz * side, z0 + dz * s - dx * side), math.degrees(math.atan2(dx, dz))


# --- Scene helpers ------------------------------------------------------------

def T(cols=((1, 0, 0), (0, 1, 0), (0, 0, 1)), pos=(0, 0, 0)):
    # Godot's Transform3D in .tscn is row-major; cols are the basis columns.
    X, Y, Z = cols
    rows = (X[0], Y[0], Z[0], X[1], Y[1], Z[1], X[2], Y[2], Z[2])
    return "Transform3D(%s)" % ", ".join(str(round(v, 6)) for v in (*rows, *pos))


def yaw(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return ((c, 0, -s), (0, 1, 0), (s, 0, c))  # forward (+Z) -> (sin, 0, cos)


def ramp(heading, pitch):
    a, p = math.radians(heading), math.radians(pitch)
    c, s = math.cos(a), math.sin(a)
    rot = lambda v: (c * v[0] + s * v[2], v[1], -s * v[0] + c * v[2])
    return (rot((1, 0, 0)), rot((0, math.cos(p), -math.sin(p))), rot((0, math.sin(p), math.cos(p))))


subs, nodes = [], []
for k, (r, g, b) in {"Mat_ground": (0.36, 0.42, 0.27), "Mat_ramp": (0.95, 0.35, 0.6)}.items():
    subs.append(f'[sub_resource type="StandardMaterial3D" id="{k}"]\nalbedo_color = Color({r}, {g}, {b}, 1)\nroughness = 0.9\n')
subs.append('[sub_resource type="ProceduralSkyMaterial" id="SkyMat"]\nsky_top_color = Color(0.24, 0.2, 0.5, 1)\n'
            'sky_horizon_color = Color(1, 0.62, 0.42, 1)\nground_bottom_color = Color(0.25, 0.2, 0.25, 1)\n'
            'ground_horizon_color = Color(1, 0.62, 0.42, 1)\n')
subs.append('[sub_resource type="Sky" id="Sky"]\nsky_material = SubResource("SkyMat")\n')
subs.append('[sub_resource type="Environment" id="Env"]\nbackground_mode = 2\nsky = SubResource("Sky")\n'
            'ambient_light_source = 3\ntonemap_mode = 2\nssao_enabled = true\nglow_enabled = true\n')
pv = []
for x, z in pts:
    pv += ["0"] * 6 + [f"{x:.3f}", "0.3", f"{z:.3f}"]
subs.append('[sub_resource type="Curve3D" id="RacingCurve"]\n_data = {\n"points": PackedVector3Array(%s),\n"tilts": PackedFloat32Array(%s)\n}\npoint_count = %d\n'
            % (", ".join(pv), ", ".join(["0"] * len(pts)), len(pts)))

nodes.append('[node name="Speedway" type="Node3D"]\n')
nodes.append('[node name="WorldEnvironment" type="WorldEnvironment" parent="."]\nenvironment = SubResource("Env")\n')
sun = ((0.866025, 0.25, 0.433013), (0, 0.866025, -0.5), (-0.5, 0.433013, 0.75))
nodes.append(f'[node name="Sun" type="DirectionalLight3D" parent="."]\ntransform = {T(sun, (0, 30, 0))}\n'
             'light_color = Color(1, 0.88, 0.74, 1)\nlight_energy = 1.15\nshadow_enabled = true\ndirectional_shadow_max_distance = 140.0\n')
nodes.append('[node name="Geometry" type="Node3D" parent="."]\n')
nodes.append(f'[node name="Ground" type="CSGBox3D" parent="Geometry"]\ntransform = {T(pos=(0, -0.5, 0))}\nuse_collision = true\n'
             'size = Vector3(560, 1, 480)\nmaterial = SubResource("Mat_ground")\n')

# One jump, on the right-hand half of the back straight. The left is flat.
(jx, jz), jh = at(LENGTH * 0.59, -4.6)
nodes.append(f'[node name="Jump" type="CSGBox3D" parent="Geometry"]\ntransform = {T(ramp(jh, 8), (jx, 0.42, jz))}\n'
             'use_collision = true\nsize = Vector3(8, 0.5, 10)\nmaterial = SubResource("Mat_ramp")\n')

# Barriers: a run of thin boxes down each side, overlapping at the joints.
nodes.append('[node name="Walls" type="StaticBody3D" parent="Geometry"]\n')
steps = round(LENGTH / 4)
w = 0
for side in (HALF_W + 0.45, -HALF_W - 0.45):
    ring = [at(LENGTH * i / steps, side)[0] for i in range(steps)]
    for i in range(steps):
        (x0, z0), (x1, z1) = ring[i], ring[(i + 1) % steps]
        l = math.dist(ring[i], ring[(i + 1) % steps])
        w += 1
        subs.append(f'[sub_resource type="BoxShape3D" id="Wall{w}"]\nsize = Vector3(0.5, 3, {l + 0.12:.3f})\n')
        h = math.degrees(math.atan2(x1 - x0, z1 - z0))
        nodes.append(f'[node name="Wall{w}" type="CollisionShape3D" parent="Geometry/Walls"]\n'
                     f'transform = {T(yaw(h), ((x0 + x1) / 2, WALL_H - 1.5, (z0 + z1) / 2))}\nshape = SubResource("Wall{w}")\n')

nodes.append(f'[node name="Decor" type="Node3D" parent="."]\nscript = ExtResource("decor")\nhalf_width = {HALF_W}\nwall_height = {WALL_H}\n')


def place(parent, name, ext, s, side=0.0, turn=0.0, extra=""):
    (x, z), h = at(s, side)
    nodes.append(f'[node name="{name}" parent="{parent}" instance=ExtResource("{ext}")]\ntransform = {T(yaw(h + turn), (x, 0, z))}\n{extra}')


nodes.append('[node name="ItemBoxes" type="Node3D" parent="."]\n')
k = 0
for frac in (0.12, 0.33, 0.54, 0.80):
    for off in (-4.0, -2.0, 0.0, 2.0, 4.0):
        k += 1
        place("ItemBoxes", f"PillBox{k}", "pillbox", LENGTH * frac, off)

# Floor saws, off to the sides: at this speed they arrive quickly.
nodes.append('[node name="Hazards" type="Node3D" parent="."]\n')
for i, (frac, off) in enumerate([(0.06, 6.0), (0.46, -6.0), (0.66, 6.5), (0.90, -6.0)]):
    place("Hazards", f"Saw{i + 1}", "saw", LENGTH * frac, off)

# Stair lifts scale with the racers' speed too. Slow the lift itself so it
# still drops them off near their boosted top speed, not at 170 km/h.
nodes.append('[node name="StairLifts" type="Node3D" parent="."]\n')
place("StairLifts", "StairLift1", "stairlift", LENGTH * 0.034, -8.2, extra="length = 32.0\nwall_side = -1.0\nspeed = 11.5\n")
place("StairLifts", "StairLift2", "stairlift", LENGTH * 0.535, 8.2, extra="length = 32.0\nwall_side = 1.0\nspeed = 11.5\n")

nodes.append('[node name="Checkpoints" type="Node3D" parent="."]\n')
GATES = 8
for i in range(GATES):
    place("Checkpoints", f"Checkpoint{i}", "checkpoint", LENGTH * i / GATES, extra=f"index = {i}\n")
nodes.append('[node name="RacingLine" type="Path3D" parent="."]\ncurve = SubResource("RacingCurve")\n')

ext = [
    '[ext_resource type="PackedScene" path="res://scenes/props/saw.tscn" id="saw"]',
    '[ext_resource type="PackedScene" path="res://scenes/props/pill_box.tscn" id="pillbox"]',
    '[ext_resource type="Script" path="res://scripts/tracks/speedway_decor.gd" id="decor"]',
    '[ext_resource type="PackedScene" path="res://scenes/race/checkpoint.tscn" id="checkpoint"]',
    '[ext_resource type="PackedScene" path="res://scenes/props/stair_lift.tscn" id="stairlift"]',
]
out = f'[gd_scene load_steps={len(ext) + len(subs) + 1} format=3]\n\n' + "\n".join(ext) + "\n\n" + "\n".join(subs) + "\n" + "\n".join(nodes)
open("scenes/tracks/speedway.tscn", "w").write(out)

# --- super_race.tscn: race.tscn on the speedway ---------------------------------
race = open("scenes/race/race.tscn").read()
race = race.replace("res://scenes/tracks/dog_park.tscn", "res://scenes/tracks/speedway.tscn")
# Drop the scene's own uid so Godot gives the copy its own.
race = re.sub(r'^(\[gd_scene[^\]]*?) uid="[^"]*"', r'\1', race, count=1)
race = race.replace('[node name="Race" type="Node3D"]\nscript = ExtResource("13")\n',
                    '[node name="SuperRace" type="Node3D"]\nscript = ExtResource("13")\nsuper_race = true\n', 1)
assert "super_race = true" in race and "speedway.tscn" in race
open("scenes/race/super_race.tscn", "w").write(race)
print(f"wrote scenes/tracks/speedway.tscn ({LENGTH:.0f} m lap) and scenes/race/super_race.tscn")
