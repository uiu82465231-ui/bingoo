#!/usr/bin/env python3
"""STARLiT Phase 4D — Multi-Frame Semi-Pixel Character & Pet Animations.

Generates crisp dark-outlined (#0C1021) multi-frame animations for:
- Explorer: idle(4), walk(6), dash(4), mine(6), shoot(4), swim(6), climb(6), hit(2), down(2), revive(3)
- Lumen: idle(4), follow(4), work(4), skill(4), hit(2), critical(2), recovery(3)
- Emberling: idle(4), follow(6), work(4), skill(4), hit(2), critical(2), recovery(3)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_semipixel import PixelCanvas, hx, write_png, OUTLINE


def save_fixed(c, path, scale=2):
    c.add_outline()
    cw, ch = c.w * scale, c.h * scale
    rows = c._crop_scale(c.buf, 0, 0, c.w, c.h, scale)
    write_png(path, cw, ch, rows)


def draw_explorer_frame(state, idx, total):
    c = PixelCanvas(88, 104, 500 + idx)
    t = idx / max(1, total)
    ang = t * math.tau
    cx = 44
    base = 96

    suit_d, suit_m, suit_l = hx("#8E9EB3"), hx("#CBD7E6"), hx("#F2F7FC")
    pack_d, pack_m, pack_l = hx("#A64C1E"), hx("#E87A2E"), hx("#FFB35C")
    visor_d, visor_m, visor_h = hx("#18304A"), hx("#2D6B8E"), hx("#A6FFF2")
    boot_col = hx("#3E4A5E")
    tool_col = hx("#4B5B73")

    if state == "down":
        # Collapsed horizontally on floor
        drop = 2 if idx == 1 else 0
        c.ellipse(cx - 8, base - 10 + drop, 14, 8, suit_m)
        c.rect(cx - 18, base - 16 + drop, cx - 8, base - 6 + drop, pack_m)
        c.ellipse(cx + 12, base - 12 + drop, 11, 10, suit_l)
        c.ellipse(cx + 15, base - 12 + drop, 7, 6, visor_d)
        c.px(cx + 17, base - 14 + drop, visor_h)
        return c

    if state == "swim":
        # Swimming horizontally with alternating strokes & water-level ripples
        bob = int(round(math.sin(ang) * 2.5))
        arm_dx = int(round(math.cos(ang) * 7))
        kick = int(round(math.sin(ang) * 4))
        by = base - 30 + bob
        # Water ripple ring around torso
        c.ellipse(cx, by + 8, 24, 6, hx("#37D6F5"), alpha=180)
        c.ellipse(cx, by + 8, 18, 4, hx("#1B7D68"), alpha=160)
        # Legs kicking behind
        c.line(cx - 10, by + 2, cx - 22, by + 2 + kick, 3.0, suit_d)
        c.line(cx - 10, by - 2, cx - 22, by - 2 - kick, 3.0, suit_m)
        # Torso + orange backpack + helmet
        c.rect(cx - 12, by - 10, cx + 4, by + 4, suit_m)
        c.rect(cx - 10, by - 14, cx + 2, by - 7, pack_m)
        c.ellipse(cx + 12, by - 6, 11, 10, suit_l)
        c.ellipse(cx + 16, by - 6, 6, 6, visor_m)
        c.px(cx + 18, by - 9, visor_h)
        # Swimming stroke arm
        c.line(cx + 4, by + 1, cx + 14 + arm_dx, by + 4, 2.5, suit_l)
        return c

    if state == "climb":
        # Back/3-quarter view climbing ladder rungs with alternating hands & boots
        lh_y = int(round(math.sin(ang) * 7))
        rh_y = -lh_y
        lf_y = -int(round(math.sin(ang) * 5))
        rf_y = -lf_y
        # Boots
        c.rect(cx - 10, base - 16 + lf_y, cx - 3, base - 6 + lf_y, boot_col)
        c.rect(cx + 3, base - 16 + rf_y, cx + 10, base - 6 + rf_y, boot_col)
        # Legs
        c.rect(cx - 9, base - 30 + lf_y // 2, cx - 3, base - 14 + lf_y, suit_d)
        c.rect(cx + 3, base - 30 + rf_y // 2, cx + 9, base - 14 + rf_y, suit_m)
        # Torso & prominent orange backpack
        c.rect(cx - 11, base - 52, cx + 11, base - 28, suit_m)
        c.rect(cx - 9, base - 50, cx + 9, base - 31, pack_m)
        c.rect(cx - 7, base - 48, cx + 7, base - 42, pack_l)
        # Climbing arms reaching up
        c.line(cx - 11, base - 46, cx - 15, base - 62 + lh_y, 2.8, suit_l)
        c.line(cx + 11, base - 46, cx + 15, base - 62 + rh_y, 2.8, suit_l)
        # Helmet
        c.ellipse(cx, base - 64, 13, 12, suit_l)
        c.ellipse(cx + 4, base - 64, 6, 6, visor_m)
        return c

    # Upright poses: idle, walk, dash, mine, shoot, hit, revive
    bob = 0
    lean = 0
    l_leg_x, r_leg_x = -5, 5
    l_leg_y, r_leg_y = 0, 0
    arm_ang = 0.0
    if state == "idle":
        bob = int(round(math.sin(ang) * 1.5))
    elif state == "walk":
        bob = -abs(int(round(math.sin(ang) * 3.0)))
        stride = int(round(math.sin(ang) * 8.0))
        l_leg_x, r_leg_x = -4 - stride, 4 + stride
        l_leg_y = -max(0, int(round(math.cos(ang) * 4)))
        r_leg_y = -max(0, int(round(-math.cos(ang) * 4)))
        lean = 2
    elif state == "dash":
        lean = 8
        bob = -4
        l_leg_x, r_leg_x = -12, 6
        # Cyan thruster streak behind backpack
        for k in range(3):
            c.ellipse(cx - 20 - k * 5, base - 36 + k * 2, 6 - k, 3, hx("#5CF2D6"), alpha=220 - k * 50)
    elif state == "hit":
        lean = -7 if idx == 0 else -4
        bob = -2
    elif state == "revive":
        bob = (2 - idx) * 8
        lean = (2 - idx) * 2
    elif state == "mine":
        # 6-frame pickaxe swing: wind-up (0..1) -> overhead (2) -> strike (3..4) -> recover (5)
        angles = [-2.2, -2.5, -1.6, 0.25, 0.55, -0.3]
        arm_ang = angles[idx % len(angles)]
        lean = 4 if idx in (3, 4) else -2
    elif state == "shoot":
        lean = -2 if idx == 1 else 2

    hy = base - 62 + bob
    ty = base - 44 + bob

    # Orange backpack behind torso
    c.rect(cx - 17 + lean // 2, ty - 6, cx - 7 + lean // 2, ty + 16, pack_d)
    c.rect(cx - 16 + lean // 2, ty - 5, cx - 8 + lean // 2, ty + 14, pack_m)
    c.rect(cx - 15 + lean // 2, ty - 4, cx - 9 + lean // 2, ty + 2, pack_l)

    # Legs & boots
    c.line(cx - 4 + lean // 2, ty + 14, cx + l_leg_x, base - 6 + l_leg_y, 3.6, suit_d)
    c.rect(cx + l_leg_x - 4, base - 8 + l_leg_y, cx + l_leg_x + 5, base + l_leg_y, boot_col)
    c.line(cx + 4 + lean // 2, ty + 14, cx + r_leg_x, base - 6 + r_leg_y, 3.6, suit_m)
    c.rect(cx + r_leg_x - 4, base - 8 + r_leg_y, cx + r_leg_x + 5, base + r_leg_y, boot_col)

    # Torso suit
    c.rect(cx - 9 + lean // 2, ty - 6, cx + 9 + lean // 2, ty + 16, suit_m)
    c.rect(cx - 7 + lean // 2, ty - 4, cx + 7 + lean // 2, ty + 12, suit_l)
    c.rect(cx - 8 + lean // 2, ty + 6, cx + 8 + lean // 2, ty + 10, hx("#3E5066"))  # belt
    c.rect(cx + 1 + lean // 2, ty - 1, cx + 6 + lean // 2, ty + 3, hx("#5CF2D6"))   # chest light

    # Helmet + curved visor
    c.ellipse(cx + lean, hy, 14, 13, suit_d)
    c.ellipse(cx + lean, hy - 1, 13, 12, suit_l)
    c.ellipse(cx + lean + 4, hy, 8.5, 7.5, visor_d)
    c.ellipse(cx + lean + 5, hy - 1, 6.5, 5.5, visor_m)
    c.ellipse(cx + lean + 7, hy - 3, 2.5, 2.0, visor_h)

    # Front arm + tool
    sx, sy = cx + 6 + lean // 2, ty + 2
    if state == "mine":
        ex = sx + math.cos(arm_ang) * 14
        ey = sy + math.sin(arm_ang) * 14
        c.line(sx, sy, ex, ey, 2.8, suit_l)
        # Pickaxe shaft & glowing cyan pick head
        px = ex + math.cos(arm_ang) * 10
        py = ey + math.sin(arm_ang) * 10
        c.line(ex, ey, px, py, 1.5, hx("#6B4C38"))
        perp = arm_ang + math.pi * 0.5
        c.line(px - math.cos(perp) * 7, py - math.sin(perp) * 7, px + math.cos(perp) * 7, py + math.sin(perp) * 7, 2.0, hx("#5CF2D6"))
        if idx == 3:
            c.ellipse(px + 4, py + 2, 5, 5, hx("#9CFFE8"))
    elif state == "shoot":
        recoil = -3 if idx == 1 else 0
        c.line(sx, sy, sx + 12 + recoil, sy, 2.8, suit_l)
        c.rect(sx + 10 + recoil, sy - 3, sx + 22 + recoil, sy + 2, tool_col)
        c.rect(sx + 18 + recoil, sy - 2, sx + 23 + recoil, sy + 1, hx("#FF9B3D"))
        if idx == 1:
            c.ellipse(sx + 25, sy - 1, 4.5, 4.5, hx("#FFE28A"))
    else:
        swing = int(round(math.cos(ang) * 5)) if state == "walk" else 0
        c.line(sx, sy, sx + 8 + swing, sy + 6, 2.6, suit_l)
        c.rect(sx + 7 + swing, sy + 4, sx + 14 + swing, sy + 8, tool_col)
    return c


def draw_lumen_frame(state, idx, total):
    c = PixelCanvas(64, 64, 600 + idx)
    t = idx / max(1, total)
    ang = t * math.tau
    cx = 32
    bob = int(round(math.sin(ang) * 3.0))
    cy = 32 + bob

    if state == "critical":
        cy = 44
        c.ellipse(cx, cy, 13, 8, hx("#1E4D4A"))
        c.ellipse(cx, cy - 1, 9, 5, hx("#3F8A7E"))
        c.px(cx + 3, cy - 1, hx("#FF6B6B"))
        return c

    if state == "skill":
        r = 16 + idx * 3
        c.ellipse(cx, cy, r, r, hx("#5CF2D6"), alpha=120)
        c.ellipse(cx, cy, r - 3, r - 3, hx("#9CFFE8"), alpha=150)

    body_d, body_m, body_h = hx("#1E827A"), hx("#49DEC8"), hx("#C2FFF7")
    if state == "hit":
        body_d, body_m, body_h = hx("#7A2844"), hx("#E86488"), hx("#FFD6E4")
    elif state == "work":
        # Energy tether downward
        for dy in range(10, 26, 3):
            c.ellipse(cx + int(math.sin(ang + dy * 0.4) * 2), cy + dy, 2.5, 2.5, hx("#FF9B3D"))
    elif state == "recovery":
        c.ellipse(cx, cy, 18, 18, hx("#9CFFE8"), alpha=130)

    # Cute bioluminescent spirit body + two glowing ears/antennae
    c.ellipse(cx, cy, 13, 12, body_d)
    c.ellipse(cx, cy - 1, 11, 10, body_m)
    c.ellipse(cx - 2, cy - 3, 6, 5, body_h)
    # Ears
    ear_w = int(round(math.sin(ang) * 2))
    c.line(cx - 6, cy - 10, cx - 9 + ear_w, cy - 18, 2.4, body_m)
    c.line(cx + 6, cy - 10, cx + 9 - ear_w, cy - 18, 2.4, body_m)
    c.ellipse(cx - 9 + ear_w, cy - 18, 2.2, 2.2, body_h)
    c.ellipse(cx + 9 - ear_w, cy - 18, 2.2, 2.2, body_h)
    # Eyes
    c.px(cx + 2, cy - 1, OUTLINE)
    c.px(cx + 6, cy - 1, OUTLINE)
    return c


def draw_emberling_frame(state, idx, total):
    c = PixelCanvas(68, 64, 700 + idx)
    t = idx / max(1, total)
    ang = t * math.tau
    cx, base = 34, 56
    rock_d, rock_m, rock_l = hx("#231D2E"), hx("#3E324D"), hx("#635275")
    glow_d, glow_m, glow_h = hx("#D94B18"), hx("#FF8C2B"), hx("#FFE28A")

    if state == "critical":
        c.ellipse(cx, base - 9, 18, 8, rock_d)
        c.ellipse(cx, base - 10, 14, 6, rock_m)
        c.px(cx + 8, base - 10, hx("#B33228"))
        return c

    if state == "skill":
        c.ellipse(cx, base - 18, 24, 16, hx("#FF6B2B"), alpha=140)
        c.ellipse(cx, base - 20, 18, 12, hx("#FFD07B"), alpha=170)
    elif state == "recovery":
        c.ellipse(cx, base - 16, 20, 14, hx("#FFE28A"), alpha=140)

    bob = int(round(math.sin(ang) * 2.0)) if state in ("idle", "work", "recovery") else -abs(int(round(math.sin(ang) * 3.0)))
    stride = int(round(math.sin(ang) * 4.5)) if state == "follow" else 0
    by = base - 16 + bob

    # Four sturdy legs
    c.rect(cx - 14 - stride, base - 10, cx - 9 - stride, base, rock_d)
    c.rect(cx - 5 + stride, base - 10, cx + stride, base, rock_m)
    c.rect(cx + 4 - stride, base - 10, cx + 9 - stride, base, rock_m)
    c.rect(cx + 10 + stride, base - 10, cx + 15 + stride, base, rock_d)
    # Compact armored mineral body
    c.ellipse(cx, by, 17, 11, rock_d)
    c.ellipse(cx, by - 1, 15, 9, rock_m)
    # Glowing dorsal ember crystals
    for dx, h in [(-8, 8), (0, 12), (8, 9)]:
        c.poly([(cx + dx - 3, by - 6), (cx + dx, by - 6 - h), (cx + dx + 3, by - 6)], glow_d)
        c.poly([(cx + dx - 1, by - 6), (cx + dx, by - 5 - h), (cx + dx + 1, by - 6)], glow_h)
    # Glowing amber magma cracks & eyes
    c.line(cx - 8, by, cx + 4, by + 2, 1.0, glow_m)
    c.ellipse(cx + 10, by - 2, 2.2, 2.0, glow_h if state != "hit" else hx("#FF4D6D"))
    return c


def main():
    out_root = sys.argv[1]
    specs = {
        "explorer": {
            "idle": 4, "walk": 6, "dash": 4, "mine": 6, "shoot": 4,
            "swim": 6, "climb": 6, "hit": 2, "down": 2, "revive": 3,
        },
        "lumen": {
            "idle": 4, "follow": 4, "work": 4, "skill": 4, "hit": 2, "critical": 2, "recovery": 3,
        },
        "emberling": {
            "idle": 4, "follow": 6, "work": 4, "skill": 4, "hit": 2, "critical": 2, "recovery": 3,
        },
    }
    drawers = {"explorer": draw_explorer_frame, "lumen": draw_lumen_frame, "emberling": draw_emberling_frame}
    total_files = 0
    for who, anims in specs.items():
        d = os.path.join(out_root, who)
        os.makedirs(d, exist_ok=True)
        for anim, count in anims.items():
            for i in range(count):
                path = os.path.join(d, f"{anim}_{i + 1:02d}.png")
                save_fixed(drawers[who](anim, i, count), path, scale=2)
                total_files += 1
    print(f"generated {total_files} animation frames in {out_root}")


if __name__ == "__main__":
    main()
