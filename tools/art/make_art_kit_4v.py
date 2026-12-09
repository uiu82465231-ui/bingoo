#!/usr/bin/env python3
"""Phase 4V art production kit (task V2-01): exports every asset slot as a hand-off kit for an external image
generator (e.g. ChatGPT image generation). Nothing is invented: ids, filenames, sizes, frame layouts, pivots and scales
come from data/definitions/asset_slots_4v.json; facing, reference, fallback text and the base prompt come from
docs/IMAGE-PRODUCTION-4V.md (both written by tools/art/make_asset_slots_4v.py). Importer rules are restated from
tools/art/import_assets_4v.py. The runtime-consumer table below was checked by grep against scripts/ (see
KIT_NOTES); update it when new callers of AssetLibrary4V are added.

    python3 tools/art/make_art_kit_4v.py [out_dir=docs/art-kit-4v]

Writes <out_dir>/STARLIT-4V-ART-PRODUCTION-KIT/ and <out_dir>/STARLIT-4V-ART-PRODUCTION-KIT.zip (reproducible).
"""
import csv
import hashlib
import io
import json
import os
import re
import subprocess
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SLOTS = os.path.join(ROOT, "data", "definitions", "asset_slots_4v.json")
IMG_MD = os.path.join(ROOT, "docs", "IMAGE-PRODUCTION-4V.md")
KIT = "STARLIT-4V-ART-PRODUCTION-KIT"

BATCH_TITLES = {
    "A": "Player and Lumen sheets",
    "B": "Weapons and held tools",
    "C": "Wildlife sheets and evolution forms",
    "D": "Planet Guardians (3 x 6 poses)",
    "E": "Forest and wetlands props",
    "F": "Crystal Highlands props and cave kits",
    "G": "Aquatic reef pieces",
    "H": "Ship rooms and industrial machines",
    "I": "UI icons and VFX",
}

# Slots where the game reads the delivered file today (checked against scripts/: PlayerVisual, PetController,
# GuardianBoss, CompanionController.form_texture). Everything else validates and installs but nothing displays it yet.
def consumer(slot_id):
    if slot_id == "player.explorer":
        return "WIRED", "PlayerVisual._load_anim4d (sheet rows by state name)"
    if slot_id == "companion.lumen":
        return "WIRED", "PetController._load_anim4d (sheet rows by state name)"
    if slot_id.startswith("weapon."):
        return "WIRED", "PlayerVisual.set_weapon (texture + glow + 0.006 m/px)"
    if slot_id.startswith("tool."):
        return "WIRED (needs player.explorer sheet)", "PlayerVisual.set_tool: shown only while the delivered explorer sheet is in use, in mine / cut / harvest poses, for the best owned tool of that family"
    if slot_id.startswith("evolution."):
        return "WIRED", "CompanionController.form_texture (slot first, then the 4L-II sprite)"
    if slot_id.startswith("guardian."):
        return "WIRED (all 6 poses of that Guardian)", "GuardianBoss._load_sprites: used only when all 6 poses of the Guardian exist, else the night pack stays"
    return "NOT WIRED", "no code reads this slot yet: it validates and installs, but nothing in the game displays it until an integration task is done"


def glow_used(slot_id):
    return slot_id.startswith(("weapon.", "guardian."))


SUBJECTS = {
    "ship.room": ["workshop", "cargo", "clone bay", "cockpit"],
    "industry.machine": ["processor", "furnace", "reactor", "battery", "conveyor", "inserter"],
    "ui.icon": ["health", "food", "water", "energy", "oxygen", "companion", "objective", "beacon"],
    "vfx.": ["ore sparks", "wood chips", "plant bits", "bubbles"],
    "env.cave": ["L-1 crystal", "L-2 roots", "L-3 lake mist flora", "L-4 thermal vents", "L-5 ancient machinery"],
    "env.aquatic.reef": ["alien coral-like formation", "rock arch", "sunken machinery", "ruin column"],
}


SUBJECT_PROMPTS = [
    ("ship.room", "ship cutaway room tile (%s): weathered hull, panels, pipes, warm amber light"),
    ("industry.machine", "factory machine sprite (%s) with a status light"),
    ("ui.icon", "HUD icon (%s), 1-px navy outline, readable at 32-48 px"),
    ("vfx.", "static VFX particle burst (%s), one single frame, not a sheet"),
    ("env.cave", "cave decor for layer %s: one compact cluster of that layer's props inside a single cell"),
    ("env.aquatic.reef", "alien underwater piece (%s)"),
]


def inferred_subject(slot_id):
    """The manifest lists the subjects of a group in one text; the index inside the group is not encoded. Mapping by
    listed order is an inference and is labelled as such in every output."""
    m = re.search(r"(\d+)$", slot_id) or re.search(r"l(\d)_kit$", slot_id)
    if slot_id.startswith("env.cave"):
        m = re.search(r"l(\d)_kit$", slot_id)
    for prefix, names in SUBJECTS.items():
        if slot_id.startswith(prefix) and m:
            i = int(m.group(1)) - 1
            if 0 <= i < len(names):
                return names[i]
    return ""


