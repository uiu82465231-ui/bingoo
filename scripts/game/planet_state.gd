class_name PlanetState
extends RefCounted
## Phase 4N Living Planet rules (no nodes, unit-testable). `state.planet`.
##
## One game clock for the home planet: `world_ms` (whole milliseconds) plus a
## `world_seed`. Everything time-based in 4N is a pure function of
## (seed, world_ms, seg_idx, seg_start_ms) so a reload never restarts a storm
## or re-rolls a reward:
##   - light phase (misty dawn / blue dusk / deep night) from world_ms % day_ms
##   - season (spore / wet) from world_ms / season_ms
##   - weather segments: [calm][forecast][active][ending]; the kind of segment
##     `seg_idx` is hash(seed, seg_idx) weighted by the season at its start.
##     Every `guarantee_every`-th segment is a spore wind (pollen in every season).
##   - the 4E wetland clock (`eco.weather_ms`) becomes a derived view: calm
##     window while calm/rain, breeze window while the spore wind blows.
##   - rain waters open-air (surface) Grow Beds once per rain event
##     (`rained_beds` remembers the event serial per bed).
##   - rare crystal mist: a temporary discovery point, claimed once per event.
##   - factory disturbance: grid cells around Working industrial machines,
##     refreshed once per second of world time (not saved, rebuilt from state).
## Time only advances on the home planet during play (surface, caves, diving,
## any chunk); it pauses on the Spore moon, in the pause menu and while closed.
## SaveV3 block "planet_4n" (optional: older saves start a fresh clock).

const KIND_CALM := "calm"
const KIND_SPORE := "spore_wind"
const KIND_RAIN := "rain"
const KIND_MIST := "crystal_mist"
const KINDS := [KIND_CALM, KIND_SPORE, KIND_RAIN, KIND_MIST]

const PHASE_CALM := "calm"
const PHASE_FORECAST := "forecast"
const PHASE_ACTIVE := "active"
const PHASE_ENDING := "ending"

const SEASONS := ["spore", "wet"]
const LIGHT_DAWN := "misty_dawn"
const LIGHT_DUSK := "blue_dusk"
const LIGHT_NIGHT := "deep_night"

const HINT_IDS := ["forecast", "spore", "pod", "rain", "mist", "grow", "factory"]
const SAVE_KEYS := ["version", "seed", "world_ms", "seg_idx", "seg_start_ms", "rained_beds", "mist_claimed", "hints"]
const MAX_MS := 9007199254740  # far beyond any play session; rejects absurd saves

var db: ContentDB
var eco: EcosystemState = null
var outpost: OutpostState = null
var ind = null                     # IndustryState (duck-typed to keep the rules layer loose)

var world_seed: int = 0
var world_ms: int = 0
var seg_idx: int = 0
var seg_start_ms: int = 0
var rained_beds: Dictionary = {}   # bed sid -> seg_idx of the rain that watered it
var mist_claimed: Array = []       # seg_idx of crystal mist events already claimed (newest last)
var hints: Dictionary = {}         # hint id -> true once shown

var seg: Dictionary = {}           # current segment (derived, rebuilt on restore)
var noisy_cells: Dictionary = {}   # "cx,cz" -> number of Working machines (derived)
var noisy_sources: Array = []      # [Vector3] of Working surface machines (derived)
var _noise_ms := 0
var _frac_ms := 0.0
var events_log: Array = []         # [{seg, kind, start_ms}] segments entered this session (QA/debug)


func _init(p_db: ContentDB) -> void:
	db = p_db
	reset()


func cfg(key: String, fallback: Variant = null) -> Variant:
	return db.tune("planet." + key, fallback) if db != null else fallback


func reset(seed_override: int = -1) -> void:
	world_seed = int(cfg("default_seed", 4242)) if seed_override < 0 else seed_override
	world_ms = 0
	seg_idx = 0
	seg_start_ms = 0
	rained_beds = {}
	mist_claimed = []
	hints = {}
	noisy_cells = {}
	noisy_sources = []
	_noise_ms = 0
	_frac_ms = 0.0
	events_log = []
	seg = _make_segment(0, 0)
	_apply_views()


