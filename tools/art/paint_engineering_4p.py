#!/usr/bin/env python3
"""Paint Phase 4P aerospace item icons (48x48) and HD-2D industrial machine sprites (128x128).

Pure Python (stdlib only: math, os, struct, zlib) so it runs identically on any
workstation or CI runner without external image packages.
Follows STARLiT's Semi-Pixel HD-2D night palette: deep navy ink outline,
slate/gunmetal hulls, warm amber forge glow, mint/teal bioluminescence,
violet crystal accents. Idempotent.
"""
import math
import os
import struct
import zlib

OUT = "assets/sprites/engineering_4p"

INK = (11, 16, 32, 255)
MINT = (56, 242, 216, 255)
MINT_L = (130, 255, 240, 255)
AMBER = (255, 180, 76, 255)
AMBER_D = (232, 114, 42, 255)
VIOLET = (192, 108, 255, 255)
VIOLET_L = (230, 176, 255, 255)
STEEL = (122, 138, 170, 255)
STEEL_L = (182, 198, 226, 255)
STEEL_D = (64, 76, 106, 255)
TITAN = (156, 176, 206, 255)
TITAN_L = (212, 226, 246, 255)
TITAN_D = (84, 100, 130, 255)
COPPER = (214, 128, 72, 255)
COPPER_L = (248, 180, 116, 255)
CYAN_ICE = (92, 214, 255, 255)
CYAN_L = (182, 242, 255, 255)
GOLD = (246, 204, 90, 255)
GOLD_D = (176, 128, 42, 255)
GREEN = (104, 228, 148, 255)
RUST = (164, 86, 62, 255)
DARK = (22, 30, 48, 255)


