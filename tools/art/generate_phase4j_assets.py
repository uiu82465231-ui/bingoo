"""Generate Semi-Pixel HD-2D transparent PNG assets for STARLiT Phase 4J.
Matches the 3 attached concept art bibles:
- Deep navy ink outlines (#0b1020)
- Teal/mint bioluminescence (#38f2d8 / #7affea)
- Warm amber safe/industrial glow (#ffb44c / #ff8533)
- Violet/magenta crystal & cave glow (#c06cff / #ff64c8)
- 100% clean alpha transparency (zero white fringes or square backgrounds).
Uses only Python stdlib (zlib + struct) so it runs identically anywhere with zero dependencies.
"""
import math
import os
import struct
import zlib

OUT_RES = r"C:\Users\uiu82\Documents\Codex\2026-11-27\new-chat-2\work\starlit-night-playtest\assets\sprites\resources_4j"
OUT_OUTPOST = r"C:\Users\uiu82\Documents\Codex\2026-11-27\new-chat-2\work\starlit-night-playtest\assets\sprites\outpost"
os.makedirs(OUT_RES, exist_ok=True)
os.makedirs(OUT_OUTPOST, exist_ok=True)

OUTLINE = (11, 16, 32, 255)


class Canvas:
    def __init__(self, w: int, h: int):
        self.w = w
        self.h = h
        self.px = bytearray(w * h * 4)

    def put(self, x: int, y: int, col):
        if 0 <= x < self.w and 0 <= y < self.h:
            i = (y * self.w + x) * 4
            a = col[3]
            if a == 255:
                self.px[i:i + 4] = bytes(col)
            elif a > 0:
                da = self.px[i + 3]
                if da == 0:
                    self.px[i:i + 4] = bytes(col)
                else:
                    fa = a / 255.0
                    inv = 1.0 - fa
                    self.px[i] = min(255, int(col[0] * fa + self.px[i] * inv))
                    self.px[i + 1] = min(255, int(col[1] * fa + self.px[i + 1] * inv))
                    self.px[i + 2] = min(255, int(col[2] * fa + self.px[i + 2] * inv))
                    self.px[i + 3] = min(255, int(a + da * inv))

    def get_a(self, x: int, y: int) -> int:
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[(y * self.w + x) * 4 + 3]
        return 0

    def fill_rect(self, x0: int, y0: int, w: int, h: int, col):
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                self.put(x, y, col)

    def fill_ellipse(self, cx: float, cy: float, rx: float, ry: float, col):
        if rx <= 0 or ry <= 0:
            return
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                dx = (x - cx) / rx
                dy = (y - cy) / ry
                if dx * dx + dy * dy <= 1.0:
                    self.put(x, y, col)

    def fill_poly(self, pts, col):
        ys = [p[1] for p in pts]
        min_y, max_y = max(0, int(min(ys))), min(self.h - 1, int(max(ys)))
        n = len(pts)
        for y in range(min_y, max_y + 1):
            xs = []
            for i in range(n):
                x1, y1 = pts[i]
                x2, y2 = pts[(i + 1) % n]
                if (y1 <= y < y2) or (y2 <= y < y1):
                    xs.append(x1 + (y - y1) * (x2 - x1) / (y2 - y1))
            xs.sort()
            for j in range(0, len(xs) - 1, 2):
                for x in range(int(xs[j]), int(xs[j + 1]) + 1):
                    self.put(x, y, col)

    def draw_line(self, x0: float, y0: float, x1: float, y1: float, thickness: float, col):
        steps = max(1, int(math.hypot(x1 - x0, y1 - y0) * 2))
        r = thickness * 0.5
        for s in range(steps + 1):
            t = s / steps
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            self.fill_ellipse(x, y, r, r, col)

    def add_outline(self, col=OUTLINE, thickness: int = 1):
        solid = [self.get_a(x, y) > 160 for y in range(self.h) for x in range(self.w)]
        to_draw = []
        for y in range(self.h):
            for x in range(self.w):
                if solid[y * self.w + x]:
                    continue
                found = False
                for dy in range(-thickness, thickness + 1):
                    for dx in range(-thickness, thickness + 1):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < self.w and 0 <= ny < self.h and solid[ny * self.w + nx]:
                            found = True
                            break
                    if found:
                        break
                if found:
                    to_draw.append((x, y))
        for x, y in to_draw:
            self.put(x, y, col)

    def save_png(self, path: str):
        raw = bytearray()
        stride = self.w * 4
        for y in range(self.h):
            raw.append(0)
            raw.extend(self.px[y * stride:(y + 1) * stride])

        def chunk(tag: bytes, data: bytes) -> bytes:
            return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)

        ihdr = struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
        with open(path, "wb") as f:
            f.write(png)


