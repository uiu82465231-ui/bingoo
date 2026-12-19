class_name UndergroundState
extends RefCounted
## Pure-rules Phase 4K 5-Layer Underground World, Excavation Deltas, Survival Hazards,
## Underground Equipment, Fog of War, Elevator Network, Ruins Progress & Aethron State.
## Persisted in SaveV3 under the optional "underground_4k" block (100% backwards-compatible
## with SaveV1/V2 and pre-4K SaveV3 files).

const DEF_PATH := "res://data/definitions/underground_4k.json"
const ALL_LAYERS := [
	"surface", "underground_l1", "underground_l2",
	"underground_l3", "underground_l4", "underground_l5",
]
const GEAR_IDS := [
	"portable_air_filter",
	"enhanced_explorer_lamp",
	"thermal_protection_module",
	"advanced_air_filter",
	"emergency_oxygen_canister",
	"deep_mining_upgrade",
]
const GEAR_RECIPES := {
	"portable_air_filter": "craft_portable_air_filter",
	"enhanced_explorer_lamp": "craft_enhanced_explorer_lamp",
	"thermal_protection_module": "craft_thermal_protection_module",
	"advanced_air_filter": "craft_advanced_air_filter",
	"deep_mining_upgrade": "craft_deep_mining_upgrade",
}

var _db: ContentDB
var defs: Dictionary = {}
var current_layer := "surface"
var world_seed := FrontierState.DEFAULT_SEED
var generator_version := CaveGenerator.GENERATOR_VERSION
var return_pos := CaveState.SURFACE_RETURN

var discovered_layers: Dictionary = {}   # layer_id -> true
var explored_rooms: Dictionary = {}      # "layer_id:room_id" -> true
var destroyed_walls: Dictionary = {}     # wall_id -> true
var wall_hp: Dictionary = {}             # wall_id -> remaining int HP
var unlocked_elevators: Dictionary = {}  # layer_id -> true
var owned_gear: Dictionary = {}          # gear_id -> true

# L-5 Forgotten Civilization progress & Aethron miniboss
var ruins_switches: Dictionary = {}      # switch_id -> true
var ruins_machine_repaired := false
var ruins_vault_opened := false
var ruins_logs_found: Dictionary = {}    # log_id -> true
var ruins_scanned: Dictionary = {}       # obj_id -> true
var aethron_defeated := false
var aethron_core_claimed := false

# Underground survival meters (0..100, ticked on game time only)
var gas_exposure := 0.0
var heat_exposure := 0.0
var ug_oxygen := 100.0
var in_safe_zone := false
var active_hazard := ""
var _dmg_accum_ms := 0


func _init(p_db: ContentDB = null) -> void:
	_db = p_db
	_load_defs()
	reset()


