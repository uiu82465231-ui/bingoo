class_name GuardianProgression4R
extends RefCounted
## Phase 4R Core Survival Sandbox: Guardian Attunement, Repeatable Rematch System,
## 12 Guardian Materials, 6 Swappable Equipment Modules, 15 Real-Effect Guardian Recipes,
## Tri-Chamber Ship Guardian Energy Capsule (+120 kW / +500 kJ), Raid Frequency Modes & Clues.
##
## Held by GameState1B as state.guardian4r; holds WeakRefs ONLY (zero RefCounted cycles).
## Persisted in optional strict SaveV3 block "guardians_4r" (version 1).

const DEFS_PATH := "res://data/definitions/guardians_4r.json"
const VERSION := 1
const MAX_MODULE_SLOTS := 2
const RAID_MODES := ["peaceful", "relaxed", "standard", "high"]
const CAPSULE_STATES := ["locked", "building", "installed", "active"]
const SAVE_KEYS := [
	"version", "attuned", "first_loot_claimed", "rematch_clears", "rematch_active",
	"rematch_pending", "encounter_id", "equipped_modules", "crafted_tech",
	"active_weapon", "active_armor", "capsule_state", "capsule_remaining_ms",
	"capsule_spent", "capsule_completion_awarded", "clues", "raid_mode"
]

var _gs_ref: WeakRef
var defs: Dictionary = {}
var _recipe_by_id: Dictionary = {}
var _module_by_id: Dictionary = {}
var _mat_by_id: Dictionary = {}

var attuned: Dictionary = {}              # gid -> true (permanent first-clear milestone)
var first_loot_claimed: Dictionary = {}   # gid -> true (prevents legacy double-grant)
var rematch_clears: Dictionary = {}       # gid -> int count
var rematch_active: Dictionary = {}       # gid -> int encounter_id (live rematch boss)
var rematch_pending: Dictionary = {}      # gid -> int encounter_id (unclaimed rematch pedestal)
var encounter_id := 0

var equipped_modules: Array[String] = []  # up to 2 swappable suit modules
var crafted_tech: Dictionary = {}         # recipe_id -> true
var active_weapon := ""                   # "", venom_pulse_weapon, crystal_resonance_weapon, tidal_pulse_weapon
var active_armor := ""                    # "", brood_carapace_armor, titan_guard_armor, abyssal_pressure_suit

var capsule_state := "locked"             # locked | building | installed | active
var capsule_remaining_ms := 0
var capsule_spent: Dictionary = {}
var capsule_completion_awarded := false

var clues: Dictionary = {}                # clue_id -> true
var raid_mode := "standard"               # peaceful | relaxed | standard | high
var rev := 0


func _init(p_gs = null) -> void:
	_load_defs()
	if p_gs != null:
		_gs_ref = weakref(p_gs)
	reset()


func bind(p_gs) -> void:
	_gs_ref = weakref(p_gs) if p_gs != null else null
	sync_legacy_attunement()


func _gs():
	return _gs_ref.get_ref() if _gs_ref != null else null


func _load_defs() -> void:
	if FileAccess.file_exists(DEFS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFS_PATH))
		if parsed is Dictionary:
			defs = parsed
	_recipe_by_id.clear()
	for r in (defs.get("guardian_recipes", []) as Array):
		_recipe_by_id[String(r.id)] = r
	_module_by_id.clear()
	for m in (defs.get("modules", []) as Array):
		_module_by_id[String(m.id)] = m
	_mat_by_id.clear()
	for mt in (defs.get("materials", []) as Array):
		_mat_by_id[String(mt.id)] = mt


func reset() -> void:
	attuned.clear()
	first_loot_claimed.clear()
	rematch_clears.clear()
	rematch_active.clear()
	rematch_pending.clear()
	encounter_id = 0
	equipped_modules.clear()
	crafted_tech.clear()
	active_weapon = ""
	active_armor = ""
	capsule_state = "locked"
	capsule_remaining_ms = 0
	capsule_spent.clear()
	capsule_completion_awarded = false
	clues.clear()
	raid_mode = "standard"
	rev += 1


