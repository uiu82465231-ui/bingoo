class_name FactoryAnalytics
extends RefCounted
## Phase 4P P6 Factory Analytics & Bottleneck Detector (bounded fixed-memory ring buffers).
##
## Owned by IndustryState; holds WeakRef back to IndustryState (zero RefCounted cycles).
## Uses three fixed-length 60-slot ring buffers (1m @ 1s, 5m @ 5s, 30m @ 30s) so RAM
## stays strictly O(1) regardless of session length.

const RING_SIZE := 60
const WINDOWS := {"1m": 1000, "5m": 5000, "30m": 30000}

var _ind_ref: WeakRef
var _rings: Dictionary = {}   # window -> Array[Dictionary]
var _idx: Dictionary = {}     # window -> int head
var _acc_ms: Dictionary = {}  # window -> int ms in current bucket
var _cur: Dictionary = {}     # window -> current accumulating bucket
var _last_moved := 0
var _last_drone_deliv := 0


func _init(p_ind: IndustryState) -> void:
	_ind_ref = weakref(p_ind)
	reset()


func _ind() -> IndustryState:
	return _ind_ref.get_ref() as IndustryState if _ind_ref != null else null


static func _empty_bucket() -> Dictionary:
	return {
		"prod": {}, "cons": {}, "moved": 0, "drone": 0,
		"gen_w": 0, "dem_w": 0, "used_w": 0, "work_m": 0, "tot_m": 0, "samples": 0,
	}


func reset() -> void:
	_rings = {}
	_idx = {}
	_acc_ms = {}
	_cur = {}
	for w in WINDOWS:
		var arr: Array[Dictionary] = []
		for _i in RING_SIZE:
			arr.append(_empty_bucket())
		_rings[w] = arr
		_idx[w] = 0
		_acc_ms[w] = 0
		_cur[w] = _empty_bucket()
	_last_moved = 0
	_last_drone_deliv = 0


func record_produced(outputs: Dictionary) -> void:
	for w in WINDOWS:
		var pd: Dictionary = _cur[w].prod
		for k in outputs:
			pd[String(k)] = int(pd.get(String(k), 0)) + int(outputs[k])


func record_consumed(inputs: Dictionary) -> void:
	for w in WINDOWS:
		var cd: Dictionary = _cur[w].cons
		for k in inputs:
			cd[String(k)] = int(cd.get(String(k), 0)) + int(inputs[k])


func _total_drone_delivered(I: IndustryState) -> int:
	var n := 0
	for id in I.air.drones:
		n += int(I.air.drones[id].get("delivered", 0))
	return n


func sample(dt_ms: int) -> void:
	var I := _ind()
	if I == null or dt_ms <= 0:
		return
	var moved_now := int(I.stats.get("moved", 0))
	var dm := maxi(0, moved_now - _last_moved)
	_last_moved = moved_now
	var d_now := _total_drone_delivered(I)
	var dd := maxi(0, d_now - _last_drone_deliv)
	_last_drone_deliv = d_now

	var sup_w := 0
	var dem_w := 0
	var used_w := 0
	for ns in I.net_stats():
		sup_w += int(ns.get("supply_w", 0))
		dem_w += int(ns.get("demand_w", 0))
		used_w += int(ns.get("used_w", 0))
	var tot_m := 0
	var work_m := 0
	for sid in I.ent:
		if I.kind_of(String(sid)) == "machine":
			tot_m += 1
			if String(I.ent[sid].get("status", "")) == "Working":
				work_m += 1

	for w in WINDOWS:
		var b: Dictionary = _cur[w]
		b.moved = int(b.moved) + dm
		b.drone = int(b.drone) + dd
		b.gen_w = int(b.gen_w) + sup_w
		b.dem_w = int(b.dem_w) + dem_w
		b.used_w = int(b.used_w) + used_w
		b.work_m = int(b.work_m) + work_m
		b.tot_m = int(b.tot_m) + tot_m
		b.samples = int(b.samples) + 1
		_acc_ms[w] = int(_acc_ms[w]) + dt_ms
		var step_b := int(WINDOWS[w])
		while int(_acc_ms[w]) >= step_b:
			_acc_ms[w] = int(_acc_ms[w]) - step_b
			var arr: Array = _rings[w]
			var hi := int(_idx[w])
			arr[hi] = b
			_idx[w] = (hi + 1) % RING_SIZE
			b = _empty_bucket()
			_cur[w] = b


func ring_size(window := "1m") -> int:
	return (_rings.get(window, []) as Array).size()


