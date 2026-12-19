#!/usr/bin/env python3
"""Generates data/definitions/sandbox_4s.json for STARLiT Phase 4S:
  - 7 Distinct Weapon Families (Pulse Rifle, Plasma Shotgun, Crystal Lance, Venom Rifle, Arc Blaster, Plasma Blade, Tidal Cannon)
  - 6 Species Active Abilities & Persistent Companion Cargo Specs
  - 5 Functional Base Utility Stations & 5 Building Visual Themes
  - 4 Survival Supply Recipes
  - 4 Expedition Preparation Profiles
Idempotently registers new items in content_1b.json and resources_4j.json.
"""
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DEFS = os.path.join(ROOT, "data", "definitions")

# Phase 4W-01A: Venom / Tidal attack_interval_ms are the 240 ms Pulse chassis; their Guardian equipment fire_rate_mult
# (1.10 / 1.15 in guardians_4r.json) is applied once at runtime (218 / 209 ms). Shotgun base_damage is PER PELLET (15 x 5; 4W-05B: 13 -> 15, Venom 38 -> 26, Tidal 42 -> 25).
WEAPONS = [
    {
        "weapon_id": "pulse_rifle",
        "weapon_family": "pulse_rifle",
        "name": "Pulse Rifle",
        "base_damage": 24,
        "attack_interval_ms": 240,
        "range": 14.0,
        "projectile_speed": 36.0,
        "energy_cost": 1,
        "attack_pattern": "hitscan",
        "pellets": 1,
        "falloff_start": 14.0,
        "chain_hops": 0,
        "chain_decay": 0.0,
        "weak_point_multiplier": 1.25,
        "armor_penetration": 0.0,
        "environment_bonus": "none",
        "status_effect": "none",
        "starter": True,
        "guardian_req": "",
        "craft_cost": {},
        "color": [0.35, 0.92, 1.0],
        "icon_path": "res://assets/sprites/sandbox_4s/item_pulse_rifle.png",
        "desc": "Balanced mid-range starter energy rifle with steady sustained fire.",
    },
    {
        "weapon_id": "plasma_shotgun",
        "weapon_family": "plasma_shotgun",
        "name": "Plasma Shotgun",
        "base_damage": 15,
        "attack_interval_ms": 580,
        "range": 7.5,
        "projectile_speed": 28.0,
        "energy_cost": 2,
        "attack_pattern": "cone_spread",
        "pellets": 5,
        "falloff_start": 4.2,
        "chain_hops": 0,
        "chain_decay": 0.0,
        "weak_point_multiplier": 1.15,
        "armor_penetration": 0.10,
        "environment_bonus": "close_quarters",
        "status_effect": "none",
        "starter": False,
        "guardian_req": "",
        "craft_cost": {"steel_plate": 2, "ore_cyan": 3, "battery": 1},
        "color": [1.0, 0.58, 0.25],
        "icon_path": "res://assets/sprites/sandbox_4s/item_plasma_shotgun.png",
        "desc": "5-pellet close-quarters plasma spread: strongest up close, falls off fast with distance (no knockback).",
    },
    {
        "weapon_id": "crystal_resonance_weapon",
        "weapon_family": "precision_beam",
        "name": "Crystal Resonance Lance",
        "base_damage": 48,
        "attack_interval_ms": 460,
        "range": 19.0,
        "projectile_speed": 54.0,
        "energy_cost": 3,
        "attack_pattern": "beam",
        "pellets": 1,
        "falloff_start": 19.0,
        "chain_hops": 0,
        "chain_decay": 0.0,
        "weak_point_multiplier": 1.65,
        "armor_penetration": 0.40,
        "environment_bonus": "weak_point",
        "status_effect": "armor_pierce",
        "starter": False,
        "guardian_req": "kryolith",
        "craft_cost": {"titan_shard": 2, "resonant_crystal": 2},
        "color": [0.74, 0.46, 1.0],
        "icon_path": "res://assets/sprites/sandbox_4s/item_crystal_resonance_weapon.png",
        "desc": "Long-range precision crystal beam with 40% armor penetration and +65% weak-point multiplier.",
    },
    {
        "weapon_id": "venom_pulse_weapon",
        "weapon_family": "venom_rifle",
        "name": "Venom Pulse Rifle",
        "base_damage": 26,
        "attack_interval_ms": 240,
        "range": 14.5,
        "projectile_speed": 38.0,
        "energy_cost": 2,
        "attack_pattern": "venom_dot",
        "pellets": 1,
        "falloff_start": 14.5,
        "chain_hops": 0,
        "chain_decay": 0.0,
        "weak_point_multiplier": 1.25,
        "armor_penetration": 0.15,
        "environment_bonus": "biological",
        "status_effect": "venom_dot_8dps_3s",
        "starter": False,
        "guardian_req": "vespara",
        "craft_cost": {"brood_shard": 2, "venom_gland": 2},
        "color": [0.60, 1.0, 0.38],
        "icon_path": "res://assets/sprites/sandbox_4s/item_venom_pulse_weapon.png",
        "desc": "Rapid bio-plasma rifle: hits on hostile creatures and Guardians apply a corrosive 8/s Venom burn for 3 s (refreshes, never stacks).",
    },
    {
        "weapon_id": "arc_blaster",
        "weapon_family": "arc_blaster",
        "name": "Arc Blaster",
        "base_damage": 26,
        "attack_interval_ms": 340,
        "range": 13.0,
        "projectile_speed": 42.0,
        "energy_cost": 2,
        "attack_pattern": "chain_arc",
        "pellets": 1,
        "falloff_start": 13.0,
        "chain_hops": 2,
        "chain_decay": 0.25,
        "weak_point_multiplier": 1.15,
        "armor_penetration": 0.20,
        "environment_bonus": "crowd_control",
        "status_effect": "chain_lightning",
        "starter": False,
        "guardian_req": "",
        "craft_cost": {"ore_violet": 3, "crystal_fragment": 2, "battery": 2},
        "color": [0.42, 0.84, 1.0],
        "icon_path": "res://assets/sprites/sandbox_4s/item_arc_blaster.png",
        "desc": "Chains electric arcs to up to 2 nearby hostile targets (-25% per hop); never hits allies.",
    },
    {
        "weapon_id": "plasma_blade",
        "weapon_family": "plasma_blade",
        "name": "Plasma Blade",
        "base_damage": 36,
        "attack_interval_ms": 280,
        "range": 3.4,
        "projectile_speed": 0.0,
        "energy_cost": 0,
        "attack_pattern": "melee_arc",
        "pellets": 1,
        "falloff_start": 3.4,
        "chain_hops": 0,
        "chain_decay": 0.0,
        "weak_point_multiplier": 1.40,
        "armor_penetration": 0.30,
        "environment_bonus": "melee_dash",
        "status_effect": "cleave_120deg",
        "starter": False,
        "guardian_req": "",
        "craft_cost": {"refined_alloy": 2, "ore_cyan": 2, "lumina_sap": 1},
        "color": [0.35, 1.0, 0.88],
        "icon_path": "res://assets/sprites/sandbox_4s/item_plasma_blade.png",
        "desc": "Zero-energy 120-degree melee plasma sweep with fast recovery; pairs cleanly with Dash.",
    },
    {
        "weapon_id": "tidal_pulse_weapon",
        "weapon_family": "tidal_cannon",
        "name": "Tidal Pulse Cannon",
        "base_damage": 25,
        "attack_interval_ms": 240,
        "range": 15.0,
        "projectile_speed": 40.0,
        "energy_cost": 2,
        "attack_pattern": "hydro_pulse",
        "pellets": 1,
        "falloff_start": 15.0,
        "chain_hops": 0,
        "chain_decay": 0.0,
        "weak_point_multiplier": 1.30,
        "armor_penetration": 0.25,
        "environment_bonus": "underwater_35pct",
        "status_effect": "hydro_surge",
        "starter": False,
        "guardian_req": "neravoss",
        "craft_cost": {"abyssal_shard": 2, "leviathan_scale": 1, "abyssal_resonance_tissue": 1},
        "color": [0.28, 0.94, 1.0],
        "icon_path": "res://assets/sprites/sandbox_4s/item_tidal_pulse_weapon.png",
        "desc": "Hydrodynamic Guardian pulse cannon: rapid cadence on land, +35% damage while diving.",
    },
]