## Automatically credits permanent Guardian Attunement for legacy saves without re-dropping unique Cores.
func sync_legacy_attunement() -> void:
	var gs = _gs()
	if gs == null or gs.guardians == null:
		return
	var core_map := {"vespara": "brood_core", "kryolith": "crystal_core", "neravoss": "abyssal_core"}
	for gid in GuardianState.GUARDIAN_IDS:
		if gs.guardians.is_defeated(gid) or gs.guardians.has_core(String(core_map[gid])):
			attuned[gid] = true
			if gs.guardians.is_reward_claimed(gid):
				first_loot_claimed[gid] = true


func is_attuned(gid: String) -> bool:
	sync_legacy_attunement()
	return bool(attuned.get(gid, false))


func attuned_count() -> int:
	sync_legacy_attunement()
	var n := 0
	for gid in GuardianState.GUARDIAN_IDS:
		if bool(attuned.get(gid, false)):
			n += 1
	return n


func all_guardians_attuned() -> bool:
	return attuned_count() == GuardianState.GUARDIAN_IDS.size()


# --- Guardian First-Clear Loot & Rematch System (R5) --------------------------------------

func _grant_items(items: Dictionary, bag: Inventory, locker: Inventory) -> Dictionary:
	var granted := {}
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
		granted[String(iid)] = qty
	return granted


