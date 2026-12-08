#!/usr/bin/env python3
"""Writes docs/IMAGE-PROMPTS-4U.md: production-ready image requests for the art this environment cannot make.

One table row per asset; every entry carries the fields the 4U brief asks for (id, name, reference, look,
camera, frame layout, animation states, resolution, pixel scale, transparency, glow mask, pivot, collision
footprint, filename, directory, Godot integration, English prompt). Status is PENDING ART for all of them:
nothing here exists in the repository until an artist (or an image tool) delivers it and
tools/art/asset_audit_4u.py has checked it.

    python3 tools/art/make_image_prompts_4u.py
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "IMAGE-PROMPTS-4U.md")

STYLE = ("detailed semi-pixel HD-2D sprite, hand-painted pixel art, oblique 45-degree top-down three-quarter view, "
         "twilight alien planet lighting, dark navy #0C1021 outline, transparent background, no ground plane, "
         "no text, no frame, crisp edges without white halo")

# (pack, id, name, look, frames "cols x rows", states, frame_px, pixel_size, glow, pivot, collision, dir, integration, ref)
ROWS = [
    ("Player Pack", "explorer_sheet_8dir", "Explorer (8-direction sheet)",
     "astronaut explorer, cream helmet with dark reflective visor, navy suit, orange backpack, utility belt, small cyan status lights",
     "8 x 19", "idle walk dash aim shoot melee mine cut harvest swim dive climb interact craft mount dismount hit down revive",
     "96x96", "0.0084", "yes (visor + suit lights)", "feet centre (48, 92)", "capsule r 0.32 h 1.7 (unchanged)",
     "assets/sprites/animations_4u/explorer/", "PlayerVisual._load_anim4d (same state names, 6-8 fps)", "assets/sprites/animations_4d/explorer/*.png"),
    ("Player Pack", "explorer_armor_layers", "Armor overlays (5 suits)",
     "overlay layers for Basic Explorer Suit, Reinforced Suit, Brood Carapace (magenta chitin plates), Titan Guard (violet crystal pauldrons), Abyssal Pressure Suit (teal sealed helmet)",
     "5 x 19", "same as explorer", "96x96", "0.0084", "yes", "feet centre", "none (visual layer)",
     "assets/sprites/animations_4u/armor/", "child Sprite3D of CombatPivot, frame-synced", "Guardian Arsenal (4R) item names"),
    ("Weapon Pack", "weapons_hd_set", "7 weapon families, hi-res",
     "Pulse Rifle compact cyan; Plasma Shotgun wide orange barrel; Crystal Resonance Lance long violet crystal emitter; Venom Pulse Rifle bio chamber magenta-green; Arc Blaster coils; Plasma Blade mint energy blade; Tidal Pulse Cannon pressure hull teal",
     "7 x 1", "held", "80x32", "0.0105 (half density)", "yes", "grip (18, 20)", "none",
     "assets/sprites/weapons_4u/", "replaces the 40x16 procedural set 1:1 (same ids + pivots.json)", "assets/sprites/weapons_4u/*.png (procedural, IN GAME)"),
    ("Companion Pack", "lumen_sheet", "Lumen",
     "small floating bioluminescent alien, mint-cyan glow, big expressive dark eyes, leaf-like ears, soft tail wisp",
     "10 x 6", "idle follow curious discovery happy alert assist rest downed revive", "96x96", "0.0072", "yes",
     "body centre (48, 70)", "none", "assets/sprites/animations_4u/lumen/", "PetController._load_anim4d", "assets/sprites/animations_4d/lumen/*.png"),
    ("Companion Pack", "emberling_sheet", "Emberling",
     "small amber-red ember beetle, glowing core between plates, warm sparks",
     "8 x 6", "idle follow attack rest hit downed revive equipment", "96x96", "0.0072", "yes", "feet centre", "none",
     "assets/sprites/animations_4u/emberling/", "Phase2AController ember actor", "assets/sprites/animations_4d/emberling/*.png"),
    ("Companion Pack", "evolution_forms_18", "Evolution forms (6 species x 3 branches)",
     "Combat branch adds armour and spikes, Worker branch adds drills / cargo racks, Exploration branch adds scan lights and fins; keep species silhouette",
     "18 x 1 (+ walk 4f each)", "idle walk work attack", "128x128", "0.011-0.014", "yes", "feet centre", "unchanged per species",
     "assets/sprites/companions_4l2/forms/", "CompanionController.form_texture (FORM_DIR)", "assets/sprites/companions_4l2/*.png"),
    ("Wildlife Pack", "wildlife_core_6", "Core wildlife",
     "Moss Shellback (mossy shell), Prism Crawler (crystals along the back), Root Weaver (fibrous living roots), Lantern Stalker (cave predator with glowing lures), Hollow Grazer (cargo-friendly herbivore), Shard Strider (agile crystal hunter)",
     "6 x 8", "idle walk run feed sleep alert attack hit flee work", "128x128 (192 Strider)", "0.011-0.014", "yes", "feet centre", "unchanged",
     "assets/sprites/wildlife_4u/", "WildlifeBody calm/alert textures + 4L registry sprite paths", "starlit_night/uw_*.png, crystal_guardian_*.png"),
    ("Guardian Pack", "vespara_sheet", "Vespara - The Brood Sovereign",
     "massive alien insect queen, organic chitin armour, magenta bioluminescent markings, segmented abdomen, armoured wings, dark purple and crimson",
     "12 x 6", "idle patrol alert claw charge_windup charge projectile summon weakpoint hit phase defeat", "384x384", "per arena (4-6 m)", "yes (markings + weak point)",
     "abdomen base", "unchanged GuardianBoss collider", "assets/sprites/guardians_4u/vespara/", "GuardianBoss._textures poses (idle_01..defeated)", "assets/sprites/guardians_4r/ icons"),
    ("Guardian Pack", "kryolith_sheet", "Kryolith - The Crystal Titan",
     "large living crystal golem, heavy mineral armour, faceted luminous crystals, glow through rock fractures, indigo violet cyan",
     "12 x 6", "idle move slam shock_windup shockwave crystal_shot shield core_open hit phase defeat", "448x448", "per arena", "yes",
     "feet centre", "unchanged", "assets/sprites/guardians_4u/kryolith/", "GuardianBoss poses", "-"),
    ("Guardian Pack", "neravoss_sheet", "Neravoss - The Abyssal Leviathan",
     "long deep-water leviathan, readable serpentine body, bioluminescent fins, scales, dark blue and teal, cyan sensory organs",
     "12 x 6", "swim_idle move tail_sweep rush pressure vortex weakpoint hit phase defeat", "512x256", "per arena", "yes",
     "body centre", "unchanged (body + tail hit capsules)", "assets/sprites/guardians_4u/neravoss/", "GuardianBoss poses (underwater_only)", "-"),
    ("Guardian Pack", "aethron_sheet", "AETHRON - The Forgotten Sentinel",
     "ancient mechanical guardian, weathered alien alloy, interlocking plates, glowing energy core, cyan and violet tech",
     "9 x 6", "idle activate move beam shockwave drone_summon shield weakpoint defeat", "384x384", "per arena", "yes",
     "feet centre", "unchanged", "assets/sprites/guardians_4u/aethron/", "AethronBoss", "-"),
    ("Forest Pack", "giant_root_trees", "Giant root trees (6 variants)",
     "giant alien trees with crescent canopies, exposed roots, separate trunk / canopy / root layers, glowing stalks",
     "6 x 3 layers", "static (+ 4f canopy sway)", "256x384", "0.012", "yes (stalks)", "root centre", "trunk cylinder r 0.5-0.9",
     "assets/sprites/forest_4u/", "ForestProp + canopy fade (canopy_light)", "assets/sprites/starlit_night/*tree*.png"),
    ("Wetlands Pack", "wetland_set", "Wetland set",
     "organic shoreline pieces, glowing lily pads, reeds, mossy mud banks, stepping stones, floating spores",
     "16 x 1", "static (+ lily glow pulse)", "128x128", "0.010", "yes", "ground centre", "stepping stones box 0.8x0.3",
     "assets/sprites/wetlands_4u/", "ForestProp / FeatureBuilder4T sprites", "starlit_night/pond_lily*.png"),
    ("Crystal Pack", "highland_set", "Crystal Highlands set",
     "layered cliff faces with visible thickness, crystal spires, basalt rocks, mine entrance, mineral deposits",
     "14 x 1", "static", "192x256", "0.012", "yes", "base centre", "cliff boxes unchanged",
     "assets/sprites/crystal_4u/", "ForestProp", "starlit_night/crystal_*.png"),
    ("Underground Pack", "cave_layers_5", "Cave identity kits L-1..L-5",
     "L-1 crystal glow stone, L-2 giant roots and spores, L-3 lakes and mist flora, L-4 thermal vents dark volcanic stone, L-5 ancient machinery and vault",
     "5 x 10", "static (+ vent flicker)", "128x128", "0.011", "yes", "ground centre", "none (decor)",
     "assets/sprites/underground_4u/", "UndergroundController per-layer decor", "assets/sprites/underground_4k/*.png"),
    ("Underground Pack", "mistfall_waterfall", "Mistfall Grotto waterfall sheet",
     "cave waterfall over stepped rock strata, foam base, mist",
     "8 x 1", "loop", "128x256", "0.024", "yes", "base centre", "none (shader quad today)",
     "assets/sprites/underground_4u/", "optional replacement for shaders/waterfall_4u.gdshader", "IN GAME: shader + primitives (4U)"),
    ("Aquatic Pack", "reef_set", "Reef / abyss set",
     "alien coral-like formations, rock arches, glowing fish school, sunken machinery, aquatic ruins, oxygen vent",
     "14 x 1", "static (+ fish 6f)", "128x128", "0.011", "yes", "ground centre", "none",
     "assets/sprites/aquatic_4u/", "UnderwaterZone props + ExplorationController4T dressing", "starlit_night/uw_*.png"),
    ("Spaceship Pack", "ship_cutaway", "Ship cutaway rooms",
     "weathered hull, metal supports, industrial floor, warm interior light, pipes, cables, control panels, storage, doors, ramp, windows",
     "12 rooms", "static (+ panel blink)", "256x256 per room tile", "0.010", "yes", "room origin", "unchanged room colliders",
     "assets/sprites/ship_4u/", "SpaceshipController room visuals", "INDUSTRIAL-ART-4P.md"),
    ("Spaceship Pack", "energy_capsule_states", "Guardian Energy Capsule",
     "tri-chamber capsule: brood magenta, crystal violet, abyssal cyan; states under construction / installed / inactive / charging / active / discharging",
     "6 x 4", "state loop", "128x192", "0.010", "yes", "base centre", "unchanged",
     "assets/sprites/ship_4u/", "GuardianEnergyCapsule3D (4R) material swap", "IN GAME: 3D primitives (4R)"),
    ("Industrial Pack", "machines_states", "Machines with status lights",
     "Material Processor, Alloy Furnace, Bio Reactor, Power Unit, Storage, Battery Bank, Conveyor, Inserter, Splitter, Merger, Cargo Lift, Drone Station, Research Terminal, Vehicle Workshop, Shipyard, Solar, Crystal Generator, Turret",
     "18 x 4", "idle running no_power blocked", "128x128", "0.010", "yes (status light)", "footprint centre", "unchanged (2.5 m grid)",
     "assets/sprites/engineering_4u/", "IndustryController HD-2D sprites", "assets/sprites/engineering_4p/*.png"),
    ("UI Pack", "ui_icons_hud", "HUD + menu icon set",
     "health, food, water, energy, oxygen, companion, objective, raid, weather, build, craft, beacon, map pins",
     "16 x 1", "static", "48x48", "UI", "no", "centre", "-",
     "assets/sprites/ui_4u/", "Hud1B / MainMenuOverlay TextureRect", "-"),
    ("VFX Pack", "vfx_core", "Combat + resource VFX",
     "muzzle flashes per family, projectile trails, plasma, venom, crystal beam, arc lightning, blade slash, bubbles, ore sparks, wood chips",
     "12 x 6", "one-shot", "64x64", "0.0045-0.008", "self (additive)", "centre", "none",
     "assets/sprites/vfx_4u/", "ActionJuice / PlayerVisual (tinted by weapon colour today)", "assets/frames/fx/*.png"),
]


def main():
    lines = ["# STARLiT — Image Prompts (Phase 4U)", "",
             "Production-ready requests for the art this agent environment cannot generate (no image model here).",
             "Every entry is **PENDING ART** until delivered, imported (see `ASSET-IMPORT-4U.md`) and passed by",
             "`python3 tools/art/asset_audit_4u.py --check`. Generated by `tools/art/make_image_prompts_4u.py`.",
             "", "Shared style suffix for every prompt:", "", "> " + STYLE, ""]
    pack = ""
    for r in ROWS:
        (p, aid, name, look, layout, states, res, ps, glow, pivot, col, d, integ, ref) = r
        if p != pack:
            lines += ["## " + p, ""]
            pack = p
        fname = aid + ("_sheet.png" if "x" in layout else ".png")
        lines += [
            "### %s · `%s`" % (name, aid), "",
            "| Field | Value |", "|---|---|",
            "| Asset ID | `%s` |" % aid,
            "| Reference | %s |" % ref,
            "| Visual description | %s |" % look,
            "| Camera | oblique ~45°, three-quarter, light from upper left (moonlight) |",
            "| Sprite frame layout | %s (columns = frames, rows = states/directions) |" % layout,
            "| Animation states | %s |" % states,
            "| Resolution (per frame) | %s |" % res,
            "| Pixel scale (pixel_size) | %s |" % ps,
            "| Transparency | straight alpha, no matte, no white fringe |",
            "| Glow mask | %s (separate `*_glow.png`, same layout) |" % glow,
            "| Pivot | %s |" % pivot,
            "| Collision footprint | %s |" % col,
            "| Expected filename | `%s` |" % fname,
            "| Target directory | `%s` |" % d,
            "| Godot integration | %s |" % integ,
            "| Status | PENDING ART |", "",
            "Prompt: `%s, %s, %s frames %s, %s per frame`" % (name, look, layout, states, res), "",
        ]
    open(OUT, "w").write("\n".join(lines))
    print("wrote %s (%d assets)" % (OUT, len(ROWS)))


if __name__ == "__main__":
    main()