func _load_defs() -> void:
	if FileAccess.file_exists(DEF_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DEF_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			defs = parsed


func reset() -> void:
	current_layer = "surface"
	world_seed = FrontierState.DEFAULT_SEED
	generator_version = CaveGenerator.GENERATOR_VERSION
	return_pos = CaveState.SURFACE_RETURN
	discovered_layers = {"surface": true}
	explored_rooms.clear()
	destroyed_walls.clear()
	wall_hp.clear()
	unlocked_elevators = {"surface": true}
	owned_gear.clear()
	ruins_switches.clear()
	ruins_machine_repaired = false
	ruins_vault_opened = false
	ruins_logs_found.clear()
	ruins_scanned.clear()
	aethron_defeated = false
	aethron_core_claimed = false
	gas_exposure = 0.0
	heat_exposure = 0.0
	ug_oxygen = 100.0
	in_safe_zone = true
	active_hazard = ""
	_dmg_accum_ms = 0


func is_underground() -> bool:
	return current_layer != "surface"


func ensure_seed(p_seed: int) -> int:
	if p_seed > 0:
		world_seed = p_seed
	return world_seed


func is_discovered(lid: String) -> bool:
	return discovered_layers.has(lid)


func exit_to_surface() -> Vector3:
	enter_layer("surface")
	return return_pos


func layer_def(lid: String = "") -> Dictionary:
	var k := lid if lid != "" else current_layer
	return defs.get("layers", {}).get(k, {})


func layer_y(lid: String = "") -> float:
	var k := lid if lid != "" else current_layer
	return CaveGenerator.layer_y(k)


func wall_def(wall_type: String) -> Dictionary:
	return defs.get("destructible_walls", {}).get(wall_type, {})


func creature_def(species_id: String) -> Dictionary:
	return defs.get("creatures", {}).get(species_id, {})


func aethron_def() -> Dictionary:
	return defs.get("aethron", {})


func current_spec() -> Dictionary:
	if not is_underground():
		return {}
	return CaveGenerator.generate_layer(world_seed, current_layer, generator_version)


func spec_for(lid: String) -> Dictionary:
	if lid == "surface":
		return {}
	return CaveGenerator.generate_layer(world_seed, lid, generator_version)


# --- Layer Transitions & Fog of War ----------------------------------------

func enter_layer(lid: String, p_seed := 0) -> Dictionary:
	if not ALL_LAYERS.has(lid):
		return {"ok": false, "reason": "Unknown layer"}
	if p_seed > 0:
		world_seed = p_seed
	current_layer = lid
	discovered_layers[lid] = true
	gas_exposure = 0.0
	heat_exposure = 0.0
	_dmg_accum_ms = 0
	if lid == "surface":
		ug_oxygen = 100.0
		return {"ok": true, "layer_id": "surface", "spawn": return_pos}
	var spec := current_spec()
	var sp: Vector3 = spec.get("entry_pos", Vector3(0.0, layer_y(lid), 1.5))
	var r := CaveGenerator.room_at(spec, sp)
	if not r.is_empty():
		mark_room_explored(lid, String(r.id))
	return {"ok": true, "layer_id": lid, "spawn": sp, "spec": spec}


func mark_room_explored(lid: String, room_id: String) -> bool:
	if lid == "" or room_id == "":
		return false
	var k := "%s:%s" % [lid, room_id]
	if explored_rooms.has(k):
		return false
	explored_rooms[k] = true
	return true


func is_room_explored(lid: String, room_id: String) -> bool:
	return explored_rooms.has("%s:%s" % [lid, room_id])


func explored_count_in_layer(lid: String) -> int:
	var prefix := lid + ":"
	var n := 0
	for k: String in explored_rooms:
		if k.begins_with(prefix):
			n += 1
	return n


func unlock_elevator(lid: String) -> void:
	if ALL_LAYERS.has(lid):
		unlocked_elevators[lid] = true
		discovered_layers[lid] = true


func elevator_destinations() -> Array[String]:
	var out: Array[String] = []
	for lid: String in ALL_LAYERS:
		if unlocked_elevators.has(lid) or discovered_layers.has(lid):
			out.append(lid)
	return out


# --- Destructible Walls & Excavation Rules ---------------------------------

func is_wall_destroyed(wall_id: String) -> bool:
	return destroyed_walls.has(wall_id)


func wall_remaining_hp(wall_id: String, wall_type: String) -> int:
	if destroyed_walls.has(wall_id):
		return 0
	if wall_hp.has(wall_id):
		return int(wall_hp[wall_id])
	return maxi(1, int(wall_def(wall_type).get("hardness", 2)))


func check_wall_tool(wall_type: String, res4j: HarvestState) -> Dictionary:
	var wd := wall_def(wall_type)
	if wd.is_empty():
		return {"ok": false, "reason": "Unknown wall"}
	var fam := String(wd.get("required_tool", "mining"))
	var req_t := int(wd.get("required_tier", 1))
	var cur_t := res4j.tool_tier(fam) if res4j != null else 1
	if cur_t < req_t:
		var flbl := "Mining Tool" if fam == "mining" else "Cutting Tool"
		return {"ok": false, "reason": "Requires Tier %d %s (have Tier %d)" % [req_t, flbl, cur_t], "required_tier": req_t, "required_family": fam}
	return {"ok": true, "reason": "", "required_tier": req_t, "required_family": fam}


func wall_excavate_ms(wall_type: String, res4j: HarvestState) -> float:
	var wd := wall_def(wall_type)
	var base := float(wd.get("harvest_ms", 600))
	var fam := String(wd.get("required_tool", "mining"))
	var spd := res4j.tool_speed_multiplier(fam) if res4j != null else 1.0
	if has_gear("deep_mining_upgrade"):
		spd *= 1.35
	return maxf(200.0, base / maxf(0.5, spd))


func excavate_hit(wall_id: String, wall_type: String, wall_pos: Vector3, res4j: HarvestState, bag: Inventory) -> Dictionary:
	if destroyed_walls.has(wall_id):
		return {"ok": false, "reason": "Wall already excavated"}
	var chk := check_wall_tool(wall_type, res4j)
	if not chk.ok:
		return chk
	var rem := wall_remaining_hp(wall_id, wall_type) - 1
	if rem > 0:
		wall_hp[wall_id] = rem
		return {"ok": true, "destroyed": false, "remaining_hp": rem}
	# Wall broken! Record permanent delta & grant yield safely (never lose yield if bag full!)
	wall_hp.erase(wall_id)
	destroyed_walls[wall_id] = true
	var wd := wall_def(wall_type)
	var y_item := String(wd.get("yield_item", "basalt_core"))
	var y_cnt := maxi(1, int(wd.get("yield_count", 1)))
	var dropped_as_loot := false
	var added := 0
	if bag != null and bag.space_for(y_item) >= y_cnt:
		bag.add(y_item, y_cnt)
		added = y_cnt
		if res4j != null:
			res4j.discover_resource(y_item)
	elif res4j != null:
		# Bag full: persist exact yield as world loot pod at wall_pos so ZERO items are lost!
		var lid := "loot_wall_" + wall_id
		if not res4j.loot_drops.has(lid):
			res4j.loot_drops[lid] = {
				"id": lid,
				"item_id": y_item,
				"count": y_cnt,
				"position": Vector3(snappedf(wall_pos.x, 0.01), snappedf(wall_pos.y, 0.01), snappedf(wall_pos.z, 0.01)),
				"claimed": false,
				"species_id": "excavation",
				"respawn_ms": 0,
			}
		dropped_as_loot = true
	return {
		"ok": true,
		"destroyed": true,
		"remaining_hp": 0,
		"yield_item": y_item,
		"yield_count": y_cnt,
		"added": added,
		"dropped_as_loot": dropped_as_loot,
	}


# --- Equipment & L-5 Ruins Mechanics ---------------------------------------

func has_gear(gear_id: String) -> bool:
	return owned_gear.has(gear_id)


func grant_gear(gear_id: String) -> bool:
	if gear_id == "" or owned_gear.has(gear_id):
		return false
	owned_gear[gear_id] = true
	return true


func use_o2_canister(bag: Inventory) -> Dictionary:
	if bag == null or bag.count("emergency_oxygen_canister") < 1:
		return {"ok": false, "reason": "No Emergency Oxygen Canister in bag"}
	if ug_oxygen >= 99.0:
		return {"ok": false, "reason": "Oxygen already full"}
	bag.remove({"emergency_oxygen_canister": 1})
	ug_oxygen = minf(100.0, ug_oxygen + 60.0)
	return {"ok": true, "oxygen": ug_oxygen}


func activate_switch(switch_id: String) -> bool:
	if ruins_switches.has(switch_id):
		return false
	ruins_switches[switch_id] = true
	if ruins_switches.size() >= 2 and ruins_machine_repaired:
		ruins_vault_opened = true
	return true


func repair_ruins_machine(bag: Inventory, locker: Inventory) -> Dictionary:
	if ruins_machine_repaired:
		return {"ok": false, "reason": "Ancient Conduit Generator already online"}
	var have := (bag.count("proto_tech_fragment") if bag != null else 0) + (locker.count("proto_tech_fragment") if locker != null else 0)
	if have < 2:
		return {"ok": false, "reason": "Need 2 Proto-Tech Fragments to repair Ancient Conduit (have %d/2)" % have}
	var take_b := mini(2, bag.count("proto_tech_fragment") if bag != null else 0)
	if take_b > 0:
		bag.remove({"proto_tech_fragment": take_b})
	var rem := 2 - take_b
	if rem > 0 and locker != null:
		locker.remove({"proto_tech_fragment": rem})
	ruins_machine_repaired = true
	if ruins_switches.size() >= 2:
		ruins_vault_opened = true
	return {"ok": true, "vault_opened": ruins_vault_opened}


func claim_aethron_core(bag: Inventory, res4j: HarvestState) -> Dictionary:
	if not aethron_defeated:
		return {"ok": false, "reason": "Defeat Aethron first"}
	if aethron_core_claimed:
		return {"ok": false, "reason": "Ancient Technology Core already claimed"}
	if bag != null and bag.space_for("ancient_technology_core") < 1:
		return {"ok": false, "reason": "Bag full: make 1 slot for Ancient Technology Core"}
	if bag != null:
		bag.add("ancient_technology_core", 1)
	aethron_core_claimed = true
	if res4j != null:
		res4j.discover_resource("ancient_technology_core")
	return {"ok": true}


# --- Underground Survival Tick (Game Time Only) ----------------------------

func tick(delta: float, ppos: Vector3, near_shelter: bool, near_purifier: bool, near_o2_vent: bool, is_diving: bool, uw_state: UnderwaterState, ui_paused: bool, simulate_oxygen := true) -> Dictionary:
	var ev := {"hazard_dmg": 0, "warning": ""}
	if not is_underground() or ui_paused or delta <= 0.0:
		if not is_underground():
			gas_exposure = maxf(0.0, gas_exposure - delta * 25.0)
			heat_exposure = maxf(0.0, heat_exposure - delta * 25.0)
			ug_oxygen = minf(100.0, ug_oxygen + delta * 30.0)
			active_hazard = ""
			in_safe_zone = true
		return ev

	var spec := current_spec()
	var room := CaveGenerator.room_at(spec, ppos)
	if not room.is_empty():
		mark_room_explored(current_layer, String(room.id))
	in_safe_zone = near_shelter or (not room.is_empty() and bool(room.get("safe_zone", false)))

	var in_spore := false
	var in_volc_gas := false
	var in_heat := false
	var p2 := Vector2(ppos.x, ppos.z)
	for hz: Dictionary in spec.get("hazard_zones", []):
		if (hz.rect as Rect2).has_point(p2):
			var hk := String(hz.kind)
			if hk == "spore_gas":
				in_spore = true
			elif hk == "volcanic_gas":
				in_volc_gas = true
			elif hk == "thermal_heat":
				in_heat = true

	active_hazard = ""
	# 1. Toxic Spore / Volcanic Gas
	var gas_protected := in_safe_zone or near_purifier or has_gear("advanced_air_filter") or (in_spore and has_gear("portable_air_filter"))
	if (in_spore or in_volc_gas) and not gas_protected:
		gas_exposure = minf(100.0, gas_exposure + delta * (12.0 if in_volc_gas else 9.0))
		active_hazard = "VOLCANIC GAS! Craft Advanced Air Filter or build Air Purifier" if in_volc_gas else "TOXIC SPORES! Craft Portable Air Filter or build Air Purifier"
	else:
		gas_exposure = maxf(0.0, gas_exposure - delta * 18.0)

	# 2. Extreme Thermal Heat (L-4)
	var heat_protected := in_safe_zone or has_gear("thermal_protection_module")
	if in_heat and not heat_protected:
		heat_exposure = minf(100.0, heat_exposure + delta * 11.0)
		active_hazard = "EXTREME HEAT! Craft Thermal Protection Module or rest in Safe Alcove"
	else:
		heat_exposure = maxf(0.0, heat_exposure - delta * 18.0)

	# S14 uses the same shelter and vent checks for the canonical tank.
	ev["air_supply"] = near_o2_vent or in_safe_zone
	if simulate_oxygen:
		# 3. Underground Oxygen (L-3 diving / deep thin air)
		var has_rebreather := uw_state != null and uw_state.has_gear("basic_rebreather")
		if near_o2_vent or in_safe_zone:
			ug_oxygen = minf(100.0, ug_oxygen + delta * 28.0)
		elif current_layer == "underground_l3" and is_diving:
			var o2_rate := 4.5 if has_rebreather else 9.0
			ug_oxygen = maxf(0.0, ug_oxygen - delta * o2_rate)
			if ug_oxygen < 30.0:
				active_hazard = "LOW OXYGEN! Swim to Oxygen Vent or use Emergency O2 Canister"
		elif current_layer in ["underground_l4", "underground_l5"] and not has_gear("advanced_air_filter") and not has_rebreather:
			ug_oxygen = maxf(0.0, ug_oxygen - delta * 0.8)
		else:
			ug_oxygen = minf(100.0, ug_oxygen + delta * 16.0)

	# Periodic hazard damage (1 HP every 2500ms while meter maxed / O2 depleted)
	var lethal := gas_exposure >= 100.0 or heat_exposure >= 100.0 or (simulate_oxygen and ug_oxygen <= 0.0)
	if lethal:
		_dmg_accum_ms += int(round(delta * 1000.0))
		if _dmg_accum_ms >= 2500:
			_dmg_accum_ms -= 2500
			ev.hazard_dmg = 1
			# 4W-02D: biological only when spore gas is the sole reason for this point (not volcanic gas, heat or air).
			ev["hazard_bio"] = in_spore and not in_volc_gas and gas_exposure >= 100.0 and heat_exposure < 100.0 and (not simulate_oxygen or ug_oxygen > 0.0)
			ev.warning = active_hazard if active_hazard != "" else "Environmental hazard!"
	else:
		_dmg_accum_ms = 0
	return ev


# --- SaveV3 Serialization ("underground_4k") -------------------------------

func to_dict() -> Dictionary:
	var dl := discovered_layers.keys(); dl.sort()
	var er := explored_rooms.keys(); er.sort()
	var dw := destroyed_walls.keys(); dw.sort()
	var ue := unlocked_elevators.keys(); ue.sort()
	var og := owned_gear.keys(); og.sort()
	var rs := ruins_switches.keys(); rs.sort()
	var rl := ruins_logs_found.keys(); rl.sort()
	var rsc := ruins_scanned.keys(); rsc.sort()
	var whp := {}
	for k in wall_hp:
		whp[String(k)] = int(wall_hp[k])
	return {
		"current_layer": current_layer,
		"world_seed": int(world_seed),
		"generator_version": int(generator_version),
		"return_pos": [snappedf(return_pos.x, 0.01), snappedf(return_pos.y, 0.01), snappedf(return_pos.z, 0.01)],
		"discovered_layers": dl,
		"explored_rooms": er,
		"destroyed_walls": dw,
		"wall_hp": whp,
		"unlocked_elevators": ue,
		"owned_gear": og,
		"ruins_switches": rs,
		"ruins_machine_repaired": ruins_machine_repaired,
		"ruins_vault_opened": ruins_vault_opened,
		"ruins_logs_found": rl,
		"ruins_scanned": rsc,
		"aethron_defeated": aethron_defeated,
		"aethron_core_claimed": aethron_core_claimed,
		"ug_oxygen": int(round(ug_oxygen)),
	}


func load_dict(d) -> PackedStringArray:
	var errs := PackedStringArray()
	if typeof(d) != TYPE_DICTIONARY:
		errs.append("underground_4k must be a Dictionary")
		return errs
	var cl := String(d.get("current_layer", "surface"))
	if not ALL_LAYERS.has(cl):
		errs.append("underground_4k: unknown current_layer '%s'" % cl)
		return errs
	var rp = GameState1B.array_to_vec(d.get("return_pos", [CaveState.SURFACE_RETURN.x, CaveState.SURFACE_RETURN.y, CaveState.SURFACE_RETURN.z]))
	if rp == null:
		errs.append("underground_4k: bad return_pos")
		return errs
	current_layer = cl
	world_seed = maxi(1, int(d.get("world_seed", FrontierState.DEFAULT_SEED)))
	generator_version = maxi(1, int(d.get("generator_version", CaveGenerator.GENERATOR_VERSION)))
	return_pos = rp as Vector3
	discovered_layers = {"surface": true}
	for x in d.get("discovered_layers", []):
		discovered_layers[String(x)] = true
	explored_rooms.clear()
	for x in d.get("explored_rooms", []):
		explored_rooms[String(x)] = true
	destroyed_walls.clear()
	for x in d.get("destroyed_walls", []):
		destroyed_walls[String(x)] = true
	wall_hp.clear()
	var whp_in = d.get("wall_hp", {})
	if typeof(whp_in) == TYPE_DICTIONARY:
		for k in whp_in:
			wall_hp[String(k)] = maxi(1, int(whp_in[k]))
	unlocked_elevators = {"surface": true}
	for x in d.get("unlocked_elevators", []):
		unlocked_elevators[String(x)] = true
	owned_gear.clear()
	for x in d.get("owned_gear", []):
		owned_gear[String(x)] = true
	ruins_switches.clear()
	for x in d.get("ruins_switches", []):
		ruins_switches[String(x)] = true
	ruins_machine_repaired = d.get("ruins_machine_repaired", false) == true
	ruins_vault_opened = d.get("ruins_vault_opened", false) == true
	ruins_logs_found.clear()
	for x in d.get("ruins_logs_found", []):
		ruins_logs_found[String(x)] = true
	ruins_scanned.clear()
	for x in d.get("ruins_scanned", []):
		ruins_scanned[String(x)] = true
	aethron_defeated = d.get("aethron_defeated", false) == true
	aethron_core_claimed = d.get("aethron_core_claimed", false) == true
	ug_oxygen = clampf(float(d.get("ug_oxygen", 100.0)), 10.0, 100.0)
	gas_exposure = 0.0
	heat_exposure = 0.0
	_dmg_accum_ms = 0
	return errs
