#!/usr/bin/env python3
"""Phase 4U weapon pack: one held side-view sprite per weapon family (+ glow mask), pixel art.

Writes assets/sprites/weapons_4u/<weapon_id>.png and <weapon_id>_glow.png (40x16 px, transparent, outline
#0C1021, muzzle to the right, grip pivot at px (9, 10)). Deterministic: re-running gives identical files.
Palette from docs/ART-BIBLE-4U.md; each family keeps the colour the game already uses for its shots
(sandbox_4s.json `color`), so sprite, muzzle flash and projectiles agree.

    python3 tools/art/paint_weapons_4u.py
"""
import json
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "sprites", "weapons_4u")
W, H = 40, 16
OUTLINE = (12, 16, 33, 255)
METAL = (95, 90, 100, 255)
METAL_D = (60, 58, 72, 255)
METAL_L = (150, 148, 165, 255)
GRIP = (29, 39, 66, 255)


def hexc(s, a=255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


class Canvas:
    def __init__(self):
        self.im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        self.glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    def rect(self, x0, y0, x1, y1, c, glow=False):
        for y in range(max(0, y0), min(H, y1 + 1)):
            for x in range(max(0, x0), min(W, x1 + 1)):
                self.im.putpixel((x, y), c)
                if glow:
                    self.glow.putpixel((x, y), c)

    def px(self, x, y, c, glow=False):
        if 0 <= x < W and 0 <= y < H:
            self.im.putpixel((x, y), c)
            if glow:
                self.glow.putpixel((x, y), c)

    def outline(self):
        src = self.im.copy()
        for y in range(H):
            for x in range(W):
                if src.getpixel((x, y))[3] != 0:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < W and 0 <= ny < H and src.getpixel((nx, ny))[3] > 0:
                        self.im.putpixel((x, y), OUTLINE)
                        break

    def save(self, wid):
        self.outline()
        self.im.save(os.path.join(OUT, wid + ".png"))
        self.glow.save(os.path.join(OUT, wid + "_glow.png"))


def grip(c, x=8):
    c.rect(x, 9, x + 2, 13, GRIP)
    c.px(x, 13, METAL_D)


def pulse_rifle(col):
    c = Canvas()
    c.rect(4, 6, 8, 9, METAL_D)            # stock
    c.rect(8, 5, 25, 9, METAL)             # body
    c.rect(9, 5, 24, 5, METAL_L)           # top light
    c.rect(25, 6, 31, 8, METAL_D)          # barrel
    c.rect(14, 7, 20, 7, col, glow=True)   # energy strip
    c.rect(32, 6, 33, 8, col, glow=True)   # emitter
    grip(c)
    c.save("pulse_rifle")


def plasma_shotgun(col):
    c = Canvas()
    c.rect(3, 6, 7, 10, METAL_D)
    c.rect(7, 4, 26, 10, METAL)
    c.rect(8, 4, 25, 4, METAL_L)
    c.rect(26, 3, 33, 11, METAL_D)         # wide barrel
    c.rect(27, 4, 32, 10, (40, 30, 28, 255))
    c.rect(33, 4, 34, 10, col, glow=True)  # wide emitter mouth
    c.rect(12, 8, 22, 9, col, glow=True)   # heat vents
    for x in (14, 17, 20):
        c.px(x, 8, (255, 208, 123, 255), glow=True)
    grip(c)
    c.save("plasma_shotgun")


def crystal_lance(col):
    c = Canvas()
    c.rect(5, 6, 15, 9, METAL_D)
    c.rect(6, 6, 14, 6, METAL)
    grip(c, 7)
    # crystalline emitter: stepped facets growing to the tip
    for i, x in enumerate(range(15, 37, 3)):
        h = 1 + (i % 2)
        c.rect(x, 7 - h, x + 2, 8 + h, col, glow=True)
        c.px(x + 1, 7 - h, (156, 255, 232, 255), glow=True)
    c.px(38, 7, (156, 255, 232, 255), glow=True)
    c.px(38, 8, (156, 255, 232, 255), glow=True)
    c.save("crystal_resonance_weapon")


def venom_rifle(col):
    c = Canvas()
    c.rect(4, 6, 8, 9, METAL_D)
    c.rect(8, 5, 27, 9, (52, 40, 70, 255))  # organic-dark body
    c.rect(12, 3, 20, 5, col, glow=True)    # bio chamber on top
    c.rect(13, 3, 19, 3, (200, 255, 170, 255), glow=True)
    c.px(16, 4, hexc("e84393"), glow=True)  # magenta core
    c.rect(27, 6, 32, 8, METAL_D)
    c.rect(33, 6, 34, 8, hexc("e84393"), glow=True)
    grip(c)
    c.save("venom_pulse_weapon")


def arc_blaster(col):
    c = Canvas()
    c.rect(5, 6, 10, 10, METAL_D)
    c.rect(10, 5, 22, 10, METAL)
    for x in range(22, 33, 2):              # electrical coils
        c.rect(x, 4, x, 11, METAL_L)
        c.px(x, 4, col, glow=True)
        c.px(x, 11, col, glow=True)
    c.rect(23, 7, 33, 8, col, glow=True)    # arc core
    c.rect(34, 6, 35, 9, (230, 250, 255, 255), glow=True)
    grip(c, 9)
    c.save("arc_blaster")


def plasma_blade(col):
    c = Canvas()
    c.rect(4, 7, 11, 9, METAL_D)            # hilt
    c.rect(11, 5, 12, 11, METAL_L)          # guard
    c.rect(13, 6, 37, 9, col, glow=True)    # energy blade
    c.rect(13, 7, 36, 8, (220, 255, 245, 255), glow=True)
    c.px(38, 7, col, glow=True)
    c.px(38, 8, col, glow=True)
    c.rect(6, 9, 8, 12, GRIP)
    c.save("plasma_blade")


def tidal_cannon(col):
    c = Canvas()
    c.rect(3, 5, 8, 11, METAL_D)
    c.rect(8, 4, 30, 11, hexc("1d2742"))    # pressure hull
    c.rect(9, 4, 29, 4, METAL)
    for x in (12, 18, 24):                  # pressure rings
        c.rect(x, 3, x + 1, 12, METAL_L)
    c.rect(30, 5, 34, 10, METAL_D)
    c.rect(35, 6, 36, 9, col, glow=True)
    c.rect(14, 7, 28, 8, col, glow=True)
    grip(c)
    c.save("tidal_pulse_weapon")


def main():
    os.makedirs(OUT, exist_ok=True)
    defs = json.load(open(os.path.join(ROOT, "data", "definitions", "sandbox_4s.json")))
    colors = {}
    for w in defs["weapons"]:
        r, g, b = w.get("color", [0.35, 0.92, 1.0])
        colors[w["weapon_id"]] = (int(r * 255), int(g * 255), int(b * 255), 255)
    pulse_rifle(colors["pulse_rifle"])
    plasma_shotgun(colors["plasma_shotgun"])
    crystal_lance(colors["crystal_resonance_weapon"])
    venom_rifle(colors["venom_pulse_weapon"])
    arc_blaster(colors["arc_blaster"])
    plasma_blade(colors["plasma_blade"])
    tidal_cannon(colors["tidal_pulse_weapon"])
    pivots = {wid: {"grip_px": [9, 10], "muzzle_px": [36, 7], "size": [W, H]} for wid in colors}
    json.dump(pivots, open(os.path.join(OUT, "pivots.json"), "w"), indent=1, sort_keys=True)
    print("wrote %d weapon sprites to %s" % (len(colors), OUT))


if __name__ == "__main__":
    main()
