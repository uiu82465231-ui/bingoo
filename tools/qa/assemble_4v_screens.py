#!/usr/bin/env python3
"""Phase 4V screenshot set (31 named shots) from the raw captures of
tools/qa/capture_4u_screens.gd (run at the 4V commit) + tools/qa/capture_4v_extra.gd.

    python3 tools/qa/assemble_4v_screens.py <raw_dir> [out_dir=docs/screenshots/4v]

01 "Ship Landing Before" is the 4U capture of the same spot / camera (docs/screenshots/4u/03_ship_landing_after.jpg,
build aa0e86b); 31 "Live Web F3 SHA" is added after deploy (tools/qa/capture_4o_live.mjs). Every image keeps its
caption (shot, scenario, seed, position, resolution, renderer, SHA) in captions.json. All are gameplay captures,
none is concept art.
"""
import json
import os
import shutil
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MAP = [
    ("02_ship_landing_after", "03_ship_landing_after"),
    ("03_player_front", "v_player_front"),
    ("04_player_back", "v_player_back"),
    ("05_player_mining", "05_explorer_mining"),
    ("06_player_combat", "06_explorer_combat"),
    ("07_weapon_montage", None),
    ("08_armor_variants", "08_armor_visuals"),
    ("09_lumen", "09_lumen"),
    ("10_companion_evolution", "10_creature_evolution"),
    ("11_wildlife", "v_wildlife"),
    ("12_forest", "12_giant_root_forest"),
    ("13_wetlands", "14_wetlands"),
    ("14_crystal_highlands", "16_crystal_highlands"),
    ("15_frontier", "17_frontier"),
    ("16_mistfall_grotto", "19_waterfall_chamber"),
    ("17_underground", "21_ancient_ruins"),
    ("18_underwater", "22_underwater_reef"),
    ("19_vespara", "28_vespara"),
    ("20_kryolith", "30_kryolith"),
    ("21_neravoss", "32_neravoss"),
    ("22_guardian_telegraph", "29_vespara_telegraph"),
    ("23_ship_cutaway", "36_ship_cutaway"),
    ("24_energy_capsule", "37_energy_capsule"),
    ("25_industrial_machines", "38_industrial_machines"),
    ("26_factory", "39_vertical_factory"),
    ("27_main_menu", "01_main_menu"),
    ("28_inventory", "43_inventory"),
    ("29_guardian_arsenal", "v_guardian_arsenal"),
    ("30_settings", "v_settings_audio"),
]
EXTRA = [("x1_hud_guardian_tracker", "v_hud_tracker"), ("x2_diagnostics", "v_diagnostics")]
WEAPONS = ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]


def main():
    raw = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "docs", "screenshots", "4v")
    os.makedirs(out, exist_ok=True)
    caps = {}
    for fn in ("captions.json", "captions_extra.json"):
        p = os.path.join(raw, fn)
        if os.path.exists(p):
            caps.update(json.load(open(p)))
    result = {}
    before = os.path.join(ROOT, "docs", "screenshots", "4u", "03_ship_landing_after.jpg")
    shutil.copy(before, os.path.join(out, "01_ship_landing_before.jpg"))
    old = json.load(open(os.path.join(ROOT, "docs", "screenshots", "4u", "captions.json")))
    result["01_ship_landing_before.jpg"] = "BEFORE (4U build aa0e86b, same spot / camera as 02): " + old.get("03_ship_landing_after.jpg", "")
    for name, src in MAP + EXTRA:
        if src is None:
            continue
        p = os.path.join(raw, src + ".png")
        if not os.path.exists(p):
            print("missing", src)
            continue
        Image.open(p).convert("RGB").save(os.path.join(out, name + ".jpg"), quality=88)
        result[name + ".jpg"] = caps.get(src + ".png", src)
    tiles = [os.path.join(raw, "07_crop_%s.png" % w) for w in WEAPONS]
    tiles = [t for t in tiles if os.path.exists(t)]
    if tiles:
        ims = [Image.open(t).convert("RGB") for t in tiles]
        w, h = ims[0].size
        sheet = Image.new("RGB", (w * 4, h * 2), (8, 10, 22))
        for i, im in enumerate(ims):
            sheet.paste(im.resize((w, h)), ((i % 4) * w, (i // 4) * h))
        sheet.save(os.path.join(out, "07_weapon_montage.jpg"), quality=90)
        result["07_weapon_montage.jpg"] = "Weapon montage: %d held + fired crops (%s) from the 4V build" % (len(ims), ", ".join(WEAPONS[:len(ims)]))
    json.dump(result, open(os.path.join(out, "captions.json"), "w"), indent=1, ensure_ascii=False)
    print("assembled", len(result), "images ->", out)


if __name__ == "__main__":
    main()
