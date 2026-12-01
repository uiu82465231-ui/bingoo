#!/usr/bin/env python3
"""STARLiT characters: explorer, Lumen and Emberling, painted from a rig.

Usage: python3 -I tools/art/paint_characters.py <repo_root>

No image generator is available, so the characters are drawn from code:
every explorer pose is the same 2D rig (fixed helmet radius, torso, limb
lengths and widths) with different joint angles, so the helmet size and body
proportions cannot drift between frames. Each pose is grounded after posing
(the lowest boot touches the ground line), so the feet never float or slide
vertically between the two run frames. Parts are filled with a light ramp
(moonlight from the upper left), then broken up with soft/hard dabs, given a
dark rim for readability on the night ground and a cool rim on the lit side.

Outputs (alpha PNG) under assets/sprites/characters/ and art_pack.json with
canvas/pivot per frame. data/definitions/character_art.json maps game slots
to these files (CharacterArt falls back to the old art when a file is absent).
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SS = 2   # supersampling for masks

ROOT = None
OUT = None


def C(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


IVORY = C("cfc5ad")
IVORY_L = C("f0e7cf")
IVORY_D = C("847b6a")
VISOR = C("0b0d14")
VISOR_RIM = C("8fdcff")
AMBER = C("e9a13c")
AMBER_L = C("ffd27a")
AMBER_D = C("8a5418")
GLOVE = C("3b3a47")
GLOVE_L = C("6e6d7d")
OUTLINE = C("14121b")
CYAN = C("5fe9ff")
STEEL = C("6b6f80")
STEEL_L = C("b9bccb")


class Img:
    def __init__(self, w, h, seed):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3))
        self.a = np.zeros((h, w))
        self.rng = np.random.default_rng(seed)
        yy, xx = np.mgrid[0:h, 0:w]
        self.xx, self.yy = xx.astype(float), yy.astype(float)

    def over(self, col, f):
        """Paint colour (array HxWx3 or 3) with coverage f (HxW)."""
        f = np.clip(f, 0, 1)
        col = np.asarray(col, float)
        if col.ndim == 1:
            col = col[None, None, :]
        self.rgb = self.rgb * (1 - f[..., None]) + col * f[..., None]
        self.a = self.a * (1 - f) + f

    def dab(self, x, y, rx, ry, ang, col, alpha, hard, clip):
        r = max(rx, ry) + 2
        x0, x1 = int(max(0, x - r)), int(min(self.w, x + r + 1))
        y0, y1 = int(max(0, y - r)), int(min(self.h, y + r + 1))
        if x0 >= x1 or y0 >= y1:
            return
        lx = self.xx[y0:y1, x0:x1] - x
        ly = self.yy[y0:y1, x0:x1] - y
        ca, sa = math.cos(ang), math.sin(ang)
        u = (lx * ca + ly * sa) / rx
        v = (-lx * sa + ly * ca) / ry
        d = np.sqrt(u * u + v * v)
        f = np.clip((1 - d) / max(1e-3, 1 - hard), 0, 1) * alpha * clip[y0:y1, x0:x1]
        self.rgb[y0:y1, x0:x1] = self.rgb[y0:y1, x0:x1] * (1 - f[..., None]) + np.asarray(col) * f[..., None]
        self.a[y0:y1, x0:x1] = self.a[y0:y1, x0:x1] * (1 - f) + f

    def save(self, path):
        a = np.clip(self.a, 0, 1)
        img = np.dstack([np.clip(self.rgb, 0, 1), a])
        os.makedirs(os.path.dirname(path), exist_ok=True)
        Image.fromarray((img * 255).astype(np.uint8)).save(path, optimize=True)


# --- masks -------------------------------------------------------------------

def mask_draw(w, h, fn):
    im = Image.new("L", (w * SS, h * SS), 0)
    d = ImageDraw.Draw(im)
    fn(d, SS)
    return np.array(im.resize((w, h), Image.LANCZOS)) / 255.0


def capsule(w, h, p0, p1, r0, r1=None):
    r1 = r0 if r1 is None else r1

    def f(d, s):
        steps = 14
        for i in range(steps + 1):
            t = i / steps
            x = (p0[0] + (p1[0] - p0[0]) * t) * s
            y = (p0[1] + (p1[1] - p0[1]) * t) * s
            r = (r0 + (r1 - r0) * t) * s
            d.ellipse([x - r, y - r, x + r, y + r], fill=255)
    return mask_draw(w, h, f)


def ellipse(w, h, c, rx, ry, rot=0.0):
    if rot == 0.0:
        return mask_draw(w, h, lambda d, s: d.ellipse([(c[0] - rx) * s, (c[1] - ry) * s, (c[0] + rx) * s, (c[1] + ry) * s], fill=255))
    pts = [(c[0] + math.cos(a) * rx * math.cos(rot) - math.sin(a) * ry * math.sin(rot),
            c[1] + math.cos(a) * rx * math.sin(rot) + math.sin(a) * ry * math.cos(rot)) for a in np.linspace(0, 2 * math.pi, 48)]
    return mask_draw(w, h, lambda d, s: d.polygon([(x * s, y * s) for x, y in pts], fill=255))


def poly(w, h, pts):
    return mask_draw(w, h, lambda d, s: d.polygon([(x * s, y * s) for x, y in pts], fill=255))


def rrect(w, h, c, hw, hh, ang, rad):
    """Rounded rectangle centred at c, half sizes hw/hh, rotated by ang."""
    ca, sa = math.cos(ang), math.sin(ang)

    def tr(x, y):
        return (c[0] + x * ca - y * sa, c[1] + x * sa + y * ca)
    pts = []
    for cx, cy, a0 in ((hw - rad, -hh + rad, -90), (hw - rad, hh - rad, 0), (-hw + rad, hh - rad, 90), (-hw + rad, -hh + rad, 180)):
        for a in np.linspace(a0, a0 + 90, 6):
            pts.append(tr(cx + math.cos(math.radians(a)) * rad, cy + math.sin(math.radians(a)) * rad))
    return poly(w, h, pts)


def erode(m, px):
    im = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(px * 2 + 1))
    return np.array(im) / 255.0


def dilate(m, px):
    im = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(px * 2 + 1))
    return np.array(im) / 255.0


# --- painting a part ------------------------------------------------------------

def paint_part(img, m, base, light, dark, dabs=1.0, edge=OUTLINE, rim=None, light_dir=(-0.6, -0.8), dab_size=(3, 7)):
    if m.max() < 0.05:
        return
    ys, xs = np.nonzero(m > 0.5)
    if xs.size == 0:
        return
    cx, cy = xs.mean(), ys.mean()
    ext = max(xs.max() - xs.min(), ys.max() - ys.min(), 8) * 0.5
    t = ((img.xx - cx) * light_dir[0] + (img.yy - cy) * light_dir[1]) / ext   # +1 lit, -1 shade
    t = np.clip(t, -1, 1)
    col = np.where(t[..., None] > 0, base + (light - base) * t[..., None] * 0.85, base + (dark - base) * (-t[..., None]) * 0.9)
    img.over(col, m)
    # Brush texture: dabs sampled from the same ramp, jittered.
    n = int(xs.size / 55 * dabs)
    idx = img.rng.integers(0, xs.size, max(n, 1))
    for i in idx:
        x, y = xs[i], ys[i]
        tt = t[y, x]
        c = (base + (light - base) * tt * 0.85) if tt > 0 else (base + (dark - base) * (-tt) * 0.9)
        c = c * (1 + img.rng.normal(0, 0.05, 3))
        s = img.rng.uniform(*dab_size)
        img.dab(x, y, s, s * img.rng.uniform(0.45, 0.8), img.rng.uniform(0, math.pi), np.clip(c, 0, 1),
                img.rng.uniform(0.5, 0.9), img.rng.uniform(0.4, 0.9), m)
    # Rim: dark edge all round, cool light edge on the lit side.
    border = np.clip(m - erode(m, 2), 0, 1)
    img.over(edge, border * 0.85)
    if rim is not None:
        lit_side = np.clip(t * 1.6 - 0.3, 0, 1)
        thin = np.clip(m - erode(m, 1), 0, 1) - np.clip(m - erode(m, 1), 0, 1) * 0
        inner = np.clip(erode(m, 2) - erode(m, 4), 0, 1)
        img.over(rim, inner * lit_side * 0.7)


def glow_dot(img, x, y, r, col, core=None):
    m = np.clip(1 - np.sqrt((img.xx - x) ** 2 + (img.yy - y) ** 2) / (r * 2.4), 0, 1) ** 2
    img.over(col, m * 0.55)
    m2 = ellipse(img.w, img.h, (x, y), r, r)
    img.over(core if core is not None else np.minimum(col * 1.3, 1), m2)


# --- explorer rig ------------------------------------------------------------------

EW, EH = 390, 470
GROUND = EH - 2
R_HELMET = 92
TORSO = 90
TORSO_W = 56
THIGH, SHIN = 66, 62
LEG_R = 19
UPPER, FORE = 53, 49
ARM_R = 15
BOOT = (30, 15)


def rot(v, a):
    ca, sa = math.cos(a), math.sin(a)
    return (v[0] * ca - v[1] * sa, v[0] * sa + v[1] * ca)


def add(p, v):
    return (p[0] + v[0], p[1] + v[1])


def limb(origin, a1, l1, a2, l2):
    """Angles in degrees from straight down; positive swings toward screen-right."""
    k = add(origin, (math.sin(math.radians(a1)) * l1, math.cos(math.radians(a1)) * l1))
    e = add(k, (math.sin(math.radians(a2)) * l2, math.cos(math.radians(a2)) * l2))
    return k, e


def arm(origin, a1, l1, a2, l2):
    return limb(origin, a1, l1, a2, l2)


POSES = {
    #          lean  front leg(thigh, shin)  back leg      front arm(upper, fore)  back arm     tool
    "idle":     dict(lean=2, fl=(10, 2), bl=(-8, -2), fa=(38, 100), ba=(-8, 70), tool="blaster", bob=0),
    "run":      dict(lean=12, fl=(38, -8), bl=(-34, -88), fa=(-30, 40), ba=(40, 110), tool="blaster_low", bob=4),
    "run_2":    dict(lean=12, fl=(-30, -82), bl=(34, -6), fa=(42, 110), ba=(-32, 38), tool="blaster", bob=4),
    "dash":     dict(lean=28, fl=(50, 30), bl=(-55, -95), fa=(-70, -40), ba=(-60, -30), tool=None, bob=14, streak=True),
    "shoot":    dict(lean=-3, fl=(16, 4), bl=(-14, -4), fa=(88, 92), ba=(55, 95), tool="blaster_aim", bob=0),
    "hit":      dict(lean=-20, fl=(22, 40), bl=(-6, 4), fa=(-130, -110), ba=(-150, -160), tool=None, bob=0, flash=True),
    "mine":     dict(lean=14, fl=(24, -6), bl=(-18, -10), fa=(70, 140), ba=(60, 130), tool="cutter", bob=6),
    "interact": dict(lean=6, fl=(10, 2), bl=(-10, -2), fa=(105, 120), ba=(-6, 40), tool=None, bob=0),
}


def draw_explorer(name, pose, seed, w=EW, h=EH, ground=GROUND, angle=0.0, scale=1.0, kneel=False):
    img = Img(w, h, seed)
    P = pose
    hip = (w * 0.46, ground - (THIGH + SHIN + BOOT[1]) * scale + P["bob"])
    lean = math.radians(P["lean"])
    neck = add(hip, rot((0, -TORSO * scale), lean))
    head = add(neck, rot((10 * scale, -R_HELMET * 0.82 * scale), lean * 0.5))
    sh_f = add(neck, rot((8 * scale, 20 * scale), lean))
    sh_b = add(neck, rot((-14 * scale, 22 * scale), lean))
    hip_f = add(hip, (6 * scale, 0))
    hip_b = add(hip, (-8 * scale, 0))
    if kneel:
        P = dict(P, fl=(70, 0), bl=(-10, -90))
    fk, ff = limb(hip_f, P["fl"][0], THIGH * scale, P["fl"][0] + P["fl"][1], SHIN * scale)
    bk, bf = limb(hip_b, P["bl"][0], THIGH * scale, P["bl"][0] + P["bl"][1], SHIN * scale)
    fe, fh = arm(sh_f, -P["fa"][0], UPPER * scale, -P["fa"][1], FORE * scale)
    be, bh = arm(sh_b, -P["ba"][0], UPPER * scale, -P["ba"][1], FORE * scale)
    # Arm angles: positive = forward (screen right) and up, so flip sign of x.
    fe = (2 * sh_f[0] - fe[0], fe[1])
    fh = (2 * sh_f[0] - fh[0], fh[1])
    be = (2 * sh_b[0] - be[0], be[1])
    bh = (2 * sh_b[0] - bh[0], bh[1])
    # Ground the pose: the lowest boot sole touches the ground line.
    # Boot box bottom = foot + 2 + BOOT[1]; the dark outline adds 3 px.
    soles = [ff[1] + (2 + BOOT[1]) * scale + 3, bf[1] + (2 + BOOT[1]) * scale + 3]
    dy = ground - max(soles)
    if kneel:
        dy = ground - max(soles + [fk[1] + LEG_R * scale + 3])

    def sh(p):
        return (p[0], p[1] + dy)
    hip, neck, head, sh_f, sh_b, hip_f, hip_b = map(sh, (hip, neck, head, sh_f, sh_b, hip_f, hip_b))
    fk, ff, bk, bf, fe, fh, be, bh = map(sh, (fk, ff, bk, bf, fe, fh, be, bh))
    s = scale

    # Silhouette outline (drawn first, behind everything, so the figure always
    # has a dark rim against glowing plants).
    parts = []

    def leg(k, f, hp, back):
        shade = 0.82 if back else 1.0
        m1 = capsule(w, h, hp, k, LEG_R * s, LEG_R * 0.92 * s)
        m2 = capsule(w, h, k, f, LEG_R * 0.92 * s, LEG_R * 0.8 * s)
        boot = rrect(w, h, add(f, (5 * s, 2 * s)), BOOT[0] * s, BOOT[1] * s, 0.0, 7 * s)
        return [(m1, IVORY * shade, IVORY_L * shade, IVORY_D * shade), (m2, IVORY * shade, IVORY_L * shade, IVORY_D * shade),
                (boot, GLOVE * shade, GLOVE_L * shade, OUTLINE)], k

    def arm_parts(sh_, e, hd, back):
        shade = 0.8 if back else 1.0
        m1 = capsule(w, h, sh_, e, ARM_R * s, ARM_R * 0.9 * s)
        m2 = capsule(w, h, e, hd, ARM_R * 0.9 * s, ARM_R * 0.8 * s)
        glove = ellipse(w, h, hd, 11 * s, 10 * s)
        return [(m1, IVORY * shade, IVORY_L * shade, IVORY_D * shade), (m2, IVORY * shade, IVORY_L * shade, IVORY_D * shade),
                (glove, GLOVE * shade, GLOVE_L * shade, OUTLINE)], e

    back_arm, b_elbow = arm_parts(sh_b, be, bh, True)
    back_leg, b_knee = leg(bk, bf, hip_b, True)
    front_leg, f_knee = leg(fk, ff, hip_f, False)
    front_arm, f_elbow = arm_parts(sh_f, fe, fh, False)
    torso_c = ((hip[0] + neck[0]) / 2, (hip[1] + neck[1]) / 2)
    torso = rrect(w, h, torso_c, TORSO_W * s, TORSO * 0.56 * s, lean, 20 * s)
    pack_c = add(torso_c, rot((-TORSO_W * 0.95 * s, -10 * s), lean))
    pack = rrect(w, h, pack_c, 22 * s, 40 * s, lean, 9 * s)
    helmet = ellipse(w, h, head, R_HELMET * s, R_HELMET * 0.96 * s)
    collar = ellipse(w, h, add(neck, (2 * s, -4 * s)), 34 * s, 13 * s, lean)

    every = [m for grp in (back_arm, back_leg, front_leg, front_arm) for (m, *_r) in grp] + [torso, pack, helmet, collar]
    union = np.clip(sum(every), 0, 1)
    img.over(OUTLINE, dilate(union, 3) * 0.95)

    for m, b, l, d in back_arm:
        paint_part(img, m, b, l, d)
    for m, b, l, d in back_leg:
        paint_part(img, m, b, l, d)
    # Energy pack (amber) with a glowing cell strip.
    paint_part(img, pack, AMBER, AMBER_L, AMBER_D, rim=AMBER_L)
    strip0 = add(pack_c, rot((-10 * s, -26 * s), lean))
    strip1 = add(pack_c, rot((-10 * s, 24 * s), lean))
    img.over(AMBER_L, capsule(w, h, strip0, strip1, 3.2 * s) * 0.95)
    paint_part(img, torso, IVORY, IVORY_L, IVORY_D, rim=IVORY_L)
    # Chest unit + belt.
    chest = rrect(w, h, add(torso_c, rot((16 * s, -14 * s), lean)), 13 * s, 10 * s, lean, 3 * s)
    paint_part(img, chest, GLOVE, GLOVE_L, OUTLINE, dabs=0.3)
    glow_dot(img, *add(torso_c, rot((12 * s, -16 * s), lean)), 2.6 * s, AMBER, AMBER_L)
    glow_dot(img, *add(torso_c, rot((21 * s, -16 * s), lean)), 2.2 * s, CYAN, C("d6fbff"))
    belt = rrect(w, h, add(torso_c, rot((0, 34 * s), lean)), TORSO_W * 0.98 * s, 7 * s, lean, 3 * s)
    paint_part(img, belt * torso, GLOVE, GLOVE_L, OUTLINE, dabs=0.3)
    for m, b, l, d in front_leg:
        paint_part(img, m, b, l, d, rim=IVORY_L)
    # Joint lights (knees).
    glow_dot(img, f_knee[0] + 4 * s, f_knee[1], 3 * s, AMBER, AMBER_L)
    paint_part(img, collar, GLOVE, GLOVE_L, OUTLINE, dabs=0.3)
    # Helmet: ivory shell, black visor toward the facing side, cool rim.
    paint_part(img, helmet, IVORY, IVORY_L, IVORY_D, rim=IVORY_L, dab_size=(4, 9))
    vc = add(head, (R_HELMET * 0.22 * s, R_HELMET * 0.06 * s))
    visor = ellipse(w, h, vc, R_HELMET * 0.66 * s, R_HELMET * 0.56 * s) * helmet
    img.over(VISOR, visor)
    vt = np.clip(((img.yy - (vc[1] - R_HELMET * 0.5 * s)) / (R_HELMET * 1.1 * s)), 0, 1)
    img.over(C("1c2236"), visor * (1 - vt) * 0.6)
    arc = [add(vc, (math.cos(a) * R_HELMET * 0.52 * s, math.sin(a) * R_HELMET * 0.42 * s)) for a in np.linspace(math.pi * 1.08, math.pi * 1.45, 12)]
    for p0, p1 in zip(arc[:-1], arc[1:]):
        img.over(VISOR_RIM, capsule(w, h, p0, p1, 2.6 * s) * visor * 0.9)
    glow_dot(img, vc[0] + R_HELMET * 0.32 * s, vc[1] - R_HELMET * 0.28 * s, 3 * s, VISOR_RIM, C("e8f8ff"))
    border = np.clip(visor - erode(visor, 2), 0, 1)
    img.over(OUTLINE, border * 0.9)
    # Helmet lamp (amber) on the back of the helmet.
    glow_dot(img, head[0] - R_HELMET * 0.72 * s, head[1] - R_HELMET * 0.1 * s, 4.2 * s, AMBER, AMBER_L)
    # Tool.
    tool = P.get("tool")
    if tool:
        hd = fh
        if tool == "blaster_aim":
            body = rrect(w, h, add(hd, (22 * s, -4 * s)), 26 * s, 8 * s, 0.0, 4 * s)
            muzzle = add(hd, (50 * s, -4 * s))
        elif tool == "blaster_low":
            body = rrect(w, h, add(hd, (14 * s, 4 * s)), 22 * s, 7 * s, 0.35, 4 * s)
            muzzle = add(hd, (34 * s, 12 * s))
        elif tool == "cutter":
            body = rrect(w, h, add(hd, (16 * s, 8 * s)), 20 * s, 6 * s, 0.6, 3 * s)
            muzzle = add(hd, (30 * s, 22 * s))
        else:
            body = rrect(w, h, add(hd, (18 * s, -2 * s)), 24 * s, 8 * s, -0.15, 4 * s)
            muzzle = add(hd, (40 * s, -8 * s))
        img.over(OUTLINE, dilate(body, 2) * 0.95)
        paint_part(img, body, STEEL, STEEL_L, OUTLINE, dabs=0.5)
        img.over(AMBER, rrect(w, h, add(body_centre(body), (0, 0)), 10 * s, 2 * s, 0.0, 1) * body)
        if tool == "cutter":
            tip = add(muzzle, (18 * s, 26 * s))
            img.over(CYAN, capsule(w, h, muzzle, tip, 3 * s, 1.2 * s) * 0.9)
            glow_dot(img, tip[0], tip[1], 4 * s, CYAN, C("e6fdff"))
        else:
            glow_dot(img, muzzle[0], muzzle[1], 3 * s, CYAN, C("e6fdff"))
    for m, b, l, d in front_arm:
        paint_part(img, m, b, l, d, rim=IVORY_L)
    glow_dot(img, f_elbow[0], f_elbow[1] - 2 * s, 2.6 * s, AMBER, AMBER_L)
    if P.get("flash"):
        # Hit: a warm-red overlay on the figure only (readable damage).
        img.rgb = np.where(img.a[..., None] > 0.05, img.rgb * 0.7 + np.array([0.9, 0.25, 0.2]) * 0.3, img.rgb)
    if angle:
        im = Image.fromarray((np.dstack([np.clip(img.rgb, 0, 1), np.clip(img.a, 0, 1)]) * 255).astype(np.uint8))
        im = im.rotate(angle, resample=Image.BICUBIC, center=(w * 0.5, h * 0.5))
        # Re-ground the lying figure: bottom on the ground line, centred on x.
        bb = im.getchannel("A").getbbox()
        part = im.crop(bb)
        im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        im.paste(part, (int(w * 0.5 - part.size[0] * 0.5), int(ground - part.size[1])))
        arr = np.array(im).astype(float) / 255
        img.rgb, img.a = arr[..., :3], arr[..., 3]
    # Final grounding from the painted pixels: the lowest opaque row sits on
    # the ground line (pivot row), whatever the pose.
    rows = np.nonzero((img.a > 0.5).any(1))[0]
    shift = int(ground - rows.max())
    if shift != 0:
        img.rgb = np.roll(img.rgb, shift, axis=0)
        img.a = np.roll(img.a, shift, axis=0)
        if shift > 0:
            img.rgb[:shift] = 0
            img.a[:shift] = 0
        else:
            img.rgb[shift:] = 0
            img.a[shift:] = 0
    return img


def body_centre(m):
    ys, xs = np.nonzero(m > 0.5)
    return (xs.mean(), ys.mean())


# --- Lumen -----------------------------------------------------------------------------

LW = 352
SEA = C("74dcc8")
SEA_L = C("c9fff0")
SEA_D = C("2c7f86")
CORE = C("eafff7")
MINT = C("8ff5d4")


def draw_lumen(mode, k, seed):
    img = Img(LW, LW, seed)
    t = k / 4.0 * 2 * math.pi
    cx, cy = LW * 0.5, LW * 0.52
    rx, ry = 66, 64
    if mode == "follow":
        rx, ry = 74 - 4 * math.sin(t), 58 + 3 * math.sin(t)
        cx += 6
    elif mode == "float":
        ry = 64 + 3 * math.sin(t)
        rx = 66 - 2 * math.sin(t)
        cy += 4 * math.sin(t)
    body = ellipse(LW, LW, (cx, cy), rx, ry)
    # Trailing wisps (follow) / energy tendrils to the station port (work).
    if mode == "follow":
        for i in range(5):
            y = cy - 30 + i * 15 + 4 * math.sin(t + i)
            x0 = cx - rx * 0.8
            for j in range(10):
                img.dab(x0 - j * 9 - (k * 3 % 9), y + math.sin(j * 0.7 + t) * 3, 5 - j * 0.35, 3, 0, MINT, 0.5 - j * 0.045, 0.2, np.ones((LW, LW)))
    if mode == "work":
        for i in range(3):
            pts = [(cx - 14 + i * 14 + 6 * math.sin(t * 2 + j + i), cy + ry * 0.7 + j * 9) for j in range(9)]
            for p0, p1 in zip(pts[:-1], pts[1:]):
                img.over(MINT, capsule(LW, LW, p0, p1, 2.4) * 0.8)
            img.dab(pts[-1][0], pts[-1][1], 6, 6, 0, CORE, 0.9, 0.3, np.ones((LW, LW)))
    # Fresnel glass: thin in the middle, denser at the rim.
    d = np.sqrt(((img.xx - cx) / rx) ** 2 + ((img.yy - cy) / ry) ** 2)
    fres = np.clip(0.42 + 0.5 * d ** 3, 0, 0.92)
    shade = np.clip(((img.xx - cx) * -0.55 + (img.yy - cy) * -0.83) / rx, -1, 1)
    col = np.where(shade[..., None] > 0, SEA + (SEA_L - SEA) * shade[..., None] * 0.8, SEA + (SEA_D - SEA) * (-shade[..., None]))
    img.over(OUTLINE * 1.6, (dilate(body, 2) - body).clip(0, 1) * 0.55)
    img.over(col, body * fres)
    # Brush dabs inside the glass.
    ys, xs = np.nonzero(body > 0.5)
    for i in img.rng.integers(0, xs.size, 260):
        x, y = xs[i], ys[i]
        c = SEA_L if shade[y, x] > 0.2 else SEA
        img.dab(x, y, img.rng.uniform(3, 8), img.rng.uniform(2, 5), img.rng.uniform(0, 3), c, 0.18, 0.5, body)
    # Floating core (the light organ) with a halo; bobs inside the body.
    ccx = cx - (10 if mode == "follow" else 0) + 3 * math.sin(t)
    ccy = cy + 6 * math.sin(t + 1.0) + (8 if mode == "work" else 0)
    cr = 21 + (5 * (0.5 + 0.5 * math.sin(t * 2)) if mode == "work" else 0)
    halo = np.clip(1 - np.sqrt((img.xx - ccx) ** 2 + (img.yy - ccy) ** 2) / (cr * 2.6), 0, 1) ** 1.6
    img.over(MINT, halo * body * 0.65)
    img.over(CORE, ellipse(LW, LW, (ccx, ccy), cr, cr))
    img.over(C("ffffff"), ellipse(LW, LW, (ccx - cr * 0.3, ccy - cr * 0.35), cr * 0.35, cr * 0.28) * 0.9)
    # Eyes on the facing side (screen right) and two feelers.
    for ex in (cx + rx * 0.28, cx + rx * 0.58):
        img.over(C("0e2a30"), ellipse(LW, LW, (ex, cy - ry * 0.18), 6, 9))
        img.over(C("ffffff"), ellipse(LW, LW, (ex + 2, cy - ry * 0.26), 2, 2.5))
    for side, ang in ((-1, -0.35), (1, 0.15)):
        base = (cx + side * rx * 0.25, cy - ry * 0.9)
        sway = 6 * math.sin(t + side)
        tip = (base[0] + side * 10 + sway, base[1] - 34)
        img.over(SEA, capsule(LW, LW, base, tip, 3.2, 1.8) * 0.9)
        img.over(CORE, ellipse(LW, LW, tip, 5, 5))
        img.over(MINT, np.clip(1 - np.sqrt((img.xx - tip[0]) ** 2 + (img.yy - tip[1]) ** 2) / 14, 0, 1) * 0.5)
    # Specular streak (glass) upper left.
    arc = [(cx + math.cos(a) * rx * 0.78, cy + math.sin(a) * ry * 0.78) for a in np.linspace(math.pi * 1.1, math.pi * 1.4, 8)]
    for p0, p1 in zip(arc[:-1], arc[1:]):
        img.over(C("ffffff"), capsule(LW, LW, p0, p1, 3) * 0.75)
    return img


# --- Emberling --------------------------------------------------------------------------

def draw_emberling(seed):
    """Low and heavy: a wide black-mineral body on four stubby legs, amber
    cracks and eyes, crystal plates on the back. Feet on the canvas floor."""
    w = h = LW
    img = Img(w, h, seed)
    ground = h - 10
    cx, cy = w * 0.5, ground - 62
    legs = [(cx - 62, ground - 4), (cx - 22, ground), (cx + 28, ground), (cx + 66, ground - 4)]
    body = ellipse(w, h, (cx, cy), 98, 58)
    head = ellipse(w, h, (cx + 84, cy + 8), 40, 34)
    plates = [poly(w, h, [(cx + dx - 18, cy - 40 + dy), (cx + dx + 4, cy - 92 + dy), (cx + dx + 22, cy - 38 + dy)])
              for dx, dy in ((-50, 8), (-14, -2), (22, 4))]
    leg_m = [rrect(w, h, (x, y - 18), 15, 22, 0.0, 7) for x, y in legs]
    union = np.clip(body + head + sum(plates) + sum(leg_m), 0, 1)
    img.over(OUTLINE, dilate(union, 3) * 0.95)
    BLACK = C("221e28")
    BLACK_L = C("4c4656")
    for m in leg_m[:2]:
        paint_part(img, m, BLACK * 0.8, BLACK_L * 0.8, OUTLINE, dabs=0.6)
    for m in plates:
        paint_part(img, m, C("2e2a35"), C("6a6177"), OUTLINE, dabs=0.6)
        ys, xs = np.nonzero(m > 0.5)
        img.over(AMBER, capsule(w, h, (xs.mean(), ys.max() - 4), (xs.mean() + 2, ys.min() + 10), 1.6) * m * 0.9)
    paint_part(img, body, BLACK, BLACK_L, OUTLINE, dabs=1.4, rim=C("6d6580"), dab_size=(4, 10))
    for m in leg_m[2:]:
        paint_part(img, m, BLACK, BLACK_L, OUTLINE, dabs=0.6)
    paint_part(img, head, BLACK, BLACK_L, OUTLINE, dabs=1.2, rim=C("6d6580"))
    # Faceted planes: a few hard light wedges.
    for (a, b, c) in [((cx - 70, cy - 30), (cx - 20, cy - 52), (cx - 34, cy - 8)), ((cx + 4, cy - 50), (cx + 52, cy - 36), (cx + 20, cy - 12))]:
        img.over(C("3b3644"), poly(w, h, [a, b, c]) * body * 0.9)
    # Amber cracks (glowing seams).
    rng = img.rng
    for k in range(8):
        x, y = cx + rng.uniform(-70, 60), cy + rng.uniform(-30, 30)
        ang = rng.uniform(0, math.pi)
        pts = [(x, y)]
        for j in range(9):
            ang += rng.normal(0, 0.5)
            x, y = x + math.cos(ang) * 9, y + math.sin(ang) * 9
            pts.append((x, y))
        for p0, p1 in zip(pts[:-1], pts[1:]):
            seg = capsule(w, h, p0, p1, 3.0) * body
            img.over(AMBER, dilate(seg, 3) * 0.55)
            img.over(AMBER_L, seg)
    # Eyes (amber) on the facing side, a warm glow under the belly.
    for ex, ey in ((cx + 92, cy - 2), (cx + 110, cy + 2)):
        glow_dot(img, ex, ey, 5, AMBER, C("fff1c4"))
    belly = np.clip(1 - np.abs(img.yy - (cy + 46)) / 18, 0, 1) * body
    img.over(AMBER, belly * 0.35)
    # Feet on the canvas floor (EmberPet puts the canvas bottom on the node).
    rows = np.nonzero((img.a > 0.5).any(1))[0]
    shift = int((h - 2) - rows.max())
    img.rgb = np.roll(img.rgb, shift, axis=0)
    img.a = np.roll(img.a, shift, axis=0)
    img.rgb[:shift] = 0
    img.a[:shift] = 0
    return img


def frame_info(path, pivot):
    im = Image.open(path)
    return {"canvas": list(im.size), "pivot": pivot}


def main():
    global ROOT, OUT
    ROOT = sys.argv[1]
    OUT = os.path.join(ROOT, "assets/sprites/characters")
    pack = {"explorer": {}, "lumen": {}, "emberling": {}}
    for k, (name, pose) in enumerate(POSES.items()):
        img = draw_explorer(name, pose, 100 + k)
        path = os.path.join(OUT, "explorer", name + ".png")
        img.save(path)
        pack["explorer"][name] = frame_info(path, [EW // 2, EH - 1])
        print("explorer", name)
    # Down / revive: 256 canvas, pivot (128, 232) like the 1B manifest frames,
    # drawn at the same on-screen size as the combat sprite (0.004 vs 0.009 m/px).
    sc = 0.004 / 0.009
    down = draw_explorer("down", dict(POSES["hit"], flash=False, lean=0, fa=(-170, -170), ba=(-150, -150)), 201,
                         w=360, h=360, ground=300, angle=-82, scale=sc)
    big = Image.fromarray((np.dstack([np.clip(down.rgb, 0, 1), np.clip(down.a, 0, 1)]) * 255).astype(np.uint8))
    bb = big.getchannel("A").getbbox()
    part = big.crop(bb)
    canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    canvas.paste(part, (128 - part.size[0] // 2, 234 - part.size[1]))
    arr = np.array(canvas).astype(float) / 255
    down = Img(256, 256, 0)
    down.rgb, down.a = arr[..., :3], arr[..., 3]
    down.save(os.path.join(OUT, "explorer", "down.png"))
    revive = draw_explorer("revive", dict(POSES["interact"], fa=(70, 60), lean=10), 202, w=256, h=256, ground=233, scale=sc, kneel=True)
    revive.save(os.path.join(OUT, "explorer", "revive.png"))
    for n in ("down", "revive"):
        pack["explorer"][n] = frame_info(os.path.join(OUT, "explorer", n + ".png"), [128, 232])
    for mode in ("float", "follow", "work"):
        for k in range(4):
            img = draw_lumen(mode, k, 300 + k)
            path = os.path.join(OUT, "lumen", "%s_%02d.png" % (mode, k + 1))
            img.save(path)
            pack["lumen"]["%s_%02d" % (mode, k + 1)] = frame_info(path, [LW // 2, LW // 2])
        print("lumen", mode)
    img = draw_emberling(400)
    path = os.path.join(OUT, "emberling", "idle.png")
    img.save(path)
    pack["emberling"]["idle"] = frame_info(path, [LW // 2, LW - 2])
    print("emberling idle")
    with open(os.path.join(OUT, "art_pack.json"), "w") as f:
        json.dump(pack, f, indent=1, sort_keys=True)
        f.write("\n")


if __name__ == "__main__":
    main()