# --- Deterministic helpers ---------------------------------------------------------------------

static func hash3(a: int, b: int, c: int) -> int:
	var h := (a & 0x7fffffff) * 73856093
	h = (h ^ ((b & 0x7fffffff) * 19349663)) & 0x7fffffff
	h = (h ^ ((c & 0x7fffffff) * 83492791)) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return (h ^ (h >> 16)) & 0x7fffffff


func _range(pair: Variant, salt: int, idx: int) -> int:
	var lo := 10000
	var hi := 10000
	if pair is Array and (pair as Array).size() == 2:
		lo = int(pair[0])
		hi = maxi(lo, int(pair[1]))
	elif pair != null:
		lo = int(pair)
		hi = lo
	return lo + hash3(world_seed, idx, salt) % (hi - lo + 1)


func day_ms() -> int:
	return maxi(60000, int(cfg("day_ms", 480000)))


func season_ms() -> int:
	return maxi(day_ms(), day_ms() * int(cfg("season_days", 3)))


func season_at(ms: int) -> String:
	return SEASONS[(ms / season_ms()) % SEASONS.size()]


func season() -> String:
	return season_at(world_ms)


func day_number() -> int:
	return world_ms / day_ms() + 1


func season_day() -> int:
	return (world_ms % season_ms()) / day_ms() + 1


func day_fraction() -> float:
	return float(world_ms % day_ms()) / float(day_ms())


func light_phase() -> String:
	var f := day_fraction()
	if f < float(cfg("dawn_until", 0.25)):
		return LIGHT_DAWN
	if f < float(cfg("dusk_until", 0.6)):
		return LIGHT_DUSK
	return LIGHT_NIGHT


## Phase 4P P4: deterministic per-mille (0..1000) surface solar light level driven by Planet Clock + weather.
## At world_ms == 0 (fresh pre-clock state), returns 250 (Phase 4M night ambient baseline).
func solar_light_pm(layer_id: String) -> int:
	if layer_id != "surface":
		return 0
	if world_ms <= 0:
		return 250
	var base := 250
	match light_phase():
		LIGHT_DAWN:
			base = 750
		LIGHT_DUSK:
			base = 550
		LIGHT_NIGHT:
			base = 250
	var wk := KIND_CALM
	if seg.has("calm_ms"):
		wk = current_weather()
	elif String(seg.get("phase", PHASE_CALM)) == PHASE_ACTIVE:
		wk = String(seg.get("kind", KIND_CALM))
	match wk:
		KIND_RAIN:
			base = base * 600 / 1000
		KIND_SPORE:
			base = base * 850 / 1000
		KIND_MIST:
			base = mini(1000, base * 1200 / 1000)
	return clampi(base, 0, 1000)


## Segment `idx` that starts at `start_ms`: pure function of (seed, idx, start_ms).
func _make_segment(idx: int, start_ms: int) -> Dictionary:
	var kind := KIND_SPORE
	var s := season_at(start_ms)
	if idx == 0:
		kind = String(cfg("first_kind", KIND_SPORE))
	elif int(cfg("guarantee_every", 3)) > 0 and idx % int(cfg("guarantee_every", 3)) == 0:
		kind = KIND_SPORE
	else:
		var w: Dictionary = (cfg("weights", {}) as Dictionary).get(s, {"calm": 3, "spore_wind": 4, "rain": 3})
		var total := 0
		for k in [KIND_CALM, KIND_SPORE, KIND_RAIN]:
			total += maxi(0, int(w.get(k, 0)))
		kind = KIND_CALM
		if total > 0:
			var roll := hash3(world_seed, idx, 1) % total
			for k in [KIND_CALM, KIND_SPORE, KIND_RAIN]:
				roll -= maxi(0, int(w.get(k, 0)))
				if roll < 0:
					kind = k
					break
		var mist: Dictionary = cfg("crystal_mist", {})
		if kind == KIND_CALM and idx >= int(mist.get("min_segment", 3)) \
				and hash3(world_seed, idx, 7) % 1000 < int(mist.get("chance_pm", 250)):
			kind = KIND_MIST
	var calm := _range(cfg("first_calm_ms", 45000), 2, idx) if idx == 0 else _range(cfg("calm_ms", [60000, 100000]), 2, idx)
	var out := {"idx": idx, "start_ms": start_ms, "kind": kind, "season": s, "calm_ms": calm,
		"forecast_ms": 0, "active_ms": 0, "ending_ms": 0, "site": -1}
	if kind != KIND_CALM:
		var kc: Dictionary = cfg(kind, {})
		out.forecast_ms = int(kc.get("forecast_ms", cfg("forecast_ms", 20000)))
		var act: Variant = kc.get("active_ms", [40000, 55000])
		if idx == 0 and cfg("first_active_ms", null) != null:
			act = cfg("first_active_ms", null)
		out.active_ms = _range(act, 3, idx)
		if kind == KIND_SPORE and s == "spore":
			out.active_ms += int(kc.get("spore_season_bonus_ms", 0))
		out.ending_ms = int(kc.get("ending_ms", 12000))
		if kind == KIND_MIST:
			var sites: Array = kc.get("sites", [])
			out.site = hash3(world_seed, idx, 9) % sites.size() if not sites.is_empty() else -1
	out["total_ms"] = int(out.calm_ms) + int(out.forecast_ms) + int(out.active_ms) + int(out.ending_ms)
	return out


