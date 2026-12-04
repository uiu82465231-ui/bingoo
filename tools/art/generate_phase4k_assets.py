#!/usr/bin/env python3
"""
Generate crisp transparent Semi-Pixel HD-2D PNG assets for STARLiT Phase 4K
(Underground World, 5 Cave Layers, 5 Destructible Walls, 11 Creatures,
Aethron Miniboss, 7 Underground Structures, 13 Resources, 6 Equipment).
Stdlib-only (zlib + struct), 100% alpha-transparent, zero white fringes.
"""
import os, struct, zlib, math

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
UG_DIR = os.path.join(ROOT, "assets", "sprites", "underground_4k")
RES_DIR = os.path.join(ROOT, "assets", "sprites", "resources_4j")
OUT_DIR = os.path.join(ROOT, "assets", "sprites", "outpost")
for d in (UG_DIR, RES_DIR, OUT_DIR):
    os.makedirs(d, exist_ok=True)


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = bytearray(w * h * 4)

    def put(self, x, y, c):
        xi, yi = int(x), int(y)
        if 0 <= xi < self.w and 0 <= yi < self.h:
            i = (yi * self.w + xi) * 4
            a = c[3]
            if a == 255 or self.px[i + 3] == 0:
                self.px[i:i + 4] = bytes(c)
            elif a > 0:
                sa = a / 255.0
                da = self.px[i + 3] / 255.0
                oa = sa + da * (1.0 - sa)
                if oa > 0:
                    for ch in range(3):
                        self.px[i + ch] = int((c[ch] * sa + self.px[i + ch] * da * (1.0 - sa)) / oa)
                    self.px[i + 3] = int(oa * 255)

    def rect(self, x, y, w, h, c):
        for yy in range(int(y), int(y + h)):
            for xx in range(int(x), int(x + w)):
                self.put(xx, yy, c)

    def ellipse(self, cx, cy, rx, ry, c):
        for yy in range(int(cy - ry - 1), int(cy + ry + 2)):
            for xx in range(int(cx - rx - 1), int(cx + rx + 2)):
                dx = (xx - cx) / max(0.5, rx)
                dy = (yy - cy) / max(0.5, ry)
                if dx * dx + dy * dy <= 1.0:
                    self.put(xx, yy, c)

    def poly(self, pts, c):
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        minx, maxx = max(0, int(min(xs))), min(self.w - 1, int(max(xs)) + 1)
        miny, maxy = max(0, int(min(ys))), min(self.h - 1, int(max(ys)) + 1)
        n = len(pts)
        for y in range(miny, maxy + 1):
            for x in range(minx, maxx + 1):
                inside = False
                j = n - 1
                for i in range(n):
                    xi, yi = pts[i]
                    xj, yj = pts[j]
                    if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / ((yj - yi) or 1e-6) + xi):
                        inside = not inside
                    j = i
                if inside:
                    self.put(x, y, c)

    def line(self, x0, y0, x1, y1, c, thick=1):
        steps = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for s in range(steps + 1):
            t = s / max(1, steps)
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            if thick <= 1:
                self.put(x, y, c)
            else:
                self.ellipse(x, y, thick * 0.5, thick * 0.5, c)

    def outline(self, col=(14, 18, 34, 255)):
        src = bytes(self.px)
        w, h = self.w, self.h
        for y in range(h):
            for x in range(w):
                if src[(y * w + x) * 4 + 3] > 20:
                    continue
                hit = False
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[(ny * w + nx) * 4 + 3] > 120:
                        hit = True
                        break
                if hit:
                    self.put(x, y, col)

    def save(self, path):
        raw = bytearray()
        row = self.w * 4
        for y in range(self.h):
            raw.append(0)
            raw.extend(self.px[y * row:(y + 1) * row])
        def chunk(tag, data):
            return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)
        ihdr = struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
        with open(path, "wb") as f:
            f.write(png)