def zone_palette(slot_id):
    p = slot_id
    if p.startswith("guardian.vespara"):
        return "danger #B83BF0 #E84393 #4A1859 (magenta / crimson / violet) on dark chitin; outline #0C1021"
    if p.startswith("guardian.kryolith"):
        return "violet + cyan crystal: danger #B83BF0, bioluminescence #37D6F5, stone #4B3A33 #5F5A64; outline #0C1021"
    if p.startswith("guardian.neravoss"):
        return "teal to deep blue: bioluminescence #5CF2D6 #37D6F5, environment #141B2D #1D2742; outline #0C1021"
    if p.startswith("env.forest"):
        return "moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021"
    if p.startswith("env.wetland"):
        return "jade water #2F6B55 + mint #5CF2D6 #9CFFE8 on #141B2D; outline #0C1021"
    if p.startswith("env.crystal"):
        return "violet #B83BF0 + cyan #37D6F5 on stone #4B3A33 #5F5A64; outline #0C1021"
    if p.startswith("env.cave"):
        return "layer colours (Art Bible 6): L-1 cyan, L-2 organic, L-3 teal mist, L-4 volcanic, L-5 violet tech; base #141B2D #1D2742; outline #0C1021"
    if p.startswith("env.aquatic"):
        return "teal to deep blue: #5CF2D6 #37D6F5 on #141B2D #1D2742; outline #0C1021"
    if p.startswith("ship."):
        return "amber #FF9B3D #FFD07B #D96828 light on navy #141B2D #1D2742 hull; outline #0C1021"
    if p.startswith("industry."):
        return "stone #4B3A33 #5F5A64 machinery + warm safety amber #FF9B3D status light; outline #0C1021"
    if p.startswith(("ui.", "vfx.")):
        return "outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3)"
    if p.startswith(("weapon.", "tool.")):
        return "tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021"
    return "global palette (MASTER-ART-SPEC section 2); outline #0C1021"


def parse_doc():
    """slot id -> {field: value, 'prompt': text} from docs/IMAGE-PRODUCTION-4V.md."""
    out = {}
    cur = None
    for line in open(IMG_MD, encoding="utf-8").read().split("\n"):
        if line.startswith("### `"):
            cur = {}
            continue
        if cur is None:
            continue
        m = re.match(r"^\| ([^|]+?) \| (.*) \|$", line)
        if m and m.group(1) not in ("Field", "---"):
            cur[m.group(1)] = m.group(2)
            if m.group(1) == "Slot id":
                sid = re.match(r"`([^`]+)`", m.group(2)).group(1)
                out[sid] = cur
        elif line.startswith("Prompt: `"):
            cur["prompt"] = line[len("Prompt: `"):-1]
    return out


def frame_order(s):
    if s["kind"] != "sheet":
        return "single image (1 frame)"
    fw, fh = s["frame"]
    parts = []
    for r, st in enumerate(s["states"]):
        n = st["frames"]
        empty = "" if n == s["cols"] else "; columns %d-%d EMPTY (fully transparent)" % (n + 1, s["cols"])
        parts.append("row %d (y %d-%d) %s: frames 1-%d in columns 1-%d, left to right%s" % (r + 1, r * fh, (r + 1) * fh - 1, st["name"], n, n, empty))
    return " | ".join(parts)


def pivot_rule(s):
    fw, fh = s["frame"]
    px, py = s["pivot"]
    grounded = s["id"].split(".")[0] not in ("weapon", "tool", "ui", "vfx")
    if grounded:
        lo, hi = max(0, py - 0.12 * fh), min(fh, py + 0.12 * fh)
        cl, ch = px - 0.20 * fw, px + 0.20 * fw
        return ("importer checks every frame: lowest opaque pixel y in %.0f-%.0f (pivot y %d +-12%% of %d), horizontal centre of the opaque pixels x in %.0f-%.0f (pivot x %d +-20%% of %d)"
                % (lo, hi, py, fh, cl, ch, px, fw))
    return "pivot is the intended grip / anchor point (x %d, y %d) inside the cell; the importer does not check it for this class" % (px, py)


def world_scale(s):
    px = s.get("pixel_size")
    fw, fh = s["frame"]
    if px is None:
        return "UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet)", ""
    return "%s m per source pixel" % px, "frame = %.2f m x %.2f m in the world" % (fw * px, fh * px)


def status(s):
    p = os.path.join(ROOT, s["target"].replace("res://", ""))
    return "IMPORTED (file present; verify in game)" if os.path.exists(p) else "PENDING ART"


