#!/usr/bin/env python3
"""Phase 4V asset importer / validator (V1-02, V7-07).

Checks delivered PNGs against the slots in data/definitions/asset_slots_4v.json (matched by filename) and, with
--install, copies the files that pass into their target directory (any file already there is kept in
assets/_superseded_4v/ first). Prints one line per file and a summary; exit 1 if anything fails.

    python3 tools/art/import_assets_4v.py <incoming_dir>             # validate only
    python3 tools/art/import_assets_4v.py <incoming_dir> --install   # validate, then install what passed
    python3 tools/art/import_assets_4v.py --self-test                # synthetic good / bad files, proves the checks
    python3 tools/art/import_assets_4v.py --status                   # slot status from the repository (filled / pending)

Checks: exact size for the slot layout; RGBA with transparency; no opaque background (corner / border pixels);
white fringe on edges (< 2 %); every expected frame non-empty, cells past a state's frame count empty;
no two frames of a state identical; content not touching the cell border (transparent margin); pivot
consistency (bottom of the content within 12 % of the frame height of the slot pivot, horizontal centre within
20 % of the width, in every frame of a state); glow mask present when required, same size, only where the
base is opaque; filename matches a slot (else UNKNOWN).
"""
import json
import os
import shutil
import sys
import tempfile

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SLOTS = os.path.join(ROOT, "data", "definitions", "asset_slots_4v.json")
SUPERSEDED = os.path.join(ROOT, "assets", "_superseded_4v")


def load_slots():
    data = json.load(open(SLOTS))
    by_name = {}
    for s in data["slots"]:
        by_name[os.path.basename(s["target"])] = s
    return data["slots"], by_name


def res_to_path(res):
    return os.path.join(ROOT, res.replace("res://", ""))


def cell_box(s, col, row):
    fw, fh = s["frame"]
    return (col * fw, row * fh, (col + 1) * fw, (row + 1) * fh)


def bbox_alpha(im):
    return im.getchannel("A").point(lambda a: 255 if a > 16 else 0).getbbox()


