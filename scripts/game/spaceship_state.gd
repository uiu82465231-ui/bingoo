class_name SpaceshipState
extends RefCounted
## Phase 4P P8 Modular Spaceship Construction & P9 Departure Readiness (pure rules, no nodes).
##
## Manages the 11 modular ship rooms (2 built-in core rooms preserving all existing Ship Hub
## stations + 9 expandable rooms) and 10 external ship components, port-adjacency rules,
## gameplay-time build queue with explicit cancel refund, cryogenic fuel loading, live ship
## telemetry (mass, integrity, power, thrust, cargo, life support, navigation), and the
## 9-item Interplanetary Departure Readiness Checklist.
##
## Holds IndustryState / GuardianState / UndergroundState via WeakRef (zero cycles).
## SaveV3 optional block `ship_4p` (version 1, strict all-or-nothing restore). The optional field `energy_stored_kj` is the live charge inside the
## Guardian Energy Capsule reserve: written only while above 0 (so every older save and every uncharged ship stays byte-identical), absent = 0 kJ
## (the established default), refused when negative / non-finite / non-numeric / above the capacity derived from the already restored Guardian block.

const DEF_PATH := "res://data/definitions/engineering_4p.json"
const SAVE_VERSION := 1
const FUEL_PER_CELL := 25

var _ind_ref: WeakRef = null
var _guard_ref: WeakRef = null
var _ug_ref: WeakRef = null
var _g4r_ref: WeakRef = null


func bind_guardian4r(g4r: GuardianProgression4R) -> void:
	_g4r_ref = weakref(g4r) if g4r != null else null


func _g4r() -> GuardianProgression4R:
	return _g4r_ref.get_ref() as GuardianProgression4R if _g4r_ref != null else null

var room_defs: Dictionary = {}
var comp_defs: Dictionary = {}
var rooms_built: Dictionary = {}       # room_id -> true
var components_built: Dictionary = {}  # comp_id -> true
var queue: Array[Dictionary] = []      # [{kind, id, remaining_ms, total_ms, spent}]
var fuel_units := 0
var energy_stored_kj := 0.0
var rev := 0


func _init(p_ind: IndustryState = null, p_guard: GuardianState = null, p_ug: UndergroundState = null) -> void:
	_load_defs()
	bind(p_ind, p_guard, p_ug)
	reset()


func _load_defs() -> void:
	if FileAccess.file_exists(DEF_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEF_PATH))
		if parsed is Dictionary:
			room_defs = (parsed.get("ship_rooms", {}) as Dictionary).duplicate(true)
			comp_defs = (parsed.get("ship_components", {}) as Dictionary).duplicate(true)


func bind(p_ind: IndustryState, p_guard: GuardianState, p_ug: UndergroundState) -> void:
	_ind_ref = weakref(p_ind) if p_ind != null else null
	_guard_ref = weakref(p_guard) if p_guard != null else null
	_ug_ref = weakref(p_ug) if p_ug != null else null


func _ind() -> IndustryState:
	return _ind_ref.get_ref() as IndustryState if _ind_ref != null else null


func _guard() -> GuardianState:
	return _guard_ref.get_ref() as GuardianState if _guard_ref != null else null


func _ug() -> UndergroundState:
	return _ug_ref.get_ref() as UndergroundState if _ug_ref != null else null


func reset() -> void:
	rooms_built.clear()
	components_built.clear()
	queue.clear()
	fuel_units = 0
	energy_stored_kj = 0.0
	for rid in room_defs:
		if bool(room_defs[rid].get("builtin", false)):
			rooms_built[String(rid)] = true
	if rooms_built.is_empty():
		rooms_built["cockpit"] = true
		rooms_built["workshop"] = true
	rev += 1


## Capacity of the Capsule reserve in kJ, derived from the (validated, already restored) Guardian Energy Capsule state; 0 unless it is active.
func reserve_capacity_kj() -> float:
	var g4r := _g4r()
	return float(g4r.capsule_energy_reserve_kj()) if g4r != null else 0.0


## The charge a save would carry: the live charge limited to the reserve (0 when there is no reserve).
func persisted_charge_kj() -> float:
	var cap := reserve_capacity_kj()
	if cap <= 0.0 or not is_finite(energy_stored_kj):
		return 0.0
	return clampf(energy_stored_kj, 0.0, cap)


func is_default() -> bool:
	if not components_built.is_empty() or not queue.is_empty() or fuel_units != 0 or persisted_charge_kj() > 0.0:
		return false
	for rid in rooms_built:
		if not bool(room_defs.get(rid, {}).get("builtin", false)):
			return false
	return true


