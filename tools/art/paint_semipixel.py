#!/usr/bin/env python3
"""STARLiT Semi-Pixel HD-2D Art Kit Generator (pure Python stdlib, zero deps).

Generates crisp semi-pixel sprites on a logical pixel grid (upscaled 2x NEAREST)
with dark navy-ink (#0C1021) 1px outlines, zero white edge halos, pixel-cluster
shading, and matching unshaded *_glow.png masks. Merges entries into pivots.json.
"""
import json
import math
import os
import random
import struct
import sys
import zlib

OUTLINE = (12, 16, 33)  # #0C1021 dark navy-ink outline


def hx(s):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


def write_png(path, w, h, rows_rgba):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    raw = bytearray()
    for row in rows_rgba:
        raw.append(0)
        raw.extend(row)
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 6)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


class PixelCanvas:
    def __init__(self, w, h, seed=1):
        self.w, self.h = w, h
        self.buf = [bytearray(w * 4) for _ in range(h)]
        self.gbuf = [bytearray(w * 4) for _ in range(h)]
        self.rng = random.Random(seed)

    def px(self, x, y, col, glow=False, alpha=255):
        ix, iy = int(round(x)), int(round(y))
        if 0 <= ix < self.w and 0 <= iy < self.h:
            b = self.gbuf[iy] if glow else self.buf[iy]
            o = ix * 4
            if glow and b[o + 3] > alpha:
                return
            b[o] = col[0]
            b[o + 1] = col[1]
            b[o + 2] = col[2]
            b[o + 3] = alpha

    def ellipse(self, cx, cy, rx, ry, col, glow=False, alpha=255):
        x0, x1 = max(0, int(cx - rx - 1)), min(self.w - 1, int(cx + rx + 1))
        y0, y1 = max(0, int(cy - ry - 1)), min(self.h - 1, int(cy + ry + 1))
        irx, iry = max(rx, 0.5), max(ry, 0.5)
        for y in range(y0, y1 + 1):
            v = (y - cy) / iry
            v2 = v * v
            for x in range(x0, x1 + 1):
                u = (x - cx) / irx
                if u * u + v2 <= 1.0:
                    self.px(x, y, col, glow=glow, alpha=alpha)

    def rect(self, x0, y0, x1, y1, col, glow=False, alpha=255):
        xa, xb = max(0, int(round(min(x0, x1)))), min(self.w - 1, int(round(max(x0, x1))))
        ya, yb = max(0, int(round(min(y0, y1)))), min(self.h - 1, int(round(max(y0, y1))))
        for y in range(ya, yb + 1):
            for x in range(xa, xb + 1):
                self.px(x, y, col, glow=glow, alpha=alpha)

    def poly(self, pts, col, glow=False, alpha=255):
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        x0, x1 = max(0, int(math.floor(min(xs)))), min(self.w - 1, int(math.ceil(max(xs))))
        y0, y1 = max(0, int(math.floor(min(ys)))), min(self.h - 1, int(math.ceil(max(ys))))
        n = len(pts)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                inside = False
                j = n - 1
                for i in range(n):
                    xi, yi = pts[i]
                    xj, yj = pts[j]
                    if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi + 1e-9) + xi):
                        inside = not inside
                    j = i
                if inside:
                    self.px(x, y, col, glow=glow, alpha=alpha)

    def line(self, x0, y0, x1, y1, r, col, glow=False, alpha=255):
        steps = max(1, int(math.hypot(x1 - x0, y1 - y0) * 1.5))
        for i in range(steps + 1):
            t = i / steps
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            if r <= 0.7:
                self.px(x, y, col, glow=glow, alpha=alpha)
            else:
                self.ellipse(x, y, r, r, col, glow=glow, alpha=alpha)

    def leaf_cluster(self, cx, cy, rx, ry, c_dark, c_mid, c_hi, c_rim=None):
        self.ellipse(cx, cy + 1, rx + 0.5, ry + 0.5, c_dark)
        self.ellipse(cx, cy, rx, ry, c_mid)
        self.ellipse(cx - rx * 0.25, cy - ry * 0.28, rx * 0.72, ry * 0.62, c_hi)
        if c_rim is not None:
            for _ in range(int(rx * 2.2)):
                ang = self.rng.uniform(-math.pi * 0.95, -math.pi * 0.1)
                self.px(cx + math.cos(ang) * rx * 0.75, cy + math.sin(ang) * ry * 0.72, c_rim)

    def add_outline(self, col=OUTLINE):
        solid = [[self.buf[y][x * 4 + 3] > 128 for x in range(self.w)] for y in range(self.h)]
        for y in range(self.h):
            for x in range(self.w):
                if solid[y][x]:
                    continue
                if ((y > 0 and solid[y - 1][x]) or (y + 1 < self.h and solid[y + 1][x])
                        or (x > 0 and solid[y][x - 1]) or (x + 1 < self.w and solid[y][x + 1])):
                    self.px(x, y, col, alpha=255)

    def _crop_scale(self, rows, x0, y0, x1, y1, scale):
        out = []
        for y in range(y0, y1):
            src = rows[y]
            scaled_row = bytearray()
            for x in range(x0, x1):
                o = x * 4
                px = src[o:o + 4]
                for _ in range(scale):
                    scaled_row.extend(px)
            for _ in range(scale):
                out.append(scaled_row)
        return out

    def save(self, out_dir, name, scale=2):
        self.add_outline()
        xs, ys = [], []
        for y in range(self.h):
            row = self.buf[y]
            for x in range(self.w):
                if row[x * 4 + 3] > 10:
                    xs.append(x)
                    ys.append(y)
        if not xs:
            return None
        x0, x1 = max(0, min(xs) - 2), min(self.w, max(xs) + 3)
        y0, y1 = max(0, min(ys) - 2), min(self.h, max(ys) + 2)
        cw, ch = (x1 - x0) * scale, (y1 - y0) * scale
        write_png(os.path.join(out_dir, f"{name}.png"), cw, ch, self._crop_scale(self.buf, x0, y0, x1, y1, scale))

        has_glow = any(self.gbuf[y][x * 4 + 3] > 10 for y in range(y0, y1) for x in range(x0, x1))
        gp = os.path.join(out_dir, f"{name}_glow.png")
        if has_glow:
            write_png(gp, cw, ch, self._crop_scale(self.gbuf, x0, y0, x1, y1, scale))
        elif os.path.exists(gp):
            os.remove(gp)

        bottom_y = max(ys)
        foot_xs = [x for x, y in zip(xs, ys) if y >= bottom_y - 3]
        px = float((min(foot_xs) + max(foot_xs)) * 0.5 - x0) * scale
        py = float(bottom_y - y0) * scale
        return {"glow": has_glow, "pivot": [round(px, 1), round(py, 1)], "size": [cw, ch]}


