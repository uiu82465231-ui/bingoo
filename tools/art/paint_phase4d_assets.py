#!/usr/bin/env python3
"""STARLiT Phase 4D — HD-2D Semi-Pixel Asset Production (pure Python stdlib).

Produces crisp dark-outlined (#0C1021) transparent PNGs + *_glow.png masks for
remaining placeholders and environmental depth assets, merging into pivots.json.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_semipixel import PixelCanvas, hx, OUTLINE


def paint_giant_tree(seed, variant="a"):
    c = PixelCanvas(168, 184, seed)
    cx, base = 84, 174
    bark_d, bark_m, bark_l = hx("#161426"), hx("#2B243A"), hx("#493E5A")
    # Massive buttress roots
    for dx, spread, w in [(-34, -14, 3.6), (-18, -6, 3.2), (0, 0, 3.0), (18, 6, 3.2), (34, 14, 3.6)]:
        c.line(cx + spread, base - 30, cx + dx, base, w, bark_d)
        c.line(cx + spread - 1, base - 28, cx + dx - 1, base - 2, w * 0.55, bark_m)
    # Thick trunk
    c.poly([(cx - 16, base), (cx - 12, base - 78), (cx + 12, base - 78), (cx + 16, base)], bark_d)
    c.poly([(cx - 11, base - 2), (cx - 8, base - 76), (cx + 7, base - 76), (cx + 10, base - 2)], bark_m)
    c.line(cx - 7, base - 72, cx - 9, base - 6, 1.5, bark_l)
    # Shelf fungi along trunk
    for mx, my, mr in [(cx - 11, base - 44, 7), (cx + 10, base - 56, 6), (cx - 9, base - 26, 6)]:
        c.ellipse(mx, my, mr, 2.8, hx("#5E3266"))
        c.ellipse(mx - 1, my - 1, mr * 0.7, 1.6, hx("#A65CB5"))
    # Huge branches
    for bx, by in [(cx - 42, 82), (cx + 42, 84), (cx - 26, 56), (cx + 26, 58)]:
        c.line(cx, base - 72, bx, by, 3.6, bark_d)
        c.line(cx - 1, base - 73, bx - 1, by - 1, 1.8, bark_m)
    if variant == "a":
        ld, lm, lh, lr = hx("#112638"), hx("#1C4D52"), hx("#2E7D70"), hx("#5CF2D6")
    else:
        ld, lm, lh, lr = hx("#171A3C"), hx("#2B356B"), hx("#49589E"), hx("#7CD0FF")
    clusters = [
        (cx - 44, 84, 24, 15), (cx + 44, 84, 24, 15),
        (cx - 28, 66, 26, 17), (cx + 28, 66, 26, 17),
        (cx, 74, 30, 18), (cx - 18, 46, 26, 17), (cx + 18, 46, 26, 17),
        (cx, 34, 28, 16), (cx - 42, 60, 18, 13), (cx + 42, 60, 18, 13),
    ]
    for x, y, rx, ry in clusters:
        c.leaf_cluster(x, y, rx, ry, ld, lm, lh, lr)
    # Long hanging glowing vines
    for vx, vl in [(cx - 48, 34), (cx - 28, 28), (cx - 6, 26), (cx + 22, 32), (cx + 46, 36)]:
        for dy in range(0, vl, 2):
            wx = vx + math.sin(dy * 0.35 + vx) * 1.4
            c.px(wx, 94 + dy, hx("#24695E"))
            if dy >= vl - 6 and dy % 4 == 0:
                c.ellipse(wx, 94 + dy, 1.5, 2.0, hx("#5CF2D6"))
                c.ellipse(wx, 94 + dy, 1.3, 1.6, hx("#9CFFE8"), glow=True, alpha=215)
    return c


def paint_giant_root():
    c = PixelCanvas(112, 56, 301)
    bark_d, bark_m, bark_l = hx("#1A1728"), hx("#332B42"), hx("#524666")
    pts = [(10, 46), (26, 30), (50, 22), (76, 28), (100, 44)]
    for i in range(len(pts) - 1):
        c.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], 5.0 - abs(i - 1.5), bark_d)
        c.line(pts[i][0], pts[i][1] - 1.5, pts[i + 1][0], pts[i + 1][1] - 1.5, 3.0 - abs(i - 1.5) * 0.5, bark_m)
        c.line(pts[i][0], pts[i][1] - 3.0, pts[i + 1][0], pts[i + 1][1] - 3.0, 1.1, bark_l)
    for mx, my in [(34, 24), (56, 19), (74, 25)]:
        c.leaf_cluster(mx, my, 8, 3.5, hx("#1A3D39"), hx("#286352"), hx("#3E8C6C"))
    return c


def paint_wetland_reed():
    c = PixelCanvas(64, 78, 302)
    cx, base = 32, 72
    for dx, h, bulb in [(-14, 42, True), (-6, 56, False), (2, 62, True), (11, 48, True), (18, 36, False)]:
        c.line(cx + dx * 0.4, base, cx + dx, base - h, 1.6, hx("#1B4742"))
        c.line(cx + dx * 0.5, base - h * 0.4, cx + dx, base - h, 1.0, hx("#2E7D6B"))
        if bulb:
            c.ellipse(cx + dx, base - h, 3.2, 4.5, hx("#37D6F5"))
            c.ellipse(cx + dx, base - h, 2.8, 3.8, hx("#5CF2D6"), glow=True, alpha=230)
    return c


def paint_crystal_spire():
    c = PixelCanvas(96, 118, 303)
    cx, base = 48, 110
    c.poly([(cx - 32, base), (cx - 26, base - 18), (cx + 26, base - 18), (cx + 32, base)], hx("#1D263B"))
    spires = [
        ([(cx - 22, base - 12), (cx - 30, base - 58), (cx - 16, base - 72), (cx - 6, base - 12)], False),
        ([(cx - 10, base - 12), (cx - 12, base - 86), (cx + 2, base - 102), (cx + 14, base - 76), (cx + 10, base - 12)], True),
        ([(cx + 10, base - 12), (cx + 18, base - 64), (cx + 30, base - 52), (cx + 22, base - 12)], False),
    ]
    for pts, violet in spires:
        cd, cm, ch, cg = (hx("#521D7A"), hx("#9D34D9"), hx("#F0A6FF"), hx("#D85CFF")) if violet else (hx("#12698A"), hx("#28BCE0"), hx("#B8FFF4"), hx("#5CF2D6"))
        c.poly(pts, cd)
        inner = [(p[0] + (cx - p[0]) * 0.18, p[1] + 2) for p in pts]
        c.poly(inner, cm)
        c.line(pts[1][0] + 2, pts[1][1] + 2, pts[2][0], pts[2][1] + 3, 1.5, ch)
        c.poly(inner, cg, glow=True, alpha=175)
        c.line(pts[1][0] + 2, pts[1][1] + 2, pts[2][0], pts[2][1] + 3, 1.4, ch, glow=True, alpha=245)
    return c


def paint_ship_battery_station():
    c = PixelCanvas(84, 72, 310)
    cx, base = 42, 66
    c.rect(cx - 30, base - 38, cx + 30, base, hx("#364154"))
    c.rect(cx - 28, base - 36, cx + 28, base - 4, hx("#54647A"))
    c.rect(cx - 26, base - 44, cx + 26, base - 36, hx("#788AA3"))
    # Glowing amber generator coil window
    c.rect(cx - 16, base - 30, cx + 16, base - 12, hx("#7A3918"))
    c.rect(cx - 13, base - 27, cx + 13, base - 15, hx("#FF9B3D"))
    c.rect(cx - 8, base - 24, cx + 8, base - 18, hx("#FFE28A"))
    c.rect(cx - 13, base - 27, cx + 13, base - 15, hx("#FF9B3D"), glow=True, alpha=230)
    # Copper pipes & bolts
    c.rect(cx - 34, base - 14, cx - 28, base - 2, hx("#B36B39"))
    c.rect(cx + 28, base - 14, cx + 34, base - 2, hx("#B36B39"))
    return c


def paint_ship_cargo_locker():
    c = PixelCanvas(78, 70, 311)
    cx, base = 39, 64
    c.rect(cx - 26, base - 42, cx + 26, base, hx("#434E61"))
    c.rect(cx - 24, base - 40, cx + 24, base - 3, hx("#63738A"))
    c.rect(cx - 22, base - 24, cx + 22, base - 20, hx("#2B3342"))
    c.rect(cx - 24, base - 46, cx + 24, base - 40, hx("#8596AD"))
    # Amber lock strip + cyan inventory indicator
    c.rect(cx - 8, base - 26, cx + 8, base - 18, hx("#FF9B3D"))
    c.rect(cx - 6, base - 24, cx + 6, base - 20, hx("#FFD07B"), glow=True, alpha=220)
    c.rect(cx + 12, base - 36, cx + 20, base - 32, hx("#5CF2D6"), glow=True, alpha=210)
    return c


def paint_ship_clone_bay():
    c = PixelCanvas(68, 92, 312)
    cx, base = 34, 86
    c.ellipse(cx, base - 5, 20, 7, hx("#364154"))
    c.rect(cx - 16, base - 64, cx + 16, base - 6, hx("#48576E"))
    # Glowing bio-amber/cyan suspension tank
    c.rect(cx - 11, base - 58, cx + 11, base - 14, hx("#1D4E59"))
    c.rect(cx - 9, base - 56, cx + 9, base - 16, hx("#37D6F5"))
    c.rect(cx - 6, base - 52, cx + 6, base - 20, hx("#FFD07B"))
    c.rect(cx - 8, base - 54, cx + 8, base - 18, hx("#5CF2D6"), glow=True, alpha=175)
    c.rect(cx - 18, base - 70, cx + 18, base - 62, hx("#788AA3"))
    return c


def paint_ship_pet_pad():
    c = PixelCanvas(76, 42, 313)
    cx, base = 38, 34
    c.ellipse(cx, base - 6, 28, 12, hx("#364154"))
    c.ellipse(cx, base - 9, 24, 10, hx("#5A6B82"))
    c.ellipse(cx, base - 10, 18, 7.5, hx("#D9822B"))
    c.ellipse(cx, base - 10, 14, 5.5, hx("#5CF2D6"))
    c.ellipse(cx, base - 10, 14, 5.5, hx("#5CF2D6"), glow=True, alpha=210)
    return c


def paint_ship_cockpit():
    c = PixelCanvas(72, 78, 314)
    cx, base = 36, 72
    c.rect(cx - 22, base - 34, cx + 22, base, hx("#364154"))
    c.rect(cx - 20, base - 32, cx + 20, base - 3, hx("#4E5F75"))
    # Holographic Star Map console screen
    c.rect(cx - 18, base - 56, cx + 18, base - 34, hx("#163B4D"))
    c.rect(cx - 15, base - 53, cx + 15, base - 37, hx("#37D6F5"))
    c.rect(cx - 15, base - 53, cx + 15, base - 37, hx("#37D6F5"), glow=True, alpha=215)
    # Orbit dots on star map
    c.ellipse(cx - 6, base - 45, 3, 3, hx("#9CFFE8"), glow=True, alpha=255)
    c.ellipse(cx + 7, base - 43, 2.5, 2.5, hx("#FFD07B"), glow=True, alpha=255)
    return c


def paint_drone_hd():
    c = PixelCanvas(56, 48, 315)
    cx, cy = 28, 24
    # Rotor arms & sleek white-slate body
    c.line(cx - 18, cy - 6, cx + 18, cy - 6, 1.8, hx("#4A566B"))
    c.ellipse(cx - 18, cy - 8, 7, 2.5, hx("#9CFFE8"))
    c.ellipse(cx + 18, cy - 8, 7, 2.5, hx("#9CFFE8"))
    c.ellipse(cx, cy, 12, 8, hx("#788AA3"))
    c.ellipse(cx, cy - 2, 10, 6, hx("#B4C4D6"))
    # Glowing cyan scanner lens
    c.ellipse(cx, cy + 2, 4.5, 4.5, hx("#37D6F5"))
    c.ellipse(cx, cy + 2, 3.5, 3.5, hx("#9CFFE8"), glow=True, alpha=250)
    return c


def paint_beacon_hd():
    c = PixelCanvas(56, 76, 316)
    cx, base = 28, 70
    c.poly([(cx - 14, base), (cx - 10, base - 16), (cx + 10, base - 16), (cx + 14, base)], hx("#434E61"))
    c.rect(cx - 4, base - 54, cx + 4, base - 14, hx("#63738A"))
    c.ellipse(cx, base - 56, 7, 7, hx("#FF9B3D"))
    c.ellipse(cx, base - 56, 5, 5, hx("#FFF0B8"), glow=True, alpha=250)
    return c


def main():
    out_dir = sys.argv[1]
    os.makedirs(out_dir, exist_ok=True)
    pivots_path = os.path.join(out_dir, "pivots.json")
    pivots = {}
    if os.path.exists(pivots_path):
        with open(pivots_path, "r", encoding="utf-8") as f:
            pivots = json.load(f)

    builders = {
        "tree_giant_a": lambda: paint_giant_tree(401, "a"),
        "tree_giant_b": lambda: paint_giant_tree(402, "b"),
        "giant_root": paint_giant_root,
        "wetland_reed_glow": paint_wetland_reed,
        "crystal_spire_giant": paint_crystal_spire,
        "ship_battery_station": paint_ship_battery_station,
        "ship_cargo_locker": paint_ship_cargo_locker,
        "ship_clone_bay": paint_ship_clone_bay,
        "ship_pet_pad": paint_ship_pet_pad,
        "ship_cockpit": paint_ship_cockpit,
        "drone_hd": paint_drone_hd,
        "beacon_hd": paint_beacon_hd,
    }
    for name, fn in builders.items():
        meta = fn().save(out_dir, name, scale=2)
        if meta:
            pivots[name] = meta
            print(f"painted 4D {name}: {meta}")
    with open(pivots_path, "w", encoding="utf-8") as f:
        json.dump(pivots, f, indent=1, sort_keys=True)
        f.write("\n")


if __name__ == "__main__":
    main()