def make_icon(name: str, draw_fn):
    c = Canvas(48, 48)
    draw_fn(c)
    c.add_outline(OUTLINE, 2)
    c.save_png(os.path.join(OUT_RES, f"icon_{name}.png"))


# --- 1. Resource & Tool Icons (48x48 Semi-Pixel HD-2D) ---

def draw_alien_wood(c: Canvas):
    c.fill_poly([(10, 30), (34, 14), (40, 22), (16, 38)], (82, 56, 78, 255))
    c.fill_poly([(12, 28), (33, 14), (36, 18), (15, 32)], (118, 82, 108, 255))
    c.fill_ellipse(13, 34, 5, 5, (148, 108, 128, 255))
    c.fill_ellipse(13, 34, 2.5, 2.5, (92, 62, 86, 255))
    c.draw_line(19, 28, 34, 18, 2.2, (72, 238, 212, 255))

def draw_basalt_core(c: Canvas):
    c.fill_poly([(10, 34), (16, 14), (32, 12), (39, 26), (33, 38), (15, 38)], (56, 68, 92, 255))
    c.fill_poly([(16, 14), (32, 12), (28, 24), (14, 24)], (88, 104, 134, 255))
    c.fill_ellipse(25, 26, 6, 6, (255, 168, 72, 255))
    c.fill_ellipse(25, 26, 3, 3, (255, 232, 152, 255))

def draw_bio_filament(c: Canvas):
    for off, col in [(-6, (44, 188, 162, 255)), (0, (76, 242, 206, 255)), (6, (132, 255, 228, 255))]:
        c.draw_line(14 + off, 38, 24 + off * 0.5, 24, 3.5, col)
        c.draw_line(24 + off * 0.5, 24, 32 + off * 0.4, 11, 3.0, col)
    c.fill_ellipse(24, 24, 4, 4, (255, 216, 110, 255))

def draw_lumina_sap(c: Canvas):
    c.fill_poly([(24, 8), (36, 25), (34, 36), (24, 40), (14, 36), (12, 25)], (245, 162, 48, 255))
    c.fill_ellipse(24, 28, 9, 9, (255, 212, 92, 255))
    c.fill_ellipse(21, 23, 3.5, 5, (255, 248, 198, 255))

def draw_cavern_prism(c: Canvas):
    c.fill_poly([(24, 6), (37, 22), (24, 42), (11, 22)], (142, 74, 238, 255))
    c.fill_poly([(24, 6), (37, 22), (24, 25)], (218, 146, 255, 255))
    c.fill_poly([(24, 6), (11, 22), (24, 25)], (98, 226, 255, 255))
    c.fill_ellipse(24, 21, 3.5, 3.5, (255, 255, 255, 255))

def draw_shed_shell(c: Canvas):
    c.fill_ellipse(24, 28, 15, 11, (64, 134, 156, 255))
    c.fill_ellipse(24, 24, 12, 8, (98, 194, 212, 255))
    c.fill_ellipse(24, 22, 6, 4, (162, 244, 248, 255))
    c.draw_line(13, 30, 35, 30, 2.5, (38, 76, 98, 255))

def draw_chitin_plate(c: Canvas):
    c.fill_poly([(12, 14), (24, 9), (36, 14), (34, 34), (24, 40), (14, 34)], (126, 48, 98, 255))
    c.fill_poly([(16, 16), (24, 12), (32, 16), (24, 26)], (188, 78, 146, 255))
    c.draw_line(15, 27, 33, 27, 2.2, (74, 26, 62, 255))

def draw_spore_dust(c: Canvas):
    c.fill_ellipse(24, 31, 13, 8, (148, 88, 208, 255))
    c.fill_ellipse(24, 27, 10, 6, (196, 132, 248, 255))
    for px, py in [(16, 17), (25, 13), (32, 19), (21, 22), (29, 25)]:
        c.fill_ellipse(px, py, 2.5, 2.5, (124, 255, 222, 255))