def paint_tree(seed, palette="teal", hanging=False):
    c = PixelCanvas(112, 128, seed)
    cx, base = 56, 118
    bark_d, bark_m, bark_l = hx("#1A1728"), hx("#2E273B"), hx("#4A3F57")
    for dx, spread in [(-14, -6), (-7, -2), (7, 2), (14, 6)]:
        c.line(cx + spread * 0.5, base - 18, cx + dx, base, 2.2, bark_d)
        c.line(cx + spread * 0.4, base - 16, cx + dx - 1, base - 1, 1.3, bark_m)
    c.poly([(cx - 8, base), (cx - 6, base - 46), (cx + 6, base - 46), (cx + 8, base)], bark_d)
    c.poly([(cx - 5, base - 2), (cx - 4, base - 45), (cx + 3, base - 45), (cx + 4, base - 2)], bark_m)
    c.line(cx - 3, base - 44, cx - 4, base - 4, 1.0, bark_l)
    for bx, by in [(cx - 22, 62), (cx + 21, 64), (cx - 12, 46), (cx + 12, 48)]:
        c.line(cx, base - 42, bx, by, 2.4, bark_d)
        c.line(cx - 1, base - 43, bx - 1, by - 1, 1.2, bark_m)
    for mx, my in [(cx - 6, base - 26), (cx + 5, base - 34)]:
        c.ellipse(mx, my, 4.5, 2.0, hx("#6B3B6E"))
        c.ellipse(mx - 1, my - 1, 3.0, 1.2, hx("#9C60A6"))
    if palette == "teal":
        ld, lm, lh, lr = hx("#12263A"), hx("#1D4A52"), hx("#2D7670"), hx("#5CF2D6")
    elif palette == "indigo":
        ld, lm, lh, lr = hx("#161D3A"), hx("#273A69"), hx("#3E5E96"), hx("#62C8F5")
    else:
        ld, lm, lh, lr = hx("#1C193B"), hx("#362A6B"), hx("#594299"), hx("#B87CF5")
    for x, y, rx, ry in [
        (cx - 26, 62, 17, 12), (cx + 25, 62, 17, 12),
        (cx - 16, 48, 19, 13), (cx + 16, 49, 19, 13),
        (cx, 56, 22, 14), (cx, 38, 20, 14),
        (cx - 22, 42, 13, 10), (cx + 21, 43, 13, 10),
    ]:
        c.leaf_cluster(x, y, rx, ry, ld, lm, lh, lr)
    if hanging:
        for vx, vl in [(cx - 28, 22), (cx - 15, 18), (cx + 14, 20), (cx + 27, 24)]:
            for dy in range(0, vl, 2):
                wx = vx + math.sin(dy * 0.4) * 1.2
                c.px(wx, 68 + dy, hx("#276E64"))
                if dy >= vl - 4:
                    c.ellipse(wx, 68 + dy, 1.4, 1.8, hx("#5CF2D6"))
                    c.ellipse(wx, 68 + dy, 1.2, 1.4, hx("#5CF2D6"), glow=True, alpha=210)
    else:
        for sx, sy in [(cx - 18, 42), (cx + 12, 36), (cx - 4, 52), (cx + 22, 58)]:
            c.px(sx, sy, hx("#9CFFE8"), glow=True, alpha=190)
    return c