INK = (14, 16, 30, 255)


def make_wall(path, base, hi, accent, cracked=False, style="stone"):
    c = Canvas(96, 96)
    c.poly([(10, 88), (14, 20), (34, 10), (66, 12), (84, 24), (86, 88)], base)
    c.poly([(18, 84), (20, 26), (42, 16), (62, 20), (74, 30), (74, 84)], hi)
    if style == "crystal":
        c.poly([(24, 52), (34, 16), (44, 48)], accent)
        c.poly([(50, 62), (62, 22), (72, 58)], accent)
        c.poly([(36, 76), (48, 36), (58, 74)], (210, 245, 255, 255))
    elif style == "root":
        for i in range(4):
            c.line(18 + i * 16, 14, 28 + i * 12, 86, accent, 5)
            c.line(78 - i * 14, 18, 22 + i * 16, 78, hi, 3)
        c.ellipse(48, 48, 10, 10, (130, 255, 195, 255))
    elif style == "alien":
        c.rect(24, 24, 48, 56, hi)
        c.rect(32, 32, 32, 40, base)
        c.line(48, 24, 48, 80, accent, 3)
        c.line(24, 52, 72, 52, accent, 3)
        c.ellipse(48, 52, 9, 9, accent)
    else:
        c.ellipse(34, 44, 10, 8, accent)
        c.ellipse(60, 62, 12, 9, accent)
    if cracked:
        c.line(30, 22, 48, 52, INK, 3)
        c.line(48, 52, 66, 36, INK, 3)
        c.line(48, 52, 38, 80, INK, 3)
        c.line(48, 52, 68, 76, accent, 2)
    c.outline(INK)
    c.save(path)


def make_creature(path, body_c, hi_c, glow_c, shape="crawler"):
    c = Canvas(96, 96)
    if shape == "weaver":
        for a in (-0.8, -0.35, 0.35, 0.8):
            c.line(48, 54, 48 + math.sin(a) * 36, 82, body_c, 4)
            c.line(48, 48, 48 - math.sin(a) * 34, 78, body_c, 4)
        c.ellipse(48, 46, 20, 16, body_c)
        c.ellipse(48, 42, 14, 10, hi_c)
        c.ellipse(41, 44, 4, 4, glow_c)
        c.ellipse(55, 44, 4, 4, glow_c)
        c.ellipse(48, 36, 3, 3, glow_c)
    elif shape == "mite":
        c.ellipse(48, 58, 20, 14, body_c)
        c.ellipse(48, 54, 14, 9, hi_c)
        for dx in (-14, -6, 6, 14):
            c.line(48 + dx, 66, 48 + dx * 1.4, 80, body_c, 3)
        c.ellipse(48, 44, 12, 9, glow_c)
    elif shape == "grazer":
        c.ellipse(48, 54, 26, 16, body_c)
        c.ellipse(46, 50, 18, 10, hi_c)
        c.ellipse(26, 46, 11, 9, hi_c)
        c.ellipse(22, 44, 3, 3, glow_c)
        for lx in (32, 42, 54, 64):
            c.rect(lx, 66, 5, 16, body_c)
        c.ellipse(54, 40, 8, 5, glow_c)
    elif shape == "jelly":
        c.ellipse(48, 34, 24, 18, body_c)
        c.ellipse(48, 30, 16, 10, glow_c)
        for tx in (32, 42, 52, 62):
            c.line(tx, 48, tx + math.sin(tx) * 6, 84, hi_c, 3)
    elif shape == "fish":
        c.poly([(14, 48), (38, 30), (68, 36), (84, 48), (68, 60), (38, 66)], body_c)
        c.poly([(24, 48), (44, 36), (64, 48), (44, 60)], hi_c)
        c.poly([(16, 48), (6, 34), (6, 62)], glow_c)
        c.ellipse(66, 44, 4, 4, glow_c)
    elif shape == "stalker":
        c.ellipse(48, 44, 20, 26, body_c)
        c.ellipse(48, 38, 13, 16, hi_c)
        c.line(34, 64, 26, 86, body_c, 5)
        c.line(62, 64, 70, 86, body_c, 5)
        c.ellipse(42, 34, 4, 4, glow_c)
        c.ellipse(54, 34, 4, 4, glow_c)
        c.line(48, 18, 62, 12, glow_c, 3)
        c.ellipse(64, 12, 6, 6, glow_c)
    elif shape == "shell":
        c.ellipse(48, 58, 28, 18, body_c)
        c.ellipse(48, 52, 22, 13, hi_c)
        c.ellipse(48, 50, 10, 6, glow_c)
        for lx in (28, 38, 56, 66):
            c.rect(lx, 72, 5, 10, body_c)
    elif shape == "burrower":
        c.poly([(20, 84), (32, 24), (48, 12), (64, 24), (76, 84)], body_c)
        c.poly([(30, 80), (40, 32), (48, 22), (56, 32), (66, 80)], hi_c)
        c.poly([(42, 48), (48, 20), (54, 48)], glow_c)
        c.ellipse(40, 52, 4, 4, glow_c)
        c.ellipse(56, 52, 4, 4, glow_c)
    else:  # crawler
        c.ellipse(48, 58, 24, 16, body_c)
        c.ellipse(48, 52, 17, 11, hi_c)
        c.poly([(36, 46), (48, 22), (60, 46)], glow_c)
        for lx in (24, 34, 60, 70):
            c.line(lx, 64, lx + (-8 if lx < 48 else 8), 80, body_c, 4)
        c.ellipse(42, 56, 3, 3, glow_c)
        c.ellipse(54, 56, 3, 3, glow_c)
    c.outline(INK)
    c.save(path)


