"""Generate Phase 4E Living Ecosystem HD-2D Semi-Pixel PNG sprites (pure stdlib)."""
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


def paint_pollen_pod(opened: bool):
    c = Canvas(64, 64)
    g = Canvas(64, 64)
    # Root base & curled stem
    c.ellipse(32, 54, 14, 5, (28, 52, 62, 255))
    c.ellipse(32, 53, 10, 3, (44, 86, 92, 255))
    c.poly([(29, 54), (35, 54), (34, 34), (30, 34)], (34, 78, 84, 255))
    c.poly([(30, 54), (32, 54), (32, 34), (30, 34)], (54, 118, 120, 255))
    # Side leaves
    c.poly([(30, 48), (16, 44), (18, 52), (30, 52)], (30, 76, 86, 255))
    c.poly([(34, 48), (48, 44), (46, 52), (34, 52)], (30, 76, 86, 255))
    if not opened:
        # Tightly closed dark-teal bud
        c.ellipse(32, 30, 9, 13, (34, 64, 88, 255))
        c.ellipse(30, 28, 5, 9, (54, 96, 124, 255))
        c.poly([(25, 36), (32, 20), (39, 36)], (44, 84, 110, 255))
        c.ellipse(32, 24, 2, 3, (96, 170, 178, 255))
    else:
        # Wide splayed petals + glowing golden-mint pollen core
        c.poly([(32, 36), (11, 22), (16, 36), (28, 40)], (46, 110, 124, 255))
        c.poly([(32, 36), (53, 22), (48, 36), (36, 40)], (46, 110, 124, 255))
        c.poly([(32, 34), (18, 15), (26, 24), (32, 36)], (62, 148, 152, 255))
        c.poly([(32, 34), (46, 15), (38, 24), (32, 36)], (62, 148, 152, 255))
        # Radiant pollen crown
        c.ellipse(32, 26, 9, 8, (255, 198, 72, 255))
        c.ellipse(32, 25, 6, 5, (255, 242, 148, 255))
        c.ellipse(32, 24, 3, 3, (172, 255, 232, 255))
        g.ellipse(32, 26, 10, 9, (255, 210, 96, 255))
        g.ellipse(32, 24, 5, 4, (175, 255, 235, 255))
        for px, py in [(22, 18), (42, 17), (27, 13), (37, 14), (18, 27), (46, 27)]:
            c.ellipse(px, py, 2, 2, (165, 255, 228, 255))
            g.ellipse(px, py, 2, 2, (165, 255, 228, 255))
    c.add_outline()
    return c.scale2x(), g.scale2x()


def paint_moth():
    c = Canvas(48, 40)
    g = Canvas(48, 40)
    # Upper & lower glowing wings
    c.poly([(24, 18), (6, 8), (5, 20), (18, 24)], (54, 172, 186, 255))
    c.poly([(24, 18), (42, 8), (43, 20), (30, 24)], (54, 172, 186, 255))
    c.poly([(22, 20), (10, 12), (10, 19), (20, 22)], (146, 255, 232, 255))
    c.poly([(26, 20), (38, 12), (38, 19), (28, 22)], (146, 255, 232, 255))
    c.poly([(24, 22), (12, 24), (15, 32), (23, 28)], (44, 136, 158, 255))
    c.poly([(24, 22), (36, 24), (33, 32), (25, 28)], (44, 136, 158, 255))
    # Wing glow spots
    for wx, wy in [(12, 15), (36, 15), (17, 27), (31, 27)]:
        c.ellipse(wx, wy, 2.5, 2.5, (255, 224, 122, 255))
        g.ellipse(wx, wy, 3.0, 3.0, (170, 255, 235, 255))
    # Amber thorax & antennae
    c.ellipse(24, 21, 3.5, 7.0, (238, 168, 72, 255))
    c.ellipse(24, 18, 2.5, 3.0, (255, 220, 138, 255))
    g.ellipse(24, 20, 3.0, 5.0, (255, 205, 110, 255))
    c.add_outline()
    return c.scale2x(), g.scale2x()


