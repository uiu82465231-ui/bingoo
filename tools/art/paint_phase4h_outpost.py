"""
STARLiT Phase 4H — Semi-Pixel HD-2D Outpost Module Sprite Generator (Pure Stdlib PNG).
Generates 24 RGBA PNGs (12 base + 12 _glow) with true alpha transparency:
  - Amber glow = active/working
  - Mint-cyan glow = ready to collect/harvest
  - Ground contact shadows, lid seam/latches, condenser pipes/tank, multi-stage alien sprouts
"""
import os, struct, zlib

OUT_DIR = r"C:\Users\uiu82\Documents\Codex\2026-11-27\new-chat-2\work\starlit-night-playtest\assets\sprites\outpost"
os.makedirs(OUT_DIR, exist_ok=True)

OUTLINE = (16, 20, 32, 255)
STEEL_DARK = (46, 56, 76, 255)
STEEL_MID = (76, 92, 118, 255)
STEEL_HI = (116, 138, 168, 255)
BRASS = (196, 146, 72, 255)
BRASS_HI = (238, 194, 108, 255)
AMBER = (255, 178, 56, 255)
AMBER_HI = (255, 232, 148, 255)
AMBER_GLOW = (255, 168, 42, 220)
MINT = (92, 245, 204, 255)
MINT_HI = (180, 255, 238, 255)
MINT_GLOW = (76, 245, 208, 225)
CYAN_WATER = (68, 198, 232, 255)
SOIL_DARK = (42, 34, 48, 255)
SOIL_MID = (64, 52, 72, 255)
SHADOW = (10, 14, 24, 128)
LEAF_DARK = (38, 124, 116, 255)
LEAF_MID = (64, 186, 164, 255)
LEAF_HI = (118, 244, 208, 255)
FRUIT_GLOW = (255, 224, 96, 255)


class Canvas:
    def __init__(self, w=96, h=96):
        self.w = w
        self.h = h
        self.px = bytearray(w * h * 4)

    def blend(self, x, y, col):
        if x < 0 or y < 0 or x >= self.w or y >= self.h:
            return
        i = (y * self.w + x) * 4
        sr, sg, sb, sa = col
        if sa >= 255:
            self.px[i] = sr; self.px[i+1] = sg; self.px[i+2] = sb; self.px[i+3] = 255
            return
        if sa <= 0:
            return
        da = self.px[i+3]
        if da == 0:
            self.px[i] = sr; self.px[i+1] = sg; self.px[i+2] = sb; self.px[i+3] = sa
            return
        a = sa / 255.0
        inv = 1.0 - a
        self.px[i] = int(sr * a + self.px[i] * inv)
        self.px[i+1] = int(sg * a + self.px[i+1] * inv)
        self.px[i+2] = int(sb * a + self.px[i+2] * inv)
        self.px[i+3] = min(255, int(sa + da * inv))

    def rect(self, x0, y0, x1, y1, fill, outline=None, w=2):
        for y in range(max(0, y0), min(self.h, y1 + 1)):
            for x in range(max(0, x0), min(self.w, x1 + 1)):
                if outline is not None and (x < x0 + w or x > x1 - w or y < y0 + w or y > y1 - w):
                    self.blend(x, y, outline)
                elif fill is not None:
                    self.blend(x, y, fill)

    def ellipse(self, cx, cy, rx, ry, fill, outline=None):
        rx2 = max(1, rx * rx)
        ry2 = max(1, ry * ry)
        for y in range(max(0, cy - ry - 1), min(self.h, cy + ry + 2)):
            for x in range(max(0, cx - rx - 1), min(self.w, cx + rx + 2)):
                d = ((x - cx) ** 2) / rx2 + ((y - cy) ** 2) / ry2
                if d <= 1.0:
                    if outline is not None and d >= 0.72:
                        self.blend(x, y, outline)
                    elif fill is not None:
                        self.blend(x, y, fill)

    def line(self, x0, y0, x1, y1, col, thickness=2):
        steps = max(abs(x1 - x0), abs(y1 - y0), 1)
        r = thickness // 2
        for s in range(steps + 1):
            x = int(round(x0 + (x1 - x0) * s / steps))
            y = int(round(y0 + (y1 - y0) * s / steps))
            for dy in range(-r, r + 1):
                for dx in range(-r, r + 1):
                    self.blend(x + dx, y + dy, col)

    def save_png(self, path):
        raw = bytearray()
        stride = self.w * 4
        for y in range(self.h):
            raw.append(0)
            raw.extend(self.px[y * stride:(y + 1) * stride])
        def chunk(tag, data):
            return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)
        ihdr = struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
        with open(path, "wb") as f:
            f.write(png)


