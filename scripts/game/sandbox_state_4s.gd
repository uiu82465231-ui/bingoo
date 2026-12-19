class_name SandboxState4S
extends RefCounted
## Phase 4S Player Freedom & Survival Sandbox Depth (pure rules, zero scene nodes).
##
## Covers S1 (7 Weapon Families), S2 (3 Loadout Presets & Comparison), S4 (6 Species Active
## Abilities & Persistent Companion Cargo), S5 (5 Functional Base Utilities & 5 Themes),
## S6 (4 Survival Supplies), S7 (6-Slot Reference-Only Quickbar, Favorites & Protected Items),
## S8 (Batch Crafting 1/5/10/Max, Nearby Storage Crafting, Recipe Pinning & Bounded History),
## and S9 (4 Expedition Preparation Profiles).
##
## Held by GameState1B as state.s4s; holds WeakRef ONLY (zero RefCounted cycles).
## Persisted in optional strict SaveV3 block "sandbox_4s" (version 1).

const DEFS_PATH := "res://data/definitions/sandbox_4s.json"
const VERSION := 1
const QUICKBAR_SLOTS := 6
const LOADOUT_SLOTS := 3
const CRAFT_HISTORY_MAX := 12
const SAVE_KEYS := [
	"version", "owned_weapons", "primary_weapon", "secondary_weapon", "weapon_energy",
	"loadouts", "active_loadout", "quickbar", "favorites", "protected_items",
	"pinned_recipes", "craft_history", "companion_cargo", "ability_cooldowns",
	"placed_utilities", "next_util_id", "base_theme"
]

var _gs_ref: WeakRef = null
var defs: Dictionary = {}
var _weapon_by_id: Dictionary = {}
var _supply_by_id: Dictionary = {}
var _consumable_by_id: Dictionary = {}
var _util_by_id: Dictionary = {}
var _theme_by_id: Dictionary = {}
var _profile_by_id: Dictionary = {}

# S1: Weapons
var owned_weapons: Dictionary = {}          # weapon_id -> true
var primary_weapon := "pulse_rifle"
var secondary_weapon := ""
var weapon_energy := 100.0

# S2: Loadout Presets (3 customizable presets)
var loadouts: Array[Dictionary] = []
var active_loadout := 0

# S7: Reference-only Quickbar + Favorites + Protected items
var quickbar: Array[String] = []
var favorites: Dictionary = {}              # item_id -> true
var protected_items: Dictionary = {}        # item_id -> true

# S8: Recipe Pinning & Bounded Craft History
var pinned_recipes: Array[String] = []
var craft_history: Array[Dictionary] = []   # [{id, qty, at_ms}]

# S4: Companion Cargo & Active Ability Cooldowns / Buffs
var companion_cargo: Dictionary = {}        # unique_creature_id -> Array[{item_id, count}]
var ability_cooldowns: Dictionary = {}      # unique_creature_id -> remaining_ms
var buff_shield_ms := 0                     # Moss Shellback Shell Bulwark (+25% DR)
var buff_surge_ms := 0                      # Hollow Grazer Pack Surge (+20% speed)
var buff_hunter_ms := 0                     # Shard Strider Hunter Mark (+25% next hit)

# S5: Functional Base Utilities & Visual Theme
var placed_utilities: Array[Dictionary] = [] # [{uid, id, pos:[x,y,z], layer, storage:[{item_id,count}]}]
var next_util_id := 1
var base_theme := "industrial_metal"

var rev := 0


func _init(p_gs = null) -> void:
	_load_defs()
	if p_gs != null:
		_gs_ref = weakref(p_gs)
	reset()


func bind(p_gs) -> void:
	_gs_ref = weakref(p_gs) if p_gs != null else null
	sync_guardian_weapons()


func _gs():
	return _gs_ref.get_ref() if _gs_ref != null else null


func _load_defs() -> void:
	if FileAccess.file_exists(DEFS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFS_PATH))
		if parsed is Dictionary:
			defs = parsed
	_weapon_by_id.clear()
	for w in (defs.get("weapons", []) as Array):
		_weapon_by_id[String((w as Dictionary).weapon_id)] = w
	_supply_by_id.clear()
	for s in (defs.get("supplies", []) as Array):
		_supply_by_id[String((s as Dictionary).id)] = s
	_consumable_by_id.clear()
	for c in (defs.get("consumables", []) as Array):
		_consumable_by_id[String((c as Dictionary).id)] = c
	_util_by_id.clear()
	for u in (defs.get("base_utilities", []) as Array):
		_util_by_id[String((u as Dictionary).id)] = u
	_theme_by_id.clear()
	for th in (defs.get("base_themes", []) as Array):
		_theme_by_id[String((th as Dictionary).id)] = th
	_profile_by_id.clear()
	for pr in (defs.get("expedition_profiles", []) as Array):
		_profile_by_id[String((pr as Dictionary).id)] = pr


func reset() -> void:
	owned_weapons = {"pulse_rifle": true}
	primary_weapon = "pulse_rifle"
	secondary_weapon = ""
	weapon_energy = 100.0
	loadouts = [
		{"name": "Exploration", "primary": "pulse_rifle", "secondary": "", "armor": "", "modules": []},
		{"name": "Combat", "primary": "pulse_rifle", "secondary": "", "armor": "", "modules": []},
		{"name": "Underwater", "primary": "pulse_rifle", "secondary": "", "armor": "", "modules": []},
	]
	active_loadout = 0
	quickbar = ["pulse_rifle", "", "", "", "", ""]
	favorites.clear()
	protected_items = {"pulse_rifle": true}
	pinned_recipes.clear()
	craft_history.clear()
	companion_cargo.clear()
	ability_cooldowns.clear()
	buff_shield_ms = 0
	buff_surge_ms = 0
	buff_hunter_ms = 0
	placed_utilities.clear()
	next_util_id = 1
	base_theme = "industrial_metal"
	rev += 1


func tick_ms(dt_ms: int) -> void:
	if dt_ms <= 0:
		return
	var dt_s := float(dt_ms) / 1000.0
	weapon_energy = minf(100.0, weapon_energy + 14.0 * dt_s)
	for uid in ability_cooldowns.keys():
		var rem := maxi(0, int(ability_cooldowns[uid]) - dt_ms)
		if rem == 0:
			ability_cooldowns.erase(uid)
		else:
			ability_cooldowns[uid] = rem
	buff_shield_ms = maxi(0, buff_shield_ms - dt_ms)
	buff_surge_ms = maxi(0, buff_surge_ms - dt_ms)
	buff_hunter_ms = maxi(0, buff_hunter_ms - dt_ms)