func has_room(rid: String) -> bool:
	return rooms_built.has(rid)


func has_component(cid: String) -> bool:
	return components_built.has(cid)


func is_queued(kind: String, id: String) -> bool:
	for q in queue:
		if String(q.kind) == kind and String(q.id) == id:
			return true
	return false


# --- Port Adjacency & Prerequisites -------------------------------------------------------

func _room_at_slot(sx: int, sz: int) -> String:
	for rid in rooms_built:
		var sl: Array = room_defs.get(rid, {}).get("slot", [99, 99])
		if int(sl[0]) == sx and int(sl[1]) == sz:
			return String(rid)
	return ""


func _has_adjacent_built_room(rid: String) -> bool:
	var rd: Dictionary = room_defs.get(rid, {})
	var sl: Array = rd.get("slot", [0, 0])
	var sx := int(sl[0])
	var sz := int(sl[1])
	var ports: Array = rd.get("ports", [])
	var checks := [
		["N", Vector2i(0, -1), "S"],
		["S", Vector2i(0, 1), "N"],
		["E", Vector2i(1, 0), "W"],
		["W", Vector2i(-1, 0), "E"],
	]
	for ch in checks:
		if not ports.has(ch[0]):
			continue
		var off: Vector2i = ch[1]
		var nb := _room_at_slot(sx + off.x, sz + off.y)
		if nb != "":
			var nb_ports: Array = room_defs.get(nb, {}).get("ports", [])
			if nb_ports.has(ch[2]):
				return true
	return false


func build_block(kind: String, id: String) -> String:
	var ind := _ind()
	if kind == "room":
		if not room_defs.has(id):
			return "Unknown ship room"
		if has_room(id):
			return "Already built"
		if is_queued("room", id):
			return "Already in build queue"
		var rd: Dictionary = room_defs[id]
		var req_res := String(rd.get("research", ""))
		if req_res != "" and ind != null and not ind.research_done.has(req_res):
			return "Research %s first" % String(ind.research_node(req_res).get("name", req_res))
		if not _has_adjacent_built_room(id):
			return "Must connect to an adjacent built ship room"
		return ""
	elif kind == "component":
		if not comp_defs.has(id):
			return "Unknown ship component"
		if has_component(id):
			return "Already installed"
		if is_queued("component", id):
			return "Already in build queue"
		var cd: Dictionary = comp_defs[id]
		var req_res2 := String(cd.get("research", ""))
		if req_res2 != "" and ind != null and not ind.research_done.has(req_res2):
			return "Research %s first" % String(ind.research_node(req_res2).get("name", req_res2))
		var req_room := String(cd.get("requires_room", ""))
		if req_room != "" and not has_room(req_room):
			return "Build %s first" % String(room_defs.get(req_room, {}).get("name", req_room))
		var req_comp := String(cd.get("requires_comp", ""))
		if req_comp != "" and not has_component(req_comp):
			return "Install %s first" % String(comp_defs.get(req_comp, {}).get("name", req_comp))
		return ""
	return "Unknown build kind"


func start_build(kind: String, id: String, bag: Inventory, locker: Inventory) -> Dictionary:
	var blk := build_block(kind, id)
	if blk != "":
		return {"ok": false, "reason": blk}
	var def: Dictionary = room_defs[id] if kind == "room" else comp_defs[id]
	var cost: Dictionary = def.get("cost", {})
	for k in cost:
		var need := int(cost[k])
		var have := (bag.count(String(k)) if bag != null else 0) + (locker.count(String(k)) if locker != null else 0)
		if have < need:
			return {"ok": false, "reason": "Need %d %s (have %d)" % [need, String(k), have]}
	var spent := {}
	for k in cost:
		var left := int(cost[k])
		spent[String(k)] = left
		if bag != null:
			var tb := mini(left, bag.count(String(k)))
			if tb > 0:
				bag.remove({String(k): tb})
				left -= tb
		if left > 0 and locker != null:
			locker.remove({String(k): left})
	var bms := maxi(1000, int(def.get("build_ms", 10000)))
	queue.append({
		"kind": kind,
		"id": id,
		"remaining_ms": bms,
		"total_ms": bms,
		"spent": spent,
	})
	rev += 1
	return {"ok": true, "kind": kind, "id": id, "build_ms": bms}