def save_pair(name, b, g):
    b.save_png(os.path.join(OUT_DIR, f"{name}.png"))
    g.save_png(os.path.join(OUT_DIR, f"{name}_glow.png"))


def paint_storage(state="idle"):
    b, g = Canvas(), Canvas()
    b.ellipse(48, 80, 36, 10, SHADOW)
    b.rect(16, 40, 80, 78, STEEL_DARK, OUTLINE, 2)
    b.rect(18, 42, 78, 52, STEEL_MID)
    # Angled lid top
    b.rect(20, 28, 76, 40, STEEL_HI, OUTLINE, 2)
    b.line(16, 40, 80, 40, OUTLINE, 2)
    # Corner bumpers
    b.rect(16, 40, 22, 78, STEEL_MID, OUTLINE, 1)
    b.rect(74, 40, 80, 78, STEEL_MID, OUTLINE, 1)
    # Dual latches across lid seam
    for lx in (28, 60):
        b.rect(lx, 36, lx + 8, 49, BRASS, OUTLINE, 1)
        b.rect(lx + 2, 38, lx + 6, 42, BRASS_HI)
    # LED strip
    b.rect(38, 58, 58, 66, OUTLINE)
    led = MINT if state == "ready" else (110, 128, 152, 255)
    b.rect(40, 60, 56, 64, led)
    if state == "ready":
        g.rect(38, 58, 58, 66, MINT_GLOW)
        g.ellipse(48, 62, 16, 10, (76, 245, 208, 75))
    else:
        g.rect(42, 60, 54, 64, (120, 170, 210, 80))
    save_pair(f"outpost_storage_{state}", b, g)


def paint_power(state="idle"):
    b, g = Canvas(), Canvas()
    b.ellipse(48, 82, 34, 10, SHADOW)
    b.rect(18, 62, 78, 80, STEEL_DARK, OUTLINE, 2)
    b.rect(24, 28, 72, 66, STEEL_MID, OUTLINE, 2)
    for ry in range(34, 60, 6):
        b.line(20, ry, 25, ry, STEEL_HI, 2)
        b.line(71, ry, 76, ry, STEEL_HI, 2)
    b.rect(30, 20, 66, 30, STEEL_HI, OUTLINE, 2)
    b.rect(44, 10, 52, 22, BRASS, OUTLINE, 1)
    b.rect(36, 34, 60, 58, OUTLINE)
    if state == "active":
        b.rect(38, 36, 58, 56, AMBER)
        b.rect(42, 38, 54, 54, AMBER_HI)
        g.rect(36, 34, 60, 58, AMBER_GLOW)
        g.ellipse(48, 46, 22, 22, (255, 168, 42, 75))
        g.ellipse(48, 12, 7, 7, AMBER_GLOW)
    else:
        b.rect(38, 36, 58, 56, (42, 52, 68, 255))
        b.line(40, 46, 56, 46, (78, 94, 118, 255), 2)
    save_pair(f"outpost_power_{state}", b, g)