def build():
    manifest = json.load(open(SLOTS, encoding="utf-8"))
    slots = manifest["slots"]
    style = manifest["style"]
    doc = parse_doc()
    assert len(slots) == 131, len(slots)
    assert all(s["id"] in doc and "prompt" in doc[s["id"]] for s in slots), "slot missing from IMAGE-PRODUCTION-4V.md"
    try:
        sha = subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, text=True).strip()
    except Exception:  # noqa: BLE001
        sha = "unknown"
    msha = hashlib.sha256(open(SLOTS, "rb").read()).hexdigest()[:16]

    rows = []
    for s in slots:
        d = doc[s["id"]]
        fw, fh = s["frame"]
        total_w, total_h = fw * s["cols"], fh * s["rows"]
        frames = sum(st["frames"] for st in s["states"]) if s["states"] else 1
        base = os.path.basename(s["target"])
        gl = base[:-4] + "_glow.png"
        tdir = s["target"].replace("res://", "").rsplit("/", 1)[0]
        ws, wm = world_scale(s)
        cons, cons_detail = consumer(s["id"])
        subj = inferred_subject(s["id"])
        anim = ", ".join("%s(%d)" % (st["name"], st["frames"]) for st in s["states"]) if s["states"] else (
            s["id"].split(".")[-1] if s["id"].startswith("guardian.") else "static (no animation)")
        fb = s["fallback"] or "none (current in-game decor stays until delivery)"
        prompt = d["prompt"]
        if subj:
            # The manifest text lists every subject of a group (and, for vfx / cave kits, a layout that contradicts the
            # slot size). Paste-ready prompt: only this slot's subject (assumed from the listed order), single cell.
            tmpl = next(t for pre, t in SUBJECT_PROMPTS if s["id"].startswith(pre))
            prompt = "%s: %s, %dx%d px" % (s["id"], tmpl % subj, total_w, total_h)
        full_prompt = prompt + ". Style: " + style
        accept = ("exact size %dx%d px (%s); RGBA with real transparency; no opaque background or frame along the border; "
                  "white fringe < 2%% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; "
                  "%s; glow mask %s same size %dx%d; importer exit 0" % (
                      total_w, total_h, ("sheet %d cols x %d rows of %dx%d" % (s["cols"], s["rows"], fw, fh)) if s["kind"] == "sheet" else "single image",
                      pivot_rule(s), gl, total_w, total_h))
        rows.append({
            "Asset ID": s["id"], "Asset name": s["name"], "Batch": s["batch"], "Priority": s["priority"],
            "Existing fallback": fb, "Expected filename": base, "Target directory": tdir,
            "Width": total_w, "Height": total_h, "Frame width": fw, "Frame height": fh,
            "Grid columns": s["cols"], "Grid rows": s["rows"], "Frame count": frames,
            "Direction count": 1, "Facing": d.get("Direction", ""),
            "Animation name": anim, "Frame order": frame_order(s), "Pivot": "[%d, %d]" % tuple(s["pivot"]),
            "Pivot rule": pivot_rule(s),
            "World scale": ws, "World size of one frame": wm,
            "Background requirements": "transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo",
            "Glow mask requirements": "required: %s, same size %dx%d, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive" % (gl, total_w, total_h),
            "Glow filename": gl, "Glow used by the game": "yes" if glow_used(s["id"]) else "no (required by the importer, ignored at runtime)",
            "Color palette": zone_palette(s["id"]),
            "English image generation prompt": full_prompt,
            "Acceptance criteria": accept,
            "Import command": "python3 tools/art/import_assets_4v.py <incoming_dir> [--install]   # <incoming_dir> holds %s and %s" % (base, gl),
            "Runtime consumer": cons, "Consumer detail": cons_detail,
            "Subject (assumed from listed order)": subj,
            "Current status": status(s),
            "_slot": s, "_doc": d, "_glow": gl, "_base": base, "_tdir": tdir, "_prompt": full_prompt, "_accept": accept,
        })
    return rows, style, sha, msha


COLUMNS = ["Asset ID", "Asset name", "Batch", "Priority", "Existing fallback", "Expected filename", "Target directory",
           "Width", "Height", "Frame width", "Frame height", "Grid columns", "Grid rows", "Frame count",
           "Direction count", "Facing", "Animation name", "Frame order", "Pivot", "Pivot rule",
           "World scale", "World size of one frame", "Background requirements", "Glow mask requirements",
           "Glow filename", "Glow used by the game", "Color palette", "English image generation prompt",
           "Acceptance criteria", "Import command", "Runtime consumer", "Consumer detail",
           "Subject (assumed from listed order)", "Current status"]


def write_csv(rows):
    buf = io.StringIO(newline="")
    w = csv.writer(buf, lineterminator="\n")
    w.writerow(COLUMNS)
    for r in rows:
        w.writerow([r[c] for c in COLUMNS])
    return buf.getvalue()


def slot_section(r):
    s = r["_slot"]
    lines = ["### `%s`  ·  %s" % (r["Expected filename"], s["id"]), ""]
    lines += ["| Field | Value |", "|---|---|"]
    show = ["Asset ID", "Asset name", "Batch", "Priority", "Expected filename", "Glow filename", "Target directory", "Width", "Height",
            "Frame width", "Frame height", "Grid columns", "Grid rows", "Frame count", "Direction count", "Facing",
            "Animation name", "Pivot", "Pivot rule", "World scale", "World size of one frame", "Existing fallback",
            "Background requirements", "Glow mask requirements", "Glow used by the game", "Color palette",
            "Runtime consumer", "Current status"]
    for k in show:
        lines.append("| %s | %s |" % (k, str(r[k]).replace("|", "/")))
    if r["Subject (assumed from listed order)"]:
        lines.append("| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | %s |" % r["Subject (assumed from listed order)"])
    lines += ["", "**Frame order:** " + r["Frame order"], "", "**Prompt (paste as is):**", "", "```", r["_prompt"], "```", "",
              "**Acceptance:** " + r["_accept"], "", "**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `%s` and `%s` in that folder, then add `--install`." % (r["_base"], r["_glow"]), ""]
    return "\n".join(lines)


