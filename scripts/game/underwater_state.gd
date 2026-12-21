class_name UnderwaterState
extends RefCounted
## Phase 4F Underwater Exploration, Oxygen/Pressure, Diving Equipment & 9-Step Objectives.
## Pure rules (no scene nodes). Saved as SaveV3 "underwater" block; older saves
## without it load cleanly with fresh defaults.

const GEAR_IDS := [
	"basic_rebreather",
	"advanced_oxygen_tank",
	"pressure_suit",
	"underwater_mining_tool",
	"aquatic_pet_gear",
]
const GEAR_RECIPES := {
	"basic_rebreather": "craft_basic_rebreather",
	"advanced_oxygen_tank": "craft_oxygen_tank",
	"pressure_suit": "craft_pressure_suit",
	"underwater_mining_tool": "craft_uw_mining_tool",
	"aquatic_pet_gear": "craft_aquatic_pet_gear",
}
const UW_ZONE_IDS := ["ShallowGlowReef", "AbyssalRootCaverns", "CrystalAbyss"]

var db: ContentDB
var diving := false
var oxygen := 100.0
var depth_m := 0.0
## gear_id -> bool
var equipment: Dictionary = {}
## node_id -> {"charges": int, "recover_ms": int}
var nodes: Dictionary = {}
var discovered_zones: Array = []
var entrance_found := false
var first_dive_done := false
var signal_found := false
var returned_with_loot := false

var _frac_ms := 0.0
var _o2_dmg_t := 0.0
var _press_dmg_t := 0.0


func _init(p_db: ContentDB) -> void:
	db = p_db
	reset()


func cfg(key: String, fallback: Variant = null) -> Variant:
	return db.tune("underwater." + key, fallback)


func node_defs() -> Dictionary:
	return cfg("nodes", {})


func reset() -> void:
	diving = false
	depth_m = 0.0
	equipment.clear()
	for gid in GEAR_IDS:
		equipment[gid] = false
	oxygen = max_oxygen()
	nodes.clear()
	for nid: String in node_defs():
		var d: Dictionary = node_defs()[nid]
		nodes[nid] = {"charges": int(d.get("charges", 2)), "recover_ms": 0}
	discovered_zones = []
	entrance_found = false
	first_dive_done = false
	signal_found = false
	returned_with_loot = false
	_frac_ms = 0.0
	_o2_dmg_t = 0.0
	_press_dmg_t = 0.0


func has_gear(gear_id: String) -> bool:
	return equipment.get(gear_id, false) == true


func equip_gear(gear_id: String, refill := true) -> bool:
	if not GEAR_IDS.has(gear_id):
		return false
	equipment[gear_id] = true
	if refill and not diving:
		oxygen = max_oxygen()
	return true


func max_oxygen() -> float:
	var cap := float(cfg("base_oxygen", 100.0))
	if has_gear("basic_rebreather"):
		cap += float(cfg("rebreather_bonus_o2", 50.0))
	if has_gear("advanced_oxygen_tank"):
		cap += float(cfg("tank_bonus_o2", 80.0))
	return cap


func safe_depth_m() -> float:
	if has_gear("pressure_suit"):
		return float(cfg("suit_safe_depth_m", 45.0))
	if has_gear("basic_rebreather"):
		return float(cfg("rebreather_safe_depth_m", 26.0))
	return float(cfg("base_safe_depth_m", 12.0))


func is_low_oxygen() -> bool:
	return diving and oxygen < max_oxygen() * float(cfg("low_o2_fraction", 0.25))


func is_over_pressure() -> bool:
	return diving and depth_m > safe_depth_m()


## Compute logical depth (0..40m) from world position when diving.
static func depth_for_position(pos: Vector3, is_diving: bool) -> float:
	if not is_diving:
		return 0.0
	if pos.z > -33.0:
		return 4.0
	# Maps z = -33..-81 smoothly to 4m..38m
	return clampf(4.0 + (-33.0 - pos.z) * (34.0 / 48.0), 4.0, 40.0)


func enter_dive(pos: Vector3) -> void:
	diving = true
	entrance_found = true
	first_dive_done = true
	depth_m = depth_for_position(pos, true)
	note_zone("ShallowGlowReef")


func surface() -> void:
	diving = false
	depth_m = 0.0
	_o2_dmg_t = 0.0
	_press_dmg_t = 0.0


func note_zone(zone_id: String) -> void:
	if UW_ZONE_IDS.has(zone_id) and not discovered_zones.has(zone_id):
		discovered_zones.append(zone_id)


