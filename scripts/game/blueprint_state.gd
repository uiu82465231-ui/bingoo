class_name BlueprintState
extends RefCounted
## Phase 4P P2 Factory Blueprint System & Ghost Build Plans (pure rules, no nodes).
##
## Captures rectangular multi-level factory layouts (up to 16x16 m / 128 buildings),
## storing pure structural/configuration data (module_id, relative offset, elevation,
## rotation, recipe, filter, priority) and NEVER copying inventories, fuel, pets,
## durability or runtime progress. Supports rotate 90 deg, mirror X, rename, duplicate,
## delete, atomic Build All (all-or-nothing) and non-functional Ghost Build Plans.
##
## Holds OutpostState & IndustryState via WeakRef (zero RefCounted cycles).
## SaveV3 optional block `blueprints_4p` (version 1, strict all-or-nothing restore).

const SAVE_VERSION := 1
const MAX_BLUEPRINTS := 32
const MAX_ENTRIES := 128
const MAX_SPAN_M := 16.0
const MAX_GHOSTS := 256

var _op_ref: WeakRef = null
var _ind_ref: WeakRef = null
var blueprints: Array[Dictionary] = []
var ghosts: Dictionary = {}   # gid -> Dictionary
var next_id := 1
var next_ghost_id := 1
var rev := 0


func _init(p_outpost: OutpostState = null, p_ind: IndustryState = null) -> void:
	bind(p_outpost, p_ind)


func bind(p_outpost: OutpostState, p_ind: IndustryState) -> void:
	_op_ref = weakref(p_outpost) if p_outpost != null else null
	_ind_ref = weakref(p_ind) if p_ind != null else null


func _op() -> OutpostState:
	return _op_ref.get_ref() as OutpostState if _op_ref != null else null


func _ind() -> IndustryState:
	return _ind_ref.get_ref() as IndustryState if _ind_ref != null else null


func reset() -> void:
	blueprints.clear()
	ghosts.clear()
	next_id = 1
	next_ghost_id = 1
	rev += 1


func is_empty() -> bool:
	return blueprints.is_empty() and ghosts.is_empty()


func find(bid: String) -> Dictionary:
	for bp in blueprints:
		if String(bp.id) == bid:
			return bp
	return {}


func _find_idx(bid: String) -> int:
	for i in blueprints.size():
		if String(blueprints[i].id) == bid:
			return i
	return -1


# --- Capture ------------------------------------------------------------------------------

func capture_area(center_xz: Vector2, half_extents: Vector2, layer_id := "surface",
		bp_name := "", min_elev := 0, max_elev := 3) -> Dictionary:
	var op := _op()
	if op == null:
		return {"ok": false, "reason": "No outpost bound"}
	var hx := clampf(half_extents.x, 0.5, MAX_SPAN_M * 0.5)
	var hz := clampf(half_extents.y, 0.5, MAX_SPAN_M * 0.5)
	var sids: Array = []
	for sid in op.structures:
		var s: Dictionary = op.structures[sid]
		if String(s.get("layer_id", "surface")) != layer_id:
			continue
		var elev := int(s.get("elevation", 0))
		if elev < min_elev or elev > max_elev:
			continue
		var p: Vector3 = s.position
		if absf(p.x - center_xz.x) <= hx and absf(p.z - center_xz.y) <= hz:
			sids.append(String(sid))
	sids.sort()
	return capture_sids(sids, bp_name)