BATCH_NOTES = {
    "A": ["Priority batch. `player.explorer` and `companion.lumen` are read by the game today; `player.explorer_back` is **not wired**.",
          "Every cell of a sheet must be exactly the frame size. Draw the same character with the same proportions in every frame. The importer checks the lowest opaque pixel of every frame against the pivot y (explorer y 92, so about 81-96; Lumen y 70, so about 58-81 including its tail wisp) and the horizontal centre against the pivot x (48).",
          "Explorer: no weapon in hand (the game attaches the equipped weapon). `melee`, `cut`, `harvest`, `mount` rows are new states with no 4D equivalent. `cut` and `harvest` are played when the matching tool family is active. **No code plays `melee` or `mount` today** (nothing selects those states), yet the importer still requires every listed frame of them to be painted (10 frames that will not be seen until code uses them).",
          "Visual size: the sheet is drawn at 0.0149 m per pixel (explorer) and 0.0084 m per pixel (Lumen). A 96-px frame is therefore about 1.43 m (explorer) and 0.81 m (Lumen) tall; keep the character inside the frame with a transparent margin."],
    "B": ["Priority batch (weapons are wired; tools are wired but visible **only after** `explorer_sheet.png` is delivered).",
          "Side view, working or muzzle end to the RIGHT, grip at pixel x 18 y 20 of the 80x32 cell. The 4U fallbacks are 40x16: keep the same shape and colours at double resolution.",
          "Weapons: the glow mask is used (muzzle / energy parts). Tools: the glow mask is required by the importer but ignored by the game.",
          "Tier colour language: basic grey steel, reinforced alloy + amber, plasma / advanced violet + cyan."],
    "C": ["Evolution forms (36, wired) are the priority. The six wildlife sheets (6, **not wired**) have no consumer yet.",
          "Evolution forms: one 152x152 image per form, pivot (82, 140). The base species silhouette family must remain recognisable across the tiers of one species (combat / worker / exploration branches). The 36 forms and their branch / tier come from `data/definitions/creatures_4l.json`.",
          "Wildlife sheets: 6 columns x 6 rows of 128x128, states idle 4, walk 6, alert 2, attack 4, work 4, rest 2; faces right; pivot (64, 120)."],
    "D": ["Priority batch (wired). A Guardian uses delivered art **only when all 6 poses exist**; deliver a whole Guardian (6 files + 6 glow masks) at a time.",
          "All six poses of one Guardian must share one scale and one ground contact: the game draws them at 0.0082 m/px (Vespara, Kryolith) or 0.0093 m/px (Neravoss) with the pivot (192, 360).",
          "Do not change the meaning of poses: `telegraph` is the warning pose shown for the attack windup (0.9-1.05 s in game), `enraged` is shown in the ENRAGED boss state, `defeated` is the down pose. Telegraph shapes, timing, hitboxes and rewards are code and are not affected by the art.",
          "Neravoss is underwater: a long body, readable head and tail."],
    "E": ["**None of these 17 slots is read by the game yet** (the manifest text says 'opt-in by slot id' but that opt-in code does not exist). They validate and install; nothing displays them until an integration task is done.",
          "These props have no fallback file; the current painted-forest props stay until integration.",
          "Variants of one family (giant_tree_1..4, fern_1..3, mushroom_1..3, mossy_rock_1..3, lily_1..2, reeds_1..2) should differ in silhouette but share palette and scale."],
    "F": ["**None of these 10 slots is read by the game yet.**",
          "SPEC CONFLICT to resolve before painting the five `env.cave.l*_kit` files: the manifest text says '4 props in one row' but each slot is a single 128x128 cell. Interim instruction used in this kit: paint one compact cluster of the layer's props inside the single 128x128 cell. The owner may instead change the slot to a 4-column sheet (512x128) in `tools/art/make_asset_slots_4v.py` and regenerate the manifest before painting.",
          "Subjects by listed order (assumed): L-1 crystal, L-2 roots, L-3 lake mist flora, L-4 thermal vents, L-5 ancient machinery."],
    "G": ["**None of these 4 slots is read by the game yet.**",
          "Subjects by listed order (assumed): alien coral-like formation, rock arch, sunken machinery, ruin column. Teal to deep blue palette."],
    "H": ["**None of these 10 slots is read by the game yet.**",
          "Ship rooms (4, 256x256, listed order assumed): workshop, cargo, clone bay, cockpit. Cutaway tile: weathered hull, panels, pipes, warm amber light.",
          "Industrial machines (6, 128x128, listed order assumed): processor, furnace, reactor, battery, conveyor, inserter. Include a status light (the game animates status separately)."],
    "I": ["**None of these 12 slots is read by the game yet.**",
          "UI icons (8, 48x48, listed order assumed): health, food, water, energy, oxygen, companion, objective, beacon. 1-px navy #0C1021 outline; readable at 32-48 px on the HUD.",
          "SPEC CONFLICT: the manifest text for `vfx.1`..`vfx.4` says 'one-shot sheet ... (6 frames in a row)' but each slot is a single 64x64 cell, and the filenames are the bare `1.png`..`4.png`. Interim instruction used in this kit: one static 64x64 particle burst per file (ore sparks, wood chips, plant bits, bubbles, in that listed order). The owner may redefine the slots as 6-frame strips (384x64) and rename the files before painting.",
          "The ui and vfx classes are not pivot-checked by the importer."],
}