func tick(delta: float, on_forest: bool, sprinting := false, o2_drain_mult := 1.0, pressure_immune := false, simulate_oxygen := true, simulate_pressure := true, modal_paused := false) -> Dictionary:
	var out := {"oxygen_dmg": 0, "pressure_dmg": 0}
	if delta <= 0.0:
		return out
	# Node recovery timers tick on forest_planet (across chunks), pause on other planets
	if on_forest:
		_frac_ms += delta * 1000.0
		var step_ms := int(floor(_frac_ms))
		if step_ms > 0:
			_frac_ms -= float(step_ms)
			var defs := node_defs()
			for nid: String in nodes:
				var entry: Dictionary = nodes[nid]
				if int(entry.recover_ms) > 0:
					var left := maxi(0, int(entry.recover_ms) - step_ms)
					entry.recover_ms = left
					if left == 0:
						entry.charges = int(defs.get(nid, {}).get("charges", 2))
	if not on_forest or not diving:
		if simulate_oxygen:
			oxygen = minf(max_oxygen(), oxygen + float(cfg("surface_regen_per_s", 25.0)) * delta)
		_o2_dmg_t = 0.0
		_press_dmg_t = 0.0
		return out
	if modal_paused:
		return out
	# Underwater oxygen drain (Phase 4R: Abyssal Pressure Suit & suit modules reduce drain)
	var drain := float(cfg("oxygen_drain_per_s", 1.0)) * maxf(0.15, o2_drain_mult)
	if sprinting:
		drain *= float(cfg("sprint_drain_mul", 1.8))
	if simulate_oxygen:
		oxygen = maxf(0.0, oxygen - drain * delta)
	if simulate_oxygen and oxygen <= 0.0:
		_o2_dmg_t += delta
		var iv := float(cfg("o2_damage_interval_s", 2.0))
		if _o2_dmg_t >= iv:
			_o2_dmg_t -= iv
			out.oxygen_dmg = 1
	else:
		_o2_dmg_t = 0.0
	if simulate_pressure and is_over_pressure() and not pressure_immune:
		_press_dmg_t += delta
		var piv := float(cfg("pressure_damage_interval_s", 2.0))
		if _press_dmg_t >= piv:
			_press_dmg_t -= piv
			out.pressure_dmg = 1
	else:
		_press_dmg_t = 0.0
	return out


func node_charges(node_id: String) -> int:
	return int(nodes.get(node_id, {}).get("charges", 0))


func node_recover_ms(node_id: String) -> int:
	return int(nodes.get(node_id, {}).get("recover_ms", 0))


func harvest(node_id: String, bag: Inventory) -> String:
	var defs := node_defs()
	if not defs.has(node_id) or not nodes.has(node_id):
		return "Unknown underwater resource"
	var def: Dictionary = defs[node_id]
	var req_tool := String(def.get("requires_tool", ""))
	if req_tool != "" and not has_gear(req_tool):
		var tname := String(db.item(req_tool).get("name", req_tool))
		return "Requires %s (craft at Ship Cargo Locker)" % tname
	var entry: Dictionary = nodes[node_id]
	if int(entry.charges) <= 0:
		return "Resource regenerating (%ds left)" % int(ceil(float(entry.recover_ms) / 1000.0))
	var item_id := String(def.get("item_id", ""))
	if bag.space_for(item_id) < 1:
		return "Bag full: make room for %s" % db.item(item_id).get("name", item_id)
	bag.add(item_id, 1)
	entry.charges = int(entry.charges) - 1
	if int(entry.charges) <= 0:
		entry.recover_ms = int(cfg("resource_recover_ms", 25000))
	return ""


func discover_signal() -> bool:
	if signal_found:
		return false
	signal_found = true
	note_zone("CrystalAbyss")
	return true


## 9-step sequential underwater exploration objective tracker.
func objective_step(bag: Inventory, locker: Inventory) -> int:
	if not entrance_found:
		return 1
	if not first_dive_done:
		return 2
	if bag.count("aqua_crystal") + locker.count("aqua_crystal") == 0 and not has_gear("basic_rebreather"):
		return 3
	if not has_gear("basic_rebreather"):
		return 4
	if not discovered_zones.has("AbyssalRootCaverns"):
		return 5
	if not has_gear("pressure_suit"):
		return 6
	if not discovered_zones.has("CrystalAbyss"):
		return 7
	if not signal_found:
		return 8
	if not returned_with_loot:
		return 9
	return 10


