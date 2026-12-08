#!/usr/bin/env python3
"""Phase 4V fallback tool pack: one held side-view sprite per tool (+ glow mask), 40x16 pixel art, like the 4U
weapon pack (tools/art/paint_weapons_4u.py). Working end to the right, grip pivot at px (9, 10).
Tier reads by colour: tier 1 grey steel, tier 2 alloy + amber, tier 3 violet / cyan energy.
These are the in-game fallbacks for the `tool.*` slots in data/definitions/asset_slots_4v.json (PENDING ART for the
80x32 painted versions). Deterministic.

    python3 tools/art/paint_tools_4u.py
"""
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "sprites", "tools_4u")
W, H = 40, 16
OUTLINE = (12, 16, 33, 255)
GRIP = (29, 39, 66, 255)
STEEL = (120, 118, 132, 255)
STEEL_D = (72, 70, 86, 255)
STEEL_L = (170, 168, 182, 255)
ALLOY = (150, 128, 96, 255)
AMBER = (255, 155, 61, 255)
VIOLET = (184, 59, 240, 255)
CYAN = (92, 242, 214, 255)
MINT = (156, 255, 232, 255)
TEAL = (55, 214, 245, 255)


class C:
    def __init__(self):
        self.im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        self.gl = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    def r(self, x0, y0, x1, y1, c, glow=False):
        for y in range(max(0, y0), min(H, y1 + 1)):
            for x in range(max(0, x0), min(W, x1 + 1)):
                self.im.putpixel((x, y), c)
                if glow:
                    self.gl.putpixel((x, y), c)

    def save(self, name):
        src = self.im.copy()
        for y in range(H):
            for x in range(W):
                if src.getpixel((x, y))[3]:
                    continue
                if any(0 <= x + dx < W and 0 <= y + dy < H and src.getpixel((x + dx, y + dy))[3] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    self.im.putpixel((x, y), OUTLINE)
        self.im.save(os.path.join(OUT, name + ".png"))
        self.gl.save(os.path.join(OUT, name + "_glow.png"))


def handle(c, color=GRIP, length=14):
    c.r(4, 8, 4 + length, 10, color)
    c.r(6, 9, 9, 12, GRIP)


def pick(c, head, tip, glow=False):
    handle(c, STEEL_D, 18)
    c.r(22, 2, 25, 13, head)           # pick head (vertical bar)
    c.r(26, 3, 31, 5, head)            # point
    c.r(32, 4, 33, 4, tip, glow)
    c.r(18, 11, 21, 13, tip, glow)


def saw(c, blade, teeth, glow=False):
    handle(c, GRIP, 10)
    c.r(14, 5, 33, 11, blade)
    for x in range(15, 33, 3):
        c.r(x, 12, x + 1, 12, teeth, glow)
    c.r(34, 7, 35, 9, teeth, glow)


def harvester(c, body, light, glow=True):
    handle(c, GRIP, 10)
    c.r(14, 4, 26, 11, body)
    c.r(27, 6, 33, 9, STEEL_L)
    c.r(16, 6, 24, 9, light, glow)
    c.r(34, 7, 35, 8, light, glow)


def main():
    os.makedirs(OUT, exist_ok=True)
    c = C(); pick(c, STEEL, STEEL_L); c.save("mining_tool")
    c = C(); pick(c, ALLOY, AMBER, True); c.save("reinforced_mining_tool")
    c = C(); pick(c, (60, 40, 90, 255), VIOLET, True); c.r(23, 4, 24, 11, CYAN, True); c.save("plasma_extractor")
    c = C(); saw(c, STEEL, STEEL_L); c.save("cutting_tool")
    c = C(); saw(c, (40, 46, 70, 255), CYAN, True); c.r(15, 7, 32, 8, MINT, True); c.save("energy_cutter")
    c = C(); harvester(c, STEEL_D, (47, 107, 85, 255), False); c.save("basic_harvester")
    c = C(); harvester(c, (52, 40, 70, 255), MINT); c.save("advanced_bio_harvester")
    c = C(); pick(c, (29, 39, 66, 255), TEAL, True); c.r(10, 6, 16, 12, (35, 78, 70, 255)); c.save("underwater_mining_tool")
    print("wrote 8 tool sprites to", OUT)


if __name__ == "__main__":
    main()
