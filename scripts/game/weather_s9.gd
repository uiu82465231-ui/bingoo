class_name WeatherS9
extends RefCounted
## Sprint 9 bioluminescent weather rules (no nodes, whole-millisecond timers, deterministic from the world seed).
## Three kinds, one at a time:
##   clear       default (a fresh game opens with a long clear window, so every older suite runs unchanged)
##   spore_rain  a misty, softly glowing spore shower: crops grow 1.5x, the spore mist narrows distant sight
##   starfall    a clear, high-luminosity alien night event with drifting starlit motes (no fog)
## The cycle alternates clear and an event. Segment `cycle_idx` has a kind and a length derived from
## (world seed, cycle_idx) only, so the same seed always gives the same weather. `force_weather` overrides the current
## segment (tests / QA); when it runs out the regular cycle continues with the next index.
## Ticked by GameState1B on the home planet only (the Spore moon has no S9 weather).
##
## Optional strict SaveV3 block "weather_s9": {version: 1, kind, remaining_ms, cycle_idx}. Written only when the state
## is not the fresh-game default (opening clear window untouched); older saves without the block load as the default.

const VERSION := 1
const SAVE_KEY := "weather_s9"
const SAVE_KEYS := ["version", "kind", "remaining_ms", "cycle_idx"]

const KIND_CLEAR := "clear"
const KIND_SPORE_RAIN := "spore_rain"
const KIND_STARFALL := "starfall"
const KINDS := [KIND_CLEAR, KIND_SPORE_RAIN, KIND_STARFALL]

const OPENING_CLEAR_MS := 900000                  # 15 min of clear sky at the start of a new game
const CLEAR_MS := [480000, 840000]                # later clear windows: 8..14 min
const EVENT_MS := [150000, 270000]                # spore rain / starfall: 2.5..4.5 min
const SPORE_RAIN_PM := 600                        # share of events that are spore rain (the rest are starfall)
const MAX_SEGMENT_MS := 3600000                   # longest segment accepted from a save or force_weather (1 h)
const MAX_CYCLE := 100000000
const RAMP_MS := 8000                             # visual ease in / out at the start / end of an event
const SALT_LEN := 9101
const SALT_KIND := 9103

## Crop growth in permille per kind (spore rain = 1.5x; integer math: effective_ms = dt_ms * 1500 / 1000).
const CROP_GROWTH_PM := {KIND_CLEAR: 1000, KIND_SPORE_RAIN: 1500, KIND_STARFALL: 1000}
## Peak extra bioluminescence (0..1) and spore-mist fog (0..1) per kind.
const GLOW := {KIND_CLEAR: 0.0, KIND_SPORE_RAIN: 0.6, KIND_STARFALL: 0.9}
const FOG := {KIND_CLEAR: 0.0, KIND_SPORE_RAIN: 1.0, KIND_STARFALL: 0.0}
const NAMES := {KIND_CLEAR: "Clear", KIND_SPORE_RAIN: "Spore Rain", KIND_STARFALL: "Starfall"}

var kind := KIND_CLEAR
var remaining_ms := OPENING_CLEAR_MS
var cycle_idx := 0
var forced := false                # the current segment came from force_weather (cleared at the next transition)
var transitions := 0               # segments entered this session (runtime; QA / debug)
var rev := 0                       # bumps on every kind change (scene resync)
var _elapsed_ms := RAMP_MS         # time in the current segment (runtime only; a loaded segment starts fully faded in)


# --- deterministic cycle ------------------------------------------------------------------------------------------

static func _hash(a: int, b: int, c: int) -> int:
	return PlanetState.hash3(a, b, c)


## Kind of segment `idx` for a world seed: even segments are clear, odd ones an event (spore rain or starfall).
static func kind_for(world_seed: int, idx: int) -> String:
	if idx % 2 == 0:
		return KIND_CLEAR
	return KIND_SPORE_RAIN if _hash(world_seed, idx, SALT_KIND) % 1000 < SPORE_RAIN_PM else KIND_STARFALL


## Length of segment `idx` in ms (segment 0 is the long opening clear window).
static func duration_for(world_seed: int, idx: int) -> int:
	if idx == 0:
		return OPENING_CLEAR_MS
	var pair: Array = CLEAR_MS if idx % 2 == 0 else EVENT_MS
	var lo := int(pair[0])
	var hi := int(pair[1])
	return lo + _hash(world_seed, idx, SALT_LEN) % (hi - lo + 1)


## The next `count` segments after the current one ([{idx, kind, ms}]), for forecasts and tests.
func preview(world_seed: int, count: int) -> Array:
	var out: Array = []
	for i in range(1, count + 1):
		var idx := cycle_idx + i
		out.append({"idx": idx, "kind": kind_for(world_seed, idx), "ms": duration_for(world_seed, idx)})
	return out


func is_default() -> bool:
	return kind == KIND_CLEAR and cycle_idx == 0 and remaining_ms == OPENING_CLEAR_MS and not forced


