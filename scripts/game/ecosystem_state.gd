class_name EcosystemState
extends RefCounted
## Phase 4E Living Ecosystem rules (no nodes):
##   - 4 stable bankside pollen pods in Bioluminescent Wetlands
##   - Moth feeding pollinates dormant -> ready (never stacks duplicates)
##   - Harvesting adds 1 wetland_pollen into bag and starts recovery timer (whole ms)
##   - Timers advance during active play on forest_planet (even across chunks),
##     pause on other planets and when closed.
##   - Deterministic 2-phase wetland weather clock (calm / spore_breeze) in whole ms.
## Saved as SaveV3 "ecosystem" block; older saves without it start with fresh defaults.

const STATUS_DORMANT := "dormant"
const STATUS_READY := "ready"
const STATUS_RECOVERING := "recovering"
const VALID_STATUSES := [STATUS_DORMANT, STATUS_READY, STATUS_RECOVERING]

const WEATHER_CALM := "calm"
const WEATHER_BREEZE := "spore_breeze"

var db: ContentDB
## pod_id -> {"status": String, "recover_ms": int}
var pods: Dictionary = {}
var weather_ms: int = 0
var hint_seen := false
var _frac_ms := 0.0
## Phase 4N: when the planet clock is attached it writes weather_ms as a view of its
## weather (calm window / breeze window) and tells the moths when pollen is airborne.
## Neither flag is saved: the planet sets them every tick and on restore.
var external_weather := false
var pollen_air := true


func _init(p_db: ContentDB) -> void:
	db = p_db
	reset()


func cfg(key: String, fallback: Variant = null) -> Variant:
	return db.tune("ecosystem." + key, fallback)


func pod_ids() -> Array:
	return cfg("pod_ids", ["wetland_pod_nw", "wetland_pod_se", "wetland_pod_sw", "wetland_pod_ne"])


func pollen_item() -> String:
	return String(cfg("pollen_item", "wetland_pollen"))


func pollen_recipe() -> String:
	return String(cfg("pollen_recipe", "craft_pollen_ration"))


func recover_duration_ms() -> int:
	return int(cfg("pod_recover_ms", 18000))


func calm_ms() -> int:
	return int(cfg("weather_calm_ms", 14000))


func breeze_ms() -> int:
	return int(cfg("weather_breeze_ms", 10000))


func weather_cycle_ms() -> int:
	return maxi(1000, calm_ms() + breeze_ms())


func reset() -> void:
	pods.clear()
	for id in pod_ids():
		pods[String(id)] = {"status": STATUS_DORMANT, "recover_ms": 0}
	weather_ms = 0
	hint_seen = false
	_frac_ms = 0.0


func tick(delta: float, on_forest: bool) -> void:
	if not on_forest or delta <= 0.0:
		return
	_frac_ms += delta * 1000.0
	var step_ms := int(floor(_frac_ms))
	if step_ms <= 0:
		return
	_frac_ms -= float(step_ms)
	if not external_weather:
		weather_ms = (weather_ms + step_ms) % weather_cycle_ms()
	for id: String in pods:
		var p: Dictionary = pods[id]
		if p.status == STATUS_RECOVERING:
			var left := maxi(0, int(p.recover_ms) - step_ms)
			p.recover_ms = left
			if left == 0:
				p.status = STATUS_DORMANT


func weather_phase() -> String:
	return WEATHER_CALM if weather_ms < calm_ms() else WEATHER_BREEZE


## Deterministic wind strength in [0.22, 1.0] for reeds, foliage, and spore drift.
func wind_strength() -> float:
	var c := float(calm_ms())
	var b := float(breeze_ms())
	var t := float(weather_ms)
	if t < c:
		var edge := clampf((t - (c - 1500.0)) / 1500.0, 0.0, 1.0)
		return lerpf(0.24, 0.60, edge)
	var bt := t - c
	var ramp_in := clampf(bt / 1500.0, 0.0, 1.0)
	var ramp_out := clampf((b - bt) / 1500.0, 0.0, 1.0)
	return lerpf(0.55, 1.0, minf(ramp_in, ramp_out))


func pod_status(pod_id: String) -> String:
	return String(pods.get(pod_id, {}).get("status", STATUS_DORMANT))


func pod_recover_ms(pod_id: String) -> int:
	return int(pods.get(pod_id, {}).get("recover_ms", 0))


## Called when a moth finishes feeding at a lily. Only dormant -> ready.
## Repeated moth visits to an already-ready or recovering pod do nothing.
func pollinate(pod_id: String) -> bool:
	if not pods.has(pod_id):
		return false
	var p: Dictionary = pods[pod_id]
	if p.status != STATUS_DORMANT:
		return false
	p.status = STATUS_READY
	p.recover_ms = 0
	return true


## Harvest one ready pod into bag. Works even when all bag slots are filled if
## an existing pollen stack can accept +1. All-or-nothing on failure.
func harvest(pod_id: String, bag: Inventory, route: ForestRoute = null) -> String:
	if not pods.has(pod_id):
		return "Unknown pollen pod"
	var p: Dictionary = pods[pod_id]
	if p.status == STATUS_RECOVERING:
		return "Pod recovering (%ds left)" % int(ceil(float(p.recover_ms) / 1000.0))
	if p.status != STATUS_READY:
		return "Pod closed: wait for a wetland moth to pollinate it"
	var item_id := pollen_item()
	if bag.space_for(item_id) < 1:
		return "Bag full: make room for %s" % db.item(item_id).get("name", "Wetland pollen")
	bag.add(item_id, 1)
	p.status = STATUS_RECOVERING
	p.recover_ms = recover_duration_ms()
	hint_seen = true
	if route != null:
		route.started = true
	return ""


func to_dict() -> Dictionary:
	var out_pods := {}
	var ids := pods.keys()
	ids.sort()
	for id: String in ids:
		var p: Dictionary = pods[id]
		out_pods[id] = {"status": String(p.status), "recover_ms": int(p.recover_ms)}
	return {
		"pods": out_pods,
		"weather_ms": int(weather_ms),
		"hint_seen": hint_seen,
	}


static func _is_whole_int(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(int(v)) == float(v)


## Strict restore: returns true and applies, or false and leaves state untouched.
func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for k in data:
		if not ["pods", "weather_ms", "hint_seen"].has(k):
			return false
	if not data.get("pods") is Dictionary or not _is_whole_int(data.get("weather_ms")) \
			or not data.get("hint_seen") is bool:
		return false
	var w_ms := int(data.weather_ms)
	if w_ms < 0 or w_ms >= weather_cycle_ms():
		return false
	var known := pod_ids()
	var parsed_pods := {}
	for id in known:
		parsed_pods[String(id)] = {"status": STATUS_DORMANT, "recover_ms": 0}
	for id in data.pods:
		if not id is String or not parsed_pods.has(id):
			return false
		var entry = data.pods[id]
		if not entry is Dictionary:
			return false
		for ek in entry:
			if not ["status", "recover_ms"].has(ek):
				return false
		var st = entry.get("status")
		var rms = entry.get("recover_ms")
		if not st is String or not VALID_STATUSES.has(st) or not _is_whole_int(rms):
			return false
		var ri := int(rms)
		if ri < 0 or ri > recover_duration_ms():
			return false
		if st == STATUS_RECOVERING and ri <= 0:
			return false
		if st != STATUS_RECOVERING and ri != 0:
			return false
		parsed_pods[id] = {"status": st, "recover_ms": ri}
	pods = parsed_pods
	weather_ms = w_ms
	hint_seen = data.hint_seen
	_frac_ms = 0.0
	return true
