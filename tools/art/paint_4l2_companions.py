#!/usr/bin/env python3
"""STARLiT Phase 4L-II art: habitat module sprites and branch-form creature sprites.

Run from the project root:  python3 tools/art/paint_4l2_companions.py

Writes
  assets/sprites/outpost/habitat_<module>.png (+ _glow.png)   96x96, night palette
  assets/sprites/companions_4l2/<form_id>.png                  one per branch tier

Branch forms are painted on top of each species' existing night sprite
(sources untouched): the body is recoloured toward the branch palette and
gets branch gear drawn over it -- COMBAT: dark armour plates and spikes,
WORKER: amber harness, pack and tool, EXPLORATION: cyan crest, fins and a
lantern. Tier 2 is larger with more gear and a rim glow.
"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFilter, ImageChops

ROOT = os.getcwd()
OUT_HAB = os.path.join(ROOT, "assets/sprites/outpost")
OUT_FORM = os.path.join(ROOT, "assets/sprites/companions_4l2")
NIGHT = "assets/sprites/starlit_night/"
UG = "assets/sprites/underground_4k/"
BASE = {
    "moss_shellback": NIGHT + "uw_shellback.png",
    "shard_strider": NIGHT + "crystal_guardian_calm.png",
    "lantern_stalker": NIGHT + "uw_lantern_stalker_calm.png",
    "prism_crawler": UG + "creature_prism_crawler.png",
    "root_weaver": UG + "creature_root_weaver.png",
    "hollow_grazer": UG + "creature_hollow_grazer.png",
}

OUT = (16, 20, 32, 255)
STEEL_D = (46, 56, 76, 255)
STEEL_M = (76, 92, 118, 255)
STEEL_H = (130, 150, 182, 255)
WOOD_D = (62, 44, 40, 255)
WOOD_M = (104, 74, 58, 255)
WOOD_H = (150, 112, 82, 255)
LEAF_D = (38, 124, 116, 255)
LEAF_M = (64, 186, 164, 255)
LEAF_H = (118, 244, 208, 255)
AMBER = (255, 178, 56, 255)
AMBER_H = (255, 232, 148, 255)
MINT = (92, 245, 204, 255)
CYAN = (88, 214, 255, 255)
PINK = (255, 132, 196, 255)
RED = (255, 96, 92, 255)
SHADOW = (10, 14, 24, 120)

BRANCH = {
    "combat": {"tint": (255, 112, 104), "gear": (58, 62, 84, 255), "gear_hi": (150, 160, 190, 255), "glow": (255, 104, 96, 230)},
    "worker": {"tint": (255, 196, 92), "gear": (128, 84, 46, 255), "gear_hi": (255, 196, 96, 255), "glow": (255, 184, 64, 230)},
    "exploration": {"tint": (96, 220, 255), "gear": (40, 92, 120, 255), "gear_hi": (140, 236, 255, 255), "glow": (96, 232, 255, 230)},
}


# --- habitat modules -------------------------------------------------------------------------

def _base(d: ImageDraw.ImageDraw, w=96):
    d.ellipse((10, 76, w - 10, 92), fill=SHADOW)


def _plate(d, x0, y0, x1, y1, fill, hi, outline=OUT):
    d.rounded_rectangle((x0, y0, x1, y1), radius=4, fill=fill, outline=outline, width=2)
    d.line((x0 + 3, y0 + 3, x1 - 3, y0 + 3), fill=hi, width=1)


def hab_feeding(d, g):
    _base(d)
    _plate(d, 16, 52, 80, 82, WOOD_M, WOOD_H)
    d.rectangle((20, 46, 76, 56), fill=STEEL_M, outline=OUT, width=2)
    for i, c in enumerate([(255, 210, 80, 255), (120, 240, 170, 255), (255, 150, 90, 255), (200, 140, 255, 255)]):
        x = 24 + i * 13
        d.ellipse((x, 38, x + 11, 50), fill=c, outline=OUT, width=2)
    d.rectangle((44, 18, 52, 46), fill=STEEL_D, outline=OUT, width=2)
    d.polygon([(34, 14), (62, 14), (56, 24), (40, 24)], fill=STEEL_M, outline=OUT)
    g.ellipse((20, 34, 76, 56), fill=(255, 210, 90, 120))


def hab_rest(d, g):
    d.ellipse((6, 60, 90, 92), fill=SHADOW)
    d.ellipse((8, 54, 88, 86), fill=(44, 72, 96, 255), outline=OUT, width=2)
    d.ellipse((16, 58, 80, 80), fill=(70, 120, 150, 255))
    d.ellipse((24, 62, 72, 76), fill=(120, 196, 220, 255))
    for a in range(0, 360, 45):
        x = 48 + 34 * math.cos(math.radians(a))
        y = 70 + 12 * math.sin(math.radians(a))
        d.ellipse((x - 2, y - 2, x + 2, y + 2), fill=MINT)
    g.ellipse((14, 52, 82, 86), fill=(110, 210, 255, 110))


def hab_habitat(d, g):
    _base(d)
    d.polygon([(12, 50), (48, 20), (84, 50)], fill=LEAF_D, outline=OUT)
    d.polygon([(20, 50), (48, 28), (76, 50)], fill=LEAF_M)
    d.rectangle((18, 48, 78, 84), fill=WOOD_M, outline=OUT, width=2)
    d.rectangle((38, 60, 58, 84), fill=(24, 30, 44, 255), outline=OUT, width=2)
    for x in (24, 66):
        d.rectangle((x - 4, 56, x + 4, 66), fill=AMBER_H, outline=OUT, width=1)
        g.rectangle((x - 6, 54, x + 6, 68), fill=(255, 210, 100, 170))
    for i in range(5):
        d.ellipse((14 + i * 15, 18 + (i % 2) * 6, 24 + i * 15, 28 + (i % 2) * 6), fill=LEAF_H)
    g.rectangle((40, 62, 56, 84), fill=(120, 255, 200, 90))


def hab_breeding(d, g):
    _base(d)
    d.ellipse((14, 32, 82, 86), fill=(60, 44, 78, 255), outline=OUT, width=2)
    d.ellipse((22, 40, 74, 80), fill=(96, 70, 120, 255))
    for x, y in ((36, 54), (52, 58), (44, 46)):
        d.ellipse((x - 7, y - 9, x + 7, y + 9), fill=(255, 226, 238, 255), outline=OUT, width=2)
        d.ellipse((x - 3, y - 4, x + 1, y), fill=PINK)
    d.polygon([(44, 16), (50, 26), (38, 26)], fill=PINK, outline=OUT)
    g.ellipse((20, 36, 76, 82), fill=(255, 140, 210, 130))


def hab_incubator(d, g):
    _base(d)
    _plate(d, 20, 62, 76, 84, STEEL_M, STEEL_H)
    d.ellipse((22, 18, 74, 70), fill=(36, 58, 80, 255), outline=OUT, width=3)
    d.ellipse((30, 26, 66, 62), fill=(70, 130, 160, 200))
    d.ellipse((40, 32, 56, 54), fill=(255, 236, 200, 255), outline=OUT, width=2)
    d.rectangle((24, 66, 34, 76), fill=CYAN, outline=OUT, width=1)
    d.rectangle((62, 66, 72, 76), fill=(255, 120, 70, 255), outline=OUT, width=1)
    g.ellipse((26, 22, 70, 66), fill=(255, 210, 120, 140))
    g.rectangle((22, 64, 36, 78), fill=(90, 220, 255, 150))
    g.rectangle((60, 64, 74, 78), fill=(255, 130, 80, 150))


def hab_medical(d, g):
    _base(d)
    _plate(d, 14, 44, 82, 84, (210, 222, 236, 255), (255, 255, 255, 255))
    d.rectangle((40, 50, 56, 78), fill=RED)
    d.rectangle((34, 56, 62, 72), fill=RED)
    d.rectangle((26, 24, 70, 44), fill=STEEL_D, outline=OUT, width=2)
    d.line((30, 34, 38, 34, 42, 28, 47, 40, 52, 30, 56, 34, 66, 34), fill=MINT, width=2)
    g.rectangle((26, 22, 70, 46), fill=(110, 255, 210, 120))
    g.rectangle((32, 48, 64, 80), fill=(255, 120, 120, 110))


HABITATS = {
    "feeding_station": hab_feeding, "companion_rest_pad": hab_rest, "creature_habitat": hab_habitat,
    "breeding_habitat": hab_breeding, "advanced_incubator": hab_incubator, "creature_medical_station": hab_medical,
}


def paint_habitats():
    os.makedirs(OUT_HAB, exist_ok=True)
    for mid, fn in HABITATS.items():
        im = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        gl = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        fn(ImageDraw.Draw(im), ImageDraw.Draw(gl))
        gl = gl.filter(ImageFilter.GaussianBlur(4))
        im.save(os.path.join(OUT_HAB, "habitat_%s.png" % mid))
        gl.save(os.path.join(OUT_HAB, "habitat_%s_glow.png" % mid))


# --- branch forms ----------------------------------------------------------------------------

def _tint(src: Image.Image, rgb, amount: float) -> Image.Image:
    """Multiply-blend toward a branch colour, keeping the painted shading."""
    r, g, b, a = src.split()
    overlay = Image.new("RGB", src.size, rgb)
    mixed = ImageChops.multiply(Image.merge("RGB", (r, g, b)), overlay)
    mixed = Image.blend(Image.merge("RGB", (r, g, b)), mixed, amount)
    lift = Image.blend(mixed, Image.new("RGB", src.size, rgb), amount * 0.18)
    out = lift.convert("RGBA")
    out.putalpha(a)
    return out


def _bbox(im):
    box = im.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
    return box or (0, 0, im.width, im.height)


def _gear(d, box, branch, tier, pal):
    x0, y0, x1, y1 = box
    w = x1 - x0
    h = y1 - y0
    cx = (x0 + x1) / 2
    top = y0 + h * 0.18
    if branch == "combat":
        n = 3 + tier * 2
        for i in range(n):
            x = x0 + w * (0.2 + 0.6 * i / max(1, n - 1))
            s = 5 + tier * 2
            d.polygon([(x - s, top + 6), (x, top - s - 4), (x + s, top + 6)], fill=pal["gear"], outline=OUT)
            d.line((x - 1, top - s, x + 1, top + 3), fill=pal["gear_hi"], width=1)
        d.rounded_rectangle((x0 + w * 0.18, top + 4, x1 - w * 0.18, top + 12 + tier * 3), radius=3, fill=pal["gear"], outline=OUT, width=2)
        if tier == 2:
            d.ellipse((cx - 5, top + 4, cx + 5, top + 14), fill=RED, outline=OUT)
    elif branch == "worker":
        d.rounded_rectangle((x0 + w * 0.22, top + 2, x1 - w * 0.22, top + 10), radius=2, fill=pal["gear"], outline=OUT, width=2)
        px0 = x0 + w * 0.30
        d.rounded_rectangle((px0, top - 14 - tier * 4, px0 + w * 0.32, top + 4), radius=3, fill=WOOD_M, outline=OUT, width=2)
        d.line((px0 + 3, top - 8 - tier * 4, px0 + w * 0.32 - 3, top - 8 - tier * 4), fill=WOOD_H, width=2)
        hx = x1 - w * 0.22
        d.line((hx, top - 16 - tier * 4, hx, top + 6), fill=WOOD_D, width=3)
        d.polygon([(hx - 9, top - 16 - tier * 4), (hx + 9, top - 12 - tier * 4), (hx, top - 20 - tier * 4)], fill=STEEL_H, outline=OUT)
        if tier == 2:
            d.ellipse((px0 + 4, top - 30, px0 + 14, top - 20), fill=AMBER, outline=OUT)
    else:
        for i in range(2 + tier):
            x = x0 + w * (0.25 + 0.18 * i)
            d.polygon([(x, top + 6), (x + 6, top - 10 - tier * 3), (x + 12, top + 6)], fill=pal["gear"], outline=OUT)
            d.line((x + 6, top - 8, x + 6, top + 4), fill=pal["gear_hi"], width=1)
        lx = x1 - w * 0.16
        d.line((lx, top + 4, lx, top - 18 - tier * 3), fill=STEEL_D, width=2)
        d.ellipse((lx - 6, top - 30 - tier * 3, lx + 6, top - 18 - tier * 3), fill=(220, 250, 255, 255), outline=OUT, width=2)
    return (cx, top)


def paint_form(sid: str, branch: str, tier: int, form_id: str):
    src = Image.open(os.path.join(ROOT, BASE[sid])).convert("RGBA")
    pal = BRANCH[branch]
    body = _tint(src, pal["tint"], 0.42 if tier == 1 else 0.55)
    scale = 1.0 if tier == 1 else 1.12
    bw, bh = int(body.width * scale), int(body.height * scale)
    body = body.resize((bw, bh), Image.LANCZOS)
    W = max(128, bw + 24)
    H = max(128, bh + 40)
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ox = (W - bw) // 2
    oy = H - bh - 4
    # Rim glow behind the body on tier 2.
    if tier == 2:
        a = body.getchannel("A").filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(3))
        rim = Image.new("RGBA", body.size, pal["glow"])
        rim.putalpha(a.point(lambda v: int(v * 0.7)))
        canvas.alpha_composite(rim, (ox, oy))
    canvas.alpha_composite(body, (ox, oy))
    bx0, by0, bx1, by1 = _bbox(body)
    d = ImageDraw.Draw(canvas)
    cx, top = _gear(d, (ox + bx0, oy + by0, ox + bx1, oy + by1), branch, tier, pal)
    if branch == "exploration":
        lamp = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        ImageDraw.Draw(lamp).ellipse((ox + bx1 - (bx1 - bx0) * 0.16 - 12, top - 36 - tier * 3, ox + bx1 - (bx1 - bx0) * 0.16 + 12, top - 12 - tier * 3), fill=pal["glow"])
        lamp = lamp.filter(ImageFilter.GaussianBlur(5))
        canvas = Image.alpha_composite(lamp, canvas)
    os.makedirs(OUT_FORM, exist_ok=True)
    canvas.save(os.path.join(OUT_FORM, form_id + ".png"))


def paint_forms():
    data = json.load(open(os.path.join(ROOT, "data/definitions/creatures_4l.json")))
    n = 0
    for sid, s in data["species"].items():
        tree = s.get("evolution_tree") if isinstance(s, dict) else None
        if not tree:
            continue
        for branch, tiers in tree.items():
            for i, t in enumerate(tiers):
                paint_form(sid, branch, i + 1, t["form_id"])
                n += 1
    return n


if __name__ == "__main__":
    paint_habitats()
    print("habitats: %d (+glow)" % len(HABITATS))
    print("forms: %d" % paint_forms())
