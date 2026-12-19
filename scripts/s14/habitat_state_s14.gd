class_name HabitatStateS14
extends RefCounted
## Rules for the fixed landing habitat. Existing underwater and player fields own suit resources.

const VERSION := 1
const STORAGE_KJ := 90.0
const RELAY_CELL_KJ := 14.0
const EVA_DRAIN := 100.0 / 180.0
const REFILL_PER_S := 22.0
const EMERGENCY_O2 := 24.0
const GRID_RADIUS := 20.0
const PARTS := ["thruster_core", "life_support_regulator", "quantum_nav_core"]
const PROTECTION := ["rad_lining", "pressure_seal", "spore_filter", "thermal_sheet"]
const FIXED_PLOTS := {
	"habitat_plot_a": [13.2, 0.0, 12.25],
	"habitat_plot_b": [11.6, 0.0, 12.25],
	"habitat_plot_c": [10.0, 0.0, 12.25],
}
const CROPS := {
	"glowroot": "O2 Algae", "starleaf": "O2 Algae",
	"sungrain": "Energy Crystals", "emberpepper": "Energy Crystals", "dewberry": "Bio-Polymer Bulbs",
}
const SEEDS := {
	"seed_glowroot": "O2 Algae Culture", "seed_starleaf": "O2 Algae Culture",
	"seed_sungrain": "Energy Crystal Culture", "seed_emberpepper": "Energy Crystal Culture",
	"seed_dewberry": "Bio-Polymer Culture",
}
const USES := {"O2 Algae": "Oxygen Capsules", "Energy Crystals": "Power Cells", "Bio-Polymer Bulbs": "suit protection"}


var enabled := false
var repaired := false
var recovery_bound := false
var console_seen := false
var relay_on := true
var energy_kj := 0.0
var planters_online := false
var installed: Array = []
var claimed_parts: Array = []
var expedition_complete := false

# Transient context from the live scene.
var refilling := false
var charging := false
var hazard := ""
var _airless_s := 0.0
var _exposure_s := 0.0
var _crop_ms_carry := 0.0


func life_support() -> bool:
	return repaired and relay_on and energy_kj > 0.0


func tick_grid(delta: float, light: int) -> void:
	if not repaired or not relay_on:
		return
	energy_kj = clampf(energy_kj + (4.0 * float(light) / 1000.0 - 0.5) * delta, 0.0, STORAGE_KJ)


func draw_energy(cost: float) -> bool:
	if not life_support() or energy_kj < cost:
		return false
	energy_kj -= cost
	return true


func step_air(tank: UnderwaterState, delta: float, supply: float, drain: float) -> bool:
	refilling = supply > 0.0 and tank.oxygen < tank.max_oxygen()
	var rate := supply if supply > 0.0 else -drain
	tank.oxygen = clampf(tank.oxygen + rate * delta, 0.0, tank.max_oxygen())
	if tank.oxygen > 0.0:
		_airless_s = 0.0
		return false
	_airless_s += delta
	if _airless_s < 3.0:
		return false
	_airless_s -= 3.0
	return true


func step_exposure(kind: String, delta: float, interval: float) -> bool:
	if hazard != kind:
		hazard = kind
		_exposure_s = 0.0
	if interval <= 0.0:
		return false
	_exposure_s += delta
	if _exposure_s < interval:
		return false
	_exposure_s -= interval
	return true


func to_dict() -> Dictionary:
	return {"version": VERSION, "repaired": repaired, "relay_on": relay_on,
		"energy_kj": energy_kj, "planters_online": planters_online, "installed": installed.duplicate(),
		"recovery_bound": recovery_bound, "console_seen": console_seen,
		"claimed_parts": claimed_parts.duplicate(), "expedition_complete": expedition_complete}


func restore(value: Variant) -> bool:
	if not value is Dictionary or value.get("version") != VERSION:
		return false
	for key in value:
		if key not in ["version", "repaired", "relay_on", "energy_kj", "planters_online", "installed", "recovery_bound", "console_seen", "claimed_parts", "expedition_complete"]:
			return false
	var recovery: Variant = value.get("recovery_bound", false)
	var inspected: Variant = value.get("console_seen", false)
	if not recovery is bool or not inspected is bool:
		return false
	for key in ["repaired", "relay_on", "planters_online"]:
		if not value.get(key) is bool:
			return false
	var energy: Variant = value.get("energy_kj")
	if not (energy is int or energy is float) or not is_finite(energy) or energy < 0.0 or energy > STORAGE_KJ:
		return false
	if not value.get("installed") is Array:
		return false
	var seen: Array = value.installed
	var claims: Variant = value.get("claimed_parts", seen)
	var completed: Variant = value.get("expedition_complete", false)
	if not _valid_parts(seen) or not claims is Array or not _valid_parts(claims) or not completed is bool:
		return false
	for part in seen:
		if part not in claims:
			return false
	if completed and seen.size() != PARTS.size():
		return false
	if not value.repaired and (energy > 0.0 or value.planters_online or recovery):
		return false
	repaired = value.repaired
	recovery_bound = recovery
	console_seen = inspected
	relay_on = value.relay_on
	energy_kj = float(energy)
	planters_online = value.planters_online
	installed = seen.duplicate()
	claimed_parts = claims.duplicate()
	expedition_complete = completed
	enabled = true
	return true

static func _valid_parts(parts: Array) -> bool:
	var seen: Array = []
	for part in parts:
		if part not in PARTS or part in seen:
			return false
		seen.append(part)
	return true


func crop_step_ms(delta: float) -> int:
	_crop_ms_carry += delta * 1000.0
	var elapsed := floori(_crop_ms_carry)
	_crop_ms_carry -= elapsed
	return elapsed


static func farm_item_label(id: String, fallback: String) -> String:
	return String(CROPS.get(id, SEEDS.get(id, fallback)))


func planted_powered(entry: Dictionary) -> bool:
	if not life_support() or entry.is_empty() or entry.get("layer") != "surface":
		return false
	var p: Array = entry.pos
	var offset := WorldWrap.wrapped_delta(HomeControllerS11.CENTER, Vector3(p[0], p[1], p[2]))
	return Vector2(offset.x, offset.z).length_squared() <= GRID_RADIUS * GRID_RADIUS