func segment_preview(count: int) -> Array:
	## The next `count` segments from the current one (forecast list for QA / HUD).
	var out: Array = []
	var s := seg
	for i in count:
		out.append({"idx": int(s.idx), "kind": String(s.kind), "start_ms": int(s.start_ms), "total_ms": int(s.total_ms), "season": String(s.season)})
		s = _make_segment(int(s.idx) + 1, int(s.start_ms) + int(s.total_ms))
	return out


# --- Weather queries ---------------------------------------------------------------------------

func seg_elapsed() -> int:
	return world_ms - seg_start_ms


func phase() -> String:
	var e := seg_elapsed()
	if String(seg.kind) == KIND_CALM or e < int(seg.calm_ms):
		return PHASE_CALM
	e -= int(seg.calm_ms)
	if e < int(seg.forecast_ms):
		return PHASE_FORECAST
	e -= int(seg.forecast_ms)
	if e < int(seg.active_ms):
		return PHASE_ACTIVE
	return PHASE_ENDING


func kind() -> String:
	return String(seg.kind)


## The weather felt right now: "calm" until the event's active phase starts.
func current_weather() -> String:
	var p := phase()
	return kind() if (p == PHASE_ACTIVE or p == PHASE_ENDING) else KIND_CALM


## Milliseconds until the current phase ends.
func phase_left_ms() -> int:
	var e := seg_elapsed()
	var bounds := [int(seg.calm_ms), int(seg.forecast_ms), int(seg.active_ms), int(seg.ending_ms)]
	if String(seg.kind) == KIND_CALM:
		return maxi(0, int(seg.total_ms) - e)
	var acc := 0
	for b in bounds:
		acc += int(b)
		if e < acc:
			return acc - e
	return 0


## 0..1 progress through the active+ending window (0 outside it).
func event_progress() -> float:
	var p := phase()
	if p != PHASE_ACTIVE and p != PHASE_ENDING:
		return 0.0
	var e := seg_elapsed() - int(seg.calm_ms) - int(seg.forecast_ms)
	return clampf(float(e) / float(maxi(1, int(seg.active_ms) + int(seg.ending_ms))), 0.0, 1.0)


func is_raining() -> bool:
	return current_weather() == KIND_RAIN


func spore_wind_blowing() -> bool:
	return current_weather() == KIND_SPORE


func mist_active() -> bool:
	return current_weather() == KIND_MIST and not mist_claimed.has(seg_idx)


## Pollen rides the spore wind: moths only carry it to the pods while it blows.
func pollination_open() -> bool:
	return spore_wind_blowing()


