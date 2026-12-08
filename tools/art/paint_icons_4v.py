#!/usr/bin/env python3
"""Phase 4V early-route item icons (48x48, same size / outline as the 4J resource icons) for items that showed a
blank bag slot in the HUD: forest fruit, clean water, trail ration, survey part, Ember egg, egg shard, spore ore.
Procedural pixel art, project-owned, deterministic. Output: assets/sprites/icons_4v/icon_<item>.png.
These are alpha-quality fallbacks; the painted set is listed as PENDING ART in IMAGE-PRODUCTION-4V (batch H).

    python3 tools/art/paint_icons_4v.py
"""
import math
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "sprites", "icons_4v")
S = 48
OUTLINE = (12, 16, 33, 255)


class C:
    def __init__(self):
        self.im = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    def px(self, x, y, c):
        if 0 <= x < S and 0 <= y < S:
            self.im.putpixel((int(x), int(y)), c)

    def ellipse(self, cx, cy, rx, ry, c, light=None, shade=None):
        for y in range(S):
            for x in range(S):
                dx = (x + 0.5 - cx) / rx
                dy = (y + 0.5 - cy) / ry
                d = dx * dx + dy * dy
                if d <= 1.0:
                    col = c
                    if light and dx < -0.15 and dy < -0.15 and d < 0.55:
                        col = light
                    elif shade and dx + dy > 0.6:
                        col = shade
                    self.px(x, y, col)

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.px(x, y, c)

    def poly(self, pts, c):
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            for x in range(int(min(xs)), int(max(xs)) + 1):
                if _inside(pts, x + 0.5, y + 0.5):
                    self.px(x, y, c)

    def save(self, name):
        src = self.im.copy()
        for y in range(S):
            for x in range(S):
                if src.getpixel((x, y))[3]:
                    continue
                if any(0 <= x + dx < S and 0 <= y + dy < S and src.getpixel((x + dx, y + dy))[3]
                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    self.im.putpixel((x, y), OUTLINE)
        self.im.save(os.path.join(OUT, "icon_%s.png" % name))


def _inside(pts, x, y):
    n = len(pts)
    inside = False
    j = n - 1
    for i in range(n):
        xi, yi = pts[i]
        xj, yj = pts[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi + 1e-9) + xi:
            inside = not inside
        j = i
    return inside


def fruit():
    c = C()
    c.ellipse(24, 28, 13, 12, (236, 92, 150, 255), (255, 170, 210, 255), (160, 48, 110, 255))
    c.rect(23, 12, 25, 17, (90, 60, 40, 255))
    c.poly([(26, 14), (37, 9), (34, 17)], (92, 220, 140, 255))
    for (x, y) in ((19, 26), (28, 31), (22, 34), (30, 24)):
        c.px(x, y, (255, 230, 120, 255))
    c.save("fruit_forest")


def water():
    c = C()
    c.rect(17, 10, 31, 13, (150, 170, 190, 255))
    c.rect(14, 14, 34, 40, (120, 200, 255, 255))
    c.rect(14, 14, 17, 40, (190, 235, 255, 255))
    c.rect(31, 14, 34, 40, (70, 140, 210, 255))
    c.rect(18, 24, 30, 36, (70, 170, 240, 255))
    c.rect(19, 22, 22, 24, (230, 250, 255, 255))
    c.save("water_clean")


def ration():
    c = C()
    c.rect(9, 16, 39, 34, (200, 150, 80, 255))
    c.rect(9, 16, 39, 19, (240, 200, 120, 255))
    c.rect(9, 31, 39, 34, (150, 100, 50, 255))
    c.rect(20, 16, 27, 34, (92, 242, 214, 255))
    c.rect(20, 16, 21, 34, (156, 255, 232, 255))
    c.save("trail_ration")


def survey_part():
    c = C()
    cx, cy = 24, 25
    for a in range(8):
        ang = a * math.pi / 4
        c.rect(int(cx + math.cos(ang) * 13) - 2, int(cy + math.sin(ang) * 13) - 2,
               int(cx + math.cos(ang) * 13) + 2, int(cy + math.sin(ang) * 13) + 2, (150, 150, 165, 255))
    c.ellipse(cx, cy, 12, 12, (130, 132, 148, 255), (190, 192, 205, 255), (80, 80, 96, 255))
    c.ellipse(cx, cy, 5, 5, (255, 155, 61, 255), (255, 210, 140, 255))
    c.save("survey_part")


def egg_ember():
    c = C()
    c.ellipse(24, 27, 12, 16, (255, 120, 60, 255), (255, 200, 140, 255), (190, 60, 40, 255))
    for (x, y, r) in ((20, 22, 2), (28, 30, 3), (22, 34, 2)):
        c.ellipse(x, y, r, r, (255, 230, 120, 255))
    c.save("egg_ember")


def egg_shard():
    c = C()
    c.poly([(10, 34), (20, 14), (28, 22), (24, 38)], (255, 140, 70, 255))
    c.poly([(26, 38), (32, 18), (40, 30)], (230, 100, 50, 255))
    c.poly([(14, 30), (20, 18), (22, 24)], (255, 210, 150, 255))
    c.save("egg_shard")


def ore_spore():
    c = C()
    c.ellipse(24, 30, 15, 11, (120, 110, 140, 255), (160, 150, 180, 255), (80, 70, 100, 255))
    for (x, y, r) in ((18, 26, 4), (29, 24, 5), (25, 33, 3)):
        c.ellipse(x, y, r, r, (200, 255, 120, 255), (240, 255, 200, 255))
    c.save("ore_spore")


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in (fruit, water, ration, survey_part, egg_ember, egg_shard, ore_spore):
        f()
    print("wrote 7 icons to", OUT)


if __name__ == "__main__":
    main()