def make_aethron(path, pose="idle"):
    c = Canvas(160, 160)
    metal = (42, 48, 72, 255)
    plate = (68, 78, 112, 255)
    gold = (232, 184, 78, 255)
    core = (95, 245, 255, 255) if pose in ("idle", "shield") else (255, 92, 112, 255)
    if pose == "defeated":
        core = (70, 80, 95, 255)
    # Floating outer sentinel wings
    spread = 14 if pose in ("attack", "telegraph") else 0
    c.poly([(22 - spread, 44), (48, 28), (54, 88), (28 - spread, 102)], metal)
    c.poly([(138 + spread, 44), (112, 28), (106, 88), (132 + spread, 102)], metal)
    c.poly([(28 - spread, 50), (46, 38), (48, 82), (34 - spread, 92)], gold)
    c.poly([(132 + spread, 50), (114, 38), (112, 82), (126 + spread, 92)], gold)
    # Central monolithic sentinel chassis
    c.poly([(54, 24), (80, 12), (106, 24), (112, 92), (96, 138), (64, 138), (48, 92)], metal)
    c.poly([(62, 32), (80, 22), (98, 32), (102, 86), (90, 126), (70, 126), (58, 86)], plate)
    # Crown & gold ribs
    c.rect(64, 30, 32, 8, gold)
    c.rect(66, 98, 28, 7, gold)
    # Core eye & exposed weak-point reactor
    c.ellipse(80, 64, 18, 18, (20, 28, 48, 255))
    c.ellipse(80, 64, 12 if pose != "defeated" else 7, 12 if pose != "defeated" else 7, core)
    if pose == "shield":
        for a in range(0, 360, 8):
            rad = math.radians(a)
            c.ellipse(80 + math.cos(rad) * 56, 74 + math.sin(rad) * 56, 4, 4, (90, 235, 255, 210))
    if pose == "attack":
        c.rect(72, 76, 16, 76, (255, 110, 130, 230))
        c.rect(76, 76, 8, 76, (255, 245, 220, 255))
    c.outline(INK)
    c.save(path)


