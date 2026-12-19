class_name FarmingState
extends RefCounted
## Sprint 3 farming rules (no nodes): Farm Plots are 4S base utilities (`farm_plot`, built from the Sandbox menu, stable uid
## `u4s_N`), so placement, cost, dismantle refund and canonical coordinates already come from SandboxState4S. This state
## only holds what grows in them: plant a seed -> water -> grow (sprout / growing / mature) -> harvest -> replant.
##
## All timers are whole milliseconds on gameplay time (never animation frames). A crop grows at full speed while its plot is
## watered; a dry plot grows at the crop's `dry_rate_pm` (permille; 0 = stops). Watering lasts `water_hold_ms`; rain
## waters every plot by itself (the world clock decides, see PlanetState.is_raining()).
##
## SaveV3 optional strict block "farming_s3": {version, plots: [{uid, pos, crop_id, stage, elapsed_ms, water_ms}],
## harvests, wild_seeds}. Only planted plots are written; `pos` is the plot's canonical position (WorldWrap) and must match
## the placed utility; `stage` is derived and checked on load. Holds GameState1B only through a WeakRef (no RefCounted cycle).

const VERSION := 1
const SAVE_KEYS := ["version", "plots", "harvests", "wild_seeds"]
const PLOT_KEYS := ["uid", "pos", "crop_id", "stage", "elapsed_ms", "water_ms"]
const UTIL_ID := "farm_plot"
const STAGE_SPROUT := 0
const STAGE_GROWING := 1
const STAGE_MATURE := 2
const STAGE_NAMES := ["Sprout", "Growing", "Mature"]

var plots: Dictionary = {}          # uid -> {crop_id, elapsed_ms, water_ms}
var harvests := 0
var wild_seeds := 0                 # seeds found by foraging (stat + deterministic roll index)
var _rem: Dictionary = {}           # uid -> growth remainder (permille * permille * ms), runtime only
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
	plots.clear()
	_rem.clear()
	harvests = 0
	wild_seeds = 0


func is_default() -> bool:
	return plots.is_empty() and harvests == 0 and wild_seeds == 0


# --- placed plots (the 4S utilities) ---------------------------------------------------------------------------

## Entry of a placed Farm Plot utility ({} when `uid` is not one).
func placed(uid: String) -> Dictionary:
	var gs = _gs()
	if gs == null or gs.s4s == null:
		return {}
	if gs.habitat.enabled and gs.habitat.planters_online and HabitatStateS14.FIXED_PLOTS.has(uid):
		return fixed_plot(uid)
	for e in gs.s4s.placed_utilities:
		if String(e.uid) == uid and String(e.id) == UTIL_ID:
			return e
	return {}


static func fixed_plot(uid: String) -> Dictionary:
	return {"id": UTIL_ID, "uid": uid, "pos": HabitatStateS14.FIXED_PLOTS[uid], "layer": "surface"}


static func placed_ids(s4s_state, habitat: HabitatStateS14 = null) -> Dictionary:
	var out := {}
	if s4s_state != null:
		for e in s4s_state.placed_utilities:
			if String(e.id) == UTIL_ID:
				out[String(e.uid)] = e
	if habitat != null and habitat.enabled and habitat.planters_online:
		for uid: String in HabitatStateS14.FIXED_PLOTS:
			out[uid] = fixed_plot(uid)
	return out


## Canonical position of a plot ([x, y, z] as saved by the utility), wrapped onto the planet rectangle.
static func canonical_pos(entry: Dictionary) -> Array:
	var p: Array = entry.get("pos", [0, 0, 0])
	var w := WorldWrap.wrap_pos(Vector3(float(p[0]), float(p[1]), float(p[2])))
	return [snappedf(w.x, 0.01), snappedf(w.y, 0.01), snappedf(w.z, 0.01)]


## Drops state of plots whose utility is gone (dismantled). Returns the removed uids.
func prune() -> Array:
	var ids := placed_ids(_gs().s4s, _gs().habitat) if _gs() != null else {}
	var gone: Array = []
	for uid in plots.keys():
		if not ids.has(uid):
			gone.append(uid)
			plots.erase(uid)
			_rem.erase(uid)
	return gone


# --- queries ---------------------------------------------------------------------------------------------------

func has_crop(uid: String) -> bool:
	return plots.has(uid)


func crop_of(uid: String) -> String:
	return String(plots.get(uid, {}).get("crop_id", ""))