func capture_sids(sids: Array, bp_name := "") -> Dictionary:
	var op := _op()
	var ind := _ind()
	if op == null:
		return {"ok": false, "reason": "No outpost bound"}
	if blueprints.size() >= MAX_BLUEPRINTS:
		return {"ok": false, "reason": "Blueprint library full (%d max)" % MAX_BLUEPRINTS}
	var picked: Array[Dictionary] = []
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	var min_e := 99
	for raw_sid in sids:
		var sid := String(raw_sid)
		if not op.structures.has(sid):
			continue
		var s: Dictionary = op.structures[sid]
		var mid := String(s.module_id)
		if not op.has_module(mid):
			continue
		var p: Vector3 = s.position
		var e := int(s.get("elevation", 0))
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_z = minf(min_z, p.z)
		max_z = maxf(max_z, p.z)
		min_e = mini(min_e, e)
		picked.append({"sid": sid, "s": s})
	if picked.is_empty():
		return {"ok": false, "reason": "No buildings inside selection"}
	if picked.size() > MAX_ENTRIES:
		return {"ok": false, "reason": "Too many buildings (%d / %d max)" % [picked.size(), MAX_ENTRIES]}
	if (max_x - min_x) > MAX_SPAN_M + 0.01 or (max_z - min_z) > MAX_SPAN_M + 0.01:
		return {"ok": false, "reason": "Selection exceeds %dx%d m limit" % [int(MAX_SPAN_M), int(MAX_SPAN_M)]}

	var cx := floorf((min_x + max_x) * 0.5)
	var cz := floorf((min_z + max_z) * 0.5)
	var entries: Array[Dictionary] = []
	for rec in picked:
		var sid := String(rec.sid)
		var s: Dictionary = rec.s
		var p: Vector3 = s.position
		var rot_i := posmod(int(round(float(s.get("rotation_deg", 0.0)) / 90.0)) * 90, 360)
		var recipe := ""
		var flt := ""
		var prio := 0
		if ind != null and ind.ent.has(sid):
			var ie: Dictionary = ind.ent[sid]
			recipe = String(ie.get("recipe", ""))
			var raw_f: Variant = ie.get("filter", "")
			if raw_f is Array and not (raw_f as Array).is_empty():
				flt = String((raw_f as Array)[0])
			elif raw_f is String:
				flt = String(raw_f)
			prio = int(ie.get("priority", 0))
		entries.append({
			"module_id": String(s.module_id),
			"rx": snappedf(p.x - cx, 0.01),
			"rz": snappedf(p.z - cz, 0.01),
			"re": int(s.get("elevation", 0)) - min_e,
			"rot_deg": rot_i,
			"recipe": recipe,
			"filter": flt,
			"priority": prio,
		})
	var bid := "bp_%d" % next_id
	next_id += 1
	var title := bp_name.strip_edges()
	if title == "":
		title = "Blueprint #%d" % (next_id - 1)
	blueprints.append({
		"id": bid,
		"name": title,
		"entries": entries,
	})
	rev += 1
	return {"ok": true, "id": bid, "count": entries.size()}


# --- Edit ---------------------------------------------------------------------------------

func rename_bp(bid: String, new_name: String) -> bool:
	var idx := _find_idx(bid)
	var clean := new_name.strip_edges()
	if idx < 0 or clean == "":
		return false
	blueprints[idx].name = clean
	rev += 1
	return true


func duplicate_bp(bid: String, new_name := "") -> Dictionary:
	var idx := _find_idx(bid)
	if idx < 0:
		return {"ok": false, "reason": "Blueprint not found"}
	if blueprints.size() >= MAX_BLUEPRINTS:
		return {"ok": false, "reason": "Blueprint library full"}
	var src: Dictionary = blueprints[idx]
	var nid := "bp_%d" % next_id
	next_id += 1
	var copy_entries: Array[Dictionary] = []
	for e in src.entries:
		copy_entries.append((e as Dictionary).duplicate(true))
	var title := new_name.strip_edges()
	if title == "":
		title = "%s (Copy)" % String(src.name)
	blueprints.append({"id": nid, "name": title, "entries": copy_entries})
	rev += 1
	return {"ok": true, "id": nid}


func delete_bp(bid: String) -> bool:
	var idx := _find_idx(bid)
	if idx < 0:
		return false
	blueprints.remove_at(idx)
	rev += 1
	return true


func remove_entry(bid: String, entry_idx: int) -> bool:
	var idx := _find_idx(bid)
	if idx < 0:
		return false
	var arr: Array = blueprints[idx].entries
	if entry_idx < 0 or entry_idx >= arr.size():
		return false
	arr.remove_at(entry_idx)
	rev += 1
	return true


func rotate_90(bid: String) -> bool:
	var idx := _find_idx(bid)
	if idx < 0:
		return false
	for e in blueprints[idx].entries:
		var rx := float(e.rx)
		var rz := float(e.rz)
		e.rx = snappedf(-rz, 0.01)
		e.rz = snappedf(rx, 0.01)
		e.rot_deg = posmod(int(e.rot_deg) + 90, 360)
	rev += 1
	return true