## Intensity 0..1 of the current weather (ramps in over the forecast, out over the ending).
func intensity() -> float:
	var p := phase()
	match p:
		PHASE_FORECAST:
			var e := seg_elapsed() - int(seg.calm_ms)
			return 0.25 * clampf(float(e) / float(maxi(1, int(seg.forecast_ms))), 0.0, 1.0)
		PHASE_ACTIVE:
			var e2 := seg_elapsed() - int(seg.calm_ms) - int(seg.forecast_ms)
			return lerpf(0.25, 1.0, clampf(float(e2) / 4000.0, 0.0, 1.0))
		PHASE_ENDING:
			return clampf(float(phase_left_ms()) / float(maxi(1, int(seg.ending_ms))), 0.0, 1.0)
	return 0.0


## Grow Bed speed (per mille): the wet season feeds the soil.
func grow_rate_pm() -> int:
	return int(cfg("wet_grow_rate_pm", 1250)) if season() == "wet" else 1000


## Moth nectar rest (s): moths are busier in the spore season.
func moth_rest_s() -> float:
	return float(cfg("moth_rest_spore_s", 6.0)) if season() == "spore" else float(cfg("moth_rest_wet_s", 9.0))


# --- Tick ----------------------------------------------------------------------------------------

func tick(delta: float, on_home: bool) -> void:
	if not on_home or delta <= 0.0:
		return
	_frac_ms += delta * 1000.0
	var step := int(floor(_frac_ms))
	if step <= 0:
		return
	_frac_ms -= float(step)
	tick_ms(step, true)


func tick_ms(dt_ms: int, on_home: bool = true) -> void:
	if not on_home or dt_ms <= 0:
		_apply_views()
		return
	world_ms += dt_ms
	_advance_segments()
	_apply_views()
	if is_raining():
		_rain_on_beds()
	_noise_ms += dt_ms
	if _noise_ms >= int(cfg("noise_refresh_ms", 1000)):
		_noise_ms = 0
		refresh_noise()


func _advance_segments() -> void:
	var guard := 0
	while world_ms - seg_start_ms >= int(seg.total_ms) and guard < 10000:
		seg_start_ms += int(seg.total_ms)
		seg_idx += 1
		seg = _make_segment(seg_idx, seg_start_ms)
		events_log.append({"seg": seg_idx, "kind": String(seg.kind), "start_ms": seg_start_ms})
		if events_log.size() > 64:
			events_log.pop_front()
		# A new event: last event's watering marks are history.
		for sid in rained_beds.keys():
			if int(rained_beds[sid]) != seg_idx:
				rained_beds.erase(sid)
		guard += 1


## Write the derived views other rules read: the 4E wetland clock and Grow Bed rate.
func _apply_views() -> void:
	if eco != null:
		eco.external_weather = true
		eco.pollen_air = pollination_open()
		var c := eco.calm_ms()
		var b := eco.breeze_ms()
		var p := phase()
		var w := 0
		if spore_wind_blowing():
			var e := seg_elapsed() - int(seg.calm_ms) - int(seg.forecast_ms)
			var span := maxi(1, int(seg.active_ms) + int(seg.ending_ms))
			w = c + clampi(int(float(e) * float(b) / float(span)), 0, b - 1)
		elif p == PHASE_FORECAST and kind() == KIND_SPORE:
			var e2 := seg_elapsed() - int(seg.calm_ms)
			w = (c - 1500) + clampi(int(float(e2) * 1500.0 / float(maxi(1, int(seg.forecast_ms)))), 0, 1499)
		else:
			w = world_ms % maxi(1, c - 1500)
		eco.weather_ms = clampi(w, 0, eco.weather_cycle_ms() - 1)
	if outpost != null:
		outpost.grow_rate_pm = grow_rate_pm()


func _rain_on_beds() -> void:
	if outpost == null:
		return
	var sids := outpost.structures.keys()
	sids.sort()
	for sid in sids:
		var g: Dictionary = outpost.structures[sid]
		if String(g.module_id) != "grow_bed" or String(g.get("layer_id", "surface")) != "surface":
			continue
		if int(rained_beds.get(sid, -1)) == seg_idx:
			continue
		var st := int(g.grow_stage)
		if st < 1 or st >= 4 or g.watered == true:
			continue
		g.watered = true
		g.grow_stage = 2
		rained_beds[String(sid)] = seg_idx


