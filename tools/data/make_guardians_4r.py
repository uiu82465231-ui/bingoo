#!/usr/bin/env python3
"""Deterministic data generator for STARLiT Phase 4R:
- Generates data/definitions/guardians_4r.json (12 Guardian Materials, 6 Equipment Modules,
  15 real-effect Guardian Technology recipes, Rematch tables, Guardian Energy Capsule spec,
  and 3 Guardian Exploration Clues).
- Idempotently registers the 12 Guardian Materials + 6 Equipment Modules into content_1b.json
  and resources_4j.json so Inventory, Locker, Codex and strict SaveV3 validate them natively.
"""
import json, os

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
DEFS = os.path.join(ROOT, "data", "definitions")

GUARDIAN_MATERIALS = [
    # Vespara — The Brood Sovereign
    ("brood_shard", "Brood Shard", "vespara", "rare", 20, "Concentrated biological resonance shard dropped by Vespara."),
    ("sovereign_carapace", "Sovereign Carapace", "vespara", "epic", 10, "Armored chitin plate shed by Vespara, The Brood Sovereign."),
    ("resonant_bio_tissue", "Resonant Bio Tissue", "vespara", "rare", 15, "Living bioluminescent muscle fiber harvested from Vespara."),
    ("venom_gland", "Venom Gland", "vespara", "rare", 15, "Corrosive bio-plasma sac from Vespara's brood sac."),
    # Kryolith — The Crystal Titan
    ("titan_shard", "Titan Shard", "kryolith", "rare", 20, "High-density resonant shard dropped by Kryolith."),
    ("resonant_crystal", "Resonant Crystal", "kryolith", "epic", 15, "Harmonic crystal prism tuned to Kryolith's power field."),
    ("titan_heart_fragment", "Titan Heart Fragment", "kryolith", "epic", 10, "Core crystalline fragment pulsing with seismic energy."),
    ("reinforced_mineral_plate", "Reinforced Mineral Plate", "kryolith", "rare", 15, "Compressed tectonic armor plate from Kryolith."),
    # Neravoss — The Abyssal Leviathan
    ("abyssal_shard", "Abyssal Shard", "neravoss", "rare", 20, "Deep-pressure luminescence shard dropped by Neravoss."),
    ("leviathan_scale", "Leviathan Scale", "neravoss", "epic", 15, "Hydrodynamic armored scale from Neravoss, The Abyssal Leviathan."),
    ("pressure_membrane", "Pressure Membrane", "neravoss", "rare", 15, "Flexible abyssal tissue impervious to crushing ocean depths."),
    ("abyssal_resonance_tissue", "Abyssal Resonance Tissue", "neravoss", "epic", 10, "Cryo-conductive neural tissue harvested from Neravoss."),
]

EQUIPMENT_MODULES = [
    ("mod_damage", "Overclocked Damage Module", {"ore_cyan": 3, "crystal_fragment": 2}, {"damage_mult": 0.18}, "Suit module: +18% weapon & boss damage."),
    ("mod_efficiency", "Flux Efficiency Module", {"ore_violet": 2, "battery": 2}, {"energy_save": 0.25}, "Suit module: -25% flashlight & O2 drain."),
    ("mod_mobility", "Thruster Mobility Module", {"alien_wood": 3, "lumina_sap": 2}, {"speed_mult": 0.14}, "Suit module: +14% movement speed."),
    ("mod_shield", "Kinetic Shield Module", {"steel_plate": 2, "ore_cyan": 2}, {"dmg_reduce": 0.15}, "Suit module: -15% incoming combat damage."),
    ("mod_mining", "Harmonic Mining Module", {"refined_alloy": 2, "crystal_fragment": 2}, {"mining_mult": 0.30}, "Suit module: +30% faster mining & harvesting."),
    ("mod_env", "Bio-Environment Module", {"bio_filament": 2, "lumina_sap": 2}, {"env_resist": 0.30}, "Suit module: +30% underwater O2 & hazard resistance."),
]