func cancel_build(idx: int, bag: Inventory, locker: Inventory) -> Dictionary:
	if idx < 0 or idx >= queue.size():
		return {"ok": false, "reason": "Invalid queue slot"}
	var q: Dictionary = queue[idx]
	queue.remove_at(idx)
	var refunded := {}
	var spent: Dictionary = q.get("spent", {})
	for k in spent:
		var n := int(spent[k])
		var left := n
		if locker != null:
			left = locker.add(String(k), left)
		if left > 0 and bag != null:
			left = bag.add(String(k), left)
		refunded[String(k)] = n - left
	rev += 1
	return {"ok": true, "refunded": refunded}


func tick_ms(dt_ms: int) -> Array[Dictionary]:
	var completed: Array[Dictionary] = []
	if dt_ms <= 0:
		return completed
	# Phase 4S S0: live +500 kJ Guardian Energy Capsule reserve simulation (charge/discharge)
	var g4r := _g4r()
	var rcap := float(g4r.capsule_energy_reserve_kj()) if g4r != null else 0.0
	if rcap <= 0.0:
		energy_stored_kj = 0.0
	else:
		var m := metrics()
		var bal_kw := float(m.power_balance_kw)
		energy_stored_kj = clampf(energy_stored_kj + bal_kw * (float(dt_ms) / 1000.0), 0.0, rcap)
	if queue.is_empty():
		return completed
	var left := dt_ms
	while left > 0 and not queue.is_empty():
		var head: Dictionary = queue[0]
		var rem := int(head.remaining_ms)
		if left >= rem:
			left -= rem
			queue.remove_at(0)
			if String(head.kind) == "room":
				rooms_built[String(head.id)] = true
			else:
				components_built[String(head.id)] = true
			completed.append({"kind": String(head.kind), "id": String(head.id)})
			rev += 1
		else:
			head.remaining_ms = rem - left
			left = 0
	return completed


func consume_reserve_kj(amount: float) -> bool:
	if amount <= 0.0 or energy_stored_kj < amount:
		return false
	energy_stored_kj -= amount
	rev += 1
	return true


# --- Cryogenic Fuel Loading ---------------------------------------------------------------

func fuel_capacity() -> int:
	var cap := 0
	for cid in components_built:
		cap += int(comp_defs.get(cid, {}).get("fuel_capacity", 0))
	return cap


func load_fuel(bag: Inventory, locker: Inventory, cells := 1) -> Dictionary:
	var cap := fuel_capacity()
	if cap <= 0:
		return {"ok": false, "reason": "Install Cryogenic Fuel Tank first"}
	if fuel_units >= cap:
		return {"ok": false, "reason": "Fuel tank already full (%d/%d)" % [fuel_units, cap]}
	var want := maxi(1, cells)
	var loaded := 0
	for _i in want:
		if fuel_units >= cap:
			break
		var took := false
		if bag != null and bag.count("cryogenic_fuel_cell") > 0:
			bag.remove({"cryogenic_fuel_cell": 1})
			took = true
		elif locker != null and locker.count("cryogenic_fuel_cell") > 0:
			locker.remove({"cryogenic_fuel_cell": 1})
			took = true
		if not took:
			break
		fuel_units = mini(cap, fuel_units + FUEL_PER_CELL)
		loaded += 1
	if loaded <= 0:
		return {"ok": false, "reason": "Need Cryogenic Fuel Cell in bag or locker"}
	rev += 1
	return {"ok": true, "cells": loaded, "fuel_units": fuel_units, "capacity": cap}


# --- Live Ship Telemetry & Departure Readiness --------------------------------------------

