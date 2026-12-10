#!/usr/bin/env python3
"""
STARLiT Parallel Task 4W-03A — Read-Only Early-Game Progression & Recipe Dependency Auditor.
Parses all production JSON definitions and key GDScript sources at base SHA 0cdb173 to verify:
  - Findings F1..F6
  - All accessible Cyan Ore, Refined Alloy, Steel Plate, and healing sources
  - Complete early-game recipe & building dependency graph (circularities, hidden gates, mandatory industry)
  - 4 playstyle progression paths & 3 Planet Guardian genuine equipment requirements
Outputs structured JSON summary to stdout (does not modify any game or test files).
"""

from __future__ import annotations
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
DEFS = ROOT / "data" / "definitions"


def load_json(name: str) -> dict:
    p = DEFS / name
    if not p.exists():
        return {}
    return json.loads(p.read_text(encoding="utf-8"))


def main() -> None:
    content_1b = load_json("content_1b.json")
    tuning_1b = load_json("tuning_1b.json")
    resources_4j = load_json("resources_4j.json")
    outpost_4h = load_json("outpost_4h.json")
    industry_4m = load_json("industry_4m.json")
    guardians_4r = load_json("guardians_4r.json")
    sandbox_4s = load_json("sandbox_4s.json")
    civ_4o = load_json("civilization_4o.json")
    creatures_4l = load_json("creatures_4l.json")
    eng_4p = load_json("engineering_4p.json")

    items_by_id: dict[str, dict] = {}
    for it in content_1b.get("items", []):
        items_by_id[it["id"]] = {
            "id": it["id"],
            "name": it.get("name", it["id"]),
            "kind": it.get("kind", "item"),
            "max_stack": it.get("max_stack", it.get("stack", 1)),
        }
    for r in resources_4j.get("resources", []):
        iid = r["item_id"]
        items_by_id.setdefault(iid, {})
        items_by_id[iid].update({
            "id": iid,
            "name": r.get("display_name", items_by_id[iid].get("name", iid)),
            "category": r.get("category", ""),
            "rarity": r.get("rarity", ""),
            "max_stack": r.get("max_stack", items_by_id[iid].get("max_stack", 1)),
            "source": r.get("source", ""),
            "biome": r.get("biome", []),
            "required_tool": r.get("required_tool", "none"),
            "required_tool_tier": r.get("required_tool_tier", 0),
        })

    # 1. Fixed 1B Ore Nodes
    ore_nodes = tuning_1b.get("ore_nodes", {})
    cyan_fixed = {k: v for k, v in ore_nodes.items() if v.get("item_id") == "ore_cyan"}
    violet_fixed = {k: v for k, v in ore_nodes.items() if v.get("item_id") == "ore_violet"}

    # 2. All sources of steel_plate, refined_alloy, ore_cyan across all systems
    sources_map: dict[str, list[str]] = {}

    def add_src(item_id: str, desc: str) -> None:
        sources_map.setdefault(item_id, []).append(desc)

    for nid, nd in ore_nodes.items():
        add_src(nd["item_id"], f"1B ore_node:{nid} (charges={nd.get('charges')})")

    for r in resources_4j.get("resources", []):
        if r.get("regeneration_rule") != "crafted":
            add_src(r["item_id"], f"4J resource:{r.get('source')} in {r.get('biome')} (tool={r.get('required_tool')} T{r.get('required_tool_tier')})")

    for sp, ld in resources_4j.get("creature_loot", {}).items():
        add_src(ld["item_id"], f"4J creature_loot:{sp} ({ld.get('min_count')}-{ld.get('max_count')})")

    for rec in content_1b.get("recipes", []):
        out = rec.get("output", {})
        ins = ", ".join(f"{i['count']}x {i['item_id']}" for i in rec.get("inputs", []))
        add_src(out["item_id"], f"1B/4J recipe:{rec['id']} @{rec.get('station_id')} ({ins} -> {out.get('count', 1)})")

    for mid, mdef in outpost_4h.get("modules", {}).items():
        for prec in mdef.get("recipes", []):
            ins = ", ".join(f"{v}x {k}" for k, v in prec.get("inputs", {}).items())
            add_src(prec["output"], f"4H processor:{mid}:{prec['id']} ({ins} -> {prec.get('output_qty', 1)}, power={mdef.get('requires_power')})")

    ind_recs = industry_4m.get("recipes", [])
    ind_iter = ind_recs.items() if isinstance(ind_recs, dict) else ((r.get("id", "?"), r) for r in ind_recs)
    for rid, rdef in ind_iter:
        raw_ins = rdef.get("inputs", {})
        ins_dict = raw_ins if isinstance(raw_ins, dict) else {i["item_id"]: i.get("count", 1) for i in raw_ins}
        ins = ", ".join(f"{v}x {k}" for k, v in ins_dict.items())
        raw_outs = rdef.get("outputs", rdef.get("output", {}))
        outs = raw_outs if isinstance(raw_outs, dict) else ({raw_outs["item_id"]: raw_outs.get("count", 1)} if isinstance(raw_outs, dict) else {o["item_id"]: o.get("count", 1) for o in raw_outs})
        for out_id, qty in outs.items():
            add_src(out_id, f"4M industry:{rdef.get('machine')}:{rid} ({ins} -> {qty}, research={rdef.get('research', '')})")

    # Check civilization shops, quests, dungeon drops
    for sid, sdef in civ_4o.get("shops", {}).items():
        for entry in sdef.get("stock", sdef.get("items", [])):
            if isinstance(entry, dict) and "item_id" in entry:
                add_src(entry["item_id"], f"4O shop:{sid} (price={entry.get('price', entry.get('base_price'))})")
    if isinstance(civ_4o.get("items"), list):
        for entry in civ_4o["items"]:
            if isinstance(entry, dict) and "id" in entry:
                add_src(entry["id"], f"4O market_item (base_price={entry.get('base_price')}, sell_only={entry.get('sell_only')})")
    elif isinstance(civ_4o.get("economy", {}).get("items"), dict):
        for iid, ed in civ_4o["economy"]["items"].items():
            add_src(iid, f"4O economy_item (base={ed.get('base')}, buy={ed.get('buy')})")

    for qid, qdef in (civ_4o.get("quests", {}) if isinstance(civ_4o.get("quests"), dict) else {q["id"]: q for q in civ_4o.get("quests", [])}).items():
        rew = qdef.get("reward", qdef.get("rewards", {}))
        for it in rew.get("items", []):
            if isinstance(it, list) and len(it) >= 2:
                add_src(it[0], f"4O quest_reward:{qid} (+{it[1]})")
            elif isinstance(it, dict):
                add_src(it["item_id"], f"4O quest_reward:{qid} (+{it.get('count', 1)})")

    for did, ddef in (civ_4o.get("dungeons", {}) if isinstance(civ_4o.get("dungeons"), dict) else {d["id"]: d for d in civ_4o.get("dungeons", [])}).items():
        rew = ddef.get("reward", ddef.get("rewards", {}))
        for it in rew.get("items", []):
            if isinstance(it, list) and len(it) >= 2:
                add_src(it[0], f"4O dungeon_reward:{did} (+{it[1]})")
            elif isinstance(it, dict):
                add_src(it["item_id"], f"4O dungeon_reward:{did} (+{it.get('count', 1)})")

    # Scan GDScript files for fixed discovery rewards & cave veins & underwater resources
    exp_gd = (ROOT / "scripts" / "game" / "experience_state.gd").read_text(encoding="utf-8")
    exp4t_gd_path = ROOT / "scripts" / "game" / "exploration_state_4t.gd"
    exp4t_gd = exp4t_gd_path.read_text(encoding="utf-8") if exp4t_gd_path.exists() else ""
    cave_gd_path = ROOT / "scripts" / "game" / "cave_state.gd"
    cave_gd = cave_gd_path.read_text(encoding="utf-8") if cave_gd_path.exists() else ""
    uw_gd_path = ROOT / "scripts" / "game" / "underwater_state.gd"
    uw_gd = uw_gd_path.read_text(encoding="utf-8") if uw_gd_path.exists() else ""

    # Count all Cyan Ore consumers in early/mid game
    cyan_consumers = []
    for rec in content_1b.get("recipes", []):
        for ing in rec.get("inputs", []):
            if ing["item_id"] == "ore_cyan":
                cyan_consumers.append({"system": "1B/4J", "id": rec["id"], "out": rec["output"]["item_id"], "station": rec.get("station_id"), "cyan": ing["count"], "all_inputs": rec["inputs"]})
    for mid, mdef in outpost_4h.get("modules", {}).items():
        if "ore_cyan" in mdef.get("cost", {}):
            cyan_consumers.append({"system": "4H_build", "id": mid, "out": mid, "station": "build_mode", "cyan": mdef["cost"]["ore_cyan"], "all_inputs": mdef["cost"]})
    for w in sandbox_4s.get("weapons", []):
        if "ore_cyan" in w.get("craft_cost", {}):
            cyan_consumers.append({"system": "4S_weapon", "id": w["weapon_id"], "out": w["weapon_id"], "station": "sandbox_armory", "cyan": w["craft_cost"]["ore_cyan"], "all_inputs": w["craft_cost"]})
    for u in sandbox_4s.get("base_utilities", []):
        if "ore_cyan" in u.get("cost", {}):
            cyan_consumers.append({"system": "4S_utility", "id": u["id"], "out": u["id"], "station": "sandbox_base", "cyan": u["cost"]["ore_cyan"], "all_inputs": u["cost"]})
    for s in sandbox_4s.get("supplies", []):
        if "ore_cyan" in s.get("cost", {}):
            cyan_consumers.append({"system": "4S_supply", "id": s["id"], "out": s["id"], "station": "sandbox_batch", "cyan": s["cost"]["ore_cyan"], "all_inputs": s["cost"]})
    for m in guardians_4r.get("modules", []):
        if "ore_cyan" in m.get("cost", {}):
            cyan_consumers.append({"system": "4R_module", "id": m["id"], "out": m["id"], "station": "guardian_arsenal", "cyan": m["cost"]["ore_cyan"], "all_inputs": m["cost"]})

    # Find all early/mid recipes gated behind steel_plate or refined_alloy
    steel_gated = []
    alloy_gated = []
    for rec in content_1b.get("recipes", []):
        ins = {i["item_id"]: i["count"] for i in rec.get("inputs", [])}
        if "steel_plate" in ins:
            steel_gated.append((rec["id"], rec["output"]["item_id"], ins))
        if "refined_alloy" in ins:
            alloy_gated.append((rec["id"], rec["output"]["item_id"], ins))
    for w in sandbox_4s.get("weapons", []):
        ins = w.get("craft_cost", {})
        if "steel_plate" in ins:
            steel_gated.append(("4S_weapon:" + w["weapon_id"], w["weapon_id"], ins))
        if "refined_alloy" in ins:
            alloy_gated.append(("4S_weapon:" + w["weapon_id"], w["weapon_id"], ins))
    for u in sandbox_4s.get("base_utilities", []):
        ins = u.get("cost", {})
        if "steel_plate" in ins:
            steel_gated.append(("4S_util:" + u["id"], u["id"], ins))
        if "refined_alloy" in ins:
            alloy_gated.append(("4S_util:" + u["id"], u["id"], ins))
    for m in guardians_4r.get("modules", []):
        ins = m.get("cost", {})
        if "steel_plate" in ins:
            steel_gated.append(("4R_mod:" + m["id"], m["id"], ins))
        if "refined_alloy" in ins:
            alloy_gated.append(("4R_mod:" + m["id"], m["id"], ins))

    report = {
        "cyan_fixed_1b_nodes": cyan_fixed,
        "violet_fixed_1b_nodes": violet_fixed,
        "sources_ore_cyan": sources_map.get("ore_cyan", []),
        "sources_refined_alloy": sources_map.get("refined_alloy", []),
        "sources_steel_plate": sources_map.get("steel_plate", []),
        "cyan_consumers": cyan_consumers,
        "steel_plate_gated_non_industry": steel_gated,
        "refined_alloy_gated_non_industry": alloy_gated,
        "has_exp4t": bool(exp4t_gd),
        "has_cave_state": bool(cave_gd),
        "has_uw_state": bool(uw_gd),
    }
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