GUARDIAN_RECIPES = [
    # Brood Technology (Vespara)
    {"id": "brood_carapace_armor", "name": "Brood Carapace Armor", "family": "brood", "guardian": "vespara",
     "slot": "armor", "cost": {"brood_shard": 2, "sovereign_carapace": 1, "resonant_bio_tissue": 1},
     "effects": {"armor_reduce": 0.22, "bonus_hp": 3, "bio_resist": 0.35},
     "desc": "Living chitin exo-armor: -22% damage taken, +3 Max HP, 35% less spore damage (cave spore gas, Spore Bloom)."},
    {"id": "venom_pulse_weapon", "name": "Venom Pulse Rifle", "family": "brood", "guardian": "vespara",
     "slot": "weapon", "cost": {"brood_shard": 2, "venom_gland": 2},
     "effects": {"damage_bonus": 16, "dot_dps": 8, "fire_rate_mult": 1.10},
     "desc": "Bio-plasma rifle: +16 shot damage, +8/s corrosive venom burn, +10% fire rate."},
    {"id": "bio_harvester_upgrade", "name": "Bio Harvester Upgrade", "family": "brood", "guardian": "vespara",
     "slot": "tool", "cost": {"brood_shard": 1, "resonant_bio_tissue": 2},
     "effects": {"harvest_speed": 0.35, "bio_yield_bonus": 1},
     "desc": "+35% flora/wood harvesting speed and +1 bonus biological yield."},
    {"id": "companion_bio_harness", "name": "Companion Bio Harness", "family": "brood", "guardian": "vespara",
     "slot": "companion", "cost": {"brood_shard": 1, "sovereign_carapace": 1, "resonant_bio_tissue": 1},
     "effects": {"companion_damage_mult": 0.30, "companion_stamina_mult": 0.25},
     "desc": "Permanent upgrade: +30% attack for the companion that is out, +25% stamina capacity for all your companions."},
    {"id": "advanced_bio_reactor", "name": "Advanced Bio Reactor Core", "family": "brood", "guardian": "vespara",
     "slot": "industry", "cost": {"brood_shard": 2, "venom_gland": 1, "resonant_bio_tissue": 2},
     "effects": {"bio_power_bonus_pct": 25},
     "desc": "Permanent upgrade: +25% power output on all Bio-Fuel Generators."},

    # Crystal Technology (Kryolith)
    {"id": "crystal_resonance_weapon", "name": "Crystal Resonance Lance", "family": "crystal", "guardian": "kryolith",
     "slot": "weapon", "cost": {"titan_shard": 2, "resonant_crystal": 2},
     "effects": {"damage_bonus": 24, "weak_point_bonus": 0.25},
     "desc": "High-impact crystal emitter: +24 shot damage and +25% weak-point bonus."},
    {"id": "titan_guard_armor", "name": "Titan Guard Armor", "family": "crystal", "guardian": "kryolith",
     "slot": "armor", "cost": {"titan_shard": 2, "reinforced_mineral_plate": 2, "titan_heart_fragment": 1},
     "effects": {"armor_reduce": 0.32, "bonus_hp": 5, "speed_penalty": -0.05},
     "desc": "Heavy tectonic armor: -32% damage taken, +5 Max HP (-5% sprint speed trade-off)."},
    {"id": "resonance_mining_module", "name": "Resonance Mining Drill", "family": "crystal", "guardian": "kryolith",
     "slot": "tool", "cost": {"titan_shard": 2, "resonant_crystal": 1, "reinforced_mineral_plate": 1},
     "effects": {"mining_speed": 0.50},
     "desc": "+50% mining & cave wall excavation speed across all mineral tiers."},
    {"id": "crystal_power_upgrade", "name": "Crystal Grid Amplifier", "family": "crystal", "guardian": "kryolith",
     "slot": "industry", "cost": {"titan_shard": 2, "titan_heart_fragment": 1, "resonant_crystal": 1},
     "effects": {"crystal_power_bonus_pct": 25},
     "desc": "Permanent upgrade: +25% power output on Crystal Resonance Generators."},
    {"id": "advanced_energy_storage", "name": "Resonant Capacitor Array", "family": "crystal", "guardian": "kryolith",
     "slot": "industry", "cost": {"titan_shard": 2, "resonant_crystal": 2},
     "effects": {"battery_cap_bonus_pct": 25},
     "desc": "Permanent upgrade: +25% maximum capacity on industrial battery banks."},

    # Abyssal Technology (Neravoss)
    {"id": "abyssal_pressure_suit", "name": "Abyssal Pressure Suit", "family": "abyssal", "guardian": "neravoss",
     "slot": "armor", "cost": {"abyssal_shard": 2, "leviathan_scale": 2, "pressure_membrane": 1},
     "effects": {"armor_reduce": 0.25, "bonus_hp": 4, "pressure_immune": True, "swim_speed_mult": 0.25},
     "desc": "Deep-ocean exo-suit: -25% damage, +4 Max HP, full abyssal pressure immunity, +25% swim speed."},
    {"id": "tidal_pulse_weapon", "name": "Tidal Pulse Cannon", "family": "abyssal", "guardian": "neravoss",
     "slot": "weapon", "cost": {"abyssal_shard": 2, "leviathan_scale": 1, "abyssal_resonance_tissue": 1},
     "effects": {"damage_bonus": 20, "underwater_bonus": 0.35, "fire_rate_mult": 1.15},
     "desc": "Hydrodynamic pulse weapon: +20 shot damage (+35% underwater), +15% fire rate."},
    {"id": "abyssal_rebreather", "name": "Abyssal Rebreather", "family": "abyssal", "guardian": "neravoss",
     "slot": "tool", "cost": {"abyssal_shard": 1, "pressure_membrane": 2},
     "effects": {"oxygen_drain_mult": 0.50},
     "desc": "Closed-circuit deep-sea rebreather: cuts underwater & underground O2 drain by 50%."},
    {"id": "pressure_companion_gear", "name": "Abyssal Companion Suit", "family": "abyssal", "guardian": "neravoss",
     "slot": "companion", "cost": {"abyssal_shard": 1, "pressure_membrane": 1, "leviathan_scale": 1},
     "effects": {"companion_aquatic_safe": True, "companion_armor": 0.20},
     "desc": "Permanent upgrade: the companion that is out takes 20% less damage and needs no other pressure gear underwater (it still has to be able to swim); Lumen and Emberling can follow you underwater."},
    {"id": "industrial_cooling_module", "name": "Cryo-Abyssal Machine Cooler", "family": "abyssal", "guardian": "neravoss",
     "slot": "industry", "cost": {"abyssal_shard": 2, "abyssal_resonance_tissue": 2},
     "effects": {"machine_speed_bonus_pct": 15},
     "desc": "Permanent upgrade: +15% processing speed on industrial smelters & fabricators."},
]

