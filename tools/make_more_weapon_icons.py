#!/usr/bin/env python3
"""Weapon badges for the crutches, elliptical, mower and bicycle racers,
same style as tools/make_new_weapon_icons.py.
  assets/ui/weapons/crutch.png, power_kick.png, mower_blade.png, bike_pump.png
Run from the project root: python3 tools/make_more_weapon_icons.py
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


def swoosh(d, box, a0, a1, n=3):
    x0, y0, x1, y1 = box
    for i in range(n):
        d.arc([x0 - i * 24, y0 - i * 24, x1 + i * 24, y1 + i * 24], a0, a1, fill="white", width=10)


# Clyde: a crutch swung round, with a whoosh.
im, d = badge((60, 140, 150))
top, grip, tip = (130, 110), (230, 230), (390, 400)
tube(d, top, grip, 20)
tube(d, (top[0] + 34, top[1] - 24), (grip[0] + 20, grip[1] - 14), 14)
tube(d, grip, tip, 20)
d.rounded_rectangle([top[0] - 60, top[1] - 34, top[0] + 46, top[1] + 10], 18, fill=(50, 50, 56), outline=OL, width=8)
d.line([(grip[0] - 30, grip[1] + 26), (grip[0] + 34, grip[1] - 30)], fill=OL, width=36)
d.line([(grip[0] - 30, grip[1] + 26), (grip[0] + 34, grip[1] - 30)], fill=(50, 50, 56), width=22)
d.ellipse([tip[0] - 24, tip[1] - 24, tip[0] + 24, tip[1] + 24], fill=(40, 40, 40), outline=OL, width=8)
swoosh(d, [120, 60, 420, 360], 300, 350)
stars(d, [(430, 140, 40), (380, 70, 22)])
label(d, "CRUTCH WHACK", 48)
save(im, "crutch")

# Elaine: a sneaker mid-kick with speed lines.
im, d = badge((215, 70, 140))
shoe = [(150, 300), (170, 210), (250, 200), (290, 240), (400, 270), (420, 320), (400, 345), (160, 345)]
d.polygon(shoe, fill=(245, 245, 250), outline=OL, width=10)
d.polygon([(160, 330), (400, 330), (420, 320), (400, 352), (160, 352)], fill=(60, 210, 230), outline=OL, width=8)
for x in (230, 265, 300):
    d.line([(x, 220 + (x - 230) // 3), (x + 22, 250 + (x - 230) // 3)], fill=OL, width=8)
for i, y in enumerate((200, 260, 320)):
    d.line([(50, y), (125 - i * 10, y)], fill="white", width=14)
stars(d, [(440, 190, 46), (380, 120, 24)])
label(d, "POWER KICKS")
save(im, "power_kick")

# Merle: a spinning mower blade with flying grass.
im, d = badge((60, 140, 60))
cx, cy = S // 2, 220
for k in range(2):
    a = math.radians(20 + k * 90)
    ca, sa = math.cos(a), math.sin(a)
    pts = [(cx + ca * 170 - sa * 24, cy + sa * 170 + ca * 24), (cx + ca * 170 + sa * 24, cy + sa * 170 - ca * 24),
           (cx - ca * 170 + sa * 24, cy - sa * 170 - ca * 24), (cx - ca * 170 - sa * 24, cy - sa * 170 + ca * 24)]
    d.polygon(pts, fill=(205, 210, 220), outline=OL, width=8)
d.ellipse([cx - 34, cy - 34, cx + 34, cy + 34], fill=(240, 200, 40), outline=OL, width=8)
swoosh(d, [cx - 200, cy - 200, cx + 200, cy + 200], 200, 260, 2)
swoosh(d, [cx - 200, cy - 200, cx + 200, cy + 200], 20, 80, 2)
for gx, gy, r in ((80, 360, 0.4), (130, 390, -0.3), (420, 370, 0.6), (380, 400, -0.5), (60, 120, 0.2)):
    d.line([(gx, gy), (gx + 30 * math.cos(r), gy - 30 * math.sin(r) - 20)], fill=(140, 230, 80), width=12)
label(d, "MOWER BLADE", 50)
save(im, "mower_blade")

# Cyril: a red bike pump swung like a bat.
im, d = badge((40, 100, 200))
a0, a1 = (130, 380), (360, 150)
tube(d, a0, a1, 44, (220, 40, 40))
d.line([(a0[0] - 40, a0[1] - 40), (a0[0] + 40, a0[1] + 40)], fill=OL, width=40)
d.line([(a0[0] - 40, a0[1] - 40), (a0[0] + 40, a0[1] + 40)], fill=(40, 40, 40), width=26)
tube(d, a1, (400, 110), 12, (40, 40, 40))
swoosh(d, [140, 60, 460, 380], 250, 320)
stars(d, [(430, 300, 40), (350, 360, 22)])
label(d, "BIKE PUMP")
save(im, "bike_pump")
print("wrote crutch, power_kick, mower_blade, bike_pump")
