class_name GuardianState
extends RefCounted
## Phase 4G Planet Guardians Progression, Cores, Codex, Weapon/Armor Upgrades & Planet Unlock.
## Pure rules (no scene nodes). Saved as SaveV3 "guardians" block; older saves
## without it load cleanly with fresh defaults.

const GUARDIAN_IDS := ["vespara", "kryolith", "neravoss"]
const CORE_IDS := ["brood_core", "crystal_core", "abyssal_core"]
const DEFS_PATH := "res://data/definitions/guardians_4g.json"

var db: ContentDB
var defs: Dictionary = {}
## guardian_id -> {"discovered": bool, "scanned": bool, "defeated": bool, "reward_claimed": bool}
var records: Dictionary = {}
var cores: Array = []
var weapon_tier: int = 1
var armor_tier: int = 0
var nav_core_activated := false
var unlocked_planets: Array = []


func _init(p_db: ContentDB) -> void:
	db = p_db
	_load_defs()
	reset()


func _load_defs() -> void:
	if FileAccess.file_exists(DEFS_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DEFS_PATH))
		if parsed is Dictionary:
			defs = parsed


func guardian_def(gid: String) -> Dictionary:
	return defs.get("guardians", {}).get(gid, {})


func reset() -> void:
	records.clear()
	for gid in GUARDIAN_IDS:
		records[gid] = {
			"discovered": false,
			"scanned": false,
			"defeated": false,
			"reward_claimed": false,
		}
	cores = []
	weapon_tier = 1
	armor_tier = 0
	nav_core_activated = false
	unlocked_planets = []


func mark_discovered(gid: String) -> bool:
	if not records.has(gid) or records[gid].discovered:
		return false
	records[gid].discovered = true
	return true


func mark_scanned(gid: String) -> bool:
	if not records.has(gid):
		return false
	records[gid].discovered = true
	if records[gid].scanned:
		return false
	records[gid].scanned = true
	return true


func mark_defeated(gid: String) -> bool:
	if not records.has(gid):
		return false
	records[gid].discovered = true
	if records[gid].defeated:
		return false
	records[gid].defeated = true
	return true


func is_discovered(gid: String) -> bool:
	return records.get(gid, {}).get("discovered", false) == true


func is_scanned(gid: String) -> bool:
	return records.get(gid, {}).get("scanned", false) == true


func is_defeated(gid: String) -> bool:
	return records.get(gid, {}).get("defeated", false) == true


func is_reward_claimed(gid: String) -> bool:
	return records.get(gid, {}).get("reward_claimed", false) == true


func has_core(core_id: String) -> bool:
	return cores.has(core_id)


## Phase 4V Guardian progress (HUD tracker / menu): defeated count, one row per Guardian in route order and
## the next goal. `capsule_state` is GuardianProgression4R.capsule_state (locked / building / installed / active).
func progress_summary(capsule_state := "locked") -> Dictionary:
	var rows: Array = []
	var done := 0
	var next := {}
	for gid in GUARDIAN_IDS:
		var d := guardian_def(gid)
		var full := String(d.get("name", gid.capitalize()))
		var row := {"id": gid, "name": full.get_slice(",", 0), "location": String(d.get("location", "")),
			"discovered": is_discovered(gid), "defeated": is_defeated(gid), "claimed": is_reward_claimed(gid)}
		rows.append(row)
		if row.defeated:
			done += 1
		if next.is_empty() and (not row.defeated or not row.claimed):
			next = row
	var goal := ""
	if not next.is_empty():
		if bool(next.defeated):
			goal = "Claim %s's reward at its arena" % next.name
		else:
			goal = "Next: %s · %s" % [next.name, next.location]
	else:
		goal = {"locked": "Build the Guardian Energy Capsule (Esc > Guardian Arsenal)", "building": "Energy Capsule building…",
			"installed": "Activate the Energy Capsule on the Ship Hub", "active": "Energy Capsule active · planet goal complete"}.get(capsule_state, "")
	return {"defeated": done, "total": GUARDIAN_IDS.size(), "rows": rows, "goal": goal, "capsule": capsule_state}


func cores_count() -> int:
	return cores.size()


func all_cores_collected() -> bool:
	for cid in CORE_IDS:
		if not cores.has(cid):
			return false
	return true


