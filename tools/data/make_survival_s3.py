#!/usr/bin/env python3
"""Sprint 3 data: Living Survival Loop (farming, water, cooking) + expanded alien fauna.

Writes data/definitions/survival_s3.json (the source the game reads) and cross-registers the new items,
recipes, station, resources, creature loot, base utilities and consumables into the existing definition
files, idempotently (ids owned by Sprint 3 are removed and re-added in a fixed order):

    content_1b.json   items, station `field_stove`, 9 cooking recipes + 3 crafting recipes
    resources_4j.json resources (icons in assets/sprites/survival_s3), recipe categories
    sandbox_4s.json   3 base utilities (farm_plot, rain_collector, field_stove) and the usable meals

Run from the project root (after tools/art/paint_survival_s3.py):  python3 tools/data/make_survival_s3.py
"""
import json
import os
from collections import OrderedDict

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEF = os.path.join(ROOT, "data", "definitions")
ICON = "res://assets/sprites/survival_s3/icon_%s.png"
UICON = "res://assets/sprites/survival_s3/util_%s.png"

# ---------------------------------------------------------------------------------------------- items
# id, name, kind, stack, category, rarity, source, biome, description
ITEMS = [
    ("seed_sungrain", "Sungrain Seed", "resource", 10, "botanical", "common", "Forage flora and fruit plants; Farm Plots", ["giant_root_forest", "landing_clearing"], "Warm golden grain seed. Plant it in a watered Farm Plot."),
    ("seed_glowroot", "Glowroot Seed", "resource", 10, "botanical", "common", "Forage glow flora; Farm Plots", ["biolum_wetlands", "giant_root_forest"], "Bioluminescent tuber seed. Grows fast in damp soil."),
    ("seed_dewberry", "Dewberry Seed", "resource", 10, "botanical", "common", "Forage fruit plants; Farm Plots", ["biolum_wetlands", "landing_clearing"], "Thirsty blue berry seed. Needs frequent watering."),
    ("seed_emberpepper", "Emberpepper Seed", "resource", 10, "botanical", "uncommon", "Forage wetland pollen plants; Farm Plots", ["crystal_highlands", "biolum_wetlands"], "Fiery pepper seed. Tolerates dry soil."),
    ("seed_starleaf", "Starleaf Seed", "resource", 10, "botanical", "uncommon", "Forage lumina trees; Farm Plots", ["giant_root_forest", "crystal_highlands"], "Star-shaped leaf seed for calming tea."),
    ("sungrain", "Sungrain", "resource", 10, "botanical", "common", "Farm Plots (Sungrain)", ["base_outpost"], "Sweet golden grain. A staple for meals and rations."),
    ("glowroot", "Glowroot", "resource", 10, "botanical", "common", "Farm Plots (Glowroot)", ["base_outpost"], "Glowing root vegetable, rich and earthy."),
    ("dewberry", "Dewberry", "resource", 10, "botanical", "common", "Farm Plots (Dewberry)", ["base_outpost"], "Juicy blue berries that hold a lot of water."),
    ("emberpepper", "Emberpepper", "resource", 10, "botanical", "uncommon", "Farm Plots (Emberpepper)", ["base_outpost"], "Hot red pepper. Gives meals a warming kick."),
    ("starleaf", "Starleaf", "resource", 10, "botanical", "uncommon", "Farm Plots (Starleaf)", ["base_outpost"], "Fragrant star-shaped leaves for tea."),
    ("water_raw", "Raw Water", "resource", 6, "survival_supply", "common", "Ponds, streams, wetland shores; Rain Collector", ["biolum_wetlands", "landing_clearing", "base_outpost"], "Untreated alien water. Boil it at a stove, or drink it for a little hydration and a short sickness."),
    ("alien_meat_raw", "Raw Alien Meat", "resource", 8, "xenobiology", "common", "Hostile and grazing fauna", ["giant_root_forest", "crystal_highlands", "biolum_wetlands"], "Fresh meat from alien fauna. Cook it before you eat it."),
    ("alien_hide", "Alien Hide", "resource", 6, "xenobiology", "common", "Razorback Hounds, Carapace Chargers, Mossback Striders", ["giant_root_forest", "crystal_highlands"], "Tough hide. Feeds companion food and crafting."),
    ("alien_venom_gland", "Spitter Venom Gland", "resource", 6, "xenobiology", "uncommon", "Spore Spitters", ["biolum_wetlands"], "Toxic gland from a Spore Spitter. Brewed into antitoxin."),
    ("bio_core", "Bioluminescent Core", "resource", 6, "xenobiology", "rare", "Umbra Stalkers (night)", ["giant_root_forest", "biolum_wetlands"], "A glowing core that still holds charge. Fuel for power cells."),
    ("grilled_skewer", "Grilled Alien Skewer", "consumable", 10, "survival_supply", "common", "Field Stove", ["base_outpost"], "Hot skewer of alien meat and pepper."),
    ("glowroot_stew", "Glowroot Stew", "consumable", 10, "survival_supply", "common", "Field Stove", ["base_outpost"], "Thick stew that fills you up and quickens your step."),
    ("dewberry_tonic", "Dewberry Tonic", "consumable", 10, "survival_supply", "common", "Field Stove", ["base_outpost"], "Cool sweet tonic. Restores a lot of water."),
    ("emberpepper_curry", "Emberpepper Curry", "consumable", 10, "survival_supply", "uncommon", "Field Stove", ["base_outpost"], "A fiery curry that hardens you against hits."),
    ("hearty_broth", "Hearty Broth", "consumable", 10, "survival_supply", "common", "Field Stove", ["base_outpost"], "Warm broth: food, water and a little healing."),
    ("starleaf_tea", "Starleaf Tea", "consumable", 10, "survival_supply", "uncommon", "Field Stove", ["base_outpost"], "Calming tea. Quenches thirst and lightens your feet."),
    ("mossback_roast", "Mossback Roast", "consumable", 10, "survival_supply", "uncommon", "Field Stove", ["base_outpost"], "Slow roast of rich mossback meat. The best meal on the planet."),
    ("antitoxin_draught", "Antitoxin Draught", "consumable", 10, "survival_supply", "uncommon", "Ship cargo locker (craft)", ["base_outpost"], "Cures water sickness and shields you from toxins for a while."),
]

