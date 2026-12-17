class_name SurvivalS3
extends RefCounted
## Sprint 3 water and cooking rules (no nodes). Hunger and thirst themselves stay in ForestRoute (`state.route`); this adds:
##   * Raw Water: gathered by hand at ponds / streams / wetland shores (find_shore) or passively by a Dew & Rain Collector
##     (a 4S utility, stored per uid, integer ms timer, 4x faster in rain). Purified Water = boiled Raw Water (`water_clean`).
##   * Drinking goes through the one shared use-an-item path (SandboxState4S.use_item): Purified Water +60 Water, Raw Water
##     +22 Water and a short water sickness (`sick_ms`: hunger and thirst drain `sick_drain_mult` times faster).
##   * Meals: timed buffs (Swift: +speed, Hardened / Ward: less damage taken). Buff time and sickness are whole ms of gameplay.
##   * Cooking = the normal crafting rules (GameState1B.craft, bag + locker, atomic) restricted to the recipes in
##     survival_s3.json and to a Field Stove (or the ship galley) in range.
## SaveV3 optional strict block "survival_s3": {version, sick_ms, buffs, collectors, gathered, cooked, kills}.
## Holds GameState1B only through a WeakRef (no RefCounted cycle).

const VERSION := 1
const SAVE_KEYS := ["version", "sick_ms", "buffs", "collectors", "gathered", "cooked", "kills"]
const COLLECTOR_ID := "rain_collector"
const STOVE_ID := "field_stove"
const MAX_BUFF_MS := 600000
const MAX_SICK_MS := 120000

var sick_ms := 0
var buffs: Dictionary = {}          # buff id -> ms left
var collectors: Dictionary = {}     # uid -> {stored, acc_ms}
var gathered := 0                   # flasks filled by hand
var cooked := 0
var kills := 0                      # S3 fauna defeated (also the kill-roll index)
var gather_cd_ms := 0               # runtime only
var _synced_rev := -1
var _gs_ref: WeakRef = null
var _data: SurvivalS3Data


func _init(p_gs = null, p_data: SurvivalS3Data = null) -> void:
	_data = p_data if p_data != null else SurvivalS3Data.load_default()
	bind(p_gs)


func bind(p_gs) -> void:
	_gs_ref = weakref(p_gs) if p_gs != null else null


func _gs():
	return _gs_ref.get_ref() if _gs_ref != null else null


func data() -> SurvivalS3Data:
	return _data


func reset() -> void:
	sick_ms = 0
	buffs.clear()
	collectors.clear()
	gathered = 0
	cooked = 0
	kills = 0
	gather_cd_ms = 0
	_synced_rev = -1


func is_default() -> bool:
	return sick_ms == 0 and buffs.is_empty() and collectors.is_empty() and gathered == 0 and cooked == 0 and kills == 0


# --- time ------------------------------------------------------------------------------------------------------

func tick_ms(dt_ms: int, raining := false) -> void:
	if dt_ms <= 0:
		return
	gather_cd_ms = maxi(0, gather_cd_ms - dt_ms)
	sick_ms = maxi(0, sick_ms - dt_ms)
	for bid in buffs.keys():
		buffs[bid] = int(buffs[bid]) - dt_ms
		if int(buffs[bid]) <= 0:
			buffs.erase(bid)
	_sync_collectors()
	if collectors.is_empty():
		return
	var interval := int(_data.collector_cfg("interval_ms", 60000))
	var cap := int(_data.collector_cfg("capacity", 4))
	var per := int(_data.collector_cfg("per_cycle", 1))
	var mult := int(_data.collector_cfg("rain_mult", 4)) if raining else 1
	for uid: String in collectors:
		var c: Dictionary = collectors[uid]
		if int(c.stored) >= cap:
			c.acc_ms = 0
			continue
		c.acc_ms = int(c.acc_ms) + dt_ms * mult
		while int(c.acc_ms) >= interval and int(c.stored) < cap:
			c.acc_ms = int(c.acc_ms) - interval
			c.stored = mini(cap, int(c.stored) + per)
		if int(c.stored) >= cap:
			c.acc_ms = 0