def paint_lantern():
    c = PixelCanvas(44, 68, 11)
    cx, base = 22, 62
    iron_d, iron_m, iron_l = hx("#1A1F33"), hx("#323B52"), hx("#596682")
    c.ellipse(cx, base - 1, 8, 3, iron_d)
    c.ellipse(cx, base - 2, 6, 2, iron_m)
    c.rect(cx - 2, 22, cx + 2, base - 2, iron_d)
    c.rect(cx - 1, 22, cx + 1, base - 3, iron_m)
    c.line(cx, 22, cx + 7, 17, 1.4, iron_m)
    c.line(cx + 7, 17, cx + 8, 23, 1.1, iron_l)
    lx, ly = cx + 8, 30
    c.poly([(lx - 6, ly - 6), (lx, ly - 10), (lx + 6, ly - 6)], iron_m)
    c.rect(lx - 4, ly - 5, lx + 4, ly + 4, hx("#D96828"))
    c.rect(lx - 3, ly - 4, lx + 3, ly + 3, hx("#FF9B3D"))
    c.rect(lx - 2, ly - 3, lx + 2, ly + 2, hx("#FFD07B"))
    c.rect(lx - 3, ly - 4, lx + 3, ly + 3, hx("#FF9B3D"), glow=True, alpha=235)
    c.rect(lx - 1, ly - 2, lx + 1, ly + 1, hx("#FFF0B8"), glow=True, alpha=255)
    c.rect(lx - 5, ly + 4, lx + 5, ly + 6, iron_m)
    return c