def batch_md(b, rows):
    mine = [r for r in rows if r["Batch"] == b]
    wired = sum(1 for r in mine if r["Runtime consumer"].startswith("WIRED"))
    files = sum(1 for _ in mine)
    frames = sum(r["Frame count"] for r in mine)
    lines = ["# Batch %s: %s" % (b, BATCH_TITLES[b]), "",
             "- Slots: **%d** (art files %d + glow masks %d = %d PNG files to deliver)" % (len(mine), files, files, 2 * files),
             "- Individual frames / images to paint: %d" % frames,
             "- Read by the game today: **%d of %d** slots" % (wired, len(mine)),
             "- Current status of every slot: PENDING ART (0 delivered)", ""]
    lines += ["## Batch notes", ""] + ["- " + n for n in BATCH_NOTES[b]] + ["", "## Files to deliver", ""]
    lines += ["| Filename | Glow mask | Size | Slot id | Game reads it |", "|---|---|---|---|---|"]
    for r in mine:
        lines.append("| `%s` | `%s` | %dx%d | `%s` | %s |" % (r["Expected filename"], r["Glow filename"], r["Width"], r["Height"], r["Asset ID"], r["Runtime consumer"]))
    lines += ["", "## Slot specifications", ""]
    for r in mine:
        lines.append(slot_section(r))
    return "\n".join(lines) + "\n"


