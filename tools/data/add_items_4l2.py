#!/usr/bin/env python3
"""Phase 4L-II items and workbench recipes (idempotent).

Adds creature food, the medkit, saddles and the three new environment-gear
items to data/definitions/content_1b.json, and their craft categories to
resources_4j.json. Run from the project root:  python3 tools/data/add_items_4l2.py
"""
import json
from collections import OrderedDict

CONTENT = "data/definitions/content_1b.json"
RES = "data/definitions/resources_4j.json"

ITEMS = [
    ("creature_feed_pellet", "Creature Feed Pellet", "consumable", 20),
    ("creature_medkit", "Creature Medkit", "consumable", 5),
    ("riding_saddle", "Riding Saddle", "tool", 1),
    ("aquatic_saddle", "Aquatic Saddle", "tool", 1),
    ("spore_filter_collar", "Spore Filter Collar", "tool", 1),
    ("oxygen_support_module", "Oxygen Support Module", "tool", 1),
    ("cave_navigation_light", "Cave Navigation Light", "tool", 1),
]

# (recipe id, inputs, output, count, category)
RECIPES = [
    ("craft_creature_feed_pellet", {"fruit_forest": 1, "fiber_weave": 1}, "creature_feed_pellet", 3, "companions"),
    ("craft_creature_medkit", {"lumina_sap": 2, "bio_filament": 1}, "creature_medkit", 1, "companions"),
    ("craft_riding_saddle", {"treated_timber": 2, "fiber_weave": 3, "refined_alloy": 1}, "riding_saddle", 1, "pet_gear"),
    ("craft_aquatic_saddle", {"fiber_weave": 2, "deepwater_fiber": 2, "refined_alloy": 1}, "aquatic_saddle", 1, "pet_gear"),
    ("craft_spore_filter_collar", {"fiber_weave": 1, "spore_dust": 2, "bio_filament": 1}, "spore_filter_collar", 1, "pet_gear"),
    ("craft_oxygen_support_module", {"refined_alloy": 1, "aqua_crystal": 1, "battery": 1}, "oxygen_support_module", 1, "pet_gear"),
    ("craft_cave_navigation_light", {"cavern_prism": 1, "battery": 1, "fiber_weave": 1}, "cave_navigation_light", 1, "pet_gear"),
]


def main():
    c = json.load(open(CONTENT), object_pairs_hook=OrderedDict)
    have = {i["id"] for i in c["items"]}
    for iid, name, kind, stack in ITEMS:
        if iid not in have:
            c["items"].append(OrderedDict([("id", iid), ("name", name), ("kind", kind), ("max_stack", stack)]))
    rids = {r["id"] for r in c["recipes"]}
    all_items = {i["id"] for i in c["items"]}
    for rid, inputs, out, n, _cat in RECIPES:
        for k in inputs:
            assert k in all_items, k
        if rid not in rids:
            c["recipes"].append(OrderedDict([
                ("id", rid), ("station_id", "battery_station"),
                ("inputs", [OrderedDict([("item_id", k), ("count", v)]) for k, v in inputs.items()]),
                ("output", OrderedDict([("item_id", out), ("count", n)])), ("duration_ms", 1000)]))
    with open(CONTENT, "w") as f:
        json.dump(c, f, indent=2, ensure_ascii=False)
        f.write("\n")
    r = json.load(open(RES), object_pairs_hook=OrderedDict)
    cats = None
    for k, v in r.items():
        if isinstance(v, dict) and "craft_breeding_habitat_kit" in v:
            cats = v
    assert cats is not None
    for rid, _i, _o, _n, cat in RECIPES:
        cats.setdefault(rid, cat)
    with open(RES, "w") as f:
        json.dump(r, f, indent=2, ensure_ascii=False)
        f.write("\n")


if __name__ == "__main__":
    main()