def draw_luminous_tissue(c: Canvas):
    c.fill_ellipse(24, 24, 13, 10, (56, 218, 204, 255))
    c.fill_ellipse(22, 22, 8, 6, (144, 255, 240, 255))
    c.fill_ellipse(28, 27, 5, 4, (226, 132, 255, 255))

def draw_crystal_fragment(c: Canvas):
    c.fill_poly([(14, 38), (19, 10), (26, 16), (23, 38)], (92, 214, 255, 255))
    c.fill_poly([(24, 38), (32, 16), (37, 24), (31, 38)], (164, 118, 255, 255))
    c.fill_poly([(19, 10), (23, 18), (18, 26)], (218, 250, 255, 255))

def draw_abyssal_resin(c: Canvas):
    c.fill_ellipse(24, 26, 13, 13, (34, 78, 148, 255))
    c.fill_ellipse(22, 23, 9, 9, (64, 148, 228, 255))
    c.fill_ellipse(20, 20, 4, 4, (142, 238, 255, 255))

def draw_refined_alloy(c: Canvas):
    c.fill_poly([(8, 28), (18, 16), (38, 16), (40, 26), (30, 36), (10, 36)], (168, 186, 208, 255))
    c.fill_poly([(18, 16), (38, 16), (32, 24), (12, 24)], (228, 240, 252, 255))
    c.draw_line(14, 30, 31, 30, 2.5, (255, 188, 78, 255))

def draw_treated_timber(c: Canvas):
    c.fill_rect(10, 14, 28, 8, (138, 96, 112, 255))
    c.fill_rect(10, 24, 28, 8, (112, 76, 94, 255))
    c.fill_rect(12, 15, 24, 3, (176, 132, 144, 255))
    c.fill_rect(16, 13, 4, 20, (238, 174, 76, 255))
    c.fill_rect(28, 13, 4, 20, (238, 174, 76, 255))

def draw_fiber_weave(c: Canvas):
    for i in range(3):
        c.fill_rect(10, 12 + i * 9, 28, 5, (64, 212, 186, 255))
        c.fill_rect(12 + i * 9, 10, 5, 28, (116, 248, 224, 255))

def draw_bio_fuel_cell(c: Canvas):
    c.fill_rect(14, 10, 20, 28, (54, 74, 96, 255))
    c.fill_rect(18, 7, 12, 4, (176, 194, 214, 255))
    c.fill_rect(17, 14, 14, 20, (255, 192, 64, 255))
    c.fill_rect(19, 16, 5, 16, (255, 242, 168, 255))

def draw_tool(c: Canvas, head_col, accent_col, style: str):
    c.draw_line(12, 36, 30, 18, 4.5, (112, 124, 148, 255))
    if style == "pick":
        c.fill_poly([(18, 10), (34, 12), (38, 26), (31, 21), (26, 16)], head_col)
        c.draw_line(22, 12, 35, 22, 2.2, accent_col)
    elif style == "cutter":
        c.fill_poly([(24, 10), (38, 10), (38, 24), (27, 22)], head_col)
        c.draw_line(27, 11, 37, 21, 2.5, accent_col)
    else:
        c.fill_ellipse(31, 17, 9, 9, head_col)
        c.fill_ellipse(31, 17, 4.5, 4.5, accent_col)


for nm, fn in [
    ("alien_wood", draw_alien_wood),
    ("basalt_core", draw_basalt_core),
    ("bio_filament", draw_bio_filament),
    ("lumina_sap", draw_lumina_sap),
    ("cavern_prism", draw_cavern_prism),
    ("shed_shell", draw_shed_shell),
    ("chitin_plate", draw_chitin_plate),
    ("spore_dust", draw_spore_dust),
    ("luminous_tissue", draw_luminous_tissue),
    ("crystal_fragment", draw_crystal_fragment),
    ("abyssal_resin", draw_abyssal_resin),
    ("refined_alloy", draw_refined_alloy),
    ("treated_timber", draw_treated_timber),
    ("fiber_weave", draw_fiber_weave),
    ("bio_fuel_cell", draw_bio_fuel_cell),
    ("cutting_tool", lambda c: draw_tool(c, (132, 152, 178, 255), (104, 246, 220, 255), "cutter")),
    ("basic_harvester", lambda c: draw_tool(c, (72, 188, 168, 255), (186, 255, 232, 255), "harvester")),
    ("reinforced_mining_tool", lambda c: draw_tool(c, (242, 172, 68, 255), (255, 236, 154, 255), "pick")),
    ("energy_cutter", lambda c: draw_tool(c, (68, 214, 238, 255), (192, 255, 255, 255), "cutter")),
    ("plasma_extractor", lambda c: draw_tool(c, (194, 98, 255, 255), (112, 248, 255, 255), "pick")),
    ("advanced_bio_harvester", lambda c: draw_tool(c, (88, 242, 194, 255), (232, 134, 255, 255), "harvester")),
]:
    make_icon(nm, fn)


