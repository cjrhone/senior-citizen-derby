#!/usr/bin/env python3
"""Draws the power-up icons in assets/ui/items/ (256x256 PNGs).

Simple cartoon art drawn with PIL at 2x and scaled down for smooth edges.
Run from the project root: python3 tools/make_item_icons.py
"""
from PIL import Image, ImageDraw, ImageFont
import math, os

S = 512  # drawing size; saved at 256
OUT = "assets/ui/items"
FONT = None
for f in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/System/Library/Fonts/Supplemental/Arial Bold.ttf"]:
    if os.path.exists(f):
        FONT = f
        break


def font(size):
    return ImageFont.truetype(FONT, size) if FONT else ImageFont.load_default()


def badge(bg):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([12, 12, S - 12, S - 12], 70, fill=(20, 20, 24, 255))
    d.rounded_rectangle([26, 26, S - 26, S - 26], 60, fill=bg)
    # soft top highlight
    hl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(hl).rounded_rectangle([40, 36, S - 40, S // 2 - 20], 50, fill=(255, 255, 255, 38))
    im.alpha_composite(hl)
    return im, ImageDraw.Draw(im)


def label(d, text, y=S - 92, size=58):
    f = font(size)
    w = d.textlength(text, font=f)
    d.text(((S - w) / 2, y), text, font=f, fill="white", stroke_width=7, stroke_fill=(20, 20, 24))


def save(im, name):
    im.resize((256, 256), Image.LANCZOS).save(f"{OUT}/{name}.png")


OUTLINE = (20, 20, 24, 255)

# Dentures: pink gums, chunky teeth, wide open.
im, d = badge((60, 170, 90, 255))
d.chord([96, 70, 416, 270], 180, 360, fill=(240, 120, 150), outline=OUTLINE, width=10)   # top gum
for i in range(6):
    x = 122 + i * 46
    d.rounded_rectangle([x, 168, x + 40, 232], 10, fill="white", outline=OUTLINE, width=6)
d.chord([96, 250, 416, 450], 0, 180, fill=(240, 120, 150), outline=OUTLINE, width=10)  # bottom gum
for i in range(6):
    x = 122 + i * 46
    d.rounded_rectangle([x, 290, x + 40, 352], 10, fill="white", outline=OUTLINE, width=6)
label(d, "CHOMP!", y=400, size=60)
save(im, "dentures")

# Painkillers: white pill bottle with a shield-blue capsule.
im, d = badge((60, 120, 220, 255))
d.rounded_rectangle([150, 120, 362, 430], 30, fill=(250, 248, 240), outline=OUTLINE, width=10)
d.rounded_rectangle([140, 80, 372, 140], 16, fill=(235, 80, 60), outline=OUTLINE, width=10)
d.rectangle([180, 220, 332, 340], fill=(255, 255, 255), outline=OUTLINE, width=6)
d.rectangle([243, 238, 269, 322], fill=(230, 50, 50))
d.rectangle([214, 267, 298, 293], fill=(230, 50, 50))
label(d, "PAINKILLERS", y=430, size=44)
save(im, "painkillers")

# Prune juice: purple bottle, prune on the label.
im, d = badge((120, 60, 150, 255))
d.rounded_rectangle([170, 150, 342, 440], 40, fill=(90, 30, 110), outline=OUTLINE, width=10)
d.polygon([(210, 150), (302, 150), (282, 90), (230, 90)], fill=(90, 30, 110), outline=OUTLINE)
d.rectangle([224, 60, 288, 96], fill=(240, 200, 60), outline=OUTLINE, width=8)
d.rounded_rectangle([186, 240, 326, 370], 18, fill=(250, 235, 200), outline=OUTLINE, width=6)
d.ellipse([222, 262, 292, 350], fill=(70, 20, 70), outline=OUTLINE, width=5)
d.line([(257, 262), (270, 240)], fill=(60, 140, 50), width=10)
label(d, "PRUNE JUICE", y=432, size=44)
save(im, "prune_juice")

# Chainsaw cane: wooden cane with a chain-toothed blade.
im, d = badge((210, 120, 40, 255))
d.arc([120, 60, 240, 180], 180, 360, fill=(120, 70, 30), width=26)        # crook
d.line([(240, 120), (300, 420)], fill=(120, 70, 30), width=26)
blade = [(262, 200), (360, 180), (392, 330), (300, 360)]
d.polygon(blade, fill=(200, 205, 215), outline=OUTLINE)
for t in range(9):  # teeth along the outer edge
    a = t / 8
    x = 360 + (392 - 360) * a
    y = 180 + (330 - 180) * a
    d.polygon([(x, y), (x + 26, y + 6), (x + 4, y + 18)], fill=(60, 60, 66))
d.rectangle([228, 210, 288, 280], fill=(230, 90, 30), outline=OUTLINE, width=6)  # motor
label(d, "CHAINSAW", y=420, size=54)
save(im, "chainsaw_cane")

# Prosthetic limb: chrome leg with a knee joint.
im, d = badge((70, 160, 170, 255))
metal = (205, 212, 222)
d.rounded_rectangle([206, 60, 306, 220], 30, fill=(235, 200, 170), outline=OUTLINE, width=8)  # socket
d.ellipse([222, 200, 290, 268], fill=(120, 125, 135), outline=OUTLINE, width=8)              # knee
d.rectangle([240, 260, 272, 380], fill=metal, outline=OUTLINE, width=8)                      # shin
d.polygon([(220, 380), (330, 380), (350, 420), (210, 420)], fill=(60, 60, 66), outline=OUTLINE)  # foot
d.line([(252, 270), (252, 370)], fill=(255, 255, 255), width=6)
label(d, "PROSTHETIC", y=428, size=48)
save(im, "prosthetic")

# Airborne: fizzing tablet with a shockwave burst.
im, d = badge((90, 190, 240, 255))
cx, cy = 256, 230
pts = []
for i in range(24):
    r = 170 if i % 2 == 0 else 120
    a = i / 24 * math.tau
    pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
d.polygon(pts, fill=(255, 230, 90), outline=OUTLINE)
d.ellipse([cx - 82, cy - 82, cx + 82, cy + 82], fill=(250, 250, 250), outline=OUTLINE, width=10)
d.line([(cx - 60, cy), (cx + 60, cy)], fill=(180, 180, 190), width=10)
for bx, by, r in [(150, 110, 16), (370, 120, 12), (390, 330, 18), (120, 340, 12), (300, 70, 10)]:
    d.ellipse([bx - r, by - r, bx + r, by + r], outline="white", width=6)
label(d, "AIRBORNE", y=420, size=54)
save(im, "airborne")

# Power-hit marker shown over a racer's head while Prune Juice is charged.
im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
pts = []
for i in range(20):
    r = 240 if i % 2 == 0 else 160
    a = i / 20 * math.tau - math.pi / 2
    pts.append((256 + r * math.cos(a), 256 + r * math.sin(a)))
d.polygon(pts, fill=(255, 90, 30), outline=OUTLINE)
# fist
d.rounded_rectangle([156, 190, 356, 330], 40, fill=(245, 200, 160), outline=OUTLINE, width=10)
for i in range(3):
    x = 196 + i * 50
    d.line([(x, 196), (x, 250)], fill=OUTLINE, width=8)
d.rounded_rectangle([186, 300, 326, 380], 24, fill=(120, 60, 150), outline=OUTLINE, width=10)  # cuff
label(d, "POW", y=80, size=78)
save(im, "power_hit")
# Nitro Tank: a green oxygen-style tank with a rocket flame out the bottom.
im, d = badge((230, 80, 60, 255))
d.polygon([(206, 330), (306, 330), (256, 470)], fill=(255, 200, 60), outline=OUTLINE)
d.polygon([(226, 330), (286, 330), (256, 420)], fill=(255, 245, 180))
d.rounded_rectangle([186, 110, 326, 340], 60, fill=(80, 190, 110), outline=OUTLINE, width=10)
d.rectangle([226, 70, 286, 112], fill=(190, 190, 200), outline=OUTLINE, width=8)
d.rectangle([206, 56, 306, 80], fill=(150, 150, 160), outline=OUTLINE, width=8)
d.rounded_rectangle([200, 190, 312, 250], 12, fill="white", outline=OUTLINE, width=6)
f = font(50)
w = d.textlength("N2O", font=f)
d.text(((S - w) / 2, 194), "N2O", font=f, fill=(30, 30, 40))
label(d, "NITRO", y=400, size=60)
save(im, "nitro")
print("ok")
