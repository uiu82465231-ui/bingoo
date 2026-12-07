#!/usr/bin/env python3
"""Pure-Python stdlib Semi-Pixel HD-2D icon generator for STARLiT Phase 4R.
Paints 12 Guardian Material icons, 6 Equipment Module icons, and the Guardian Energy Capsule icon
into assets/sprites/guardians_4r/ with crisp dark-navy outlines and STARLiT twilight highlights.
"""
import math, os, struct, zlib

OUT_DIR = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sprites", "guardians_4r"))
os.makedirs(OUT_DIR, exist_ok=True)


def write_png(path: str, w: int, h: int, pixels: bytearray) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack("!I", len(data)) + tag + data + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)
        raw.extend(pixels[y * stride : (y + 1) * stride])
    png = bytearray(b"\x89PNG\r\n\x1a\n")
    png.extend(chunk(b"IHDR", struct.pack("!IIBBBBB", w, h, 8, 6, 0, 0, 0)))
    png.extend(chunk(b"IDAT", zlib.compress(bytes(raw), 9)))
    png.extend(chunk(b"IEND", b""))
    with open(path, "wb") as f:
        f.write(png)


def make_canvas(w: int = 32, h: int = 32):
    return bytearray(w * h * 4)


def put(buf: bytearray, w: int, h: int, x: int, y: int, rgba):
    if 0 <= x < w and 0 <= y < h:
        i = (y * w + x) * 4
        buf[i : i + 4] = bytes(rgba)


def add_outline(buf: bytearray, w: int, h: int, outline=(18, 22, 42, 255)):
    copy = bytearray(buf)
    for y in range(h):
        for x in range(w):
            if copy[(y * w + x) * 4 + 3] == 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and copy[(ny * w + nx) * 4 + 3] > 200:
                        put(buf, w, h, x, y, outline)
                        break


def draw_gem(shape: str, c_dark, c_mid, c_hi, c_glow):
    w = h = 32
    buf = make_canvas(w, h)
    cx = cy = 15.5
    for y in range(3, 29):
        for x in range(3, 29):
            dx, dy = x - cx, y - cy
            inside = False
            if shape == "shard":
                inside = abs(dx) * 1.45 + abs(dy) * 0.85 < 10.5
            elif shape == "plate":
                inside = abs(dx) < 9.5 and abs(dy) < 9.5 and (abs(dx) + abs(dy) < 15.5)
            elif shape == "orb":
                inside = dx * dx + dy * dy < 92.0
            elif shape == "scale":
                inside = (dx * dx) / 72.0 + ((dy + 1.5) ** 2) / 95.0 < 1.0 and dy > -9.5
            elif shape == "module":
                inside = (abs(dx) < 10.0 and abs(dy) < 8.0) or (abs(dx) < 7.0 and abs(dy) < 10.0)
            elif shape == "capsule":
                inside = abs(dx) < 11.5 and abs(dy) < 10.5
            if not inside:
                continue
            shade = (dx * 0.5 + dy * 0.85) / 14.0
            if shape == "capsule":
                # Three glowing resonance chambers (magenta Brood, violet Crystal, cyan Abyssal)
                if -9 <= dx <= -4 and abs(dy) < 6.5:
                    col = (245, 78, 175, 255) if abs(dx + 6.5) < 1.5 else (175, 36, 118, 255)
                elif -2.5 <= dx <= 2.5 and abs(dy) < 6.5:
                    col = (195, 115, 255, 255) if abs(dx) < 1.5 else (118, 56, 200, 255)
                elif 4 <= dx <= 9 and abs(dy) < 6.5:
                    col = (80, 245, 255, 255) if abs(dx - 6.5) < 1.5 else (32, 155, 198, 255)
                else:
                    col = c_hi if shade < -0.2 else (c_mid if shade < 0.35 else c_dark)
            else:
                if abs(dx + 2.5) + abs(dy + 2.5) < 4.5:
                    col = c_glow
                elif shade < -0.18:
                    col = c_hi
                elif shade < 0.32:
                    col = c_mid
                else:
                    col = c_dark
            put(buf, w, h, x, y, col)
    add_outline(buf, w, h)
    return buf