# --- 2. World Harvestable Sprites (96x112 / 112x128 transparent HD-2D) ---

def save_world(name: str, w: int, h: int, fn):
    c = Canvas(w, h)
    fn(c)
    c.add_outline(OUTLINE, 2)
    c.save_png(os.path.join(OUT_RES, f"{name}.png"))


def draw_harvest_tree(c: Canvas, sap: bool = False):
    # Trunk & roots
    c.fill_poly([(44, 118), (48, 56), (64, 56), (68, 118)], (68, 48, 74, 255))
    c.fill_poly([(36, 118), (48, 102), (64, 102), (76, 118)], (56, 38, 64, 255))
    c.fill_poly([(52, 60), (59, 60), (61, 114), (50, 114)], (94, 68, 98, 255))
    # Canopy layers
    c.fill_ellipse(56, 42, 36, 22, (28, 58, 92, 255))
    c.fill_ellipse(40, 48, 22, 15, (36, 78, 112, 255))
    c.fill_ellipse(72, 48, 22, 15, (42, 64, 108, 255))
    c.fill_ellipse(56, 32, 28, 16, (52, 114, 136, 255))
    c.fill_ellipse(56, 26, 18, 10, (74, 172, 178, 255))
    # Glowing veins / sap
    vcol = (255, 196, 74, 255) if sap else (76, 242, 214, 255)
    c.draw_line(54, 66, 56, 104, 3.0, vcol)
    if sap:
        c.fill_ellipse(56, 86, 6, 8, (255, 178, 54, 255))
        c.fill_ellipse(55, 84, 3, 4, (255, 244, 186, 255))
    for lx, ly in [(34, 44), (56, 34), (76, 44), (46, 28), (66, 30)]:
        c.fill_ellipse(lx, ly, 3, 3, vcol)


def draw_tree_stump(c: Canvas):
    c.fill_poly([(34, 116), (42, 88), (70, 88), (78, 116)], (66, 46, 72, 255))
    c.fill_ellipse(56, 88, 14, 5, (144, 104, 124, 255))
    c.fill_ellipse(56, 88, 8, 3, (104, 72, 92, 255))
    c.fill_ellipse(56, 88, 3, 1.5, (72, 224, 198, 255))


def draw_basalt_outcrop(c: Canvas):
    c.fill_poly([(18, 98), (28, 38), (54, 26), (76, 44), (82, 98)], (48, 58, 82, 255))
    c.fill_poly([(28, 38), (54, 26), (56, 64), (24, 68)], (78, 92, 124, 255))
    c.fill_ellipse(52, 60, 11, 11, (255, 152, 58, 255))
    c.fill_ellipse(52, 60, 6, 6, (255, 228, 138, 255))


def draw_rock_rubble(c: Canvas):
    c.fill_poly([(22, 98), (32, 78), (52, 76), (76, 84), (80, 98)], (42, 50, 68, 255))
    c.fill_ellipse(42, 90, 10, 5, (64, 74, 96, 255))
    c.fill_ellipse(62, 92, 9, 4, (58, 68, 88, 255))


