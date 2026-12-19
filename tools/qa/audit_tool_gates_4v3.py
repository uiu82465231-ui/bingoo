#!/usr/bin/env python3
"""Phase 4V-III: tool-gated acquisition closure (data only).

Starting from the starter tools, repeat: (1) every resource whose required tool family/tier is held becomes obtainable,
(2) every recipe whose inputs are all obtainable makes its output obtainable, and a tool item raises its family tier.
Resources that never become obtainable are reported. Code-sourced items (route points, caches, creature loot, underwater and cave
nodes, Guardian rewards) are added as unconditional sources: this checks the tool dependency loop only, not the world.
Exit 1 when a tool-gated (non-combat) resource can never be reached (a possible softlock). Materials that only a Guardian fight
drops (required_tool "combat") are listed separately.
"""
import json, sys
D = lambda n: json.load(open(f"data/definitions/{n}.json"))
c, r, t = D("content_1b"), D("resources_4j"), D("tuning_1b")
res = {x["item_id"]: x for x in (r["resources"] if isinstance(r["resources"], list) else r["resources"].values())}
tiers = r["tool_tiers"]                                    # item -> {family, tier}
import re
_hs = open("scripts/game/harvest_state.gd").read()
_m = re.search(r"const STARTER_TOOLS[^=]*=\s*\[([^\]]*)\]", _hs)
start_tools = set(re.findall(r'"([a-z_]+)"', _m.group(1))) if _m else set(t["starting_tools"])   # the tools HarvestState.reset() hands out
held = {}
def raise_tool(item):
    d = tiers.get(item)
    if d: held[d["family"]] = max(held.get(d["family"], 0), int(d["tier"]))
for it in start_tools: raise_tool(it)
# the game also grants these tiers at start (res4j.tool_tier): print what the rules say separately if needed
have = set(start_tools)
unconditional = set()
for k, x in r["creature_loot"].items(): unconditional.add(x["item_id"])
unconditional |= {"fruit_forest", "water_clean", "trail_ration", "ore_cyan", "ore_violet", "battery", "egg_shard", "ore_spore", "aqua_crystal", "deepwater_fiber",
                  "luminescent_pearl", "wetland_pollen", "spore_dust"}   # route / ore nodes / caches / underwater / cave nodes (see the acquisition tests)
have |= unconditional
recipes = c["recipes"]
changed = True
while changed:
    changed = False
    for k, x in res.items():
        if k in have: continue
        fam = x.get("required_tool", "none")
        need = int(x.get("required_tool_tier") or 0)
        if fam in ("none", "", None) or held.get(fam, 0) >= need:
            if x.get("category") in ("equipment_module", "weapon", "survival_supply") and fam in ("none", "", None): continue
            have.add(k); changed = True
    for rc in recipes:
        out = rc["output"]["item_id"]
        if out in have: continue
        if all(i["item_id"] in have for i in rc["inputs"]):
            have.add(out); raise_tool(out); changed = True
guardian_only = sorted(k for k, x in res.items() if k not in have and x.get("required_tool") == "combat")
unreach = sorted(k for k, x in res.items() if k not in have and x.get("required_tool") not in ("none", "", None, "combat"))
print("starter tools:", sorted(start_tools), "-> tiers held at the end:", held)
print("Guardian-only materials (combat; proven by test_guardian_real_4v3_qa, not by this script):", len(guardian_only))
print("tool-gated resources never obtained:", len(unreach))
for k in unreach:
    x = res[k]; print(f"  {k}: needs {x.get('required_tool')} T{x.get('required_tool_tier')} ({x.get('source')})")
fam_start = {}
for it in start_tools:
    d = tiers.get(it)
    if d: fam_start[d["family"]] = d["tier"]
print("tiers from the starter tools alone:", fam_start)
sys.exit(1 if unreach else 0)
