class_name HarvestState
extends RefCounted
## Pure-rules Phase 4J Resource Harvesting, Tool Progression, Creature Loot & Corpse
## Persistence, Respawn Timers (integer ms), and Resource Codex Discovery state.
## Persisted in SaveV3 under the optional "resources_4j" block (100% backwards-compatible
## with SaveV1/SaveV2 and pre-4J SaveV3 files).

signal codex_discovered_new(item_id: String, display_name: String)

const STARTER_TOOLS := ["mining_tool", "cutting_tool", "basic_harvester"]
const TOOL_FAMILY_IDS := ["mining", "cutting", "harvester"]

var _db: ContentDB
var owned_tools: Array[String] = []
var node_deltas: Dictionary = {}       # stable node_id -> {charges: int, max_charges: int, regen_ms: int}
var loot_drops: Dictionary = {}        # stable loot_id -> {item_id: String, count: int, position: Vector3, claimed: bool, species_id: String, respawn_ms: int}
var codex_discovered: Dictionary = {}  # item_id -> true
var _ms_accum := 0.0


func _init(p_db: ContentDB = null) -> void:
	_db = p_db
	reset()


func reset() -> void:
	owned_tools = []
	for t: String in STARTER_TOOLS:
		owned_tools.append(t)
	node_deltas.clear()
	loot_drops.clear()
	codex_discovered.clear()
	_ms_accum = 0.0


func _reg() -> ResourceRegistry:
	return _db.registry if _db != null else null


# --- Tool Progression ------------------------------------------------------

func has_tool(tool_id: String) -> bool:
	return owned_tools.has(tool_id)


func grant_tool(tool_id: String) -> bool:
	if tool_id == "" or owned_tools.has(tool_id):
		return false
	owned_tools.append(tool_id)
	return true


func tool_tier(family: String) -> int:
	if family == "none" or family == "hand" or family == "":
		return 1
	var reg := _reg()
	if reg == null:
		return 1
	var best := 0
	for tid: String in owned_tools:
		var info := reg.tool_info(tid)
		if String(info.get("family", "")) == family:
			best = maxi(best, int(info.get("tier", 1)))
	return best


func tool_speed_multiplier(family: String) -> float:
	var reg := _reg()
	if reg == null:
		return 1.0
	var best := 1.0
	for tid: String in owned_tools:
		var info := reg.tool_info(tid)
		if String(info.get("family", "")) == family:
			best = maxf(best, float(info.get("speed_mul", 1.0)))
	return best


## Phase 4V: id of the best owned tool of a family ("" when none) - the tool shown in the explorer's hand.
func best_tool_id(family: String) -> String:
	var reg := _reg()
	if reg == null:
		return ""
	var best_t := 0
	var best := ""
	for tid: String in owned_tools:
		var info := reg.tool_info(tid)
		if String(info.get("family", "")) == family and int(info.get("tier", 0)) >= best_t:
			best_t = int(info.get("tier", 0))
			best = tid
	return best


func best_tool_name(family: String) -> String:
	var reg := _reg()
	if reg == null:
		return family.capitalize()
	var best_t := 0
	var best_n := family.capitalize()
	for tid: String in owned_tools:
		var info := reg.tool_info(tid)
		if String(info.get("family", "")) == family and int(info.get("tier", 0)) >= best_t:
			best_t = int(info.get("tier", 0))
			best_n = String(info.get("name", tid))
	return best_n


func harvest_duration_ms(item_id: String) -> float:
	var reg := _reg()
	if reg == null or not reg.has_resource(item_id):
		return 510.0
	var r := reg.resource(item_id)
	var base_ms := float(r.get("harvest_time", 600))
	var fam := String(r.get("required_tool", "mining"))
	var mul := maxf(0.5, tool_speed_multiplier(fam))
	return maxf(240.0, base_ms / mul)