CROPS = OrderedDict([
    ("sungrain", dict(name="Sungrain", seed="seed_sungrain", produce="sungrain", grow_ms=90000, water_hold_ms=150000, dry_rate_pm=250,
                      yield_n=3, seed_return=1, color=[0.96, 0.74, 0.20])),
    ("glowroot", dict(name="Glowroot", seed="seed_glowroot", produce="glowroot", grow_ms=75000, water_hold_ms=100000, dry_rate_pm=0,
                      yield_n=2, seed_return=1, color=[0.33, 0.86, 0.77])),
    ("dewberry", dict(name="Dewberry", seed="seed_dewberry", produce="dewberry", grow_ms=105000, water_hold_ms=60000, dry_rate_pm=0,
                      yield_n=3, seed_return=1, color=[0.28, 0.46, 0.94])),
    ("emberpepper", dict(name="Emberpepper", seed="seed_emberpepper", produce="emberpepper", grow_ms=135000, water_hold_ms=150000, dry_rate_pm=350,
                         yield_n=2, seed_return=1, color=[0.92, 0.26, 0.17])),
    ("starleaf", dict(name="Starleaf", seed="seed_starleaf", produce="starleaf", grow_ms=165000, water_hold_ms=90000, dry_rate_pm=0,
                      yield_n=2, seed_return=1, color=[0.46, 0.88, 0.58])),
])

