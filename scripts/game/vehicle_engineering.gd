class_name VehicleEngineering
extends RefCounted
## Phase 4P P7 Vehicle Engineering (Vehicle Workshop + 8 Rover upgrades + 6 Survey Drone upgrades).
##
## Holds WeakRefs to RoverState, DroneState, OutpostState, IndustryState (zero cycles).
## SaveV3 optional block `vehicles_4p` (version 1, strict all-or-nothing restore).

const DEF_PATH := "res://data/definitions/engineering_4p.json"
const SAVE_VERSION := 1
const BASE_ROVER_HP := 100
const BASE_ROVER_ENERGY := 100
const BASE_DRONE_HP := 60
const BASE_DRONE_ENERGY := 100

var _rover_ref: WeakRef = null
var _drone_ref: WeakRef = null
var _op_ref: WeakRef = null
var _ind_ref: WeakRef = null

var rover_defs: Dictionary = {}
var drone_defs: Dictionary = {}
var rover_installed: Array[String] = []
var drone_installed: Array[String] = []
var rover_hp := BASE_ROVER_HP
var rover_energy := BASE_ROVER_ENERGY
var drone_hp := BASE_DRONE_HP
var drone_energy := BASE_DRONE_ENERGY


func _init(p_rover: RoverState = null, p_drone: DroneState = null, p_op: OutpostState = null, p_ind: IndustryState = null) -> void:
	_load_defs()
	bind(p_rover, p_drone, p_op, p_ind)
	reset()


func _load_defs() -> void:
	if FileAccess.file_exists(DEF_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEF_PATH))
		if parsed is Dictionary:
			rover_defs = (parsed.get("rover_upgrades", {}) as Dictionary).duplicate(true)
			drone_defs = (parsed.get("drone_upgrades", {}) as Dictionary).duplicate(true)


func bind(p_rover: RoverState, p_drone: DroneState, p_op: OutpostState, p_ind: IndustryState) -> void:
	_rover_ref = weakref(p_rover) if p_rover != null else null
	_drone_ref = weakref(p_drone) if p_drone != null else null
	_op_ref = weakref(p_op) if p_op != null else null
	_ind_ref = weakref(p_ind) if p_ind != null else null
	_apply_live_effects()


func reset() -> void:
	rover_installed.clear()
	drone_installed.clear()
	rover_hp = BASE_ROVER_HP
	rover_energy = BASE_ROVER_ENERGY
	drone_hp = BASE_DRONE_HP
	drone_energy = BASE_DRONE_ENERGY
	_apply_live_effects()


func is_default() -> bool:
	return rover_installed.is_empty() and drone_installed.is_empty() \
		and rover_hp == BASE_ROVER_HP and rover_energy == BASE_ROVER_ENERGY \
		and drone_hp == BASE_DRONE_HP and drone_energy == BASE_DRONE_ENERGY


func _rover() -> RoverState:
	return _rover_ref.get_ref() as RoverState if _rover_ref != null else null


func _drone() -> DroneState:
	return _drone_ref.get_ref() as DroneState if _drone_ref != null else null


func _op() -> OutpostState:
	return _op_ref.get_ref() as OutpostState if _op_ref != null else null


func _ind() -> IndustryState:
	return _ind_ref.get_ref() as IndustryState if _ind_ref != null else null


func has_workshop() -> bool:
	var op := _op()
	if op == null:
		return false
	for sid in op.structures:
		if String(op.structures[sid].module_id) == "vehicle_workshop":
			return true
	return false


func has_rover_upgrade(uid: String) -> bool:
	return rover_installed.has(uid)


func has_drone_upgrade(uid: String) -> bool:
	return drone_installed.has(uid)


# --- Live stat modifiers (wired into RoverState/Controller & DroneState/Controller) --------

func rover_max_hp() -> int:
	var bonus := 0
	if has_rover_upgrade("reinforced_chassis"):
		bonus += int(rover_defs.get("reinforced_chassis", {}).get("hp_bonus", 40))
	if has_rover_upgrade("protective_armor"):
		bonus += int(rover_defs.get("protective_armor", {}).get("hp_bonus", 60))
	return BASE_ROVER_HP + bonus


func rover_max_energy() -> int:
	return BASE_ROVER_ENERGY + (int(rover_defs.get("advanced_battery", {}).get("energy_cap_bonus", 100)) if has_rover_upgrade("advanced_battery") else 0)


func rover_cargo_slots() -> int:
	var rv := _rover()
	var base := int(rv.cfg("cargo_slots", 2)) if rv != null else 2
	return base + (int(rover_defs.get("cargo_rack", {}).get("cargo_slots_bonus", 4)) if has_rover_upgrade("cargo_rack") else 0)