def paint_rock(tall=True, seed=21):
    w, h = (76, 76) if tall else (76, 52)
    c = PixelCanvas(w, h, seed)
    cx, base = w // 2, h - 6
    rd, rm, rl = hx("#182034"), hx("#2B3852"), hx("#495D7D")
    md, mm, mh = hx("#1A3D39"), hx("#286352"), hx("#3E8C6C")
    if tall:
        c.poly([(cx - 22, base), (cx - 25, base - 16), (cx - 14, base - 46), (cx + 2, base - 54), (cx + 18, base - 36), (cx + 24, base - 12), (cx + 20, base)], rd)
        c.poly([(cx - 18, base - 4), (cx - 12, base - 42), (cx + 1, base - 50), (cx + 10, base - 30), (cx + 6, base - 6)], rm)
        c.poly([(cx - 12, base - 40), (cx, base - 49), (cx + 6, base - 38), (cx - 6, base - 26)], rl)
        c.line(cx - 2, base - 34, cx + 5, base - 12, 0.8, rd)
        c.leaf_cluster(cx - 4, base - 46, 10, 4.5, md, mm, mh)
        c.leaf_cluster(cx + 10, base - 22, 8, 4, md, mm, mh)
    else:
        c.poly([(cx - 26, base), (cx - 28, base - 12), (cx - 14, base - 24), (cx + 12, base - 26), (cx + 26, base - 14), (cx + 24, base)], rd)
        c.poly([(cx - 20, base - 4), (cx - 12, base - 21), (cx + 10, base - 22), (cx + 16, base - 8)], rm)
        c.poly([(cx - 12, base - 21), (cx + 8, base - 22), (cx + 4, base - 14), (cx - 10, base - 14)], rl)
        c.leaf_cluster(cx - 2, base - 22, 13, 4.5, md, mm, mh)
    return c


def paint_plant_cups():
    c = PixelCanvas(64, 56, 31)
    cx, base = 32, 50
    for dx, h, r in [(-14, 18, 7), (-3, 25, 9), (10, 21, 8), (18, 13, 5)]:
        c.line(cx + dx * 0.4, base, cx + dx, base - h + 3, 1.6, hx("#274C52"))
        c.ellipse(cx + dx, base - h, r, r * 0.55, hx("#1A595A"))
        c.ellipse(cx + dx - 1, base - h - 1, r * 0.72, r * 0.38, hx("#37D6F5"))
        c.ellipse(cx + dx - 1, base - h - 1, r * 0.55, r * 0.28, hx("#5CF2D6"), glow=True, alpha=210)
    for ang in [-2.3, -1.9, -1.2, -0.8]:
        c.line(cx, base, cx + math.cos(ang) * 16, base + math.sin(ang) * 12, 1.5, hx("#234E46"))
    return c


def paint_plant_fins():
    c = PixelCanvas(72, 58, 32)
    cx, base = 36, 52
    for ang, ln, col in [
        (-2.55, 22, hx("#1A3D38")), (-2.2, 28, hx("#234E46")), (-1.85, 32, hx("#2F6B55")),
        (-1.55, 34, hx("#3A8566")), (-1.25, 30, hx("#2F6B55")), (-0.9, 26, hx("#234E46")), (-0.58, 21, hx("#1A3D38"))
    ]:
        ex, ey = cx + math.cos(ang) * ln, base + math.sin(ang) * ln
        c.line(cx, base, ex, ey, 2.2, col)
        c.ellipse(ex, ey, 2.2, 2.2, hx("#4FB88E"))
        c.px(ex, ey, hx("#9CFFE8"), glow=True, alpha=170)
    return c


def paint_plant_fibers():
    c = PixelCanvas(56, 44, 33)
    cx, base = 28, 38
    for dx, h in [(-14, 14), (-8, 20), (-2, 24), (4, 19), (10, 22), (15, 13)]:
        c.line(cx + dx * 0.6, base, cx + dx, base - h, 1.3, hx("#234E46"))
        c.line(cx + dx * 0.7, base - h * 0.5, cx + dx, base - h, 1.0, hx("#3D8A6B"))
        if abs(dx) in (2, 10):
            c.px(cx + dx, base - h, hx("#5CF2D6"), glow=True, alpha=190)
    return c


