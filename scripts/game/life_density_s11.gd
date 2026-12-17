class_name LifeDensityS11
extends RefCounted
## Sprint 11 "Calm Planet": one data-driven multiplier for how much life the home planet shows at once.
## `life_density` in data/definitions/tuning_1b.json (default 1.0 = the calm Sprint 11 baseline; 0 = no ambient life,
## 2 = twice the baseline). It scales, never replaces, the per-system tuning:
##   - Sprint 3 fauna: survival_s3.json fauna_tuning.spawn_chunk_permille and max_total (FaunaS3 / FaunaControllerS3)
##   - 4L / Frontier ambient wildlife: FrontierController.MAX_WILDLIFE_TOTAL
##   - Sprint 7 megafauna: MegafaunaS7.MAX_ACTIVE
## Spawn plans stay deterministic (same seed + same multiplier = same animals); ids, saves and drops are untouched.

const KEY := "life_density"
const DEFAULT := 1.0
const MIN := 0.0
const MAX := 3.0

static var _override := -1.0
static var _cached := -1.0


## The global multiplier (clamped to MIN..MAX).
static func mult() -> float:
	if _override >= 0.0:
		return _override
	if _cached < 0.0:
		var v: Variant = ContentDB.load_default().tune(KEY, DEFAULT)
		_cached = clampf(float(v), MIN, MAX) if (v is float or v is int) else DEFAULT
	return _cached


## Tests / QA only: force a multiplier (-1 = back to the data value).
static func set_override(v: float) -> void:
	_override = clampf(v, MIN, MAX) if v >= 0.0 else -1.0


## A permille chance scaled by the multiplier (0..1000).
static func scale_permille(p: int) -> int:
	return clampi(roundi(float(p) * mult()), 0, 1000)


## A count scaled by the multiplier, never below `min_n`.
static func scale_count(n: int, min_n := 0) -> int:
	return maxi(min_n, roundi(float(n) * mult()))
