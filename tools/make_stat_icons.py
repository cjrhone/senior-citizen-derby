#!/usr/bin/env python3
"""Draws the character select icons:
  assets/ui/stats/<stat>.png    (128x128, one per RacerStats stat)
  assets/ui/weapons/<id>.png    (256x256 badges, one per racer weapon)

Same cartoon style as tools/make_item_icons.py: PIL at 2x, scaled down.
Run from the project root: python3 tools/make_stat_icons.py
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


def font(size):
    return ImageFont.truetype(FONT, size) if FONT else ImageFont.load_default()


def canvas(s):
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def poly_thick(d, pts, fill, width=10):
    d.polygon(pts, fill=fill, outline=OL, width=width)


# ------------------------------------------------------------------ stats
S = 256
os.makedirs("assets/ui/stats", exist_ok=True)


def save_stat(im, name):
    im.resize((128, 128), Image.LANCZOS).save(f"assets/ui/stats/{name}.png")


def fist(d, cx, cy, r, col=(255, 205, 160)):
    # Chunky cartoon fist: palm block + four knuckles + thumb.
    d.rounded_rectangle([cx - r, cy - r * 0.55, cx + r, cy + r], int(r * 0.35), fill=col, outline=OL, width=10)
    kw = (2 * r) / 4
    for i in range(4):
        x = cx - r + i * kw
        d.rounded_rectangle([x, cy - r, x + kw, cy - r * 0.2], int(kw * 0.4), fill=col, outline=OL, width=8)
    d.rounded_rectangle([cx - r * 0.95, cy + r * 0.05, cx + r * 0.35, cy + r * 0.5], int(r * 0.2), fill=col, outline=OL, width=8)


# Attack speed: fist with speed lines.
im, d = canvas(S)
for i, y in enumerate((80, 128, 176)):
    d.line([(14, y), (92 - i * 10, y)], fill=(255, 255, 255, 255), width=14)
fist(d, 165, 135, 62)
save_stat(im, "attack_speed")

# Attack power: POW burst.
im, d = canvas(S)
pts = []
for k in range(16):
    a = math.radians(k * 22.5 - 90)
    r = 120 if k % 2 == 0 else 72
    pts.append((128 + r * math.cos(a), 128 + r * math.sin(a)))
poly_thick(d, pts, (255, 70, 50))
inner = [(128 + (0.62 if k % 2 == 0 else 0.6) * (p[0] - 128), 128 + (0.62 if k % 2 == 0 else 0.6) * (p[1] - 128)) for k, p in enumerate(pts)]
d.polygon(inner, fill=GOLD)
f = font(62)
w = d.textlength("POW", font=f)
d.text(((S - w) / 2, 92), "POW", font=f, fill="white", stroke_width=7, stroke_fill=OL)
save_stat(im, "attack_power")

# Endurance: a bandaged bone.
im, d = canvas(S)
bone = (245, 240, 225)
for cx, cy in ((58, 58), (88, 36), (198, 220), (220, 190)):
    d.ellipse([cx - 34, cy - 34, cx + 34, cy + 34], fill=bone, outline=OL, width=10)
poly_thick(d, [(60, 90), (90, 60), (200, 170), (170, 200)], bone)
for cx, cy in ((58, 58), (88, 36), (198, 220), (220, 190)):
    d.ellipse([cx - 24, cy - 24, cx + 24, cy + 24], fill=bone)
poly_thick(d, [(104, 150), (150, 104), (172, 126), (126, 172)], (235, 90, 90))
save_stat(im, "endurance")

# Reach: double-headed arrow.
im, d = canvas(S)
y = 128
poly_thick(d, [(20, y), (80, y - 56), (80, y - 22), (176, y - 22), (176, y - 56), (236, y),
               (176, y + 56), (176, y + 22), (80, y + 22), (80, y + 56)], (90, 200, 255))
save_stat(im, "reach")

# Speed: speedometer with the needle pinned.
im, d = canvas(S)
d.pieslice([20, 40, 236, 256], 180, 360, fill=(250, 250, 250), outline=OL, width=12)
d.pieslice([20, 40, 236, 256], 300, 360, fill=(235, 70, 60))
d.arc([20, 40, 236, 256], 180, 360, fill=OL, width=12)
for a in range(180, 361, 30):
    r = math.radians(a)
    d.line([(128 + 92 * math.cos(r), 148 + 92 * math.sin(r)), (128 + 74 * math.cos(r), 148 + 74 * math.sin(r))], fill=OL, width=8)
r = math.radians(320)
d.line([(128, 148), (128 + 88 * math.cos(r), 148 + 88 * math.sin(r))], fill=OL, width=14)
d.ellipse([110, 130, 146, 166], fill=OL)
d.line([(14, 160), (242, 160)], fill=OL, width=12)
save_stat(im, "speed")

# Handling: steering wheel.
im, d = canvas(S)
d.ellipse([22, 22, 234, 234], fill=(60, 60, 66), outline=OL, width=10)
d.ellipse([52, 52, 204, 204], fill=(0, 0, 0, 0), outline=OL, width=10)
d.ellipse([60, 60, 196, 196], fill=(0, 0, 0, 0))
im2 = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d2 = ImageDraw.Draw(im2)
d2.ellipse([22, 22, 234, 234], fill=(70, 70, 78), outline=OL, width=10)
d2.ellipse([54, 54, 202, 202], fill=(0, 0, 0, 0), outline=OL, width=10)
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).ellipse([60, 60, 196, 196], fill=255)
im2.paste((0, 0, 0, 0), (0, 0), mask)
d2 = ImageDraw.Draw(im2)
for a in (90, 210, 330):
    r = math.radians(a)
    d2.line([(128, 128), (128 + 80 * math.cos(r), 128 + 80 * math.sin(r))], fill=OL, width=26)
    d2.line([(128, 128), (128 + 80 * math.cos(r), 128 + 80 * math.sin(r))], fill=(170, 170, 180), width=12)
d2.ellipse([98, 98, 158, 158], fill=GOLD, outline=OL, width=10)
save_stat(im2, "handling")

# Nitro: flame.
im, d = canvas(S)
outer = [(128, 10), (176, 80), (210, 70), (220, 150), (200, 220), (128, 248), (56, 220), (36, 150), (60, 96), (86, 120), (100, 60)]
poly_thick(d, outer, (255, 120, 30))
inner = [(128, 90), (160, 150), (170, 200), (128, 226), (86, 200), (96, 150), (112, 160)]
d.polygon(inner, fill=(255, 225, 80))
save_stat(im, "nitro")

# Heft: kettlebell.
im, d = canvas(S)
d.arc([64, 14, 192, 142], 180, 360, fill=OL, width=36)
d.arc([64, 14, 192, 142], 180, 360, fill=(90, 90, 100), width=18)
d.line([(70, 78), (70, 120)], fill=OL, width=36)
d.line([(186, 78), (186, 120)], fill=OL, width=36)
d.ellipse([30, 90, 226, 250], fill=(70, 70, 80), outline=OL, width=12)
d.ellipse([60, 110, 120, 150], fill=(130, 130, 140))
f = font(70)
w = d.textlength("KG", font=f)
d.text(((S - w) / 2, 150), "KG", font=f, fill="white", stroke_width=6, stroke_fill=OL)
save_stat(im, "heft")


# ---------------------------------------------------------------- weapons
S = 512
os.makedirs("assets/ui/weapons", exist_ok=True)


def badge(bg):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([12, 12, S - 12, S - 12], 70, fill=OL)
    d.rounded_rectangle([26, 26, S - 26, S - 26], 60, fill=bg)
    hl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(hl).rounded_rectangle([40, 36, S - 40, S // 2 - 20], 50, fill=(255, 255, 255, 38))
    im.alpha_composite(hl)
    return im, ImageDraw.Draw(im)


def save_weapon(im, name):
    im.resize((256, 256), Image.LANCZOS).save(f"assets/ui/weapons/{name}.png")


def boot(d, x, y, s, col=(120, 70, 40)):
    # Orthopaedic shoe, toe pointing right.
    poly_thick(d, [(x, y), (x + 70 * s, y), (x + 80 * s, y + 90 * s), (x + 190 * s, y + 120 * s),
                   (x + 200 * s, y + 170 * s), (x - 10 * s, y + 170 * s)], col, 12)
    d.rectangle([x - 10 * s, y + 150 * s, x + 200 * s, y + 170 * s], fill=(40, 30, 25))
    for i in range(3):
        d.line([(x + 60 * s + i * 22 * s, y + 70 * s + i * 8 * s), (x + 90 * s + i * 22 * s, y + 60 * s + i * 8 * s)], fill="white", width=8)


def stars(d, pts):
    for cx, cy, r in pts:
        p = []
        for k in range(10):
            a = math.radians(-90 + k * 36)
            rr = r if k % 2 == 0 else r * 0.45
            p.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
        d.polygon(p, fill=GOLD, outline=OL, width=6)


def weapon_label(d, text, size=56):
    f = font(size)
    w = d.textlength(text, font=f)
    d.text(((S - w) / 2, S - 104), text, font=f, fill="white", stroke_width=7, stroke_fill=OL)


# Fred: knuckle sandwich (fists) plus the odd boot.
im, d = badge((200, 70, 60))
fist(d, 200, 200, 110)
boot(d, 300, 190, 0.85, (90, 60, 140))
stars(d, [(380, 110, 40), (110, 330, 28)])
weapon_label(d, "FISTS & BOOTS", 50)
save_weapon(im, "fists")

# Gail: soup cans.
im, d = badge((70, 130, 200))
for i, (cx, cy, rot) in enumerate(((190, 230, 0), (320, 200, -0.3))):
    can = Image.new("RGBA", (200, 260), (0, 0, 0, 0))
    cd = ImageDraw.Draw(can)
    cd.rounded_rectangle([10, 20, 190, 240], 16, fill=(225, 225, 230), outline=OL, width=10)
    cd.rectangle([16, 80, 184, 190], fill=(215, 40, 40))
    cd.ellipse([10, 4, 190, 44], fill=(200, 200, 208), outline=OL, width=10)
    f = font(40)
    tw = cd.textlength("SOUP", font=f)
    cd.text(((200 - tw) / 2, 112), "SOUP", font=f, fill="white", stroke_width=4, stroke_fill=OL)
    can = can.rotate(math.degrees(rot), expand=True, resample=Image.BICUBIC)
    im.alpha_composite(can, (int(cx - can.width / 2), int(cy - can.height / 2)))
d = ImageDraw.Draw(im)
weapon_label(d, "SOUP CANS")
save_weapon(im, "soup_cans")

# Gary: IV pole lance, levelled diagonally with its bag sloshing.
im, d = badge((60, 160, 150))
a = math.radians(-30)
ux, uy = math.cos(a), math.sin(a)
x0, y0, x1, y1 = 60, 380, 460, 380 + 400 * math.tan(a)
d.line([(x0, y0), (x1, y1)], fill=OL, width=30)
d.line([(x0, y0), (x1, y1)], fill=(200, 205, 215), width=16)
tip = [(x1 + 34 * ux, y1 + 34 * uy), (x1 - 14 * uy, y1 + 14 * ux), (x1 + 14 * uy, y1 - 14 * ux)]
d.polygon(tip, fill=OL)
# hand guard (the wheeled base) near the grip
gx, gy = x0 + 110 * ux, y0 + 110 * uy
d.line([(gx - 60 * uy, gy + 60 * ux), (gx + 60 * uy, gy - 60 * ux)], fill=OL, width=16)
for s_ in (-1, 1):
    d.ellipse([gx + s_ * 62 * -uy - 14, gy + s_ * 62 * ux - 14, gx + s_ * 62 * -uy + 14, gy + s_ * 62 * ux + 14], fill=OL)
# bag hanging off the crossbar
bx, by = x0 + 300 * ux, y0 + 300 * uy
d.line([(bx, by), (bx, by + 40)], fill=OL, width=8)
d.rounded_rectangle([bx - 36, by + 40, bx + 36, by + 140], 16, fill=(230, 245, 255, 255), outline=OL, width=8)
d.rectangle([bx - 28, by + 90, bx + 28, by + 132], fill=(240, 210, 50))
weapon_label(d, "IV POLE LANCE", 52)
save_weapon(im, "iv_lance")

# Stan: lunging fists and kicks.
im, d = badge((215, 140, 40))
boot(d, 70, 170, 1.15, (60, 60, 70))
fist(d, 360, 190, 80)
for i, y in enumerate((120, 160, 200)):
    d.line([(250, y), (290 - i * 8, y)], fill="white", width=12)
weapon_label(d, "FISTS & KICKS", 50)
save_weapon(im, "kicks")
# Stan: grabby hands yanking a leg.
im, d = badge((170, 90, 180))
leg = (255, 205, 160)
poly_thick(d, [(120, 300), (330, 150), (365, 195), (160, 345)], leg)          # shin
poly_thick(d, [(330, 150), (400, 110), (430, 140), (365, 195)], (90, 60, 140))  # shoe
for cx, cy, flip in ((190, 230, 1), (290, 290, -1)):
    # open hand clamped on: palm + fingers wrapping over the leg
    d.rounded_rectangle([cx - 52, cy - 40, cx + 52, cy + 40], 22, fill=leg, outline=OL, width=10)
    for i in range(4):
        x = cx - 50 + i * 26
        d.rounded_rectangle([x, cy - 40 - 50 * flip if flip > 0 else cy + 30, x + 24, cy - 30 if flip > 0 else cy + 40 + 50], 10, fill=leg, outline=OL, width=7)
for i, (x0, y0, x1, y1) in enumerate(((70, 200, 110, 230), (60, 260, 105, 270), (420, 280, 460, 300))):
    d.line([(x0, y0), (x1, y1)], fill="white", width=10)
weapon_label(d, "GRABBY HANDS", 52)
save_weapon(im, "grab")
print("ok")