def make_structure(path, kind):
    c = Canvas(96, 96)
    steel = (58, 70, 96, 255)
    dark = (32, 38, 56, 255)
    cyan = (88, 245, 238, 255)
    amber = (255, 188, 72, 255)
    mint = (112, 248, 188, 255)
    if kind == "portable_light_beacon":
        c.rect(36, 72, 24, 14, dark)
        c.rect(44, 28, 8, 46, steel)
        c.ellipse(48, 24, 14, 14, amber)
        c.ellipse(48, 24, 7, 7, (255, 248, 215, 255))
    elif kind == "underground_shelter":
        c.poly([(10, 84), (16, 36), (48, 18), (80, 36), (86, 84)], steel)
        c.poly([(22, 82), (26, 44), (48, 30), (70, 44), (74, 82)], dark)
        c.rect(38, 52, 20, 30, amber)
        c.rect(26, 42, 44, 6, cyan)
    elif kind == "air_purifier":
        c.rect(22, 24, 52, 62, steel)
        c.rect(28, 30, 40, 24, dark)
        c.ellipse(48, 42, 12, 10, mint)
        c.rect(30, 60, 36, 18, dark)
        for x in range(34, 64, 6):
            c.rect(x, 63, 3, 12, cyan)
    elif kind == "reinforced_support":
        c.rect(28, 14, 40, 12, steel)
        c.rect(36, 26, 24, 50, dark)
        c.rect(42, 28, 12, 46, steel)
        c.rect(24, 76, 48, 12, steel)
        c.rect(38, 48, 20, 5, amber)
    elif kind == "mining_elevator":
        c.rect(14, 10, 68, 78, dark)
        c.rect(18, 14, 8, 70, steel)
        c.rect(70, 14, 8, 70, steel)
        c.rect(26, 14, 44, 10, amber)
        c.rect(26, 68, 44, 14, steel)
        c.rect(34, 28, 28, 38, (24, 44, 66, 255))
        c.line(48, 28, 48, 66, cyan, 3)
        c.poly([(40, 44), (48, 32), (56, 44)], cyan)
        c.poly([(40, 52), (48, 64), (56, 52)], amber)
    elif kind == "emergency_supply_locker":
        c.rect(20, 26, 56, 60, steel)
        c.rect(26, 32, 44, 48, dark)
        c.rect(32, 42, 32, 8, mint)
        c.rect(44, 36, 8, 20, mint)
        c.rect(30, 68, 36, 6, amber)
    elif kind == "underground_power_relay":
        c.rect(26, 64, 44, 22, dark)
        c.rect(34, 28, 28, 38, steel)
        c.ellipse(48, 24, 12, 10, cyan)
        c.rect(42, 38, 12, 20, amber)
    elif kind == "ancient_door":
        c.rect(12, 10, 72, 78, dark)
        c.rect(18, 16, 60, 68, (64, 58, 48, 255))
        c.rect(46, 16, 4, 68, cyan)
        c.ellipse(48, 48, 14, 14, (232, 184, 78, 255))
        c.ellipse(48, 48, 7, 7, cyan)
    elif kind == "ancient_console":
        c.rect(24, 54, 48, 32, dark)
        c.rect(30, 32, 36, 26, steel)
        c.rect(34, 36, 28, 16, cyan)
        c.ellipse(48, 22, 10, 8, (232, 184, 78, 255))
    elif kind == "descent_shaft":
        c.ellipse(48, 64, 34, 20, dark)
        c.ellipse(48, 64, 24, 13, (12, 10, 22, 255))
        c.rect(32, 18, 5, 52, amber)
        c.rect(59, 18, 5, 52, amber)
        for ry in range(26, 66, 10):
            c.rect(34, ry, 28, 4, steel)
    c.outline(INK)
    c.save(path)


