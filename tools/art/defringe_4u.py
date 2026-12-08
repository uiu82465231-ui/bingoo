#!/usr/bin/env python3
"""Phase 4U defringe (QA-A fix): removes the white halo left on semi-transparent sprite edges.

For each edge pixel (alpha > 0 next to a transparent pixel) whose alpha < 200 and colour is near-white, the
RGB is replaced by the average of its opaque neighbours (alpha >= 200) within 2 px; alpha is kept, so the
silhouette and anti-aliasing do not change. Files are rewritten in place (git keeps the originals).

    python3 tools/art/defringe_4u.py <png> [<png> ...]
    python3 tools/art/defringe_4u.py --erode <png> ...   # wide halo bands: clear near-white alpha < 200 pixels
"""
import sys

from PIL import Image


def defringe(path):
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    src = im.load()
    out = im.copy()
    dst = out.load()
    fixed = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = src[x, y]
            if a == 0 or a >= 200 or not (r > 225 and g > 225 and b > 225):
                continue
            edge = any(0 <= x + dx < w and 0 <= y + dy < h and src[x + dx, y + dy][3] == 0
                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if not edge:
                continue
            acc = [0, 0, 0]
            n = 0
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        pr, pg, pb, pa = src[nx, ny]
                        if pa >= 200:
                            acc[0] += pr
                            acc[1] += pg
                            acc[2] += pb
                            n += 1
            if n:
                dst[x, y] = (acc[0] // n, acc[1] // n, acc[2] // n, a)
                fixed += 1
    if fixed:
        out.save(path)
    return fixed


def erode(path):
    """Clears a soft white halo band (several px wide): near-white pixels with alpha < 200 become transparent.
    Coloured glow (lantern amber, crystal cyan) is not near-white and stays."""
    im = Image.open(path).convert("RGBA")
    px = im.load()
    w, h = im.size
    n = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if 0 < a < 200 and r > 200 and g > 200 and b > 200 and max(r, g, b) - min(r, g, b) < 40:
                px[x, y] = (r, g, b, 0)
                n += 1
    if n:
        im.save(path)
    return n + defringe(path)


if __name__ == "__main__":
    total = 0
    mode = defringe
    args = sys.argv[1:]
    if args and args[0] == "--erode":
        mode = erode
        args = args[1:]
    for p in args:
        n = mode(p)
        total += n
        print("%5d px  %s" % (n, p))
    print("defringed %d px in %d files" % (total, len(args)))
