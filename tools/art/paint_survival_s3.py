#!/usr/bin/env python3
"""Sprint 3 semi-pixel item icons (pure Pillow, deterministic): crops, seeds, water, wildlife drops,
cooked meals and the three new base utilities. Run from the project root:

    python3 tools/art/paint_survival_s3.py

Writes assets/sprites/survival_s3/icon_<id>.png (48x48 RGBA, same size as resources_4j icons) and
assets/sprites/survival_s3/util_<id>.png (32x32, like the 4S utility icons). Drawn at 4x and reduced with
LANCZOS; colours are saturated (no near-white fringe, no baked background) so tools/art/asset_audit_4u.py passes.
"""
import math
import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "sprites", "survival_s3")
SS = 4  # supersample

INK = (18, 22, 40, 255)


def canvas(size):
    im = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def px(v, size):
    return v * size * SS / 48.0


def ell(d, size, box, fill, outline=INK, w=1.2):
    d.ellipse([px(box[0], size), px(box[1], size), px(box[2], size), px(box[3], size)], fill=fill, outline=outline,
              width=int(max(1, round(w * SS))))


def poly(d, size, pts, fill, outline=INK, w=1.2):
    d.polygon([(px(x, size), px(y, size)) for x, y in pts], fill=fill)
    d.line([(px(x, size), px(y, size)) for x, y in pts + [pts[0]]], fill=outline, width=int(max(1, round(w * SS))))


def rect(d, size, box, fill, outline=INK, w=1.2, r=2.0):
    d.rounded_rectangle([px(box[0], size), px(box[1], size), px(box[2], size), px(box[3], size)], radius=px(r, size),
                        fill=fill, outline=outline, width=int(max(1, round(w * SS))))


def line(d, size, pts, fill, w=2.0):
    d.line([(px(x, size), px(y, size)) for x, y in pts], fill=fill, width=int(max(1, round(w * SS))))


def done(im, size, path):
    im = im.resize((size, size), Image.LANCZOS)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path)


# --- glyphs (48 grid) -------------------------------------------------------------------------------------------

def seed(col):
    def f(d, s):
        ell(d, s, (10, 24, 38, 40), (110, 78, 46, 255))               # pouch
        poly(d, s, [(16, 25), (24, 14), (32, 25)], (150, 108, 62, 255))  # flap
        ell(d, s, (19, 28, 29, 36), col)                              # seed bead
        ell(d, s, (22, 20, 26, 24), col, w=1.0)
    return f


def sungrain(d, s):
    line(d, s, [(24, 42), (24, 14)], (86, 150, 60, 255), 2.2)
    for i, y in enumerate((16, 22, 28, 34)):
        ell(d, s, (15, y - 3, 24, y + 3), (244, 184, 52, 255))
        ell(d, s, (24, y - 3, 33, y + 3), (244, 184, 52, 255))
    ell(d, s, (21, 8, 27, 18), (255, 206, 80, 255))


def glowroot(d, s):
    poly(d, s, [(24, 42), (14, 18), (34, 18)], (84, 220, 196, 255))
    poly(d, s, [(24, 42), (19, 24), (29, 24)], (40, 150, 150, 255), outline=(40, 150, 150, 255))
    for x in (16, 24, 32):
        line(d, s, [(x, 18), (x + (x - 24) * 0.4, 8)], (92, 230, 120, 255), 2.4)
    ell(d, s, (21, 22, 27, 28), (214, 255, 222, 255), outline=(60, 170, 150, 255))


def dewberry(d, s):
    for (cx, cy) in ((17, 29), (31, 29), (24, 19), (24, 33)):
        ell(d, s, (cx - 7, cy - 7, cx + 7, cy + 7), (70, 120, 238, 255))
        ell(d, s, (cx - 3, cy - 4, cx, cy - 1), (150, 188, 255, 255), outline=(150, 188, 255, 255), w=0.1)
    poly(d, s, [(24, 14), (30, 6), (34, 12), (28, 16)], (70, 170, 70, 255))


def emberpepper(d, s):
    poly(d, s, [(14, 16), (34, 14), (36, 30), (28, 42), (20, 36)], (232, 62, 44, 255))
    poly(d, s, [(20, 22), (30, 21), (30, 30), (26, 36)], (255, 120, 60, 255), outline=(255, 120, 60, 255))
    poly(d, s, [(15, 14), (22, 6), (30, 8), (34, 14)], (70, 160, 70, 255))


def starleaf(d, s):
    for ang in (-50, -20, 10, 40, 70):
        a = math.radians(ang)
        tipx, tipy = 24 + math.sin(a) * 20, 40 - math.cos(a) * 30
        poly(d, s, [(24, 42), (24 + math.sin(a) * 9 - 5, 40 - math.cos(a) * 13), (tipx, tipy),
                    (24 + math.sin(a) * 9 + 5, 40 - math.cos(a) * 13)], (116, 224, 150, 255))
    ell(d, s, (20, 36, 28, 44), (60, 150, 100, 255))
    poly(d, s, [(24, 6), (26, 12), (32, 12), (27, 16), (29, 22), (24, 18), (19, 22), (21, 16), (16, 12), (22, 12)],
         (255, 214, 90, 255))