def paint_ore(violet=False):
    c = PixelCanvas(76, 68, 41 if not violet else 42)
    cx, base = 38, 60
    c.poly([(cx - 24, base), (cx - 20, base - 14), (cx + 20, base - 14), (cx + 24, base)], hx("#1D263B"))
    c.poly([(cx - 18, base - 3), (cx - 14, base - 12), (cx + 14, base - 12), (cx + 18, base - 3)], hx("#30405C"))
    if violet:
        cd, cm, ch, cg = hx("#521D7A"), hx("#9D34D9"), hx("#E885FF"), hx("#D85CFF")
    else:
        cd, cm, ch, cg = hx("#12698A"), hx("#28BCE0"), hx("#A6FFF2"), hx("#5CF2D6")
    shards = [
        [(cx - 16, base - 10), (cx - 20, base - 32), (cx - 10, base - 38), (cx - 5, base - 10)],
        [(cx - 6, base - 10), (cx - 8, base - 46), (cx + 2, base - 52), (cx + 10, base - 36), (cx + 8, base - 10)],
        [(cx + 6, base - 10), (cx + 12, base - 34), (cx + 22, base - 28), (cx + 16, base - 10)],
    ]
    for s in shards:
        c.poly(s, cd)
        inner = [(p[0] + (cx - p[0]) * 0.2, p[1] + 2) for p in s]
        c.poly(inner, cm)
        c.line(s[1][0] + 2, s[1][1] + 2, s[2][0], s[2][1] + 2, 1.3, ch)
        c.poly(inner, cg, glow=True, alpha=190)
        c.line(s[1][0] + 2, s[1][1] + 2, s[2][0], s[2][1] + 2, 1.2, ch, glow=True, alpha=250)
    return c


def paint_pond_lily():
    c = PixelCanvas(64, 44, 45)
    for lx, ly, rx, ry, flower in [(20, 22, 11, 6, False), (42, 26, 13, 7, True), (32, 14, 8, 5, False)]:
        c.ellipse(lx, ly + 1, rx, ry, hx("#184A3A"))
        c.ellipse(lx, ly, rx - 1, ry - 1, hx("#2E7D54"))
        c.ellipse(lx - 2, ly - 1, rx * 0.5, ry * 0.45, hx("#54B374"))
        c.line(lx, ly, lx + rx, ly + 1, 0.9, hx("#0E4D45"))
        if flower:
            c.ellipse(lx - 1, ly - 3, 3.5, 2.5, hx("#9CFFE8"))
            c.ellipse(lx - 1, ly - 3, 2.0, 1.5, hx("#FFF3A6"))
            c.ellipse(lx - 1, ly - 3, 3.5, 2.5, hx("#9CFFE8"), glow=True, alpha=220)
    return c


def paint_camp_tent():
    c = PixelCanvas(128, 96, 51)
    cx, base = 64, 88
    panels = [
        ([(cx - 46, base), (cx - 42, 46), (cx - 22, 34), (cx - 24, base)], hx("#54687D")),
        ([(cx - 24, base), (cx - 22, 34), (cx + 2, 28), (cx, base)], hx("#8C6849")),
        ([(cx, base), (cx + 2, 28), (cx + 24, 34), (cx + 24, base)], hx("#4E736D")),
        ([(cx + 24, base), (cx + 24, 34), (cx + 42, 46), (cx + 46, base)], hx("#6E4A42")),
        ([(cx - 32, 40), (cx - 12, 24), (cx + 12, 24), (cx + 32, 40), (cx + 16, 48), (cx - 16, 48)], hx("#3E858C")),
    ]
    for pts, col in panels:
        c.poly(pts, col)
    c.poly([(cx - 20, 34), (cx - 8, 25), (cx + 8, 25), (cx + 20, 34), (cx + 10, 41), (cx - 10, 41)], hx("#6DE6E6"))
    c.poly([(cx - 20, 34), (cx - 8, 25), (cx + 8, 25), (cx + 20, 34), (cx + 10, 41), (cx - 10, 41)], hx("#5CF2D6"), glow=True, alpha=215)
    for x0, y0, x1, y1 in [
        (cx - 24, base, cx - 20, 34), (cx, base, cx, 25), (cx + 24, base, cx + 20, 34),
        (cx - 42, 54, cx + 42, 54), (cx - 36, 42, cx + 36, 42)
    ]:
        c.line(x0, y0, x1, y1, 0.8, OUTLINE)
    c.poly([(cx - 18, base), (cx - 16, 56), (cx + 2, 56), (cx + 4, base)], hx("#D96828"))
    c.poly([(cx - 14, base), (cx - 13, 60), (cx - 1, 60), (cx, base)], hx("#FFAE42"))
    c.poly([(cx - 11, base - 2), (cx - 10, 64), (cx - 3, 64), (cx - 2, base - 2)], hx("#FFE28A"))
    c.poly([(cx - 14, base - 1), (cx - 13, 60), (cx - 1, 60), (cx, base - 1)], hx("#FF9B3D"), glow=True, alpha=220)
    c.rect(cx - 20, 52, cx + 5, 57, hx("#8A9AA8"))
    return c