class Surface:
    def __init__(self, w, h):
        self.w = w
        self.h = h
        self.buf = bytearray(w * h * 4)

    def blend(self, x, y, col):
        if x < 0 or y < 0 or x >= self.w or y >= self.h:
            return
        sa = col[3]
        if sa <= 0:
            return
        i = (y * self.w + x) * 4
        if sa == 255:
            self.buf[i] = col[0]
            self.buf[i + 1] = col[1]
            self.buf[i + 2] = col[2]
            self.buf[i + 3] = 255
            return
        da = self.buf[i + 3]
        a_out = sa + (da * (255 - sa)) // 255
        if a_out <= 0:
            return
        inv = 255 - sa
        self.buf[i] = min(255, (col[0] * sa + self.buf[i] * da * inv // 255) // a_out)
        self.buf[i + 1] = min(255, (col[1] * sa + self.buf[i + 1] * da * inv // 255) // a_out)
        self.buf[i + 2] = min(255, (col[2] * sa + self.buf[i + 2] * da * inv // 255) // a_out)
        self.buf[i + 3] = min(255, a_out)

    def rect(self, x0, y0, x1, y1, col):
        ix0, iy0 = max(0, int(round(x0))), max(0, int(round(y0)))
        ix1, iy1 = min(self.w - 1, int(round(x1))), min(self.h - 1, int(round(y1)))
        for y in range(iy0, iy1 + 1):
            for x in range(ix0, ix1 + 1):
                self.blend(x, y, col)

    def rrect(self, x0, y0, x1, y1, r, col):
        ix0, iy0 = max(0, int(math.floor(x0))), max(0, int(math.floor(y0)))
        ix1, iy1 = min(self.w - 1, int(math.ceil(x1))), min(self.h - 1, int(math.ceil(y1)))
        r2 = r * r
        for y in range(iy0, iy1 + 1):
            for x in range(ix0, ix1 + 1):
                cx = max(x0 + r, min(x1 - r, x))
                cy = max(y0 + r, min(y1 - r, y))
                if (x - cx) ** 2 + (y - cy) ** 2 <= r2:
                    self.blend(x, y, col)

    def ellipse(self, cx, cy, rx, ry, col):
        ix0, iy0 = max(0, int(math.floor(cx - rx))), max(0, int(math.floor(cy - ry)))
        ix1, iy1 = min(self.w - 1, int(math.ceil(cx + rx))), min(self.h - 1, int(math.ceil(cy + ry)))
        if rx <= 0 or ry <= 0:
            return
        for y in range(iy0, iy1 + 1):
            dy = (y - cy) / ry
            for x in range(ix0, ix1 + 1):
                dx = (x - cx) / rx
                if dx * dx + dy * dy <= 1.0:
                    self.blend(x, y, col)

    def ring(self, cx, cy, rx, ry, thick, col):
        ix0, iy0 = max(0, int(math.floor(cx - rx - thick))), max(0, int(math.floor(cy - ry - thick)))
        ix1, iy1 = min(self.w - 1, int(math.ceil(cx + rx + thick))), min(self.h - 1, int(math.ceil(cy + ry + thick)))
        irx, iry = max(0.5, rx - thick), max(0.5, ry - thick)
        for y in range(iy0, iy1 + 1):
            for x in range(ix0, ix1 + 1):
                o = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
                i = ((x - cx) / irx) ** 2 + ((y - cy) / iry) ** 2
                if o <= 1.0 and i >= 1.0:
                    self.blend(x, y, col)

    def poly(self, pts, col):
        ys = [p[1] for p in pts]
        y0, y1 = max(0, int(math.floor(min(ys)))), min(self.h - 1, int(math.ceil(max(ys))))
        n = len(pts)
        for y in range(y0, y1 + 1):
            xs = []
            for i in range(n):
                x1, yy1 = pts[i]
                x2, yy2 = pts[(i + 1) % n]
                if (yy1 <= y < yy2) or (yy2 <= y < yy1):
                    xs.append(x1 + (y - yy1) * (x2 - x1) / (yy2 - yy1))
            xs.sort()
            for j in range(0, len(xs) - 1, 2):
                a, b = max(0, int(math.floor(xs[j]))), min(self.w - 1, int(math.ceil(xs[j + 1])))
                for x in range(a, b + 1):
                    self.blend(x, y, col)

    def line(self, x0, y0, x1, y1, w, col):
        steps = max(1, int(math.hypot(x1 - x0, y1 - y0) * 1.5))
        r = max(0.5, w * 0.5)
        for s in range(steps + 1):
            t = s / steps
            self.ellipse(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, r, r, col)

    def glow(self, cx, cy, r, col):
        ix0, iy0 = max(0, int(math.floor(cx - r * 1.6))), max(0, int(math.floor(cy - r * 1.6)))
        ix1, iy1 = min(self.w - 1, int(math.ceil(cx + r * 1.6))), min(self.h - 1, int(math.ceil(cy + r * 1.6)))
        rmax = r * 1.6
        for y in range(iy0, iy1 + 1):
            for x in range(ix0, ix1 + 1):
                d = math.hypot(x - cx, y - cy)
                if d <= rmax:
                    f = max(0.0, 1.0 - d / rmax) ** 2
                    a = int(min(220, f * 210))
                    self.blend(x, y, (col[0], col[1], col[2], a))
        self.ellipse(cx, cy, r * 0.4, r * 0.4, (255, 255, 255, 235))

    def outline(self, radius, col):
        out = Surface(self.w, self.h)
        # Copy silhouette dilated into out
        for y in range(self.h):
            for x in range(self.w):
                if self.buf[(y * self.w + x) * 4 + 3] > 64:
                    for dy in range(-radius, radius + 1):
                        ny = y + dy
                        if ny < 0 or ny >= self.h:
                            continue
                        for dx in range(-radius, radius + 1):
                            nx = x + dx
                            if 0 <= nx < self.w and dx * dx + dy * dy <= radius * radius + 1:
                                idx = (ny * self.w + nx) * 4
                                out.buf[idx] = col[0]
                                out.buf[idx + 1] = col[1]
                                out.buf[idx + 2] = col[2]
                                out.buf[idx + 3] = 255
        # Composite self on top
        for y in range(self.h):
            for x in range(self.w):
                idx = (y * self.w + x) * 4
                a = self.buf[idx + 3]
                if a > 0:
                    out.blend(x, y, (self.buf[idx], self.buf[idx + 1], self.buf[idx + 2], a))
        return out

    def downsample2(self):
        nw, nh = self.w // 2, self.h // 2
        dst = Surface(nw, nh)
        for y in range(nh):
            for x in range(nw):
                r = g = b = a = 0
                for dy in (0, 1):
                    for dx in (0, 1):
                        i = ((y * 2 + dy) * self.w + (x * 2 + dx)) * 4
                        pa = self.buf[i + 3]
                        r += self.buf[i] * pa
                        g += self.buf[i + 1] * pa
                        b += self.buf[i + 2] * pa
                        a += pa
                j = (y * nw + x) * 4
                if a > 0:
                    dst.buf[j] = min(255, r // a)
                    dst.buf[j + 1] = min(255, g // a)
                    dst.buf[j + 2] = min(255, b // a)
                    dst.buf[j + 3] = a // 4
        return dst

    def save_png(self, path):
        raw = bytearray()
        stride = self.w * 4
        for y in range(self.h):
            raw.append(0)
            raw.extend(self.buf[y * stride:(y + 1) * stride])
        comp = zlib.compress(bytes(raw), 6)

        def chunk(tag, data):
            crc = zlib.crc32(tag + data) & 0xFFFFFFFF
            return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

        ihdr = struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n")
            f.write(chunk(b"IHDR", ihdr))
            f.write(chunk(b"IDAT", comp))
            f.write(chunk(b"IEND", b""))


def plate(s, x0, y0, x1, y1, col, hi, lo, r=4):
    s.rrect(x0, y0, x1, y1, r, col)
    s.rect(x0 + 2, y0 + 2, x1 - 2, y0 + 6, hi)
    s.rect(x0 + 2, y1 - 6, x1 - 2, y1 - 2, lo)


def paint_icon(name, fn):
    s = Surface(96, 96)
    fn(s)
    s = s.outline(3, INK).downsample2()
    s.save_png(os.path.join(OUT, f"icon_{name}.png"))


def ic_aerospace_alloy(s):
    s.poly([(16, 60), (36, 28), (80, 28), (64, 60)], TITAN)
    s.poly([(36, 28), (80, 28), (76, 36), (32, 36)], TITAN_L)
    s.poly([(16, 60), (64, 60), (64, 72), (16, 72)], TITAN_D)
    s.poly([(64, 60), (80, 28), (80, 40), (64, 72)], STEEL_D)
    s.line(30, 52, 62, 52, 4, MINT)
    s.glow(60, 40, 7, MINT)


def ic_titanium_frame(s):
    for r in [(16, 16, 80, 28), (16, 68, 80, 80), (16, 16, 28, 80), (68, 16, 80, 80)]:
        plate(s, *r, TITAN, TITAN_L, TITAN_D, 2)
    s.line(24, 24, 72, 72, 8, STEEL)
    s.line(72, 24, 24, 72, 6, STEEL_L)
    for cx, cy in [(22, 22), (74, 22), (22, 74), (74, 74)]:
        s.ellipse(cx, cy, 3.5, 3.5, AMBER)


def ic_heat_shield_plate(s):
    s.poly([(48, 12), (80, 30), (80, 66), (48, 84), (16, 66), (16, 30)], RUST)
    s.poly([(48, 22), (70, 34), (70, 62), (48, 74), (26, 62), (26, 34)], STEEL_D)
    s.line(26, 34, 48, 22, 4, AMBER)
    s.line(48, 22, 70, 34, 4, AMBER)
    s.line(32, 48, 64, 48, 4, AMBER_D)
    s.glow(48, 48, 8, AMBER)


def ic_thruster_nozzle(s):
    s.poly([(32, 16), (64, 16), (80, 68), (16, 68)], STEEL)
    s.poly([(36, 20), (50, 20), (42, 64), (24, 64)], STEEL_L)
    s.rect(28, 12, 68, 26, TITAN_D)
    s.rect(20, 56, 76, 68, COPPER)
    s.poly([(28, 68), (68, 68), (48, 88)], AMBER)
    s.glow(48, 74, 9, AMBER)


def ic_cryogenic_fuel_cell(s):
    plate(s, 26, 14, 70, 82, STEEL_D, STEEL, STEEL_D, 8)
    s.rrect(32, 24, 64, 72, 4, CYAN_ICE)
    s.rect(34, 26, 42, 70, CYAN_L)
    plate(s, 22, 12, 74, 24, TITAN, TITAN_L, TITAN_D, 4)
    plate(s, 22, 72, 74, 84, TITAN, TITAN_L, TITAN_D, 4)
    s.glow(48, 48, 9, CYAN_ICE)


def ic_quantum_core(s):
    s.ring(48, 48, 32, 32, 6, TITAN)
    s.ellipse(48, 48, 22, 22, (38, 22, 68, 255))
    s.ring(48, 48, 22, 22, 4, VIOLET)
    s.ring(48, 48, 34, 14, 4, MINT)
    s.ring(48, 48, 14, 34, 4, VIOLET_L)
    s.glow(48, 48, 11, VIOLET)


def ic_navigation_chip(s):
    for i in range(4):
        o = 26 + i * 14
        s.rect(o, 12, o + 6, 24, GOLD)
        s.rect(o, 72, o + 6, 84, GOLD)
        s.rect(12, o, 24, o + 6, GOLD)
        s.rect(72, o, 84, o + 6, GOLD)
    plate(s, 22, 22, 74, 74, (24, 52, 74, 255), (42, 86, 118, 255), (14, 30, 48, 255), 4)
    s.poly([(48, 30), (64, 48), (48, 66), (32, 48)], MINT)
    s.glow(48, 48, 7, MINT_L)


def ic_life_support_filter(s):
    plate(s, 20, 18, 76, 78, TITAN, TITAN_L, TITAN_D, 8)
    s.rrect(28, 26, 68, 70, 4, (26, 74, 62, 255))
    for y in (34, 44, 54, 62):
        s.line(32, y, 64, y, 4, GREEN)
    s.glow(48, 48, 7, GREEN)


def ic_radiation_shielding(s):
    s.poly([(48, 12), (78, 24), (74, 58), (48, 84), (22, 58), (18, 24)], STEEL_D)
    s.poly([(48, 20), (70, 30), (66, 56), (48, 74), (30, 56), (26, 30)], GOLD_D)
    s.ellipse(48, 48, 12, 12, GOLD)
    s.ellipse(48, 48, 5, 5, INK)
    s.glow(48, 48, 6, AMBER)


def ic_star_chart_data(s):
    plate(s, 14, 20, 82, 76, (18, 34, 66, 255), (42, 74, 124, 255), (12, 22, 46, 255), 6)
    s.line(26, 60, 42, 40, 3, MINT)
    s.line(42, 40, 62, 52, 3, MINT)
    s.line(62, 52, 72, 32, 3, MINT)
    for sx, sy, col in [(26, 60, MINT), (42, 40, AMBER), (62, 52, VIOLET), (72, 32, CYAN_L)]:
        s.glow(sx, sy, 6, col)


def ic_ship_plating(s):
    plate(s, 14, 18, 82, 78, TITAN, TITAN_L, TITAN_D, 6)
    s.line(14, 48, 82, 48, 4, STEEL_D)
    s.line(48, 18, 48, 78, 4, STEEL_D)
    for rx, ry in [(22, 26), (74, 26), (22, 70), (74, 70)]:
        s.ellipse(rx, ry, 3, 3, STEEL_L)
    s.rect(36, 42, 60, 54, AMBER)


def ic_reactor_conduit(s):
    plate(s, 12, 34, 84, 62, STEEL, STEEL_L, STEEL_D, 4)
    s.rect(26, 40, 70, 56, VIOLET)
    s.rect(26, 42, 70, 46, VIOLET_L)
    plate(s, 12, 28, 26, 68, COPPER, COPPER_L, RUST, 2)
    plate(s, 70, 28, 84, 68, COPPER, COPPER_L, RUST, 2)
    s.glow(48, 48, 8, VIOLET)


ICONS = {
    "aerospace_alloy": ic_aerospace_alloy,
    "reinforced_hull_plate": ic_ship_plating,
    "thermal_ceramic": ic_heat_shield_plate,
    "precision_circuit": ic_navigation_chip,
    "navigation_matrix": ic_star_chart_data,
    "reactor_core_assembly": ic_quantum_core,
    "thruster_assembly": ic_thruster_nozzle,
    "oxygen_membrane": ic_life_support_filter,
    "fuel_catalyst": ic_reactor_conduit,
    "radiation_shield": ic_radiation_shielding,
    "gravity_stabilizer": ic_titanium_frame,
    "cryogenic_fuel_cell": ic_cryogenic_fuel_cell,
}


def paint_machine(mid, body_col, trim_col, accent_col, style):
    s = Surface(128, 128)
    # Contact shadow
    s.ellipse(64, 113, 46, 9, (8, 12, 24, 145))
    # Steel pedestal
    plate(s, 18, 90, 110, 112, STEEL_D, STEEL, INK, 5)
    if style == "furnace":
        plate(s, 24, 28, 104, 92, body_col, trim_col, STEEL_D, 7)
        s.rect(36, 12, 56, 30, STEEL_D)
        s.rect(72, 16, 92, 30, STEEL_D)
        s.rrect(38, 52, 90, 84, 5, (42, 18, 16, 255))
        s.glow(64, 68, 15, accent_col)
    elif style == "generator":
        plate(s, 20, 38, 108, 92, body_col, trim_col, STEEL_D, 7)
        for rx in (38, 64, 90):
            s.ellipse(rx, 66, 11, 18, trim_col)
            s.glow(rx, 66, 7, accent_col)
        s.rect(28, 26, 100, 38, TITAN_D)
    elif style == "solar":
        s.poly([(14, 58), (114, 34), (118, 68), (20, 88)], (24, 52, 96, 255))
        for k in range(1, 5):
            x = 18 + k * 20
            s.line(x, 56 - k * 4, x + 5, 84 - k * 4, 2, accent_col)
        s.rect(57, 72, 71, 94, TITAN)
        s.glow(68, 58, 9, accent_col)
    elif style == "battery":
        plate(s, 26, 24, 102, 92, body_col, trim_col, STEEL_D, 6)
        for y in (34, 52, 70):
            s.rrect(36, y, 92, y + 11, 3, accent_col)
        s.glow(64, 56, 11, accent_col)
    elif style == "lift":
        s.rect(24, 14, 35, 98, TITAN)
        s.rect(93, 14, 104, 98, TITAN)
        s.rect(20, 10, 108, 22, trim_col)
        plate(s, 36, 48, 92, 76, body_col, trim_col, STEEL_D, 4)
        s.glow(64, 62, 9, accent_col)
    elif style == "drone":
        plate(s, 18, 56, 110, 92, body_col, trim_col, STEEL_D, 6)
        s.ellipse(64, 58, 32, 13, STEEL_D)
        s.ellipse(64, 58, 16, 7, accent_col)
        s.line(64, 18, 64, 48, 3, TITAN_L)
        s.glow(64, 19, 8, accent_col)
    elif style == "workshop":
        plate(s, 16, 36, 112, 92, body_col, trim_col, STEEL_D, 6)
        s.rect(24, 44, 104, 86, DARK)
        s.line(26, 36, 64, 16, 4, AMBER)
        s.line(64, 16, 102, 36, 4, AMBER)
        s.glow(64, 66, 12, accent_col)
    else:
        plate(s, 22, 30, 106, 92, body_col, trim_col, STEEL_D, 6)
        s.rect(30, 38, 98, 58, trim_col)
        s.rrect(36, 64, 92, 84, 4, DARK)
        s.glow(64, 74, 10, accent_col)
    s.glow(96, 36, 5, MINT)
    s = s.outline(2, INK)
    s.save_png(os.path.join(OUT, f"machine_{mid}.png"))


MACHINES = [
    ("ore_crusher", STEEL, TITAN, AMBER, "industrial"),
    ("ore_smelter", RUST, AMBER_D, AMBER, "furnace"),
    ("industrial_furnace", (128, 56, 46, 255), COPPER, AMBER, "furnace"),
    ("component_fabricator", STEEL, COPPER, MINT, "industrial"),
    ("advanced_assembler", TITAN_D, GOLD_D, CYAN_ICE, "industrial"),
    ("bio_refinery", (46, 98, 78, 255), GREEN, MINT, "generator"),
    ("crystal_synthesizer", (72, 52, 112, 255), VIOLET, VIOLET_L, "generator"),
    ("chemical_processor", (52, 86, 102, 255), CYAN_ICE, MINT, "generator"),
    ("industrial_storage", STEEL_D, TITAN, AMBER, "industrial"),
    ("vertical_item_lift", TITAN_D, AMBER, MINT, "lift"),
    ("solar_collector", TITAN_D, GOLD, CYAN_ICE, "solar"),
    ("geothermal_generator", RUST, COPPER, AMBER, "generator"),
    ("bio_fuel_generator", (58, 92, 64, 255), GREEN, AMBER, "generator"),
    ("crystal_resonance_gen", (68, 44, 114, 255), VIOLET, VIOLET_L, "generator"),
    ("industrial_battery_bank", STEEL_D, TITAN, MINT, "battery"),
    ("emergency_backup_unit", (118, 66, 44, 255), AMBER, AMBER, "battery"),
    ("remote_cargo_depot", TITAN_D, AMBER, CYAN_ICE, "drone"),
    ("cross_layer_cargo_dock", STEEL, VIOLET, MINT, "lift"),
    ("vehicle_workshop", (62, 78, 106, 255), AMBER, CYAN_ICE, "workshop"),
    ("shipyard_terminal", (44, 68, 104, 255), GOLD, MINT, "workshop"),
]


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, fn in ICONS.items():
        paint_icon(name, fn)
    for m in MACHINES:
        paint_machine(*m)
    print(f"Painted {len(ICONS)} aerospace icons + {len(MACHINES)} machine sprites -> {OUT}")


if __name__ == "__main__":
    main()