# harvested item -> wild seeds (deterministic roll per harvest): foraging the overworld gives seeds
WILD_SEEDS = OrderedDict([
    ("fruit_forest", ["seed_dewberry", "seed_sungrain"]),
    ("bio_filament", ["seed_glowroot"]),
    ("lumina_sap", ["seed_starleaf"]),
    ("wetland_pollen", ["seed_emberpepper"]),
    ("spore_dust", ["seed_emberpepper", "seed_glowroot"]),
])

# id, name, inputs, output id, count, effects (usable) ; station field_stove
COOKING = [
    ("cook_purified_water", "Purified Water", {"water_raw": 1}, "water_clean", 1, None),
    ("cook_trail_ration", "Trail Ration", {"sungrain": 1, "dewberry": 1}, "trail_ration", 1, None),
    ("cook_grilled_skewer", "Grilled Alien Skewer", {"alien_meat_raw": 1, "emberpepper": 1}, "grilled_skewer", 1,
     {"food": 45.0, "heal_hp": 1}),
    ("cook_glowroot_stew", "Glowroot Stew", {"glowroot": 2, "water_clean": 1}, "glowroot_stew", 1,
     {"food": 35.0, "water": 20.0, "buff": {"id": "swift", "ms": 60000}}),
    ("cook_dewberry_tonic", "Dewberry Tonic", {"dewberry": 2, "water_clean": 1}, "dewberry_tonic", 1,
     {"water": 50.0, "heal_hp": 1}),
    ("cook_emberpepper_curry", "Emberpepper Curry", {"emberpepper": 1, "alien_meat_raw": 1, "sungrain": 1}, "emberpepper_curry", 1,
     {"food": 55.0, "heal_hp": 2, "buff": {"id": "hardened", "ms": 90000}}),
    ("cook_hearty_broth", "Hearty Broth", {"alien_meat_raw": 1, "glowroot": 1, "water_clean": 1}, "hearty_broth", 1,
     {"food": 40.0, "water": 25.0, "heal_hp": 2}),
    ("cook_starleaf_tea", "Starleaf Tea", {"starleaf": 2, "water_clean": 1}, "starleaf_tea", 1,
     {"water": 35.0, "buff": {"id": "swift", "ms": 90000}}),
    ("cook_mossback_roast", "Mossback Roast", {"alien_meat_raw": 2, "sungrain": 1}, "mossback_roast", 1,
     {"food": 70.0, "heal_hp": 2, "buff": {"id": "hardened", "ms": 60000}}),
]
# crafting at the ship cargo locker: wildlife drops feed crafting
CRAFTING = [
    ("craft_antitoxin_draught", {"alien_venom_gland": 1, "dewberry": 1}, "antitoxin_draught", 1),
    ("craft_core_cell", {"bio_core": 1, "ore_cyan": 1}, "battery", 2),
    ("craft_hide_feed", {"alien_hide": 1, "sungrain": 1}, "creature_feed_pellet", 3),
]
EXTRA_USABLE = OrderedDict([
    ("water_clean", {"name": "Purified Water", "effects": {"water": 60.0}, "desc": "Boiled, clean water: restores +60 Water with no side effects."}),
    ("water_raw", {"name": "Raw Water", "effects": {"water": 22.0, "sick_ms": 25000},
                   "desc": "Untreated water: +22 Water, but a short water sickness (you get hungry and thirsty faster). Boil it at a stove."}),
    ("antitoxin_draught", {"name": "Antitoxin Draught", "effects": {"cure_sick": True, "buff": {"id": "ward", "ms": 60000}},
                           "desc": "Cures water sickness and cuts damage for a minute."}),
])

BUFFS = OrderedDict([
    ("swift", {"name": "Swift", "speed_mult": 1.12, "desc": "+12% move speed"}),
    ("hardened", {"name": "Hardened", "defense": 0.20, "desc": "-20% damage taken"}),
    ("ward", {"name": "Ward", "defense": 0.25, "desc": "-25% damage taken"}),
])