def paint_campfire():
    c = PixelCanvas(56, 48, 52)
    cx, base = 28, 40
    for i in range(10):
        ang = i * math.pi * 2.0 / 10.0
        sx = cx + math.cos(ang) * 14
        sy = base - 4 + math.sin(ang) * 5.5
        c.ellipse(sx, sy, 3.8, 2.5, hx("#495366"))
        c.ellipse(sx - 1, sy - 1, 2.2, 1.3, hx("#737F94"))
    c.line(cx - 9, base - 2, cx + 9, base - 7, 1.8, hx("#4D3224"))
    c.line(cx - 8, base - 7, cx + 8, base - 2, 1.8, hx("#5E3D2A"))
    c.poly([(cx - 9, base - 5), (cx - 5, base - 22), (cx, base - 29), (cx + 6, base - 21), (cx + 9, base - 5)], hx("#E65C1C"))
    c.poly([(cx - 6, base - 5), (cx - 3, base - 18), (cx, base - 24), (cx + 4, base - 17), (cx + 6, base - 5)], hx("#FF9B3D"))
    c.poly([(cx - 3, base - 6), (cx, base - 17), (cx + 3, base - 6)], hx("#FFF0A6"))
    c.poly([(cx - 7, base - 5), (cx - 4, base - 20), (cx, base - 27), (cx + 5, base - 19), (cx + 7, base - 5)], hx("#FF9B3D"), glow=True, alpha=240)
    c.poly([(cx - 3, base - 6), (cx, base - 17), (cx + 3, base - 6)], hx("#FFF6C4"), glow=True, alpha=255)
    return c


def paint_alien_trader():
    c = PixelCanvas(64, 96, 53)
    cx, base = 32, 90
    c.poly([(cx - 14, base), (cx - 12, 56), (cx - 8, 42), (cx + 8, 42), (cx + 12, 56), (cx + 14, base)], hx("#54453E"))
    c.poly([(cx - 9, base - 1), (cx - 8, 56), (cx - 5, 44), (cx + 5, 44), (cx + 8, 56), (cx + 9, base - 1)], hx("#786357"))
    c.ellipse(cx, 48, 9, 10, hx("#5E4C43"))
    c.ellipse(cx - 1, 49, 6, 7, hx("#141926"))
    c.px(cx - 3, 49, hx("#5CF2D6"), glow=True, alpha=255)
    c.px(cx + 1, 49, hx("#5CF2D6"), glow=True, alpha=255)
    c.px(cx - 3, 49, hx("#5CF2D6"))
    c.px(cx + 1, 49, hx("#5CF2D6"))
    c.rect(cx - 14, 62, cx - 9, 69, hx("#FF9B3D"))
    c.rect(cx - 13, 63, cx - 10, 68, hx("#FFD07B"), glow=True, alpha=245)
    bx0, by0, bx1, by1 = cx - 15, 10, cx + 15, 28
    c.rect(bx0 + 2, by0, bx1 - 2, by1, hx("#F0E6D2"))
    c.rect(bx0, by0 + 2, bx1, by1 - 2, hx("#F0E6D2"))
    c.poly([(cx - 3, by1), (cx + 3, by1), (cx, by1 + 5)], hx("#F0E6D2"))
    c.poly([(cx - 10, 23), (cx - 8, 15), (cx - 4, 17), (cx - 5, 23)], hx("#37D6F5"))
    c.line(cx - 1, 19, cx + 2, 19, 0.7, hx("#403B4A"))
    c.line(cx + 0.5, 17.5, cx + 0.5, 20.5, 0.7, hx("#403B4A"))
    c.ellipse(cx + 8, 19, 3.6, 3.6, hx("#E89B2D"))
    c.ellipse(cx + 8, 19, 2.2, 2.2, hx("#FFD07B"))
    c.rect(bx0 + 2, by0 + 1, bx1 - 2, by1 - 1, hx("#FFF8E8"), glow=True, alpha=120)
    return c


