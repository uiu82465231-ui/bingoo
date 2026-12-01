#!/usr/bin/env python3
"""STARLiT night-world painter: original props drawn with layered brush dabs.

Usage: python3 -I tools/art/paint_kit.py <out_dir>

No image generator is available to this project, so every prop is painted
procedurally: shapes are built from masks (crescents, ribs, cups, slabs,
crystal facets) and filled with hundreds of soft/hard elliptical dabs from a
small palette, lit from the upper left (moonlight), with rim strokes for the
hard edges. Each prop is written as <name>.png (lit by the scene, `shaded`)
and, when it glows, <name>_glow.png (bright parts only, drawn unshaded on top
by ForestProp.glow_texture). pivots.json holds the ground-contact pivot in
pixels (bottom centre of the base) and the size. Seeds are fixed, so a re-run
gives the same files.
"""
import json
import math
import sys

import numpy as np
from PIL import Image

OUT = None


def C(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


class Canvas:
    def __init__(self, w, h, seed):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3))   # premultiplied
        self.a = np.zeros((h, w))
        self.glow_rgb = np.zeros((h, w, 3))
        self.glow_a = np.zeros((h, w))
        self.rng = np.random.default_rng(seed)
        yy, xx = np.mgrid[0:h, 0:w]
        self.xx, self.yy = xx.astype(float), yy.astype(float)

    # --- dabs --------------------------------------------------------------
    def dab(self, x, y, rx, ry, ang, col, alpha=1.0, hard=0.55, clip=None, glow=False):
        r = max(rx, ry) + 2
        x0, x1 = int(max(0, x - r)), int(min(self.w, x + r + 1))
        y0, y1 = int(max(0, y - r)), int(min(self.h, y + r + 1))
        if x0 >= x1 or y0 >= y1:
            return
        lx = self.xx[y0:y1, x0:x1] - x
        ly = self.yy[y0:y1, x0:x1] - y
        ca, sa = math.cos(ang), math.sin(ang)
        u = (lx * ca + ly * sa) / max(rx, 0.5)
        v = (-lx * sa + ly * ca) / max(ry, 0.5)
        d = np.sqrt(u * u + v * v)
        f = np.clip((1.0 - d) / max(1e-3, 1.0 - hard), 0.0, 1.0) * alpha
        if clip is not None:
            f = f * clip[y0:y1, x0:x1]
        if glow:
            rgb, a = self.glow_rgb, self.glow_a
        else:
            rgb, a = self.rgb, self.a
        col = np.clip(np.asarray(col, float), 0, 1)
        rgb[y0:y1, x0:x1] = rgb[y0:y1, x0:x1] * (1 - f[..., None]) + col * f[..., None]
        a[y0:y1, x0:x1] = a[y0:y1, x0:x1] * (1 - f) + f

    def fill(self, mask, shade_fn, n, size, palette_jitter=0.06, hard=(0.35, 0.8), angle=None, alpha=0.9, glow=False):
        """Paint n dabs inside `mask`; colour from shade_fn(x, y) plus jitter."""
        ys, xs = np.nonzero(mask > 0.5)
        if xs.size == 0:
            return
        idx = self.rng.integers(0, xs.size, n)
        for i in idx:
            x, y = xs[i] + self.rng.uniform(-0.5, 0.5), ys[i] + self.rng.uniform(-0.5, 0.5)
            s = self.rng.uniform(size[0], size[1])
            col = shade_fn(x, y) * (1.0 + self.rng.normal(0, palette_jitter, 3))
            ang = angle(x, y) if angle else self.rng.uniform(0, math.pi)
            self.dab(x, y, s, s * self.rng.uniform(0.45, 0.85), ang + self.rng.normal(0, 0.25), col,
                     alpha * self.rng.uniform(0.7, 1.0), self.rng.uniform(*hard), clip=mask, glow=glow)

    def stroke(self, pts, w0, w1, col_fn, step=0.45, alpha=0.95, hard=0.6, clip=None, jitter=0.8, glow=False):
        """Brush along a polyline, width w0 -> w1, colour col_fn(t)."""
        pts = np.asarray(pts, float)
        seg = np.sqrt(((pts[1:] - pts[:-1]) ** 2).sum(1))
        total = seg.sum()
        if total <= 0:
            return
        t = 0.0
        while t <= total:
            k = np.searchsorted(np.cumsum(seg), t)
            k = min(k, len(seg) - 1)
            t0 = np.cumsum(seg)[k] - seg[k]
            f = (t - t0) / max(seg[k], 1e-6)
            p = pts[k] + (pts[k + 1] - pts[k]) * f
            d = pts[k + 1] - pts[k]
            ang = math.atan2(d[1], d[0])
            tt = t / total
            w = w0 + (w1 - w0) * tt
            col = col_fn(tt) * (1.0 + self.rng.normal(0, 0.04, 3))
            self.dab(p[0] + self.rng.normal(0, jitter), p[1] + self.rng.normal(0, jitter), w * 0.9, w * 0.55, ang, col,
                     alpha, hard, clip=clip, glow=glow)
            t += max(1.0, w * step)

    # --- output ------------------------------------------------------------
    def save(self, name, pivots, trunk_x=None):
        a = np.clip(self.a, 0, 1)
        rgb = np.where(a[..., None] > 1e-4, self.rgb / np.maximum(a[..., None], 1e-4), 0)
        img = np.dstack([np.clip(rgb, 0, 1), a])
        ga = np.clip(self.glow_a, 0, 1)
        has_glow = ga.max() > 0.05
        grgb = np.where(ga[..., None] > 1e-4, self.glow_rgb / np.maximum(ga[..., None], 1e-4), 0)
        gimg = np.dstack([np.clip(grgb, 0, 1), ga])
        both = np.maximum(a, ga)
        ys, xs = np.nonzero(both > 0.02)
        y0, y1 = max(0, ys.min() - 4), min(self.h, ys.max() + 5)
        x0, x1 = max(0, xs.min() - 4), min(self.w, xs.max() + 5)
        img = img[y0:y1, x0:x1]
        gimg = gimg[y0:y1, x0:x1]
        Image.fromarray((img * 255).astype(np.uint8)).save("%s/%s.png" % (OUT, name), optimize=True)
        if has_glow:
            Image.fromarray((gimg * 255).astype(np.uint8)).save("%s/%s_glow.png" % (OUT, name), optimize=True)
        solid = img[..., 3] > 0.6
        rows = np.nonzero(solid.any(1))[0]
        bottom = rows.max()
        cols = np.nonzero(solid[max(0, bottom - 6):bottom + 1].any(0))[0]
        px = (trunk_x - x0) if trunk_x is not None else (cols.min() + cols.max()) * 0.5
        pivots[name] = {"size": [int(img.shape[1]), int(img.shape[0])], "pivot": [round(float(px), 1), float(bottom - 1)],
                        "glow": bool(has_glow)}
        print("%-22s %4dx%-4d glow=%s" % (name, img.shape[1], img.shape[0], has_glow))