func summary(window := "1m") -> Dictionary:
	var w := window if WINDOWS.has(window) else "1m"
	var I := _ind()
	var arr: Array = _rings[w]
	var cur: Dictionary = _cur[w]
	var prod := {}
	var cons := {}
	var moved := int(cur.moved)
	var drone := int(cur.drone)
	var samp_tot := int(cur.samples)
	var work_sum := int(cur.work_m)
	var tot_m_sum := int(cur.tot_m)
	var active_buckets := 1 if int(cur.samples) > 0 else 0
	for k in cur.prod:
		prod[k] = int(prod.get(k, 0)) + int(cur.prod[k])
	for k in cur.cons:
		cons[k] = int(cons.get(k, 0)) + int(cur.cons[k])
	for b in arr:
		if int(b.samples) <= 0:
			continue
		active_buckets += 1
		moved += int(b.moved)
		drone += int(b.drone)
		samp_tot += int(b.samples)
		work_sum += int(b.work_m)
		tot_m_sum += int(b.tot_m)
		for k in b.prod:
			prod[k] = int(prod.get(k, 0)) + int(b.prod[k])
		for k in b.cons:
			cons[k] = int(cons.get(k, 0)) + int(b.cons[k])
	var elapsed_min := maxf(1.0 / 60.0, float(maxi(1, active_buckets) * int(WINDOWS[w])) / 60000.0)
	var prod_pm := {}
	var cons_pm := {}
	var net_pm := {}
	var all_keys := {}
	for k in prod:
		all_keys[k] = true
		prod_pm[k] = snappedf(float(prod[k]) / elapsed_min, 0.1)
	for k in cons:
		all_keys[k] = true
		cons_pm[k] = snappedf(float(cons[k]) / elapsed_min, 0.1)
	for k in all_keys:
		net_pm[k] = snappedf(float(prod_pm.get(k, 0.0)) - float(cons_pm.get(k, 0.0)), 0.1)

	var sup_kw := 0.0
	var dem_kw := 0.0
	var bat_j := 0
	var bat_cap := 0
	var stor_used := 0
	var stor_slots := 0
	if I != null:
		for ns in I.net_stats():
			sup_kw += float(ns.get("supply_w", 0)) / 1000.0
			dem_kw += float(ns.get("demand_w", 0)) / 1000.0
			bat_j += int(ns.get("battery_j", 0))
			bat_cap += int(ns.get("battery_cap_j", 0))
		for sid in I.ent:
			if I.kind_of(String(sid)) == "storage":
				var inv: Inventory = I.ent[sid].inv
				stor_used += inv.stacks.size()
				stor_slots += maxi(1, inv.slots)

	return {
		"window": w,
		"produced_total": prod,
		"consumed_total": cons,
		"produced_per_min": prod_pm,
		"consumed_per_min": cons_pm,
		"net_per_min": net_pm,
		"belt_moved_per_min": snappedf(float(moved) / elapsed_min, 0.1),
		"drone_delivered_per_min": snappedf(float(drone) / elapsed_min, 0.1),
		"utilization_pct": snappedf(100.0 * float(work_sum) / float(maxi(1, tot_m_sum)), 0.1) if tot_m_sum > 0 else 0.0,
		"storage_fill_pct": snappedf(100.0 * float(stor_used) / float(maxi(1, stor_slots)), 0.1) if stor_slots > 0 else 0.0,
		"power_supply_kw": snappedf(sup_kw, 0.1),
		"power_demand_kw": snappedf(dem_kw, 0.1),
		"power_surplus_kw": snappedf(sup_kw - dem_kw, 0.1),
		"battery_pct": snappedf(100.0 * float(bat_j) / float(maxi(1, bat_cap)), 0.1) if bat_cap > 0 else 0.0,
		"bottlenecks": detect_bottlenecks(),
	}


func detect_bottlenecks(limit := 16) -> Array[Dictionary]:
	var I := _ind()
	var out: Array[Dictionary] = []
	if I == null:
		return out
	var sev := {"No Power": 0, "Output Full": 1, "No Partner Lift": 2, "Destination Full": 3, "Low Power": 4, "Waiting for Input": 5, "No Recipe": 6}
	for sid in I._sorted_sids():
		if not I.ent.has(sid):
			continue
		var st := String(I.ent[sid].get("status", ""))
		if not sev.has(st):
			continue
		var s: Dictionary = I.outpost.structures[sid]
		var p: Vector3 = s.position
		out.append({
			"sid": sid,
			"name": String(I.bdef(String(s.module_id)).get("name", s.module_id)),
			"reason": st,
			"severity": int(sev[st]),
			"layer": String(s.get("layer_id", "surface")),
			"elevation": int(s.get("elevation", 0)),
			"pos": [snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)],
		})
	out.sort_custom(func(a, b): return int(a.severity) < int(b.severity))
	if out.size() > limit:
		out.resize(limit)
	return out
