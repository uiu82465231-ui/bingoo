#!/usr/bin/env python3
"""STARLiT Phase 4O art: Semi-Pixel HD-2D sprites for the alien civilisation.

Run from the project root:  python3 tools/art/paint_civ_4o.py

Everything is painted at low resolution on a pixel grid (outline, 3-tone shading from the
upper left, a cool rim light) and scaled up 2x with nearest-neighbour, so it sits with the
painted-night props. Emissive bits (eyes, lanterns, crystals) also go to a *_glow.png drawn
unshaded by the game. Original designs for this project; nothing is traced or copied.

Writes (assets/sprites/starlit_4o/):
  npc_<faction>_<role>.png (+ _glow)   80x120  16 settlement NPCs (pivot: bottom centre)
  portrait_<npc_id>.png                96x96   dialogue portraits
  <enemy_kind>.png (+ _glow)           96x96   6 enemies (pivot: centre)
  emblem_<faction>.png                 48x48   faction emblems
  manifest_4o.json                     every file with size, pivot and source
Also writes assets/audio/ambient_settlement_4o.wav (12 s seamless loop).
"""
import json
import math
import os
import struct
import wave
import random

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.getcwd()
OUT = os.path.join(ROOT, "assets/sprites/starlit_4o")
AUDIO = os.path.join(ROOT, "assets/audio")
DATA = os.path.join(ROOT, "data/definitions/civilization_4o.json")

INK = (14, 16, 28, 255)
RIM = (150, 200, 255, 255)

FACTION = {
    "verdari": {"skin": (150, 214, 170), "cloth": (56, 132, 92), "trim": (196, 226, 120), "hair": (40, 86, 60), "glow": (130, 255, 170)},
    "kharuun": {"skin": (150, 140, 136), "cloth": (150, 86, 48), "trim": (222, 170, 80), "hair": (88, 64, 52), "glow": (255, 170, 80)},
    "nymari": {"skin": (120, 170, 220), "cloth": (52, 104, 150), "trim": (150, 230, 240), "hair": (60, 70, 140), "glow": (110, 230, 255)},
    "ashen": {"skin": (176, 150, 140), "cloth": (52, 46, 52), "trim": (196, 70, 60), "hair": (40, 36, 40), "glow": (255, 130, 70)},
}


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


def rgba(c, a=255):
    return tuple(c[:3]) + (a,)


def outline(img):
    """1px ink outline around every opaque pixel (behind the art)."""
    a = img.getchannel("A").point(lambda v: 255 if v > 40 else 0)
    grown = a.filter(ImageFilter.MaxFilter(3))
    ink = Image.new("RGBA", img.size, INK)
    base = Image.new("RGBA", img.size, (0, 0, 0, 0))
    base.paste(ink, mask=grown)
    base.alpha_composite(img)
    return base


