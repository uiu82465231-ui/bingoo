#!/usr/bin/env python3
"""Night-world actor pass: recolour the actor sprites the main game uses.

Usage: python3 -I tools/art/recolor_actors.py <repo_root>

Frame size, alpha silhouette, pivot and frame order stay exactly as in the
source PNG (only colours / alpha change), so state, timing and offsets are
untouched. Sources stay in place (the 1A greybox and docs still use them);
outputs go to assets/sprites/starlit_night/actors/.

- explorer: blue-grey suit -> muted ivory, teal visor -> black glass with a
  cool rim, orange pack -> amber.
- Lumen: mint body -> translucent sea-glass (alpha ~0.72) with the bright
  core kept opaque (glowing organs).
- bug / Brood Mother: red shell -> violet-black plates; bright eyes/joints
  -> amber, so the wind-up pose still flashes warm.
"""
import os
import sys

import numpy as np
from PIL import Image


def rgb_to_hsv(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = rgb.max(-1)
    mn = rgb.min(-1)
    d = mx - mn
    h = np.zeros_like(mx)
    m = d > 1e-6
    rc = np.where(m, (mx - r) / np.where(m, d, 1), 0)
    gc = np.where(m, (mx - g) / np.where(m, d, 1), 0)
    bc = np.where(m, (mx - b) / np.where(m, d, 1), 0)
    h = np.where(r == mx, bc - gc, np.where(g == mx, 2.0 + rc - bc, 4.0 + gc - rc))
    h = (h / 6.0) % 1.0
    h = np.where(m, h, 0)
    s = np.where(mx > 1e-6, d / np.where(mx > 1e-6, mx, 1), 0)
    return h * 360.0, s, mx


def hsv_to_rgb(h, s, v):
    h = (h % 360.0) / 60.0
    i = np.floor(h).astype(int) % 6
    f = h - np.floor(h)
    p = v * (1 - s)
    q = v * (1 - s * f)
    t = v * (1 - s * (1 - f))
    out = np.zeros(h.shape + (3,))
    for k, (a, b, c) in enumerate([(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]):
        sel = i == k
        out[sel] = np.stack([a[sel], b[sel], c[sel]], -1)
    return out


def load(path):
    im = np.array(Image.open(path).convert("RGBA")).astype(float) / 255.0
    return im[..., :3], im[..., 3]


def save(path, rgb, a):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray((np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)]) * 255).astype(np.uint8)).save(path, optimize=True)


def explorer(rgb, a):
    h, s, v = rgb_to_hsv(rgb)
    H, S, V = h.copy(), s.copy(), v.copy()
    suit = (h > 182) & (h < 260) & (s < 0.6) & (v > 0.06)
    visor = (h > 135) & (h <= 182) & (s > 0.28) & (v > 0.1)
    # The old visor's warm brown reflections also become black glass.
    visor |= (h > 10) & (h < 50) & (s > 0.15) & (s < 0.5) & (v > 0.15) & (v < 0.62)
    pack = ((h < 45) | (h > 345)) & (s > 0.45) & (v > 0.25)
    white = (s < 0.14) & (v > 0.62)
    H[suit], S[suit], V[suit] = 38, 0.14, np.clip(v[suit] * 1.15 + 0.12, 0, 0.92)
    H[white], S[white], V[white] = 40, 0.1, v[white] * 0.94
    hi = visor & (v > 0.82)
    H[visor], S[visor], V[visor] = 232, 0.35, v[visor] * 0.22
    H[hi], S[hi], V[hi] = 200, 0.25, v[hi] * 0.9
    H[pack], S[pack], V[pack] = 36, np.clip(s[pack] * 1.05, 0, 0.92), np.clip(v[pack] * 1.08, 0, 1)
    return hsv_to_rgb(H, S, V), a