UTILITIES = [
    ("farm_plot", "Farm Plot", {"alien_wood": 1, "bio_filament": 1}, "crop_plot",
     "Soil plot: plant a seed, water it, wait for it to ripen, harvest and replant. Rain waters it for you."),
    ("rain_collector", "Dew & Rain Collector", {"alien_wood": 2, "crystal_fragment": 1}, "water_station",
     "Collects Raw Water from dew over time (much faster in rain). Empty it with [E]."),
    ("field_stove", "Field Stove", {"basalt_core": 1, "alien_wood": 1}, "cooking_station",
     "A campfire stove: boil water and cook meals with farmed crops, meat and purified water."),
]

# ---------------------------------------------------------------------------------------------- fauna
SPR = "res://assets/sprites/"


def sprite(path, height_m, tint, glow=None):
    """Pixel size and ground offset come from the source image's real opaque bounds."""
    im = Image.open(os.path.join(ROOT, path.replace("res://", "")))
    bb = im.getbbox()
    w, h = im.size
    px = round(height_m / float(bb[3] - bb[1]), 5)
    ground = round((bb[3] - h / 2.0) * px, 4)   # centre of the canvas above the foot of the opaque art
    return {"path": path, "pixel_size": px, "ground_offset_m": ground, "tint": tint, "size_px": [w, h],
            "face_flip": False, "glow": glow}