# --- palette (night world) --------------------------------------------------
VIOLET_D = C("2a1f45")
VIOLET = C("4f3a7a")
VIOLET_L = C("8a74b8")
LAVENDER = C("b7a9dc")
INDIGO = C("1c2240")
BASALT = C("232a44")
BASALT_L = C("4a5578")
BASALT_D = C("12152a")
MEMBRANE = C("6e6a9e")
MEMBRANE_L = C("a8b4d6")
TEAL_GLOW = C("7ff0d0")
MINT_GLOW = C("bfffe9")
JADE = C("2f8f86")
CYAN = C("38e8ff")
CYAN_L = C("c8fbff")
AMBER = C("ffb347")
AMBER_L = C("ffe2a0")
VIOLET_ORE = C("c86bff")
SPORE = C("d7ff7a")


def lit(base, light, dark, cx, cy, rx, ry):
    """Moonlight from the upper left over an ellipse-ish volume."""
    def f(x, y):
        t = np.clip(((x - cx) / rx * 0.6 + (y - cy) / ry * 0.8) * 0.5 + 0.5, 0, 1)
        if t < 0.5:
            return light + (base - light) * (t / 0.5)
        return base + (dark - base) * ((t - 0.5) / 0.5)
    return f


def crescent_mask(cv, cx, cy, r, ang, thick, open_r=0.85):
    d1 = (cv.xx - cx) ** 2 + (cv.yy - cy) ** 2 < r * r
    ox, oy = cx + math.cos(ang) * r * thick, cy + math.sin(ang) * r * thick
    d2 = (cv.xx - ox) ** 2 + (cv.yy - oy) ** 2 < (r * open_r) ** 2
    return (d1 & ~d2).astype(float)


def bez(p0, p1, p2, n=24):
    t = np.linspace(0, 1, n)[:, None]
    return (1 - t) ** 2 * np.array(p0) + 2 * (1 - t) * t * np.array(p1) + t * t * np.array(p2)


# --- props ---------------------------------------------------------------------