CREATURE_UTILITIES = {
    "moss_shellback": {
        "ability_id": "shell_bulwark",
        "name": "Shell Bulwark",
        "cooldown_ms": 18000,
        "range_m": 6.0,
        "cargo_slots": 6,
        "effect": "shield_reduce_25pct_8s",
        "desc": "Grants temporary +25% shell damage shield (8s) and carries 6 cargo stacks.",
    },
    "prism_crawler": {
        "ability_id": "crystal_sonar",
        "name": "Crystal Ore Sonar",
        "cooldown_ms": 14000,
        "range_m": 22.0,
        "cargo_slots": 4,
        "effect": "detect_ore_nodes",
        "desc": "Pings nearby unharvested mineral veins and crystal deposits on the same layer.",
    },
    "root_weaver": {
        "ability_id": "flora_pulse",
        "name": "Root Flora Pulse",
        "cooldown_ms": 15000,
        "range_m": 18.0,
        "cargo_slots": 4,
        "effect": "detect_flora_nodes",
        "desc": "Locates nearby harvestable alien flora and boosts botanical gathering.",
    },
    "lantern_stalker": {
        "ability_id": "abyss_flare",
        "name": "Lantern Cave Flare",
        "cooldown_ms": 16000,
        "range_m": 20.0,
        "cargo_slots": 4,
        "effect": "illuminate_and_reveal_hazards",
        "desc": "Illuminates dark cave corridors and highlights nearby hostile creatures.",
    },
    "hollow_grazer": {
        "ability_id": "pack_surge",
        "name": "Expedition Pack Surge",
        "cooldown_ms": 16000,
        "range_m": 8.0,
        "cargo_slots": 8,
        "effect": "mount_speed_and_cargo",
        "desc": "High-capacity 8-slot pack mount with temporary sprint/mount speed surge.",
    },
    "shard_strider": {
        "ability_id": "hunter_mark",
        "name": "Strider Hunter Mark",
        "cooldown_ms": 14000,
        "range_m": 24.0,
        "cargo_slots": 4,
        "effect": "detect_enemies_and_boost_crit",
        "desc": "Tracks nearby enemies/Guardians and boosts next combat strike.",
    },
}