def paint_alien_generator():
    c = PixelCanvas(76, 82, 54)
    cx, base = 38, 76
    c.rect(cx - 22, base - 38, cx + 22, base, hx("#364154"))
    c.rect(cx - 20, base - 36, cx + 18, base - 4, hx("#4F5E73"))
    c.rect(cx - 18, base - 44, cx + 18, base - 36, hx("#6B7D94"))
    c.rect(cx - 10, base - 30, cx + 10, base - 12, hx("#185C6E"))
    c.rect(cx - 7, base - 27, cx + 7, base - 15, hx("#37D6F5"))
    c.rect(cx - 4, base - 25, cx + 4, base - 17, hx("#9CFFE8"))
    c.rect(cx - 7, base - 27, cx + 7, base - 15, hx("#37D6F5"), glow=True, alpha=240)
    c.rect(cx - 20, base - 8, cx + 20, base - 4, hx("#D9822B"))
    c.line(cx - 22, base - 3, cx - 32, base - 1, 1.8, hx("#2B2630"))
    c.line(cx + 22, base - 3, cx + 32, base - 1, 1.8, hx("#2B2630"))
    return c


def paint_alien_cache():
    c = PixelCanvas(76, 56, 55)
    cx, base = 38, 50
    c.rect(cx - 24, base - 26, cx - 2, base, hx("#5C4132"))
    c.rect(cx - 22, base - 24, cx - 4, base - 3, hx("#7D5944"))
    c.line(cx - 22, base - 14, cx - 4, base - 14, 0.8, OUTLINE)
    c.rect(cx + 0, base - 30, cx + 24, base, hx("#465266"))
    c.rect(cx + 2, base - 28, cx + 22, base - 3, hx("#63728A"))
    c.rect(cx + 8, base - 18, cx + 16, base - 13, hx("#FF9B3D"))
    c.rect(cx + 9, base - 17, cx + 15, base - 14, hx("#FFD07B"), glow=True, alpha=230)
    return c


def paint_alien_wall():
    c = PixelCanvas(96, 44, 56)
    cx, base = 48, 38
    for rx, ry, rw, rh in [(-28, base - 6, 14, 9), (-10, base - 8, 16, 11), (12, base - 7, 15, 10), (30, base - 5, 13, 8)]:
        c.ellipse(cx + rx, ry, rw, rh, hx("#243045"))
        c.ellipse(cx + rx - 2, ry - 3, rw * 0.72, rh * 0.55, hx("#3B4D6B"))
        c.ellipse(cx + rx, ry - rh * 0.55, rw * 0.65, rh * 0.35, hx("#286352"))
    return c


def paint_nest_vines():
    c = PixelCanvas(96, 84, 61)
    cx, base = 48, 78
    vd, vm, vh = hx("#38124D"), hx("#7C22A6"), hx("#E84393")
    for sx, tx, ty in [(-24, -34, 18), (-12, -20, 10), (0, 2, 8), (12, 22, 12), (24, 34, 20)]:
        pts = [(cx + sx, base), (cx + sx * 0.6 + tx * 0.3, base - 24), (cx + tx * 0.8, ty + 16), (cx + tx, ty)]
        for i in range(len(pts) - 1):
            c.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], 3.2 - i * 0.6, vd)
            c.line(pts[i][0] - 0.8, pts[i][1] - 0.8, pts[i + 1][0] - 0.8, pts[i + 1][1] - 0.8, 1.8 - i * 0.4, vm)
            if i >= 1:
                c.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], 0.9, vh, glow=True, alpha=200)
    return c


def paint_nest_egg(cyan=False):
    c = PixelCanvas(56, 62, 62 if not cyan else 63)
    cx, base = 28, 56
    c.ellipse(cx, base - 6, 16, 7, hx("#4A1859"))
    c.ellipse(cx, base - 8, 13, 5, hx("#7C22A6"))
    if cyan:
        ed, em, eh = hx("#1B6B8A"), hx("#37D6F5"), hx("#C2FFF7")
    else:
        ed, em, eh = hx("#7A1E6B"), hx("#E84393"), hx("#FFC4E8")
    c.ellipse(cx, base - 22, 11, 15, ed)
    c.ellipse(cx - 1, base - 23, 8.5, 12, em)
    c.ellipse(cx - 3, base - 27, 4.5, 6.5, eh)
    c.ellipse(cx - 1, base - 23, 8.0, 11.5, em, glow=True, alpha=215)
    c.ellipse(cx - 3, base - 27, 4.0, 6.0, eh, glow=True, alpha=250)
    return c