def rim_light(img, side=-1):
    """Cool rim on the lit edge (upper left by default)."""
    px = img.load()
    w, h = img.size
    out = img.copy()
    op = out.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] < 200 or px[x, y][:3] == INK[:3]:
                continue
            nx = x + side
            if 0 <= nx < w and (px[nx, y][3] < 40 or px[nx, y][:3] == INK[:3]):
                r, g, b, a = px[x, y]
                op[x, y] = (min(255, (r + RIM[0]) // 2), min(255, (g + RIM[1]) // 2), min(255, (b + RIM[2]) // 2), a)
    return out


def up(img, k=2):
    return img.resize((img.width * k, img.height * k), Image.NEAREST)


def glow_pass(g):
    if g.getbbox() is None:
        return g
    soft = g.filter(ImageFilter.GaussianBlur(1.2))
    soft.alpha_composite(g)
    return soft


# --- NPC figures (40 x 60 grid) ------------------------------------------------------------

def npc(faction, role, seed):
    rnd = random.Random(seed)
    P = FACTION[faction]
    img = Image.new("RGBA", (40, 60), (0, 0, 0, 0))
    gl = Image.new("RGBA", (40, 60), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    dg = ImageDraw.Draw(gl)
    cloth, trim, skin, hair = P["cloth"], P["trim"], P["skin"], P["hair"]
    stocky = faction == "kharuun"
    tall = faction == "nymari"
    cx = 20
    top = 10 if not stocky else 14
    if tall:
        top = 7
    # feet shadow
    d.ellipse((cx - 11, 55, cx + 11, 59), fill=(10, 14, 24, 110))
    # legs / boots
    lw = 4 if not stocky else 5
    d.rectangle((cx - lw - 1, 46, cx - 1, 55), fill=rgba(shade(cloth, 0.55)))
    d.rectangle((cx + 1, 46, cx + lw + 1, 55), fill=rgba(shade(cloth, 0.45)))
    d.rectangle((cx - lw - 2, 53, cx - 1, 56), fill=rgba(shade(hair, 0.8)))
    d.rectangle((cx + 1, 53, cx + lw + 2, 56), fill=rgba(shade(hair, 0.7)))
    # robe / torso (trapezoid), right side in shade
    sw = 8 if not stocky else 11
    bw = 11 if not stocky else 12
    if tall:
        sw, bw = 7, 10
    ty = top + 13
    d.polygon([(cx - sw, ty), (cx + sw, ty), (cx + bw, 49), (cx - bw, 49)], fill=rgba(cloth))
    d.polygon([(cx + 1, ty), (cx + sw, ty), (cx + bw, 49), (cx + 2, 49)], fill=rgba(shade(cloth, 0.78)))
    d.line((cx - bw + 1, 48, cx + bw - 1, 48), fill=rgba(trim))
    d.line((cx, ty + 1, cx, 47), fill=rgba(shade(trim, 0.85)))
    # belt
    d.rectangle((cx - sw - 1, ty + 12, cx + sw + 1, ty + 13), fill=rgba(shade(trim, 0.7)))
    # arms
    d.rectangle((cx - sw - 3, ty + 1, cx - sw, ty + 15), fill=rgba(shade(cloth, 0.9)))
    d.rectangle((cx + sw, ty + 1, cx + sw + 3, ty + 15), fill=rgba(shade(cloth, 0.7)))
    d.rectangle((cx - sw - 3, ty + 15, cx - sw, ty + 17), fill=rgba(skin))
    d.rectangle((cx + sw, ty + 15, cx + sw + 3, ty + 17), fill=rgba(shade(skin, 0.8)))
    # head
    hr = 6 if not stocky else 7
    hy = top + 6
    d.ellipse((cx - hr, hy - hr, cx + hr, hy + hr), fill=rgba(skin))
    d.pieslice((cx - hr, hy - hr, cx + hr, hy + hr), -60, 90, fill=rgba(shade(skin, 0.8)))
    # eyes
    eye = (20, 24, 40, 255)
    if faction == "ashen":
        # mask over the lower face, glowing eyes
        d.rectangle((cx - hr + 1, hy, cx + hr - 1, hy + hr - 1), fill=rgba((70, 64, 70)))
        d.line((cx - hr + 2, hy + 3, cx + hr - 2, hy + 3), fill=rgba((40, 36, 42)))
        for ex in (cx - 3, cx + 2):
            d.point((ex, hy - 1), fill=rgba(P["glow"]))
            d.point((ex + 1, hy - 1), fill=rgba(P["glow"]))
            dg.rectangle((ex, hy - 1, ex + 1, hy - 1), fill=rgba(P["glow"], 230))
    else:
        d.point((cx - 3, hy), fill=eye)
        d.point((cx + 2, hy), fill=eye)
        if faction == "nymari":
            d.point((cx - 3, hy - 1), fill=rgba(P["glow"]))
            d.point((cx + 2, hy - 1), fill=rgba(P["glow"]))
    # headgear
    if faction == "verdari":
        d.pieslice((cx - hr - 1, hy - hr - 2, cx + hr + 1, hy + hr - 2), 180, 360, fill=rgba(shade(cloth, 1.1)))
        for k in range(3):
            lx = cx - 4 + k * 4
            d.polygon([(lx, hy - hr - 1), (lx - 2, hy - hr - 6 - (k % 2) * 2), (lx + 2, hy - hr - 5)], fill=rgba(trim))
        dg.point((cx, hy - hr - 7), fill=rgba(P["glow"], 200))
    elif faction == "kharuun":
        d.rectangle((cx - hr - 1, hy - hr - 1, cx + hr + 1, hy - hr + 2), fill=rgba(shade(trim, 0.8)))
        d.polygon([(cx - 3, hy + 3), (cx + 3, hy + 3), (cx + 1, hy + 11), (cx - 1, hy + 11)], fill=rgba(hair))   # braided beard
        d.point((cx, hy + 7), fill=rgba(trim))
        d.polygon([(cx - hr - 1, hy - hr), (cx - hr - 4, hy - hr - 4), (cx - hr + 1, hy - hr - 1)], fill=rgba((210, 200, 180)))
        d.polygon([(cx + hr + 1, hy - hr), (cx + hr + 4, hy - hr - 4), (cx + hr - 1, hy - hr - 1)], fill=rgba((180, 170, 150)))
    elif faction == "nymari":
        d.polygon([(cx - 2, hy - hr), (cx, hy - hr - 8), (cx + 2, hy - hr)], fill=rgba(trim))
        d.polygon([(cx - hr, hy - 1), (cx - hr - 4, hy - 4), (cx - hr, hy + 2)], fill=rgba(shade(trim, 0.85)))
        d.polygon([(cx + hr, hy - 1), (cx + hr + 4, hy - 4), (cx + hr, hy + 2)], fill=rgba(shade(trim, 0.7)))
        dg.point((cx, hy - hr - 7), fill=rgba(P["glow"], 220))
    elif faction == "ashen":
        d.pieslice((cx - hr - 2, hy - hr - 2, cx + hr + 2, hy + hr), 180, 360, fill=rgba(shade(cloth, 1.2)))
        d.rectangle((cx - sw - 2, ty - 1, cx + sw + 2, ty + 2), fill=rgba(trim))      # red scarf
        d.rectangle((cx + sw - 2, ty + 2, cx + sw, ty + 8), fill=rgba(shade(trim, 0.8)))
        d.rectangle((cx - sw - 4, ty, cx - sw + 1, ty + 4), fill=rgba((110, 104, 100)))  # scrap pauldron
    # role props (right hand at x cx+sw+2, y ty+16 ; left hand cx-sw-2)
    rx, ry = cx + sw + 2, ty + 16
    lx, ly = cx - sw - 2, ty + 16
    wood = (120, 86, 60)
    metal = (150, 160, 176)
    if role == "elder":
        d.line((rx, ry - 22, rx, ry + 14), fill=rgba(wood), width=2)
        d.ellipse((rx - 2, ry - 25, rx + 2, ry - 21), fill=rgba(P["glow"]))
        dg.ellipse((rx - 2, ry - 25, rx + 2, ry - 21), fill=rgba(P["glow"], 240))
    elif role == "merchant":
        d.rectangle((lx - 5, ly - 4, lx + 1, ly + 3), fill=rgba(shade(trim, 0.75)))
        d.line((lx - 5, ly - 4, lx + 1, ly - 4), fill=rgba(trim))
        d.ellipse((rx - 1, ry - 1, rx + 2, ry + 2), fill=rgba((240, 210, 90)))
    elif role == "grower":
        d.rectangle((lx - 5, ly - 1, lx + 1, ly + 4), fill=rgba(wood))
        d.point((lx - 3, ly - 2), fill=rgba((120, 240, 140)))
        d.point((lx - 1, ly - 3), fill=rgba((120, 240, 140)))
    elif role == "healer":
        d.rectangle((rx - 1, ry - 3, rx + 2, ry + 1), fill=rgba(P["glow"]))
        dg.rectangle((rx - 1, ry - 3, rx + 2, ry + 1), fill=rgba(P["glow"], 220))
    elif role == "smith":
        d.line((rx, ry - 8, rx, ry + 2), fill=rgba(wood), width=1)
        d.rectangle((rx - 3, ry - 10, rx + 3, ry - 7), fill=rgba(metal))
    elif role == "miner":
        d.line((rx, ry - 8, rx, ry + 3), fill=rgba(wood))
        d.line((rx - 4, ry - 8, rx + 4, ry - 9), fill=rgba(metal))
        d.point((cx, hy - hr - 2), fill=rgba((255, 220, 120)))
        dg.ellipse((cx - 1, hy - hr - 3, cx + 1, hy - hr - 1), fill=rgba((255, 220, 120), 230))
    elif role == "engineer":
        d.line((rx, ry - 6, rx + 2, ry + 2), fill=rgba(metal), width=2)
        d.rectangle((cx - 4, hy - 3, cx + 3, hy - 1), fill=rgba((90, 200, 220)))
        dg.rectangle((cx - 4, hy - 3, cx + 3, hy - 1), fill=rgba((90, 200, 220), 140))
    elif role == "scholar":
        d.rectangle((lx - 5, ly - 4, lx + 1, ly + 1), fill=rgba((230, 220, 190)))
        d.line((lx - 2, ly - 4, lx - 2, ly + 1), fill=rgba(trim))
        dg.point((lx - 4, ly - 2), fill=rgba(P["glow"], 200))
    elif role == "fisher":
        d.line((rx, ry - 24, rx, ry + 10), fill=rgba(wood))
        d.polygon([(rx - 2, ry - 24), (rx, ry - 29), (rx + 2, ry - 24)], fill=rgba(metal))
    elif role == "scout":
        d.arc((rx - 4, ry - 16, rx + 4, ry + 4), 280, 80, fill=rgba(wood), width=1)
        d.line((rx + 1, ry - 15, rx + 1, ry + 3), fill=rgba((220, 220, 220, 180)))
    elif role == "smuggler":
        d.line((rx, ry - 4, rx + 3, ry + 3), fill=rgba(metal))
        d.pieslice((cx - hr - 3, hy - hr - 3, cx + hr + 3, hy + hr + 1), 180, 360, fill=rgba(shade(cloth, 0.9)))
        for ex in (cx - 3, cx + 2):
            d.point((ex, hy - 1), fill=rgba(P["glow"]))
    elif role == "guard":
        d.line((rx, ry - 20, rx, ry + 8), fill=rgba(metal), width=2)
        d.rectangle((lx - 6, ly - 8, lx, ly + 4), fill=rgba((96, 90, 88)))
        d.line((lx - 6, ly - 8, lx, ly - 8), fill=rgba(trim))
    # a little per-NPC variation in trim placement
    if rnd.random() < 0.5:
        d.point((cx - 4, ty + 6), fill=rgba(trim))
        d.point((cx + 4, ty + 9), fill=rgba(trim))
    img = rim_light(outline(img))
    return up(img), up(glow_pass(gl))


def portrait(faction, role, seed, name):
    """Bust on a faction disc (48x48 -> 96x96)."""
    P = FACTION[faction]
    fig, _ = npc(faction, role, seed)
    small = fig.resize((40, 60), Image.NEAREST)
    bust = small.crop((4, 0, 36, 32)).resize((40, 40), Image.NEAREST)
    can = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(can)
    d.ellipse((1, 1, 46, 46), fill=rgba(shade(P["cloth"], 0.45)), outline=rgba(P["trim"]), width=2)
    for k in range(5):
        a = 0.6 + k * 0.5
        d.point((int(24 + 18 * math.cos(a)), int(24 + 18 * math.sin(a))), fill=rgba(P["glow"]))
    can.alpha_composite(bust, (4, 6))
    mask = Image.new("L", (48, 48), 0)
    ImageDraw.Draw(mask).ellipse((1, 1, 46, 46), fill=255)
    out = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    out.paste(can, mask=mask)
    ImageDraw.Draw(out).ellipse((1, 1, 46, 46), outline=rgba(P["trim"]), width=1)
    return up(out)


# --- Enemies (48 x 48 grid) --------------------------------------------------------------------

def enemy(kind):
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    gl = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    dg = ImageDraw.Draw(gl)
    ember = (255, 130, 70)
    cyan = (110, 240, 230)
    if kind.startswith("ashen"):
        cloth = (58, 50, 56)
        red = (200, 70, 60)
        big = kind == "ashen_heavy"
        cx = 24
        top = 6 if big else 10
        sw = 10 if big else 7
        d.ellipse((cx - 12, 43, cx + 12, 47), fill=(10, 14, 24, 110))
        d.rectangle((cx - sw + 2, 34, cx - 1, 44), fill=rgba(shade(cloth, 0.7)))
        d.rectangle((cx + 1, 34, cx + sw - 2, 44), fill=rgba(shade(cloth, 0.55)))
        d.polygon([(cx - sw, top + 12), (cx + sw, top + 12), (cx + sw + 2, 36), (cx - sw - 2, 36)], fill=rgba(cloth))
        d.polygon([(cx + 1, top + 12), (cx + sw, top + 12), (cx + sw + 2, 36), (cx + 2, 36)], fill=rgba(shade(cloth, 0.8)))
        d.rectangle((cx - sw, top + 11, cx + sw, top + 14), fill=rgba(red))
        hr = 6 if big else 5
        hy = top + 5
        d.ellipse((cx - hr, hy - hr, cx + hr, hy + hr), fill=rgba((88, 80, 86)))
        d.rectangle((cx - hr + 1, hy - 1, cx + hr - 1, hy + 1), fill=rgba((30, 26, 30)))
        for ex in (cx - 3, cx + 2):
            d.rectangle((ex, hy - 1, ex + 1, hy), fill=rgba(ember))
            dg.rectangle((ex, hy - 1, ex + 1, hy), fill=rgba(ember, 240))
        if big:
            d.rectangle((cx - sw - 5, top + 12, cx - sw, top + 20), fill=rgba((120, 112, 108)))
            d.rectangle((cx + sw, top + 12, cx + sw + 5, top + 20), fill=rgba((100, 92, 90)))
            d.rectangle((cx + sw + 1, top + 20, cx + sw + 7, top + 30), fill=rgba((90, 84, 80)))   # slam gauntlet
            dg.point((cx + sw + 4, top + 28), fill=rgba(ember, 220))
        elif kind == "ashen_marksman":
            d.line((cx - sw - 6, top + 18, cx + sw + 8, top + 14), fill=rgba((150, 150, 160)), width=2)
            d.point((cx + sw + 8, top + 14), fill=rgba(ember))
            dg.point((cx + sw + 8, top + 14), fill=rgba(ember, 230))
        else:
            d.line((cx + sw + 1, top + 14, cx + sw + 5, top + 26), fill=rgba((170, 170, 180)), width=1)
            d.polygon([(cx - sw, top + 14), (cx - sw - 6, top + 30), (cx - sw + 1, top + 26)], fill=rgba(red))   # scarf tail
    elif kind == "ancient_defender":
        stone = (96, 120, 118)
        d.ellipse((10, 42, 38, 47), fill=(10, 14, 24, 110))
        d.rectangle((16, 32, 21, 44), fill=rgba(shade(stone, 0.7)))
        d.rectangle((27, 32, 32, 44), fill=rgba(shade(stone, 0.6)))
        d.polygon([(13, 14), (35, 14), (33, 34), (15, 34)], fill=rgba(stone))
        d.polygon([(25, 14), (35, 14), (33, 34), (25, 34)], fill=rgba(shade(stone, 0.8)))
        d.rectangle((18, 4, 30, 14), fill=rgba(shade(stone, 1.1)))
        d.rectangle((20, 8, 28, 9), fill=rgba(cyan))
        dg.rectangle((20, 8, 28, 9), fill=rgba(cyan, 240))
        d.line((24, 18, 24, 30), fill=rgba(cyan))
        d.line((19, 24, 29, 24), fill=rgba(cyan))
        dg.line((24, 18, 24, 30), fill=rgba(cyan, 180))
        d.rectangle((4, 14, 12, 34), fill=rgba(shade(stone, 0.9)))   # tower shield
        d.rectangle((6, 18, 10, 30), fill=rgba(shade(stone, 1.2)))
    elif kind == "security_drone":
        body = (120, 132, 160)
        d.ellipse((14, 40, 34, 44), fill=(10, 14, 24, 80))
        d.ellipse((12, 12, 36, 32), fill=rgba(body))
        d.pieslice((12, 12, 36, 32), -40, 120, fill=rgba(shade(body, 0.75)))
        d.ellipse((20, 18, 28, 26), fill=rgba((40, 44, 60)))
        d.ellipse((22, 20, 26, 24), fill=rgba((255, 90, 80)))
        dg.ellipse((21, 19, 27, 25), fill=rgba((255, 90, 80), 230))
        for x0 in (4, 36):
            d.rectangle((x0, 18, x0 + 8, 21), fill=rgba(shade(body, 0.9)))
            d.line((x0, 16, x0 + 8, 16), fill=rgba((200, 220, 255, 200)))
        d.line((24, 32, 24, 37), fill=rgba(shade(body, 0.6)))
    elif kind == "crystal_warden":
        crys = (140, 120, 240)
        d.ellipse((6, 42, 42, 47), fill=(10, 14, 24, 110))
        d.polygon([(24, 2), (38, 16), (34, 40), (14, 40), (10, 16)], fill=rgba(shade(crys, 0.75)))
        d.polygon([(24, 2), (38, 16), (34, 40), (24, 40)], fill=rgba(shade(crys, 0.55)))
        d.polygon([(24, 8), (30, 18), (24, 30), (18, 18)], fill=rgba(crys))
        dg.polygon([(24, 10), (29, 18), (24, 28), (19, 18)], fill=rgba((180, 160, 255), 220))
        for (x0, y0) in ((6, 22), (38, 22)):
            d.polygon([(x0 - 4, y0), (x0, y0 - 10), (x0 + 4, y0), (x0, y0 + 10)], fill=rgba(shade(crys, 0.9)))
    img = rim_light(outline(img))
    return up(img), up(glow_pass(gl))


def emblem(faction):
    P = FACTION[faction]
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(12, 1), (22, 6), (20, 18), (12, 23), (4, 18), (2, 6)], fill=rgba(shade(P["cloth"], 0.8)), outline=rgba(P["trim"]))
    g = rgba(P["glow"])
    if faction == "verdari":
        d.polygon([(12, 5), (16, 12), (12, 19), (8, 12)], fill=g)
        d.line((12, 8, 12, 18), fill=rgba(shade(P["cloth"], 0.5)))
    elif faction == "kharuun":
        d.rectangle((8, 9, 16, 13), fill=g)
        d.line((12, 13, 12, 19), fill=g, width=2)
    elif faction == "nymari":
        d.arc((6, 6, 18, 18), 200, 340, fill=g, width=2)
        d.polygon([(10, 14), (12, 18), (14, 14)], fill=g)
    elif faction == "ashen":
        d.ellipse((8, 7, 16, 15), outline=g, width=1)
        d.point((10, 11), fill=g)
        d.point((14, 11), fill=g)
        d.line((8, 17, 16, 17), fill=g)
    return up(outline(img))


# --- Ambient loop -------------------------------------------------------------------------------

def ambient_wav(path, secs=12.0, rate=22050):
    """Soft wind bed + sparse pentatonic chimes; the loop point is seamless (all periods divide secs)."""
    n = int(secs * rate)
    rnd = random.Random(404)
    noise = [rnd.uniform(-1, 1) for _ in range(n)]
    # low-pass the noise twice, circularly, for a seamless wind bed
    for _ in range(2):
        acc = noise[-1]
        out = []
        for v in noise:
            acc += 0.02 * (v - acc)
            out.append(acc)
        noise = out
    peak = max(abs(v) for v in noise) or 1.0
    notes = [392.0, 440.0, 523.25, 587.33, 659.25]
    chimes = []
    for k in range(9):
        chimes.append((rnd.uniform(0.2, secs - 2.4), rnd.choice(notes)))
    frames = bytearray()
    for i in range(n):
        tt = i / rate
        swell = 0.55 + 0.45 * math.sin(2 * math.pi * tt / secs)
        v = 0.22 * swell * noise[i] / peak
        for (t0, f) in chimes:
            dt = (tt - t0) % secs
            if dt < 2.2:
                v += 0.07 * math.exp(-dt * 2.2) * math.sin(2 * math.pi * f * dt) * (1 + 0.3 * math.sin(2 * math.pi * f * 2.01 * dt))
        frames += struct.pack("<h", int(max(-1.0, min(1.0, v)) * 30000))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(bytes(frames))


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(AUDIO, exist_ok=True)
    data = json.load(open(DATA))
    manifest = {"version": 1, "style": "semi-pixel HD-2D, 2x nearest upscale, painted night palette", "files": []}

    def rec(fname, img, pivot, source):
        img.save(os.path.join(OUT, fname))
        manifest["files"].append({"file": fname, "size": [img.width, img.height], "pivot": pivot, "source": source})

    for i, (nid, n) in enumerate(sorted(data["npcs"].items())):
        fig, gl = npc(n["faction"], n["role"], 1000 + i)
        rec(n["sprite"] + ".png", fig, "bottom_center", "paint_civ_4o.npc")
        if gl.getbbox() is not None:
            rec(n["sprite"] + "_glow.png", gl, "bottom_center", "paint_civ_4o.npc glow")
        rec(n["portrait"] + ".png", portrait(n["faction"], n["role"], 1000 + i, n["name"]), "center", "paint_civ_4o.portrait")
    for kind in data["enemies"]:
        img, gl = enemy(kind)
        rec(kind + ".png", img, "center", "paint_civ_4o.enemy")
        if gl.getbbox() is not None:
            rec(kind + "_glow.png", gl, "center", "paint_civ_4o.enemy glow")
    for fid in data["factions"]:
        rec("emblem_%s.png" % fid, emblem(fid), "center", "paint_civ_4o.emblem")
    wav = os.path.join(AUDIO, "ambient_settlement_4o.wav")
    ambient_wav(wav)
    manifest["audio"] = [{"file": "res://assets/audio/ambient_settlement_4o.wav", "loop": True, "seconds": 12.0, "source": "paint_civ_4o.ambient_wav"}]
    manifest["files"].sort(key=lambda r: r["file"])
    with open(os.path.join(OUT, "manifest_4o.json"), "w") as f:
        json.dump(manifest, f, indent=1)
        f.write("\n")
    print("wrote %d sprites + ambient loop" % len(manifest["files"]))


if __name__ == "__main__":
    main()