def doc_texts(rows, style, sha, msha):
    wired = [r for r in rows if r["Runtime consumer"].startswith("WIRED")]
    unwired = [r for r in rows if r["Runtime consumer"] == "NOT WIRED"]
    glow_rt = [r for r in rows if r["Glow used by the game"] == "yes"]
    per_batch = {b: sum(1 for r in rows if r["Batch"] == b) for b in BATCH_TITLES}
    frames_total = sum(r["Frame count"] for r in rows)
    texts = {}
    texts["START-HERE.md"] = """# STARLiT Phase 4V: Art Production Kit

Hand-off package for producing the real artwork of STARLiT (single-player open-world sci-fi survival sandbox, Godot 4,
semi-pixel HD-2D, night alien moon). Built from the repository state: spec source commit `%(sha)s`, slot manifest
`data/definitions/asset_slots_4v.json` (sha256 %(msha)s...), `docs/IMAGE-PRODUCTION-4V.md`, `docs/ART-BIBLE-4U.md`,
`tools/art/import_assets_4v.py`. No asset id was invented or renamed.

## What is in the kit

| File | Purpose |
|---|---|
| `MASTER-ART-SPEC.md` | style, palette, camera, scale, outline, quality rules (read first) |
| `ASSET-SLOTS-131.csv` | one row per slot with every field (open in a spreadsheet; UTF-8) |
| `BATCH-A.md` ... `BATCH-I.md` | per batch notes + one section per slot: size, frame order, pivot, prompt, acceptance |
| `AUDIO-PRODUCTION.md` | music, ambience and voice briefs (audio cannot be made by an image generator) |
| `IMPORT-INSTRUCTIONS.md` | naming, validation and installing delivered files |
| `ASSET-VALIDATION-CHECKLIST.md` | automatic checks of the importer + manual visual checklist |

## Totals

- **131 slots**: %(per)s
- **262 PNG files** to deliver: 131 art files + 131 `_glow.png` masks (the importer requires a mask for every slot; a fully transparent PNG of the same size is accepted for sprites with nothing emissive).
- %(frames)d individual frames / images to paint in total.
- Current status of all 131: **PENDING ART** (0 delivered).

## Read this before generating anything (facts found while building the kit)

1. **Only %(nw)d of 131 slots are displayed by the game today.** %(nu)d slots (`player.explorer_back`, the 6 `wildlife.*` sheets, and
   all of batches E, F, G, H, I) have no code that reads them: they will validate and install, but nothing on screen changes until a
   separate integration task is done. Wired: `player.explorer`, `companion.lumen`, 7 `weapon.*`, 8 `tool.*` (shown only after the
   explorer sheet is delivered), 36 `evolution.*`, 18 `guardian.*` (a Guardian switches only when all 6 of its poses exist).
   **Recommended order: D (Guardians), A (explorer + Lumen), B (weapons, tools), C evolution forms; then the rest.**
2. **Glow masks.** The importer demands `<name>_glow.png` for all 131 slots, but the game reads glow only for `weapon.*` and `guardian.*`
   (%(ng)d slots). For the other %(nng)d slots the mask must exist and match the size, yet is ignored at runtime.
   Delivering a fully transparent mask is valid. The owner can relax the requirement (`glow` flag in the manifest generator) if 262 files is too many.
3. **Painted but never played:** the explorer's `melee` (6 frames) and `mount` (4 frames) rows are required by the importer, but no code selects those states today.
4. **Two spec conflicts** need an owner decision before painting (interim instructions are in the batch files): `env.cave.l*_kit` text says
   "4 props in one row" but the slot is one 128x128 cell; `vfx.1`..`vfx.4` text says "6 frames in a row" but each slot is one 64x64 cell
   (and the files are named `1.png`..`4.png`).
5. **Subjects of grouped slots are assumed by listed order** (ship rooms, machines, UI icons, VFX, cave kits, reef pieces): the manifest
   names the subjects of a group in one text, not per slot number. Every such row says "assumed from listed order".
6. **An image generator does not produce pixel-exact files.** The importer rejects any file whose size differs by one pixel, any
   opaque background, a white fringe, empty or duplicate frames, and a pivot drift. Plan for a post-processing pass (see
   `IMPORT-INSTRUCTIONS.md`): generate each frame or sprite separately, remove the background, scale with nearest-neighbour to the exact
   size, assemble the sheet on the cell grid, and make the glow mask. The repository has no sheet-assembly tool yet.
7. The Art Bible (4U) section 4 describes the older 256-px painted canvases. **The 4V slot sizes in this kit are the ones the importer
   enforces**, so they win where the two differ.

## Workflow

1. Read `MASTER-ART-SPEC.md`.
2. Pick a batch file and generate the images with the prompts (each prompt already ends with the shared style text).
3. Name every file exactly as listed (plus `_glow.png`), collect them in one folder.
4. Validate with `python3 tools/art/import_assets_4v.py <folder>`; fix what it reports; install with `--install`.
5. Run the checks in `IMPORT-INSTRUCTIONS.md`, take a screenshot in game, and record the delivery in `docs/ASSET-REGISTER-4V.md`.
""" % {"sha": sha, "msha": msha, "per": ", ".join("%s %d" % (b, n) for b, n in per_batch.items()),
       "frames": frames_total, "nw": len(wired), "nu": len(unwired), "ng": len(glow_rt), "nng": 131 - len(glow_rt)}

    texts["MASTER-ART-SPEC.md"] = """# Master Art Spec

Sources: `data/definitions/asset_slots_4v.json` (style string, sizes), `docs/ART-BIBLE-4U.md`, `docs/IMAGE-PRODUCTION-4V.md`.

## 1. Style

Detailed Semi-Pixel HD-2D: hand-painted pixel sprites that stand as billboards in a 3D world with real lights and depth.
Mood: mysterious alien planet, bioluminescent forest, dark twilight, cozy industrial spaceship, ancient civilization,
crystal caverns, deep water.

Shared style text, appended to every prompt in this kit:

> %(style)s

## 2. Locked palette

| Role | Colours | Used for |
|---|---|---|
| Environment | `#141B2D` `#1D2742` | night ground, cave rock, panels, plinths |
| Moss / forest | `#234E46` `#2F6B55` | moss, stalks, reef plants |
| Earth / stone | `#4B3A33` `#5F5A64` | rock strata, machinery, masts |
| Outline | `#0C1021` | 1-px dark navy outline on every sprite |
| Warm safety | `#FF9B3D` `#FFD07B` `#D96828` | ship, base, lamps, warnings |
| Bioluminescence | `#5CF2D6` `#37D6F5` `#9CFFE8` | discovery, resources, active beacon, water |
| Danger | `#B83BF0` `#E84393` `#4A1859` | Guardians, hostile telegraphs, ancient glyphs |

Light language: amber = safety / base; mint-cyan = discovery / resources; magenta-crimson = danger / Guardian; violet = ancient technology.

## 3. Camera and drawing rules

- Oblique camera at about 45 degrees: the front and the top of things are visible (tree height, wall thickness, cliff levels).
- Light comes from the upper left; dark alien twilight; no baked ground plane, no drop shadow (the game adds contact shadows).
- Characters and creatures face RIGHT (the game mirrors them) unless the slot says otherwise (`player.explorer_back` shows the back; Guardians use a three-quarter view).
- Crisp pixel edges, 1-px navy outline, no anti-aliased halo: **no white fringe**.
- Transparent background: real alpha, nothing drawn outside the cell, a transparent margin around the content (content touching the cell border only gives a warning).
- Filtering in game is nearest-neighbour: never deliver blurred or smoothed art.

## 4. Scale

Frame sizes are fixed by the slots. World scale is `pixel_size` (metres per source pixel); it is stored in the manifest, not in the image.

| Class | Frame | m / pixel | One frame in the world |
|---|---|---|---|
| Explorer | 96x96 | 0.0149 | 1.43 m |
| Lumen | 96x96 | 0.0084 | 0.81 m |
| Weapons, tools | 80x32 | 0.006 | 0.48 x 0.19 m |
| Wildlife | 128x128 | 0.0105 | 1.34 m |
| Guardians | 384x384 | 0.0082 (Vespara, Kryolith), 0.0093 (Neravoss) | 3.1 m / 3.6 m |
| Evolution forms | 152x152 | set by the game (no pixel_size in the manifest) | n/a |
| Environment, ship, machines, UI, VFX | see the batch files | UNSPECIFIED until integrated | n/a |

The Art Bible (4U) lists older 256-px canvases for the explorer and Lumen. The 4V sizes above are what the importer enforces and win.

## 5. Sheets and pivots

- Sheet: columns = frames (left to right), rows = states in the listed order; every cell is exactly the frame size.
- Cells past a state's frame count stay fully transparent.
- The character is centred on the pivot in every cell; the pivot is a pixel position inside the cell (x from the left, y from the top).
- Grounded classes (everything except `weapon`, `tool`, `ui`, `vfx`) are checked: lowest opaque pixel within +-12%% of the frame height of the pivot y, horizontal centre of the opaque pixels within +-20%% of the frame width of the pivot x, in every frame.

## 6. Glow masks

`<name>_glow.png`: same size and layout as the art file; only the emissive pixels (lights, crystals, eyes, energy) are painted, transparent elsewhere. A fully transparent mask is valid. Pixels outside the art's opaque area only give a warning. The game reads glow masks for `weapon.*` and `guardian.*`; other masks are required by the importer but ignored by the game.

## 7. Zones (first planet)

Ship Landing (amber + navy, cutaway hull, lanterns); Giant Root Forest (moss + mint, crescent canopies, glowing stalks); Bioluminescent Wetlands (jade water + mint, lily pads, reeds); Crystal Highlands (violet + cyan, strata, spires); Caves L-1..L-5 (cyan, organic, teal mist, volcanic, violet tech); Underwater (teal to deep blue).

## 8. Never

No text in sprites, no frames or borders, no drop shadows, no ground plane, no UI chrome, no copyrighted characters or logos, no third-party artwork. Concept art stays outside the game folders.
""" % {"style": style}
    return texts