def make_icon(path, col1, col2, shape="gem"):
    c = Canvas(48, 48)
    if shape == "gem":
        c.poly([(24, 6), (38, 18), (34, 40), (14, 40), (10, 18)], col1)
        c.poly([(24, 10), (33, 20), (24, 36), (15, 20)], col2)
    elif shape == "fiber":
        for dx in (-8, 0, 8):
            c.line(24 + dx, 10, 24 - dx * 0.5, 38, col1, 4)
        c.ellipse(24, 24, 9, 6, col2)
    elif shape == "ingot":
        c.poly([(8, 32), (16, 18), (38, 18), (42, 32)], col1)
        c.poly([(14, 28), (18, 20), (34, 20), (36, 28)], col2)
    elif shape == "chip":
        c.rect(12, 12, 24, 24, col1)
        c.rect(17, 17, 14, 14, col2)
        for p in (16, 24, 32):
            c.rect(p - 1, 7, 3, 5, col2)
            c.rect(p - 1, 36, 3, 5, col2)
    elif shape == "core":
        c.ellipse(24, 24, 16, 16, col1)
        c.ellipse(24, 24, 9, 9, col2)
        c.ellipse(24, 24, 4, 4, (255, 255, 255, 255))
    elif shape == "gear":
        c.ellipse(24, 24, 15, 15, col1)
        c.rect(18, 14, 12, 20, col2)
        c.ellipse(24, 24, 6, 6, (235, 250, 255, 255))
    elif shape == "canister":
        c.rect(15, 12, 18, 28, col1)
        c.rect(19, 8, 10, 5, col2)
        c.rect(18, 18, 12, 14, col2)
    c.outline(INK)
    c.save(path)


# 1. 5 Destructible Walls (intact + cracked)
WALLS = [
    ("soft_sediment",         (104, 86, 74, 255),  (138, 114, 96, 255),  (186, 154, 118, 255), "stone"),
    ("basalt_wall",           (54, 58, 78, 255),   (82, 88, 114, 255),   (238, 146, 68, 255),  "stone"),
    ("crystalline_barrier",   (72, 48, 128, 255),  (124, 86, 198, 255),  (108, 240, 255, 255), "crystal"),
    ("ancient_root_barrier",  (48, 72, 56, 255),   (78, 120, 86, 255),   (112, 244, 178, 255), "root"),
    ("reinforced_alien_wall", (44, 52, 74, 255),   (88, 96, 126, 255),   (236, 190, 84, 255),  "alien"),
]
for wid, b, h, a, st in WALLS:
    make_wall(os.path.join(UG_DIR, f"wall_{wid}.png"), b, h, a, False, st)
    make_wall(os.path.join(UG_DIR, f"wall_{wid}_cracked.png"), b, h, a, True, st)

# 2. 11 New Underground Creatures + Defense Drone
CREATURES = [
    ("prism_crawler",       (66, 52, 122, 255),  (108, 86, 186, 255),  (110, 245, 255, 255), "crawler"),
    ("root_weaver",         (48, 84, 62, 255),   (84, 148, 102, 255),  (164, 255, 146, 255), "weaver"),
    ("spore_mite",          (92, 56, 124, 255),  (142, 92, 186, 255),  (188, 255, 124, 255), "mite"),
    ("hollow_grazer",       (62, 102, 88, 255),  (102, 166, 142, 255), (144, 255, 212, 255), "grazer"),
    ("cave_glowfin",        (34, 98, 126, 255),  (68, 172, 204, 255),  (124, 255, 242, 255), "fish"),
    ("pale_shellback",      (86, 114, 134, 255), (146, 184, 204, 255), (120, 246, 232, 255), "shell"),
    ("blind_stalker",       (44, 66, 86, 255),   (86, 122, 146, 255),  (255, 118, 142, 255), "stalker"),
    ("subterranean_jelly",  (38, 112, 144, 255), (92, 206, 232, 255),  (154, 255, 248, 255), "jelly"),
    ("magma_shellback",     (52, 42, 54, 255),   (94, 58, 62, 255),    (255, 138, 48, 255),  "shell"),
    ("obsidian_crawler",    (34, 34, 52, 255),   (66, 62, 94, 255),    (255, 112, 64, 255),  "crawler"),
    ("crystal_burrower",    (58, 44, 86, 255),   (112, 74, 152, 255),  (255, 192, 76, 255),  "burrower"),
    ("defense_drone",       (54, 66, 94, 255),   (106, 124, 162, 255), (255, 96, 124, 255),  "jelly"),
]
for cid, b, h, g, sh in CREATURES:
    make_creature(os.path.join(UG_DIR, f"creature_{cid}.png"), b, h, g, sh)

