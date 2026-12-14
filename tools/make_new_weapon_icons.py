#!/usr/bin/env python3
"""Weapon badges for the walker, golf cart and Segway racers, in the same
style as tools/make_stat_icons.py (which draws the older ones).
  assets/ui/weapons/walker_slam.png, golf_club.png
Run from the project root: python3 tools/make_new_weapon_icons.py
"""
from PIL import Image, ImageDraw, ImageFont
import math, os

FONT = None
for f in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/System/Library/Fonts/Supplemental/Arial Bold.ttf"]:
    if os.path.exists(f):
        FONT = f
        break
OL = (20, 20, 24, 255)
GOLD = (255, 200, 30, 255)
S = 512


def font(size):
    return ImageFont.truetype(FONT, size) if FONT else ImageFont.load_default()


def badge(bg):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([12, 12, S - 12, S - 12], 70, fill=OL)
    d.rounded_rectangle([26, 26, S - 26, S - 26], 60, fill=bg)
    hl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(hl).rounded_rectangle([40, 36, S - 40, S // 2 - 20], 50, fill=(255, 255, 255, 38))
    im.alpha_composite(hl)
    return im, ImageDraw.Draw(im)


def tube(d, a, b, w=22, col=(205, 210, 220)):
    d.line([a, b], fill=OL, width=w + 14)
    d.line([a, b], fill=col, width=w)


def stars(d, pts):
    for cx, cy, r in pts:
        p = []
        for k in range(10):
            a = math.radians(-90 + k * 36)
            rr = r if k % 2 == 0 else r * 0.45
            p.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
        d.polygon(p, fill=GOLD, outline=OL, width=6)


def label(d, text, size=52):
    f = font(size)
    w = d.textlength(text, font=f)
    d.text(((S - w) / 2, S - 104), text, font=f, fill="white", stroke_width=7, stroke_fill=OL)


def save(im, name):
    os.makedirs("assets/ui/weapons", exist_ok=True)
    im.resize((256, 256), Image.LANCZOS).save(f"assets/ui/weapons/{name}.png")


# Wanda: a walker coming down hard, tennis balls and all.
im, d = badge((150, 90, 190))
a = math.radians(-28)
def rot(x, y, cx=150, cy=120):
    return (cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a))
grip_l, grip_r = rot(0, 0), rot(230, 0)
foot_l, foot_r = rot(10, 230), rot(250, 230)
tube(d, grip_l, grip_r)
tube(d, grip_l, foot_l)
tube(d, grip_r, foot_r)
tube(d, rot(5, 120), rot(240, 120), 16)
for p in (foot_l, foot_r):
    d.ellipse([p[0] - 30, p[1] - 30, p[0] + 30, p[1] + 30], fill=(200, 235, 60), outline=OL, width=8)
for p in (grip_l, grip_r):
    d.ellipse([p[0] - 22, p[1] - 22, p[0] + 22, p[1] + 22], fill=(80, 100, 160), outline=OL, width=8)
for i in range(3):
    d.arc([60 - i * 26, 60 - i * 26, 300 + i * 26, 300 + i * 26], 200, 250, fill="white", width=10)
stars(d, [(420, 330, 44), (330, 395, 26), (450, 210, 24)])
label(d, "WALKER SLAM")
save(im, "walker_slam")

# Bev: a driver mid-swing and a ball flying off.
im, d = badge((60, 150, 80))
tube(d, (130, 90), (330, 330), 16, (200, 200, 210))
d.polygon([(310, 330), (390, 300), (405, 345), (330, 365)], fill=(40, 40, 55), outline=OL, width=8)
d.rounded_rectangle([108, 64, 160, 150], 14, fill=(30, 30, 30), outline=OL, width=8)
d.ellipse([370, 140, 440, 210], fill="white", outline=OL, width=8)
for i in range(3):
    d.line([(300 - i * 14, 200 + i * 22), (350 - i * 14, 185 + i * 22)], fill="white", width=10)
stars(d, [(420, 90, 30)])
label(d, "GOLF CLUB")
save(im, "golf_club")
print("ok")
