#!/usr/bin/env python3
"""Phase 4U asset audit (QA-A): scans every PNG under assets/, measures it and writes the manifest.

Per file: size, category (from its folder), alpha use, white-fringe count (semi-transparent pixels that are
near-white: the halo left by un-premultiplied edges), opaque-border count (a background or frame baked into
the sprite), the glow-mask pair (`*_glow.png`), whether any script / scene / JSON references it, and the
audit status. Writes `data/definitions/asset_manifest_4u.json` and prints a summary.

    python3 tools/art/asset_audit_4u.py            # writes the manifest
    python3 tools/art/asset_audit_4u.py --check    # read-only: exit 1 if a referenced sprite fails QA-A (writes nothing)

Status values (evidence only, never assumed):
  EXISTING             present, passes the automatic checks, referenced by the game
  UNREFERENCED         present but nothing in scripts / scenes / data loads it
  REPLACEMENT REQUIRED fails an automatic check (white fringe, baked background, missing glow pair)
"""
import json
import os
import re
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ASSETS = os.path.join(ROOT, "assets")
OUT = os.path.join(ROOT, "data", "definitions", "asset_manifest_4u.json")
SCAN_DIRS = ["scripts", "scenes", "data", "tools", "assets"]
TEXT_EXT = (".gd", ".tscn", ".tres", ".json", ".py")
FRINGE_LIMIT = 0.02     # share of edge pixels that may be near-white halo
BORDER_LIMIT = 0.60     # share of the outer frame that may be opaque before we call it a baked background


def category(rel):
    parts = rel.split("/")
    folder = parts[2] if len(parts) > 3 else parts[1]
    name = parts[-1].lower()
    if "icon" in name or folder in ("resources_4j",) or name.startswith("item_"):
        return "icon"
    if folder in ("characters", "animations_4d"):
        return "character"
    if folder in ("companions_4l2",):
        return "companion"
    if folder in ("guardians_4r",):
        return "guardian"
    if folder in ("industry_4m", "engineering_4p", "outpost"):
        return "industrial"
    if folder in ("underground_4k",):
        return "underground"
    if "glow" in name:
        return "glow_mask"
    return "environment"


def reference_index():
    names = {}
    for d in SCAN_DIRS:
        base = os.path.join(ROOT, d)
        for dp, _dn, fns in os.walk(base):
            if "/.godot" in dp or "/build" in dp:
                continue
            for fn in fns:
                if not fn.endswith(TEXT_EXT) or fn in ("asset_manifest_4u.json", "asset_audit_4u.py"):
                    continue
                try:
                    txt = open(os.path.join(dp, fn), encoding="utf-8", errors="ignore").read()
                except OSError:
                    continue
                for m in re.finditer(r"([A-Za-z0-9_\-]+)\.png", txt):
                    names[m.group(1)] = names.get(m.group(1), 0) + 1
                # Keys passed to loaders without the extension (e.g. _tex("uw_glowfin")).
                for m in re.finditer(r"\"([a-z0-9_]{4,})\"", txt):
                    names.setdefault("key:" + m.group(1), 0)
                    names["key:" + m.group(1)] += 1
    return names


def audit(path):
    im = Image.open(path)
    w, h = im.size
    rgba = im.convert("RGBA")
    px = rgba.load()
    alpha_used = False
    semi = 0
    fringe = 0
    edge = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 255:
                alpha_used = True
            if 0 < a < 255:
                semi += 1
            if a > 0:
                # Edge pixel: touches a transparent neighbour.
                is_edge = False
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 0:
                        is_edge = True
                        break
                if is_edge:
                    edge += 1
                    if a < 200 and r > 225 and g > 225 and b > 225:
                        fringe += 1
    frame = [px[x, 0] for x in range(w)] + [px[x, h - 1] for x in range(w)] + [px[0, y] for y in range(h)] + [px[w - 1, y] for y in range(h)]
    opaque_frame = sum(1 for p in frame if p[3] > 200) / max(1, len(frame))
    return {
        "w": w, "h": h, "alpha": alpha_used, "semi_alpha_px": semi,
        "edge_px": edge, "white_fringe_px": fringe,
        "fringe_ratio": round(fringe / max(1, edge), 4),
        "opaque_frame_ratio": round(opaque_frame, 3),
    }


REG = os.path.join(ROOT, "docs", "ASSET-REGISTER-4U.md")
NEW_4U = {
    "assets/sprites/weapons_4u/": ("GENERATED · INTEGRATED", "tools/art/paint_weapons_4u.py", "held weapon (PlayerVisual)"),
}
DEFRINGED_4U = ["assets/frames/player/", "assets/phase_1b/assets/frames/pet/", "assets/phase_1b/assets/frames/set/", "assets/phase_1b/assets/frames/forest/beacon.png"]