def water_raw(d, s):
    poly(d, s, [(24, 6), (36, 26), (34, 38), (24, 43), (14, 38), (12, 26)], (66, 170, 188, 255))
    poly(d, s, [(24, 14), (30, 26), (24, 36), (18, 28)], (110, 205, 150, 255), outline=(110, 205, 150, 255))
    ell(d, s, (14, 30, 20, 34), (60, 120, 70, 255), outline=(60, 120, 70, 255), w=0.1)  # silt
    ell(d, s, (28, 33, 33, 37), (60, 120, 70, 255), outline=(60, 120, 70, 255), w=0.1)


def meat(d, s):
    ell(d, s, (8, 14, 36, 38), (214, 88, 96, 255))
    ell(d, s, (14, 20, 30, 32), (240, 128, 132, 255), outline=(240, 128, 132, 255))
    rect(d, s, (30, 10, 38, 18), (232, 214, 150, 255), r=3)
    rect(d, s, (34, 14, 42, 22), (232, 214, 150, 255), r=3)
    line(d, s, [(33, 18), (22, 28)], (232, 214, 150, 255), 3.0)


def hide(d, s):
    poly(d, s, [(8, 14), (18, 8), (30, 8), (40, 14), (36, 26), (40, 38), (28, 40), (20, 40), (8, 38), (12, 26)],
         (140, 96, 140, 255))
    for (x, y) in ((16, 18), (28, 16), (22, 28), (32, 30), (14, 32)):
        ell(d, s, (x - 3, y - 3, x + 3, y + 3), (186, 134, 176, 255), outline=(100, 62, 104, 255), w=0.8)


def gland(d, s):
    ell(d, s, (10, 12, 38, 42), (96, 190, 60, 255))
    ell(d, s, (16, 20, 32, 36), (170, 235, 80, 255), outline=(170, 235, 80, 255))
    poly(d, s, [(22, 12), (26, 4), (30, 12)], (70, 140, 50, 255))
    ell(d, s, (28, 20, 33, 25), (255, 255, 160, 255), outline=(255, 255, 160, 255), w=0.1)


def core(d, s):
    poly(d, s, [(24, 4), (38, 18), (32, 42), (16, 42), (10, 18)], (150, 90, 235, 255))
    poly(d, s, [(24, 12), (31, 20), (28, 36), (20, 36), (17, 20)], (92, 242, 214, 255), outline=(92, 242, 214, 255))
    ell(d, s, (20, 20, 28, 28), (210, 255, 240, 255), outline=(92, 242, 214, 255))


def skewer(d, s):
    line(d, s, [(6, 40), (42, 8)], (150, 108, 62, 255), 2.4)
    for i, (x, y, c) in enumerate(((14, 33, (206, 110, 70, 255)), (22, 27, (96, 170, 70, 255)), (30, 21, (206, 110, 70, 255)),
                                   (37, 14, (232, 70, 44, 255)))):
        ell(d, s, (x - 5, y - 5, x + 5, y + 5), c)


def stew(d, s):
    poly(d, s, [(6, 22), (42, 22), (38, 40), (10, 40)], (112, 86, 66, 255))
    ell(d, s, (6, 16, 42, 28), (84, 200, 150, 255))
    for (x, y) in ((16, 22), (26, 20), (32, 24)):
        ell(d, s, (x - 3, y - 2, x + 3, y + 2), (150, 235, 190, 255), outline=(150, 235, 190, 255), w=0.1)
    line(d, s, [(14, 12), (16, 6)], (170, 220, 230, 255), 1.6)
    line(d, s, [(26, 12), (28, 5)], (170, 220, 230, 255), 1.6)


def tonic(d, s):
    rect(d, s, (18, 6, 30, 14), (160, 120, 80, 255), r=2)
    poly(d, s, [(20, 14), (28, 14), (38, 36), (34, 42), (14, 42), (10, 36)], (96, 120, 232, 255))
    poly(d, s, [(21, 26), (27, 26), (34, 38), (14, 38)], (150, 98, 230, 255), outline=(150, 98, 230, 255))


def curry(d, s):
    ell(d, s, (6, 14, 42, 42), (190, 120, 60, 255))
    ell(d, s, (10, 18, 38, 36), (236, 120, 40, 255), outline=(236, 120, 40, 255))
    for (x, y) in ((18, 26), (28, 24), (24, 31)):
        ell(d, s, (x - 3, y - 3, x + 3, y + 3), (160, 40, 30, 255), outline=(100, 24, 20, 255), w=0.8)