func mirror_x(bid: String) -> bool:
	var idx := _find_idx(bid)
	if idx < 0:
		return false
	for e in blueprints[idx].entries:
		e.rx = snappedf(-float(e.rx), 0.01)
		var r := posmod(int(e.rot_deg), 360)
		if r == 0:
			e.rot_deg = 180
		elif r == 180:
			e.rot_deg = 0
	rev += 1
	return true


func cost_of(bid: String) -> Dictionary:
	var bp := find(bid)
	var op := _op()
	var total := {}
	if bp.is_empty() or op == null:
		return total
	for e in bp.entries:
		var m := op.module_def(String(e.module_id))
		for k in m.get("cost", {}):
			total[String(k)] = int(total.get(String(k), 0)) + int(m.cost[k])
	return total


# --- Placement & Validation ---------------------------------------------------------------

static func _transform_entry(e: Dictionary, origin_xz: Vector2, base_elev: int, layer_id: String, rot_steps: int) -> Dictionary:
	var rx := float(e.rx)
	var rz := float(e.rz)
	var rot_deg := int(e.rot_deg)
	for _i in posmod(rot_steps, 4):
		var nx := -rz
		var nz := rx
		rx = nx
		rz = nz
		rot_deg = posmod(rot_deg + 90, 360)
	var elev := base_elev + int(e.re)
	var wy := ConstructionState.elevation_y(layer_id, elev)
	return {
		"module_id": String(e.module_id),
		"pos": Vector3(snappedf(origin_xz.x + rx, 0.01), wy, snappedf(origin_xz.y + rz, 0.01)),
		"elevation": elev,
		"rot_deg": rot_deg,
		"rot_y": deg_to_rad(float(rot_deg)),
		"recipe": String(e.get("recipe", "")),
		"filter": String(e.get("filter", "")),
		"priority": int(e.get("priority", 0)),
	}


static func _sort_order(a: Dictionary, b: Dictionary) -> bool:
	var ea := int(a.elevation)
	var eb := int(b.elevation)
	if ea != eb:
		return ea < eb
	var ma := String(a.module_id)
	var mb := String(b.module_id)
	var ra := 0 if ma == "const_foundation" else (1 if ma in ["const_pillar", "const_support_frame"] else (2 if OutpostState.is_construction_module(ma) else 3))
	var rb := 0 if mb == "const_foundation" else (1 if mb in ["const_pillar", "const_support_frame"] else (2 if OutpostState.is_construction_module(mb) else 3))
	if ra != rb:
		return ra < rb
	return ma < mb


func _have_cost(cost: Dictionary, bag: Inventory, locker: Inventory) -> Dictionary:
	for k in cost:
		var need := int(cost[k])
		var have := (bag.count(String(k)) if bag != null else 0) + (locker.count(String(k)) if locker != null else 0)
		if have < need:
			return {"ok": false, "reason": "Need %d %s (have %d)" % [need, String(k), have]}
	return {"ok": true}


func validate_placement(bid: String, origin_xz: Vector2, base_elev := 0, layer_id := "surface",
		rot_steps := 0, bag: Inventory = null, locker: Inventory = null, check_cost := true) -> Dictionary:
	var bp := find(bid)
	var op := _op()
	if bp.is_empty() or op == null:
		return {"ok": false, "reason": "Blueprint not found", "items": []}
	if (bp.entries as Array).is_empty():
		return {"ok": false, "reason": "Blueprint is empty", "items": []}
	if check_cost:
		var hc := _have_cost(cost_of(bid), bag, locker)
		if not bool(hc.ok):
			return {"ok": false, "reason": String(hc.reason), "items": []}

	var planned: Array[Dictionary] = []
	for e in bp.entries:
		planned.append(_transform_entry(e, origin_xz, base_elev, layer_id, rot_steps))
	planned.sort_custom(_sort_order)

	# Simulate sequential placement on a temporary shadow of structures so multi-level
	# blueprints (Foundation -> Pillar -> Platform -> Machine) validate cleanly without
	# mutating the real outpost!
	var saved_structs: Dictionary = op.structures.duplicate(true)
	var saved_next := op.next_id
	var saved_rev := op.rev
	var all_ok := true
	var first_err := ""
	var item_results: Array[Dictionary] = []
	for idx in planned.size():
		var p: Dictionary = planned[idx]
		var elev := int(p.elevation)
		var v: Dictionary
		if elev < 0 or elev > ConstructionState.MAX_ELEVATION:
			v = {"ok": false, "reason": "Elevation out of range (0..%d)" % ConstructionState.MAX_ELEVATION}
		else:
			v = op.validate_placement(String(p.module_id), p.pos as Vector3, float(p.rot_deg), "", layer_id, elev)
		item_results.append({"index": idx, "module_id": p.module_id, "pos": p.pos, "elevation": elev, "ok": bool(v.ok), "reason": String(v.get("reason", ""))})
		if bool(v.ok):
			var tmp_id := "__bp_sim_%d" % idx
			op.structures[tmp_id] = {
				"id": tmp_id, "module_id": String(p.module_id), "position": p.pos as Vector3,
				"rotation_deg": float(p.rot_deg), "layer_id": layer_id, "elevation": elev,
			}
		else:
			if all_ok:
				first_err = "%s: %s" % [String(p.module_id), String(v.get("reason", "Blocked"))]
			all_ok = false
	# Always restore outpost untouched.
	op.structures = saved_structs
	op.next_id = saved_next
	op.rev = saved_rev
	return {"ok": all_ok, "reason": first_err, "items": item_results, "planned": planned}