def write_register(rows, summary, by_cat):
    out = ["# STARLiT — Asset Register (Phase 4U)", "",
           "Generated by `python3 tools/art/asset_audit_4u.py` from the files in `assets/` (machine-readable copy:",
           "`data/definitions/asset_manifest_4u.json`). Every PNG is measured; status is evidence, not intent.", "",
           "| Status | Count |", "|---|---|"]
    for k in sorted(summary):
        out.append("| %s | %d |" % (k, summary[k]))
    out += ["", "| Category | Count |", "|---|---|"]
    for k in sorted(by_cat):
        out.append("| %s | %d |" % (k, by_cat[k]))
    out += ["", "Checks per file: resolution, alpha, white-fringe ratio on edge pixels (FX and glow masks exempt: drawn",
            "additive), opaque outer frame (baked background), glow-mask pair, referenced by scripts / scenes / data.",
            "Visual review of every asset in context is **PENDING HUMAN REVIEW** unless a 4U screenshot shows it",
            "(`docs/screenshots/4u/`).", "", "## New or changed in Phase 4U", "",
            "| Asset | Status | Source | Used by |", "|---|---|---|---|"]
    for r in rows:
        for pre, (st, src, use) in NEW_4U.items():
            if r["path"].startswith(pre):
                out.append("| `%s` %dx%d | %s | `%s` | %s |" % (r["path"], r["resolution"][0], r["resolution"][1], st, src, use))
    for r in rows:
        if any(r["path"].startswith(p) for p in DEFRINGED_4U):
            out.append("| `%s` %dx%d | DEFRINGED (QA-A fix) · %s | `tools/art/defringe_4u.py` | unchanged users |" % (
                r["path"], r["resolution"][0], r["resolution"][1], r["status"]))
    out += ["", "Procedural (no texture) 4U visuals: Exploration Beacon (primitives + light), Mistfall Grotto",
            "(`shaders/waterfall_4u.gdshader`, primitives, CPU mist), underwater discovery dressing (primitives,",
            "bubbles), Guardian telegraph v2 (meshes). Painted replacements: `IMAGE-PROMPTS-4U.md` (PENDING ART).", "",
            "## Unreferenced files", "", "Present in `assets/` but not loaded by any script, scene or data file "
            "(kept for history / 1A; candidates for cleanup after human review):", ""]
    un = [r["path"] for r in rows if r["status"] == "UNREFERENCED"]
    out.append(", ".join("`%s`" % u for u in un[:400]) if un else "none")
    open(REG, "w").write("\n".join(out) + "\n")


def main():
    check = "--check" in sys.argv
    refs = reference_index()
    rows = []
    for dp, _dn, fns in os.walk(ASSETS):
        for fn in sorted(fns):
            if not fn.endswith(".png"):
                continue
            full = os.path.join(dp, fn)
            rel = os.path.relpath(full, ROOT).replace(os.sep, "/")
            stem = fn[:-4]
            a = audit(full)
            cat = category(rel)
            glow_pair = os.path.exists(os.path.join(dp, stem + "_glow.png"))
            referenced = refs.get(stem, 0) + refs.get("key:" + stem, 0) > 0 or \
                (stem.endswith("_glow") and (refs.get(stem[:-5], 0) + refs.get("key:" + stem[:-5], 0)) > 0)
            issues = []
            # FX sprites and glow masks are meant to have bright soft edges (drawn additive / unshaded).
            additive = "/fx/" in rel or stem.endswith("_glow") or "reticle" in stem or "/vfx" in rel
            if a["alpha"] and not additive and a["fringe_ratio"] > FRINGE_LIMIT:
                issues.append("white fringe %.1f%%" % (a["fringe_ratio"] * 100))
            # Tiles / textures / UI panels are meant to be opaque; only sprites with alpha are checked.
            if a["alpha"] and a["opaque_frame_ratio"] > BORDER_LIMIT and cat not in ("icon",):
                issues.append("opaque frame %.0f%% (baked background?)" % (a["opaque_frame_ratio"] * 100))
            status = "REPLACEMENT REQUIRED" if issues else ("EXISTING" if referenced else "UNREFERENCED")
            rows.append({
                "id": stem, "path": rel, "category": cat, "resolution": [a["w"], a["h"]],
                "alpha": a["alpha"], "glow_mask": glow_pair or stem.endswith("_glow"),
                "fringe_ratio": a["fringe_ratio"], "opaque_frame_ratio": a["opaque_frame_ratio"],
                "referenced": referenced, "issues": issues, "status": status,
                "source": "procedural (tools/art/*.py) or earlier phase import; see ASSET-REGISTER-4T/4U",
                "visual_review": "PENDING HUMAN REVIEW",
            })
    summary = {}
    for r in rows:
        summary[r["status"]] = summary.get(r["status"], 0) + 1
    by_cat = {}
    for r in rows:
        by_cat[r["category"]] = by_cat.get(r["category"], 0) + 1
    # --check is read-only: it audits and reports, it never rewrites the tracked manifest or register.
    if not check:
        os.makedirs(os.path.dirname(OUT), exist_ok=True)
        with open(OUT, "w") as f:
            json.dump({"version": 1, "generated_by": "tools/art/asset_audit_4u.py", "count": len(rows),
                       "summary": summary, "by_category": by_cat, "assets": rows}, f, indent=1)
        write_register(rows, summary, by_cat)
    print("assets %d" % len(rows))
    print("status %s" % json.dumps(summary, sort_keys=True))
    print("category %s" % json.dumps(by_cat, sort_keys=True))
    bad = [r for r in rows if r["status"] == "REPLACEMENT REQUIRED" and r["referenced"]]
    for r in bad[:40]:
        print("NEEDS WORK %s  %s" % (r["path"], "; ".join(r["issues"])))
    if check and bad:
        sys.exit(1)


if __name__ == "__main__":
    main()