func grow_ms(cid: String) -> int:
	return int(_data.crop(cid).get("grow_ms", 0))


func water_hold_ms(cid: String) -> int:
	return int(_data.crop(cid).get("water_hold_ms", 0))


func stage_for(cid: String, elapsed_ms: int) -> int:
	var g := grow_ms(cid)
	if g <= 0 or elapsed_ms >= g:
		return STAGE_MATURE
	if elapsed_ms * 1000 < g * int(_data.farm_cfg("stage_sprout_pm", 350)):
		return STAGE_SPROUT
	return STAGE_GROWING


func stage(uid: String) -> int:
	if not plots.has(uid):
		return -1
	var r: Dictionary = plots[uid]
	return stage_for(String(r.crop_id), int(r.elapsed_ms))


func stage_name(uid: String) -> String:
	var s := stage(uid)
	return STAGE_NAMES[s] if s >= 0 else "Empty"


func is_mature(uid: String) -> bool:
	return stage(uid) == STAGE_MATURE


func is_watered(uid: String) -> bool:
	return plots.has(uid) and int(plots[uid].water_ms) > 0


## Growth progress 0..1000 (permille).
func progress_pm(uid: String) -> int:
	if not plots.has(uid):
		return 0
	var r: Dictionary = plots[uid]
	var g := grow_ms(String(r.crop_id))
	@warning_ignore("integer_division")
	var pm := int(r.elapsed_ms) * 1000 / g if g > 0 else 1000
	return mini(1000, pm)


## Remaining ms until mature at the current watering (rough: assumes it stays watered).
func ms_left(uid: String) -> int:
	if not plots.has(uid):
		return 0
	var r: Dictionary = plots[uid]
	return maxi(0, grow_ms(String(r.crop_id)) - int(r.elapsed_ms))


func planted_count() -> int:
	return plots.size()


# --- time ------------------------------------------------------------------------------------------------------

## Advances every plot by `dt_ms` of gameplay time. `raining` waters all plots first (rain / wet weather).
## `growth_pm` scales growth only (Sprint 9 spore rain = 1500, i.e. 1.5x); watering timers always run at real time.
## Integer math: the remainder is kept in permille^2 * ms, so 1000 (the default) gives exactly the pre-Sprint 9 result.
func tick_ms(dt_ms: int, raining := false, growth_pm := 1000) -> void:
	if dt_ms <= 0 or plots.is_empty():
		return
	var owner = _gs()
	var habitat: HabitatStateS14 = owner.habitat if owner != null else null
	var powered_growth := habitat != null and habitat.enabled
	var entries := placed_ids(owner.s4s, habitat) if powered_growth else {}
	for uid: String in plots:
		var r: Dictionary = plots[uid]
		var cid := String(r.crop_id)
		var c := _data.crop(cid)
		if c.is_empty():
			continue
		if powered_growth:
			var wet_ms := mini(dt_ms, int(r.water_ms))
			var grow_for := mini(wet_ms, maxi(0, int(c.grow_ms) - int(r.elapsed_ms)))
			if grow_for > 0 and habitat.planted_powered(entries.get(uid, {})) and habitat.draw_energy(float(grow_for) * 0.00024):
				r.elapsed_ms = int(r.elapsed_ms) + grow_for
				r.water_ms = int(r.water_ms) - grow_for
			continue
		var rain_wet := raining and bool(_data.farm_cfg("rain_waters", true))
		if rain_wet:
			r.water_ms = int(c.water_hold_ms)
		var g := int(c.grow_ms)
		if int(r.elapsed_ms) >= g:
			if not rain_wet:
				r.water_ms = maxi(0, int(r.water_ms) - dt_ms)
			continue
		var dry := int(c.get("dry_rate_pm", 0))
		var wet_ms := dt_ms if rain_wet else mini(dt_ms, int(r.water_ms))
		# the watered part of the step grows at full speed, the rest at the crop's dry rate (permille * ms)
		var acc := int(_rem.get(uid, 0)) + (wet_ms * 1000 + (dt_ms - wet_ms) * dry) * maxi(0, growth_pm)
		@warning_ignore("integer_division")
		var gain := acc / 1000000
		_rem[uid] = acc - gain * 1000000
		r.elapsed_ms = mini(g, int(r.elapsed_ms) + gain)
		if not rain_wet:
			r.water_ms = maxi(0, int(r.water_ms) - dt_ms)


# --- actions (all-or-nothing: a refusal changes nothing) -------------------------------------------------------