def crescent_tree(name, seed, sheets, pivots, w=520, h=640):
    """Hollow-crescent tree: a flared, ribbed violet trunk splits into curved
    ribs that carry thick stacked membrane crescents; the concave underside
    of each sheet glows soft teal."""
    from PIL import ImageDraw
    cv = Canvas(w, h, seed)
    rng = cv.rng
    bx, by = w * 0.5, h - 10
    waist_y = h * 0.62
    # Trunk mask: flared foot -> waist.
    mi = Image.new("L", (w, h), 0)
    poly = [(bx - 62, by), (bx - 30, by - 22), (bx - 20, waist_y), (bx + 20, waist_y), (bx + 30, by - 22), (bx + 62, by)]
    ImageDraw.Draw(mi).polygon(poly, fill=255)
    trunk = np.array(mi) / 255.0
    # Ribs: from the waist out to each sheet, thick and curved.
    ribs = []
    for (sx, sy, r, ang, thick) in sheets:
        attach = (sx - math.cos(ang) * r * 0.55, sy - math.sin(ang) * r * 0.55)
        for k in (-1, 1):
            ctrl = (bx + (attach[0] - bx) * 0.15 + k * 14, (waist_y + attach[1]) * 0.5 + 30)
            ribs.append(bez((bx + k * 10, waist_y + 12), ctrl, (attach[0] + k * 8, attach[1])))
    shade = lit(VIOLET, VIOLET_L, VIOLET_D, bx - 10, waist_y, 60, 200)
    cv.fill(trunk, shade, 900, (4, 10), hard=(0.6, 0.9), angle=lambda x, y: math.pi / 2)
    for pts in ribs:
        cv.stroke(pts, 15, 8, lambda t: VIOLET_D + (VIOLET - VIOLET_D) * (0.6 - 0.3 * t), hard=0.75)
        cv.stroke(pts - np.array([4, 0]), 4, 2, lambda t: VIOLET_L * 0.9, alpha=0.7, hard=0.85)
    # Grooves and roots.
    for k in range(-2, 3):
        cv.stroke(bez((bx + k * 9, by - 4), (bx + k * 6, (by + waist_y) * 0.5), (bx + k * 5, waist_y + 4)), 2.2, 1.6,
                  lambda t: VIOLET_D * 0.7, alpha=0.8, hard=0.85)
    for k in range(7):
        a = math.pi * (0.08 + 0.84 * k / 6)
        cv.stroke(bez((bx - math.cos(a) * 30, by - 18), (bx - math.cos(a) * 60, by - 6), (bx - math.cos(a) * rng.uniform(80, 105), by - rng.uniform(0, 4))),
                  12, 3, lambda t: VIOLET_D + (VIOLET - VIOLET_D) * (0.5 - 0.4 * t), hard=0.8)
    # Membrane sheets (back to front): two stacked plates each.
    for i, (sx, sy, r, ang, thick) in enumerate(sheets):
        for layer, (rr, tk, col, light) in enumerate([(r, thick, MEMBRANE * 0.85, MEMBRANE_L * 0.9), (r * 0.82, thick * 0.9, MEMBRANE, MEMBRANE_L)]):
            ox, oy = sx - math.cos(ang) * (r - rr) * 0.6, sy - math.sin(ang) * (r - rr) * 0.6
            m = crescent_mask(cv, ox, oy, rr, ang, tk, open_r=0.93)
            cv.fill(m, lit(col, light, VIOLET_D * 1.3, ox - rr * 0.2, oy - rr * 0.2, rr, rr), int(rr * 10), (rr * 0.05, rr * 0.12),
                    hard=(0.6, 0.95), palette_jitter=0.09)
            inner = crescent_mask(cv, ox, oy, rr, ang, tk, open_r=0.93 + 0.1) * m
            rim = np.clip(m - inner, 0, 1)
            cv.fill(rim, lambda x, y: TEAL_GLOW * 0.75, int(rr * 3), (rr * 0.03, rr * 0.06), hard=(0.3, 0.6), alpha=0.85)
            cv.fill(rim, lambda x, y: TEAL_GLOW, int(rr * 2.4), (rr * 0.025, rr * 0.055), hard=(0.2, 0.5), alpha=0.75, glow=True)
            # Plate edge: hard lavender on the lit outer rim, dark seam on the shade side.
            arc = [(ox + math.cos(a) * rr * 0.97, oy + math.sin(a) * rr * 0.97) for a in np.linspace(ang + math.pi * 0.55, ang + math.pi * 1.45, 36)]
            cv.stroke(arc, 2.8, 1.4, lambda t: LAVENDER, alpha=0.75, hard=0.88, clip=m)
            arc2 = [(ox + math.cos(a) * rr * 0.96, oy + math.sin(a) * rr * 0.96) for a in np.linspace(ang - math.pi * 0.4, ang + math.pi * 0.4, 30)]
            cv.stroke(arc2, 3, 2, lambda t: VIOLET_D, alpha=0.6, hard=0.8, clip=m)
            # Spore lights speckled under the sheet.
            for k in range(6):
                a = ang + rng.uniform(-0.9, 0.9)
                cv.dab(ox + math.cos(a) * rr * 0.62, oy + math.sin(a) * rr * 0.62, 2.5, 2.5, 0, MINT_GLOW, 0.9, 0.5, glow=True)
    cv.save(name, pivots, trunk_x=bx)