def audio_doc():
    return """# Audio Production Brief

An image generator cannot produce this. Give this brief to a composer, a sound designer or a licensed audio source.
Source: `docs/AUDIO-ASSET-MANIFEST.md` and `docs/AUDIO-DIRECTOR-4V.md`.

Licence: original or commercially licensed for a paid PC + Web release; record author, licence and date in `docs/ASSET-REGISTER-4V.md`. No audio is delivered yet: everything below is **PENDING AUDIO**. Until a file exists, the game plays synthesised placeholder loops.

## Music: 9 files (wired)

Format: OGG Vorbis, 44.1 kHz stereo, seamless whole-file loop, about -16 LUFS integrated, peak at or below -1 dBTP.
Path: `assets/audio/music_4v/<context>.ogg`. The Music Director uses the file as soon as it exists.

| Context (filename) | Length | Brief |
|---|---|---|
| `main_menu.ogg` | 2-3 min loop | slow pads, glassy bells, distant choir, hopeful |
| `ship_hub.ogg` | 2 min loop | warm low synth, soft mechanical percussion |
| `forest.ogg` | 3-4 min | mysterious, airy, bioluminescent plucks, long gaps |
| `wetlands.ogg` | 3 min | watery arpeggios, soft marimba, mist pads |
| `crystal_highlands.ogg` | 3 min | resonant crystal tones, open fifths |
| `underground.ogg` | 3 min | low drones, sparse, distant hum |
| `underwater.ogg` | 3 min | muffled pads, whale-like calls, slow pulse |
| `guardian_combat.ogg` | 2 min loop | driving percussion, tension (crossfades in within 0.7 s) |
| `victory.ogg` | 7-12 s | bright, resolving; the game plays a 7 s window |

## Ambience beds: 6 files (wired)

Format: OGG Vorbis, 44.1 kHz stereo, seamless loop, 30-90 s, about -24 LUFS. Path: `assets/audio/ambience_4v/<id>.ogg`.

| Id (filename) | Content |
|---|---|
| `ship_hub.ogg` | 60 Hz hum, vents, soft servo ticks |
| `forest.ogg` | night insects, leaf rustle, distant calls |
| `wetlands.ogg` | water lapping, drips, frog-like chirps |
| `crystal_highlands.ogg` | airy wind, glassy resonance |
| `underground.ogg` | low drone, cave drips, far rumble |
| `underwater.ogg` | muffled rumble, bubbles, distant whale calls |

## Creature voices: NOT wired

Six species x idle / alert / attack / hurt / feed / rest, 0.3-1.2 s each, OGG mono, convention `assets/audio/sfx_4v/creature_<species>_<state>.ogg`. The game has **no loader for these files yet**; delivering them needs an integration task.

## Known gap that affects delivery of music

The Music Director loads a track with `load(path)` and does not set looping in code. In Godot an OGG loops only if its **Loop** import option is on. After adding each file, select it in the editor Import dock, tick **Loop**, press Reimport, and commit the generated `.ogg.import` file; otherwise the music plays once and stops. (A one-line code change would remove this step; it has not been made.)

## Checks

`godot --headless --path . --editor --import`, then `STARLIT_TEST_ONLY=test_audio_4v godot --headless --path . --script res://tests/run_tests.gd`. In game, the Diagnostics screen shows `music: <context> (track)` when a delivered file is in use and `(synth placeholder)` otherwise. Loudness balance between buses is **PENDING HUMAN REVIEW**.
"""


def import_doc():
    return """# Import Instructions

Tool: `tools/art/import_assets_4v.py` (needs Python 3 and Pillow: `python3 -m pip install pillow`). Run from the repository root.

## 1. Name the files

- Art file: exactly the **Expected filename** in the CSV / batch file, for example `explorer_sheet.png`, `pulse_rifle.png`, `guardian_vespara_idle_01.png`.
- Glow mask: the same name with `_glow` before `.png`, for example `explorer_sheet_glow.png`. **Every slot needs one** (a fully transparent PNG of the same size is valid).
- A filename that matches no slot is reported as UNKNOWN and fails. The VFX files are the bare `1.png`..`4.png`.

## 2. Validate

```
python3 tools/art/import_assets_4v.py <incoming_dir>
```

One line per file: `PASS` or `FAIL` with reasons (errors are capped at 6 per file). Exit code 1 if any file fails. Nothing is copied.

## 3. Install what passed

```
python3 tools/art/import_assets_4v.py <incoming_dir> --install
```

Each passing file and its glow mask is copied to its **Target directory**. A file already there is first moved to `assets/_superseded_4v/`.

Other commands: `--status` (filled / pending per batch), `--self-test` (proves the checks on synthetic files).

## 4. Import into Godot and check

```
godot --headless --path . --editor --import
STARLIT_TEST_ONLY=test_asset_pipeline_4v godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . -s res://tests/qa/test_phase4v_qa.gd
```

Note: `test_phase4v_qa` and `test_asset_pipeline_4v` assume 0 delivered slots in a few checks (for example the "0 delivered" count), so those assertions need updating when real art lands.

## 5. See it in the game

- Wired slots change in game at once (see the "Runtime consumer" column). `tool.*` only shows after `explorer_sheet.png` is delivered. A Guardian switches only when all 6 of its poses are installed.
- **Not wired** slots (explorer back, wildlife sheets, batches E-I) install and validate but display nothing until integration code reads them.
- Take a screenshot at 1280x720 and compare with `docs/screenshots/4v/`.

## 6. Record

Add a row per delivered slot to `docs/ASSET-REGISTER-4V.md` (slot id, file, author / tool, licence, date, importer result, status). If an AI image tool was used, record the tool, the account and its licence terms. Keep source files outside the repository. Status ladder: PENDING ART, GENERATED, TECHNICALLY VALIDATED, IMPORTED, INTEGRATED, VISUALLY VERIFIED, PENDING HUMAN REVIEW.

## 7. Making files the importer accepts (generator output is not pixel-exact)

1. Generate one sprite or one frame per image, on the largest size the tool gives, with a transparent or flat background.
2. Remove any background; clean the edge so no light halo remains (`python3 tools/art/defringe_4u.py <png...>` removes white fringe).
3. Scale with **nearest-neighbour** to the exact cell size; never smooth.
4. Place each frame in its cell (frame order in the batch file) so the character's feet sit on the pivot; leave unused cells fully transparent.
5. Make the glow mask: copy the file, keep only emissive pixels, clear the rest (or save an empty transparent PNG).
6. Save as RGBA PNG.

There is no sheet-assembly tool in the repository; building one is a separate task.
"""


