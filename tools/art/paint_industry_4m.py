#!/usr/bin/env python3
"""Paint the Phase 4M industrial item icons (48x48 RGBA, STARLiT night palette).

Deep navy ink outline, mint/teal bioluminescence, amber industrial glow,
violet crystal accents. Drawn at 4x and downsampled for clean alpha.
Run from the project root:  python3 tools/art/paint_industry_4m.py
Writes assets/sprites/industry_4m/icon_<item>.png (idempotent).
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

OUT = "assets/sprites/industry_4m"
S = 4                      # supersample
W = 48 * S
INK = (11, 16, 32, 255)
MINT = (56, 242, 216, 255)
MINT_L = (122, 255, 234, 255)
AMBER = (255, 180, 76, 255)
AMBER_D = (255, 133, 51, 255)
VIOLET = (192, 108, 255, 255)
PINK = (255, 100, 200, 255)
STEEL = (122, 138, 170, 255)
STEEL_L = (178, 192, 220, 255)
STEEL_D = (70, 82, 112, 255)
COPPER = (214, 128, 72, 255)
COPPER_L = (246, 176, 112, 255)
GREEN = (120, 220, 120, 255)
BROWN = (120, 84, 58, 255)


def canvas():
    return Image.new("RGBA", (W, W), (0, 0, 0, 0))


def finish(img, name):
    # Ink outline: dilate the alpha and put navy behind the art.
    a = img.split()[3]
    grown = a.filter(ImageFilter.MaxFilter(2 * S + 1))
    base = Image.new("RGBA", img.size, INK)
    base.putalpha(grown.point(lambda v: 255 if v > 40 else 0))
    base.alpha_composite(img)
    out = base.resize((48, 48), Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True)
    out.save(os.path.join(OUT, "icon_%s.png" % name))


def p(v):
    return int(round(v * S))


def gear(d, cx, cy, r, teeth, col, hole=None):
    pts = []
    for i in range(teeth * 2):
        ang = math.pi * i / teeth
        rr = r if i % 2 == 0 else r * 0.78
        for k in (-0.22, 0.22):
            a2 = ang + k * math.pi / teeth
            pts.append((p(cx) + p(rr) * math.cos(a2), p(cy) + p(rr) * math.sin(a2)))
    d.polygon(pts, fill=col)
    if hole:
        d.ellipse([p(cx - hole), p(cy - hole), p(cx + hole), p(cy + hole)], fill=(0, 0, 0, 0))


def glow_dot(img, cx, cy, r, col):
    g = Image.new("RGBA", img.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(g)
    gd.ellipse([p(cx - r), p(cy - r), p(cx + r), p(cy + r)], fill=col[:3] + (150,))
    g = g.filter(ImageFilter.GaussianBlur(p(r) * 0.6))
    img.alpha_composite(g)
    d = ImageDraw.Draw(img)
    d.ellipse([p(cx - r * 0.45), p(cy - r * 0.45), p(cx + r * 0.45), p(cy + r * 0.45)], fill=(255, 255, 255, 230))


def plate(d, x0, y0, x1, y1, col, hi, lo):
    d.rounded_rectangle([p(x0), p(y0), p(x1), p(y1)], radius=p(2), fill=col)
    d.rectangle([p(x0 + 1), p(y0 + 1), p(x1 - 1), p(y0 + 3)], fill=hi)
    d.rectangle([p(x0 + 1), p(y1 - 3), p(x1 - 1), p(y1 - 1)], fill=lo)


def icon_copper_conductor():
    img = canvas()
    d = ImageDraw.Draw(img)
    for i, off in enumerate((0, 5, 10)):
        d.arc([p(8 + off), p(10), p(40 - off), p(40)], 200, 340, fill=COPPER, width=p(4))
        d.arc([p(8 + off), p(10), p(40 - off), p(40)], 210, 300, fill=COPPER_L, width=p(1.5))
    d.rectangle([p(6), p(30), p(14), p(38)], fill=STEEL)
    d.rectangle([p(34), p(30), p(42), p(38)], fill=STEEL)
    glow_dot(img, 24, 14, 3, MINT)
    finish(img, "copper_conductor")


def icon_steel_plate():
    img = canvas()
    d = ImageDraw.Draw(img)
    d.polygon([(p(6), p(20)), (p(30), p(10)), (p(42), p(22)), (p(18), p(34))], fill=STEEL)
    d.polygon([(p(6), p(20)), (p(18), p(34)), (p(18), p(39)), (p(6), p(25))], fill=STEEL_D)
    d.polygon([(p(18), p(34)), (p(42), p(22)), (p(42), p(27)), (p(18), p(39))], fill=(96, 110, 140, 255))
    d.line([(p(12), p(20)), (p(30), p(13))], fill=STEEL_L, width=p(1.5))
    for x, y in ((14, 22), (30, 16), (32, 24), (18, 29)):
        d.ellipse([p(x - 1), p(y - 1), p(x + 1), p(y + 1)], fill=STEEL_D)
    finish(img, "steel_plate")


def icon_mechanical_gear():
    img = canvas()
    d = ImageDraw.Draw(img)
    gear(d, 24, 24, 17, 10, STEEL, hole=5)
    d.ellipse([p(13), p(13), p(35), p(35)], outline=STEEL_L, width=p(2))
    glow_dot(img, 24, 24, 2.5, AMBER)
    finish(img, "mechanical_gear")


def icon_electronic_circuit():
    img = canvas()
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([p(7), p(9), p(41), p(39)], radius=p(3), fill=(36, 92, 84, 255))
    for y in (15, 22, 29, 34):
        d.line([(p(10), p(y)), (p(22), p(y)), (p(26), p(y - 4)), (p(38), p(y - 4))], fill=COPPER_L, width=p(1.2))
    d.rectangle([p(18), p(17), p(30), p(29)], fill=INK)
    d.rectangle([p(20), p(19), p(28), p(27)], fill=VIOLET)
    glow_dot(img, 24, 23, 2.5, MINT_L)
    finish(img, "electronic_circuit")


def icon_reinforced_glass():
    img = canvas()
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([p(9), p(8), p(39), p(40)], radius=p(3), fill=(120, 200, 240, 150))
    for x in (17, 24, 31):
        d.line([(p(x), p(9)), (p(x), p(39))], fill=STEEL, width=p(1.4))
    for y in (16, 24, 32):
        d.line([(p(10), p(y)), (p(38), p(y))], fill=STEEL, width=p(1.4))
    d.line([(p(12), p(30)), (p(22), p(12))], fill=(255, 255, 255, 200), width=p(2))
    d.rounded_rectangle([p(9), p(8), p(39), p(40)], radius=p(3), outline=STEEL_L, width=p(2))
    finish(img, "reinforced_glass")


def icon_motor_unit():
    img = canvas()
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([p(8), p(14), p(34), p(36)], radius=p(4), fill=STEEL_D)
    for x in range(11, 33, 4):
        d.line([(p(x), p(15)), (p(x), p(35))], fill=STEEL, width=p(1.5))
    d.rectangle([p(34), p(22), p(42), p(28)], fill=STEEL_L)
    gear(d, 41, 25, 5, 6, STEEL)
    d.rectangle([p(14), p(10), p(26), p(14)], fill=AMBER_D)
    glow_dot(img, 20, 25, 2.5, AMBER)
    finish(img, "motor_unit")


def icon_industrial_bearing():
    img = canvas()
    d = ImageDraw.Draw(img)
    d.ellipse([p(7), p(7), p(41), p(41)], fill=STEEL)
    d.ellipse([p(15), p(15), p(33), p(33)], fill=(0, 0, 0, 0))
    for i in range(8):
        a = i * math.pi / 4
        x, y = 24 + 12.5 * math.cos(a), 24 + 12.5 * math.sin(a)
        d.ellipse([p(x - 3), p(y - 3), p(x + 3), p(y + 3)], fill=STEEL_L)
    d.ellipse([p(17), p(17), p(31), p(31)], outline=STEEL_D, width=p(2))
    finish(img, "industrial_bearing")


def icon_bio_polymer():
    img = canvas()
    d = ImageDraw.Draw(img)
    d.polygon([(p(10), p(34)), (p(16), p(14)), (p(32), p(10)), (p(40), p(28)), (p(28), p(40))], fill=(80, 190, 150, 255))
    d.polygon([(p(16), p(16)), (p(30), p(12)), (p(26), p(22))], fill=(150, 240, 200, 255))
    glow_dot(img, 25, 28, 3, MINT)
    glow_dot(img, 17, 30, 1.8, GREEN)
    finish(img, "bio_polymer")


def icon_energy_capacitor():
    img = canvas()
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([p(14), p(8), p(34), p(40)], radius=p(5), fill=STEEL_D)
    d.rounded_rectangle([p(17), p(12), p(31), p(36)], radius=p(3), fill=(40, 60, 110, 255))
    d.polygon([(p(26), p(14)), (p(19), p(25)), (p(24), p(25)), (p(21), p(34)), (p(29), p(22)), (p(24), p(22))], fill=MINT_L)
    d.rectangle([p(18), p(5), p(22), p(8)], fill=COPPER)
    d.rectangle([p(26), p(5), p(30), p(8)], fill=COPPER)
    glow_dot(img, 24, 24, 4, MINT)
    finish(img, "energy_capacitor")


def icon_crystal_processor():
    img = canvas()
    d = ImageDraw.Draw(img)
    d.rectangle([p(10), p(10), p(38), p(38)], fill=INK)
    for i in range(5):
        for side in range(4):
            t = 13 + i * 5.5
            if side == 0:
                d.rectangle([p(t), p(6), p(t + 2), p(10)], fill=COPPER_L)
            elif side == 1:
                d.rectangle([p(t), p(38), p(t + 2), p(42)], fill=COPPER_L)
            elif side == 2:
                d.rectangle([p(6), p(t), p(10), p(t + 2)], fill=COPPER_L)
            else:
                d.rectangle([p(38), p(t), p(42), p(t + 2)], fill=COPPER_L)
    d.polygon([(p(24), p(13)), (p(33), p(24)), (p(24), p(35)), (p(15), p(24))], fill=VIOLET)
    d.polygon([(p(24), p(13)), (p(33), p(24)), (p(24), p(24))], fill=PINK)
    glow_dot(img, 24, 24, 4, VIOLET)
    finish(img, "crystal_processor")


def icon_advanced_composite():
    img = canvas()
    d = ImageDraw.Draw(img)
    for k, col in enumerate((STEEL_D, (80, 190, 150, 255), (120, 200, 240, 220))):
        o = k * 4
        d.polygon([(p(8), p(26 - o)), (p(28), p(16 - o)), (p(40), p(24 - o)), (p(20), p(34 - o))], fill=col)
    d.line([(p(14), p(18)), (p(30), p(10))], fill=(255, 255, 255, 180), width=p(1.5))
    glow_dot(img, 30, 16, 2, MINT_L)
    finish(img, "advanced_composite")


def icon_drone_component():
    img = canvas()
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([p(15), p(18), p(33), p(32)], radius=p(3), fill=STEEL)
    for cx, cy in ((10, 12), (38, 12), (10, 38), (38, 38)):
        d.line([(p(24), p(25)), (p(cx), p(cy))], fill=STEEL_D, width=p(2.5))
        d.ellipse([p(cx - 6), p(cy - 2.5), p(cx + 6), p(cy + 2.5)], fill=(160, 220, 240, 170))
    glow_dot(img, 24, 25, 3, MINT)
    finish(img, "drone_component")


def icon_ancient_tech_module():
    img = canvas()
    d = ImageDraw.Draw(img)
    d.regular_polygon((p(24), p(24), p(18)), 6, rotation=30, fill=(54, 40, 90, 255))
    d.regular_polygon((p(24), p(24), p(12)), 6, rotation=30, fill=(90, 60, 150, 255))
    for i in range(6):
        a = math.pi / 3 * i
        d.line([(p(24 + 12 * math.cos(a)), p(24 + 12 * math.sin(a))), (p(24 + 18 * math.cos(a)), p(24 + 18 * math.sin(a)))], fill=AMBER, width=p(1.2))
    glow_dot(img, 24, 24, 6, AMBER)
    finish(img, "ancient_tech_module")


def icon_transport_container():
    img = canvas()
    d = ImageDraw.Draw(img)
    d.polygon([(p(6), p(18)), (p(26), p(10)), (p(42), p(18)), (p(22), p(26))], fill=AMBER)
    d.polygon([(p(6), p(18)), (p(22), p(26)), (p(22), p(40)), (p(6), p(32))], fill=AMBER_D)
    d.polygon([(p(22), p(26)), (p(42), p(18)), (p(42), p(32)), (p(22), p(40))], fill=(200, 110, 40, 255))
    for t in (0.33, 0.66):
        d.line([(p(22 + 20 * t), p(26 - 8 * t)), (p(22 + 20 * t), p(40 - 8 * t))], fill=INK, width=p(1))
    d.line([(p(10), p(20)), (p(26), p(13))], fill=(255, 220, 160, 255), width=p(1.2))
    finish(img, "transport_container")


def icon_industrial_fuel():
    img = canvas()
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([p(12), p(12), p(36), p(42)], radius=p(4), fill=(70, 120, 60, 255))
    d.rectangle([p(18), p(6), p(26), p(12)], fill=STEEL)
    d.rounded_rectangle([p(15), p(20), p(33), p(36)], radius=p(2), fill=(160, 230, 90, 220))
    d.polygon([(p(24), p(22)), (p(29), p(30)), (p(24), p(34)), (p(19), p(30))], fill=AMBER)
    glow_dot(img, 24, 29, 3, GREEN)
    finish(img, "industrial_fuel")


def _drone(name, body, arms, size):
    img = canvas()
    d = ImageDraw.Draw(img)
    r = size
    for cx, cy in ((24 - r, 24 - r), (24 + r, 24 - r), (24 - r, 24 + r), (24 + r, 24 + r)):
        d.line([(p(24), p(24)), (p(cx), p(cy))], fill=STEEL_D, width=p(arms))
        d.ellipse([p(cx - 6), p(cy - 6), p(cx + 6), p(cy + 6)], fill=(150, 220, 245, 120))
        d.ellipse([p(cx - 2), p(cy - 2), p(cx + 2), p(cy + 2)], fill=STEEL_L)
    d.rounded_rectangle([p(24 - r * 0.7), p(20), p(24 + r * 0.7), p(31)], radius=p(3), fill=body)
    d.rectangle([p(19), p(31), p(29), p(36)], fill=AMBER_D)
    glow_dot(img, 24, 25, 2.5, MINT)
    finish(img, name)


ICONS = {
    "copper_conductor": icon_copper_conductor,
    "steel_plate": icon_steel_plate,
    "mechanical_gear": icon_mechanical_gear,
    "electronic_circuit": icon_electronic_circuit,
    "reinforced_glass": icon_reinforced_glass,
    "motor_unit": icon_motor_unit,
    "industrial_bearing": icon_industrial_bearing,
    "bio_polymer": icon_bio_polymer,
    "energy_capacitor": icon_energy_capacitor,
    "crystal_processor": icon_crystal_processor,
    "advanced_composite": icon_advanced_composite,
    "drone_component": icon_drone_component,
    "ancient_tech_module": icon_ancient_tech_module,
    "transport_container": icon_transport_container,
    "industrial_fuel": icon_industrial_fuel,
    "light_cargo_drone": lambda: _drone("light_cargo_drone", STEEL, 2.0, 11),
    "industrial_cargo_drone": lambda: _drone("industrial_cargo_drone", (90, 150, 190, 255), 2.6, 13),
    "heavy_transport_drone": lambda: _drone("heavy_transport_drone", (200, 130, 60, 255), 3.2, 15),
}

if __name__ == "__main__":
    for name, fn in ICONS.items():
        fn()
    print("industry_4m icons: %d" % len(ICONS))