func check_tool_requirement(item_id: String) -> Dictionary:
	var reg := _reg()
	if reg == null or not reg.has_resource(item_id):
		return {"ok": true, "reason": ""}
	var r := reg.resource(item_id)
	var fam := String(r.get("required_tool", "none"))
	var req_tier := int(r.get("required_tool_tier", 0))
	if fam == "none" or req_tier <= 0:
		return {"ok": true, "reason": ""}
	var cur_tier := tool_tier(fam)
	if cur_tier < req_tier:
		var fam_label := "Mining Tool" if fam == "mining" else ("Cutting Tool" if fam == "cutting" else "Bio Harvester")
		return {
			"ok": false,
			"reason": "Requires Tier %d %s (have Tier %d)" % [req_tier, fam_label, cur_tier],
			"required_family": fam,
			"required_tier": req_tier,
			"current_tier": cur_tier,
		}
	return {"ok": true, "reason": "", "required_family": fam, "required_tier": req_tier, "current_tier": cur_tier}


# --- Resource Node Charges & Respawn ---------------------------------------

func node_charges_left(node_id: String, max_charges: int) -> int:
	if not node_deltas.has(node_id):
		return max_charges
	return int(node_deltas[node_id].charges)


func node_regen_ms(node_id: String) -> int:
	if not node_deltas.has(node_id):
		return 0
	return int(node_deltas[node_id].regen_ms)


func can_harvest_node(node_id: String, item_id: String, max_charges: int, bag: Inventory) -> Dictionary:
	var left := node_charges_left(node_id, max_charges)
	if left <= 0:
		return {"ok": false, "reason": "Depleted (regenerating)"}
	var tool_chk := check_tool_requirement(item_id)
	if not tool_chk.ok:
		return tool_chk
	var qty := 1
	var reg := _reg()
	if reg != null and reg.has_resource(item_id):
		qty = maxi(1, int(reg.resource(item_id).get("harvest_quantity", 1)))
	if bag == null or bag.space_for(item_id) < qty:
		return {"ok": false, "reason": "Bag full: deposit resources at Ship Locker or Field Storage"}
	return {"ok": true, "reason": "", "quantity": qty, "charges_left": left}


func harvest_node(node_id: String, item_id: String, max_charges: int, bag: Inventory) -> Dictionary:
	var chk := can_harvest_node(node_id, item_id, max_charges, bag)
	if not chk.ok:
		return chk
	var qty := int(chk.quantity)
	var left := int(chk.charges_left)
	bag.add(item_id, qty)
	var new_left := left - 1
	var respawn_ms := 60000
	var reg := _reg()
	if reg != null and reg.has_resource(item_id):
		var rr: Dictionary = reg.resource(item_id).get("regeneration_rule", {})
		if bool(rr.get("enabled", true)):
			respawn_ms = maxi(5000, int(rr.get("respawn_ms", 60000)))
		else:
			respawn_ms = 0
	node_deltas[node_id] = {
		"charges": new_left,
		"max_charges": max_charges,
		"regen_ms": respawn_ms if new_left < max_charges else 0,
	}
	var newly_disc := discover_resource(item_id)
	return {
		"ok": true,
		"item_id": item_id,
		"quantity": qty,
		"charges_left": new_left,
		"depleted": new_left <= 0,
		"newly_discovered": newly_disc,
	}


# --- Creature Loot & Corpse Persistence ------------------------------------

func register_creature_loot(loot_id: String, species_id: String, pos: Vector3) -> Dictionary:
	if loot_id == "":
		return {"ok": false}
	# Prevent duplicate loot from re-killing / reload / chunk re-entry
	if loot_drops.has(loot_id):
		return {"ok": true, "existing": true, "drop": loot_drops[loot_id]}
	var reg := _reg()
	var ldef := reg.loot_for_species(species_id) if reg != null else {}
	if ldef.is_empty():
		return {"ok": false}
	var iid := String(ldef.get("item_id", ""))
	if iid == "" or (_db != null and not _db.has_item(iid)):
		return {"ok": false}
	var cnt := maxi(1, int(ldef.get("min_count", 1)))
	var respawn_ms := maxi(30000, int(ldef.get("respawn_ms", 75000)))
	var rec := {
		"id": loot_id,
		"item_id": iid,
		"count": cnt,
		"position": Vector3(snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)),
		"claimed": false,
		"species_id": species_id,
		"respawn_ms": respawn_ms,
	}
	loot_drops[loot_id] = rec
	return {"ok": true, "existing": false, "drop": rec}