func rover_speed_mult() -> float:
	var m := 1.0
	if has_rover_upgrade("high_traction_wheels"):
		m *= float(rover_defs.get("high_traction_wheels", {}).get("speed_mult", 1.2))
	return m


func rover_slope_bonus() -> float:
	return float(rover_defs.get("high_traction_wheels", {}).get("ramp_grip", 1.3)) - 1.0 if has_rover_upgrade("high_traction_wheels") else 0.0


func rover_drain_mult() -> float:
	return float(rover_defs.get("advanced_battery", {}).get("drain_mult", 0.75)) if has_rover_upgrade("advanced_battery") else 1.0


func rover_light_range_m() -> float:
	return float(rover_defs.get("enhanced_headlights", {}).get("light_range_m", 22.0)) if has_rover_upgrade("enhanced_headlights") else 11.0


func rover_scan_range_m() -> float:
	return float(rover_defs.get("terrain_scanner", {}).get("scan_range_m", 18.0)) if has_rover_upgrade("terrain_scanner") else 0.0


func rover_has_winch() -> bool:
	return has_rover_upgrade("utility_winch")


func rover_damage_reduction_pm() -> int:
	return int(rover_defs.get("protective_armor", {}).get("dmg_reduction_pm", 400)) if has_rover_upgrade("protective_armor") else 0


func drone_max_hp() -> int:
	return BASE_DRONE_HP


func drone_max_energy() -> int:
	return int(round(float(BASE_DRONE_ENERGY) * drone_battery_mult()))


func drone_battery_mult() -> float:
	return float(drone_defs.get("extended_battery", {}).get("battery_mult", 1.75)) if has_drone_upgrade("extended_battery") else 1.0


func drone_range_bonus_m() -> float:
	return float(drone_defs.get("extended_battery", {}).get("range_bonus_m", 35.0)) if has_drone_upgrade("extended_battery") else 0.0


func drone_scan_radius_bonus_m() -> float:
	return float(drone_defs.get("advanced_scanner", {}).get("scan_radius_bonus_m", 6.0)) if has_drone_upgrade("advanced_scanner") else 0.0


func drone_carry_slots() -> int:
	return int(drone_defs.get("cargo_carrier", {}).get("carry_slots", 2)) if has_drone_upgrade("cargo_carrier") else 0


func drone_cave_flight() -> bool:
	return has_drone_upgrade("cave_navigation")


func drone_weather_immune() -> bool:
	return has_drone_upgrade("env_protection")


func drone_reveal_radius_m() -> float:
	return float(drone_defs.get("mapping_module", {}).get("reveal_radius_m", 28.0)) if has_drone_upgrade("mapping_module") else 0.0


func _apply_live_effects() -> void:
	var rv := _rover()
	if rv != null and rv.cargo != null:
		rv.cargo.slots = maxi(rover_cargo_slots(), rv.cargo.stacks.size())
	var dr := _drone()
	if dr != null:
		dr.scan_radius_bonus_m = drone_scan_radius_bonus_m()
	rover_hp = mini(rover_hp, rover_max_hp())
	rover_energy = mini(rover_energy, rover_max_energy())
	drone_hp = mini(drone_hp, drone_max_hp())
	drone_energy = mini(drone_energy, drone_max_energy())


# --- Workshop Actions ---------------------------------------------------------------------