BASE_UTILITIES = [
    {
        "id": "expedition_supply_station",
        "name": "Expedition Supply Station",
        "category": "expedition_camp",
        "cost": {"alien_wood": 3, "steel_plate": 1},
        "power_w": 0,
        "storage_slots": 8,
        "desc": "Field camp crate: stores up to 8 stacks of raw materials that nearby crafting can use.",
        "icon_path": "res://assets/sprites/sandbox_4s/item_expedition_supply_station.png",
    },
    {
        "id": "equipment_rack",
        "name": "Equipment & Loadout Rack",
        "category": "expedition_camp",
        "cost": {"steel_plate": 2, "ore_cyan": 1},
        "power_w": 0,
        "storage_slots": 6,
        "desc": "Opens your Loadout Presets in the field for 1-click switching.",
        "icon_path": "res://assets/sprites/sandbox_4s/item_equipment_rack.png",
    },
    {
        "id": "repair_terminal",
        "name": "Field Repair Terminal",
        "category": "industrial_base",
        "cost": {"refined_alloy": 2, "battery": 1},
        "power_w": 5,
        "storage_slots": 0,
        "desc": "Recharges weapon energy and applies a Repair Kit to a damaged defense within 10 m.",
        "icon_path": "res://assets/sprites/sandbox_4s/item_repair_terminal.png",
    },
    {
        "id": "exploration_beacon",
        "name": "Exploration Waypoint Beacon",
        "category": "expedition_camp",
        "cost": {"ore_violet": 1, "crystal_fragment": 1},
        "power_w": 0,
        "storage_slots": 0,
        "desc": "Places a persistent compass & minimap waypoint marker for safe return navigation.",
        "icon_path": "res://assets/sprites/sandbox_4s/item_exploration_beacon.png",
    },
    {
        "id": "guardian_trophy_display",
        "name": "Guardian Trophy Display",
        "category": "research_outpost",
        "cost": {"steel_plate": 2, "crystal_fragment": 2},
        "power_w": 0,
        "storage_slots": 0,
        "desc": "Shows which Planet Guardians you have attuned (Vespara, Kryolith, Neravoss).",
        "icon_path": "res://assets/sprites/sandbox_4s/item_guardian_trophy_display.png",
    },
]