func _apply_config(sid: String, recipe: String, flt: String, prio: int) -> void:
	var ind := _ind()
	if ind == null:
		return
	ind.refresh()
	if not ind.ent.has(sid):
		return
	var ie: Dictionary = ind.ent[sid]
	if recipe != "" and ind.kind_of(sid) == "machine":
		ind.set_recipe(sid, recipe)
	if flt != "":
		var cur_f: Variant = ie.get("filter", "")
		if cur_f is Array:
			ie.filter = [flt]
		else:
			ie.filter = flt
	if prio > 0:
		ie.priority = clampi(prio, 1, 9)


func build_all(bid: String, origin_xz: Vector2, base_elev: int, layer_id: String,
		rot_steps: int, bag: Inventory, locker: Inventory) -> Dictionary:
	var op := _op()
	if op == null:
		return {"ok": false, "reason": "No outpost bound"}
	var chk := validate_placement(bid, origin_xz, base_elev, layer_id, rot_steps, bag, locker, true)
	if not bool(chk.ok):
		return {"ok": false, "reason": String(chk.reason), "built": []}
	var built_ids: Array[String] = []
	for p in chk.planned:
		var r := op.place_module(String(p.module_id), p.pos as Vector3, float(p.rot_deg), bag, locker, layer_id, int(p.elevation))
		if not bool(r.ok):
			# Should never happen after atomic pre-check, but rollback cleanly if it ever did.
			for k in range(built_ids.size() - 1, -1, -1):
				op.dismantle(built_ids[k], bag, locker)
			return {"ok": false, "reason": String(r.get("reason", "Placement failed")), "built": []}
		var sid := String(r.id)
		built_ids.append(sid)
		_apply_config(sid, String(p.recipe), String(p.filter), int(p.priority))
	rev += 1
	return {"ok": true, "built": built_ids, "count": built_ids.size()}


func build_plan(bid: String, origin_xz: Vector2, base_elev := 0, layer_id := "surface", rot_steps := 0) -> Dictionary:
	var chk := validate_placement(bid, origin_xz, base_elev, layer_id, rot_steps, null, null, false)
	if not bool(chk.ok):
		return {"ok": false, "reason": String(chk.reason), "ghost_ids": []}
	var planned: Array = chk.planned
	if ghosts.size() + planned.size() > MAX_GHOSTS:
		return {"ok": false, "reason": "Ghost plan limit reached (%d max)" % MAX_GHOSTS, "ghost_ids": []}
	var gids: Array[String] = []
	for p in planned:
		var gid := "ghost_%d" % next_ghost_id
		next_ghost_id += 1
		var pos: Vector3 = p.pos
		ghosts[gid] = {
			"id": gid,
			"module_id": String(p.module_id),
			"x": snappedf(pos.x, 0.01),
			"z": snappedf(pos.z, 0.01),
			"elevation": int(p.elevation),
			"rot_deg": int(p.rot_deg),
			"layer_id": layer_id,
			"recipe": String(p.recipe),
			"filter": String(p.filter),
			"priority": int(p.priority),
		}
		gids.append(gid)
	rev += 1
	return {"ok": true, "ghost_ids": gids, "count": gids.size()}


