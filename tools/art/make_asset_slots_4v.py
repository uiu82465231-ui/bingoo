#!/usr/bin/env python3
"""Phase 4V asset slots: one stable slot id per requested asset, written twice from the same data:

  data/definitions/asset_slots_4v.json   read by AssetLibrary4V (target file -> fallback file, sheet layout)
  docs/IMAGE-PRODUCTION-4V.md            Batch A-I requests for external image generation (exact filenames)

Built from the 22 requests in docs/IMAGE-PROMPTS-4U.md (tools/art/make_image_prompts_4u.py), split into
concrete files. A slot is PENDING ART until its target file exists and passes tools/art/import_assets_4v.py.

    python3 tools/art/make_asset_slots_4v.py
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_JSON = os.path.join(ROOT, "data", "definitions", "asset_slots_4v.json")
OUT_MD = os.path.join(ROOT, "docs", "IMAGE-PRODUCTION-4V.md")

STYLE = ("detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree "
         "three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px "
         "outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, "
         "palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, "
         "bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393")

EXPLORER_STATES = [("idle", 4), ("walk", 6), ("dash", 4), ("shoot", 4), ("melee", 6), ("mine", 6), ("cut", 6),
                   ("harvest", 6), ("swim", 6), ("climb", 6), ("mount", 4), ("hit", 2), ("down", 2), ("revive", 3)]
LUMEN_STATES = [("idle", 4), ("follow", 4), ("curious", 4), ("discovery", 4), ("happy", 4), ("alert", 4),
                ("work", 4), ("skill", 4), ("rest", 4), ("hit", 2), ("critical", 2), ("recovery", 3)]
EMBER_STATES = [("idle", 4), ("follow", 6), ("attack", 4), ("hit", 2), ("rest", 4), ("critical", 2), ("recovery", 3)]
GUARDIAN_POSES = ["idle_01", "idle_02", "telegraph", "attack", "enraged", "defeated"]
WEAPONS = ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]
TOOLS = ["mining_tool", "reinforced_mining_tool", "plasma_extractor", "cutting_tool", "energy_cutter",
         "basic_harvester", "advanced_bio_harvester", "underwater_mining_tool"]
SPECIES = {"moss_shellback": "mossy armoured shell, slow low body, mint moss tufts",
           "prism_crawler": "six-legged burrower with cyan crystals along the back",
           "root_weaver": "spidery creature woven of living roots and glowing fibres",
           "lantern_stalker": "lean cave predator with dangling glowing lures, light-averse",
           "hollow_grazer": "gentle big herbivore with a hollow back that carries cargo",
           "shard_strider": "agile long-legged crystal hunter, violet shards"}
SPECIES_STATES = [("idle", 4), ("walk", 6), ("alert", 2), ("attack", 4), ("work", 4), ("rest", 2)]


PIXEL = {"player.explorer": 0.0149, "player.explorer_back": 0.0149, "companion.lumen": 0.0084}


def pixel_for(slot):
    if slot in PIXEL:
        return PIXEL[slot]
    if slot.startswith(("weapon.", "tool.")):
        return 0.006
    if slot.startswith("guardian."):
        return 0.0093 if ".neravoss." in slot else 0.0082
    if slot.startswith("wildlife."):
        return 0.0105
    return None


def sheet(slot, batch, prio, name, target, fallback, look, states, frame, pivot, integration, accept_extra="", glow=True, ref=""):
    cols = max(c for _, c in states)
    return {"id": slot, "pixel_size": pixel_for(slot), "batch": batch, "priority": prio, "name": name, "kind": "sheet", "target": target,
            "fallback": fallback, "look": look, "frame": frame, "cols": cols, "rows": len(states),
            "states": [{"name": n, "frames": c} for n, c in states], "glow": glow, "pivot": pivot,
            "integration": integration, "accept": accept_extra, "ref": ref}


def single(slot, batch, prio, name, target, fallback, look, size, pivot, integration, glow=True, accept_extra="", ref=""):
    return {"id": slot, "pixel_size": pixel_for(slot), "batch": batch, "priority": prio, "name": name, "kind": "single", "target": target,
            "fallback": fallback, "look": look, "frame": size, "cols": 1, "rows": 1, "states": [], "glow": glow,
            "pivot": pivot, "integration": integration, "accept": accept_extra, "ref": ref}


def slots():
    out = []
    out.append(sheet("player.explorer", "A", "A", "Explorer (side view, all states)",
        "res://assets/sprites/animations_4v/explorer_sheet.png", "res://assets/sprites/animations_4d/explorer/{state}_{n:02d}.png",
        "compact astronaut explorer: white / light-grey suit, dark reflective helmet visor, utility backpack, mechanical gloves and boots, subtle cyan tech accents; faces RIGHT (the game mirrors it); same proportions in every frame; no weapon in hand (the game attaches the equipped weapon)",
        EXPLORER_STATES, [96, 96], [48, 92], "PlayerVisual._load_anim4d reads the sheet rows by state name (fallback: 4D frames)",
        ref="assets/sprites/animations_4d/explorer/*.png"))
    out.append(sheet("player.explorer_back", "A", "A", "Explorer (back view, walk + idle)",
        "res://assets/sprites/animations_4v/explorer_back_sheet.png", "",
        "same explorer seen from behind (walking away from the camera, up the screen): backpack visible",
        [("idle", 4), ("walk", 6)], [96, 96], [48, 92], "PlayerVisual uses it when moving up-screen (optional; side view otherwise)"))
    out.append(sheet("companion.lumen", "A", "A", "Lumen",
        "res://assets/sprites/animations_4v/lumen_sheet.png", "res://assets/sprites/animations_4d/lumen/{state}_{n:02d}.png",
        "small floating bioluminescent alien companion, mint / cyan glow, large expressive dark eyes, two leaf-like ears, soft tail wisp, friendly round silhouette",
        LUMEN_STATES, [96, 96], [48, 70], "PetController._load_anim4d reads the sheet (fallback: 4D frames); new states play from the companion state",
        ref="assets/sprites/animations_4d/lumen/*.png"))
    for w in WEAPONS:
        out.append(single("weapon." + w, "B", "A", "Weapon: " + w.replace("_", " ").title(),
            "res://assets/sprites/weapons_4v/%s.png" % w, "res://assets/sprites/weapons_4u/%s.png" % w,
            "side view, muzzle to the RIGHT, grip at x=18 y=20; matches the 40x16 4U version's shape and colours at double resolution",
            [80, 32], [18, 20], "PlayerVisual.set_weapon (half pixel size for the 80x32 version)", ref="assets/sprites/weapons_4u/%s.png" % w))
    for tl in TOOLS:
        out.append(single("tool." + tl, "B", "A", "Tool: " + tl.replace("_", " ").title(),
            "res://assets/sprites/tools_4v/%s.png" % tl, "res://assets/sprites/tools_4u/%s.png" % tl,
            "hand tool side view, working end to the RIGHT, grip at x=18 y=20; tier readable by colour and size (basic grey, reinforced alloy + amber, plasma / advanced violet-cyan)",
            [80, 32], [18, 20], "PlayerVisual shows the tool in hand during mine / cut / harvest poses"))
    for sp, look in SPECIES.items():
        out.append(sheet("wildlife." + sp, "C", "B", "Wildlife: " + sp.replace("_", " ").title(),
            "res://assets/sprites/wildlife_4v/%s_sheet.png" % sp, "",
            look + "; faces RIGHT; readable ground contact", SPECIES_STATES, [128, 128], [64, 120],
            "WildlifeBody calm / alert textures + companion actor (frame 0 of idle / alert)"))
    # One slot per evolution form (36): CompanionController.form_texture asks for the form id.
    tree = json.load(open(os.path.join(ROOT, "data", "definitions", "creatures_4l.json")))["species"]
    looks = {"combat": "armour plates and attack spikes", "worker": "drill / cargo rack / tool limbs", "exploration": "scan lights, fins, lighter build"}
    for sp in SPECIES:
        for br, forms in tree[sp].get("evolution_tree", {}).items():
            for tier, f in enumerate(forms):
                fid = f["form_id"]
                out.append(single("evolution.%s" % fid, "C", "B", "Evolution: %s (%s %s, tier %d)" % (f["display_name"], sp, br, tier + 1),
                    "res://assets/sprites/companions_4v/forms/%s.png" % fid, "res://assets/sprites/companions_4l2/%s.png" % fid,
                    "%s, %s evolved for %s (tier %d of %d): %s; same silhouette family as the base species" % (f["display_name"], sp.replace("_", " "), br, tier + 1, len(forms), looks[br]),
                    [152, 152], [82, 140], "CompanionController.form_texture (slot first, then the 4L-II sprite)"))
    gdesc = {"vespara": "massive alien insect queen, segmented dark chitin, magenta crystalline markings, large abdomen, armoured claws, organic membranes, crimson / violet energy",
             "kryolith": "massive crystal and stone titan, faceted violet crystals, heavy mineral plates, glowing fractures, ancient energy core",
             "neravoss": "large abyssal leviathan, long readable body, glowing teal fins, dark blue scales, cyan sensory organs, clear head and tail"}
    for g, look in gdesc.items():
        for pose in GUARDIAN_POSES:
            out.append(single("guardian.%s.%s" % (g, pose), "D", "A", "Guardian %s: %s" % (g.title(), pose),
                "res://assets/sprites/guardians_4v/guardian_%s_%s.png" % (g, pose), "res://assets/sprites/starlit_night/guardian_%s_%s.png" % (g, pose),
                look + "; pose: " + pose.replace("_", " "), [384, 384], [192, 360], "GuardianBoss._load_sprites (+ *_glow.png)"))
    env = [
        ("E", "B", "env.forest.giant_tree_%d", 4, "giant alien tree: crescent canopy, thick trunk with exposed roots, glowing stalks", [256, 384], [128, 372]),
        ("E", "B", "env.forest.fern_%d", 3, "alien fern cluster, mint glow tips", [96, 96], [48, 90]),
        ("E", "B", "env.forest.mushroom_%d", 3, "alien mushroom group, cyan caps", [96, 96], [48, 90]),
        ("E", "B", "env.forest.mossy_rock_%d", 3, "moss-covered rock", [128, 96], [64, 88]),
        ("E", "B", "env.wetland.lily_%d", 2, "glowing lily pads on dark water (flat, seen from 45 degrees)", [96, 64], [48, 40]),
        ("E", "B", "env.wetland.reeds_%d", 2, "wet reed clump, mint tips", [96, 128], [48, 120]),
        ("F", "B", "env.crystal.spire_%d", 3, "violet crystal spire cluster with glow", [128, 192], [64, 184]),
        ("F", "B", "env.crystal.cliff_%d", 2, "layered cliff face section with visible thickness and ledge", [256, 192], [128, 184]),
        ("F", "B", "env.cave.l%d_kit", 5, "cave decor kit sheet for that layer (L1 crystal, L2 roots, L3 lake mist flora, L4 thermal vents, L5 ancient machinery): 4 props in one row", [128, 128], [64, 120]),
        ("G", "B", "env.aquatic.reef_%d", 4, "alien coral-like formation / rock arch / sunken machinery / ruin column", [128, 128], [64, 120]),
        ("H", "C", "ship.room_%d", 4, "ship cutaway room tile (workshop, cargo, clone bay, cockpit): weathered hull, panels, pipes, warm amber light", [256, 256], [128, 240]),
        ("H", "C", "industry.machine_%d", 6, "factory machine sprite with status light (processor, furnace, reactor, battery, conveyor, inserter)", [128, 128], [64, 120]),
        ("I", "C", "ui.icon_%d", 8, "HUD icon (health, food, water, energy, oxygen, companion, objective, beacon), 1-px navy outline", [48, 48], [24, 24]),
        ("I", "C", "vfx.%d", 4, "VFX one-shot sheet: ore sparks, wood chips, plant bits, bubbles (6 frames in a row)", [64, 64], [32, 32]),
    ]
    for batch, prio, pattern, n, look, size, pivot in env:
        for i in range(1, n + 1):
            sid = pattern % i
            fname = sid.split(".", 1)[1].replace(".", "_")
            if sid.startswith(("env.cave.", "vfx.")):
                effect = sid.startswith("vfx.")
                state = ("burst", 6) if effect else ("props", 4)
                use = "ActionJuice" if effect else "CanopyCave"
                out.append(sheet(sid, batch, prio, sid, "res://assets/sprites/env_4v/%s.png" % fname, "",
                                 look, [state], size, pivot, use + " / Canopy B strip fallback", glow=False))
                continue
            out.append(single(sid, batch, prio, sid, "res://assets/sprites/env_4v/%s.png" % fname, "", look, size, pivot,
                "ForestProp / controller dressing (opt-in by slot id; old decor stays until the slot is filled)"))
    return out


BATCHES = {"A": "Player and Lumen", "B": "Weapons and Tools", "C": "Wildlife and Companions", "D": "Guardian Bosses",
           "E": "Forest and Wetlands", "F": "Crystal and Underground", "G": "Aquatic Environments", "H": "Ship and Industry",
           "I": "UI and VFX"}


def main():
    ss = slots()
    os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)
    json.dump({"version": 1, "generated_by": "tools/art/make_asset_slots_4v.py", "style": STYLE, "slots": ss},
              open(OUT_JSON, "w"), indent=1)
    lines = ["# STARLiT — Image Production Requests (Phase 4V)", "",
             "Requests for external image generation (e.g. ChatGPT image generation). This agent environment has **no image",
             "generation tool**, so every slot below is **PENDING ART** until a file is delivered and passes",
             "`python3 tools/art/import_assets_4v.py <incoming_dir>` (technical validation), is installed, shows up in the",
             "game (integration) and a person approves the screenshot (visual review).", "",
             "Generated by `tools/art/make_asset_slots_4v.py` from the same data the game reads",
             "(`data/definitions/asset_slots_4v.json`), so filenames here are exactly what the loader looks for.", "",
             "**How to deliver:** put files in any folder with the exact filename below (and `<name>_glow.png` where a glow",
             "mask is required), run the importer on that folder, fix what it reports, then `--install`.", "",
             "Shared style suffix (append to every prompt):", "", "> " + STYLE, "",
             "Sheet rules: columns = frames, rows = states in the listed order, every cell the frame size, unused cells",
             "fully transparent, the character centred on the pivot in every cell. Glow masks use the same layout and",
             "contain only the emissive pixels.", ""]
    total = {}
    for b in BATCHES:
        items = [s for s in ss if s["batch"] == b]
        total[b] = len(items)
        lines += ["## Batch %s — %s (%d files)" % (b, BATCHES[b], len(items)), ""]
        for s in items:
            fn = os.path.basename(s["target"])
            lines += ["### `%s`" % fn, "",
                      "| Field | Value |", "|---|---|",
                      "| Slot id | `%s` (priority %s) |" % (s["id"], s["priority"]),
                      "| Target directory | `%s` |" % os.path.dirname(s["target"]).replace("res://", ""),
                      "| Reference | %s |" % (s["ref"] or "Art Bible palette; current in-game look (`docs/screenshots/4u/`)"),
                      "| Layout | %s |" % ("sheet %d cols x %d rows of %dx%d px" % (s["cols"], s["rows"], s["frame"][0], s["frame"][1]) if s["kind"] == "sheet" else "single image %dx%d px" % tuple(s["frame"])),
                      "| States (row order, frames) | %s |" % (", ".join("%s %d" % (st["name"], st["frames"]) for st in s["states"]) or "—"),
                      "| Direction | %s |" % ("faces right (mirrored in game)" if s["kind"] == "sheet" or s["id"].startswith(("weapon", "tool")) else "three-quarter 45-degree view"),
                      "| Background | transparent |",
                      "| Glow mask | %s |" % ("required: `%s`" % fn.replace(".png", "_glow.png") if s["glow"] else "not required"),
                      "| Pivot (px) | %s |" % s["pivot"],
                      "| Integration | %s |" % s["integration"],
                      "| Fallback in game until delivered | %s |" % (("`%s`" % s["fallback"].replace("res://", "")) if s["fallback"] else "current decor / none"),
                      "| Acceptance | exact size; no white fringe; nothing outside the cells; no empty frame; pivot consistent across frames; importer exit 0%s |" % ((", " + s["accept"]) if s["accept"] else ""),
                      "", "Prompt: `%s — %s%s`" % (s["name"], s["look"], (" — sprite sheet, %d columns x %d rows, %dx%d px per frame, rows: %s" % (s["cols"], s["rows"], s["frame"][0], s["frame"][1], ", ".join("%s (%d frames)" % (st["name"], st["frames"]) for st in s["states"]))) if s["kind"] == "sheet" else (", %dx%d px" % tuple(s["frame"]))), ""]
    lines.insert(10, "Totals: " + ", ".join("Batch %s %d" % (b, n) for b, n in total.items()) + " = %d files." % len(ss))
    lines.insert(11, "")
    open(OUT_MD, "w").write("\n".join(lines) + "\n")
    print("slots %d -> %s, %s" % (len(ss), OUT_JSON, OUT_MD))


if __name__ == "__main__":
    main()