# 3. Aethron Miniboss poses
for pose in ("idle", "telegraph", "attack", "shield", "defeated"):
    make_aethron(os.path.join(UG_DIR, f"aethron_{pose}.png"), pose)

# 4. 7 Underground Structures + Ruins props
STRUCTS = [
    "portable_light_beacon", "underground_shelter", "air_purifier",
    "reinforced_support", "mining_elevator", "emergency_supply_locker",
    "underground_power_relay", "ancient_door", "ancient_console", "descent_shaft",
]
for s in STRUCTS:
    make_structure(os.path.join(OUT_DIR, f"{s}.png"), s)
    make_structure(os.path.join(UG_DIR, f"{s}.png"), s)

# 5. 13 Underground Resource Icons + 6 Underground Equipment Icons
ICONS = [
    ("root_fiber",                (64, 146, 96, 255),  (138, 255, 184, 255), "fiber"),
    ("mycelium_cluster",          (118, 76, 164, 255), (192, 142, 255, 255), "core"),
    ("cave_crystal_dust",         (76, 182, 224, 255), (164, 248, 255, 255), "gem"),
    ("obsidian_alloy",            (48, 46, 72, 255),   (255, 134, 62, 255),  "ingot"),
    ("thermal_crystal",           (194, 72, 46, 255),  (255, 212, 92, 255),  "gem"),
    ("dense_mineral_core",        (72, 82, 108, 255),  (255, 174, 82, 255),  "core"),
    ("deep_cavern_prism",         (118, 56, 206, 255), (124, 245, 255, 255), "gem"),
    ("proto_tech_fragment",       (86, 114, 148, 255), (238, 194, 92, 255),  "chip"),
    ("ancient_circuit",           (46, 124, 142, 255), (112, 255, 238, 255), "chip"),
    ("relic_core",                (176, 128, 52, 255), (120, 248, 255, 255), "core"),
    ("alien_memory_crystal",      (68, 112, 212, 255), (176, 244, 255, 255), "gem"),
    ("void_alloy",                (54, 42, 92, 255),   (202, 138, 255, 255), "ingot"),
    ("ancient_technology_core",   (224, 174, 62, 255), (112, 252, 255, 255), "core"),
    ("portable_air_filter",       (64, 136, 112, 255), (144, 255, 212, 255), "gear"),
    ("enhanced_explorer_lamp",    (212, 152, 54, 255), (255, 244, 172, 255), "gear"),
    ("thermal_protection_module", (176, 76, 52, 255),  (255, 198, 92, 255),  "gear"),
    ("advanced_air_filter",       (58, 138, 172, 255), (142, 250, 255, 255), "gear"),
    ("emergency_oxygen_canister", (52, 148, 192, 255), (154, 248, 255, 255), "canister"),
    ("deep_mining_upgrade",       (122, 82, 182, 255), (255, 204, 88, 255),  "gear"),
]
for iid, c1, c2, sh in ICONS:
    make_icon(os.path.join(RES_DIR, f"icon_{iid}.png"), c1, c2, sh)

print(f"Generated Phase 4K assets: {len(WALLS)*2} walls, {len(CREATURES)} creatures, 5 Aethron poses, {len(STRUCTS)} structures, {len(ICONS)} icons.")