def cup_plant(name, seed, pivots, w=320, h=280):
    cv = Canvas(w, h, seed)
    rng = cv.rng
    for k in range(5):
        bx = w * 0.5 + (k - 2) * 38 + rng.normal(0, 6)
        top_y = h * rng.uniform(0.42, 0.62)
        cx = bx + rng.normal(0, 14)
        cv.stroke(bez((w * 0.5 + (k - 2) * 8, h - 8), (bx, h * 0.75), (cx, top_y + 20)), 4, 3, lambda t: VIOLET_D * (1 + t), hard=0.8)
        rw = rng.uniform(28, 44)
        # Translucent cup: a wide trumpet (inverted cone) with a glowing lip.
        m = np.zeros((h, w))
        for i in range(24):
            t = i / 23
            yy = top_y + 22 - t * 26
            ww = 6 + rw * t ** 1.6
            m = np.maximum(m, (np.abs(cv.xx - cx) < ww) & (np.abs(cv.yy - yy) < 1.6))
        cv.fill(m, lambda x, y: MEMBRANE_L * 0.8 + JADE * 0.3, 160, (4, 9), alpha=0.55, hard=(0.2, 0.5))
        cv.fill(m, lambda x, y: TEAL_GLOW * 0.7, 70, (3, 7), alpha=0.5, hard=(0.2, 0.5), glow=True)
        lip = [(cx + math.cos(a) * rw, top_y - 4 + math.sin(a) * 5) for a in np.linspace(0, 2 * math.pi, 40)]
        cv.stroke(lip, 2.2, 2.2, lambda t: MINT_GLOW, alpha=0.9, hard=0.7, glow=True)
        cv.stroke(lip[:20], 2.0, 2.0, lambda t: MEMBRANE_L, alpha=0.8, hard=0.8)
    cv.save(name, pivots)


def fin_plant(name, seed, pivots, w=340, h=240):
    cv = Canvas(w, h, seed)
    rng = cv.rng
    # Basalt seat.
    rock = (((cv.xx - w * 0.5) / (w * 0.42)) ** 2 + ((cv.yy - (h - 30)) / 28) ** 2 < 1).astype(float)
    cv.fill(rock, lit(BASALT, BASALT_L, BASALT_D, w * 0.5, h - 30, w * 0.4, 28), 500, (5, 12), hard=(0.6, 0.95))
    for k in range(7):
        x = w * 0.5 + (k - 3) * 30 + rng.normal(0, 6)
        hh = rng.uniform(90, 170)
        lean = (k - 3) * 10 + rng.normal(0, 8)
        pts = bez((x, h - 40), (x + lean * 0.3, h - 40 - hh * 0.6), (x + lean, h - 40 - hh))
        # Fin = fat stroke with a light leading edge.
        cv.stroke(pts, 15, 3, lambda t: VIOLET + (VIOLET_L - VIOLET) * t * 0.6, hard=0.75)
        cv.stroke(pts - np.array([5, 0]), 3, 1, lambda t: LAVENDER, alpha=0.7, hard=0.85)
        cv.stroke(pts + np.array([5, 0]), 4, 1, lambda t: VIOLET_D, alpha=0.6, hard=0.8)
    cv.save(name, pivots)


def fiber_tuft(name, seed, pivots, w=300, h=150):
    cv = Canvas(w, h, seed)
    rng = cv.rng
    for k in range(70):
        x = w * 0.5 + rng.normal(0, w * 0.18)
        hh = rng.uniform(40, 115)
        lean = rng.normal(0, 30)
        pts = bez((x, h - 6), (x + lean * 0.2, h - hh * 0.6), (x + lean, h - hh))
        col = (VIOLET_D, VIOLET, C("3c4c7a"))[k % 3]
        cv.stroke(pts, 2.6, 0.9, lambda t, c=col: c + (LAVENDER - c) * t * 0.35, step=0.35, hard=0.75)
        if k % 6 == 0:
            cv.dab(pts[-1][0], pts[-1][1], 3, 3, 0, TEAL_GLOW, 0.95, 0.4, glow=True)
    cv.save(name, pivots)


def basalt(name, seed, pivots, w, h, slabs):
    cv = Canvas(w, h, seed)
    for (cx, cy, rw, rh, tilt) in slabs:
        m = np.zeros((h, w))
        # Faceted slab: polygon-like via ellipse clipped by tilted planes.
        e = ((cv.xx - cx) / rw) ** 2 + ((cv.yy - cy) / rh) ** 2 < 1
        cut = (cv.yy - cy) * math.cos(tilt) - (cv.xx - cx) * math.sin(tilt) > -rh * 0.75
        m = (e & cut).astype(float)
        cv.fill(m, lit(BASALT, BASALT_L, BASALT_D, cx, cy, rw, rh), int(rw * rh * 0.12), (4, 10), hard=(0.7, 0.98),
                angle=lambda x, y: tilt)
        # Top face lighter (violet catch light) and a hard top edge.
        top = m * np.clip((cy - rh * 0.1 - cv.yy) / (rh * 0.5), 0, 1)
        cv.fill(top, lambda x, y: BASALT_L * 0.9 + VIOLET * 0.25, int(rw * 4), (4, 8), hard=(0.8, 0.98), alpha=0.7)
        # Columnar joints: a few darker near-vertical cracks.
        for k in range(int(rw / 22)):
            x = cx - rw * 0.7 + k * 22 + cv.rng.normal(0, 4)
            cv.stroke([(x, cy - rh * 0.6), (x + cv.rng.normal(0, 5), cy + rh * 0.8)], 1.8, 1.2, lambda t: BASALT_D, alpha=0.7, hard=0.85, clip=m)
        edge = [(cx - rw * 0.8 + i, cy - rh * 0.72 + math.sin(i * 0.05) * 3) for i in range(0, int(rw * 1.6), 6)]
        cv.stroke(edge, 2.2, 1.5, lambda t: LAVENDER * 0.8, alpha=0.6, hard=0.9, clip=m)
        # Teal lichen flecks.
        cv.fill(m * (cv.yy < cy), lambda x, y: TEAL_GLOW * 0.6, int(rw * 0.4), (1.5, 3), hard=(0.5, 0.8), alpha=0.7, glow=True)
    cv.save(name, pivots)