REMATCH_LOOT = {
    "vespara": {"first_clear": {"brood_shard": 3, "sovereign_carapace": 2, "resonant_bio_tissue": 2, "venom_gland": 2},
                "rematch":     {"brood_shard": 2, "sovereign_carapace": 1, "resonant_bio_tissue": 1, "venom_gland": 1}},
    "kryolith": {"first_clear": {"titan_shard": 3, "resonant_crystal": 2, "titan_heart_fragment": 2, "reinforced_mineral_plate": 2},
                 "rematch":     {"titan_shard": 2, "resonant_crystal": 1, "titan_heart_fragment": 1, "reinforced_mineral_plate": 1}},
    "neravoss": {"first_clear": {"abyssal_shard": 3, "leviathan_scale": 2, "pressure_membrane": 2, "abyssal_resonance_tissue": 2},
                 "rematch":     {"abyssal_shard": 2, "leviathan_scale": 1, "pressure_membrane": 1, "abyssal_resonance_tissue": 1}},
}

ENERGY_CAPSULE = {
    "id": "guardian_energy_capsule",
    "name": "Guardian Energy Capsule",
    "required_guardians": ["vespara", "kryolith", "neravoss"],
    "cost": {"brood_shard": 2, "titan_shard": 2, "abyssal_shard": 2, "resonant_crystal": 1, "resonant_bio_tissue": 1, "abyssal_resonance_tissue": 1},
    "build_ms": 15000,
    "power_bonus_kw": 120,
    "energy_reserve_kj": 500,
    "desc": "Tri-chamber ship power core uniting Biological, Crystal, and Abyssal Guardian resonance (+120 kW ship power, +500 kJ reserve).",
}

GUARDIAN_CLUES = {
    "clue_vespara_web": {"guardian": "vespara", "name": "Sovereign Brood Webbing", "pos": [-11.5, 0.0, -7.0],
                         "text": "Thick magenta webbing and shed chitin lead northwest into the Brood Sanctuary. Aim for the glowing abdomen after charges!"},
    "clue_kryolith_fault": {"guardian": "kryolith", "name": "Crystalline Tectonic Fracture", "pos": [44.0, 0.0, -7.5],
                            "text": "Harmonic tremors radiate from Crystal Highlands east. Scan or shatter Kryolith's resonance shield to expose its core!"},
    "clue_neravoss_scale": {"guardian": "neravoss", "name": "Luminous Abyssal Scale", "pos": [46.0, 0.0, -64.0],
                            "text": "Bioluminescent scales drift above the Crystal Abyss. Refill O2 at the glowing Oxygen Vent while evading vortex rushes!"},
}