## Called when claiming a first-clear Guardian pedestal: records permanent attunement + deterministic materials.
func on_first_clear_claimed(gid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not GuardianState.GUARDIAN_IDS.has(gid):
		return {}
	attuned[gid] = true
	if bool(first_loot_claimed.get(gid, false)):
		return {}
	first_loot_claimed[gid] = true
	var table: Dictionary = defs.get("rematch_loot", {}).get(gid, {}).get("first_clear", {})
	var granted := _grant_items(table, bag, locker)
	rev += 1
	return granted


func can_start_rematch(gid: String) -> Dictionary:
	if not GuardianState.GUARDIAN_IDS.has(gid):
		return {"ok": false, "reason": "Unknown Guardian"}
	sync_legacy_attunement()
	if not is_attuned(gid):
		return {"ok": false, "reason": "Defeat this Guardian once before starting a Rematch"}
	if rematch_active.has(gid):
		return {"ok": false, "reason": "Rematch already active"}
	if rematch_pending.has(gid):
		return {"ok": false, "reason": "Claim pending Rematch rewards at the Resonance Altar first"}
	return {"ok": true}


func start_rematch(gid: String) -> Dictionary:
	var chk := can_start_rematch(gid)
	if not bool(chk.ok):
		return chk
	encounter_id += 1
	rematch_active[gid] = encounter_id
	rev += 1
	return {"ok": true, "guardian": gid, "encounter_id": encounter_id}


func on_rematch_defeated(gid: String) -> bool:
	if not rematch_active.has(gid):
		return false
	var eid := int(rematch_active[gid])
	rematch_active.erase(gid)
	rematch_pending[gid] = eid
	rematch_clears[gid] = int(rematch_clears.get(gid, 0)) + 1
	rev += 1
	return true


func cancel_rematch(gid: String) -> void:
	if rematch_active.has(gid):
		rematch_active.erase(gid)
		rev += 1


func claim_rematch_reward(gid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not rematch_pending.has(gid):
		return {"ok": false, "reason": "No pending Rematch reward"}
	var eid := int(rematch_pending[gid])
	rematch_pending.erase(gid)
	var table: Dictionary = defs.get("rematch_loot", {}).get(gid, {}).get("rematch", {})
	var granted := _grant_items(table, bag, locker)
	rev += 1
	return {"ok": true, "guardian": gid, "encounter_id": eid, "rewards": granted}


# --- Swappable Equipment Modules (R3, Strict Conservation) --------------------------------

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


func craft_module(mod_id: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not _module_by_id.has(mod_id):
		return {"ok": false, "reason": "Unknown module"}
	var def: Dictionary = _module_by_id[mod_id]
	var cost: Dictionary = def.get("cost", {})
	if not _take_cost(cost, bag, locker):
		return {"ok": false, "reason": "Insufficient materials"}
	_grant_items({mod_id: 1}, bag, locker)
	rev += 1
	return {"ok": true, "id": mod_id, "name": String(def.name)}


func equip_module(mod_id: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not _module_by_id.has(mod_id):
		return {"ok": false, "reason": "Unknown module"}
	if equipped_modules.has(mod_id):
		return {"ok": false, "reason": "Module already equipped"}
	if equipped_modules.size() >= MAX_MODULE_SLOTS:
		return {"ok": false, "reason": "All %d suit module slots are full (unequip one first)" % MAX_MODULE_SLOTS}
	if not _take_cost({mod_id: 1}, bag, locker):
		return {"ok": false, "reason": "Module not in bag or locker"}
	equipped_modules.append(mod_id)
	rev += 1
	return {"ok": true, "equipped": equipped_modules.duplicate()}


func unequip_module(mod_id: String, bag: Inventory, locker: Inventory) -> Dictionary:
	var idx := equipped_modules.find(mod_id)
	if idx < 0:
		return {"ok": false, "reason": "Module not equipped"}
	equipped_modules.remove_at(idx)
	_grant_items({mod_id: 1}, bag, locker)
	rev += 1
	return {"ok": true, "equipped": equipped_modules.duplicate()}


# --- 15 Guardian Technology Recipes & Live Gameplay Effects (R6) --------------------------

func guardian_recipes() -> Array:
	return defs.get("guardian_recipes", []) as Array


func recipe_def(rid: String) -> Dictionary:
	return _recipe_by_id.get(rid, {})


func can_craft_guardian_item(rid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not _recipe_by_id.has(rid):
		return {"ok": false, "reason": "Unknown Guardian recipe"}
	if bool(crafted_tech.get(rid, false)):
		return {"ok": false, "reason": "Already crafted"}
	var r: Dictionary = _recipe_by_id[rid]
	var gid := String(r.get("guardian", ""))
	if gid != "" and not is_attuned(gid):
		return {"ok": false, "reason": "Defeat %s first" % gid.capitalize()}
	if not _has_cost(r.get("cost", {}), bag, locker):
		return {"ok": false, "reason": "Need more Guardian Materials"}
	return {"ok": true}


func craft_guardian_item(rid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	var chk := can_craft_guardian_item(rid, bag, locker)
	if not bool(chk.ok):
		return chk
	var r: Dictionary = _recipe_by_id[rid]
	if not _take_cost(r.get("cost", {}), bag, locker):
		return {"ok": false, "reason": "Need more Guardian Materials"}
	crafted_tech[rid] = true
	var slot := String(r.get("slot", ""))
	if slot == "weapon":
		active_weapon = rid
	elif slot == "armor":
		active_armor = rid
	rev += 1
	return {"ok": true, "id": rid, "name": String(r.name), "slot": slot}


func select_guardian_equipment(rid: String) -> bool:
	if not bool(crafted_tech.get(rid, false)) or not _recipe_by_id.has(rid):
		return false
	var slot := String(_recipe_by_id[rid].get("slot", ""))
	if slot == "weapon":
		active_weapon = rid
		rev += 1
		return true
	if slot == "armor":
		active_armor = rid
		rev += 1
		return true
	return false


## 4W-02D: take the Guardian armour off. The recipe stays crafted; nothing is moved, created or destroyed.
func unequip_armor() -> bool:
	if active_armor == "":
		return false
	active_armor = ""
	rev += 1
	return true


## What the worn armour does right now, for the equipment screen.
func armor_bonus_text() -> String:
	if active_armor == "":
		return "no Guardian armour bonus"
	var parts := ["-%d%% damage taken" % int(roundf(float(_recipe_by_id.get(active_armor, {}).get("effects", {}).get("armor_reduce", 0.0)) * 100.0)),
		"+%d Max HP" % bonus_max_hp()]
	if armor_bio_resist() > 0.0:
		parts.append("%d%% less spore damage" % int(roundf(armor_bio_resist() * 100.0)))
	return " · ".join(PackedStringArray(parts))


func _mod_effect_sum(key: String) -> float:
	var s := 0.0
	for mid in equipped_modules:
		s += float(_module_by_id.get(mid, {}).get("effects", {}).get(key, 0.0))
	return s


## Phase 4W-01A: effects of a Guardian weapon recipe, only when that weapon is crafted. The combat code asks with the id of the
## weapon that actually fires, so a Guardian weapon selected earlier never boosts the Pulse Rifle or another weapon.
func weapon_effects_for(wid: String) -> Dictionary:
	if not bool(crafted_tech.get(wid, false)) or not _recipe_by_id.has(wid):
		return {}
	var r: Dictionary = _recipe_by_id[wid]
	if String(r.get("slot", "")) != "weapon":
		return {}
	return r.get("effects", {}) as Dictionary


## Kept for the UI and older tests: the bonus of the *selected* Guardian weapon. Combat no longer adds it (4W-01A: it is
## part of that weapon's own base_damage, see docs/WEAPON-SYSTEM-4W-01A.md).
func weapon_damage_bonus() -> float:
	return float(_recipe_by_id.get(active_weapon, {}).get("effects", {}).get("damage_bonus", 0.0))


func weapon_damage_mult() -> float:
	return 1.0 + _mod_effect_sum("damage_mult")


func weak_point_bonus() -> float:
	return float(_recipe_by_id.get(active_weapon, {}).get("effects", {}).get("weak_point_bonus", 0.0))


func weapon_dot_dps() -> float:
	return float(_recipe_by_id.get(active_weapon, {}).get("effects", {}).get("dot_dps", 0.0))


func underwater_damage_bonus() -> float:
	return float(_recipe_by_id.get(active_weapon, {}).get("effects", {}).get("underwater_bonus", 0.0))


func armor_damage_reduction() -> float:
	var arm := float(_recipe_by_id.get(active_armor, {}).get("effects", {}).get("armor_reduce", 0.0))
	return clampf(arm + _mod_effect_sum("dmg_reduce"), 0.0, 0.60)


## 4W-02D: biological resistance of the equipped armour (spore / toxin damage only).
func armor_bio_resist() -> float:
	return clampf(float(_recipe_by_id.get(active_armor, {}).get("effects", {}).get("bio_resist", 0.0)), 0.0, 0.60)


func bonus_max_hp() -> int:
	return int(_recipe_by_id.get(active_armor, {}).get("effects", {}).get("bonus_hp", 0))


func mining_speed_mult() -> float:
	var m := 1.0 + _mod_effect_sum("mining_mult")
	if bool(crafted_tech.get("resonance_mining_module", false)):
		m += 0.50
	return m


func harvest_speed_mult() -> float:
	var m := 1.0 + _mod_effect_sum("mining_mult")
	if bool(crafted_tech.get("bio_harvester_upgrade", false)):
		m += 0.35
	return m


func bio_yield_bonus() -> int:
	return 1 if bool(crafted_tech.get("bio_harvester_upgrade", false)) else 0


func move_speed_mult() -> float:
	var m := 1.0 + _mod_effect_sum("speed_mult")
	m += float(_recipe_by_id.get(active_armor, {}).get("effects", {}).get("speed_penalty", 0.0))
	return maxf(0.75, m)


func swim_speed_mult() -> float:
	var m := move_speed_mult()
	m += float(_recipe_by_id.get(active_armor, {}).get("effects", {}).get("swim_speed_mult", 0.0))
	return m


func oxygen_drain_mult() -> float:
	var m := 1.0 - _mod_effect_sum("energy_save") - _mod_effect_sum("env_resist") * 0.5
	if bool(crafted_tech.get("abyssal_rebreather", false)):
		m *= 0.50
	return clampf(m, 0.25, 1.0)


## Phase 4W-04: flashlight drain multiplier of the equipped modules (Flux Efficiency Module `energy_save` 0.25 -> x0.75).
## The same effect key that already lowers oxygen drain; it can only be equipped once, so it never stacks with itself.
func lamp_drain_mult() -> float:
	return clampf(1.0 - _mod_effect_sum("energy_save"), 0.25, 1.0)


func pressure_immune() -> bool:
	return bool(_recipe_by_id.get(active_armor, {}).get("effects", {}).get("pressure_immune", false))


## Configured effect of a crafted item as a whole percentage (0 while it is not crafted).
func _crafted_pct(rid: String, key: String) -> int:
	if not bool(crafted_tech.get(rid, false)):
		return 0
	return int(round(float(_recipe_by_id.get(rid, {}).get("effects", {}).get(key, 0.0)) * 100.0))


func companion_damage_bonus_pct() -> int:
	return _crafted_pct("companion_bio_harness", "companion_damage_mult")


func companion_stamina_bonus_pct() -> int:
	return _crafted_pct("companion_bio_harness", "companion_stamina_mult")


func companion_armor_pct() -> int:
	return clampi(_crafted_pct("pressure_companion_gear", "companion_armor"), 0, 60)


func companion_damage_mult() -> float:
	return 1.0 + float(companion_damage_bonus_pct()) / 100.0


func companion_aquatic_safe() -> bool:
	return bool(crafted_tech.get("pressure_companion_gear", false))


func bio_power_bonus_pct() -> int:
	return 25 if bool(crafted_tech.get("advanced_bio_reactor", false)) else 0


func crystal_power_bonus_pct() -> int:
	return 25 if bool(crafted_tech.get("crystal_power_upgrade", false)) else 0


func battery_cap_bonus_pct() -> int:
	return 25 if bool(crafted_tech.get("advanced_energy_storage", false)) else 0


func machine_speed_bonus_pct() -> int:
	return 15 if bool(crafted_tech.get("industrial_cooling_module", false)) else 0


func equipment_comparison(rid: String) -> Dictionary:
	var r: Dictionary = _recipe_by_id.get(rid, {})
	if r.is_empty():
		return {}
	var eff: Dictionary = r.get("effects", {})
	return {
		"current_weapon_bonus": weapon_damage_bonus(),
		"new_weapon_bonus": float(eff.get("damage_bonus", weapon_damage_bonus())),
		"current_armor_reduce_pct": int(roundf(armor_damage_reduction() * 100.0)),
		"new_armor_reduce_pct": int(roundf(clampf(float(eff.get("armor_reduce", armor_damage_reduction())) + _mod_effect_sum("dmg_reduce"), 0.0, 0.60) * 100.0)),
		"current_mining_mult": mining_speed_mult(),
		"current_o2_drain_mult": oxygen_drain_mult(),
	}


# --- Ship Guardian Energy Capsule (R7, Tri-Chamber Ship Power Core) -----------------------

func capsule_def() -> Dictionary:
	return defs.get("energy_capsule", {}) as Dictionary


func can_build_capsule(bag: Inventory, locker: Inventory) -> Dictionary:
	if capsule_state != "locked":
		return {"ok": false, "reason": "Energy Capsule already %s" % capsule_state}
	if not all_guardians_attuned():
		return {"ok": false, "reason": "Defeat all 3 Planet Guardians first (%d/3)" % attuned_count()}
	var cost: Dictionary = capsule_def().get("cost", {})
	if not _has_cost(cost, bag, locker):
		return {"ok": false, "reason": "Need Guardian Shards & Resonance Tissues"}
	return {"ok": true}


func start_capsule_build(bag: Inventory, locker: Inventory) -> Dictionary:
	var chk := can_build_capsule(bag, locker)
	if not bool(chk.ok):
		return chk
	var cost: Dictionary = capsule_def().get("cost", {})
	if not _take_cost(cost, bag, locker):
		return {"ok": false, "reason": "Insufficient Guardian Materials"}
	capsule_spent = cost.duplicate()
	capsule_state = "building"
	capsule_remaining_ms = int(capsule_def().get("build_ms", 15000))
	rev += 1
	return {"ok": true, "remaining_ms": capsule_remaining_ms}


func cancel_capsule_build(bag: Inventory, locker: Inventory) -> Dictionary:
	if capsule_state != "building":
		return {"ok": false, "reason": "No Energy Capsule build in progress"}
	var refunded := _grant_items(capsule_spent, bag, locker)
	capsule_spent.clear()
	capsule_state = "locked"
	capsule_remaining_ms = 0
	rev += 1
	return {"ok": true, "refunded": refunded}


func tick_ms(dt_ms: int) -> bool:
	if capsule_state != "building" or dt_ms <= 0:
		return false
	capsule_remaining_ms = maxi(0, capsule_remaining_ms - dt_ms)
	if capsule_remaining_ms == 0:
		capsule_state = "installed"
		capsule_spent.clear()
		rev += 1
		return true
	return false


func activate_capsule() -> Dictionary:
	if capsule_state == "active":
		return {"ok": false, "reason": "Guardian Energy Capsule already active"}
	if capsule_state != "installed":
		return {"ok": false, "reason": "Finish assembling Guardian Energy Capsule first"}
	capsule_state = "active"
	var first_time := not capsule_completion_awarded
	capsule_completion_awarded = true
	rev += 1
	return {
		"ok": true,
		"first_completion": first_time,
		"power_bonus_kw": capsule_power_bonus_kw(),
		"energy_reserve_kj": capsule_energy_reserve_kj(),
	}


func capsule_power_bonus_kw() -> int:
	return int(capsule_def().get("power_bonus_kw", 120)) if capsule_state == "active" else 0


func capsule_energy_reserve_kj() -> int:
	return int(capsule_def().get("energy_reserve_kj", 500)) if capsule_state == "active" else 0


# --- Guardian Exploration Clues & Raid Mode Options (R8 & R10) ----------------------------

func discover_clue(clue_id: String) -> Dictionary:
	var cdefs: Dictionary = defs.get("guardian_clues", {})
	if not cdefs.has(clue_id):
		return {"ok": false, "reason": "Unknown clue"}
	if bool(clues.get(clue_id, false)):
		return {"ok": false, "reason": "Already discovered"}
	clues[clue_id] = true
	var c: Dictionary = cdefs[clue_id]
	var gid := String(c.get("guardian", ""))
	var gs = _gs()
	if gs != null and gs.guardians != null and gid != "":
		gs.guardians.mark_discovered(gid)
		gs.guardians.mark_scanned(gid)
	rev += 1
	return {"ok": true, "id": clue_id, "guardian": gid, "name": String(c.name), "text": String(c.text)}


func set_raid_mode(mode: String) -> bool:
	if not RAID_MODES.has(mode):
		return false
	raid_mode = mode
	rev += 1
	return true


func raid_interval_mult() -> float:
	match raid_mode:
		"peaceful":
			return 0.0
		"relaxed":
			return 2.0
		"high":
			return 0.6
		_:
			return 1.0


func summary() -> Dictionary:
	sync_legacy_attunement()
	return {
		"attuned_count": attuned_count(),
		"attuned": attuned.keys(),
		"rematch_clears": rematch_clears.duplicate(),
		"rematch_active": rematch_active.keys(),
		"rematch_pending": rematch_pending.keys(),
		"equipped_modules": equipped_modules.duplicate(),
		"crafted_tech_count": crafted_tech.size(),
		"active_weapon": active_weapon,
		"active_armor": active_armor,
		"capsule_state": capsule_state,
		"capsule_remaining_ms": capsule_remaining_ms,
		"capsule_power_kw": capsule_power_bonus_kw(),
		"capsule_reserve_kj": capsule_energy_reserve_kj(),
		"clues_found": clues.size(),
		"raid_mode": raid_mode,
	}


# --- Strict SaveV3 Serialization ("guardians_4r", version 1) ------------------------------

func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"attuned": attuned.duplicate(),
		"first_loot_claimed": first_loot_claimed.duplicate(),
		"rematch_clears": rematch_clears.duplicate(),
		"rematch_active": rematch_active.duplicate(),
		"rematch_pending": rematch_pending.duplicate(),
		"encounter_id": encounter_id,
		"equipped_modules": equipped_modules.duplicate(),
		"crafted_tech": crafted_tech.duplicate(),
		"active_weapon": active_weapon,
		"active_armor": active_armor,
		"capsule_state": capsule_state,
		"capsule_remaining_ms": capsule_remaining_ms,
		"capsule_spent": capsule_spent.duplicate(),
		"capsule_completion_awarded": capsule_completion_awarded,
		"clues": clues.duplicate(),
		"raid_mode": raid_mode,
	}


func validate_dict(d: Variant) -> String:
	if not (d is Dictionary):
		return "guardians_4r must be an object"
	var m: Dictionary = d
	for k in m:
		if not SAVE_KEYS.has(String(k)):
			return "unknown guardians_4r key '%s'" % String(k)
	for k in SAVE_KEYS:
		if not m.has(k):
			return "missing guardians_4r key '%s'" % k
	if int(m.version) != VERSION:
		return "unsupported guardians_4r version"
	if not CAPSULE_STATES.has(String(m.capsule_state)):
		return "invalid guardians_4r.capsule_state"
	if not RAID_MODES.has(String(m.raid_mode)):
		return "invalid guardians_4r.raid_mode"
	if int(m.capsule_remaining_ms) < 0 or int(m.encounter_id) < 0:
		return "negative guardians_4r counter"
	if not (m.equipped_modules is Array) or (m.equipped_modules as Array).size() > MAX_MODULE_SLOTS:
		return "invalid guardians_4r.equipped_modules"
	var seen_mods := {}
	for mid in (m.equipped_modules as Array):
		var sm := String(mid)
		if not _module_by_id.has(sm) or seen_mods.has(sm):
			return "invalid or duplicate module '%s'" % sm
		seen_mods[sm] = true
	for gid in (m.attuned as Dictionary):
		if not GuardianState.GUARDIAN_IDS.has(String(gid)):
			return "unknown guardian id '%s' in attuned" % String(gid)
	for rid in (m.crafted_tech as Dictionary):
		if not _recipe_by_id.has(String(rid)):
			return "unknown guardian recipe '%s'" % String(rid)
	return ""


func load_dict(d: Dictionary) -> void:
	reset()
	for k in (d.attuned as Dictionary):
		if bool((d.attuned as Dictionary)[k]):
			attuned[String(k)] = true
	for k in (d.first_loot_claimed as Dictionary):
		if bool((d.first_loot_claimed as Dictionary)[k]):
			first_loot_claimed[String(k)] = true
	for k in (d.rematch_clears as Dictionary):
		rematch_clears[String(k)] = int((d.rematch_clears as Dictionary)[k])
	for k in (d.rematch_active as Dictionary):
		rematch_active[String(k)] = int((d.rematch_active as Dictionary)[k])
	for k in (d.rematch_pending as Dictionary):
		rematch_pending[String(k)] = int((d.rematch_pending as Dictionary)[k])
	encounter_id = int(d.encounter_id)
	for mid in (d.equipped_modules as Array):
		equipped_modules.append(String(mid))
	for rid in (d.crafted_tech as Dictionary):
		if bool((d.crafted_tech as Dictionary)[rid]):
			crafted_tech[String(rid)] = true
	active_weapon = String(d.active_weapon)
	active_armor = String(d.active_armor)
	# 4W-02A: only legally equipped armour counts (crafted, and an armour recipe). A file naming anything else keeps its
	# crafted items; the slot is simply empty, so no Max HP or damage bonus comes from an item the explorer never made.
	if active_armor != "" and (not bool(crafted_tech.get(active_armor, false)) or String(_recipe_by_id.get(active_armor, {}).get("slot", "")) != "armor"):
		active_armor = ""
	capsule_state = String(d.capsule_state)
	capsule_remaining_ms = int(d.capsule_remaining_ms)
	for k in (d.capsule_spent as Dictionary):
		capsule_spent[String(k)] = int((d.capsule_spent as Dictionary)[k])
	capsule_completion_awarded = bool(d.capsule_completion_awarded)
	for k in (d.clues as Dictionary):
		if bool((d.clues as Dictionary)[k]):
			clues[String(k)] = true
	raid_mode = String(d.raid_mode)
	rev += 1