func objective_text(bag: Inventory, locker: Inventory) -> String:
	match objective_step(bag, locker):
		1: return "Underwater [1/9]: Discover the dive vortex in Bioluminescent Wetlands"
		2: return "Underwater [2/9]: Press [V] in the Wetlands pool to dive"
		3: return "Underwater [3/9]: Harvest Aqua crystal in Shallow Glow Reef [E]"
		4: return "Underwater [4/9]: Craft Basic rebreather at Ship Cargo Locker [C]"
		5: return "Underwater [5/9]: Explore north into Abyssal Root Caverns"
		6: return "Underwater [6/9]: Craft Pressure-resistant suit at Ship Cargo Locker [C]"
		7: return "Underwater [7/9]: Dive deeper into Crystal Abyss"
		8: return "Underwater [8/9]: Inspect the Ancient Alien Signal in Crystal Abyss [E]"
		9: return "Underwater [9/9]: Return to the Ship with underwater resources"
		_: return "Underwater exploration complete — ready for Phase 4G Guardians"


func can_pet_dive(pet_kind: String) -> bool:
	if pet_kind == "lumen":
		return has_gear("aquatic_pet_gear")
	return false


func to_dict() -> Dictionary:
	var eq_out := {}
	for gid in GEAR_IDS:
		eq_out[gid] = has_gear(gid)
	var nodes_out := {}
	var nids := nodes.keys()
	nids.sort()
	for nid: String in nids:
		var e: Dictionary = nodes[nid]
		nodes_out[nid] = {"charges": int(e.charges), "recover_ms": int(e.recover_ms)}
	var dz := discovered_zones.duplicate()
	dz.sort()
	return {
		"diving": diving,
		"oxygen": oxygen,
		"depth_m": snappedf(depth_m, 0.01),
		"equipment": eq_out,
		"nodes": nodes_out,
		"discovered_zones": dz,
		"entrance_found": entrance_found,
		"first_dive_done": first_dive_done,
		"signal_found": signal_found,
		"returned_with_loot": returned_with_loot,
	}


static func _is_whole_int(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(int(v)) == float(v)


func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var allowed := ["diving", "oxygen", "depth_m", "equipment", "nodes", "discovered_zones",
		"entrance_found", "first_dive_done", "signal_found", "returned_with_loot"]
	for k in data:
		if not allowed.has(k):
			return false
	if not data.get("diving") is bool or not (data.get("oxygen") is int or data.get("oxygen") is float) \
			or not (data.get("depth_m") is int or data.get("depth_m") is float) \
			or not data.get("equipment") is Dictionary or not data.get("nodes") is Dictionary \
			or not data.get("discovered_zones") is Array:
		return false
	var parsed_eq := {}
	for gid in GEAR_IDS:
		parsed_eq[gid] = false
	for gid in data.equipment:
		if not gid is String or not parsed_eq.has(gid) or not data.equipment[gid] is bool:
			return false
		parsed_eq[gid] = data.equipment[gid]
	var defs := node_defs()
	var parsed_nodes := {}
	for nid: String in defs:
		parsed_nodes[nid] = {"charges": int(defs[nid].get("charges", 2)), "recover_ms": 0}
	for nid in data.nodes:
		if not nid is String or not parsed_nodes.has(nid):
			return false
		var e = data.nodes[nid]
		if not e is Dictionary:
			return false
		for ek in e:
			if not ["charges", "recover_ms"].has(ek):
				return false
		if not _is_whole_int(e.get("charges")) or not _is_whole_int(e.get("recover_ms")):
			return false
		var ch := int(e.charges)
		var rms := int(e.recover_ms)
		if ch < 0 or ch > int(defs[nid].get("charges", 2)) or rms < 0 or rms > int(cfg("resource_recover_ms", 25000)):
			return false
		parsed_nodes[nid] = {"charges": ch, "recover_ms": rms}
	var parsed_dz := []
	for z in data.discovered_zones:
		if not z is String or not UW_ZONE_IDS.has(z) or parsed_dz.has(z):
			return false
		parsed_dz.append(z)
	diving = data.diving
	equipment = parsed_eq
	oxygen = clampf(float(data.oxygen), 0.0, max_oxygen())
	depth_m = maxf(0.0, float(data.depth_m))
	nodes = parsed_nodes
	discovered_zones = parsed_dz
	entrance_found = data.get("entrance_found") == true
	first_dive_done = data.get("first_dive_done") == true
	signal_found = data.get("signal_found") == true
	returned_with_loot = data.get("returned_with_loot") == true
	_frac_ms = 0.0
	_o2_dmg_t = 0.0
	_press_dmg_t = 0.0
	return true