func plant(uid: String, seed_item: String, bag: Inventory) -> Dictionary:
	if placed(uid).is_empty():
		return {"ok": false, "reason": "No Farm Plot here"}
	if plots.has(uid):
		return {"ok": false, "reason": "Something is already growing here"}
	var cid := _data.crop_for_seed(seed_item)
	if cid == "":
		return {"ok": false, "reason": "That is not a seed"}
	if bag.count(seed_item) < 1:
		return {"ok": false, "reason": "You have no %s" % _item_name(seed_item)}
	bag.remove({seed_item: 1})
	plots[uid] = {"crop_id": cid, "elapsed_ms": 0, "water_ms": 0}
	_rem.erase(uid)
	return {"ok": true, "crop_id": cid, "name": String(_data.crop(cid).name)}


## First seed in the bag in crop order ("" when none).
func first_seed(bag: Inventory) -> String:
	for sid in _data.seed_items():
		if bag.count(String(sid)) > 0:
			return String(sid)
	return ""


func water(uid: String, bag: Inventory) -> Dictionary:
	if not plots.has(uid):
		return {"ok": false, "reason": "Plant a seed first"}
	var r: Dictionary = plots[uid]
	var cid := String(r.crop_id)
	var hold := water_hold_ms(cid)
	if int(r.elapsed_ms) >= grow_ms(cid):
		return {"ok": false, "reason": "Fully grown: harvest it"}
	if int(r.water_ms) >= hold:
		return {"ok": false, "reason": "Already watered"}
	var use := ""
	for wid in _data.farm_cfg("water_item_order", ["water_raw", "water_clean"]):
		if bag.count(String(wid)) > 0:
			use = String(wid)
			break
	if use == "":
		return {"ok": false, "reason": "You need Raw Water or Purified Water in your bag"}
	bag.remove({use: 1})
	r.water_ms = hold
	return {"ok": true, "used": use, "water_ms": hold}