## Registers new Dew & Rain Collectors and forgets dismantled ones (only when the placed list changed).
func _sync_collectors() -> void:
	var gs = _gs()
	if gs == null or gs.s4s == null:
		return
	if _synced_rev == int(gs.s4s.rev):
		return
	_synced_rev = int(gs.s4s.rev)
	var ids := {}
	for e in gs.s4s.placed_utilities:
		if String(e.id) == COLLECTOR_ID:
			ids[String(e.uid)] = true
			if not collectors.has(String(e.uid)):
				collectors[String(e.uid)] = {"stored": 0, "acc_ms": 0}
	for uid in collectors.keys():
		if not ids.has(uid):
			collectors.erase(uid)


static func placed_collectors(s4s_state) -> Dictionary:
	var out := {}
	if s4s_state != null:
		for e in s4s_state.placed_utilities:
			if String(e.id) == COLLECTOR_ID:
				out[String(e.uid)] = true
	return out


# --- effects on the explorer -----------------------------------------------------------------------------------

## Multiplier on hunger and thirst drain (water sickness).
func drain_mult() -> float:
	return float(_data.water_cfg("sick_drain_mult", 1.6)) if sick_ms > 0 else 1.0


func speed_mult() -> float:
	var m := 1.0
	for bid in buffs:
		m *= float(_data.buff(String(bid)).get("speed_mult", 1.0))
	return m


## Share of incoming damage cut by meal buffs (0..0.5).
func defense_cut() -> float:
	var keep := 1.0
	for bid in buffs:
		keep *= 1.0 - float(_data.buff(String(bid)).get("defense", 0.0))
	return clampf(1.0 - keep, 0.0, 0.5)


func has_buff(bid: String) -> bool:
	return buffs.has(bid)


## Extras of a used item the shared use path does not know: water sickness, antitoxin and buffs. Returns a short note.
func apply_item_extras(eff: Dictionary) -> String:
	var parts: Array[String] = []
	if eff.has("sick_ms"):
		sick_ms = mini(MAX_SICK_MS, maxi(sick_ms, int(eff.sick_ms)))
		parts.append("water sickness")
	if bool(eff.get("cure_sick", false)) and sick_ms > 0:
		sick_ms = 0
		parts.append("sickness cured")
	if eff.has("buff") and eff.buff is Dictionary:
		var bid := String(eff.buff.id)
		if _data.buff(bid).is_empty():
			return ", ".join(parts)
		buffs[bid] = mini(MAX_BUFF_MS, maxi(int(buffs.get(bid, 0)), int(eff.buff.ms)))
		@warning_ignore("integer_division")
		var secs := int(eff.buff.ms) / 1000
		parts.append("%s %ds" % [String(_data.buff(bid).get("name", bid)), secs])
	return ", ".join(parts)


# --- water -----------------------------------------------------------------------------------------------------

## The closest water edge the explorer can reach from `pos` (all coordinates canonical or any lattice image):
## the landing pond / river glade rectangles in `rects` (XZ), then Frontier ponds. Vector3.INF when none.
func find_shore(pos: Vector3, rects: Array, frontier: FrontierState) -> Vector3:
	var reach := float(_data.water_cfg("reach_m", 1.9))
	var here := Vector2(pos.x, pos.z)
	for r: Rect2 in rects:
		var nearest := Vector2(clampf(here.x, r.position.x, r.end.x), clampf(here.y, r.position.y, r.end.y))
		if nearest.distance_to(here) <= reach:
			return Vector3(nearest.x, pos.y, nearest.y)
	if frontier == null:
		return Vector3.INF
	var canon := WorldWrap.wrap_pos(pos)
	if not FrontierState.is_in_frontier(canon):
		return Vector3.INF
	var shift := pos - canon       # lattice image offset: probes below are canonical, the answer is in the caller's frame
	var waters: Array[Rect2] = []
	var seen := {}
	var sea_near := false
	for off in [Vector2.ZERO, Vector2(reach, 0), Vector2(-reach, 0), Vector2(0, reach), Vector2(0, -reach)]:
		var c := FrontierState.world_to_chunk(Vector3(canon.x + off.x, 0.0, canon.z + off.y))
		var key := "%d,%d" % [c.x, c.y]
		if seen.has(key):
			continue
		seen[key] = true
		if SeaIslandsS12.is_sea_chunk(c.x, c.y, frontier.world_seed):
			sea_near = true   # Sprint 12B: the Shallow Sea is a water source too
			continue
		var wr: Rect2 = frontier.generate_chunk_spec(c.x, c.y).water_rect
		if wr.size.x > 0.0:
			waters.append(wr)
	if waters.is_empty() and not sea_near:
		return Vector3.INF
	var radii := [0.0, 0.9, 1.4, 1.9]
	for ri in radii:
		for i in 16:
			var a := float(i) / 16.0 * TAU
			var q := Vector2(canon.x + cos(a) * float(ri), canon.z + sin(a) * float(ri))
			if sea_near and SeaIslandsS12.water_at(WorldWrap.wrap_xz(q), frontier.world_seed):
				return Vector3(q.x, pos.y, q.y) + Vector3(shift.x, 0.0, shift.z)
			for wr in waters:
				if FrontierState.pond_radial(q, wr) <= FrontierState.POND_WATER_RADIUS:
					return Vector3(q.x, pos.y, q.y) + Vector3(shift.x, 0.0, shift.z)
			if float(ri) == 0.0:
				break
	return Vector3.INF