func install_upgrade(vehicle: String, uid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not has_workshop():
		return {"ok": false, "reason": "Build a Vehicle Workshop first"}
	var is_rover := vehicle == "rover"
	var is_drone := vehicle == "drone"
	if not is_rover and not is_drone:
		return {"ok": false, "reason": "Unknown vehicle"}
	if is_rover and _rover() != null and not _rover().unlocked:
		return {"ok": false, "reason": "Repair the Rover first"}
	if is_drone and _drone() != null and not _drone().unlocked:
		return {"ok": false, "reason": "Unlock the Survey Drone first"}
	var defs := rover_defs if is_rover else drone_defs
	var installed := rover_installed if is_rover else drone_installed
	if not defs.has(uid):
		return {"ok": false, "reason": "Unknown upgrade %s" % uid}
	if installed.has(uid):
		return {"ok": false, "reason": "Upgrade already installed"}
	var udef: Dictionary = defs[uid]
	var req_res := String(udef.get("research", ""))
	var ind := _ind()
	if req_res != "" and ind != null and not ind.research_done.has(req_res):
		return {"ok": false, "reason": "Research %s first" % String(ind.research_node(req_res).get("name", req_res))}
	var cost: Dictionary = udef.get("cost", {})
	for k in cost:
		var need := int(cost[k])
		var have := (bag.count(String(k)) if bag != null else 0) + (locker.count(String(k)) if locker != null else 0)
		if have < need:
			return {"ok": false, "reason": "Need %d %s (have %d)" % [need, String(k), have]}
	# Atomic material deduction (bag first, then locker).
	for k in cost:
		var left := int(cost[k])
		if bag != null:
			var tb := mini(left, bag.count(String(k)))
			if tb > 0:
				bag.remove({String(k): tb})
				left -= tb
		if left > 0 and locker != null:
			locker.remove({String(k): left})
	# Replace any existing module in the same slot.
	var slot := String(udef.get("slot", ""))
	if slot != "":
		for i in range(installed.size() - 1, -1, -1):
			if String(defs.get(installed[i], {}).get("slot", "")) == slot:
				installed.remove_at(i)
	installed.append(uid)
	_apply_live_effects()
	if uid == "protective_armor" or uid == "reinforced_chassis":
		rover_hp = rover_max_hp()
	elif uid == "advanced_battery":
		rover_energy = rover_max_energy()
	elif uid == "extended_battery":
		drone_energy = drone_max_energy()
	return {"ok": true, "id": uid}


func remove_upgrade(vehicle: String, uid: String) -> bool:
	var arr := rover_installed if vehicle == "rover" else (drone_installed if vehicle == "drone" else [])
	var idx := arr.find(uid)
	if idx < 0:
		return false
	arr.remove_at(idx)
	_apply_live_effects()
	return true


func service_vehicles() -> Dictionary:
	if not has_workshop():
		return {"ok": false, "reason": "Build a Vehicle Workshop first"}
	rover_hp = rover_max_hp()
	rover_energy = rover_max_energy()
	drone_hp = drone_max_hp()
	drone_energy = drone_max_energy()
	return {"ok": true, "rover_hp": rover_hp, "rover_energy": rover_energy, "drone_hp": drone_hp, "drone_energy": drone_energy}


func damage_rover(raw_dmg: int) -> int:
	var red := rover_damage_reduction_pm()
	var dmg := maxi(1, raw_dmg * (1000 - red) / 1000) if raw_dmg > 0 else 0
	rover_hp = maxi(0, rover_hp - dmg)
	return dmg


# --- SaveV3 (`vehicles_4p`) ---------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"rover_installed": rover_installed.duplicate(),
		"drone_installed": drone_installed.duplicate(),
		"rover_hp": rover_hp,
		"rover_energy": rover_energy,
		"drone_hp": drone_hp,
		"drone_energy": drone_energy,
	}


static func _int_ok(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floor(float(v))


func load_dict(d: Dictionary) -> String:
	if d.is_empty():
		reset()
		return ""
	var allowed := ["version", "rover_installed", "drone_installed", "rover_hp", "rover_energy", "drone_hp", "drone_energy"]
	for k in d:
		if not allowed.has(String(k)):
			return "vehicles_4p: unknown field %s" % String(k)
	for k in allowed:
		if not d.has(k):
			return "vehicles_4p: missing %s" % k
	if not _int_ok(d.version) or int(d.version) != SAVE_VERSION:
		return "vehicles_4p: bad version"
	if not (d.rover_installed is Array) or not (d.drone_installed is Array):
		return "vehicles_4p: installed lists must be arrays"
	var ri: Array[String] = []
	for u in d.rover_installed:
		var s := String(u)
		if not rover_defs.has(s) or ri.has(s):
			return "vehicles_4p: invalid rover upgrade %s" % s
		ri.append(s)
	var di: Array[String] = []
	for u in d.drone_installed:
		var s := String(u)
		if not drone_defs.has(s) or di.has(s):
			return "vehicles_4p: invalid drone upgrade %s" % s
		di.append(s)
	for nk in ["rover_hp", "rover_energy", "drone_hp", "drone_energy"]:
		if not _int_ok(d[nk]) or int(d[nk]) < 0:
			return "vehicles_4p: bad %s" % nk
	rover_installed = ri
	drone_installed = di
	rover_hp = mini(int(d.rover_hp), rover_max_hp())
	rover_energy = mini(int(d.rover_energy), rover_max_energy())
	drone_hp = mini(int(d.drone_hp), drone_max_hp())
	drone_energy = mini(int(d.drone_energy), drone_max_energy())
	_apply_live_effects()
	return ""