def fringe_ratio(im):
    px = im.load()
    w, h = im.size
    edge = 0
    fringe = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if any(0 <= x + dx < w and 0 <= y + dy < h and px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                edge += 1
                if a < 200 and r > 225 and g > 225 and b > 225:
                    fringe += 1
    return fringe / max(1, edge)


def validate(path, s):
    errs = []
    warns = []
    try:
        im = Image.open(path)
    except Exception as e:  # noqa: BLE001
        return ["not a readable image: %s" % e], warns
    if im.mode != "RGBA":
        im = im.convert("RGBA")
        if "transparency" not in Image.open(path).info and Image.open(path).mode in ("RGB", "L"):
            errs.append("no alpha channel")
    fw, fh = s["frame"]
    want = (fw * s["cols"], fh * s["rows"])
    if im.size != want:
        errs.append("size %dx%d, expected %dx%d" % (im.size[0], im.size[1], want[0], want[1]))
        return errs, warns
    w, h = im.size
    px = im.load()
    border = [px[x, 0] for x in range(w)] + [px[x, h - 1] for x in range(w)] + [px[0, y] for y in range(h)] + [px[w - 1, y] for y in range(h)]
    if sum(1 for p in border if p[3] > 200) / len(border) > 0.5:
        errs.append("opaque background / frame along the image border")
    fr = fringe_ratio(im)
    if fr > 0.02:
        errs.append("white fringe on %.1f%% of edge pixels (run tools/art/defringe_4u.py)" % (fr * 100))
    states = s["states"] or [{"name": "single", "frames": 1}]
    px_pivot = s["pivot"]
    for r, st in enumerate(states):
        seen = {}
        for c in range(s["cols"]):
            cell = im.crop(cell_box(s, c, r))
            bb = bbox_alpha(cell)
            if c < st["frames"]:
                if bb is None:
                    errs.append("%s frame %d is empty" % (st["name"], c + 1))
                    continue
                if bb[0] == 0 or bb[1] == 0 or bb[2] == fw or bb[3] == fh:
                    warns.append("%s frame %d touches the cell border (no transparent margin)" % (st["name"], c + 1))
                key = cell.tobytes()
                if key in seen and st["frames"] > 1:
                    errs.append("%s frame %d duplicates frame %d" % (st["name"], c + 1, seen[key] + 1))
                seen[key] = c
                foot = bb[3]
                cx = (bb[0] + bb[2]) / 2.0
                # Ground-contact pivots (characters, props) sit near the bottom; grips (weapons, tools) do not.
                grounded = s["id"].split(".")[0] not in ("weapon", "tool", "ui", "vfx")
                if grounded and abs(foot - px_pivot[1]) > 0.12 * fh:
                    errs.append("%s frame %d: content bottom y=%d, pivot y=%d (off by > 12%%)" % (st["name"], c + 1, foot, px_pivot[1]))
                if grounded and abs(cx - px_pivot[0]) > 0.20 * fw:
                    errs.append("%s frame %d: content centre x=%.0f, pivot x=%d (off by > 20%%)" % (st["name"], c + 1, cx, px_pivot[0]))
            elif bb is not None:
                errs.append("%s cell %d should be empty (state has %d frames)" % (st["name"], c + 1, st["frames"]))
    if s.get("glow"):
        gp = path[:-4] + "_glow.png"
        if not os.path.exists(gp):
            errs.append("glow mask missing (%s)" % os.path.basename(gp))
        else:
            g = Image.open(gp).convert("RGBA")
            if g.size != im.size:
                errs.append("glow mask size %dx%d differs" % g.size)
            else:
                ga = g.getchannel("A").load()
                ba = im.getchannel("A").load()
                stray = sum(1 for y in range(h) for x in range(w) if ga[x, y] > 16 and ba[x, y] == 0)
                if stray > 0.01 * w * h:
                    warns.append("glow mask has %d pixels outside the base sprite" % stray)
    return errs, warns


def run(incoming, install):
    _, by_name = load_slots()
    files = sorted(f for f in os.listdir(incoming) if f.lower().endswith(".png") and not f.endswith("_glow.png"))
    ok_files = []
    bad = 0
    for f in files:
        p = os.path.join(incoming, f)
        s = by_name.get(f)
        if s is None:
            print("UNKNOWN  %s  (no slot has this filename; see docs/IMAGE-PRODUCTION-4V.md)" % f)
            bad += 1
            continue
        errs, warns = validate(p, s)
        if errs:
            bad += 1
            shown = errs[:6] + (["... %d more" % (len(errs) - 6)] if len(errs) > 6 else [])
            print("FAIL     %s  [%s]  %s" % (f, s["id"], "; ".join(shown)))
        else:
            ok_files.append((p, s))
            print("PASS     %s  [%s]%s" % (f, s["id"], ("  warnings: " + "; ".join(warns)) if warns else ""))
    if install:
        for p, s in ok_files:
            dst = res_to_path(s["target"])
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            for src_path, dst_path in [(p, dst), (p[:-4] + "_glow.png", dst[:-4] + "_glow.png")]:
                if not os.path.exists(src_path):
                    continue
                if os.path.exists(dst_path):
                    os.makedirs(SUPERSEDED, exist_ok=True)
                    shutil.copy2(dst_path, os.path.join(SUPERSEDED, os.path.basename(dst_path)))
                shutil.copy2(src_path, dst_path)
            print("INSTALL  %s -> %s" % (os.path.basename(p), s["target"]))
        if ok_files:
            print("next: godot --headless --path . --editor --import ; python3 tools/art/asset_audit_4u.py ; capture the scene")
    print("summary: %d files, %d passed, %d failed%s" % (len(files), len(ok_files), bad, ", installed" if install and ok_files else ""))
    return 1 if bad else 0


def status():
    slots, _ = load_slots()
    filled = [s for s in slots if os.path.exists(res_to_path(s["target"]))]
    by_batch = {}
    for s in slots:
        b = by_batch.setdefault(s["batch"], [0, 0])
        b[1] += 1
        if s in filled:
            b[0] += 1
    for b in sorted(by_batch):
        print("batch %s: %d / %d filled" % (b, by_batch[b][0], by_batch[b][1]))
    print("total: %d / %d slots filled, %d PENDING ART" % (len(filled), len(slots), len(slots) - len(filled)))
    return 0


def self_test():
    slots, _ = load_slots()
    sheet = next(s for s in slots if s["id"] == "companion.lumen")
    single = next(s for s in slots if s["id"] == "weapon.pulse_rifle")
    tmp = tempfile.mkdtemp()
    fw, fh = sheet["frame"]

    def draw_sheet(path, mutate=None):
        im = Image.new("RGBA", (fw * sheet["cols"], fh * sheet["rows"]), (0, 0, 0, 0))
        glow = Image.new("RGBA", im.size, (0, 0, 0, 0))
        for r, st in enumerate(sheet["states"]):
            for c in range(st["frames"]):
                x0, y0 = c * fw, r * fh
                px0, py0 = sheet["pivot"]
                for y in range(py0 - 30 + (c % 2), py0):
                    for x in range(px0 - 14, px0 + 14):
                        im.putpixel((x0 + x, y0 + y), (40 + 20 * c, 200, 180, 255))
                glow.putpixel((x0 + px0, y0 + py0 - 10), (90, 255, 230, 255))
        if mutate:
            im = mutate(im)
        im.save(path)
        glow.save(path[:-4] + "_glow.png")

    cases = []
    good = os.path.join(tmp, "good")
    os.makedirs(good)
    draw_sheet(os.path.join(good, "lumen_sheet.png"))
    cases.append(("good sheet passes", good, 0))
    bad_size = os.path.join(tmp, "bad_size")
    os.makedirs(bad_size)
    draw_sheet(os.path.join(bad_size, "lumen_sheet.png"), lambda im: im.crop((0, 0, im.size[0] - 4, im.size[1])))
    cases.append(("wrong size fails", bad_size, 1))
    bad_bg = os.path.join(tmp, "bad_bg")
    os.makedirs(bad_bg)

    def fill_bg(im):
        bg = Image.new("RGBA", im.size, (255, 255, 255, 255))
        bg.alpha_composite(im)
        return bg
    draw_sheet(os.path.join(bad_bg, "lumen_sheet.png"), fill_bg)
    cases.append(("baked white background fails", bad_bg, 1))
    bad_empty = os.path.join(tmp, "bad_empty")
    os.makedirs(bad_empty)

    def clear_frame(im):
        im.paste((0, 0, 0, 0), (fw, 0, 2 * fw, fh))
        return im
    draw_sheet(os.path.join(bad_empty, "lumen_sheet.png"), clear_frame)
    cases.append(("empty frame fails", bad_empty, 1))
    bad_pivot = os.path.join(tmp, "bad_pivot")
    os.makedirs(bad_pivot)

    def shift(im):
        out = Image.new("RGBA", im.size, (0, 0, 0, 0))
        out.paste(im, (0, -40))
        return out
    draw_sheet(os.path.join(bad_pivot, "lumen_sheet.png"), shift)
    cases.append(("pivot off fails", bad_pivot, 1))
    no_glow = os.path.join(tmp, "no_glow")
    os.makedirs(no_glow)
    draw_sheet(os.path.join(no_glow, "lumen_sheet.png"))
    os.remove(os.path.join(no_glow, "lumen_sheet_glow.png"))
    cases.append(("missing glow mask fails", no_glow, 1))
    unk = os.path.join(tmp, "unknown")
    os.makedirs(unk)
    Image.new("RGBA", (16, 16), (0, 0, 0, 0)).save(os.path.join(unk, "random_name.png"))
    cases.append(("unknown filename fails", unk, 1))
    one = os.path.join(tmp, "single")
    os.makedirs(one)
    w, h = single["frame"]
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y in range(12, 24):
        for x in range(8, 70):
            im.putpixel((x, y), (95, 90, 100, 255))
    im.save(os.path.join(one, "pulse_rifle.png"))
    im.save(os.path.join(one, "pulse_rifle_glow.png"))
    cases.append(("good single weapon passes", one, 0))
    failures = 0
    for name, d, want in cases:
        got = run(d, False)
        ok = got == want
        failures += 0 if ok else 1
        print("SELFTEST %s %s" % ("ok  " if ok else "FAIL", name))
    shutil.rmtree(tmp)
    print("self-test: %d / %d" % (len(cases) - failures, len(cases)))
    return 1 if failures else 0


if __name__ == "__main__":
    if "--self-test" in sys.argv:
        sys.exit(self_test())
    if "--status" in sys.argv:
        sys.exit(status())
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(2)
    sys.exit(run(sys.argv[1], "--install" in sys.argv))