## Fill one flask of Raw Water (cooldown so a held key cannot flood the bag).
func gather(bag: Inventory, locker: Inventory = null) -> Dictionary:
	if gather_cd_ms > 0:
		return {"ok": false, "reason": "", "silent": true}
	var n := int(_data.water_cfg("gather_count", 1))
	if bag.space_for("water_raw") < n:
		return {"ok": false, "reason": "Bag full: no room for a flask of Raw Water"}
	bag.add("water_raw", n)
	gathered += n
	gather_cd_ms = int(_data.water_cfg("gather_cooldown_ms", 900))
	return {"ok": true, "count": n}


func collector_stored(uid: String) -> int:
	return int(collectors.get(uid, {}).get("stored", 0))


## Empty a collector into the bag (as much as fits; the rest stays in the collector).
func collect(uid: String, bag: Inventory) -> Dictionary:
	if not collectors.has(uid):
		return {"ok": false, "reason": "Not a Dew & Rain Collector"}
	var c: Dictionary = collectors[uid]
	var have := int(c.stored)
	if have <= 0:
		return {"ok": false, "reason": "Nothing collected yet"}
	var take := mini(have, bag.space_for("water_raw"))
	if take <= 0:
		return {"ok": false, "reason": "Bag full: no room for Raw Water"}
	bag.add("water_raw", take)
	c.stored = have - take
	return {"ok": true, "count": take, "left": int(c.stored)}


# --- cooking ---------------------------------------------------------------------------------------------------

## Nearest usable cooking place from `pos`: a built Field Stove on this layer, or the ship galley.
## {} when none is in range, else {kind: "stove"|"galley", uid, distance}.
func nearest_cooker(pos: Vector3, layer: String) -> Dictionary:
	var gs = _gs()
	var best := {}
	var best_d := 1e9
	var rng := float(_data.cook_cfg("range_m", 2.6))
	if gs != null and gs.s4s != null:
		for e in gs.s4s.placed_utilities:
			if String(e.id) != STOVE_ID or String(e.layer) != layer:
				continue
			var p: Array = e.pos
			var sp := Vector3(float(p[0]), float(p[1]), float(p[2]))
			var d := WorldWrap.wrapped_delta(pos, sp)
			var flat := Vector2(d.x, d.z).length()
			if flat <= rng and absf(d.y) <= 1.5 and flat < best_d:
				best_d = flat
				best = {"kind": "stove", "uid": String(e.uid), "distance": flat}
	return best


## Cook one recipe. "" on success, otherwise the reason (nothing consumed). The caller checks that a cooker is in range.
func cook(recipe_id: String, gs) -> String:
	if not _data.cooking_recipe_ids().has(recipe_id):
		return "That is not a cooking recipe"
	var err: String = gs.craft(recipe_id)
	if err == "":
		cooked += 1
	return err