def paint_condenser(state="idle"):
    b, g = Canvas(), Canvas()
    b.ellipse(48, 82, 36, 10, SHADOW)
    b.rect(16, 66, 80, 80, STEEL_DARK, OUTLINE, 2)
    b.rect(20, 22, 44, 68, STEEL_MID, OUTLINE, 2)
    b.ellipse(32, 20, 11, 7, STEEL_HI, OUTLINE)
    # Pipe feeding into right glass tank
    b.line(44, 28, 62, 28, BRASS, 4)
    b.line(62, 28, 62, 38, BRASS, 4)
    b.line(44, 28, 62, 28, BRASS_HI, 1)
    # Right glass tank
    b.rect(48, 38, 76, 68, (30, 48, 66, 255), OUTLINE, 2)
    if state == "ready":
        b.rect(50, 42, 74, 66, MINT)
        b.rect(52, 44, 60, 64, MINT_HI)
        g.rect(48, 40, 76, 68, MINT_GLOW)
        g.ellipse(62, 54, 22, 22, (76, 245, 208, 72))
    elif state == "active":
        b.rect(50, 52, 74, 66, CYAN_WATER)
        b.rect(26, 36, 38, 46, AMBER)
        g.rect(26, 36, 38, 46, AMBER_GLOW)
        g.ellipse(32, 41, 14, 14, (255, 168, 42, 70))
        g.rect(50, 52, 74, 66, (68, 198, 232, 110))
    else:
        b.rect(26, 36, 38, 46, (56, 68, 86, 255))
    b.line(48, 52, 76, 52, OUTLINE, 1)
    save_pair(f"outpost_condenser_{state}", b, g)


def paint_grow(stage="empty"):
    b, g = Canvas(), Canvas()
    b.ellipse(48, 80, 40, 11, SHADOW)
    b.rect(10, 50, 86, 78, STEEL_DARK, OUTLINE, 2)
    b.rect(12, 52, 84, 60, STEEL_MID)
    b.rect(16, 42, 80, 54, SOIL_DARK, OUTLINE, 2)
    for sx in (26, 42, 58, 68):
        b.ellipse(sx, 48, 4, 2, SOIL_MID)
    b.rect(10, 58, 18, 74, BRASS, OUTLINE, 1)
    if stage == "seeded":
        for sx in (32, 48, 64):
            b.ellipse(sx, 47, 3, 2, AMBER)
        g.ellipse(48, 47, 20, 6, (255, 178, 56, 65))
    elif stage == "sprout":
        for sx in (32, 48, 64):
            b.line(sx, 48, sx, 36, LEAF_MID, 2)
            b.ellipse(sx, 36, 5, 4, LEAF_HI, OUTLINE)
        g.ellipse(48, 36, 22, 8, (76, 245, 208, 70))
    elif stage == "growing":
        for sx in (30, 48, 66):
            b.line(sx, 48, sx, 26, LEAF_DARK, 3)
            b.ellipse(sx, 28, 8, 7, LEAF_MID, OUTLINE)
            b.ellipse(sx, 26, 4, 3, LEAF_HI)
        b.rect(12, 60, 16, 72, AMBER)
        g.rect(12, 60, 16, 72, AMBER_GLOW)
        g.ellipse(48, 28, 26, 12, (76, 245, 208, 90))
    elif stage == "ready":
        for sx in (28, 48, 68):
            b.line(sx, 48, sx, 22, LEAF_DARK, 3)
            b.ellipse(sx, 26, 10, 8, LEAF_MID, OUTLINE)
            b.ellipse(sx, 19, 5, 5, FRUIT_GLOW, OUTLINE)
            g.ellipse(sx, 19, 8, 8, (255, 230, 110, 210))
        b.rect(12, 60, 16, 72, MINT)
        g.rect(12, 60, 16, 72, MINT_GLOW)
        g.ellipse(48, 24, 30, 14, (92, 245, 204, 85))
    save_pair(f"outpost_grow_{stage}", b, g)


if __name__ == "__main__":
    paint_storage("idle")
    paint_storage("ready")
    paint_power("idle")
    paint_power("active")
    paint_condenser("idle")
    paint_condenser("active")
    paint_condenser("ready")
    for st in ("empty", "seeded", "sprout", "growing", "ready"):
        paint_grow(st)
    print("Generated 24 Phase 4H outpost HD-2D PNGs (12 base + 12 glow) in", OUT_DIR)