def main():
    out_4r = {
        "version": 1,
        "materials": [{"id": m[0], "name": m[1], "guardian": m[2], "rarity": m[3], "max_stack": m[4], "description": m[5],
                       "icon_path": f"res://assets/sprites/guardians_4r/item_{m[0]}.png"} for m in GUARDIAN_MATERIALS],
        "modules": [{"id": m[0], "name": m[1], "cost": m[2], "effects": m[3], "description": m[4],
                     "icon_path": f"res://assets/sprites/guardians_4r/item_{m[0]}.png"} for m in EQUIPMENT_MODULES],
        "guardian_recipes": GUARDIAN_RECIPES,
        "rematch_loot": REMATCH_LOOT,
        "energy_capsule": ENERGY_CAPSULE,
        "guardian_clues": GUARDIAN_CLUES,
    }
    with open(os.path.join(DEFS, "guardians_4r.json"), "w", encoding="utf-8") as f:
        json.dump(out_4r, f, indent=2)

    # Idempotently register all 12 Guardian Materials + 6 Equipment Modules in content_1b.json
    c1b_path = os.path.join(DEFS, "content_1b.json")
    with open(c1b_path, "r", encoding="utf-8") as f:
        c1b = json.load(f)
    existing_c1b = {it["id"] for it in c1b.get("items", [])}
    added_c1b = 0
    for mid, mname, _g, _r, mstack, _d in GUARDIAN_MATERIALS:
        if mid not in existing_c1b:
            c1b["items"].append({"id": mid, "name": mname, "kind": "resource", "max_stack": mstack})
            existing_c1b.add(mid)
            added_c1b += 1
    for mid, mname, _c, _e, _d in EQUIPMENT_MODULES:
        if mid not in existing_c1b:
            c1b["items"].append({"id": mid, "name": mname, "kind": "tool", "max_stack": 5})
            existing_c1b.add(mid)
            added_c1b += 1
    with open(c1b_path, "w", encoding="utf-8") as f:
        json.dump(c1b, f, indent=2)

    # Idempotently register in resources_4j.json so ResourceRegistry & Codex display them natively
    r4j_path = os.path.join(DEFS, "resources_4j.json")
    with open(r4j_path, "r", encoding="utf-8") as f:
        r4j = json.load(f)
    existing_r4j = {r["item_id"] for r in r4j.get("resources", [])}
    added_r4j = 0
    biome_map = {"vespara": "Brood Sanctuary", "kryolith": "Crystal Highlands", "neravoss": "Crystal Abyss"}
    for mid, mname, gid, rarity, mstack, desc in GUARDIAN_MATERIALS:
        if mid not in existing_r4j:
            r4j["resources"].append({
                "item_id": mid, "display_name": mname, "description": desc,
                "category": "guardian_material", "rarity": rarity, "max_stack": mstack,
                "icon_path": f"res://assets/sprites/guardians_4r/item_{mid}.png",
                "source": f"Defeat or Rematch {gid.capitalize()}",
                "biome": [biome_map[gid]], "required_tool": "combat", "required_tool_tier": 1,
                "harvest_time": 0.0, "harvest_quantity": 2, "regeneration_rule": "guardian_rematch",
                "crafting_tags": ["guardian", gid, "equipment", "energy_capsule"],
            })
            existing_r4j.add(mid)
            added_r4j += 1
    for mid, mname, _cost, _eff, desc in EQUIPMENT_MODULES:
        if mid not in existing_r4j:
            r4j["resources"].append({
                "item_id": mid, "display_name": mname, "description": desc,
                "category": "equipment_module", "rarity": "rare", "max_stack": 5,
                "icon_path": f"res://assets/sprites/guardians_4r/item_{mid}.png",
                "source": "Crafted at Workbench / Guardian Arsenal",
                "biome": ["Ship Hub"], "required_tool": "none", "required_tool_tier": 0,
                "harvest_time": 0.0, "harvest_quantity": 1, "regeneration_rule": "crafted",
                "crafting_tags": ["module", "suit_upgrade"],
            })
            existing_r4j.add(mid)
            added_r4j += 1
    with open(r4j_path, "w", encoding="utf-8") as f:
        json.dump(r4j, f, indent=2)

    print(f"Generated guardians_4r.json (+{added_c1b} content_1b items, +{added_r4j} resources_4j entries)")


if __name__ == "__main__":
    main()