func metrics() -> Dictionary:
	var mass := 0
	var integrity := 0
	var pgen := 0
	var puse := 0
	var thrust := 0
	var cargo_bonus := 0
	var comp_slots := 0
	var life_score := 0
	var nav_score := 0
	for rid in rooms_built:
		var rd: Dictionary = room_defs.get(rid, {})
		mass += int(rd.get("mass", 0))
		integrity += int(rd.get("integrity", 0))
		var pw := int(rd.get("power_w", 0))
		if pw >= 0:
			pgen += pw
		else:
			puse += -pw
		thrust += int(rd.get("thrust_kn", 0))
		cargo_bonus += int(rd.get("cargo_bonus_slots", 0))
		comp_slots += int(rd.get("companion_slots", 0))
		life_score += int(rd.get("life_support_score", 0))
		nav_score += int(rd.get("nav_score", 0))
	for cid in components_built:
		var cd: Dictionary = comp_defs.get(cid, {})
		mass += int(cd.get("mass", 0))
		integrity += int(cd.get("integrity", 0))
		var pw2 := int(cd.get("power_w", 0))
		if pw2 >= 0:
			pgen += pw2
		else:
			puse += -pw2
		thrust += int(cd.get("thrust_kn", 0))
	var g4r := _g4r()
	var res_cap := 0
	if g4r != null:
		pgen += g4r.capsule_power_bonus_kw()
		res_cap = g4r.capsule_energy_reserve_kj()
	var fcap := fuel_capacity()
	return {
		"rooms_built": rooms_built.size(),
		"rooms_total": room_defs.size(),
		"components_built": components_built.size(),
		"components_total": comp_defs.size(),
		"mass": mass,
		"integrity": integrity,
		"power_gen_kw": pgen,
		"power_use_kw": puse,
		"power_balance_kw": pgen - puse,
		"energy_reserve_kj": res_cap,
		"energy_stored_kj": snappedf(minf(energy_stored_kj, float(res_cap)), 0.1),
		"thrust_kn": thrust,
		"twr": snappedf(float(thrust) / float(maxi(1, mass)), 0.02),
		"fuel_units": fuel_units,
		"fuel_capacity": fcap,
		"fuel_pct": int(round(100.0 * float(fuel_units) / float(fcap))) if fcap > 0 else 0,
		"cargo_bonus_slots": cargo_bonus,
		"companion_capacity": comp_slots,
		"life_support_score": life_score,
		"nav_score": nav_score,
		"research_bonus_pm": 250 if has_room("research_lab") else 0,
	}


func departure_readiness() -> Dictionary:
	var m := metrics()
	var ind := _ind()
	var grd := _guard()
	var ug := _ug()
	var aethron_ok := ug != null and (ug.aethron_core_claimed or ug.aethron_defeated)
	var guardian_cores: int = int(grd.cores_collected()) if grd != null and grd.has_method("cores_collected") else (int(grd.defeated_count()) if grd != null and grd.has_method("defeated_count") else 0)
	var interplanetary_res := ind != null and ind.research_done.has("aero_interplanetary")

	var items: Array[Dictionary] = [
		{"id": "hull", "label": "Hull Integrity", "ok": has_component("reinforced_hull") and has_component("landing_gear") and int(m.integrity) >= 650,
			"detail": "Integrity %d (need Reinforced Hull + Landing Gear, >=650)" % int(m.integrity)},
		{"id": "engine", "label": "Propulsion System", "ok": has_room("engine_room") and has_component("main_thrusters") and has_component("maneuvering_thrusters"),
			"detail": "Thrust %d kN (need Engine Room + Main & RCS Thrusters)" % int(m.thrust_kn)},
		{"id": "fuel", "label": "Cryogenic Fuel", "ok": has_component("fuel_tank") and fuel_units >= 80,
			"detail": "%d / %d units (need Fuel Tank & >=80 units)" % [fuel_units, int(m.fuel_capacity)]},
		{"id": "navigation", "label": "Astrogation Suite", "ok": has_room("navigation_room") and has_component("sensor_array") and has_component("comm_antenna"),
			"detail": "Nav %d%% (need Navigation Room + Sensor Array + Comm Antenna)" % int(m.nav_score)},
		{"id": "life_support", "label": "Life Support & Airlock", "ok": has_room("life_support") and has_room("airlock"),
			"detail": "Life Support %d%% (need Life Support Room + Airlock)" % int(m.life_support_score)},
		{"id": "power", "label": "Shipboard Reactor & Cooling", "ok": has_room("power_room") and has_component("cooling_radiator") and int(m.power_balance_kw) > 0,
			"detail": "Power %+d kW (need Power Room + Cooling Radiator, surplus > 0)" % int(m.power_balance_kw)},
		{"id": "cargo", "label": "Pressurized Cargo Bay", "ok": has_room("cargo_bay"),
			"detail": "+%d hold slots (need Cargo Bay)" % int(m.cargo_bonus_slots)},
		{"id": "companions", "label": "Companion Habitat Deck", "ok": has_room("companion_habitat"),
			"detail": "%d companion berths (need Companion Habitat)" % int(m.companion_capacity)},
		{"id": "milestone", "label": "Interplanetary Certification", "ok": interplanetary_res and (aethron_ok or guardian_cores > 0),
			"detail": "Research Interplanetary Readiness + Ancient/Guardian milestone (cores never spent)"},
	]
	var passed := 0
	for it in items:
		if bool(it.ok):
			passed += 1
	return {"ready": passed == items.size(), "passed": passed, "total": items.size(), "items": items}


# --- SaveV3 (`ship_4p`) -------------------------------------------------------------------