## Rebuild the factory-noise grid from Working surface machines (time-sliced: once a second).
func refresh_noise() -> void:
	noisy_cells = {}
	noisy_sources = []
	if ind == null or outpost == null:
		return
	var cell := float(cfg("noise_cell_m", 8.0))
	var ents: Dictionary = ind.ent
	for sid in ents:
		var e: Dictionary = ents[sid]
		var st := String(e.get("status", ""))
		if st != "Working" and st != "Low Power" and st != "Moving":
			continue
		if not outpost.structures.has(sid):
			continue
		var s: Dictionary = outpost.structures[sid]
		if String(s.get("layer_id", "surface")) != "surface":
			continue
		var p: Vector3 = s.position
		noisy_sources.append(p)
		var k := "%d,%d" % [int(floor(p.x / cell)), int(floor(p.z / cell))]
		noisy_cells[k] = int(noisy_cells.get(k, 0)) + 1


## Nearest Working machine within radius of pos (Vector3.INF when the area is quiet).
func noise_source_near(pos: Vector3, radius := -1.0) -> Vector3:
	if noisy_cells.is_empty():
		return Vector3.INF
	var r := radius if radius > 0.0 else float(cfg("noise_radius_m", 7.0))
	var cell := float(cfg("noise_cell_m", 8.0))
	var cx := int(floor(pos.x / cell))
	var cz := int(floor(pos.z / cell))
	var any := false
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			if noisy_cells.has("%d,%d" % [cx + dx, cz + dz]):
				any = true
	if not any:
		return Vector3.INF
	var best := Vector3.INF
	var bd := r * r
	for p: Vector3 in noisy_sources:
		var d := Vector2(p.x - pos.x, p.z - pos.z).length_squared()
		if d <= bd:
			bd = d
			best = p
	return best


# --- Crystal mist (rare event) -----------------------------------------------------------------

func mist_site() -> Vector3:
	var sites: Array = (cfg(KIND_MIST, {}) as Dictionary).get("sites", [])
	if kind() != KIND_MIST or int(seg.site) < 0 or int(seg.site) >= sites.size():
		return Vector3.INF
	var a: Array = sites[int(seg.site)]
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func mist_rewards() -> Dictionary:
	return (cfg(KIND_MIST, {}) as Dictionary).get("rewards", {"crystal_fragment": 2})


## All-or-nothing: rewards fit the bag (stacks count) or nothing changes and the point stays.
func claim_mist(bag: Inventory) -> Dictionary:
	if not mist_active():
		return {"ok": false, "reason": "The crystal mist has faded"}
	var rw := mist_rewards()
	var ids := rw.keys()
	ids.sort()
	# Check every item (and all together on a scratch copy) so mixed rewards never half-land.
	for iid in ids:
		if bag.space_for(String(iid)) < int(rw[iid]):
			return {"ok": false, "reason": "Bag full: make room to take the mist crystals"}
	if ids.size() > 1 and not _fits_all(bag, rw):
		return {"ok": false, "reason": "Bag full: make room to take the mist crystals"}
	for iid in ids:
		bag.add(String(iid), int(rw[iid]))
	mist_claimed.append(seg_idx)
	while mist_claimed.size() > 16:
		mist_claimed.pop_front()
	return {"ok": true, "rewards": rw}


func _fits_all(bag: Inventory, rw: Dictionary) -> bool:
	var copy := Inventory.new(db, bag.slots)
	for entry: Dictionary in bag.stacks:
		copy.add(String(entry.item_id), int(entry.count))
	for iid in rw:
		if copy.add(String(iid), int(rw[iid])) < int(rw[iid]):
			return false
	return true


# --- Hints ---------------------------------------------------------------------------------------

func hint_once(id: String) -> bool:
	if hints.has(id):
		return false
	hints[id] = true
	return true


# --- Save ----------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var rb := {}
	var keys := rained_beds.keys()
	keys.sort()
	for k in keys:
		rb[String(k)] = int(rained_beds[k])
	var hl: Array = []
	for h in HINT_IDS:
		if hints.has(h):
			hl.append(h)
	return {
		"version": 1,
		"seed": world_seed,
		"world_ms": world_ms,
		"seg_idx": seg_idx,
		"seg_start_ms": seg_start_ms,
		"rained_beds": rb,
		"mist_claimed": mist_claimed.duplicate(),
		"hints": hl,
	}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(int(v)) == float(v)