def crystal(name, seed, pivots, col, col_l, shards, w=300, h=280, seat=True):
    cv = Canvas(w, h, seed)
    rng = cv.rng
    if seat:
        rock = (((cv.xx - w * 0.5) / (w * 0.4)) ** 2 + ((cv.yy - (h - 26)) / 24) ** 2 < 1).astype(float)
        cv.fill(rock, lit(BASALT, BASALT_L, BASALT_D, w * 0.5, h - 26, w * 0.4, 24), 400, (5, 11), hard=(0.7, 0.95))
    for (x, ln, wd, ang) in shards:
        bx, by = w * 0.5 + x, h - 34
        tip = (bx + math.sin(ang) * ln, by - math.cos(ang) * ln)
        nx, ny = math.cos(ang) * wd, math.sin(ang) * wd
        poly = [(bx - nx, by - ny), (bx + nx, by + ny), (tip[0] + nx * 0.5, tip[1] + ny * 0.5 + wd * 0.6), tip,
                (tip[0] - nx * 0.5, tip[1] - ny * 0.5 + wd * 0.6)]
        from PIL import ImageDraw
        mi = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mi).polygon(poly, fill=255)
        m = np.array(mi) / 255.0
        left = m * ((cv.xx - bx) * math.cos(ang) + (cv.yy - by) * math.sin(ang) < 0)
        cv.fill(m, lambda x, y: col * 0.75, int(ln * wd * 0.25), (3, 7), hard=(0.8, 0.98), angle=lambda x, y: ang + math.pi / 2)
        cv.fill(left, lambda x, y: col_l, int(ln * wd * 0.12), (3, 6), hard=(0.8, 0.98), alpha=0.85, angle=lambda x, y: ang + math.pi / 2)
        cv.fill(m, lambda x, y: col, int(ln * wd * 0.1), (3, 6), hard=(0.4, 0.7), alpha=0.6, glow=True)
        cv.stroke([(bx, by), tip], 1.6, 1.0, lambda t: col_l, alpha=0.9, hard=0.9, glow=True)
    cv.save(name, pivots)


def spore_sac(name, seed, pivots, w=280, h=260, sacs=True):
    """Food point: translucent membrane fruits hanging from a curled stalk.
    With sacs=False only the stalk (the game adds the sacs as meshes that
    vanish when picked)."""
    cv = Canvas(w, h, seed)
    rng = cv.rng
    for k in range(4):
        a = -0.9 + k * 0.6
        stem = bez((w * 0.5, h - 6), (w * 0.5 + math.sin(a) * 30, h * 0.55), (w * 0.5 + math.sin(a) * 85, h * 0.32 + abs(a) * 30))
        cv.stroke(stem, 6, 3, lambda t: VIOLET_D + (VIOLET - VIOLET_D) * t, hard=0.75)
    for k in range(5 if sacs else 0):
        cx = w * 0.5 + (k - 2) * 44 + rng.normal(0, 5)
        cy = h * 0.42 + abs(k - 2) * 14 + rng.normal(0, 6)
        r = rng.uniform(20, 28)
        m = (((cv.xx - cx) / r) ** 2 + ((cv.yy - cy) / (r * 1.15)) ** 2 < 1).astype(float)
        cv.fill(m, lit(C("e58a4f"), C("ffd0a0"), C("8a3d4f"), cx, cy, r, r), 120, (3, 7), hard=(0.4, 0.7), alpha=0.8)
        cv.fill(m * (((cv.xx - cx) / r) ** 2 + ((cv.yy - cy) / r) ** 2 < 0.35), lambda x, y: AMBER_L, 50, (3, 6),
                hard=(0.2, 0.5), alpha=0.8, glow=True)
        cv.dab(cx - r * 0.35, cy - r * 0.4, r * 0.18, r * 0.12, 0.6, C("fff4e0"), 0.9, 0.8)
    cv.save(name, pivots)