def paint_ship_incubator():
    c = PixelCanvas(64, 84, 71)
    cx, base = 32, 78
    c.ellipse(cx, base - 5, 18, 7, hx("#364154"))
    c.ellipse(cx, base - 8, 15, 5, hx("#5A6B82"))
    c.rect(cx - 14, base - 16, cx + 14, base - 6, hx("#48576E"))
    c.ellipse(cx, base - 38, 14, 22, hx("#1E6F7D"))
    c.ellipse(cx, base - 39, 11, 19, hx("#5CF2D6"))
    c.ellipse(cx, base - 39, 10, 17, hx("#5CF2D6"), glow=True, alpha=200)
    c.ellipse(cx, base - 36, 5.5, 7.5, hx("#FFE28A"))
    c.ellipse(cx - 1, base - 38, 3, 4, hx("#FFFFFF"), glow=True, alpha=240)
    c.ellipse(cx, base - 58, 12, 5, hx("#5A6B82"))
    c.ellipse(cx, base - 60, 8, 3, hx("#7E91AB"))
    return c


def paint_ship_workbench():
    c = PixelCanvas(88, 68, 72)
    cx, base = 44, 62
    c.rect(cx - 32, base - 26, cx + 32, base - 16, hx("#7D563B"))
    c.rect(cx - 30, base - 24, cx + 30, base - 18, hx("#A67550"))
    c.rect(cx - 30, base - 16, cx - 24, base, hx("#364154"))
    c.rect(cx + 24, base - 16, cx + 30, base, hx("#364154"))
    c.rect(cx - 28, base - 46, cx + 28, base - 26, hx("#3E3647"))
    c.rect(cx - 24, base - 44, cx + 24, base - 40, hx("#FF9B3D"))
    c.rect(cx - 22, base - 43, cx + 22, base - 41, hx("#FFD07B"), glow=True, alpha=240)
    c.rect(cx - 18, base - 24, cx - 6, base - 20, hx("#5CF2D6"), glow=True, alpha=160)
    c.rect(cx + 8, base - 25, cx + 20, base - 20, hx("#6B7D94"))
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
        "tree_crescent_a": lambda: paint_tree(101, "teal", hanging=False),
        "tree_crescent_b": lambda: paint_tree(102, "indigo", hanging=True),
        "tree_crescent_c": lambda: paint_tree(103, "violet", hanging=True),
        "marker_lamp": paint_lantern,
        "rock_basalt_tall": lambda: paint_rock(True, 201),
        "rock_basalt_low": lambda: paint_rock(False, 202),
        "plant_cups": paint_plant_cups,
        "plant_fins": paint_plant_fins,
        "plant_fibers": paint_plant_fibers,
        "ore_cyan_crystal": lambda: paint_ore(False),
        "ore_violet_spikes": lambda: paint_ore(True),
        "pond_lily_glow": paint_pond_lily,
        "camp_dome_tent": paint_camp_tent,
        "camp_campfire": paint_campfire,
        "alien_trader": paint_alien_trader,
        "alien_generator": paint_alien_generator,
        "alien_cache": paint_alien_cache,
        "alien_wall": paint_alien_wall,
        "nest_vines": paint_nest_vines,
        "nest_egg": lambda: paint_nest_egg(False),
        "nest_egg_cyan": lambda: paint_nest_egg(True),
        "ship_incubator": paint_ship_incubator,
        "ship_workbench": paint_ship_workbench,
    }
    for name, fn in builders.items():
        meta = fn().save(out_dir, name, scale=2)
        if meta:
            pivots[name] = meta
            print(f"painted {name}: {meta}")
    with open(pivots_path, "w", encoding="utf-8") as f:
        json.dump(pivots, f, indent=1, sort_keys=True)
        f.write("\n")


if __name__ == "__main__":
    main()