## Claim unique Guardian Core + material rewards once after defeat.
## Protected against repeat E, reload, chunk unload, and inventory overflow:
## Core is always granted into progression slots; materials go to bag first, overflow to ship locker.
func claim_reward(gid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not records.has(gid):
		return {"ok": false, "reason": "Unknown guardian"}
	if not is_defeated(gid):
		return {"ok": false, "reason": "Guardian not defeated yet"}
	if is_reward_claimed(gid):
		return {"ok": false, "reason": "Reward already claimed"}
	var gdef := guardian_def(gid)
	var core_id := String(gdef.get("core_id", ""))
	if core_id != "" and not cores.has(core_id):
		cores.append(core_id)
	var granted: Array = []
	for rw in gdef.get("rewards", []):
		var iid := String(rw.item_id)
		var cnt := int(rw.count)
		var to_bag := mini(cnt, bag.space_for(iid))
		if to_bag > 0:
			bag.add(iid, to_bag)
		if cnt - to_bag > 0:
			locker.add(iid, cnt - to_bag)
		granted.append({"item_id": iid, "count": cnt})
	records[gid].reward_claimed = true
	return {"ok": true, "core_id": core_id, "rewards": granted}


func guardian_shot_damage(weak_point := false) -> float:
	var base := float(defs.get("weapon_damage", {}).get(str(weapon_tier), 30))
	if weak_point:
		base *= float(defs.get("weak_point_multiplier", 1.75))
	return base


func bonus_max_hp() -> int:
	return armor_tier * 2


func can_apply_upgrade(recipe_id: String) -> String:
	match recipe_id:
		"craft_weapon_t2":
			return "Reinforced Weapon already equipped" if weapon_tier >= 2 else ""
		"craft_weapon_t3":
			return "Crystal-Powered Weapon already equipped" if weapon_tier >= 3 else ""
		"craft_armor_t1":
			return "Reinforced Exo-Armor already equipped" if armor_tier >= 1 else ""
		"craft_armor_t2":
			return "Abyssal Titan Armor already equipped" if armor_tier >= 2 else ""
	return "Unknown upgrade"


func apply_upgrade(recipe_id: String) -> String:
	var err := can_apply_upgrade(recipe_id)
	if err != "":
		return err
	match recipe_id:
		"craft_weapon_t2":
			weapon_tier = 2
		"craft_weapon_t3":
			weapon_tier = 3
		"craft_armor_t1":
			armor_tier = 1
		"craft_armor_t2":
			armor_tier = 2
	return ""


func activate_navigation_core() -> String:
	if nav_core_activated:
		return "Navigation Core already active (Next Sector unlocked)"
	if not all_cores_collected():
		return "Collect all 3 Guardian Cores (%d/3) before activating Navigation Core" % cores_count()
	nav_core_activated = true
	var next_id := String(defs.get("next_sector_planet", {}).get("id", "cinder_spire"))
	if next_id != "" and not unlocked_planets.has(next_id):
		unlocked_planets.append(next_id)
	return ""


func codex_bbcode() -> String:
	var lines := PackedStringArray()
	lines.append("[b]GUARDIAN CODEX (%d/3 Cores)[/b]" % cores_count())
	for gid in GUARDIAN_IDS:
		var gdef := guardian_def(gid)
		var gname := String(gdef.get("name", gid))
		var loc := String(gdef.get("location", ""))
		var st := "Undiscovered"
		if is_defeated(gid):
			st = "[color=#7fe6c8]DEFEATED[/color]" + (" · [color=#ffcf66]CORE[/color]" if has_core(String(gdef.get("core_id", ""))) else "")
		elif is_discovered(gid):
			st = "[color=#ffb070]DISCOVERED[/color]"
		lines.append("• %s (%s) — %s" % [gname, loc, st])
		if is_scanned(gid) or is_defeated(gid):
			lines.append("   [color=#8fd8ff]Weakness: %s[/color]" % String(gdef.get("weak_point", "")))
	if nav_core_activated:
		lines.append("[color=#7fe6c8]★ Ship Navigation Core ACTIVE · Next Sector Unlocked: Cinder Spire[/color]")
	elif all_cores_collected():
		lines.append("[color=#ffcf66]★ 3/3 Cores Ready! Press [C] at Cockpit to Activate Ship Navigation Core[/color]")
	return "\n".join(lines)


func to_dict() -> Dictionary:
	var rec_out := {}
	for gid in GUARDIAN_IDS:
		var r: Dictionary = records[gid]
		rec_out[gid] = {
			"discovered": r.discovered == true,
			"scanned": r.scanned == true,
			"defeated": r.defeated == true,
			"reward_claimed": r.reward_claimed == true,
		}
	var c_out := cores.duplicate()
	c_out.sort()
	var u_out := unlocked_planets.duplicate()
	u_out.sort()
	return {
		"records": rec_out,
		"cores": c_out,
		"weapon_tier": int(weapon_tier),
		"armor_tier": int(armor_tier),
		"nav_core_activated": nav_core_activated,
		"unlocked_planets": u_out,
	}


func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var allowed := ["records", "cores", "weapon_tier", "armor_tier", "nav_core_activated", "unlocked_planets"]
	for k in data:
		if not allowed.has(k):
			return false
	if not data.get("records") is Dictionary or not data.get("cores") is Array \
			or not (data.get("weapon_tier") is int or data.get("weapon_tier") is float) \
			or not (data.get("armor_tier") is int or data.get("armor_tier") is float) \
			or not data.get("nav_core_activated") is bool or not data.get("unlocked_planets") is Array:
		return false
	var wt := int(data.weapon_tier)
	var at := int(data.armor_tier)
	if wt < 1 or wt > 3 or at < 0 or at > 2:
		return false
	var parsed_rec := {}
	for gid in GUARDIAN_IDS:
		parsed_rec[gid] = {"discovered": false, "scanned": false, "defeated": false, "reward_claimed": false}
	for gid in data.records:
		if not gid is String or not parsed_rec.has(gid):
			return false
		var r = data.records[gid]
		if not r is Dictionary:
			return false
		for rk in r:
			if not ["discovered", "scanned", "defeated", "reward_claimed"].has(rk) or not r[rk] is bool:
				return false
		parsed_rec[gid] = {
			"discovered": r.get("discovered", false),
			"scanned": r.get("scanned", false),
			"defeated": r.get("defeated", false),
			"reward_claimed": r.get("reward_claimed", false),
		}
	var parsed_cores := []
	for cid in data.cores:
		if not cid is String or not CORE_IDS.has(cid) or parsed_cores.has(cid):
			return false
		parsed_cores.append(cid)
	var parsed_up := []
	for pid in data.unlocked_planets:
		if not pid is String or parsed_up.has(pid):
			return false
		parsed_up.append(pid)
	records = parsed_rec
	cores = parsed_cores
	weapon_tier = wt
	armor_tier = at
	nav_core_activated = data.nav_core_activated
	unlocked_planets = parsed_up
	return true