def draw_flora_node(c: Canvas, spore: bool = False):
    if spore:
        for cx, cy, rx, ry, col in [
            (32, 74, 16, 10, (124, 62, 186, 255)),
            (62, 78, 14, 9, (148, 78, 206, 255)),
            (48, 58, 20, 12, (176, 98, 232, 255)),
        ]:
            c.fill_rect(cx - 4, cy, 8, 98 - cy, (84, 72, 112, 255))
            c.fill_ellipse(cx, cy, rx, ry, col)
            c.fill_ellipse(cx - 4, cy - 2, 3, 3, (124, 255, 224, 255))
            c.fill_ellipse(cx + 5, cy, 2.5, 2.5, (124, 255, 224, 255))
    else:
        for dx, dy in [(-18, -32), (-8, -44), (6, -42), (18, -28)]:
            c.draw_line(48, 96, 48 + dx, 96 + dy, 5.5, (42, 178, 158, 255))
            c.fill_ellipse(48 + dx, 96 + dy, 6, 6, (104, 255, 226, 255))
        c.fill_ellipse(48, 84, 10, 7, (62, 224, 198, 255))


def draw_crystal_node(c: Canvas, prism: bool = False):
    c1 = (158, 86, 255, 255) if prism else (74, 208, 255, 255)
    c2 = (114, 244, 255, 255) if prism else (188, 246, 255, 255)
    c.fill_poly([(24, 98), (34, 34), (48, 42), (44, 98)], c1)
    c.fill_poly([(42, 98), (52, 20), (66, 36), (60, 98)], c2)
    c.fill_poly([(58, 98), (72, 42), (80, 56), (72, 98)], c1)
    c.fill_ellipse(54, 48, 6, 6, (255, 255, 255, 255))


def draw_loot_corpse(c: Canvas):
    c.fill_ellipse(48, 82, 24, 12, (46, 64, 92, 255))
    c.fill_ellipse(48, 76, 18, 10, (78, 126, 156, 255))
    c.fill_ellipse(48, 64, 10, 10, (112, 255, 226, 255))
    c.fill_ellipse(48, 64, 5, 5, (255, 255, 255, 255))


save_world("harvest_alien_tree", 112, 128, lambda c: draw_harvest_tree(c, False))
save_world("harvest_lumina_tree", 112, 128, lambda c: draw_harvest_tree(c, True))
save_world("harvest_tree_stump", 112, 128, draw_tree_stump)
save_world("harvest_basalt_outcrop", 96, 108, draw_basalt_outcrop)
save_world("harvest_rock_rubble", 96, 108, draw_rock_rubble)
save_world("harvest_bio_flora", 96, 108, lambda c: draw_flora_node(c, False))
save_world("harvest_spore_cluster", 96, 108, lambda c: draw_flora_node(c, True))
save_world("harvest_crystal_cluster", 96, 108, lambda c: draw_crystal_node(c, False))
save_world("harvest_cavern_prism", 96, 108, lambda c: draw_crystal_node(c, True))
save_world("harvest_loot_pod", 96, 104, draw_loot_corpse)


# --- 3. Three Industrial Processing Machine Sprites (128x128 in assets/sprites/outpost/) ---

def save_machine(name: str, base_col, accent_col, glow_col):
    c = Canvas(128, 128)
    # Industrial chassis
    c.fill_poly([(22, 108), (22, 46), (64, 28), (106, 46), (106, 108), (64, 118)], base_col)
    c.fill_poly([(26, 46), (64, 32), (102, 46), (64, 60)], tuple(min(255, v + 30) for v in base_col[:3]) + (255,))
    # Amber trim bands
    c.fill_rect(26, 94, 76, 8, (236, 158, 56, 255))
    # Core chamber window
    c.fill_ellipse(64, 72, 18, 16, (18, 26, 46, 255))
    c.fill_ellipse(64, 72, 13, 12, glow_col)
    c.fill_ellipse(61, 68, 5, 5, (255, 255, 255, 255))
    # Top vent / chimney
    c.fill_rect(54, 16, 20, 22, accent_col)
    c.fill_rect(58, 12, 12, 6, glow_col)
    c.add_outline(OUTLINE, 2)
    c.save_png(os.path.join(OUT_OUTPOST, f"{name}.png"))


save_machine("material_processor", (66, 82, 104, 255), (96, 118, 146, 255), (72, 238, 212, 255))
save_machine("alloy_furnace", (78, 66, 84, 255), (114, 92, 112, 255), (255, 148, 54, 255))
save_machine("bio_reactor", (54, 88, 96, 255), (84, 128, 138, 255), (124, 255, 168, 255))

print("GENERATED Phase 4J HD-2D assets:", len(os.listdir(OUT_RES)), "resource sprites + 3 outpost machines")