## Strict restore: true and applied, or false with nothing changed.
func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var d: Dictionary = data
	for k in d:
		if not SAVE_KEYS.has(k):
			return false
	for k in SAVE_KEYS:
		if not d.has(k):
			return false
	if not _whole(d.version) or int(d.version) != 1:
		return false
	for k in ["seed", "world_ms", "seg_idx", "seg_start_ms"]:
		if not _whole(d[k]) or int(d[k]) < 0 or int(d[k]) > MAX_MS:
			return false
	var wms := int(d.world_ms)
	var sidx := int(d.seg_idx)
	var sstart := int(d.seg_start_ms)
	if sstart > wms:
		return false
	if not d.rained_beds is Dictionary or not d.mist_claimed is Array or not d.hints is Array:
		return false
	var rb := {}
	for k in d.rained_beds:
		if not k is String or not _whole(d.rained_beds[k]) or int(d.rained_beds[k]) < 0 or int(d.rained_beds[k]) > sidx:
			return false
		rb[k] = int(d.rained_beds[k])
	var mc: Array = []
	for v in d.mist_claimed:
		if not _whole(v) or int(v) < 0 or int(v) > sidx:
			return false
		mc.append(int(v))
	if mc.size() > 16:
		return false
	var hs := {}
	for h in d.hints:
		if not h is String or not HINT_IDS.has(h):
			return false
		hs[h] = true
	# The saved segment must still contain world_ms (or end exactly there).
	var saved_seed := world_seed
	world_seed = int(d.seed)
	var sg := _make_segment(sidx, sstart)
	world_seed = saved_seed
	if wms - sstart > int(sg.total_ms):
		return false
	world_seed = int(d.seed)
	world_ms = wms
	seg_idx = sidx
	seg_start_ms = sstart
	seg = sg
	rained_beds = rb
	mist_claimed = mc
	hints = hs
	_frac_ms = 0.0
	_noise_ms = 0
	events_log = []
	_advance_segments()
	refresh_noise()
	_apply_views()
	return true


func debug_dict() -> Dictionary:
	return {
		"seed": world_seed,
		"world_ms": world_ms,
		"day": day_number(),
		"light": light_phase(),
		"season": season(),
		"season_day": season_day(),
		"seg_idx": seg_idx,
		"kind": kind(),
		"phase": phase(),
		"weather": current_weather(),
		"phase_left_ms": phase_left_ms(),
		"intensity": snappedf(intensity(), 0.01),
		"pollen_air": pollination_open(),
		"rained_beds": rained_beds.duplicate(),
		"mist_claimed": mist_claimed.duplicate(),
		"mist_site": [mist_site().x, mist_site().y, mist_site().z] if mist_site() != Vector3.INF else [],
		"noisy_cells": noisy_cells.size(),
		"grow_rate_pm": grow_rate_pm(),
	}


# --- QA start state (sets the clock; time still advances through tick_ms) ------------------------

## Jump the clock to `ms` into the first segment of `want_kind` at or after the current one.
## Only for QA start states; normal play never calls this.
func qa_seek(want_kind: String, want_phase: String, extra_ms := 0, max_segments := 200) -> bool:
	var s := seg
	for i in max_segments:
		if String(s.kind) == want_kind:
			var off := 0
			match want_phase:
				PHASE_CALM:
					off = 0
				PHASE_FORECAST:
					off = int(s.calm_ms)
				PHASE_ACTIVE:
					off = int(s.calm_ms) + int(s.forecast_ms)
				PHASE_ENDING:
					off = int(s.calm_ms) + int(s.forecast_ms) + int(s.active_ms)
			seg = s
			seg_idx = int(s.idx)
			seg_start_ms = int(s.start_ms)
			world_ms = seg_start_ms + off + extra_ms
			_apply_views()
			return true
		s = _make_segment(int(s.idx) + 1, int(s.start_ms) + int(s.total_ms))
	return false
