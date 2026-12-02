"""Generate Phase 4G HD-2D Semi-Pixel multi-frame Guardian sprites (Vespara, Kryolith, Neravoss + Core Pedestal)."""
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
        self.w, self.h = w, h
        self.buf = bytearray(w * h * 4)

    def set_px(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            i = (y * self.w + x) * 4
            if c[3] == 255 or self.buf[i + 3] == 0:
                self.buf[i : i + 4] = bytes(c)

    def get_a(self, x, y):
        return self.buf[(y * self.w + x) * 4 + 3] if (0 <= x < self.w and 0 <= y < self.h) else 0

    def ellipse(self, cx, cy, rx, ry, col):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                if ((x - cx) / max(rx, 0.1)) ** 2 + ((y - cy) / max(ry, 0.1)) ** 2 <= 1.0:
                    self.set_px(x, y, col)

    def poly(self, pts, col):
        ys = [p[1] for p in pts]
        for y in range(max(0, int(min(ys))), min(self.h - 1, int(max(ys))) + 1):
            xs = []
            for i in range(len(pts)):
                x1, y1 = pts[i]
                x2, y2 = pts[(i + 1) % len(pts)]
                if (y1 <= y < y2) or (y2 <= y < y1):
                    xs.append(x1 + (y - y1) * (x2 - x1) / (y2 - y1))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                for x in range(max(0, int(xs[i])), min(self.w, int(xs[i + 1]) + 1)):
                    self.set_px(x, y, col)

    def add_outline(self, col=OUTLINE):
        marks = []
        for y in range(self.h):
            for x in range(self.w):
                if self.get_a(x, y) == 0:
                    if self.get_a(x - 1, y) > 120 or self.get_a(x + 1, y) > 120 or self.get_a(x, y - 1) > 120 or self.get_a(x, y + 1) > 120:
                        marks.append((x, y))
        for x, y in marks:
            self.set_px(x, y, col)

    def scale2x(self):
        out = Canvas(self.w * 2, self.h * 2)
        for y in range(self.h):
            for x in range(self.w):
                c = self.buf[(y * self.w + x) * 4 : (y * self.w + x) * 4 + 4]
                for dy in (0, 1):
                    for dx in (0, 1):
                        j = ((y * 2 + dy) * out.w + (x * 2 + dx)) * 4
                        out.buf[j : j + 4] = c
        return out


def paint_vespara(pose: str):
    c, g = Canvas(112, 96), Canvas(112, 96)
    lift = -5 if pose in ("telegraph", "attack") else (2 if pose == "idle_02" else (12 if pose == "defeated" else 0))
    glow_col = (255, 62, 138, 255) if pose in ("telegraph", "enraged", "attack") else (196, 86, 255, 255)
    # 6 chitin legs
    for sx in (-1, 1):
        for lx, ly in [(18, 60), (28, 66), (38, 72)]:
            c.poly([(56 + sx * 12, 54 + lift), (56 + sx * (lx + 16), ly + lift), (56 + sx * (lx + 24), 86), (56 + sx * (lx + 18), 86)], (48, 22, 54, 255))
    # Huge venom abdomen
    c.ellipse(56, 46 + lift, 30, 22, (64, 26, 72, 255))
    c.ellipse(56, 42 + lift, 22, 14, (108, 42, 122, 255))
    for vx, vy in [(42, 42), (56, 36), (70, 42)]:
        c.ellipse(vx, vy + lift, 6, 5, glow_col)
        g.ellipse(vx, vy + lift, 7, 6, glow_col)
    # Crowned mandible head
    c.ellipse(56, 62 + lift, 16, 12, (82, 30, 88, 255))
    for ex in (48, 56, 64):
        c.ellipse(ex, 61 + lift, 3, 2.5, (148, 255, 178, 255))
        g.ellipse(ex, 61 + lift, 3.5, 3, (148, 255, 178, 255))
    if pose == "attack":
        c.poly([(44, 70), (36, 82), (48, 76)], (160, 255, 168, 255))
        c.poly([(68, 70), (76, 82), (64, 76)], (160, 255, 168, 255))
    c.add_outline()
    return c.scale2x(), g.scale2x()


def paint_kryolith(pose: str):
    c, g = Canvas(112, 104), Canvas(112, 104)
    lift = -6 if pose == "telegraph" else (4 if pose == "attack" else (14 if pose == "defeated" else 0))
    core_col = (255, 78, 128, 255) if pose in ("telegraph", "enraged") else (96, 232, 255, 255)
    # Massive stone-crystal titan body
    c.poly([(24, 88), (20, 44 + lift), (40, 24 + lift), (72, 24 + lift), (92, 44 + lift), (88, 88)], (38, 44, 74, 255))
    c.poly([(30, 82), (28, 46 + lift), (44, 30 + lift), (68, 30 + lift), (84, 46 + lift), (82, 82)], (60, 70, 112, 255))
    # Giant shoulder crystal spires
    for pts in [
        [(24, 44 + lift), (12, 12 + lift), (38, 34 + lift)],
        [(46, 30 + lift), (56, 4 + lift), (66, 30 + lift)],
        [(74, 34 + lift), (100, 12 + lift), (88, 44 + lift)],
    ]:
        c.poly(pts, (124, 152, 255, 255))
        g.poly(pts, core_col)
    # Central titan core
    c.ellipse(56, 56 + lift, 12, 12, core_col)
    g.ellipse(56, 56 + lift, 14, 14, core_col)
    c.ellipse(56, 56 + lift, 6, 6, (230, 252, 255, 255))
    g.ellipse(56, 56 + lift, 6, 6, (230, 252, 255, 255))
    c.add_outline()
    return c.scale2x(), g.scale2x()


def paint_neravoss(pose: str):
    c, g = Canvas(128, 96), Canvas(128, 96)
    lift = -5 if pose in ("telegraph", "attack") else (3 if pose == "idle_02" else (12 if pose == "defeated" else 0))
    bio_col = (255, 72, 132, 255) if pose in ("telegraph", "enraged") else (76, 246, 255, 255)
    # Serpentine abyssal leviathan body & sweeping fins
    c.poly([(14, 52 + lift), (36, 26 + lift), (64, 20 + lift), (96, 32 + lift), (114, 48 + lift), (92, 66 + lift), (54, 62 + lift), (22, 68 + lift)], (24, 36, 74, 255))
    c.poly([(28, 48 + lift), (46, 32 + lift), (68, 28 + lift), (90, 38 + lift), (84, 54 + lift), (44, 54 + lift)], (42, 72, 124, 255))
    # Bioluminescent dorsal crest & gill core
    for bx, by in [(38, 34), (54, 28), (70, 30), (86, 38)]:
        c.ellipse(bx, by + lift, 5, 4, bio_col)
        g.ellipse(bx, by + lift, 6, 5, bio_col)
    c.ellipse(64, 44 + lift, 11, 8, (158, 122, 255, 255))
    g.ellipse(64, 44 + lift, 12, 9, bio_col)
    # Glowing eyes & abyssal jaws
    c.ellipse(98, 44 + lift, 4, 3, (255, 212, 92, 255))
    g.ellipse(98, 44 + lift, 5, 4, (255, 212, 92, 255))
    c.add_outline()
    return c.scale2x(), g.scale2x()


def paint_core_pedestal():
    c, g = Canvas(56, 64), Canvas(56, 64)
    c.ellipse(28, 52, 16, 6, (42, 48, 76, 255))
    c.poly([(18, 52), (22, 34), (34, 34), (38, 52)], (62, 72, 108, 255))
    c.ellipse(28, 24, 10, 10, (255, 198, 72, 255))
    c.ellipse(28, 24, 6, 6, (162, 255, 242, 255))
    g.ellipse(28, 24, 12, 12, (255, 206, 92, 255))
    c.add_outline()
    return c.scale2x(), g.scale2x()


def main():
    pivots_path = os.path.join(OUT, "pivots.json")
    with open(pivots_path, "r", encoding="utf-8") as f:
        pivots = json.load(f)

    def save(name, c, g, px, py):
        write_png(os.path.join(OUT, f"{name}.png"), c.w, c.h, c.buf)
        write_png(os.path.join(OUT, f"{name}_glow.png"), g.w, g.h, g.buf)
        pivots[name] = {"size": [c.w, c.h], "pivot": [px, py], "glow": True}

    for pose in ("idle_01", "idle_02", "telegraph", "attack", "enraged", "defeated"):
        save(f"guardian_vespara_{pose}", *paint_vespara(pose), 112, 172)
        save(f"guardian_kryolith_{pose}", *paint_kryolith(pose), 112, 184)
        save(f"guardian_neravoss_{pose}", *paint_neravoss(pose), 128, 160)

    save("guardian_core_pedestal", *paint_core_pedestal(), 56, 112)
    with open(pivots_path, "w", encoding="utf-8") as f:
        json.dump(pivots, f, indent=2, sort_keys=True)
    print("Phase 4G Guardian HD-2D sprites generated cleanly.")


if __name__ == "__main__":
    main()