FAUNA = OrderedDict([
    ("razorback_hound", dict(
        name="Razorback Hound", role="hostile_melee", temperament="hostile",
        desc="Fast forest hunter. It crouches, then lunges.",
        biomes=["giant_root_forest", "crystal_highlands"], weight=3, hp=6, speed=2.4, chase_speed=5.0,
        aggro_m=11.0, leash_m=18.0, hit_radius=0.55, hit_height=1.0,
        attack=dict(kind="lunge", damage=1, range=1.5, telegraph_s=0.45, cooldown_s=1.7, lunge_m=3.4, lunge_s=0.22, recover_s=0.6, knockback=5.0),
        drops=[dict(item_id="alien_meat_raw", count=1, chance=1.0), dict(item_id="alien_hide", count=1, chance=0.25)],
        pack=None, night=dict(aggro_mult=1.0, active_day=True),
        sprite=sprite(SPR + "companions_4l2/blade_strider.png", 1.05, [1.0, 0.62, 0.52, 1.0]))),
    ("spore_spitter", dict(
        name="Spore Spitter", role="hostile_ranged", temperament="hostile",
        desc="Wetland alien that spits slow toxic spore bolts from mid range.",
        biomes=["biolum_wetlands"], weight=3, hp=5, speed=1.6, chase_speed=2.6,
        aggro_m=12.0, leash_m=16.0, hit_radius=0.5, hit_height=1.0,
        attack=dict(kind="spit", damage=1, range=9.0, keep_m=6.0, telegraph_s=0.7, cooldown_s=2.4, bolt_speed=8.0, bolt_life_s=1.7, bolt_radius=0.55, recover_s=0.5, knockback=2.0),
        drops=[dict(item_id="alien_venom_gland", count=1, chance=1.0), dict(item_id="alien_meat_raw", count=1, chance=0.25)],
        pack=None, night=dict(aggro_mult=1.0, active_day=True),
        sprite=sprite(SPR + "companions_4l2/thorn_weaver.png", 1.0, [0.74, 1.0, 0.55, 1.0]))),
    ("carapace_charger", dict(
        name="Carapace Charger", role="hostile_bruiser", temperament="hostile",
        desc="Armored highland brute. It paws the ground, then charges in a straight line.",
        biomes=["crystal_highlands"], weight=2, hp=14, speed=1.5, chase_speed=2.4,
        aggro_m=10.0, leash_m=16.0, hit_radius=0.8, hit_height=1.3,
        attack=dict(kind="charge", damage=2, range=7.0, telegraph_s=0.95, cooldown_s=3.2, charge_speed=9.0, charge_s=0.65, hit_m=1.1, recover_s=1.4, knockback=7.5),
        drops=[dict(item_id="chitin_plate", count=1, chance=1.0), dict(item_id="alien_meat_raw", count=1, chance=0.25), dict(item_id="alien_hide", count=1, chance=0.25)],
        pack=None, night=dict(aggro_mult=1.0, active_day=True),
        sprite=sprite(SPR + "companions_4l2/armored_shellback.png", 1.5, [1.0, 0.72, 0.5, 1.0]))),
    ("umbra_stalker", dict(
        name="Umbra Stalker", role="nocturnal_predator", temperament="hostile",
        desc="A night predator. By day it keeps its distance; after dark it hunts hard.",
        biomes=["giant_root_forest", "biolum_wetlands"], weight=2, hp=8, speed=2.2, chase_speed=4.4,
        aggro_m=12.0, leash_m=20.0, hit_radius=0.6, hit_height=1.0,
        attack=dict(kind="melee", damage=1, range=1.7, telegraph_s=0.4, cooldown_s=1.5, recover_s=0.5, knockback=3.5, night_damage=2),
        drops=[dict(item_id="bio_core", count=1, chance=1.0), dict(item_id="alien_meat_raw", count=1, chance=0.25)],
        pack=None, night=dict(aggro_mult=1.5, day_aggro_mult=0.3, active_day=True, night_cooldown_mult=0.75),
        sprite=sprite(SPR + "companions_4l2/luminous_hunter.png", 1.0, [0.62, 0.5, 1.0, 1.0], glow=[0.5, 0.4, 1.0, 0.45]))),
    ("chitin_skitterer", dict(
        name="Chitin Skitterer", role="hostile_pack", temperament="hostile",
        desc="Small chitinous scuttlers that hunt in packs of two or three.",
        biomes=["giant_root_forest", "crystal_highlands", "biolum_wetlands"], weight=3, hp=3, speed=2.6, chase_speed=3.8,
        aggro_m=9.0, leash_m=15.0, hit_radius=0.45, hit_height=0.7,
        attack=dict(kind="melee", damage=1, range=1.2, telegraph_s=0.35, cooldown_s=1.4, recover_s=0.4, knockback=2.5),
        drops=[dict(item_id="chitin_plate", count=1, chance=1.0), dict(item_id="alien_meat_raw", count=1, chance=0.25)],
        pack=dict(min=2, max=3, alert_m=14.0), night=dict(aggro_mult=1.0, active_day=True),
        sprite=sprite(SPR + "starlit_1b/bug_idle.png", 0.7, [0.9, 0.7, 1.0, 1.0]))),
    ("mossback_strider", dict(
        name="Mossback Strider", role="neutral_grazer", temperament="neutral",
        desc="A peaceful grazer. Leave it alone, or hunt it for rich meat and hide; it fights back when provoked.",
        biomes=["giant_root_forest", "biolum_wetlands"], weight=2, hp=10, speed=1.3, chase_speed=2.8,
        aggro_m=0.0, leash_m=14.0, hit_radius=0.75, hit_height=1.2,
        attack=dict(kind="melee", damage=1, range=1.9, telegraph_s=0.6, cooldown_s=2.0, recover_s=0.8, knockback=4.5),
        drops=[dict(item_id="alien_meat_raw", count=1, chance=1.0), dict(item_id="alien_hide", count=1, chance=0.25)],
        pack=None, night=dict(aggro_mult=1.0, active_day=True), calm_after_s=8.0,
        sprite=sprite(SPR + "companions_4l2/trail_grazer.png", 1.4, [0.78, 1.0, 0.72, 1.0]))),
])

FAUNA_TUNING = dict(
    # Sprint 11 "Calm Planet": a quiet planet with minimal life (was 8 / 520 / 1 / 120000). Scaled again by the global
    # tuning_1b.json "life_density" multiplier (LifeDensityS11).
    max_total=3,            # hostile + neutral S3 fauna alive at once across the resident chunks
    spawn_chunk_permille=120,
    safe_chunk_radius=2,    # no S3 fauna in chunks within this many chunks of the landing chunk (0,0)
    respawn_ms=900000,
    wander_m=2.2,
    pack_spread_m=1.6,
    fx_hit_color=[1.0, 0.45, 0.35, 0.9],
)