func to_dict() -> Dictionary:
	var rlist := rooms_built.keys()
	rlist.sort()
	var clist := components_built.keys()
	clist.sort()
	var qlist: Array = []
	for q in queue:
		qlist.append({
			"kind": String(q.kind),
			"id": String(q.id),
			"remaining_ms": int(q.remaining_ms),
			"total_ms": int(q.total_ms),
			"spent": (q.spent as Dictionary).duplicate(true),
		})
	var out := {
		"version": SAVE_VERSION,
		"rooms": rlist,
		"components": clist,
		"queue": qlist,
		"fuel_units": fuel_units,
	}
	var charge := persisted_charge_kj()
	if charge > 0.0:
		out["energy_stored_kj"] = charge
	return out


static func _int_ok(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floor(float(v))


func load_dict(d: Dictionary) -> String:
	if d.is_empty():
		reset()
		return ""
	var required := ["version", "rooms", "components", "queue", "fuel_units"]
	for k in d:
		if not required.has(String(k)) and String(k) != "energy_stored_kj":
			return "ship_4p: unknown field %s" % String(k)
	for k in required:
		if not d.has(k):
			return "ship_4p: missing %s" % k
	if not _int_ok(d.version) or int(d.version) != SAVE_VERSION:
		return "ship_4p: bad version"
	if not (d.rooms is Array) or not (d.components is Array) or not (d.queue is Array):
		return "ship_4p: rooms/components/queue must be arrays"
	if not _int_ok(d.fuel_units) or int(d.fuel_units) < 0:
		return "ship_4p: bad fuel_units"

	var nr := {}
	for r in d.rooms:
		var rs := String(r)
		if not room_defs.has(rs) or nr.has(rs):
			return "ship_4p: invalid room %s" % rs
		nr[rs] = true
	if not nr.has("cockpit") or not nr.has("workshop"):
		return "ship_4p: builtin cockpit/workshop required"

	var nc := {}
	for c in d.components:
		var cs := String(c)
		if not comp_defs.has(cs) or nc.has(cs):
			return "ship_4p: invalid component %s" % cs
		nc[cs] = true

	var nq: Array[Dictionary] = []
	for raw_q in d.queue:
		if not (raw_q is Dictionary):
			return "ship_4p: bad queue item"
		for qk in ["kind", "id", "remaining_ms", "total_ms", "spent"]:
			if not raw_q.has(qk):
				return "ship_4p: queue missing %s" % qk
		var qkind := String(raw_q.kind)
		var qid := String(raw_q.id)
		if qkind == "room" and (not room_defs.has(qid) or nr.has(qid)):
			return "ship_4p: invalid queued room %s" % qid
		elif qkind == "component" and (not comp_defs.has(qid) or nc.has(qid)):
			return "ship_4p: invalid queued component %s" % qid
		elif qkind != "room" and qkind != "component":
			return "ship_4p: bad queue kind %s" % qkind
		if not _int_ok(raw_q.remaining_ms) or not _int_ok(raw_q.total_ms) or int(raw_q.remaining_ms) < 0 or int(raw_q.total_ms) <= 0 or int(raw_q.remaining_ms) > int(raw_q.total_ms):
			return "ship_4p: bad queue timers"
		if not (raw_q.spent is Dictionary):
			return "ship_4p: bad spent dict"
		var sp := {}
		for sk in raw_q.spent:
			if not _int_ok(raw_q.spent[sk]) or int(raw_q.spent[sk]) < 0:
				return "ship_4p: bad spent count"
			sp[String(sk)] = int(raw_q.spent[sk])
		nq.append({
			"kind": qkind, "id": qid,
			"remaining_ms": int(raw_q.remaining_ms), "total_ms": int(raw_q.total_ms), "spent": sp,
		})

	var max_f := 0
	for cid in nc:
		max_f += int(comp_defs.get(cid, {}).get("fuel_capacity", 0))
	if int(d.fuel_units) > max_f:
		return "ship_4p: fuel_units exceeds capacity"

	# Optional Capsule reserve charge (absent in every older save = the default 0 kJ). The capacity comes from the Guardian block restored before.
	var charge := 0.0
	if d.has("energy_stored_kj"):
		var raw: Variant = d.energy_stored_kj
		if not (raw is int or raw is float) or not is_finite(float(raw)) or float(raw) < 0.0:
			return "ship_4p: bad energy_stored_kj"
		if float(raw) > reserve_capacity_kj() + 0.000001:
			return "ship_4p: energy_stored_kj exceeds the reserve capacity"
		charge = minf(float(raw), reserve_capacity_kj())

	rooms_built = nr
	components_built = nc
	queue = nq
	fuel_units = int(d.fuel_units)
	energy_stored_kj = charge
	rev += 1
	return ""