## Phase 4L: a captured or tamed wild creature leaves its spot like a defeated
## one (hidden, no loot) and a new one appears after the respawn timer.
func register_capture(loot_id: String, species_id: String, pos: Vector3, respawn_ms := 90000) -> void:
	if loot_id == "":
		return
	loot_drops[loot_id] = {
		"id": loot_id,
		"item_id": "",
		"count": 1,
		"position": Vector3(snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)),
		"claimed": true,
		"species_id": species_id,
		"respawn_ms": maxi(30000, respawn_ms),
	}


func is_creature_defeated(loot_id: String) -> bool:
	return loot_drops.has(loot_id)


func unclaimed_loot_drop(loot_id: String) -> Dictionary:
	if not loot_drops.has(loot_id):
		return {}
	var d: Dictionary = loot_drops[loot_id]
	return {} if bool(d.get("claimed", false)) else d


func collect_loot(loot_id: String, bag: Inventory) -> Dictionary:
	if not loot_drops.has(loot_id):
		return {"ok": false, "reason": "Loot not found"}
	var d: Dictionary = loot_drops[loot_id]
	if bool(d.get("claimed", false)):
		return {"ok": false, "reason": "Already looted"}
	var iid := String(d.item_id)
	var cnt := int(d.count)
	if bag == null or bag.space_for(iid) < cnt:
		return {"ok": false, "reason": "Bag full: loot stays here until you make space"}
	bag.add(iid, cnt)
	d["claimed"] = true
	var newly_disc := discover_resource(iid)
	return {"ok": true, "item_id": iid, "count": cnt, "newly_discovered": newly_disc}


# --- Resource Codex --------------------------------------------------------

func discover_resource(item_id: String) -> bool:
	if item_id == "" or codex_discovered.has(item_id):
		return false
	var reg := _reg()
	if reg != null and not reg.has_resource(item_id):
		return false
	codex_discovered[item_id] = true
	var dname := String(reg.resource(item_id).get("display_name", item_id)) if reg != null else item_id
	codex_discovered_new.emit(item_id, dname)
	return true


func is_discovered(item_id: String) -> bool:
	return codex_discovered.has(item_id)


func discovered_count() -> int:
	return codex_discovered.size()


# --- Integer-ms Respawn Tick -----------------------------------------------

func tick(delta: float, on_home_planet: bool) -> void:
	if not on_home_planet or delta <= 0.0:
		return
	_ms_accum += delta * 1000.0
	var whole := int(floor(_ms_accum))
	if whole <= 0:
		return
	_ms_accum -= float(whole)
	tick_ms(whole, true)


func tick_ms(dt_ms: int, on_home_planet: bool) -> void:
	if not on_home_planet or dt_ms <= 0:
		return
	var cleared_nodes: Array[String] = []
	for nid: String in node_deltas:
		var rec: Dictionary = node_deltas[nid]
		var r_ms := int(rec.get("regen_ms", 0))
		if r_ms <= 0:
			continue
		r_ms -= dt_ms
		if r_ms <= 0:
			var mc := int(rec.get("max_charges", 2))
			rec["charges"] = mini(mc, int(rec.charges) + 1)
			if int(rec.charges) >= mc:
				cleared_nodes.append(nid)
			else:
				rec["regen_ms"] = 45000
		else:
			rec["regen_ms"] = r_ms
	for nid in cleared_nodes:
		node_deltas.erase(nid)

	# Respawn claimed creature loot records after their respawn timer finishes
	var respawned_loot: Array[String] = []
	for lid: String in loot_drops:
		var d: Dictionary = loot_drops[lid]
		if not bool(d.get("claimed", false)):
			continue
		var rem := int(d.get("respawn_ms", 0)) - dt_ms
		if rem <= 0:
			respawned_loot.append(lid)
		else:
			d["respawn_ms"] = rem
	for lid in respawned_loot:
		loot_drops.erase(lid)


# --- SaveV3 Serialization ("resources_4j") ---------------------------------