WATER = dict(
    reach_m=1.9, gather_cooldown_ms=900, gather_count=1,
    raw_water=22.0, purified_water=60.0, sick_ms=25000, sick_drain_mult=1.6,
    collector=dict(capacity=4, interval_ms=60000, rain_mult=4, per_cycle=1),
    # the handcrafted landing pond (bank around (13.5, 0, -1)); the river glade rects come from the player's water areas
    core_water_rects=[[11.0, -6.0, 5.0, 10.0]],
)
FARM = dict(
    stage_sprout_pm=350,     # growth progress (permille) where Growing starts
    plot_range_m=1.9, plant_min_water_pm=0,
    wild_seed_permille=420, harvest_replant_free=True,
    rain_waters=True, water_item_order=["water_raw", "water_clean"],
)
COOK = dict(station_id="field_stove", range_m=2.6, galley_pos=[-2.55, 0.45, 15.55], galley_range_m=1.8)


def load(name):
    with open(os.path.join(DEF, name), encoding="utf-8") as f:
        return json.load(f, object_pairs_hook=OrderedDict)


def save(name, data):
    with open(os.path.join(DEF, name), "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, indent=2, ensure_ascii=True)
        f.write("\n")


def _indent(name):
    return 2


def effects_for(item_id):
    for rid, _n, _i, out, _c, eff in COOKING:
        if out == item_id and eff:
            return eff
    return None


def patch_content():
    c = load("content_1b.json")
    own_items = {i[0] for i in ITEMS}
    c["items"] = [x for x in c["items"] if x["id"] not in own_items]
    for iid, name, kind, stack, *_ in ITEMS:
        c["items"].append(OrderedDict([("id", iid), ("name", name), ("kind", kind), ("max_stack", stack)]))
    c["stations"] = [x for x in c["stations"] if x["id"] != "field_stove"]
    c["stations"].append(OrderedDict([("id", "field_stove"), ("name", "Field Stove"), ("kind", "craft"), ("power_per_cycle", 0)]))
    own_rec = {r[0] for r in COOKING} | {r[0] for r in CRAFTING}
    c["recipes"] = [x for x in c["recipes"] if x["id"] not in own_rec]
    for rid, _n, inputs, out, cnt, _e in COOKING:
        c["recipes"].append(OrderedDict([
            ("id", rid), ("station_id", "field_stove"),
            ("inputs", [OrderedDict([("item_id", k), ("count", v)]) for k, v in inputs.items()]),
            ("output", OrderedDict([("item_id", out), ("count", cnt)])), ("duration_ms", 0)]))
    for rid, inputs, out, cnt in CRAFTING:
        c["recipes"].append(OrderedDict([
            ("id", rid), ("station_id", "cargo_locker"),
            ("inputs", [OrderedDict([("item_id", k), ("count", v)]) for k, v in inputs.items()]),
            ("output", OrderedDict([("item_id", out), ("count", cnt)])), ("duration_ms", 0)]))
    save("content_1b.json", c)


def patch_resources():
    r = load("resources_4j.json")
    own = {i[0] for i in ITEMS}
    r["resources"] = [x for x in r["resources"] if x["item_id"] not in own]
    for iid, name, kind, stack, cat, rarity, src, biome, desc in ITEMS:
        tags = ["survival", "farming" if iid in CROPS or iid.startswith("seed_") else "food"]
        if iid.startswith("seed_") or iid in CROPS:
            tags = ["farming", "crop"]
        elif iid in ("alien_meat_raw", "alien_hide", "alien_venom_gland", "bio_core"):
            tags = ["creature_loot", "survival", "crafting"]
        elif kind == "consumable":
            tags = ["cooking", "food"]
        r["resources"].append(OrderedDict([
            ("item_id", iid), ("display_name", name), ("description", desc), ("category", cat), ("rarity", rarity),
            ("max_stack", stack), ("icon_path", ICON % iid), ("source", src), ("biome", biome),
            ("required_tool", "none"), ("required_tool_tier", 0), ("harvest_time", 0), ("harvest_quantity", 1),
            ("regeneration_rule", OrderedDict([("enabled", False), ("respawn_ms", 0)])), ("crafting_tags", tags)]))
    for rid, *_ in COOKING:
        r["recipe_categories"][rid] = "cooking"
    for rid, *_ in CRAFTING:
        r["recipe_categories"][rid] = "survival"
    save("resources_4j.json", r)


def patch_sandbox():
    s = load("sandbox_4s.json")
    own_u = {u[0] for u in UTILITIES}
    s["base_utilities"] = [x for x in s["base_utilities"] if x["id"] not in own_u]
    for uid, name, cost, cat, desc in UTILITIES:
        s["base_utilities"].append(OrderedDict([
            ("id", uid), ("name", name), ("category", cat), ("cost", OrderedDict(cost)), ("power_w", 0), ("storage_slots", 0),
            ("desc", desc), ("icon_path", UICON % uid)]))
    # usable meals / water in the shared use-an-item path (Inventory [Use], Quickbar)
    own_c = {r[3] for r in COOKING if r[5]} | set(EXTRA_USABLE)
    s["consumables"] = [x for x in s["consumables"] if x["id"] not in own_c]
    names = {i[0]: i[1] for i in ITEMS}
    for rid, _n, _i, out, _c, eff in COOKING:
        if eff:
            parts = []
            if eff.get("heal_hp"): parts.append("+%d HP" % eff["heal_hp"])
            if eff.get("food"): parts.append("+%d Food" % eff["food"])
            if eff.get("water"): parts.append("+%d Water" % eff["water"])
            if eff.get("buff"): parts.append(BUFFS[eff["buff"]["id"]]["desc"] + " for %ds" % (eff["buff"]["ms"] // 1000))
            s["consumables"].append(OrderedDict([("id", out), ("name", names[out]), ("effects", OrderedDict(eff)),
                                                 ("desc", "%s: %s." % (names[out], ", ".join(parts)))]))
    for iid, d in EXTRA_USABLE.items():
        s["consumables"].append(OrderedDict([("id", iid), ("name", d["name"]), ("effects", OrderedDict(d["effects"])), ("desc", d["desc"])]))
    save("sandbox_4s.json", s)


def write_main():
    data = OrderedDict()
    data["version"] = 1
    data["_note"] = "Sprint 3 Living Survival Loop + expanded fauna. Generated by tools/data/make_survival_s3.py; edit there."
    data["crops"] = CROPS
    data["wild_seeds"] = WILD_SEEDS
    data["farm"] = FARM
    data["water"] = WATER
    data["cooking"] = OrderedDict([
        ("config", COOK),
        ("recipes", [OrderedDict([("id", r[0]), ("name", r[1]), ("output", r[3])]) for r in COOKING]),
        ("crafting_recipes", [r[0] for r in CRAFTING])])
    data["buffs"] = BUFFS
    data["usable"] = OrderedDict([(r[3], r[5]) for r in COOKING if r[5]])
    for iid, d in EXTRA_USABLE.items():
        data["usable"][iid] = d["effects"]
    data["fauna"] = FAUNA
    data["fauna_tuning"] = FAUNA_TUNING
    data["items"] = [i[0] for i in ITEMS]
    with open(os.path.join(DEF, "survival_s3.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")


def main():
    write_main()
    patch_content()
    patch_resources()
    patch_sandbox()
    print("Sprint 3 data written: %d items, %d crops, %d cooking recipes, %d fauna" % (len(ITEMS), len(CROPS), len(COOKING), len(FAUNA)))


if __name__ == "__main__":
    main()
