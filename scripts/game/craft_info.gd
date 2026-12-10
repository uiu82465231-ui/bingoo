class_name CraftInfo
extends RefCounted
## 4W-03B: read-only text about recipes, built from ContentDB / ResourceRegistry / the live inventories.
## It changes nothing and holds no recipe data of its own.


static func item_name(db: ContentDB, id: String) -> String:
	var reg: ResourceRegistry = db.registry
	var n := String(reg.resource(id).get("display_name", ""))
	if n == "":
		n = String(reg.tool_info(id).get("name", ""))
	if n == "":
		n = String(db.item(id).get("name", id))
	return n


static func inputs_of(recipe: Dictionary) -> Dictionary:
	var out := {}
	for st: Dictionary in recipe.get("inputs", []):
		var iid := String(st.item_id)
		out[iid] = int(out.get(iid, 0)) + int(st.count)
	return out


static func have(st: GameState1B, id: String, near_st: Array = []) -> int:
	var n := st.bag.count(id) + st.locker.count(id)
	for u in near_st:
		for e in (u.get("storage", []) as Array):
			if String((e as Dictionary).item_id) == id:
				n += int((e as Dictionary).count)
	return n


static func counts_text(db: ContentDB, st: GameState1B, cost: Dictionary, near_st: Array = []) -> String:
	var parts := PackedStringArray()
	for id in cost:
		parts.append("%s %d/%d" % [item_name(db, String(id)), have(st, String(id), near_st), int(cost[id])])
	return "  ·  ".join(parts)


static func can_afford(st: GameState1B, cost: Dictionary, near_st: Array = []) -> bool:
	for id in cost:
		if have(st, String(id), near_st) < int(cost[id]):
			return false
	return true


## Where a material is known to come from. The source name is given only for materials the explorer has
## recorded or carries; otherwise just the habitat areas, which the Resource Codex already shows.
static func source_hint(db: ContentDB, st: GameState1B, id: String) -> String:
	var r: Dictionary = db.registry.resource(id)
	if r.is_empty():
		return _unregistered_hint(db, id)
	var areas := PackedStringArray()
	for b in r.get("biome", []):
		areas.append(String(b).replace("_", " ").capitalize())
	var known: bool = have(st, id) > 0 or (st.res4j != null and st.res4j.is_discovered(id))
	if not known:
		return "look in %s" % ", ".join(areas) if not areas.is_empty() else ""
	var src := String(r.get("source", ""))
	var cut := src.find(" (Phase")
	if cut >= 0:
		src = src.substr(0, cut)
	return "%s (%s)" % [src, ", ".join(areas)] if not areas.is_empty() else src


## Items outside the resource registry: the Phase 3 route's own sources, or the recipe that makes them.
static func _unregistered_hint(db: ContentDB, id: String) -> String:
	if (db.tuning.get("route", {}) as Dictionary).get("sources", {}).values().has(id):
		return "River Glade, west of the landing"
	for rid in db.recipe_ids():
		if String(db.recipe(rid).get("output", {}).get("item_id", "")) == id:
			return "craft it from " + ", ".join(inputs_of(db.recipe(rid)).keys().map(func(k): return item_name(db, String(k))))
	return ""


## One line per short material: "Missing 1 Cyan Ore: Cyan Ore Veins (Landing Clearing, Quarry, ...)".
static func missing_lines(db: ContentDB, st: GameState1B, cost: Dictionary, near_st: Array = []) -> PackedStringArray:
	var out := PackedStringArray()
	for id in cost:
		var short := int(cost[id]) - have(st, String(id), near_st)
		if short <= 0:
			continue
		var hint := source_hint(db, st, String(id))
		out.append("Missing %d %s%s" % [short, item_name(db, String(id)), ": " + hint if hint != "" else ""])
	return out


static func missing_text(db: ContentDB, st: GameState1B, cost: Dictionary, near_st: Array = [], limit := 2) -> String:
	var lines := missing_lines(db, st, cost, near_st)
	if lines.size() > limit:
		var more := lines.size() - limit
		lines = lines.slice(0, limit)
		lines.append("+%d more" % more)
	return "\n".join(lines)


## A refusal from GameState1B.craft(): the rule's reason first, then the station and where the materials are.
static func refusal(db: ContentDB, st: GameState1B, recipe_id: String, err: String, station := "") -> String:
	var out := err if station == "" else "%s (%s)" % [err, station]
	var extra := missing_text(db, st, inputs_of(db.recipe(recipe_id)))
	return out if extra == "" else "%s · %s" % [out, extra]


## Item description or effect, from whichever definition carries one.
static func effect_text(db: ContentDB, id: String) -> String:
	if id == "cargo_expansion":
		return "Optional upgrade: more Explorer Bag slots."
	for d: Dictionary in [db.registry.resource(id), db.registry.tool_info(id), db.item(id)]:
		for key in ["description", "desc", "effect"]:
			var t := String(d.get(key, ""))
			if t != "":
				return t
	return ""