# --- Helpers: Atomic Cost & Grant ---------------------------------------------------------

func _has_cost(cost: Dictionary, bag: Inventory, locker: Inventory) -> bool:
	for iid in cost:
		var need := int(cost[iid])
		var have := (bag.count(String(iid)) if bag != null else 0) + (locker.count(String(iid)) if locker != null else 0)
		if have < need:
			return false
	return true


func _take_cost(cost: Dictionary, bag: Inventory, locker: Inventory) -> bool:
	if not _has_cost(cost, bag, locker):
		return false
	for iid in cost:
		var need := int(cost[iid])
		var from_bag := mini(need, bag.count(String(iid))) if bag != null else 0
		if from_bag > 0:
			bag.remove({String(iid): from_bag})
		var from_lock := need - from_bag
		if from_lock > 0 and locker != null:
			locker.remove({String(iid): from_lock})
	return true


func _grant_items(items: Dictionary, bag: Inventory, locker: Inventory) -> void:
	for iid in items:
		var qty := int(items[iid])
		if qty <= 0:
			continue
		var put_bag := mini(qty, bag.space_for(String(iid))) if bag != null else 0
		if put_bag > 0:
			bag.add(String(iid), put_bag)
		var rem := qty - put_bag
		if rem > 0 and locker != null:
			locker.add(String(iid), rem)


# --- S1: Weapon Diversity & Combat Depth --------------------------------------------------

func sync_guardian_weapons() -> void:
	var gs = _gs()
	if gs == null or gs.guardian4r == null:
		return
	for wid in ["venom_pulse_weapon", "crystal_resonance_weapon", "tidal_pulse_weapon"]:
		if bool(gs.guardian4r.crafted_tech.get(wid, false)):
			owned_weapons[wid] = true


func weapons() -> Array:
	return defs.get("weapons", []) as Array


func weapon_def(wid: String) -> Dictionary:
	return _weapon_by_id.get(wid, _weapon_by_id.get("pulse_rifle", {}))


func active_weapon_def() -> Dictionary:
	sync_guardian_weapons()
	return weapon_def(primary_weapon)


func is_weapon_owned(wid: String) -> bool:
	sync_guardian_weapons()
	return bool(owned_weapons.get(wid, false))