def paint_crystal_guardian(warn: bool):
    c = Canvas(80, 72)
    g = Canvas(80, 72)
    body_dark = (34, 30, 62, 255)
    body_mid = (58, 52, 98, 255)
    crystal_main = (255, 68, 132, 255) if warn else (112, 148, 255, 255)
    crystal_hi = (255, 198, 218, 255) if warn else (172, 246, 255, 255)
    lift = -5 if warn else 0

    # Four armored crystalline legs
    for lx, rx in [(24, 18), (34, 30), (48, 52), (58, 63)]:
        c.poly([(lx, 44 + lift), (lx + 5, 44 + lift), (rx + 3, 64), (rx - 2, 64)], body_dark)
        c.poly([(lx + 1, 44 + lift), (lx + 4, 44 + lift), (rx + 1, 62), (rx, 62)], body_mid)

    # Angular armored carapace torso
    c.poly([(18, 42 + lift), (28, 30 + lift), (54, 30 + lift), (64, 42 + lift), (56, 50 + lift), (24, 50 + lift)], body_dark)
    c.poly([(23, 40 + lift), (31, 33 + lift), (51, 33 + lift), (59, 40 + lift), (52, 46 + lift), (28, 46 + lift)], body_mid)

    # Towering dorsal crystal cluster (signature silhouette)
    spines = [
        [(28, 34 + lift), (22, 14 + lift), (34, 30 + lift)],
        [(36, 32 + lift), (40, 8 + lift), (46, 32 + lift)],
        [(46, 34 + lift), (58, 14 + lift), (54, 36 + lift)],
    ]
    for sp in spines:
        c.poly(sp, crystal_main)
        g.poly(sp, crystal_main)
        hi = [(sp[0][0] + 2, sp[0][1]), sp[1], ((sp[0][0] + sp[2][0]) // 2, sp[2][1])]
        c.poly(hi, crystal_hi)
        g.poly(hi, crystal_hi)

    # Glowing face/visor eyes on the left/front
    c.ellipse(24, 41 + lift, 5, 3, (22, 18, 40, 255))
    eye_col = (255, 76, 92, 255) if warn else (96, 252, 236, 255)
    c.ellipse(22, 41 + lift, 2, 1.8, eye_col)
    c.ellipse(26, 41 + lift, 1.8, 1.6, eye_col)
    g.ellipse(24, 41 + lift, 4.5, 2.5, eye_col)

    c.add_outline()
    return c.scale2x(), g.scale2x()


def paint_pollen_icon():
    c = Canvas(32, 32)
    c.ellipse(16, 17, 10, 9, (44, 120, 126, 255))
    c.ellipse(16, 15, 8, 7, (255, 198, 72, 255))
    c.ellipse(16, 14, 5, 4, (255, 244, 160, 255))
    c.ellipse(16, 13, 2.5, 2.5, (172, 255, 232, 255))
    for px, py in [(8, 10), (24, 9), (12, 6), (21, 7)]:
        c.ellipse(px, py, 1.8, 1.8, (165, 255, 232, 255))
    c.add_outline()
    return c.scale2x()


def main():
    pivots_path = os.path.join(OUT, "pivots.json")
    with open(pivots_path, "r", encoding="utf-8") as f:
        pivots = json.load(f)

    closed_c, _ = paint_pollen_pod(False)
    write_png(os.path.join(OUT, "pollen_pod_closed.png"), closed_c.w, closed_c.h, closed_c.buf)
    pivots["pollen_pod_closed"] = {"size": [closed_c.w, closed_c.h], "pivot": [64, 112], "glow": False}

    open_c, open_g = paint_pollen_pod(True)
    write_png(os.path.join(OUT, "pollen_pod_open.png"), open_c.w, open_c.h, open_c.buf)
    write_png(os.path.join(OUT, "pollen_pod_open_glow.png"), open_g.w, open_g.h, open_g.buf)
    pivots["pollen_pod_open"] = {"size": [open_c.w, open_c.h], "pivot": [64, 112], "glow": True}

    moth_c, moth_g = paint_moth()
    write_png(os.path.join(OUT, "wetland_moth.png"), moth_c.w, moth_c.h, moth_c.buf)
    write_png(os.path.join(OUT, "wetland_moth_glow.png"), moth_g.w, moth_g.h, moth_g.buf)
    pivots["wetland_moth"] = {"size": [moth_c.w, moth_c.h], "pivot": [48, 44], "glow": True}

    g_calm, g_calm_glow = paint_crystal_guardian(False)
    write_png(os.path.join(OUT, "crystal_guardian_calm.png"), g_calm.w, g_calm.h, g_calm.buf)
    write_png(os.path.join(OUT, "crystal_guardian_calm_glow.png"), g_calm_glow.w, g_calm_glow.h, g_calm_glow.buf)
    pivots["crystal_guardian_calm"] = {"size": [g_calm.w, g_calm.h], "pivot": [80, 128], "glow": True}

    g_warn, g_warn_glow = paint_crystal_guardian(True)
    write_png(os.path.join(OUT, "crystal_guardian_warn.png"), g_warn.w, g_warn.h, g_warn.buf)
    write_png(os.path.join(OUT, "crystal_guardian_warn_glow.png"), g_warn_glow.w, g_warn_glow.h, g_warn_glow.buf)
    pivots["crystal_guardian_warn"] = {"size": [g_warn.w, g_warn.h], "pivot": [80, 128], "glow": True}

    icon = paint_pollen_icon()
    write_png(os.path.join(OUT, "icon_wetland_pollen.png"), icon.w, icon.h, icon.buf)

    with open(pivots_path, "w", encoding="utf-8") as f:
        json.dump(pivots, f, indent=2, sort_keys=True)
    print("Phase 4E HD-2D assets generated cleanly.")


if __name__ == "__main__":
    main()