def checklist_doc(rows):
    return """# Asset Validation Checklist

## A. Automatic (tools/art/import_assets_4v.py), every file

| # | Check | Fails when |
|---|---|---|
| 1 | Readable PNG with alpha | not an image, or no alpha channel |
| 2 | Exact size | image is not frame width x cols by frame height x rows (see the CSV: Width x Height) |
| 3 | No background | more than half of the border pixels are opaque |
| 4 | No white fringe | more than 2%% of alpha-edge pixels are near-white and semi-transparent |
| 5 | No empty frame | a frame listed for a state is fully transparent |
| 6 | No stray frame | a cell past a state's frame count is not empty |
| 7 | No duplicate frames | two frames of one multi-frame state are identical |
| 8 | Pivot (grounded classes only) | in any frame the lowest opaque pixel is more than 12%% of the frame height from the pivot y, or the opaque centre is more than 20%% of the frame width from the pivot x |
| 9 | Glow mask | `<name>_glow.png` missing, or different size (warning only if it has pixels outside the art) |
| 10 | Filename | matches no slot (UNKNOWN) |
| warn | Margin | content touches the cell border (warning, not a failure) |

Grounded = every class except `weapon`, `tool`, `ui`, `vfx`.

## B. Manual, in game (agent or person)

1. Same character height on screen as before at 1280x720 (or the change is intended and recorded).
2. Feet on the ground at the pivot; no jitter between frames.
3. Readable silhouette against the indigo night ground; glow only where the prompt says.
4. 1-px navy outline consistent with neighbouring sprites; no white halo on dark ground.
5. Animation loops without a pop; hit, down and revive poses read at a glance.
6. Guardians: the telegraph pose reads in the existing 0.9-1.05 s window; all 6 poses share one scale.
7. Evolution forms: tiers of one species keep one silhouette family.
8. Screenshot before / after from the same spot and camera, added to the register row.
9. Art director sign-off: PENDING HUMAN REVIEW until given.

## C. Kit completeness (checked when this kit was generated)

- %d slots, %d unique ids, all matching `data/definitions/asset_slots_4v.json`.
- %d unique art filenames and %d glow filenames, no duplicates.
- Every slot has a prompt, a size, a pivot and an acceptance line.
""" % (len(rows), len({r["Asset ID"] for r in rows}), len({r["Expected filename"] for r in rows}), len({r["Glow filename"] for r in rows}))


def make(out_dir):
    rows, style, sha, msha = build()
    root = os.path.join(out_dir, KIT)
    os.makedirs(root, exist_ok=True)
    files = {}
    files.update(doc_texts(rows, style, sha, msha))
    files["AUDIO-PRODUCTION.md"] = audio_doc()
    files["IMPORT-INSTRUCTIONS.md"] = import_doc()
    files["ASSET-VALIDATION-CHECKLIST.md"] = checklist_doc(rows)
    files["ASSET-SLOTS-131.csv"] = write_csv(rows)
    for b in BATCH_TITLES:
        files["BATCH-%s.md" % b] = batch_md(b, rows)
    for name, text in files.items():
        with open(os.path.join(root, name), "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
    zpath = os.path.join(out_dir, KIT + ".zip")
    order = ["START-HERE.md", "MASTER-ART-SPEC.md", "ASSET-SLOTS-131.csv"] + ["BATCH-%s.md" % b for b in BATCH_TITLES] + [
        "AUDIO-PRODUCTION.md", "IMPORT-INSTRUCTIONS.md", "ASSET-VALIDATION-CHECKLIST.md"]
    assert sorted(order) == sorted(files), set(order) ^ set(files)
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED) as z:
        for name in order:
            zi = zipfile.ZipInfo("%s/%s" % (KIT, name), date_time=(2026, 1, 1, 0, 0, 0))
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.external_attr = 0o644 << 16
            z.writestr(zi, files[name].encode("utf-8"))
    return rows, zpath


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "art-kit-4v")
    r, zp = make(out)
    print("kit: %d slots -> %s (%d bytes)" % (len(r), zp, os.path.getsize(zp)))