## Rows for the cooking window: [{id, name, output, output_name, inputs: [[item_id, need, have]], can}].
func cook_rows(gs) -> Array:
	var rows: Array = []
	for r in (_data.data.get("cooking", {}) as Dictionary).get("recipes", []):
		var rd: Dictionary = gs.db.recipe(String(r.id))
		if rd.is_empty():
			continue
		var ins: Array = []
		var can := true
		for st in rd.inputs:
			var need := int(st.count)
			var have: int = gs.bag.count(String(st.item_id)) + gs.locker.count(String(st.item_id))
			ins.append([String(st.item_id), need, have])
			can = can and have >= need
		var oid := String(rd.output.item_id)
		rows.append({"id": String(r.id), "name": String(r.name), "output": oid,
			"output_name": String(gs.db.item(oid).get("name", oid)), "count": int(rd.output.count), "inputs": ins, "can": can})
	return rows


# --- save ------------------------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	_sync_collectors()
	var b := {}
	var bk := buffs.keys()
	bk.sort()
	for k in bk:
		b[String(k)] = int(buffs[k])
	var c := {}
	var ck := collectors.keys()
	ck.sort()
	for k in ck:
		c[String(k)] = {"stored": int(collectors[k].stored), "acc_ms": int(collectors[k].acc_ms)}
	return {"version": VERSION, "sick_ms": sick_ms, "buffs": b, "collectors": c, "gathered": gathered, "cooked": cooked, "kills": kills}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floorf(float(v))


## "" when valid; never changes state. `placed` = uids of Dew & Rain Collectors in the same save.
static func validate_dict(d: Variant, placed: Dictionary, sdata: SurvivalS3Data = null) -> String:
	var sd := sdata if sdata != null else SurvivalS3Data.load_default()
	if not d is Dictionary:
		return "survival_s3 is not an object"
	for k in SAVE_KEYS:
		if not (d as Dictionary).has(k):
			return "survival_s3 missing %s" % k
	for k in d:
		if not SAVE_KEYS.has(k):
			return "survival_s3 unknown key %s" % k
	if not _whole(d.version) or int(d.version) != VERSION:
		return "survival_s3 version"
	if not _whole(d.sick_ms) or int(d.sick_ms) < 0 or int(d.sick_ms) > MAX_SICK_MS:
		return "survival_s3 sick_ms"
	for k in ["gathered", "cooked", "kills"]:
		if not _whole(d[k]) or int(d[k]) < 0:
			return "survival_s3 %s" % k
	if not d.buffs is Dictionary:
		return "survival_s3 buffs"
	for bid in d.buffs:
		if not bid is String or sd.buff(bid).is_empty() or not _whole(d.buffs[bid]) or int(d.buffs[bid]) < 1 or int(d.buffs[bid]) > MAX_BUFF_MS:
			return "survival_s3 buff %s" % str(bid)
	if not d.collectors is Dictionary:
		return "survival_s3 collectors"
	var cap := int(sd.collector_cfg("capacity", 4))
	var interval := int(sd.collector_cfg("interval_ms", 60000))
	for uid in d.collectors:
		var c = d.collectors[uid]
		if not uid is String or not placed.has(uid) or not c is Dictionary:
			return "survival_s3 collector %s is not a placed Dew & Rain Collector" % str(uid)
		for k in ["stored", "acc_ms"]:
			if not (c as Dictionary).has(k) or not _whole(c[k]) or int(c[k]) < 0:
				return "survival_s3 collector %s %s" % [str(uid), k]
		if int(c.stored) > cap or int(c.acc_ms) >= interval or (c as Dictionary).size() != 2:
			return "survival_s3 collector %s range" % str(uid)
	return ""


func load_dict(d: Dictionary) -> void:
	sick_ms = int(d.sick_ms)
	buffs.clear()
	for bid in d.buffs:
		buffs[String(bid)] = int(d.buffs[bid])
	collectors.clear()
	for uid in d.collectors:
		collectors[String(uid)] = {"stored": int(d.collectors[uid].stored), "acc_ms": int(d.collectors[uid].acc_ms)}
	gathered = int(d.gathered)
	cooked = int(d.cooked)
	kills = int(d.kills)
	gather_cd_ms = 0
	_synced_rev = -1