def lumen(rgb, a):
    h, s, v = rgb_to_hsv(rgb)
    H, S, V = h.copy(), s.copy(), v.copy()
    body = (h > 90) & (h < 200) & (s > 0.15)
    H[body] = 168 + (h[body] - 140) * 0.3
    S[body] = s[body] * 0.8
    core = body & (v > 0.85)
    V[core] = 1.0
    S[core] = s[core] * 0.45
    out_a = a.copy()
    out_a[body & ~core] = a[body & ~core] * 0.72
    return hsv_to_rgb(H, S, V), out_a


def bug(rgb, a):
    h, s, v = rgb_to_hsv(rgb)
    H, S, V = h.copy(), s.copy(), v.copy()
    shell = ((h < 30) | (h > 320)) & (s > 0.3)
    glow = (h >= 15) & (h < 60) & (s > 0.4) & (v > 0.75)
    H[shell], S[shell], V[shell] = 268, s[shell] * 0.5, np.clip(v[shell] * 0.85 + 0.04, 0, 1)
    edge = shell & (v > 0.7)
    H[edge], S[edge], V[edge] = 255, 0.3, v[edge] * 0.95
    H[glow], S[glow], V[glow] = 36, 0.9, 1.0
    return hsv_to_rgb(H, S, V), a


def emberling(rgb, a, seed=7):
    """Black mineral body with glowing amber cracks (Emberling); same
    silhouette as the Lumen float frame it replaces."""
    rng = np.random.default_rng(seed)
    h, s, v = rgb_to_hsv(rgb)
    hgt, wid = a.shape
    yy, xx = np.mgrid[0:hgt, 0:wid]
    out = np.zeros_like(rgb)
    shade = np.clip(0.5 + (xx / wid - 0.5) * -0.6 + (yy / hgt - 0.5) * -0.4, 0, 1)
    base = np.array([0.08, 0.07, 0.1]) + np.array([0.16, 0.13, 0.17]) * shade[..., None]
    out[:] = base * (0.85 + 0.3 * rng.random((hgt, wid, 1)))
    # Keep the dark outline and the eyes (dark in the source -> amber here).
    eyes = (v < 0.25) & (a > 0.5) & (yy > hgt * 0.3) & (yy < hgt * 0.65) & (xx > wid * 0.2) & (xx < wid * 0.8)
    crack = np.zeros(a.shape, bool)
    for k in range(7):
        x, y = rng.uniform(0.25, 0.75) * wid, rng.uniform(0.2, 0.85) * hgt
        ang = rng.uniform(0, np.pi)
        for t in range(int(wid * 0.35)):
            ang += rng.normal(0, 0.25)
            x += np.cos(ang); y += np.sin(ang)
            xi, yi = int(x), int(y)
            if 0 <= xi < wid and 0 <= yi < hgt:
                crack[max(0, yi - 1):yi + 1, max(0, xi - 1):xi + 1] = True
    crack &= a > 0.6
    out[crack] = [1.0, 0.62, 0.2]
    out[eyes] = [1.0, 0.8, 0.35]
    outline = (v < 0.15) & ~eyes
    out[outline] = [0.03, 0.02, 0.04]
    return out, a


def main():
    root = sys.argv[1]
    out = os.path.join(root, "assets/sprites/starlit_night/actors")
    jobs = []
    for f in sorted(os.listdir(os.path.join(root, "assets/sprites/starlit_1b"))):
        if f.endswith(".png") and f.startswith("player_"):
            jobs.append(("assets/sprites/starlit_1b/" + f, f, explorer))
        elif f.endswith(".png") and f.startswith("bug_"):
            jobs.append(("assets/sprites/starlit_1b/" + f, f, bug))
    lp = "assets/sprites/polish_1b/lumen-pod"
    for f in sorted(os.listdir(os.path.join(root, lp))):
        if f.endswith(".png") and not f.startswith("pod_"):
            jobs.append((lp + "/" + f, "lumen-pod/" + f, lumen))
    jobs.append((lp + "/float_01.png", "emberling.png", emberling))
    for src, dst, fn in jobs:
        rgb, a = load(os.path.join(root, src))
        rgb2, a2 = fn(rgb, a)
        save(os.path.join(out, dst), rgb2, a2)
        print("%-48s -> actors/%s" % (src, dst))


if __name__ == "__main__":
    main()
