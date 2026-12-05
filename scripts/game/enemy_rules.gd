class_name EnemyRules
extends RefCounted
## Phase 4O enemy rules (no nodes): loot rolls on a saved integer RNG, kill rewards and the
## per-kind stat lookup. The scene actor is scripts/world/enemy_4o.gd; damage, telegraph and
## cooldown numbers come from civilization_4o.json "enemies".

const RNG_MOD := 2147483647


## Park–Miller step: deterministic, survives JSON (always a whole int in 1..2^31-2).
static func next_rng(s: int) -> int:
	var v := s % RNG_MOD
	if v <= 0:
		v += RNG_MOD - 1
	return (v * 48271) % RNG_MOD


## 0..9999 from a seed step.
static func roll(s: int) -> Dictionary:
	var n := next_rng(s)
	return {"seed": n, "value": n % 10000}


## Loot for one kill: each entry rolls once against its chance. Returns {items: [[id, n]], seed}.
static func roll_loot(edef: Dictionary, seed_v: int) -> Dictionary:
	var s := seed_v
	var items: Array = []
	for row in edef.get("loot", []):
		var r := roll(s)
		s = int(r.seed)
		if int(r.value) < int(round(float(row.get("chance", 1.0)) * 10000.0)):
			items.append([String(row.item_id), int(row.get("count", 1))])
	return {"items": items, "seed": s}


## Applies a kill to the game state: civ kill counter + reputation, quest event, credits and loot
## (items that do not fit are lost and reported). Returns {seed, items, lost, credits, rep}.
static func award_kill(gs, kind: String, seed_v: int) -> Dictionary:
	var edef: Dictionary = gs.civ.cdb.enemy(kind) if gs != null and gs.get("civ") != null else {}
	if edef.is_empty():
		return {"seed": seed_v, "items": [], "lost": [], "credits": 0, "rep": {}}
	var rep: Dictionary = gs.civ.on_enemy_defeated(kind)
	var lr := roll_loot(edef, seed_v)
	var got: Array = []
	var lost: Array = []
	for it in lr.items:
		var left: int = gs.bag.add(String(it[0]), int(it[1]))
		if int(it[1]) - left > 0:
			got.append([String(it[0]), int(it[1]) - left])
		if left > 0:
			lost.append([String(it[0]), left])
	var cr := int(edef.get("credits", 0))
	if gs.get("market") != null:
		cr = gs.market.add_credits(cr)
	if gs.get("quests") != null:
		gs.quests.event("defeat", kind, 1)
	return {"seed": int(lr.seed), "items": got, "lost": lost, "credits": cr, "rep": rep}