BASE_THEMES = [
    {"id": "industrial_metal", "name": "Industrial Metal", "tint": [0.76, 0.80, 0.86]},
    {"id": "reinforced_alloy", "name": "Reinforced Alloy", "tint": [0.58, 0.66, 0.78]},
    {"id": "dark_composite", "name": "Dark Explorer Composite", "tint": [0.34, 0.40, 0.52]},
    {"id": "biolum_crystal", "name": "Bioluminescent Crystal", "tint": [0.58, 0.88, 1.0]},
    {"id": "warm_nav", "name": "Warm Navigation Amber", "tint": [1.0, 0.82, 0.52]},
]

SUPPLIES = [
    {
        "id": "restorative_broth",
        "name": "Restorative Broth",
        "cost": {"lumina_sap": 1, "bio_filament": 1},
        "effects": {"heal_hp": 3, "food": 25.0, "water": 15.0},
        "max_stack": 10,
        "icon_path": "res://assets/sprites/sandbox_4s/item_restorative_broth.png",
        "desc": "Warm bioluminescent broth: restores +3 HP, +25 Food, +15 Water.",
    },
    {
        "id": "mineral_drink",
        "name": "Mineral Electrolyte Drink",
        "cost": {"crystal_fragment": 1, "lumina_sap": 1},
        "effects": {"water": 40.0, "stamina_boost_s": 20.0},
        "max_stack": 10,
        "icon_path": "res://assets/sprites/sandbox_4s/item_mineral_drink.png",
        "desc": "Crisp mineral infusion: restores +40 Water.",
    },
    {
        "id": "abyssal_supply_pack",
        "name": "Abyssal Dive Supply Pack",
        "cost": {"bio_filament": 1, "ore_cyan": 1},
        "effects": {"oxygen": 60.0, "heal_hp": 1},
        "max_stack": 8,
        "icon_path": "res://assets/sprites/sandbox_4s/item_abyssal_supply_pack.png",
        "desc": "Emergency dive kit: restores +60 Oxygen and +1 HP underwater or in caves.",
    },
    {
        "id": "companion_feed_pack",
        "name": "Companion Nutrient Pack",
        "cost": {"alien_wood": 1, "lumina_sap": 1},
        "effects": {"companion_heal": 40, "companion_bond": 10},
        "max_stack": 12,
        "icon_path": "res://assets/sprites/sandbox_4s/item_companion_feed_pack.png",
        "desc": "High-energy treat that heals active companion HP and strengthens Bond.",
    },
]

EXPEDITION_PROFILES = [
    {
        "id": "forest",
        "name": "Forest Expedition",
        "checks": ["has_weapon", "has_food_or_broth", "has_flashlight_charge"],
        "hazards": "Spore clouds, nocturnal predators, territorial wildlife.",
    },
    {
        "id": "underground",
        "name": "Underground Cave Expedition",
        "checks": ["has_weapon", "has_mining_upgrade", "has_oxygen_supply"],
        "hazards": "Low light, deep mineral walls, toxic subterranean pockets.",
    },
    {
        "id": "underwater",
        "name": "Underwater Abyss Expedition",
        "checks": ["has_underwater_gear", "has_oxygen_supply", "has_weapon"],
        "hazards": "Crushing depth pressure (>12m without suit), oxygen drain, Neravoss.",
    },
    {
        "id": "guardian",
        "name": "Guardian Boss Encounter",
        "checks": ["has_weapon", "has_healing_supply", "has_suit_module_or_armor"],
        "hazards": "Multi-phase telegraphed attacks; bring mobility/damage modules and healing.",
    },
]


