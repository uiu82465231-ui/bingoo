"""Generate Phase 4F HD-2D Semi-Pixel underwater sprites, creatures, resources & icons (pure stdlib)."""
import json, math, os, struct, zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "sprites", "starlit_night")
OUTLINE = (12, 16, 33, 255)


def write_png(path, w, h, buf):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(buf[y * w * 4 : (y + 1) * w * 4])

    def chunk(tag, data):
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


class Canvas:
    def __init__(self, w, h):
        self.w = w
        self.h = h
        self.buf = bytearray(w * h * 4)

    def set_px(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            i = (y * self.w + x) * 4
            if c[3] == 255 or self.buf[i + 3] == 0:
                self.buf[i : i + 4] = bytes(c)
            else:
                a = c[3] / 255.0
                ia = 1.0 - a
                self.buf[i] = int(c[0] * a + self.buf[i] * ia)
                self.buf[i + 1] = int(c[1] * a + self.buf[i + 1] * ia)
                self.buf[i + 2] = int(c[2] * a + self.buf[i + 2] * ia)
                self.buf[i + 3] = min(255, int(c[3] + self.buf[i + 3] * ia))

    def get_a(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.buf[(y * self.w + x) * 4 + 3]
        return 0

    def ellipse(self, cx, cy, rx, ry, col):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                dx = (x - cx) / max(rx, 0.1)
                dy = (y - cy) / max(ry, 0.1)
                if dx * dx + dy * dy <= 1.0:
                    self.set_px(x, y, col)

    def poly(self, pts, col):
        ys = [p[1] for p in pts]
        y0, y1 = max(0, int(min(ys))), min(self.h - 1, int(max(ys)))
        n = len(pts)
        for y in range(y0, y1 + 1):
            xs = []
            for i in range(n):
                x1, yy1 = pts[i]
                x2, yy2 = pts[(i + 1) % n]
                if (yy1 <= y < yy2) or (yy2 <= y < yy1):
                    xs.append(x1 + (y - yy1) * (x2 - x1) / (yy2 - yy1))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                for x in range(max(0, int(xs[i])), min(self.w, int(xs[i + 1]) + 1)):
                    self.set_px(x, y, col)

    def add_outline(self, col=OUTLINE):
        marks = []
        for y in range(self.h):
            for x in range(self.w):
                if self.get_a(x, y) == 0:
                    if (
                        self.get_a(x - 1, y) > 120
                        or self.get_a(x + 1, y) > 120
                        or self.get_a(x, y - 1) > 120
                        or self.get_a(x, y + 1) > 120
                    ):
                        marks.append((x, y))
        for x, y in marks:
            self.set_px(x, y, col)

    def scale2x(self):
        out = Canvas(self.w * 2, self.h * 2)
        for y in range(self.h):
            for x in range(self.w):
                i = (y * self.w + x) * 4
                c = self.buf[i : i + 4]
                for dy in (0, 1):
                    for dx in (0, 1):
                        j = ((y * 2 + dy) * out.w + (x * 2 + dx)) * 4
                        out.buf[j : j + 4] = c
        return out


def paint_glowfin():
    c, g = Canvas(48, 36), Canvas(48, 36)
    c.ellipse(26, 18, 12, 7, (38, 134, 152, 255))
    c.ellipse(24, 16, 9, 4, (74, 214, 206, 255))
    # Tail & dorsal mint fins
    c.poly([(14, 18), (4, 9), (7, 18), (4, 27)], (102, 255, 224, 255))
    g.poly([(14, 18), (4, 9), (7, 18), (4, 27)], (102, 255, 224, 255))
    c.poly([(22, 12), (28, 4), (32, 12)], (122, 255, 232, 255))
    g.poly([(22, 12), (28, 4), (32, 12)], (122, 255, 232, 255))
    c.ellipse(33, 17, 2.2, 2.2, (255, 236, 152, 255))
    g.ellipse(33, 17, 2.2, 2.2, (255, 236, 152, 255))
    c.add_outline()
    return c.scale2x(), g.scale2x()


def paint_shellback(tucked: bool):
    c, g = Canvas(64, 56), Canvas(64, 56)
    # Armored stone-crystal shell dome
    c.ellipse(32, 34, 20, 14, (44, 54, 78, 255))
    c.ellipse(32, 31, 16, 10, (66, 82, 114, 255))
    # Crystal plates on shell
    for px, py, h in [(24, 26, 10), (32, 22, 13), (40, 26, 10)]:
        pts = [(px - 4, py + 4), (px, py - h + 4), (px + 4, py + 4)]
        c.poly(pts, (86, 218, 232, 255))
        g.poly(pts, (86, 218, 232, 255))
    if not tucked:
        # Head & feet peeking out
        c.ellipse(50, 38, 7, 5, (52, 112, 124, 255))
        c.ellipse(53, 37, 2, 2, (255, 210, 102, 255))
        g.ellipse(53, 37, 2, 2, (255, 210, 102, 255))
        for fx in (20, 30, 42):
            c.ellipse(fx, 47, 4, 3, (36, 78, 90, 255))
    c.add_outline()
    return c.scale2x(), g.scale2x()


def paint_lantern_stalker(warn: bool):
    c, g = Canvas(80, 68), Canvas(80, 68)
    body = (34, 26, 60, 255)
    hi = (60, 48, 98, 255)
    lure_col = (255, 62, 112, 255) if warn else (255, 198, 78, 255)
    # Sleek predator body & whip tail
    c.poly([(14, 36), (34, 24), (58, 28), (64, 38), (52, 46), (26, 44)], body)
    c.poly([(22, 34), (36, 28), (54, 31), (50, 38), (28, 38)], hi)
    c.poly([(14, 36), (4, 26), (8, 36), (4, 46)], (84, 52, 128, 255))
    # Bioluminescent angler lure stalk
    c.poly([(50, 28), (62, 14), (70, 20), (68, 22), (61, 17), (53, 29)], (88, 130, 160, 255))
    c.ellipse(70, 22, 5, 5, lure_col)
    g.ellipse(70, 22, 6, 6, lure_col)
    # Glowing predator eyes & teeth
    eye = (255, 58, 86, 255) if warn else (120, 248, 232, 255)
    c.ellipse(54, 33, 3, 2.5, eye)
    g.ellipse(54, 33, 3.5, 3, eye)
    for tx in (52, 56, 60):
        c.poly([(tx, 41), (tx + 2, 46), (tx + 4, 41)], (220, 242, 255, 255))
    c.add_outline()
    return c.scale2x(), g.scale2x()


def paint_abyss_manta():
    c, g = Canvas(96, 64), Canvas(96, 64)
    # Sweeping manta wings
    c.poly([(48, 14), (8, 34), (24, 42), (48, 36), (72, 42), (88, 34)], (28, 42, 84, 255))
    c.poly([(48, 18), (18, 33), (30, 38), (48, 33), (66, 38), (78, 33)], (48, 76, 132, 255))
    # Long glowing tail
    c.poly([(46, 36), (50, 36), (49, 60), (47, 60)], (44, 88, 138, 255))
    # Bioluminescent wing ribs
    for sx in (-1, 1):
        for k, dist in enumerate((12, 22, 32)):
            px = 48 + sx * dist
            py = 26 + k * 3
            c.ellipse(px, py, 3, 2, (92, 244, 255, 255))
            g.ellipse(px, py, 3.5, 2.5, (92, 244, 255, 255))
    c.ellipse(48, 24, 5, 4, (148, 128, 255, 255))
    g.ellipse(48, 24, 5, 4, (148, 128, 255, 255))
    c.add_outline()
    return c.scale2x(), g.scale2x()


def paint_resource(kind: str):
    c, g = Canvas(56, 56), Canvas(56, 56)
    if kind == "aqua_crystal":
        c.ellipse(28, 46, 14, 5, (28, 52, 74, 255))
        for pts, col in [
            ([(20, 44), (16, 22), (26, 44)], (48, 204, 232, 255)),
            ([(24, 44), (28, 10), (35, 44)], (96, 248, 255, 255)),
            ([(32, 44), (42, 20), (40, 44)], (58, 184, 228, 255)),
        ]:
            c.poly(pts, col)
            g.poly(pts, col)
    elif kind == "deepwater_fiber":
        c.ellipse(28, 46, 12, 4, (24, 58, 56, 255))
        for bx, top_x in [(22, 16), (28, 26), (34, 38)]:
            c.poly([(bx - 2, 46), (top_x, 12), (top_x + 4, 14), (bx + 2, 46)], (48, 168, 154, 255))
            c.ellipse(top_x + 2, 14, 3, 3, (124, 255, 220, 255))
            g.ellipse(top_x + 2, 14, 3, 3, (124, 255, 220, 255))
    elif kind == "luminescent_pearl":
        # Open bioluminescent clam holding glowing pearl
        c.ellipse(28, 42, 18, 9, (52, 48, 86, 255))
        c.ellipse(28, 30, 16, 8, (72, 66, 118, 255))
        c.ellipse(28, 35, 8, 8, (238, 250, 255, 255))
        c.ellipse(26, 33, 4, 4, (255, 226, 152, 255))
        g.ellipse(28, 35, 9, 9, (198, 244, 255, 255))
    elif kind == "pressure_shell":
        c.ellipse(28, 36, 18, 13, (48, 60, 88, 255))
        c.ellipse(28, 34, 13, 9, (86, 108, 148, 255))
        for rx in (20, 28, 36):
            c.poly([(rx - 2, 30), (rx, 18), (rx + 2, 30)], (142, 118, 255, 255))
            g.poly([(rx - 2, 30), (rx, 18), (rx + 2, 30)], (142, 118, 255, 255))
    elif kind == "ancient_alloy":
        # Alien hexagonal relic plate with amber-cyan runes
        c.poly([(16, 44), (12, 28), (22, 14), (36, 14), (44, 28), (40, 44)], (54, 62, 86, 255))
        c.poly([(20, 40), (17, 28), (24, 18), (34, 18), (39, 28), (36, 40)], (82, 92, 122, 255))
        c.ellipse(28, 29, 6, 6, (255, 188, 72, 255))
        g.ellipse(28, 29, 7, 7, (255, 188, 72, 255))
        c.ellipse(28, 29, 3, 3, (124, 248, 255, 255))
        g.ellipse(28, 29, 3, 3, (124, 248, 255, 255))
    c.add_outline()
    return c.scale2x(), g.scale2x()


def paint_landmark(kind: str):
    c, g = Canvas(80, 96), Canvas(80, 96)
    if kind == "uw_kelp_glow":
        for bx, tx in [(28, 20), (40, 44), (52, 58)]:
            c.poly([(bx - 3, 88), (tx - 2, 16), (tx + 4, 18), (bx + 3, 88)], (28, 112, 118, 255))
            for py in (24, 42, 60):
                c.ellipse(tx + (bx - tx) * (py / 88.0), py, 4, 4, (92, 255, 224, 255))
                g.ellipse(tx + (bx - tx) * (py / 88.0), py, 4, 4, (92, 255, 224, 255))
    elif kind == "uw_dive_vortex":
        c, g = Canvas(80, 60), Canvas(80, 60)
        c.ellipse(40, 30, 34, 20, (24, 96, 126, 200))
        c.ellipse(40, 30, 24, 14, (44, 188, 212, 230))
        c.ellipse(40, 30, 14, 8, (18, 34, 68, 255))
        g.ellipse(40, 30, 26, 15, (86, 246, 255, 220))
        g.ellipse(40, 30, 12, 7, (18, 34, 68, 0))
    elif kind == "uw_ancient_signal":
        # Ancient alien obelisk pulsing cyan & gold
        c.poly([(24, 88), (28, 16), (40, 6), (52, 16), (56, 88)], (36, 40, 68, 255))
        c.poly([(30, 84), (33, 22), (40, 14), (47, 22), (50, 84)], (58, 66, 104, 255))
        for ry in (30, 48, 66):
            c.ellipse(40, ry, 6, 4, (86, 244, 255, 255))
            g.ellipse(40, ry, 7, 5, (86, 244, 255, 255))
        c.ellipse(40, 20, 5, 5, (255, 198, 76, 255))
        g.ellipse(40, 20, 6, 6, (255, 198, 76, 255))
    c.add_outline()
    return c.scale2x(), g.scale2x()


def main():
    pivots_path = os.path.join(OUT, "pivots.json")
    with open(pivots_path, "r", encoding="utf-8") as f:
        pivots = json.load(f)

    def save_pair(name, c, g, px, py):
        write_png(os.path.join(OUT, f"{name}.png"), c.w, c.h, c.buf)
        write_png(os.path.join(OUT, f"{name}_glow.png"), g.w, g.h, g.buf)
        pivots[name] = {"size": [c.w, c.h], "pivot": [px, py], "glow": True}

    save_pair("uw_glowfin", *paint_glowfin(), 48, 36)
    save_pair("uw_shellback", *paint_shellback(False), 64, 96)
    save_pair("uw_shellback_tuck", *paint_shellback(True), 64, 96)
    save_pair("uw_lantern_stalker_calm", *paint_lantern_stalker(False), 80, 96)
    save_pair("uw_lantern_stalker_warn", *paint_lantern_stalker(True), 80, 96)
    save_pair("uw_abyss_manta", *paint_abyss_manta(), 96, 64)

    for r in ("aqua_crystal", "deepwater_fiber", "luminescent_pearl", "pressure_shell", "ancient_alloy"):
        rc, rg = paint_resource(r)
        save_pair(f"uw_{r}", rc, rg, 56, 94)
        # Also write 64x64 Bag icon from resource
        write_png(os.path.join(OUT, f"icon_{r}.png"), rc.w, rc.h, rc.buf)

    save_pair("uw_kelp_glow", *paint_landmark("uw_kelp_glow"), 80, 176)
    save_pair("uw_dive_vortex", *paint_landmark("uw_dive_vortex"), 80, 60)
    save_pair("uw_ancient_signal", *paint_landmark("uw_ancient_signal"), 80, 176)

    with open(pivots_path, "w", encoding="utf-8") as f:
        json.dump(pivots, f, indent=2, sort_keys=True)
    print("Phase 4F HD-2D underwater assets generated cleanly.")


if __name__ == "__main__":
    main()