def spring_stones(name, seed, pivots, w=320, h=150):
    cv = Canvas(w, h, seed)
    rng = cv.rng
    for k in range(9):
        a = math.pi * (1.05 + k * 0.11)
        cx, cy = w * 0.5 + math.cos(a) * 120, h * 0.62 + math.sin(a) * 45
        rw, rh = rng.uniform(20, 30), rng.uniform(14, 20)
        m = (((cv.xx - cx) / rw) ** 2 + ((cv.yy - cy) / rh) ** 2 < 1).astype(float)
        cv.fill(m, lit(BASALT, BASALT_L, BASALT_D, cx, cy, rw, rh), 90, (3, 7), hard=(0.7, 0.95))
        cv.dab(cx - rw * 0.2, cy - rh * 0.6, rw * 0.5, 2, 0, LAVENDER * 0.8, 0.6, 0.9, clip=m)
    # Water spout: a little standing jet of jade light marks the spring.
    for k in range(5):
        cv.dab(w * 0.5, h * 0.66, 90 - k * 14, 26 - k * 4, 0, JADE * 0.6 + MINT_GLOW * (0.1 + k * 0.1), 0.35, 0.2, glow=True)
    for k in range(10):
        cv.dab(w * 0.5 + rng.normal(0, 4), h * 0.6 - k * 3, 3, 3, 0, MINT_GLOW, 0.6 - k * 0.05, 0.4, glow=True)
    cv.save(name, pivots)


def marker_lamp(name, seed, pivots, w=90, h=200, antenna=False):
    cv = Canvas(w, h, seed)
    # Basalt-set base plate and a slim grey post with an amber band.
    base = (((cv.xx - w * 0.5) / 34) ** 2 + ((cv.yy - (h - 14)) / 12) ** 2 < 1).astype(float)
    cv.fill(base, lit(BASALT, BASALT_L, BASALT_D, w * 0.5, h - 14, 34, 12), 120, (3, 6), hard=(0.8, 0.98))
    post = ((np.abs(cv.xx - w * 0.5) < 7) & (cv.yy > (40 if antenna else 70)) & (cv.yy < h - 18)).astype(float)
    cv.fill(post, lit(C("6b6f80"), C("b9bccb"), C("34374a"), w * 0.5, h * 0.6, 7, 60), 160, (2, 4), hard=(0.85, 0.99))
    band_y = 82 if not antenna else 120
    cv.dab(w * 0.5, band_y, 10, 7, 0, AMBER, 1.0, 0.85)
    cv.dab(w * 0.5, band_y, 22, 16, 0, AMBER * 0.9, 0.55, 0.1, glow=True)
    cv.dab(w * 0.5, band_y, 9, 6, 0, AMBER_L, 1.0, 0.6, glow=True)
    if antenna:
        cv.stroke([(w * 0.5, 42), (w * 0.5, 8)], 2, 1.2, lambda t: C("b9bccb"), hard=0.9)
        cv.stroke([(w * 0.5 - 22, 30), (w * 0.5 + 22, 22)], 2, 2, lambda t: C("8c90a2"), hard=0.9)
        cv.dab(w * 0.5, 8, 5, 5, 0, CYAN, 1.0, 0.6, glow=True)
    cv.save(name, pivots)


def spore_vent(name, seed, pivots, w=300, h=360):
    cv = Canvas(w, h, seed)
    rng = cv.rng
    # Grey-violet chimney of stacked dust rings.
    for k in range(9):
        y = h - 20 - k * 30
        rw = 95 - k * 7 + rng.normal(0, 3)
        m = (((cv.xx - w * 0.5) / rw) ** 2 + ((cv.yy - y) / 20) ** 2 < 1).astype(float)
        cv.fill(m, lit(C("6a6276"), C("a89fb4"), C("3a3445"), w * 0.5, y, rw, 20), int(rw * 2.5), (4, 9), hard=(0.6, 0.9))
    mouth = (((cv.xx - w * 0.5) / 40) ** 2 + ((cv.yy - (h - 20 - 8 * 30)) / 9) ** 2 < 1).astype(float)
    cv.fill(mouth, lambda x, y: C("1c1622"), 80, (3, 6), hard=(0.7, 0.95))
    cv.fill(mouth, lambda x, y: SPORE * 0.7, 40, (3, 6), alpha=0.7, glow=True)
    for k in range(30):
        cv.dab(w * 0.5 + rng.normal(0, 14 + k), h - 20 - 8 * 30 - k * 3.5, 6 + k * 0.3, 5 + k * 0.2, 0, SPORE * 0.85,
               0.25, 0.1, glow=True)
    cv.save(name, pivots)


def spore_veil(name, seed, pivots, w=260, h=320):
    cv = Canvas(w, h, seed)
    rng = cv.rng
    for k in range(14):
        x = 30 + k * 15 + rng.normal(0, 4)
        pts = bez((x, h - 4), (x + rng.normal(0, 20), h * 0.5), (x + rng.normal(0, 30), 10))
        cv.stroke(pts, 6, 2, lambda t: SPORE * (0.5 + 0.4 * t) + C("9c86c8") * 0.3, alpha=0.18, hard=0.1, step=0.3, glow=True)
    for k in range(40):
        cv.dab(rng.uniform(20, w - 20), rng.uniform(10, h - 10), 2.2, 2.2, 0, SPORE, 0.9, 0.5, glow=True)
    # A faint base mound so the prop has a ground contact.
    m = (((cv.xx - w * 0.5) / 100) ** 2 + ((cv.yy - (h - 10)) / 10) ** 2 < 1).astype(float)
    cv.fill(m, lambda x, y: C("5a5266"), 120, (3, 6), hard=(0.6, 0.9))
    cv.save(name, pivots)