# Phase 4W-04: items found or bought (not crafted in the Armory) that the Quickbar / Inventory can use.
CONSUMABLES = [
    {
        "id": "medpatch",
        "name": "Medpatch",
        "effects": {"heal_hp": 2},
        "desc": "Healer's patch: restores +2 HP at once. Use it from [I] Inventory or the Quickbar. Not usable while down or at full HP.",
    },
]


def main():
    out_4s = {
        "version": 1,
        "nearby_storage_radius_m": 18.0,
        "quickbar_slots": 6,
        "loadout_slots": 3,
        "craft_history_max": 12,
        "weapons": WEAPONS,
        "creature_utilities": CREATURE_UTILITIES,
        "base_utilities": BASE_UTILITIES,
        "base_themes": BASE_THEMES,
        "supplies": SUPPLIES,
        "consumables": CONSUMABLES,
        "expedition_profiles": EXPEDITION_PROFILES,
    }
    with open(os.path.join(DEFS, "sandbox_4s.json"), "w", encoding="utf-8") as f:
        json.dump(out_4s, f, indent=2)

    # Idempotently register new supplies & craftable weapons in content_1b.json
    c1b_path = os.path.join(DEFS, "content_1b.json")
    with open(c1b_path, "r", encoding="utf-8") as f:
        c1b = json.load(f)
    existing_c1b = {it["id"] for it in c1b.get("items", [])}
    added_c1b = 0
    for s in SUPPLIES:
        if s["id"] not in existing_c1b:
            c1b["items"].append({"id": s["id"], "name": s["name"], "kind": "consumable", "max_stack": s["max_stack"]})
            existing_c1b.add(s["id"])
            added_c1b += 1
    for w in WEAPONS:
        if w["weapon_id"] not in existing_c1b:
            c1b["items"].append({"id": w["weapon_id"], "name": w["name"], "kind": "tool", "max_stack": 1})
            existing_c1b.add(w["weapon_id"])
            added_c1b += 1
    with open(c1b_path, "w", encoding="utf-8") as f:
        json.dump(c1b, f, indent=2)

    # Idempotently register in resources_4j.json (biome ALWAYS as Array!)
    r4j_path = os.path.join(DEFS, "resources_4j.json")
    with open(r4j_path, "r", encoding="utf-8") as f:
        r4j = json.load(f)
    existing_r4j = {r["item_id"] for r in r4j.get("resources", [])}
    added_r4j = 0
    for s in SUPPLIES:
        if s["id"] not in existing_r4j:
            r4j["resources"].append({
                "item_id": s["id"], "display_name": s["name"], "description": s["desc"],
                "category": "survival_supply", "rarity": "uncommon", "max_stack": s["max_stack"],
                "icon_path": s["icon_path"], "source": "Crafted or Purchased Supply",
                "biome": ["Ship Hub", "Field Camp"], "required_tool": "none", "required_tool_tier": 0,
                "harvest_time": 0.0, "harvest_quantity": 1, "regeneration_rule": "crafted",
                "crafting_tags": ["supply", "survival"],
            })
            existing_r4j.add(s["id"])
            added_r4j += 1
    for w in WEAPONS:
        if w["weapon_id"] not in existing_r4j:
            r4j["resources"].append({
                "item_id": w["weapon_id"], "display_name": w["name"], "description": w["desc"],
                "category": "weapon", "rarity": "epic" if w["guardian_req"] else "rare", "max_stack": 1,
                "icon_path": w["icon_path"], "source": "Armory / Guardian Forge",
                "biome": ["Ship Hub"], "required_tool": "none", "required_tool_tier": 0,
                "harvest_time": 0.0, "harvest_quantity": 1, "regeneration_rule": "crafted",
                "crafting_tags": ["weapon", w["weapon_family"]],
            })
            existing_r4j.add(w["weapon_id"])
            added_r4j += 1
    with open(r4j_path, "w", encoding="utf-8") as f:
        json.dump(r4j, f, indent=2)

    print(f"Generated sandbox_4s.json (+{added_c1b} content_1b items, +{added_r4j} resources_4j entries)")


if __name__ == "__main__":
    main()