def broth(d, s):
    poly(d, s, [(6, 20), (42, 20), (40, 34), (30, 42), (18, 42), (8, 34)], (84, 108, 150, 255))
    ell(d, s, (6, 14, 42, 26), (226, 160, 70, 255))
    ell(d, s, (14, 17, 24, 23), (255, 214, 120, 255), outline=(255, 214, 120, 255), w=0.1)
    poly(d, s, [(40, 22), (46, 24), (44, 30), (40, 30)], (84, 108, 150, 255))


def tea(d, s):
    poly(d, s, [(10, 18), (36, 18), (34, 38), (28, 42), (18, 42), (12, 38)], (60, 160, 120, 255))
    ell(d, s, (10, 14, 36, 22), (150, 230, 160, 255))
    line(d, s, [(36, 22), (42, 22), (42, 32), (35, 32)], (60, 160, 120, 255), 2.6)
    poly(d, s, [(20, 5), (24, 10), (28, 5), (26, 12), (22, 12)], (255, 214, 90, 255))


def roast(d, s):
    ell(d, s, (6, 18, 42, 42), (132, 82, 44, 255))
    ell(d, s, (12, 22, 36, 36), (186, 122, 62, 255), outline=(186, 122, 62, 255))
    for x in (14, 24, 34):
        poly(d, s, [(x - 3, 20), (x, 10), (x + 3, 20)], (92, 170, 80, 255))


def antitoxin(d, s):
    rect(d, s, (20, 6, 28, 12), (140, 100, 64, 255), r=2)
    ell(d, s, (12, 14, 36, 42), (46, 178, 152, 255))
    ell(d, s, (16, 22, 32, 38), (92, 242, 214, 255), outline=(92, 242, 214, 255), w=0.2)
    line(d, s, [(24, 20), (24, 32)], (245, 255, 250, 255), 2.4)
    line(d, s, [(18, 26), (30, 26)], (245, 255, 250, 255), 2.4)


ICONS = {
    "seed_sungrain": seed((250, 190, 60, 255)), "seed_glowroot": seed((84, 220, 196, 255)),
    "seed_dewberry": seed((90, 130, 240, 255)), "seed_emberpepper": seed((236, 70, 50, 255)),
    "seed_starleaf": seed((120, 226, 150, 255)),
    "sungrain": sungrain, "glowroot": glowroot, "dewberry": dewberry, "emberpepper": emberpepper, "starleaf": starleaf,
    "water_raw": water_raw, "alien_meat_raw": meat, "alien_hide": hide, "alien_venom_gland": gland, "bio_core": core,
    "grilled_skewer": skewer, "glowroot_stew": stew, "dewberry_tonic": tonic, "emberpepper_curry": curry,
    "hearty_broth": broth, "starleaf_tea": tea, "mossback_roast": roast, "antitoxin_draught": antitoxin,
}


def util_plot(d, s):
    rect(d, s, (4, 20, 44, 42), (122, 84, 52, 255), r=3)
    rect(d, s, (8, 24, 40, 38), (86, 58, 40, 255), outline=(86, 58, 40, 255), r=2)
    for x in (14, 24, 34):
        line(d, s, [(x, 34), (x, 22)], (96, 190, 70, 255), 2.4)
        ell(d, s, (x - 4, 16, x + 4, 24), (120, 220, 90, 255))


def util_collector(d, s):
    poly(d, s, [(6, 14), (42, 14), (30, 30), (18, 30)], (96, 160, 200, 255))
    rect(d, s, (21, 30, 27, 36), (80, 90, 110, 255), r=1)
    poly(d, s, [(14, 36), (34, 36), (32, 44), (16, 44)], (66, 170, 188, 255))
    ell(d, s, (22, 4, 26, 10), (110, 205, 235, 255), outline=(110, 205, 235, 255), w=0.1)


def util_stove(d, s):
    rect(d, s, (6, 26, 42, 42), (70, 74, 96, 255), r=3)
    poly(d, s, [(24, 6), (33, 20), (29, 26), (19, 26), (15, 20)], (255, 150, 50, 255))
    poly(d, s, [(24, 14), (28, 22), (24, 26), (20, 22)], (255, 214, 90, 255), outline=(255, 214, 90, 255))
    line(d, s, [(10, 26), (38, 26)], (40, 44, 64, 255), 3.0)


UTILS = {"farm_plot": util_plot, "rain_collector": util_collector, "field_stove": util_stove}


def main():
    for iid, fn in ICONS.items():
        im, d = canvas(48)
        fn(d, 48)
        done(im, 48, os.path.join(OUT, "icon_%s.png" % iid))
    for uid, fn in UTILS.items():
        im, d = canvas(48)
        fn(d, 48)
        done(im, 32, os.path.join(OUT, "util_%s.png" % uid))
    print("wrote %d icons + %d utility icons to %s" % (len(ICONS), len(UTILS), OUT))


if __name__ == "__main__":
    main()