SHELL = C("3a2f52")
SHELL_L = C("8f7fb6")
SHELL_D = C("1a1428")


def shell_arc(cv, cx, cy, r, a0, a1, w0, w1, col=SHELL, light=SHELL_L):
    pts = [(cx + math.cos(a) * r, cy + math.sin(a) * r) for a in np.linspace(a0, a1, 40)]
    cv.stroke(pts, w0, w1, lambda t: col + (light - col) * 0.25 * (1 - t), hard=0.8)
    cv.stroke(np.array(pts) - np.array([0, w0 * 0.4]), w0 * 0.25, w1 * 0.25, lambda t: light, alpha=0.75, hard=0.9)


def alien_generator(name, seed, pivots, w=320, h=340):
    """Two curved shell ribs cradle a coil of glowing fibre around a cyan core."""
    cv = Canvas(w, h, seed)
    base = (((cv.xx - w * 0.5) / 110) ** 2 + ((cv.yy - (h - 22)) / 20) ** 2 < 1).astype(float)
    cv.fill(base, lit(SHELL, SHELL_L, SHELL_D, w * 0.5, h - 22, 110, 20), 300, (4, 9), hard=(0.6, 0.9))
    shell_arc(cv, w * 0.5 + 80, h - 30, 150, math.pi * 1.05, math.pi * 1.55, 22, 8)
    shell_arc(cv, w * 0.5 - 80, h - 30, 150, math.pi * 1.95, math.pi * 1.45, 22, 8)
    core = (w * 0.5, h * 0.45)
    for k in range(8):
        cv.dab(core[0], core[1], 46 - k * 5, 46 - k * 5, 0, CYAN * (0.4 + k * 0.08), 0.35, 0.2, glow=True)
    cv.dab(core[0], core[1], 22, 22, 0, CYAN_L, 1.0, 0.7, glow=True)
    for k in range(5):
        a = k * 0.6
        pts = [(core[0] + math.cos(t * 6 + a) * (34 + t * 6), core[1] + math.sin(t * 6 + a) * 12 + (t - 0.5) * 60) for t in np.linspace(0, 1, 50)]
        cv.stroke(pts, 2.4, 2.4, lambda t: TEAL_GLOW, alpha=0.8, hard=0.6, glow=True)
    cv.save(name, pivots)


def alien_trader(name, seed, pivots, w=320, h=380):
    """Tall hooded shell kiosk with hanging fibre strands and violet lights."""
    cv = Canvas(w, h, seed)
    hood = crescent_mask(cv, w * 0.5, h * 0.42, 130, math.pi * 0.5, 0.35, open_r=0.88)
    hood *= (cv.yy < h * 0.62)
    cv.fill(hood, lit(SHELL, SHELL_L, SHELL_D, w * 0.4, h * 0.3, 130, 130), 1400, (5, 12), hard=(0.65, 0.95))
    for x in (w * 0.5 - 105, w * 0.5 + 105):
        cv.stroke([(x, h * 0.5), (x + (8 if x > w * 0.5 else -8), h - 10)], 16, 12, lambda t: SHELL_D + (SHELL - SHELL_D) * t, hard=0.8)
    rng = cv.rng
    for k in range(9):
        x = w * 0.5 - 70 + k * 17
        top = h * 0.32 + abs(k - 4) * 6
        ln = rng.uniform(60, 120)
        cv.stroke(bez((x, top), (x + rng.normal(0, 6), top + ln * 0.5), (x + rng.normal(0, 8), top + ln)), 2, 1.2,
                  lambda t: C("c79bff") * (0.6 + 0.4 * t), alpha=0.9, hard=0.6, glow=True)
        cv.dab(x, top + ln, 4, 4, 0, C("e6c8ff"), 1.0, 0.5, glow=True)
    counter = ((np.abs(cv.xx - w * 0.5) < 80) & (np.abs(cv.yy - (h - 40)) < 22)).astype(float)
    cv.fill(counter, lit(SHELL, SHELL_L, SHELL_D, w * 0.5, h - 40, 80, 22), 300, (4, 8), hard=(0.8, 0.98))
    cv.save(name, pivots)