ICONS = [
    # 12 Guardian Materials
    ("item_brood_shard.png", "shard", (125, 24, 78, 255), (218, 56, 138, 255), (255, 130, 195, 255), (255, 220, 240, 255)),
    ("item_sovereign_carapace.png", "plate", (78, 28, 66, 255), (156, 48, 116, 255), (224, 96, 168, 255), (255, 190, 224, 255)),
    ("item_resonant_bio_tissue.png", "orb", (40, 108, 86, 255), (86, 205, 154, 255), (156, 248, 202, 255), (225, 255, 238, 255)),
    ("item_venom_gland.png", "orb", (95, 22, 68, 255), (186, 54, 148, 255), (242, 118, 205, 255), (255, 210, 244, 255)),
    ("item_titan_shard.png", "shard", (68, 42, 138, 255), (138, 86, 235, 255), (195, 152, 255, 255), (236, 222, 255, 255)),
    ("item_resonant_crystal.png", "shard", (42, 92, 168, 255), (96, 182, 255, 255), (170, 226, 255, 255), (235, 250, 255, 255)),
    ("item_titan_heart_fragment.png", "orb", (118, 52, 180, 255), (198, 102, 255, 255), (236, 175, 255, 255), (255, 235, 255, 255)),
    ("item_reinforced_mineral_plate.png", "plate", (58, 66, 98, 255), (116, 132, 176, 255), (176, 196, 232, 255), (224, 238, 255, 255)),
    ("item_abyssal_shard.png", "shard", (18, 92, 128, 255), (42, 192, 224, 255), (126, 238, 255, 255), (218, 252, 255, 255)),
    ("item_leviathan_scale.png", "scale", (20, 74, 116, 255), (46, 148, 198, 255), (112, 216, 244, 255), (206, 246, 255, 255)),
    ("item_pressure_membrane.png", "plate", (26, 62, 106, 255), (56, 132, 188, 255), (120, 196, 238, 255), (212, 240, 255, 255)),
    ("item_abyssal_resonance_tissue.png", "orb", (24, 108, 136, 255), (62, 218, 226, 255), (148, 250, 248, 255), (228, 255, 254, 255)),
    # 6 Swappable Equipment Modules
    ("item_mod_damage.png", "module", (136, 36, 44, 255), (232, 78, 72, 255), (255, 150, 124, 255), (255, 225, 210, 255)),
    ("item_mod_efficiency.png", "module", (132, 92, 24, 255), (232, 176, 52, 255), (255, 224, 118, 255), (255, 246, 205, 255)),
    ("item_mod_mobility.png", "module", (28, 112, 92, 255), (64, 218, 172, 255), (146, 250, 218, 255), (225, 255, 244, 255)),
    ("item_mod_shield.png", "module", (34, 82, 152, 255), (78, 168, 248, 255), (156, 218, 255, 255), (228, 246, 255, 255)),
    ("item_mod_mining.png", "module", (124, 72, 34, 255), (214, 136, 62, 255), (252, 196, 118, 255), (255, 238, 205, 255)),
    ("item_mod_env.png", "module", (44, 102, 62, 255), (96, 198, 118, 255), (168, 242, 180, 255), (230, 255, 234, 255)),
    # Guardian Energy Capsule icon
    ("item_guardian_energy_capsule.png", "capsule", (52, 60, 88, 255), (96, 112, 148, 255), (158, 176, 212, 255), (235, 245, 255, 255)),
]


def main():
    for fname, shape, cd, cm, ch, cg in ICONS:
        buf = draw_gem(shape, cd, cm, ch, cg)
        write_png(os.path.join(OUT_DIR, fname), 32, 32, buf)
    print(f"Painted {len(ICONS)} Phase 4R Guardian icons -> {OUT_DIR}")


if __name__ == "__main__":
    main()