func to_dict() -> Dictionary:
	var nd := {}
	var nkeys := node_deltas.keys()
	nkeys.sort()
	for k in nkeys:
		var r: Dictionary = node_deltas[k]
		nd[k] = {"charges": int(r.charges), "max_charges": int(r.max_charges), "regen_ms": int(r.regen_ms)}
	var ld := {}
	var lkeys := loot_drops.keys()
	lkeys.sort()
	for k in lkeys:
		var d: Dictionary = loot_drops[k]
		var p: Vector3 = d.position
		ld[k] = {
			"item_id": String(d.item_id),
			"count": int(d.count),
			"position": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)],
			"claimed": bool(d.claimed),
			"species_id": String(d.species_id),
			"respawn_ms": int(d.respawn_ms),
		}
	var ckeys: Array = codex_discovered.keys()
	ckeys.sort()
	var tlist := owned_tools.duplicate()
	return {
		"owned_tools": tlist,
		"node_deltas": nd,
		"loot_drops": ld,
		"codex_discovered": ckeys,
	}


func load_dict(d) -> PackedStringArray:
	var errs := PackedStringArray()
	if typeof(d) != TYPE_DICTIONARY:
		errs.append("resources_4j must be a Dictionary")
		return errs
	var allowed := ["owned_tools", "node_deltas", "loot_drops", "codex_discovered"]
	for k in d:
		if not (String(k) in allowed):
			errs.append("resources_4j: unknown field '%s'" % String(k))
	var tools_out: Array[String] = []
	for t: String in STARTER_TOOLS:
		tools_out.append(t)
	var tin = d.get("owned_tools", STARTER_TOOLS)
	if typeof(tin) != TYPE_ARRAY:
		errs.append("resources_4j: owned_tools must be Array")
	else:
		for x in tin:
			var s := String(x)
			if s != "" and not tools_out.has(s):
				tools_out.append(s)

	var nd_out := {}
	var nd_in = d.get("node_deltas", {})
	if typeof(nd_in) != TYPE_DICTIONARY:
		errs.append("resources_4j: node_deltas must be Dictionary")
	else:
		for k in nd_in:
			var rec = nd_in[k]
			if typeof(rec) != TYPE_DICTIONARY or not FrontierState._is_whole_int(rec.get("charges", -1)) or not FrontierState._is_whole_int(rec.get("regen_ms", -1)):
				errs.append("resources_4j: bad node_delta '%s'" % String(k))
				continue
			nd_out[String(k)] = {
				"charges": maxi(0, int(rec.charges)),
				"max_charges": maxi(1, int(rec.get("max_charges", 2))),
				"regen_ms": maxi(0, int(rec.regen_ms)),
			}

	var ld_out := {}
	var ld_in = d.get("loot_drops", {})
	if typeof(ld_in) != TYPE_DICTIONARY:
		errs.append("resources_4j: loot_drops must be Dictionary")
	else:
		for k in ld_in:
			var rec = ld_in[k]
			if typeof(rec) != TYPE_DICTIONARY:
				errs.append("resources_4j: bad loot_drop '%s'" % String(k))
				continue
			var pv = GameState1B.array_to_vec(rec.get("position", [0.0, 0.0, 0.0]))
			if pv == null or not FrontierState._is_whole_int(rec.get("count", 0)) or not FrontierState._is_whole_int(rec.get("respawn_ms", 0)):
				errs.append("resources_4j: bad loot_drop fields '%s'" % String(k))
				continue
			ld_out[String(k)] = {
				"id": String(k),
				"item_id": String(rec.get("item_id", "")),
				"count": maxi(1, int(rec.count)),
				"position": pv as Vector3,
				"claimed": rec.get("claimed", false) == true,
				"species_id": String(rec.get("species_id", "")),
				"respawn_ms": maxi(0, int(rec.respawn_ms)),
			}

	var cd_out := {}
	var cd_in = d.get("codex_discovered", [])
	if typeof(cd_in) != TYPE_ARRAY:
		errs.append("resources_4j: codex_discovered must be Array")
	else:
		for x in cd_in:
			cd_out[String(x)] = true

	if errs.is_empty():
		owned_tools = tools_out
		node_deltas = nd_out
		loot_drops = ld_out
		codex_discovered = cd_out
		_ms_accum = 0.0
	return errs
