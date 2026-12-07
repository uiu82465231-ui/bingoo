#!/usr/bin/env python3
"""Pure-Python PNG painter for STARLiT Phase 4S Semi-Pixel HD-2D icons (32x32).
Zero external dependencies (uses zlib + struct). Dark navy ink outlines (#0d1424)
and crisp bioluminescent highlights matching the STARLiT art bible.
"""
import os
import struct
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "sprites", "sandbox_4s")
os.makedirs(OUT, exist_ok=True)

INK = (13, 20, 36, 255)
TRANSPARENT = (0, 0, 0, 0)


def write_png(path, w, h, pixels):
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        for x in range(w):
            raw.extend(pixels[y * w + x])

    def chunk(tag, data):
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def new_canvas(w=32, h=32):
    return [TRANSPARENT] * (w * h)


def put(px, x, y, col, w=32, h=32):
    if 0 <= x < w and 0 <= y < h:
        px[y * w + x] = col


def rect(px, x0, y0, x1, y1, col):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(px, x, y, col)


def circle(px, cx, cy, r, col):
    for y in range(cy - r, cy + r + 1):
        for x in range(cx - r, cx + r + 1):
            if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r:
                put(px, x, y, col)


def add_outline(px, w=32, h=32):
    out = list(px)
    for y in range(h):
        for x in range(w):
            if px[y * w + x][3] == 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[ny * w + nx][3] > 0:
                        out[y * w + x] = INK
                        break
    return out


def paint_weapon(fname, body, glow, style):
    px = new_canvas()
    if style == "blade":
        # Diagonal glowing plasma blade
        for i in range(18):
            x, y = 7 + i, 24 - i
            rect(px, x, y - 1, x + 2, y + 1, glow)
            put(px, x + 1, y, (245, 252, 255, 255))
        rect(px, 5, 22, 10, 26, body)
        rect(px, 9, 19, 12, 23, (230, 195, 95, 255))
    elif style == "shotgun":
        rect(px, 5, 13, 25, 19, body)
        rect(px, 18, 12, 27, 14, glow)
        rect(px, 18, 17, 27, 19, glow)
        rect(px, 8, 19, 12, 24, (70, 82, 106, 255))
        rect(px, 12, 15, 16, 17, (240, 248, 255, 255))
    elif style == "lance":
        rect(px, 4, 15, 22, 17, body)
        for i in range(7):
            rect(px, 21 + i, 14 + (i // 3), 21 + i, 18 - (i // 3), glow)
        rect(px, 10, 13, 16, 19, glow)
        rect(px, 12, 15, 14, 17, (245, 250, 255, 255))
    elif style == "arc":
        rect(px, 6, 14, 21, 19, body)
        rect(px, 10, 19, 13, 24, (64, 78, 104, 255))
        rect(px, 21, 12, 26, 14, glow)
        rect(px, 21, 18, 26, 20, glow)
        circle(px, 26, 16, 2, (230, 250, 255, 255))
    else:
        rect(px, 5, 13, 25, 18, body)
        rect(px, 10, 18, 14, 23, (64, 78, 104, 255))
        rect(px, 13, 14, 23, 16, glow)
        rect(px, 25, 14, 27, 17, (240, 252, 255, 255))
    write_png(os.path.join(OUT, fname), 32, 32, add_outline(px))


def paint_supply(fname, liquid, cap, style):
    px = new_canvas()
    if style == "pack":
        rect(px, 7, 8, 24, 24, (58, 72, 98, 255))
        rect(px, 9, 10, 22, 22, liquid)
        rect(px, 14, 12, 17, 20, (245, 252, 255, 255))
        rect(px, 11, 15, 20, 17, (245, 252, 255, 255))
        rect(px, 12, 6, 19, 8, cap)
    elif style == "bowl":
        circle(px, 16, 18, 8, (72, 86, 112, 255))
        rect(px, 7, 10, 24, 16, TRANSPARENT)
        rect(px, 9, 15, 22, 19, liquid)
        put(px, 13, 12, (230, 255, 235, 255))
        put(px, 18, 11, (230, 255, 235, 255))
    else:
        rect(px, 13, 6, 18, 10, cap)
        circle(px, 16, 18, 7, (190, 225, 245, 255))
        circle(px, 16, 19, 5, liquid)
        put(px, 13, 16, (250, 255, 255, 255))
    write_png(os.path.join(OUT, fname), 32, 32, add_outline(px))


def paint_utility(fname, base, accent):
    px = new_canvas()
    rect(px, 6, 9, 25, 24, base)
    rect(px, 8, 11, 23, 17, accent)
    rect(px, 10, 13, 21, 15, (240, 252, 255, 255))
    rect(px, 9, 20, 14, 22, (255, 200, 90, 255))
    rect(px, 17, 20, 22, 22, accent)
    write_png(os.path.join(OUT, fname), 32, 32, add_outline(px))


def main():
    weapons = [
        ("item_pulse_rifle.png", (76, 94, 126, 255), (85, 235, 245, 255), "rifle"),
        ("item_plasma_shotgun.png", (92, 82, 116, 255), (255, 145, 65, 255), "shotgun"),
        ("item_crystal_resonance_weapon.png", (92, 74, 142, 255), (185, 118, 255, 255), "lance"),
        ("item_venom_pulse_weapon.png", (62, 102, 86, 255), (155, 255, 95, 255), "rifle"),
        ("item_arc_blaster.png", (68, 92, 138, 255), (110, 210, 255, 255), "arc"),
        ("item_plasma_blade.png", (76, 88, 114, 255), (90, 255, 225, 255), "blade"),
        ("item_tidal_pulse_weapon.png", (52, 98, 128, 255), (72, 240, 255, 255), "rifle"),
    ]
    for w in weapons:
        paint_weapon(*w)

    supplies = [
        ("item_restorative_broth.png", (100, 235, 145, 255), (210, 175, 100, 255), "bowl"),
        ("item_mineral_drink.png", (85, 215, 255, 255), (235, 200, 95, 255), "flask"),
        ("item_abyssal_supply_pack.png", (65, 225, 245, 255), (185, 120, 255, 255), "pack"),
        ("item_companion_feed_pack.png", (255, 175, 95, 255), (115, 240, 175, 255), "pack"),
    ]
    for s in supplies:
        paint_supply(*s)

    utilities = [
        ("item_expedition_supply_station.png", (68, 86, 116, 255), (95, 240, 185, 255)),
        ("item_equipment_rack.png", (82, 86, 112, 255), (255, 175, 80, 255)),
        ("item_repair_terminal.png", (66, 94, 122, 255), (90, 220, 255, 255)),
        ("item_exploration_beacon.png", (74, 82, 118, 255), (255, 115, 185, 255)),
        ("item_guardian_trophy_display.png", (84, 72, 124, 255), (185, 120, 255, 255)),
    ]
    for u in utilities:
        paint_utility(*u)

    print(f"Painted {len(weapons) + len(supplies) + len(utilities)} Phase 4S semi-pixel PNG icons into {OUT}")


if __name__ == "__main__":
    main()