## Harvest a mature crop: the produce goes to the bag (overflow to the ship locker, never lost) plus the seeds back, and the
## plot is empty again, ready to replant.
func harvest(uid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not plots.has(uid):
		return {"ok": false, "reason": "Nothing is growing here"}
	if not is_mature(uid):
		return {"ok": false, "reason": "Not ripe yet (%s)" % stage_name(uid)}
	var c := _data.crop(crop_of(uid))
	var gave := {}
	var to_locker := {}
	var produce := String(c.produce)
	var owner = _gs()
	if owner != null and owner.habitat.enabled:
		# Alternative legacy cultures share processing inputs with their S13 visual family.
		produce = {"starleaf": "glowroot", "emberpepper": "sungrain"}.get(produce, produce)
	var rewards := {produce: int(c.yield_n)}
	if int(c.get("seed_return", 0)) > 0:
		rewards[String(c.seed)] = int(c.seed_return)
	for iid: String in rewards:
		var n: int = rewards[iid]
		var left := bag.add(iid, n)
		if n - left > 0:
			gave[iid] = n - left
		if left > 0:
			if locker != null:
				locker.add(iid, left)
			to_locker[iid] = left
	plots.erase(uid)
	_rem.erase(uid)
	harvests += 1
	return {"ok": true, "crop_id": produce, "gave": gave, "to_locker": to_locker, "name": String(c.name)}


## Seed given back when a plot with a growing crop is dismantled (item conservation).
func take_seed_back(uid: String) -> String:
	if not plots.has(uid):
		return ""
	var cid := crop_of(uid)
	plots.erase(uid)
	_rem.erase(uid)
	return String(_data.crop(cid).get("seed", ""))


# --- foraging --------------------------------------------------------------------------------------------------

## Deterministic wild seed for one harvest of `source_item` at `node_id` ("" for none). The n-th forage anywhere advances
## `wild_seeds`, so no two harvests share a roll and a reload cannot re-roll one.
func wild_seed_roll(node_id: String, source_item: String, charges_left: int) -> String:
	var table: Dictionary = _data.wild_seed_table()
	if not table.has(source_item):
		return ""
	var h: int = absi(("%s|%d|%d" % [node_id, charges_left, wild_seeds]).hash())
	if h % 1000 >= int(_data.farm_cfg("wild_seed_permille", 420)):
		return ""
	var list: Array = table[source_item]
	@warning_ignore("integer_division")
	var idx := (h / 1000) % list.size()
	return String(list[idx])


## Roll and grant a wild seed (bag first, overflow to the locker). Returns the seed id granted ("" for none).
func forage(node_id: String, source_item: String, charges_left: int, bag: Inventory, locker: Inventory) -> String:
	var sid := wild_seed_roll(node_id, source_item, charges_left)
	if sid == "":
		return ""
	var left := bag.add(sid, 1)
	if left > 0 and locker != null:
		locker.add(sid, left)
	wild_seeds += 1
	return sid


func _item_name(iid: String) -> String:
	var gs = _gs()
	return String(gs.db.item(iid).get("name", iid)) if gs != null else iid


# --- save ------------------------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	prune()
	var rows: Array = []
	var uids := plots.keys()
	uids.sort()
	var ids := placed_ids(_gs().s4s, _gs().habitat) if _gs() != null else {}
	for uid in uids:
		var r: Dictionary = plots[uid]
		rows.append({
			"uid": String(uid),
			"pos": canonical_pos(ids[uid]),
			"crop_id": String(r.crop_id),
			"stage": stage_for(String(r.crop_id), int(r.elapsed_ms)),
			"elapsed_ms": int(r.elapsed_ms),
			"water_ms": int(r.water_ms),
		})
	return {"version": VERSION, "plots": rows, "harvests": harvests, "wild_seeds": wild_seeds}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floorf(float(v))


## "" when valid; never changes any state. `placed` = uid -> entry of the Farm Plots in the same save.
static func validate_dict(d: Variant, placed_plots: Dictionary, sdata: SurvivalS3Data = null) -> String:
	var sd := sdata if sdata != null else SurvivalS3Data.load_default()
	if not d is Dictionary:
		return "farming_s3 is not an object"
	for k in SAVE_KEYS:
		if not (d as Dictionary).has(k):
			return "farming_s3 missing %s" % k
	for k in d:
		if not SAVE_KEYS.has(k):
			return "farming_s3 unknown key %s" % k
	if not _whole(d.version) or int(d.version) != VERSION:
		return "farming_s3 version"
	if not _whole(d.harvests) or int(d.harvests) < 0 or not _whole(d.wild_seeds) or int(d.wild_seeds) < 0:
		return "farming_s3 counters"
	if not d.plots is Array:
		return "farming_s3 plots"
	var seen := {}
	for row in d.plots:
		if not row is Dictionary:
			return "farming_s3 plot is not an object"
		for k in PLOT_KEYS:
			if not (row as Dictionary).has(k):
				return "farming_s3 plot missing %s" % k
		for k in row:
			if not PLOT_KEYS.has(k):
				return "farming_s3 plot unknown key %s" % k
		if not row.uid is String or seen.has(row.uid) or not placed_plots.has(row.uid):
			return "farming_s3 plot %s is not a placed Farm Plot" % str(row.uid)
		seen[row.uid] = true
		if not row.crop_id is String or not sd.has_crop(String(row.crop_id)):
			return "farming_s3 unknown crop"
		var c := sd.crop(String(row.crop_id))
		if not _whole(row.elapsed_ms) or int(row.elapsed_ms) < 0 or int(row.elapsed_ms) > int(c.grow_ms):
			return "farming_s3 elapsed_ms"
		if not _whole(row.water_ms) or int(row.water_ms) < 0 or int(row.water_ms) > int(c.water_hold_ms):
			return "farming_s3 water_ms"
		var p = row.pos
		if not p is Array or (p as Array).size() != 3:
			return "farming_s3 pos"
		for v in p:
			if not (v is int or v is float) or not is_finite(float(v)):
				return "farming_s3 pos"
		var here: Array = canonical_pos(placed_plots[row.uid])
		if absf(float(p[0]) - float(here[0])) > 0.05 or absf(float(p[2]) - float(here[2])) > 0.05:
			return "farming_s3 plot %s moved" % str(row.uid)
		var want := FarmingState.new(null, sd).stage_for(String(row.crop_id), int(row.elapsed_ms))
		if not _whole(row.stage) or int(row.stage) != want:
			return "farming_s3 stage"
	return ""


func load_dict(d: Dictionary) -> void:
	plots.clear()
	_rem.clear()
	for row in d.plots:
		plots[String(row.uid)] = {"crop_id": String(row.crop_id), "elapsed_ms": int(row.elapsed_ms), "water_ms": int(row.water_ms)}
	harvests = int(d.harvests)
	wild_seeds = int(d.wild_seeds)