func complete_ghost(gid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not ghosts.has(gid):
		return {"ok": false, "reason": "Ghost plan not found"}
	var op := _op()
	if op == null:
		return {"ok": false, "reason": "No outpost bound"}
	var g: Dictionary = ghosts[gid]
	var elev := int(g.elevation)
	var layer := String(g.layer_id)
	var pos := Vector3(float(g.x), ConstructionState.elevation_y(layer, elev), float(g.z))
	var r := op.place_module(String(g.module_id), pos, float(g.rot_deg), bag, locker, layer, elev)
	if not bool(r.ok):
		return {"ok": false, "reason": String(r.get("reason", "Cannot complete ghost"))}
	var sid := String(r.id)
	_apply_config(sid, String(g.recipe), String(g.filter), int(g.priority))
	ghosts.erase(gid)
	rev += 1
	return {"ok": true, "id": sid}


func complete_all_ghosts(layer_id: String, bag: Inventory, locker: Inventory) -> Dictionary:
	var list: Array[Dictionary] = []
	for gid in ghosts:
		var g: Dictionary = ghosts[gid]
		if layer_id == "" or String(g.layer_id) == layer_id:
			list.append(g)
	list.sort_custom(_sort_order)
	var built := 0
	var skipped := 0
	for g in list:
		var r := complete_ghost(String(g.id), bag, locker)
		if bool(r.ok):
			built += 1
		else:
			skipped += 1
	return {"ok": built > 0, "built": built, "skipped": skipped}


func cancel_ghost(gid: String) -> bool:
	if not ghosts.has(gid):
		return false
	ghosts.erase(gid)
	rev += 1
	return true


func clear_ghosts(layer_id := "") -> int:
	var removed := 0
	for gid in ghosts.keys():
		if layer_id == "" or String(ghosts[gid].layer_id) == layer_id:
			ghosts.erase(gid)
			removed += 1
	if removed > 0:
		rev += 1
	return removed


# --- SaveV3 (`blueprints_4p`) -------------------------------------------------------------

func to_dict() -> Dictionary:
	var bps: Array = []
	for bp in blueprints:
		var es: Array = []
		for e in bp.entries:
			es.append({
				"module_id": String(e.module_id),
				"rx": float(e.rx),
				"rz": float(e.rz),
				"re": int(e.re),
				"rot_deg": int(e.rot_deg),
				"recipe": String(e.get("recipe", "")),
				"filter": String(e.get("filter", "")),
				"priority": int(e.get("priority", 0)),
			})
		bps.append({"id": String(bp.id), "name": String(bp.name), "entries": es})
	var gs: Array = []
	var gkeys := ghosts.keys()
	gkeys.sort()
	for gid in gkeys:
		var g: Dictionary = ghosts[gid]
		gs.append({
			"id": String(g.id),
			"module_id": String(g.module_id),
			"x": float(g.x),
			"z": float(g.z),
			"elevation": int(g.elevation),
			"rot_deg": int(g.rot_deg),
			"layer_id": String(g.layer_id),
			"recipe": String(g.get("recipe", "")),
			"filter": String(g.get("filter", "")),
			"priority": int(g.get("priority", 0)),
		})
	return {
		"version": SAVE_VERSION,
		"next_id": next_id,
		"next_ghost_id": next_ghost_id,
		"blueprints": bps,
		"ghosts": gs,
	}


static func _exact_keys(d: Dictionary, allowed: Array) -> bool:
	for k in d:
		if not allowed.has(String(k)):
			return false
	for k in allowed:
		if not d.has(k):
			return false
	return true


static func _int_ok(v: Variant) -> bool:
	if typeof(v) == TYPE_INT:
		return true
	if typeof(v) == TYPE_FLOAT:
		var f := float(v)
		return is_finite(f) and f == floor(f)
	return false


func load_dict(d: Dictionary) -> String:
	if d.is_empty():
		reset()
		return ""
	if not _exact_keys(d, ["version", "next_id", "next_ghost_id", "blueprints", "ghosts"]):
		return "blueprints_4p: invalid keys"
	if not _int_ok(d.version) or int(d.version) != SAVE_VERSION:
		return "blueprints_4p: bad version"
	if not _int_ok(d.next_id) or int(d.next_id) < 1:
		return "blueprints_4p: bad next_id"
	if not _int_ok(d.next_ghost_id) or int(d.next_ghost_id) < 1:
		return "blueprints_4p: bad next_ghost_id"
	if not (d.blueprints is Array) or not (d.ghosts is Array):
		return "blueprints_4p: blueprints/ghosts must be arrays"
	if (d.blueprints as Array).size() > MAX_BLUEPRINTS or (d.ghosts as Array).size() > MAX_GHOSTS:
		return "blueprints_4p: exceeds capacity limit"

	var op := _op()
	var parsed_bps: Array[Dictionary] = []
	var seen_bp := {}
	for raw_bp in d.blueprints:
		if not (raw_bp is Dictionary) or not _exact_keys(raw_bp, ["id", "name", "entries"]):
			return "blueprints_4p: bad blueprint record"
		var bid := String(raw_bp.id)
		if bid == "" or seen_bp.has(bid) or String(raw_bp.name).strip_edges() == "":
			return "blueprints_4p: duplicate or empty blueprint id/name"
		if not (raw_bp.entries is Array) or (raw_bp.entries as Array).size() > MAX_ENTRIES:
			return "blueprints_4p: bad blueprint entries"
		seen_bp[bid] = true
		var es: Array[Dictionary] = []
		for raw_e in raw_bp.entries:
			if not (raw_e is Dictionary) or not _exact_keys(raw_e, ["module_id", "rx", "rz", "re", "rot_deg", "recipe", "filter", "priority"]):
				return "blueprints_4p: bad entry"
			var mid := String(raw_e.module_id)
			if op != null and not op.has_module(mid):
				return "blueprints_4p: unknown module %s" % mid
			if not _int_ok(raw_e.re) or int(raw_e.re) < 0 or int(raw_e.re) > ConstructionState.MAX_ELEVATION:
				return "blueprints_4p: bad entry elevation"
			if not _int_ok(raw_e.rot_deg) or posmod(int(raw_e.rot_deg), 90) != 0:
				return "blueprints_4p: bad entry rotation"
			if not _int_ok(raw_e.priority) or int(raw_e.priority) < 0 or int(raw_e.priority) > 9:
				return "blueprints_4p: bad entry priority"
			es.append({
				"module_id": mid, "rx": float(raw_e.rx), "rz": float(raw_e.rz),
				"re": int(raw_e.re), "rot_deg": posmod(int(raw_e.rot_deg), 360),
				"recipe": String(raw_e.recipe), "filter": String(raw_e.filter), "priority": int(raw_e.priority),
			})
		parsed_bps.append({"id": bid, "name": String(raw_bp.name), "entries": es})

	var parsed_ghosts := {}
	for raw_g in d.ghosts:
		if not (raw_g is Dictionary) or not _exact_keys(raw_g, ["id", "module_id", "x", "z", "elevation", "rot_deg", "layer_id", "recipe", "filter", "priority"]):
			return "blueprints_4p: bad ghost record"
		var gid := String(raw_g.id)
		var mid := String(raw_g.module_id)
		if gid == "" or parsed_ghosts.has(gid):
			return "blueprints_4p: bad ghost id"
		if op != null and not op.has_module(mid):
			return "blueprints_4p: unknown ghost module %s" % mid
		if not _int_ok(raw_g.elevation) or int(raw_g.elevation) < 0 or int(raw_g.elevation) > ConstructionState.MAX_ELEVATION:
			return "blueprints_4p: bad ghost elevation"
		if not _int_ok(raw_g.rot_deg) or posmod(int(raw_g.rot_deg), 90) != 0:
			return "blueprints_4p: bad ghost rotation"
		if not _int_ok(raw_g.priority) or int(raw_g.priority) < 0 or int(raw_g.priority) > 9:
			return "blueprints_4p: bad ghost priority"
		parsed_ghosts[gid] = {
			"id": gid, "module_id": mid, "x": float(raw_g.x), "z": float(raw_g.z),
			"elevation": int(raw_g.elevation), "rot_deg": posmod(int(raw_g.rot_deg), 360),
			"layer_id": String(raw_g.layer_id), "recipe": String(raw_g.recipe),
			"filter": String(raw_g.filter), "priority": int(raw_g.priority),
		}

	blueprints = parsed_bps
	ghosts = parsed_ghosts
	next_id = int(d.next_id)
	next_ghost_id = int(d.next_ghost_id)
	rev += 1
	return ""