func craft_weapon(wid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	sync_guardian_weapons()
	if not _weapon_by_id.has(wid):
		return {"ok": false, "reason": "Unknown weapon"}
	if is_weapon_owned(wid):
		return {"ok": false, "reason": "Weapon already owned"}
	var w: Dictionary = _weapon_by_id[wid]
	var greq := String(w.get("guardian_req", ""))
	var gs = _gs()
	if greq != "":
		if gs == null or gs.guardian4r == null:
			return {"ok": false, "reason": "Guardian progression unavailable"}
		var gr: Dictionary = gs.guardian4r.craft_guardian_item(wid, bag, locker)
		if not bool(gr.ok):
			return gr
		owned_weapons[wid] = true
		primary_weapon = wid
		rev += 1
		return {"ok": true, "id": wid, "name": String(w.name)}
	var cost: Dictionary = w.get("craft_cost", {})
	if not _take_cost(cost, bag, locker):
		return {"ok": false, "reason": "Insufficient crafting materials"}
	owned_weapons[wid] = true
	if secondary_weapon == "":
		secondary_weapon = primary_weapon
	primary_weapon = wid
	rev += 1
	return {"ok": true, "id": wid, "name": String(w.name)}


func equip_primary(wid: String) -> Dictionary:
	if not is_weapon_owned(wid):
		return {"ok": false, "reason": "Weapon not owned"}
	if primary_weapon == wid:
		return {"ok": true, "primary": primary_weapon}
	if secondary_weapon == wid:
		secondary_weapon = primary_weapon
	primary_weapon = wid
	var gs = _gs()
	if gs != null and gs.guardian4r != null and wid in ["venom_pulse_weapon", "crystal_resonance_weapon", "tidal_pulse_weapon"]:
		gs.guardian4r.select_guardian_equipment(wid)
	rev += 1
	return {"ok": true, "primary": primary_weapon, "secondary": secondary_weapon}


func equip_secondary(wid: String) -> Dictionary:
	if wid == "":
		secondary_weapon = ""
		rev += 1
		return {"ok": true, "secondary": ""}
	if not is_weapon_owned(wid):
		return {"ok": false, "reason": "Weapon not owned"}
	if wid == primary_weapon:
		return {"ok": false, "reason": "Weapon already equipped in primary slot"}
	secondary_weapon = wid
	rev += 1
	return {"ok": true, "secondary": secondary_weapon}


func swap_weapons() -> Dictionary:
	if secondary_weapon == "" or not is_weapon_owned(secondary_weapon):
		return {"ok": false, "reason": "No secondary weapon equipped"}
	var tmp := primary_weapon
	primary_weapon = secondary_weapon
	secondary_weapon = tmp
	var gs = _gs()
	if gs != null and gs.guardian4r != null and primary_weapon in ["venom_pulse_weapon", "crystal_resonance_weapon", "tidal_pulse_weapon"]:
		gs.guardian4r.select_guardian_equipment(primary_weapon)
	rev += 1
	return {"ok": true, "primary": primary_weapon, "secondary": secondary_weapon}


func consume_weapon_energy(wid := "") -> bool:
	var w := weapon_def(wid if wid != "" else primary_weapon)
	var ecost := float(w.get("energy_cost", 1))
	if ecost <= 0.0:
		return true
	if weapon_energy < ecost:
		return false
	weapon_energy = maxf(0.0, weapon_energy - ecost)
	return true


## Computes live shot/hit damage for any weapon family including falloff, weak-point, underwater & buffs.
func effective_damage(wid: String, distance_m := 4.0, weak_point := false, underwater := false, chain_hop := 0) -> float:
	var w := weapon_def(wid)
	var dmg := float(w.get("base_damage", 24))
	var fall_start := float(w.get("falloff_start", 14.0))
	var max_r := maxf(1.0, float(w.get("range", 14.0)))
	if distance_m > fall_start and max_r > fall_start:
		var frac := clampf((distance_m - fall_start) / (max_r - fall_start), 0.0, 1.0)
		dmg *= lerpf(1.0, 0.45, frac)
	if chain_hop > 0:
		var dec := float(w.get("chain_decay", 0.25))
		dmg *= maxf(0.25, pow(1.0 - dec, float(chain_hop)))
	if weak_point:
		dmg *= float(w.get("weak_point_multiplier", 1.25))
	var gs = _gs()
	if underwater and String(w.get("environment_bonus", "")) == "underwater_35pct":
		# 4W-01A: one underwater bonus. The Guardian equipment value (underwater_bonus 0.35) is the source when crafted; the
		# GuardianBoss no longer multiplies it a second time.
		var uw_bonus := 0.35
		if gs != null and gs.guardian4r != null:
			uw_bonus = float(gs.guardian4r.weapon_effects_for(wid).get("underwater_bonus", uw_bonus))
		dmg *= 1.0 + uw_bonus
	if gs != null and gs.guardian4r != null:
		dmg *= gs.guardian4r.weapon_damage_mult()
	if buff_hunter_ms > 0:
		dmg *= 1.25
	return maxf(1.0, snappedf(dmg, 0.1))


## Phase 4W-01A: fire-rate multiplier of the weapon that fires (Guardian equipment fire_rate_mult, only for that weapon).
func fire_rate_mult(wid: String) -> float:
	var gs = _gs()
	if gs == null or gs.guardian4r == null:
		return 1.0
	var m := float(gs.guardian4r.weapon_effects_for(wid).get("fire_rate_mult", 1.0))
	return m if m > 0.0 else 1.0


## Phase 4W-01A: seconds between two attacks of `wid` (attack_interval_ms / fire_rate_mult, floor 0.1 s).
func weapon_interval_s(wid: String) -> float:
	return WeaponCombat4W.effective_interval_s(weapon_def(wid), fire_rate_mult(wid))


## Paper DPS: per-pellet base_damage x pellets / effective interval (base_damage is per pellet; 4W-01A).
func weapon_paper_dps(wid: String) -> float:
	var w := weapon_def(wid)
	return float(w.get("base_damage", 24)) * float(w.get("pellets", 1)) / weapon_interval_s(wid)


func compare_weapons(wid_a: String, wid_b: String) -> Dictionary:
	var a := weapon_def(wid_a)
	var b := weapon_def(wid_b)
	var dps_a := weapon_paper_dps(wid_a)
	var dps_b := weapon_paper_dps(wid_b)
	return {
		"current_id": wid_a,
		"selected_id": wid_b,
		"dps_current": snappedf(dps_a, 0.1),
		"dps_selected": snappedf(dps_b, 0.1),
		"dps_delta": snappedf(dps_b - dps_a, 0.1),
		"range_delta": snappedf(float(b.get("range", 0)) - float(a.get("range", 0)), 0.1),
		"energy_delta": int(b.get("energy_cost", 0)) - int(a.get("energy_cost", 0)),
		"armor_pen_delta": snappedf(float(b.get("armor_penetration", 0)) - float(a.get("armor_penetration", 0)), 0.01),
		"special": String(b.get("status_effect", "none")),
	}


# --- S2: Equipment Loadout Presets (3 Slots, Strict Conservation) -------------------------

func save_loadout(idx: int, label := "") -> Dictionary:
	if idx < 0 or idx >= LOADOUT_SLOTS:
		return {"ok": false, "reason": "Invalid loadout slot"}
	var gs = _gs()
	var g4r: GuardianProgression4R = gs.guardian4r if gs != null else null
	var entry := {
		"name": label if label.strip_edges() != "" else String(loadouts[idx].get("name", "Preset %d" % (idx + 1))),
		"primary": primary_weapon,
		"secondary": secondary_weapon,
		"armor": g4r.active_armor if g4r != null else "",
		"modules": g4r.equipped_modules.duplicate() if g4r != null else [],
	}
	loadouts[idx] = entry
	active_loadout = idx
	rev += 1
	return {"ok": true, "slot": idx, "loadout": entry}


func apply_loadout(idx: int, bag: Inventory, locker: Inventory, busy := false) -> Dictionary:
	if busy:
		return {"ok": false, "reason": "Cannot switch loadout during active attack, mining, or crafting"}
	if idx < 0 or idx >= LOADOUT_SLOTS:
		return {"ok": false, "reason": "Invalid loadout slot"}
	var ld: Dictionary = loadouts[idx]
	var want_p := String(ld.get("primary", "pulse_rifle"))
	var want_s := String(ld.get("secondary", ""))
	var want_a := String(ld.get("armor", ""))
	var want_mods: Array = ld.get("modules", []) as Array
	if not is_weapon_owned(want_p):
		return {"ok": false, "reason": "Primary weapon '%s' is no longer available" % want_p}
	if want_s != "" and not is_weapon_owned(want_s):
		return {"ok": false, "reason": "Secondary weapon '%s' is no longer available" % want_s}
	var gs = _gs()
	var g4r: GuardianProgression4R = gs.guardian4r if gs != null else null
	if g4r != null:
		if want_a != "" and not bool(g4r.crafted_tech.get(want_a, false)):
			return {"ok": false, "reason": "Armor '%s' is no longer available" % want_a}
		# Verify every target module is either already equipped or present in bag/locker before mutating
		for mid in want_mods:
			var sm := String(mid)
			if not g4r.equipped_modules.has(sm):
				var have := (bag.count(sm) if bag != null else 0) + (locker.count(sm) if locker != null else 0)
				if have < 1:
					return {"ok": false, "reason": "Suit module '%s' is missing from storage" % sm}
		# Atomic swap: unequip modules not in target, then equip target modules
		var to_unequip: Array[String] = []
		for eq_m in g4r.equipped_modules:
			if not want_mods.has(eq_m):
				to_unequip.append(eq_m)
		for um in to_unequip:
			g4r.unequip_module(um, bag, locker)
		for wm in want_mods:
			var sm2 := String(wm)
			if not g4r.equipped_modules.has(sm2):
				g4r.equip_module(sm2, bag, locker)
		if want_a != "":
			g4r.select_guardian_equipment(want_a)
	primary_weapon = want_p
	secondary_weapon = want_s if want_s != want_p else ""
	active_loadout = idx
	rev += 1
	return {"ok": true, "slot": idx, "name": String(ld.get("name", ""))}


# --- S4: Creature Utility & Persistent Companion Cargo ------------------------------------

func creature_utility_def(species_id: String) -> Dictionary:
	return (defs.get("creature_utilities", {}) as Dictionary).get(species_id, {})


func cargo_capacity(species_id: String) -> int:
	return int(creature_utility_def(species_id).get("cargo_slots", 4))


func companion_cargo_stacks(uid: String) -> Array:
	return companion_cargo.get(uid, []) as Array


func deposit_to_companion(uid: String, species_id: String, item_id: String, qty: int, bag: Inventory) -> Dictionary:
	if uid == "" or qty <= 0 or bag == null:
		return {"ok": false, "reason": "Invalid transfer"}
	if bag.count(item_id) < qty:
		return {"ok": false, "reason": "Not enough %s in bag" % item_id}
	var cap := cargo_capacity(species_id)
	var arr: Array = (companion_cargo.get(uid, []) as Array).duplicate(true)
	var existing_idx := -1
	for i in arr.size():
		if String((arr[i] as Dictionary).item_id) == item_id:
			existing_idx = i
			break
	if existing_idx < 0 and arr.size() >= cap:
		return {"ok": false, "reason": "Companion cargo full (%d/%d slots)" % [arr.size(), cap]}
	if not bag.remove({item_id: qty}):
		return {"ok": false, "reason": "Failed to remove from bag"}
	if existing_idx >= 0:
		(arr[existing_idx] as Dictionary).count = int((arr[existing_idx] as Dictionary).count) + qty
	else:
		arr.append({"item_id": item_id, "count": qty})
	companion_cargo[uid] = arr
	rev += 1
	return {"ok": true, "uid": uid, "item_id": item_id, "qty": qty}


func withdraw_from_companion(uid: String, item_id: String, qty: int, bag: Inventory, locker: Inventory = null) -> Dictionary:
	if uid == "" or qty <= 0 or not companion_cargo.has(uid):
		return {"ok": false, "reason": "Nothing to withdraw"}
	var arr: Array = (companion_cargo[uid] as Array).duplicate(true)
	var idx := -1
	for i in arr.size():
		if String((arr[i] as Dictionary).item_id) == item_id:
			idx = i
			break
	if idx < 0 or int((arr[idx] as Dictionary).count) < qty:
		return {"ok": false, "reason": "Item not in companion cargo"}
	var room := (bag.space_for(item_id) if bag != null else 0) + (locker.space_for(item_id) if locker != null else 0)
	if room < qty:
		return {"ok": false, "reason": "No room in bag or locker"}
	var rem := int((arr[idx] as Dictionary).count) - qty
	if rem == 0:
		arr.remove_at(idx)
	else:
		(arr[idx] as Dictionary).count = rem
	if arr.is_empty():
		companion_cargo.erase(uid)
	else:
		companion_cargo[uid] = arr
	_grant_items({item_id: qty}, bag, locker)
	rev += 1
	return {"ok": true, "uid": uid, "item_id": item_id, "qty": qty}


func use_companion_ability(uid: String, species_id: String, player_pos: Vector3, layer: String, candidates: Array = []) -> Dictionary:
	var udef := creature_utility_def(species_id)
	if udef.is_empty():
		return {"ok": false, "reason": "Species has no active utility"}
	if int(ability_cooldowns.get(uid, 0)) > 0:
		return {"ok": false, "reason": "Ability on cooldown (%ds)" % int(ceil(float(ability_cooldowns[uid]) / 1000.0))}
	var max_r := float(udef.get("range_m", 18.0))
	var eff := String(udef.get("effect", ""))
	var detected: Array[Dictionary] = []
	for c in candidates:
		var cd: Dictionary = c
		if String(cd.get("layer", "surface")) != layer:
			continue
		if int(cd.get("charges", 1)) <= 0:
			continue
		var cpos: Vector3 = cd.get("pos", Vector3.ZERO)
		if cpos.distance_to(player_pos) > max_r:
			continue
		var kind := String(cd.get("kind", ""))
		if (eff == "detect_ore_nodes" and kind in ["ore", "rock", "vein"]) \
			or (eff == "detect_flora_nodes" and kind in ["flora", "tree", "plant"]) \
			or (eff in ["illuminate_and_reveal_hazards", "detect_enemies_and_boost_crit"] and kind in ["enemy", "boss", "hazard"]):
			detected.append(cd)
	if eff == "shield_reduce_25pct_8s":
		buff_shield_ms = 8000
	elif eff == "mount_speed_and_cargo":
		buff_surge_ms = 10000
	elif eff == "detect_enemies_and_boost_crit":
		buff_hunter_ms = 8000
	ability_cooldowns[uid] = int(udef.get("cooldown_ms", 15000))
	rev += 1
	return {
		"ok": true,
		"ability_id": String(udef.ability_id),
		"name": String(udef.name),
		"effect": eff,
		"detected": detected,
	}


# --- S5: Functional Base Utilities & Visual Themes ----------------------------------------

func base_utilities() -> Array:
	return defs.get("base_utilities", []) as Array


func base_themes() -> Array:
	return defs.get("base_themes", []) as Array


func set_base_theme(theme_id: String) -> bool:
	if not _theme_by_id.has(theme_id):
		return false
	base_theme = theme_id
	rev += 1
	return true


func place_utility(util_id: String, pos: Vector3, layer: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not _util_by_id.has(util_id):
		return {"ok": false, "reason": "Unknown base utility"}
	var udef: Dictionary = _util_by_id[util_id]
	if not _take_cost(udef.get("cost", {}), bag, locker):
		return {"ok": false, "reason": "Insufficient building materials"}
	var uid := "u4s_%d" % next_util_id
	next_util_id += 1
	var entry := {
		"uid": uid,
		"id": util_id,
		"pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"layer": layer,
		"storage": [],
	}
	placed_utilities.append(entry)
	rev += 1
	return {"ok": true, "uid": uid, "entry": entry}


func dismantle_utility(uid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	var idx := -1
	for i in placed_utilities.size():
		if String(placed_utilities[i].uid) == uid:
			idx = i
			break
	if idx < 0:
		return {"ok": false, "reason": "Utility not found"}
	var entry: Dictionary = placed_utilities[idx]
	var udef: Dictionary = _util_by_id.get(String(entry.id), {})
	# Return stored items + 100% build cost (exact item conservation)
	var ret := {}
	for s in (entry.get("storage", []) as Array):
		var iid := String((s as Dictionary).item_id)
		ret[iid] = int(ret.get(iid, 0)) + int((s as Dictionary).count)
	for cid in (udef.get("cost", {}) as Dictionary):
		ret[String(cid)] = int(ret.get(String(cid), 0)) + int((udef.cost as Dictionary)[cid])
	_grant_items(ret, bag, locker)
	placed_utilities.remove_at(idx)
	rev += 1
	return {"ok": true, "uid": uid, "refunded": ret}


## 4W-03B: move raw materials from the bag into a utility's storage (bounded by its storage_slots).
## Returns how many items moved. Exact conservation.
func store_in_utility(uid: String, bag: Inventory) -> int:
	for e in placed_utilities:
		if String(e.uid) != uid:
			continue
		var slots := int(_util_by_id.get(String(e.id), {}).get("storage_slots", 0))
		var box := _utility_box(e, slots)
		var moved := 0
		for st in bag.to_array():
			var iid := String(st.item_id)
			if String(_gs().db.item(iid).get("kind", "")) != "resource":
				continue
			var n := mini(bag.count(iid), box.space_for(iid))
			if n > 0 and bag.remove({iid: n}):
				box.add(iid, n)
				moved += n
		if moved > 0:
			e["storage"] = box.to_array()
			rev += 1
		return moved
	return 0


## Move stored items back into the bag, as far as they fit.
func take_from_utility(uid: String, bag: Inventory) -> int:
	for e in placed_utilities:
		if String(e.uid) != uid:
			continue
		var left: Array = []
		var moved := 0
		for st in (e.get("storage", []) as Array):
			var iid := String((st as Dictionary).item_id)
			var count := int((st as Dictionary).count)
			var n := mini(count, bag.space_for(iid))
			if n > 0:
				bag.add(iid, n)
				moved += n
			if count - n > 0:
				left.append({"item_id": iid, "count": count - n})
		if moved > 0:
			e["storage"] = left
			rev += 1
		return moved
	return 0


func _utility_box(e: Dictionary, slots: int) -> Inventory:
	var box := Inventory.new(_gs().db, maxi(1, slots))
	box.load_array((e.get("storage", []) as Array).duplicate(true))
	return box


func trophy_display_summary() -> Dictionary:
	var gs = _gs()
	var g4r: GuardianProgression4R = gs.guardian4r if gs != null else null
	return {
		"vespara": g4r != null and g4r.is_attuned("vespara"),
		"kryolith": g4r != null and g4r.is_attuned("kryolith"),
		"neravoss": g4r != null and g4r.is_attuned("neravoss"),
		"count": g4r.attuned_count() if g4r != null else 0,
	}


# --- S6 & S8: Supplies, Batch Crafting (1/5/10/Max), Nearby Storage & Recipe Pinning ------

func supplies() -> Array:
	return defs.get("supplies", []) as Array


func supply_def(sid: String) -> Dictionary:
	return _supply_by_id.get(sid, {})


## Phase 4W-04: items found or bought (not crafted here) that can be used from the Quickbar / Inventory: `consumables`
## in sandbox_4s.json (Medpatch). Same effect keys as the crafted supplies.
func consumables() -> Array:
	return defs.get("consumables", []) as Array


func consumable_def(iid: String) -> Dictionary:
	return _consumable_by_id.get(iid, {})


## Definition of anything that "use" understands: a crafted supply or a consumable.
func usable_def(iid: String) -> Dictionary:
	return _supply_by_id.get(iid, _consumable_by_id.get(iid, {}))


func _count_in_storages(item_id: String, storages: Array, reserved: Dictionary) -> int:
	var tot := 0
	for st in storages:
		for entry in (st.get("storage", []) as Array):
			if String((entry as Dictionary).item_id) == item_id:
				tot += int((entry as Dictionary).count)
	return maxi(0, tot - int(reserved.get(item_id, 0)))


func nearby_storages(player_pos: Vector3, layer: String, radius_m := -1.0) -> Array:
	var r := radius_m if radius_m > 0.0 else float(defs.get("nearby_storage_radius_m", 18.0))
	var out: Array = []
	for u in placed_utilities:
		if String(u.layer) != layer:
			continue
		var p: Array = u.pos
		var upos := Vector3(float(p[0]), float(p[1]), float(p[2]))
		if upos.distance_to(player_pos) <= r:
			out.append(u)
	return out


func max_craftable_supply(sid: String, bag: Inventory, locker: Inventory, near_st: Array = [], reserved: Dictionary = {}) -> int:
	var sdef := supply_def(sid)
	if sdef.is_empty():
		return 0
	var cost: Dictionary = sdef.get("cost", {})
	var cap := 999
	for iid in cost:
		var need := int(cost[iid])
		if need <= 0:
			continue
		var have := (bag.count(String(iid)) if bag != null else 0) \
			+ (locker.count(String(iid)) if locker != null else 0) \
			+ _count_in_storages(String(iid), near_st, reserved)
		cap = mini(cap, have / need)
	return maxi(0, cap)


## Atomic Batch Crafting (1 / 5 / 10 / Max) drawing from Bag -> Ship Locker -> Nearby Storage
## while strictly respecting reserved items (Cargo Drones / Companions).
func craft_batch_supply(sid: String, qty: int, bag: Inventory, locker: Inventory, near_st: Array = [], reserved: Dictionary = {}) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "reason": "Quantity must be positive"}
	var sdef := supply_def(sid)
	if sdef.is_empty():
		return {"ok": false, "reason": "Unknown supply recipe"}
	var max_q := max_craftable_supply(sid, bag, locker, near_st, reserved)
	if qty > max_q:
		return {"ok": false, "reason": "Insufficient materials (max craftable: %d)" % max_q}
	var room := (bag.space_for(sid) if bag != null else 0) + (locker.space_for(sid) if locker != null else 0)
	if room < qty:
		return {"ok": false, "reason": "Insufficient storage space for %d %s" % [qty, String(sdef.name)]}
	var cost: Dictionary = sdef.get("cost", {})
	# Atomic deduction across Bag -> Locker -> Nearby Storage
	for iid in cost:
		var need := int(cost[iid]) * qty
		var from_bag := mini(need, bag.count(String(iid))) if bag != null else 0
		if from_bag > 0:
			bag.remove({String(iid): from_bag})
			need -= from_bag
		var from_lock := mini(need, locker.count(String(iid))) if locker != null else 0
		if from_lock > 0:
			locker.remove({String(iid): from_lock})
			need -= from_lock
		if need > 0:
			for st in near_st:
				if need <= 0:
					break
				var arr: Array = st.get("storage", [])
				for i in range(arr.size() - 1, -1, -1):
					if need <= 0:
						break
					if String((arr[i] as Dictionary).item_id) == String(iid):
						var take := mini(need, int((arr[i] as Dictionary).count))
						(arr[i] as Dictionary).count = int((arr[i] as Dictionary).count) - take
						need -= take
						if int((arr[i] as Dictionary).count) <= 0:
							arr.remove_at(i)
	_grant_items({sid: qty}, bag, locker)
	var gs = _gs()
	var at_ms := int(gs.game_time_ms) if gs != null else 0
	craft_history.push_front({"id": sid, "qty": qty, "at_ms": at_ms})
	while craft_history.size() > CRAFT_HISTORY_MAX:
		craft_history.pop_back()
	rev += 1
	return {"ok": true, "id": sid, "name": String(sdef.name), "qty": qty}


func consume_supply(sid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	return use_item(sid, bag, locker)


## Phase 4W-04: the ONE atomic use of a supply / consumable. The effects that can apply right now are decided first; if none
## can (explorer down, or everything the item restores is already full) nothing is consumed. Otherwise exactly one item is
## taken and every applicable effect is applied once. HP: gs.hp is raised at once so a second input in the same frame sees the
## projected value (no over-use), and `pending_heal` carries the same amount to the player node on the next physics frame.
func use_item(sid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	var sdef := usable_def(sid)
	if sdef.is_empty():
		return {"ok": false, "reason": "Unknown supply"}
	if not _has_cost({sid: 1}, bag, locker):
		return {"ok": false, "reason": "None remaining in bag or locker"}
	var eff: Dictionary = sdef.get("effects", {})
	var gs = _gs()
	var plan := {}
	if gs != null:
		if gs.hp <= 0:
			return {"ok": false, "reason": "You are down: nothing can be used until you revive"}
		plan = _plan_effects(gs, eff)
		if plan.is_empty():
			return {"ok": false, "reason": _nothing_to_restore(eff)}
	if not _take_cost({sid: 1}, bag, locker):
		return {"ok": false, "reason": "None remaining in bag or locker"}
	var applied := {}
	if gs != null:
		if plan.has("heal_hp"):
			var gain: int = mini(int(plan.heal_hp), gs.max_hp - gs.hp)
			gs.hp += gain
			# The explorer's HP lives on the player node and is copied into gs.hp at save time, so a change to gs.hp alone is
			# lost (BUG 4V3-06). The scene applies this queue to the player on its next frame.
			gs.pending_heal += int(plan.heal_hp)
			applied["hp"] = gain
		if plan.has("food"):
			var before: float = gs.route.hunger
			gs.route.hunger = minf(100.0, before + float(plan.food))
			applied["food"] = snappedf(gs.route.hunger - before, 0.01)
		if plan.has("water"):
			var before_w: float = gs.route.thirst
			gs.route.thirst = minf(100.0, before_w + float(plan.water))
			applied["water"] = snappedf(gs.route.thirst - before_w, 0.01)
		if plan.has("oxygen"):
			var before_o: float = gs.uw.oxygen
			gs.uw.oxygen = minf(gs.uw.max_oxygen(), before_o + float(plan.oxygen))
			applied["oxygen"] = snappedf(gs.uw.oxygen - before_o, 0.01)
		if plan.has("companion_heal"):
			var act: Dictionary = gs.comp.active()
			act["hp"] = mini(int(act.get("max_hp", 100)), int(act.get("hp", 50)) + int(plan.companion_heal))
			act["bond"] = mini(100, int(act.get("bond", 0)) + int(eff.get("companion_bond", 5)))
			applied["companion_hp"] = int(plan.companion_heal)
		if gs.get("surv3") != null:
			# Sprint 3: water sickness, antitoxin and timed meal buffs (the shared use path stays the only one)
			var extra: String = gs.surv3.apply_item_extras(eff)
			if extra != "":
				applied["extra"] = extra
	rev += 1
	return {"ok": true, "id": sid, "name": String(sdef.name), "effects": eff, "applied": applied,
		"message": _applied_text(String(sdef.name), applied)}


## Effects of `eff` that can change something right now ({} = none). Effects with no runtime consumer (e.g. the Mineral Drink's
## stamina_boost_s) are never counted, so an item is not consumed for an effect that cannot happen.
func _plan_effects(gs, eff: Dictionary) -> Dictionary:
	var plan := {}
	gs.sync_max_hp()
	if int(eff.get("heal_hp", 0)) > 0 and gs.hp < gs.max_hp:
		plan["heal_hp"] = int(eff.heal_hp)
	if float(eff.get("food", 0.0)) > 0.0 and gs.route != null and gs.route.hunger < ForestRoute.MAX_NEED:
		plan["food"] = float(eff.food)
	if float(eff.get("water", 0.0)) > 0.0 and gs.route != null and gs.route.thirst < ForestRoute.MAX_NEED:
		plan["water"] = float(eff.water)
	if float(eff.get("oxygen", 0.0)) > 0.0 and gs.uw != null and gs.uw.oxygen < gs.uw.max_oxygen():
		plan["oxygen"] = float(eff.oxygen)
	if int(eff.get("companion_heal", 0)) > 0 and gs.comp != null:
		var act: Dictionary = gs.comp.active()
		if not act.is_empty() and (int(act.get("hp", 50)) < int(act.get("max_hp", 100)) or int(act.get("bond", 0)) < 100):
			plan["companion_heal"] = int(eff.companion_heal)
	# Sprint 3: meal buffs always apply; an antitoxin only counts while the explorer is sick.
	if gs.get("surv3") != null and (eff.has("buff") or (bool(eff.get("cure_sick", false)) and gs.surv3.sick_ms > 0)):
		plan["extras"] = true
	return plan


func _nothing_to_restore(eff: Dictionary) -> String:
	var parts: Array[String] = []
	if int(eff.get("heal_hp", 0)) > 0:
		parts.append("HP")
	if float(eff.get("food", 0.0)) > 0.0:
		parts.append("food")
	if float(eff.get("water", 0.0)) > 0.0:
		parts.append("water")
	if float(eff.get("oxygen", 0.0)) > 0.0:
		parts.append("oxygen")
	if int(eff.get("companion_heal", 0)) > 0:
		return "Your companion does not need it (no active companion, or full HP and Bond)"
	if bool(eff.get("cure_sick", false)):
		return "You are not sick: nothing used"
	if parts.is_empty():
		return "Nothing to use it on"
	return "%s already full: nothing used" % " and ".join(PackedStringArray(parts)).capitalize()


func _applied_text(nm: String, applied: Dictionary) -> String:
	var bits: Array[String] = []
	if applied.has("hp"):
		bits.append("+%d HP" % int(applied.hp))
	if applied.has("food"):
		bits.append("+%d Food" % int(roundf(float(applied.food))))
	if applied.has("water"):
		bits.append("+%d Water" % int(roundf(float(applied.water))))
	if applied.has("oxygen"):
		bits.append("+%d Oxygen" % int(roundf(float(applied.oxygen))))
	if applied.has("companion_hp"):
		bits.append("companion +%d HP" % int(applied.companion_hp))
	if applied.has("extra"):
		bits.append(String(applied.extra))
	return "%s: %s" % [nm, ", ".join(PackedStringArray(bits))]


func pin_recipe(rid: String) -> bool:
	if pinned_recipes.has(rid):
		return false
	if pinned_recipes.size() >= 4:
		pinned_recipes.pop_front()
	pinned_recipes.append(rid)
	rev += 1
	return true


func unpin_recipe(rid: String) -> bool:
	var idx := pinned_recipes.find(rid)
	if idx < 0:
		return false
	pinned_recipes.remove_at(idx)
	rev += 1
	return true


func pinned_tracker(bag: Inventory, locker: Inventory, near_st: Array = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rid in pinned_recipes:
		var cost: Dictionary = {}
		var rname := rid
		if _supply_by_id.has(rid):
			cost = (_supply_by_id[rid] as Dictionary).get("cost", {})
			rname = String((_supply_by_id[rid] as Dictionary).name)
		elif _weapon_by_id.has(rid):
			cost = (_weapon_by_id[rid] as Dictionary).get("craft_cost", {})
			rname = String((_weapon_by_id[rid] as Dictionary).name)
		var missing := {}
		var ready := true
		for iid in cost:
			var need := int(cost[iid])
			var have := (bag.count(String(iid)) if bag != null else 0) \
				+ (locker.count(String(iid)) if locker != null else 0) \
				+ _count_in_storages(String(iid), near_st, {})
			if have < need:
				ready = false
				missing[String(iid)] = need - have
		out.append({"id": rid, "name": rname, "ready": ready, "cost": cost, "missing": missing})
	return out


# --- S7: Reference-Only Quickbar, Favorites & Protected Items -----------------------------

func set_quickbar_slot(idx: int, item_id: String) -> bool:
	if idx < 0 or idx >= QUICKBAR_SLOTS:
		return false
	quickbar[idx] = item_id
	rev += 1
	return true


func clear_quickbar_slot(idx: int) -> bool:
	return set_quickbar_slot(idx, "")


func use_quickbar_slot(idx: int, bag: Inventory, locker: Inventory) -> Dictionary:
	if idx < 0 or idx >= QUICKBAR_SLOTS:
		return {"ok": false, "reason": "Invalid quickbar slot"}
	var iid := quickbar[idx]
	if iid == "":
		return {"ok": false, "reason": "Quickbar slot %d is empty" % (idx + 1)}
	if _weapon_by_id.has(iid):
		return equip_primary(iid)
	if not usable_def(iid).is_empty():
		return use_item(iid, bag, locker)
	return {"ok": false, "reason": "Item '%s' cannot be used directly from quickbar" % iid}


func toggle_favorite(item_id: String) -> bool:
	if favorites.has(item_id):
		favorites.erase(item_id)
		rev += 1
		return false
	favorites[item_id] = true
	rev += 1
	return true


func toggle_protected(item_id: String) -> bool:
	if protected_items.has(item_id):
		protected_items.erase(item_id)
		rev += 1
		return false
	protected_items[item_id] = true
	rev += 1
	return true


func is_protected(item_id: String) -> bool:
	return bool(protected_items.get(item_id, false))


## Protected-aware bulk deposit (preserves protected items & equipped gear in bag).
func deposit_unprotected_to_locker(bag: Inventory, locker: Inventory) -> int:
	if bag == null or locker == null:
		return 0
	var moved := 0
	var snap := bag.stacks.duplicate(true)
	for st in snap:
		var iid := String((st as Dictionary).item_id)
		var cnt := int((st as Dictionary).count)
		if is_protected(iid):
			continue
		var put := mini(cnt, locker.space_for(iid))
		if put > 0 and bag.remove({iid: put}):
			locker.add(iid, put)
			moved += put
	return moved


# --- S9: Exploration Preparation Profiles (Advisory Only) ---------------------------------

func expedition_profiles() -> Array:
	return defs.get("expedition_profiles", []) as Array


func check_expedition_readiness(profile_id: String, bag: Inventory, locker: Inventory) -> Dictionary:
	var pdef: Dictionary = _profile_by_id.get(profile_id, {})
	if pdef.is_empty():
		return {"ok": false, "reason": "Unknown profile"}
	var gs = _gs()
	var g4r: GuardianProgression4R = gs.guardian4r if gs != null else null
	var results: Array[Dictionary] = []
	var passed := 0
	for chk in (pdef.get("checks", []) as Array):
		var c := String(chk)
		var ok := false
		match c:
			"has_weapon":
				ok = is_weapon_owned(primary_weapon)
			"has_food_or_broth":
				ok = (bag.count("restorative_broth") + locker.count("restorative_broth") + bag.count("trail_ration") + locker.count("trail_ration")) > 0
			"has_flashlight_charge":
				ok = gs != null and (float(gs.flashlight_charge) > 2.0 or bag.count("battery") + locker.count("battery") > 0)
			"has_mining_upgrade":
				ok = (g4r != null and g4r.mining_speed_mult() > 1.0) or (gs != null and gs.res4j != null)
			"has_oxygen_supply":
				ok = (bag.count("abyssal_supply_pack") + locker.count("abyssal_supply_pack") + bag.count("o2_canister") + locker.count("o2_canister")) > 0
			"has_underwater_gear":
				ok = (g4r != null and (g4r.pressure_immune() or g4r.oxygen_drain_mult() < 0.8)) or (gs != null and gs.uw != null and gs.uw.has_gear("basic_rebreather"))
			"has_healing_supply":
				ok = (bag.count("restorative_broth") + locker.count("restorative_broth")) > 0
			"has_suit_module_or_armor":
				ok = g4r != null and (g4r.equipped_modules.size() > 0 or g4r.active_armor != "")
		if ok:
			passed += 1
		results.append({"check": c, "ok": ok})
	return {
		"ok": true,
		"id": profile_id,
		"name": String(pdef.name),
		"hazards": String(pdef.hazards),
		"passed": passed,
		"total": results.size(),
		"checks": results,
	}


func summary() -> Dictionary:
	sync_guardian_weapons()
	return {
		"primary_weapon": primary_weapon,
		"secondary_weapon": secondary_weapon,
		"owned_weapons": owned_weapons.keys(),
		"weapon_energy": snappedf(weapon_energy, 0.1),
		"active_loadout": active_loadout,
		"loadout_names": loadouts.map(func(l: Dictionary) -> String: return String(l.name)),
		"quickbar": quickbar.duplicate(),
		"protected_count": protected_items.size(),
		"pinned_recipes": pinned_recipes.duplicate(),
		"craft_history_count": craft_history.size(),
		"companion_cargo_count": companion_cargo.size(),
		"placed_utilities_count": placed_utilities.size(),
		"base_theme": base_theme,
	}


# --- Strict SaveV3 Serialization ("sandbox_4s", version 1) --------------------------------

func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"owned_weapons": owned_weapons.duplicate(),
		"primary_weapon": primary_weapon,
		"secondary_weapon": secondary_weapon,
		"weapon_energy": snappedf(weapon_energy, 0.1),
		"loadouts": loadouts.duplicate(true),
		"active_loadout": active_loadout,
		"quickbar": quickbar.duplicate(),
		"favorites": favorites.duplicate(),
		"protected_items": protected_items.duplicate(),
		"pinned_recipes": pinned_recipes.duplicate(),
		"craft_history": craft_history.duplicate(true),
		"companion_cargo": companion_cargo.duplicate(true),
		"ability_cooldowns": ability_cooldowns.duplicate(),
		"placed_utilities": placed_utilities.duplicate(true),
		"next_util_id": next_util_id,
		"base_theme": base_theme,
	}


func validate_dict(d: Variant) -> String:
	if not (d is Dictionary):
		return "sandbox_4s must be an object"
	var m: Dictionary = d
	for k in m:
		if not SAVE_KEYS.has(String(k)):
			return "unknown sandbox_4s key '%s'" % String(k)
	for k in SAVE_KEYS:
		if not m.has(k):
			return "missing sandbox_4s key '%s'" % k
	if int(m.version) != VERSION:
		return "unsupported sandbox_4s version"
	if not _weapon_by_id.has(String(m.primary_weapon)):
		return "invalid sandbox_4s.primary_weapon"
	if String(m.secondary_weapon) != "" and not _weapon_by_id.has(String(m.secondary_weapon)):
		return "invalid sandbox_4s.secondary_weapon"
	if float(m.weapon_energy) < 0.0 or float(m.weapon_energy) > 100.0:
		return "invalid sandbox_4s.weapon_energy"
	if not (m.quickbar is Array) or (m.quickbar as Array).size() != QUICKBAR_SLOTS:
		return "invalid sandbox_4s.quickbar size"
	if not (m.loadouts is Array) or (m.loadouts as Array).size() != LOADOUT_SLOTS:
		return "invalid sandbox_4s.loadouts size"
	if int(m.active_loadout) < 0 or int(m.active_loadout) >= LOADOUT_SLOTS:
		return "invalid sandbox_4s.active_loadout"
	if not _theme_by_id.has(String(m.base_theme)):
		return "invalid sandbox_4s.base_theme"
	if int(m.next_util_id) < 1:
		return "invalid sandbox_4s.next_util_id"
	if (m.craft_history as Array).size() > CRAFT_HISTORY_MAX:
		return "sandbox_4s.craft_history exceeds max"
	for uid in (m.companion_cargo as Dictionary):
		var arr = (m.companion_cargo as Dictionary)[uid]
		if not (arr is Array):
			return "invalid companion_cargo entry"
		for st in (arr as Array):
			if not (st is Dictionary) or int((st as Dictionary).get("count", 0)) <= 0:
				return "invalid companion_cargo stack count"
	return ""


func load_dict(d: Dictionary) -> void:
	reset()
	owned_weapons.clear()
	for wid in (d.owned_weapons as Dictionary):
		if bool((d.owned_weapons as Dictionary)[wid]) and _weapon_by_id.has(String(wid)):
			owned_weapons[String(wid)] = true
	owned_weapons["pulse_rifle"] = true
	primary_weapon = String(d.primary_weapon)
	secondary_weapon = String(d.secondary_weapon)
	weapon_energy = clampf(float(d.weapon_energy), 0.0, 100.0)
	loadouts.clear()
	for l in (d.loadouts as Array):
		loadouts.append((l as Dictionary).duplicate(true))
	active_loadout = int(d.active_loadout)
	quickbar.clear()
	for q in (d.quickbar as Array):
		quickbar.append(String(q))
	favorites.clear()
	for fk in (d.favorites as Dictionary):
		if bool((d.favorites as Dictionary)[fk]):
			favorites[String(fk)] = true
	protected_items.clear()
	for pk in (d.protected_items as Dictionary):
		if bool((d.protected_items as Dictionary)[pk]):
			protected_items[String(pk)] = true
	pinned_recipes.clear()
	for pr in (d.pinned_recipes as Array):
		pinned_recipes.append(String(pr))
	craft_history.clear()
	for ch in (d.craft_history as Array):
		craft_history.append((ch as Dictionary).duplicate(true))
	companion_cargo = (d.companion_cargo as Dictionary).duplicate(true)
	ability_cooldowns.clear()
	for ak in (d.ability_cooldowns as Dictionary):
		ability_cooldowns[String(ak)] = maxi(0, int((d.ability_cooldowns as Dictionary)[ak]))
	placed_utilities.clear()
	for pu in (d.placed_utilities as Array):
		placed_utilities.append((pu as Dictionary).duplicate(true))
	next_util_id = int(d.next_util_id)
	base_theme = String(d.base_theme)
	rev += 1