func reset() -> void:
	kind = KIND_CLEAR
	remaining_ms = OPENING_CLEAR_MS
	cycle_idx = 0
	forced = false
	_elapsed_ms = RAMP_MS
	rev += 1


## Gameplay time passes (home planet). Returns the kinds entered during this step (oldest first; usually empty).
func tick(dt_ms: int, world_seed: int) -> Array:
	var entered: Array = []
	if dt_ms <= 0:
		return entered
	var left := dt_ms
	var guard := 0
	while left > 0 and guard < 64:
		guard += 1
		if left < remaining_ms:
			remaining_ms -= left
			_elapsed_ms = mini(_elapsed_ms + left, MAX_SEGMENT_MS)
			left = 0
		else:
			left -= remaining_ms
			_enter(cycle_idx + 1, world_seed)
			entered.append(kind)
	return entered


func _enter(idx: int, world_seed: int) -> void:
	var was := kind
	cycle_idx = mini(idx, MAX_CYCLE)
	kind = kind_for(world_seed, cycle_idx)
	remaining_ms = duration_for(world_seed, cycle_idx)
	forced = false
	_elapsed_ms = 0
	transitions += 1
	if kind != was:
		rev += 1


## Test / QA override: the current segment becomes `p_kind` for `duration_ms` (the cycle index is kept, so the regular
## cycle resumes with the next index afterwards). Returns false (and changes nothing) for an unknown kind or bad length.
func force_weather(p_kind: String, duration_ms: int) -> bool:
	if not (p_kind in KINDS) or duration_ms <= 0 or duration_ms > MAX_SEGMENT_MS:
		return false
	var was := kind
	kind = p_kind
	remaining_ms = duration_ms
	forced = true
	_elapsed_ms = RAMP_MS
	if kind != was:
		rev += 1
	return true


# --- queries -------------------------------------------------------------------------------------------------------

func is_active() -> bool:
	return kind != KIND_CLEAR


func display_name() -> String:
	return String(NAMES.get(kind, kind))


## Crop growth speed in permille (1000 = 1.0x; spore rain 1500).
func crop_growth_pm() -> int:
	return int(CROP_GROWTH_PM.get(kind, 1000))


func crop_growth_mult() -> float:
	return float(crop_growth_pm()) / 1000.0


## 0..1 ease of the current event (fades in over RAMP_MS after it starts, out over the last RAMP_MS). Clear = 0.
func event_ease() -> float:
	if kind == KIND_CLEAR:
		return 0.0
	var a := clampf(float(_elapsed_ms) / float(RAMP_MS), 0.0, 1.0)
	var b := clampf(float(remaining_ms) / float(RAMP_MS), 0.0, 1.0)
	return minf(a, b)


## Extra bioluminescence 0..1 from the weather (the scene scales it further by the light phase).
func glow_intensity() -> float:
	return float(GLOW.get(kind, 0.0)) * event_ease()


## Spore-mist fog amount 0..1 (only spore rain).
func fog_density() -> float:
	return float(FOG.get(kind, 0.0)) * event_ease()


# --- SaveV3 block ------------------------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"version": VERSION, "kind": kind, "remaining_ms": remaining_ms, "cycle_idx": cycle_idx}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floorf(float(v))


## "" when valid; never changes state.
static func validate_dict(d: Variant) -> String:
	if not (d is Dictionary):
		return "weather_s9: not an object"
	var dd: Dictionary = d
	for k in dd:
		if not (String(k) in SAVE_KEYS):
			return "weather_s9: unknown field %s" % String(k)
	for k in SAVE_KEYS:
		if not dd.has(k):
			return "weather_s9: missing %s" % k
	if not _whole(dd.version) or int(dd.version) != VERSION:
		return "weather_s9: bad version"
	if not (dd.kind is String) or not (String(dd.kind) in KINDS):
		return "weather_s9: bad kind"
	if not _whole(dd.remaining_ms) or int(dd.remaining_ms) <= 0 or int(dd.remaining_ms) > MAX_SEGMENT_MS:
		return "weather_s9: bad remaining_ms"
	if not _whole(dd.cycle_idx) or int(dd.cycle_idx) < 0 or int(dd.cycle_idx) > MAX_CYCLE:
		return "weather_s9: bad cycle_idx"
	return ""


## Loads a block that passed validate_dict.
func load_dict(d: Dictionary) -> void:
	kind = String(d.kind)
	remaining_ms = int(d.remaining_ms)
	cycle_idx = int(d.cycle_idx)
	forced = false
	_elapsed_ms = RAMP_MS
	rev += 1


func debug() -> Dictionary:
	return {"kind": kind, "remaining_ms": remaining_ms, "cycle_idx": cycle_idx, "forced": forced, "transitions": transitions,
		"crop_growth_pm": crop_growth_pm(), "glow": snappedf(glow_intensity(), 0.001), "fog": snappedf(fog_density(), 0.001)}
