#!/usr/bin/env python3
"""Slice the painted-forest atlases into transparent PNG props.

Usage: python3 -I tools/art/slice_painted_atlas.py <atlas_props.webp> <atlas_trees.webp> <out_dir>

Each atlas is a 3x2 grid of props on a transparent background. Per cell:
alpha below FLOOR (the faint haze around every prop) is cleared, the rest is
re-ranged so the painted edge stays soft, edge colours are pulled toward the
nearest solid colour (no white fringe), the cell is cropped to its content and
a ground-contact pivot (bottom centre of the base) is measured. Pivots are
written to <out_dir>/pivots.json as [x, y] in pixels of the cropped PNG, the
format ForestProp.custom_pivot_px expects.
"""
import json
import sys

import numpy as np
from PIL import Image, ImageFilter

FLOOR = 40          # alpha at or below this is haze
FULL = 235          # alpha at or above this is solid
PAD = 6

PROPS = [["crystal_outcrop", "lantern_plant", "boulder_pair"],
         ["fern_clump", "grass_tuft", "clover_patch"]]
TRUNKED = {"pine_tall", "oak_amber", "pine_small", "lantern_plant"}
TREES = [["pine_tall", "oak_amber", "pine_small"],
         ["bush_round", "grass_tall", "boulder_mossy"]]


def runs(mask_1d):
    idx = np.where(mask_1d)[0]
    out = []
    if idx.size == 0:
        return out
    s = p = idx[0]
    for i in idx[1:]:
        if i > p + 1:
            out.append((s, p))
            s = i
        p = i
    out.append((s, p))
    return out


def clean(cell):
    a = cell[..., 3].astype(np.float32)
    na = np.clip((a - FLOOR) / (FULL - FLOOR), 0.0, 1.0)
    # Drop isolated haze islands: keep pixels whose 5x5 neighbourhood is mostly set.
    solid = Image.fromarray((na > 0.5).astype(np.uint8) * 255)
    near = np.array(solid.filter(ImageFilter.MaxFilter(9))) > 0
    na[~near] = 0.0
    rgb = cell[..., :3].astype(np.float32)
    # Bleed solid colour outward so soft edges carry the prop colour, not white.
    solid_mask = na >= 0.98
    bled = rgb.copy()
    filled = solid_mask.copy()
    for _ in range(8):
        img = Image.fromarray(np.where(filled[..., None], bled, 0).astype(np.uint8))
        cnt = Image.fromarray(filled.astype(np.uint8) * 255)
        blur = np.array(img.filter(ImageFilter.BoxBlur(1))).astype(np.float32)
        w = np.array(cnt.filter(ImageFilter.BoxBlur(1))).astype(np.float32)[..., None] / 255.0
        grow = (~filled) & (w[..., 0] > 0.01)
        bled[grow] = blur[grow] / w[grow]
        filled |= grow
    edge = (na > 0.0) & (na < 0.98)
    mix = na[..., None]
    rgb = np.where(edge[..., None], bled * (1.0 - mix * 0.35) + rgb * (mix * 0.35), rgb)
    out = np.dstack([np.clip(rgb, 0, 255), na * 255.0]).astype(np.uint8)
    return out


def pivot(img, name):
    a = img[..., 3] > 200
    rows = np.where(a.any(1))[0]
    cols = np.where(a.any(0))[0]
    bottom = rows.max()
    height = bottom - rows.min()
    if name in TRUNKED:
        # Trees stand on the trunk base: centre of the lowest 6 % of solid pixels.
        band = max(4, int(height * 0.06))
        ys, xs = np.where(a[bottom - band:bottom + 1])
        return [float(round(xs.mean(), 1)), float(bottom - 2)]
    # Low props: centre of the box at the lowest solid row. The sprite stands
    # upright, so a pivot above the bottom would sink its base into the floor.
    return [float(round((cols.min() + cols.max()) * 0.5, 1)), float(bottom - 2)]


def slice_atlas(path, names, out_dir, pivots):
    src = np.array(Image.open(path).convert("RGBA"))
    h, w = src.shape[:2]
    al = src[..., 3] > FLOOR
    col_runs = runs(al.any(0))
    row_runs = runs(al.any(1))
    # Merge runs into 3 columns / 2 rows by the largest gaps.
    def group(rs, n):
        gaps = sorted(range(len(rs) - 1), key=lambda i: rs[i + 1][0] - rs[i][1], reverse=True)[: n - 1]
        cuts = sorted(gaps)
        out, start = [], 0
        for c in cuts:
            out.append((rs[start][0], rs[c][1]))
            start = c + 1
        out.append((rs[start][0], rs[-1][1]))
        return out
    cols = group(col_runs, 3)
    rows = group(row_runs, 2)
    for ri, (y0, y1) in enumerate(rows):
        for ci, (x0, x1) in enumerate(cols):
            cell = src[max(0, y0 - PAD):min(h, y1 + PAD + 1), max(0, x0 - PAD):min(w, x1 + PAD + 1)]
            img = clean(cell)
            m = img[..., 3] > 0
            ys, xs = np.where(m)
            img = img[max(0, ys.min() - PAD):ys.max() + PAD + 1, max(0, xs.min() - PAD):xs.max() + PAD + 1]
            name = names[ri][ci]
            Image.fromarray(img).save("%s/%s.png" % (out_dir, name), optimize=True)
            pivots[name] = {"size": [img.shape[1], img.shape[0]], "pivot": pivot(img, name)}
            print(name, img.shape[1], "x", img.shape[0], "pivot", pivots[name]["pivot"])


def main():
    props, trees, out_dir = sys.argv[1:4]
    pivots = {}
    slice_atlas(props, PROPS, out_dir, pivots)
    slice_atlas(trees, TREES, out_dir, pivots)
    with open("%s/pivots.json" % out_dir, "w") as f:
        json.dump(pivots, f, indent=1, sort_keys=True)
        f.write("\n")


if __name__ == "__main__":
    main()