def alien_cache(name, seed, pivots, w=300, h=200):
    """Low closed clam shell, its seam glowing amber."""
    cv = Canvas(w, h, seed)
    for (cy, ry, col) in ((h - 50, 50, SHELL_D * 1.3), (h - 72, 58, SHELL)):
        m = (((cv.xx - w * 0.5) / 125) ** 2 + ((cv.yy - cy) / ry) ** 2 < 1).astype(float) * (cv.yy < cy + (0 if col is SHELL else ry))
        cv.fill(m, lit(col, SHELL_L, SHELL_D, w * 0.45, cy - ry * 0.5, 125, ry), 700, (5, 11), hard=(0.6, 0.95))
    for k in range(7):
        a = math.pi * (1.1 + k * 0.11)
        cv.stroke([(w * 0.5, h - 30), (w * 0.5 + math.cos(a) * 120, h - 72 + math.sin(a) * 58)], 2.5, 1.5, lambda t: SHELL_L, alpha=0.5, hard=0.85)
    seam = [(w * 0.5 + x, h - 60 + 6 * math.sin(x * 0.05)) for x in range(-115, 116, 5)]
    cv.stroke(seam, 4, 4, lambda t: AMBER, alpha=1.0, hard=0.7)
    cv.stroke(seam, 9, 9, lambda t: AMBER * 0.9, alpha=0.4, hard=0.1, glow=True)
    cv.stroke(seam, 3, 3, lambda t: AMBER_L, alpha=0.9, hard=0.6, glow=True)
    cv.save(name, pivots)


def alien_wall(name, seed, pivots, w=420, h=230):
    """Shell rib fence with a sagging energy fibre between the ribs."""
    cv = Canvas(w, h, seed)
    xs = [40, 150, 270, 380]
    for x in xs:
        shell_arc(cv, x + 70, h - 6, 80, math.pi * 1.0, math.pi * 1.42, 18, 6)
    for a, b in zip(xs[:-1], xs[1:]):
        pts = bez((a + 10, h * 0.45), ((a + b) * 0.5, h * 0.62), (b + 10, h * 0.45))
        cv.stroke(pts, 2.2, 2.2, lambda t: TEAL_GLOW, alpha=0.85, hard=0.6, glow=True)
    cv.save(name, pivots)


def grating(path):
    """Metal grating tile (survey ramp): dark slats, amber edge strip."""
    img = np.zeros((64, 64, 3))
    for y in range(64):
        for x in range(64):
            slat = (x % 8) < 6
            base = C("4a4f63") if slat else C("15182a")
            if slat and (x % 8) == 0:
                base = C("7d8299")
            n = 0.04 * math.sin(y * 0.9 + x * 0.3)
            img[y, x] = base * (1 + n)
    img[:, 61:] = AMBER * 0.8
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(path)


def main():
    global OUT
    OUT = sys.argv[1]
    pv = {}
    crescent_tree("tree_crescent_a", 11, [(190, 220, 150, 0.6, 0.42), (345, 175, 115, 2.4, 0.4)], pv)
    crescent_tree("tree_crescent_b", 12, [(265, 140, 135, 1.35, 0.42), (165, 270, 95, 0.2, 0.38), (370, 265, 90, 2.9, 0.38)], pv)
    crescent_tree("tree_crescent_c", 13, [(250, 230, 175, 1.75, 0.45)], pv, w=520, h=600)
    cup_plant("plant_cups", 21, pv)
    fin_plant("plant_fins", 22, pv)
    fiber_tuft("plant_fibers", 23, pv)
    basalt("rock_basalt_tall", 31, pv, 300, 280, [(150, 170, 105, 90, 0.3), (210, 220, 70, 48, -0.2)])
    basalt("rock_basalt_low", 32, pv, 320, 170, [(160, 110, 140, 52, 0.1), (240, 128, 50, 30, -0.3)])
    crystal("ore_cyan_crystal", 41, pv, CYAN, CYAN_L, [(-30, 120, 18, -0.35), (5, 175, 24, 0.05), (40, 110, 16, 0.4), (-60, 70, 12, -0.7), (70, 60, 11, 0.8)])
    crystal("ore_violet_spikes", 42, pv, VIOLET_ORE, C("f0d0ff"), [(x, 70 + (i % 3) * 30, 7, (i - 4) * 0.16) for i, x in enumerate(range(-64, 80, 16))])
    crystal("spore_crystal", 43, pv, SPORE, C("f6ffd0"), [(-25, 60, 30, -0.2), (20, 85, 34, 0.15), (55, 45, 22, 0.5)], seat=True)
    spore_sac("food_spore_sac", 51, pv)
    spore_sac("food_stalk", 51, pv, sacs=False)
    spring_stones("spring_stones", 52, pv)
    marker_lamp("marker_lamp", 61, pv)
    marker_lamp("survey_antenna", 62, pv, w=110, h=230, antenna=True)
    spore_vent("spore_vent", 71, pv)
    spore_veil("spore_veil", 72, pv)
    alien_generator("alien_generator", 81, pv)
    alien_trader("alien_trader", 82, pv)
    alien_cache("alien_cache", 83, pv)
    alien_wall("alien_wall", 84, pv)
    grating("%s/grating.png" % OUT)
    with open("%s/pivots.json" % OUT, "w") as f:
        json.dump(pv, f, indent=1, sort_keys=True)
        f.write("\n")


if __name__ == "__main__":
    main()
