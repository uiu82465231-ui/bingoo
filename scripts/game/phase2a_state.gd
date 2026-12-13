class_name Phase2AState
extends RefCounted
## Phase 2A rules (no scene nodes): brood nest + boss, egg drops (guaranteed
## first egg, then chance with pity + shards), ship incubator, the hatched
## Emberling (Kit PetInstance shape), its Ember burn skill with XP/level,
## Critical (25 s) with Standard/Hardcore outcomes, and the SaveV2 block.
##
## Owned by GameState1B (`state.p2`), which shares the bag, game clock and
## location. Every reward is a single state transition so reloading or
## pressing E again can never pay out twice.

const STATUS_SHIP := "ship"
const STATUS_FOLLOWING := "following"
const STATUS_IN_POD := "in_pod"
const STATUS_CRITICAL := "critical"
const STATUS_DEAD := "dead"
## Kit PetInstance.status values used by 2A pets.
const PET_STATUSES := [STATUS_SHIP, STATUS_FOLLOWING, STATUS_IN_POD, STATUS_CRITICAL, STATUS_DEAD]
const DIFFICULTIES := ["explorer", "standard", "hardcore"]


func survival_drain_mult() -> float:
	if difficulty == "explorer":
		return 0.5
	if difficulty == "hardcore":
		return 1.5
	return 1.0
const NEST_ID := "brood_nest"
const EGG_ID := "egg_ember"
const SHARD_ID := "egg_shard"

signal event(kind: String, info: Dictionary)

var db: ContentDB
## Owning GameState1B, held weakly: state.p2 -> this and this -> state would
## otherwise form a RefCounted cycle that is never freed.
var host:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(v):
		_host_ref = weakref(v) if v != null else null
var _host_ref: WeakRef

var difficulty := "standard"
## Nest: boss alive flag, clear/drop counters and the pity counter.
var nest := {}
## Loot waiting on the ground at the nest (null or {item_id, count, position}).
var ground_drop = null
## Incubator: egg_id "" when empty.
var incubator := {}
## Hatched pets (Kit PetInstance dictionaries).
var pets: Array = []
## Cosmetic trait per pet instance (kept outside PetInstance, which is closed).
var traits := {}
var cleared_thorns: Array = []
var hatched_total := 0
## Seeded RNG state so a reload cannot re-roll a drop or a trait.
var rng_state := 0

## Runtime only (not saved): skill cooldown.
var skill_cooldown_ms := 0.0


func _init(p_db: ContentDB, p_host = null) -> void:
	db = p_db
	host = p_host
	reset()


func reset(p_difficulty := "standard") -> void:
	difficulty = p_difficulty
	nest = {"id": NEST_ID, "boss_alive": true, "clears": 0, "eggs_dropped": 0, "misses": 0}
	ground_drop = null
	incubator = {"egg_id": "", "trait_id": "", "remaining_ms": 0, "boosted": false}
	pets = []
	traits = {}
	cleared_thorns = []
	hatched_total = 0
	rng_state = 20261129
	skill_cooldown_ms = 0.0


func cfg(path: String, fallback: Variant = null) -> Variant:
	return db.tune("phase2a." + path, fallback)


# --- Pet helpers --------------------------------------------------------------

func ember() -> Dictionary:
	return pets[0] if not pets.is_empty() else {}


func has_ember() -> bool:
	return not pets.is_empty()


func ember_status() -> String:
	return String(ember().get("status", ""))


func ember_following() -> bool:
	return ember_status() == STATUS_FOLLOWING


func ember_alive() -> bool:
	return has_ember() and ember_status() != STATUS_DEAD


func level_floor_xp(level: int) -> int:
	return (level - 1) * int(cfg("pet.xp_per_level", 30))


func skill_level() -> int:
	return int(ember().get("skill_levels", {}).get(String(cfg("skill.id", "ember_burn")), 0))


func skill_range() -> float:
	var r: Array = cfg("skill.range_m", [3.5, 5.0])
	return float(r[clampi(skill_level() - 1, 0, r.size() - 1)])


func skill_cooldown_total() -> float:
	var c: Array = cfg("skill.cooldown_ms", [8000, 5000])
	return float(c[clampi(skill_level() - 1, 0, c.size() - 1)])


func _rand() -> float:
	var r := RandomNumberGenerator.new()
	r.state = rng_state
	var v := r.randf()
	rng_state = r.state
	return v


# --- Time ---------------------------------------------------------------------

## Advance gameplay time. Returns events {"hatch_ready": bool, "critical_expired": String}.
func tick(delta: float) -> Dictionary:
	var out := {"hatch_ready": false, "critical_expired": ""}
	var ms := delta * 1000.0
	skill_cooldown_ms = maxf(0.0, skill_cooldown_ms - ms)
	if incubator.egg_id != "" and incubator.remaining_ms > 0:
		incubator.remaining_ms = maxf(0.0, float(incubator.remaining_ms) - ms)
		if incubator.remaining_ms <= 0.0:
			incubator.remaining_ms = 0
			out.hatch_ready = true
			event.emit("hatch_ready", {})
	if ember_status() == STATUS_CRITICAL:
		var inc: Dictionary = ember().incident
		inc.remaining_ms = maxf(0.0, float(inc.remaining_ms) - ms)
		if inc.remaining_ms <= 0.0:
			out.critical_expired = resolve_critical_lost("timeout")
	return out


# --- Nest, boss and drops -------------------------------------------------------

## A new trip regrows the nest (the boss returns) once its loot was taken.
func on_trip_start() -> void:
	if not nest.boss_alive and ground_drop == null:
		nest.boss_alive = true
		event.emit("boss_respawn", {})


## Boss defeated: decide the drop once. Returns the drop dictionary or {}.
func boss_defeated(drop_position: Vector3) -> Dictionary:
	if not nest.boss_alive:
		return {}
	nest.boss_alive = false
	nest.clears = int(nest.clears) + 1
	var nest_def := db.nest(host.planet_id if host else "forest_planet", NEST_ID)
	var p := float(nest_def.get("drop_probability", 0.35))
	var guaranteed := String(cfg("egg_drop_mode", "guaranteed_first")) == "guaranteed_first" and int(nest.eggs_dropped) == 0
	var pity := int(nest.misses) >= int(cfg("pity_after_misses", 2))
	var egg := guaranteed or pity or _rand() < p
	if egg:
		nest.eggs_dropped = int(nest.eggs_dropped) + 1
		nest.misses = 0
		ground_drop = {"item_id": EGG_ID, "count": 1, "position": drop_position,
			"reason": "first" if guaranteed else ("pity" if pity else "roll")}
	else:
		nest.misses = int(nest.misses) + 1
		ground_drop = {"item_id": SHARD_ID, "count": int(cfg("shards_per_miss", 1)), "position": drop_position, "reason": "miss"}
	if ember_following():
		add_xp(int(cfg("pet.xp_boss", 20)))
	event.emit("boss_defeated", ground_drop)
	return ground_drop


## Pick up the nest loot into the bag. "" on success, else the reason.
func pickup_drop() -> String:
	if ground_drop == null:
		return "Nothing here"
	var id := String(ground_drop.item_id)
	var n := int(ground_drop.count)
	if host.bag.space_for(id) < n:
		return "Bag full"
	host.bag.add(id, n)
	ground_drop = null
	event.emit("pickup", {"item_id": id, "count": n})
	return ""


# --- Incubator -----------------------------------------------------------------

func incubator_state() -> String:
	if incubator.egg_id == "":
		return "empty"
	return "ready" if float(incubator.remaining_ms) <= 0.0 else "hatching"


## Put an egg from the bag into the incubator. Rolls the trait now (saved).
func insert_egg() -> String:
	if incubator.egg_id != "":
		return "Incubator is busy"
	if host.bag.count(EGG_ID) < 1:
		return "No egg in the bag"
	var e := db.egg(EGG_ID)
	host.bag.remove({EGG_ID: 1})
	var total := 0
	for v in e.variants:
		total += int(v.weight)
	var pick := _rand() * total
	var trait_id := String(e.variants[0].trait_id)
	for v in e.variants:
		pick -= int(v.weight)
		if pick < 0.0:
			trait_id = String(v.trait_id)
			break
	incubator = {"egg_id": EGG_ID, "trait_id": trait_id, "remaining_ms": int(e.hatch_ms), "boosted": false}
	event.emit("egg_inserted", incubator.duplicate())
	return ""


## Spend one battery cell to halve the remaining hatch time (once per egg).
func boost_incubator() -> String:
	if incubator_state() != "hatching":
		return "Nothing hatching"
	if incubator.boosted:
		return "Already boosted"
	if not host.bag.remove({"battery": 1}):
		return "Need a battery cell"
	incubator.remaining_ms = int(float(incubator.remaining_ms) * float(cfg("incubator.battery_boost", 0.5)))
	incubator.boosted = true
	return ""


## Take the hatchling. First egg -> new Emberling; later eggs -> XP for it.
## Returns {"result": "new_pet"|"xp"|"", "error": String}.
func claim_hatch() -> Dictionary:
	if incubator_state() != "ready":
		return {"result": "", "error": "Not ready"}
	var trait_id := String(incubator.trait_id)
	incubator = {"egg_id": "", "trait_id": "", "remaining_ms": 0, "boosted": false}
	hatched_total += 1
	if not ember_alive():
		var id := String(cfg("pet.instance_id", "ember_01"))
		if has_ember():
			id = "%s_%d" % [id, hatched_total]
			pets.clear()
		var max_hp := int(db.creature(String(cfg("pet.creature_id", "ember_beetle"))).get("max_hp", 6))
		pets.append({
			"instance_id": id, "creature_id": String(cfg("pet.creature_id", "ember_beetle")),
			"level": 1, "xp": 0, "hp": max_hp, "gear_id": null, "status": STATUS_SHIP,
			"skill_levels": {String(cfg("skill.id", "ember_burn")): 1}, "incident": null,
		})
		traits = {id: trait_id}
		event.emit("hatched", {"instance_id": id, "trait_id": trait_id})
		return {"result": "new_pet", "error": ""}
	add_xp(int(cfg("pet.xp_extra_hatch", 40)))
	return {"result": "xp", "error": ""}


## 3 shards -> 1 egg (recipe craft_egg at the incubator). Atomic.
func craft_egg() -> String:
	var r := db.recipe("craft_egg")
	var need := int(r.inputs[0].count)
	if host.bag.count(SHARD_ID) + host.locker.count(SHARD_ID) < need:
		return "Need %d egg shards" % need
	if host.bag.space_for(EGG_ID) < 1 and host.bag.count(SHARD_ID) < need:
		return "Bag full"
	var from_bag := mini(host.bag.count(SHARD_ID), need)
	if not host.bag.remove({SHARD_ID: from_bag}):
		return "craft failed"
	if not host.locker.remove({SHARD_ID: need - from_bag}):
		host.bag.add(SHARD_ID, from_bag)
		return "craft failed"
	if host.bag.add(EGG_ID, 1) > 0:
		host.locker.add(EGG_ID, 1)
	return ""


# --- Emberling roles, skill, XP --------------------------------------------------

## Toggle Emberling Follow/rest. Only on the ship; one companion in the field.
func set_ember_follow(on: bool, on_ship: bool, lumen_following: bool) -> String:
	if not has_ember():
		return "No Emberling yet"
	var st := ember_status()
	if st == STATUS_DEAD:
		return "Emberling is gone (Hardcore)"
	if st == STATUS_IN_POD or st == STATUS_CRITICAL:
		return "Emberling needs rescuing first"
	if not on_ship:
		return "Pets can only be assigned on the ship"
	if on and lumen_following:
		return "Lumen is following. Only one companion goes out: set Lumen to Work first"
	if on and host != null and host.get("comp") != null and host.comp.active_uid != "":
		return "A Phase 4L companion is out. Only one companion goes out: recall it first ([H])"
	if on and host != null and not db.can_breathe(String(ember().creature_id), ember().gear_id, host.planet_id):
		return "Emberling cannot breathe %s here: fit a Spore rebreather first (pet pad, C)" % host.p2b.env_name(host.planet_id)
	ember().status = STATUS_FOLLOWING if on else STATUS_SHIP
	return ""


func add_xp(amount: int) -> bool:
	if not ember_alive() or amount <= 0:
		return false
	var e := ember()
	e.xp = int(e.xp) + amount
	var max_level := int(db.pet_skill(String(cfg("skill.id", "ember_burn"))).get("max_level", 2))
	var leveled := false
	while int(e.level) < max_level and int(e.xp) >= level_floor_xp(int(e.level) + 1):
		e.level = int(e.level) + 1
		e.skill_levels[String(cfg("skill.id", "ember_burn"))] = mini(int(e.level), max_level)
		leveled = true
		event.emit("level_up", {"level": e.level})
	return leveled


## Ember burn: clears one thorn patch for good. `patch_id` must be in range
## (checked by the scene). Returns "" or the reason it did not fire.
func use_skill(patch_id: String) -> String:
	if not ember_following():
		return "Emberling must be following"
	if skill_cooldown_ms > 0.0:
		return "Ember burn recharging (%ds)" % int(ceil(skill_cooldown_ms / 1000.0))
	if patch_id == "":
		return "No thorns in range"
	if not cfg("thorn_ids", []).has(patch_id):
		return "unknown thorn patch"
	if cleared_thorns.has(patch_id):
		return "Already burned"
	cleared_thorns.append(patch_id)
	skill_cooldown_ms = skill_cooldown_total()
	add_xp(int(cfg("pet.xp_skill_use", 10)))
	event.emit("skill", {"patch_id": patch_id})
	return ""


# --- Damage, Critical, Pod ----------------------------------------------------------

## Damage the following Emberling. At 0 HP it goes Critical for 25 s.
func damage_ember(amount: int, at: Vector3) -> bool:
	if not ember_following() or amount <= 0:
		return false
	var e := ember()
	e.hp = maxi(0, int(e.hp) - amount)
	if int(e.hp) == 0:
		e.status = STATUS_CRITICAL
		e.incident = {"planet_id": host.planet_id if host else "forest_planet",
			"position": GameState1B.vec_to_array(at), "remaining_ms": int(cfg("critical.duration_ms", 25000))}
		event.emit("critical", {})
		return true
	return false


## Player reached the Critical Emberling in time.
func revive_ember() -> bool:
	if ember_status() != STATUS_CRITICAL:
		return false
	var e := ember()
	var max_hp := int(db.creature(String(e.creature_id)).get("max_hp", 6))
	e.hp = maxi(1, int(ceil(max_hp * float(cfg("critical.revive_hp_fraction", 0.5)))))
	e.status = STATUS_FOLLOWING
	e.incident = null
	event.emit("revived", {})
	return true


## Critical not rescued (timer ran out, player left the area, or died).
## Standard: back to the ship pod bay with an XP penalty. Hardcore: gone.
## Returns "recovered" | "dead" | "".
func resolve_critical_lost(cause: String) -> String:
	if ember_status() != STATUS_CRITICAL:
		return ""
	var e := ember()
	e.incident = null
	if difficulty == "hardcore":
		e.status = STATUS_DEAD
		e.hp = 0
		event.emit("pet_dead", {"cause": cause})
		return "dead"
	e.status = STATUS_SHIP
	e.hp = int(db.creature(String(e.creature_id)).get("max_hp", 6))
	e.xp = maxi(level_floor_xp(int(e.level)), int(e.xp) - int(cfg("pet.xp_loss_standard", 10)))
	event.emit("pet_recovered", {"cause": cause})
	return "recovered"


## Explorer died. Following Emberling -> stasis Pod where it stood; a Critical
## Emberling counts as left behind.
func on_player_died(ember_ground: Vector3) -> String:
	if ember_status() == STATUS_FOLLOWING:
		var e := ember()
		e.status = STATUS_IN_POD
		e.incident = {"planet_id": host.planet_id if host else "forest_planet",
			"position": GameState1B.vec_to_array(ember_ground), "remaining_ms": null}
		return "pod"
	if ember_status() == STATUS_CRITICAL:
		return resolve_critical_lost("player_died")
	return ""


func release_ember_pod() -> bool:
	if ember_status() != STATUS_IN_POD:
		return false
	var e := ember()
	e.status = STATUS_FOLLOWING
	e.incident = null
	return true


## 4Y: moves only the pod position of an Emberling waiting in its stasis pod (status, items, XP, gear stay untouched).
## Returns false when there is no pod to move.
func relocate_ember_pod(pos: Vector3) -> bool:
	if ember_status() != STATUS_IN_POD or not (ember().get("incident") is Dictionary):
		return false
	ember().incident.position = GameState1B.vec_to_array(pos)
	return true


func incident_position() -> Variant:
	var inc = ember().get("incident")
	if inc is Dictionary:
		return GameState1B.array_to_vec(inc.get("position"))
	return null


# --- Objective -----------------------------------------------------------------------

func objective() -> String:
	match ember_status():
		STATUS_CRITICAL:
			return "Emberling is down! Reach it within %ds (E)" % int(ceil(float(ember().incident.remaining_ms) / 1000.0))
		STATUS_IN_POD:
			return "Recover Emberling from its stasis pod"
	if ground_drop != null:
		return "Pick up the %s at the brood nest" % db.item(String(ground_drop.item_id)).get("name", "loot")
	if host and host.bag.count(EGG_ID) > 0 and incubator.egg_id == "":
		return "Bring the Ember egg to the incubator on the ship"
	match incubator_state():
		"hatching":
			return "Egg hatching: %ds (a battery cell at the incubator halves it)" % int(ceil(float(incubator.remaining_ms) / 1000.0))
		"ready":
			return "The egg hatched! Claim it at the incubator"
	if has_ember() and ember_status() == STATUS_SHIP and nest.clears > 0:
		return "Take Emberling out (incubator: E) and burn thorns with X"
	if ember_following() and cleared_thorns.size() < cfg("thorn_ids", []).size():
		return "Ember burn (X) clears thorns near Emberling"
	return ""


# --- SaveV2 block --------------------------------------------------------------------

func to_dict() -> Dictionary:
	var drop = null
	if ground_drop != null:
		drop = {"item_id": ground_drop.item_id, "count": ground_drop.count,
			"position": GameState1B.vec_to_array(ground_drop.position), "reason": ground_drop.reason}
	# Timers tick in fractional ms; saves store whole ms (rounded up, so a
	# reload never shortens a countdown) because the loader requires integers.
	var inc := incubator.duplicate()
	inc.remaining_ms = int(ceil(float(inc.remaining_ms)))
	var pet_list := pets.duplicate(true)
	for p in pet_list:
		if p.incident is Dictionary and p.incident.get("remaining_ms") != null:
			p.incident.remaining_ms = int(ceil(float(p.incident.remaining_ms)))
	return {
		"difficulty": difficulty,
		"nest": nest.duplicate(),
		"ground_drop": drop,
		"incubator": inc,
		"pets": pet_list,
		"traits": traits.duplicate(),
		"cleared_thorns": cleared_thorns.duplicate(),
		"hatched_total": hatched_total,
		"rng_state": str(rng_state),
	}


static func _is_int(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(v) and float(int(v)) == float(v)


## Strict validation. Returns errors; applies nothing on error.
func load_dict(d: Variant) -> PackedStringArray:
	var errs := PackedStringArray()
	if not d is Dictionary:
		return PackedStringArray(["phase2a block missing"])
	var s := Phase2AState.new(db, host)
	if not DIFFICULTIES.has(d.get("difficulty")):
		errs.append("difficulty invalid")
	else:
		s.difficulty = d.difficulty
	var n = d.get("nest")
	if not n is Dictionary or n.get("id") != NEST_ID or not n.get("boss_alive") is bool:
		errs.append("nest invalid")
	else:
		for k in ["clears", "eggs_dropped", "misses"]:
			if not _is_int(n.get(k)) or int(n.get(k)) < 0:
				errs.append("nest %s invalid" % k)
		if errs.is_empty():
			if int(n.eggs_dropped) > int(n.clears):
				errs.append("nest dropped more eggs than clears")
			s.nest = {"id": NEST_ID, "boss_alive": n.boss_alive, "clears": int(n.clears),
				"eggs_dropped": int(n.eggs_dropped), "misses": int(n.misses)}
	var gd = d.get("ground_drop")
	if gd != null:
		var pos = GameState1B.array_to_vec(gd.get("position")) if gd is Dictionary else null
		if not gd is Dictionary or not [EGG_ID, SHARD_ID].has(gd.get("item_id")) or not _is_int(gd.get("count")) \
				or int(gd.get("count")) < 1 or pos == null or not ["first", "pity", "roll", "miss"].has(gd.get("reason")):
			errs.append("ground_drop invalid")
		else:
			if s.nest.get("boss_alive", true):
				errs.append("ground_drop while the boss is alive")
			s.ground_drop = {"item_id": gd.item_id, "count": int(gd.count), "position": pos, "reason": gd.reason}
	var inc = d.get("incubator")
	if not inc is Dictionary or not inc.get("egg_id") is String or not inc.get("trait_id") is String \
			or not _is_int(inc.get("remaining_ms")) or not inc.get("boosted") is bool:
		errs.append("incubator invalid")
	else:
		if inc.egg_id == "":
			if inc.trait_id != "" or int(inc.remaining_ms) != 0 or inc.boosted:
				errs.append("empty incubator has progress")
		else:
			var e := db.egg(String(inc.egg_id))
			var trait_ok := false
			for v in e.get("variants", []):
				trait_ok = trait_ok or v.trait_id == inc.trait_id
			if e.is_empty() or not trait_ok or int(inc.remaining_ms) < 0 or int(inc.remaining_ms) > int(e.hatch_ms):
				errs.append("incubator egg/trait/time invalid")
		s.incubator = {"egg_id": inc.egg_id, "trait_id": inc.trait_id, "remaining_ms": int(inc.remaining_ms), "boosted": inc.boosted}
	var pl = d.get("pets")
	if not pl is Array or pl.size() > 1:
		errs.append("pets invalid")
	else:
		for p in pl:
			errs.append_array(_validate_pet(p, s.difficulty))
			if errs.is_empty():
				s.pets.append(p.duplicate(true))
	var tr = d.get("traits")
	if not tr is Dictionary:
		errs.append("traits invalid")
	else:
		for k in tr:
			if not tr[k] is String or (not s.pets.is_empty() and k != s.pets[0].instance_id):
				errs.append("trait for unknown pet")
		s.traits = tr.duplicate()
	var ct = d.get("cleared_thorns")
	if not ct is Array:
		errs.append("cleared_thorns invalid")
	else:
		var seen := {}
		for id in ct:
			if not cfg("thorn_ids", []).has(id) or seen.has(id):
				errs.append("cleared thorn %s invalid" % str(id))
			seen[id] = true
		s.cleared_thorns = ct.duplicate()
	if not _is_int(d.get("hatched_total")) or int(d.get("hatched_total")) < 0:
		errs.append("hatched_total invalid")
	else:
		s.hatched_total = int(d.hatched_total)
		if s.pets.size() > s.hatched_total:
			errs.append("more pets than hatches")
	var rs = d.get("rng_state")
	if not rs is String or not String(rs).is_valid_int():
		errs.append("rng_state invalid")
	else:
		s.rng_state = String(rs).to_int()
	if not errs.is_empty():
		return errs
	for prop in ["difficulty", "nest", "ground_drop", "incubator", "pets", "traits", "cleared_thorns", "hatched_total", "rng_state"]:
		set(prop, s.get(prop))
	skill_cooldown_ms = 0.0
	return errs


func _validate_pet(p: Variant, save_difficulty: String) -> PackedStringArray:
	var errs := PackedStringArray()
	if not p is Dictionary:
		return PackedStringArray(["pet entry invalid"])
	var keys := ["instance_id", "creature_id", "level", "xp", "hp", "gear_id", "status", "skill_levels", "incident"]
	for k in p:
		if not keys.has(k):
			errs.append("pet has unknown field %s" % k)
	for k in keys:
		if not p.has(k):
			errs.append("pet missing %s" % k)
	if not errs.is_empty():
		return errs
	var c := db.creature(String(p.creature_id))
	if c.is_empty() or p.creature_id != cfg("pet.creature_id", "ember_beetle"):
		errs.append("pet creature unknown")
	if not p.instance_id is String or not RegEx.create_from_string("^[A-Za-z0-9_-]+$").search(p.instance_id):
		errs.append("pet instance_id invalid")
	var skill_id := String(cfg("skill.id", "ember_burn"))
	var max_level := int(db.pet_skill(skill_id).get("max_level", 2))
	if not _is_int(p.level) or int(p.level) < 1 or int(p.level) > max_level:
		errs.append("pet level invalid")
	if not _is_int(p.xp) or int(p.xp) < 0:
		errs.append("pet xp invalid")
	elif _is_int(p.level) and (int(p.xp) < level_floor_xp(int(p.level)) or (int(p.level) < max_level and int(p.xp) >= level_floor_xp(int(p.level) + 1))):
		errs.append("pet xp does not match level")
	if not _is_int(p.hp) or int(p.hp) < 0 or int(p.hp) > int(c.get("max_hp", 6)):
		errs.append("pet hp invalid")
	if p.gear_id != null and (not p.gear_id is String or db.pet_gear(p.gear_id).is_empty()):
		errs.append("pet gear unknown")
	if not PET_STATUSES.has(p.status):
		errs.append("pet status invalid")
	if not p.skill_levels is Dictionary or p.skill_levels.size() != 1 or not _is_int(p.skill_levels.get(skill_id)) \
			or int(p.skill_levels.get(skill_id)) != int(p.level):
		errs.append("pet skill levels invalid")
	var inc = p.incident
	var needs_incident: bool = p.status == STATUS_CRITICAL or p.status == STATUS_IN_POD
	if needs_incident != (inc != null):
		errs.append("pet incident does not match status")
	elif inc != null:
		if not inc is Dictionary or inc.get("planet_id") != (host.planet_id if host else "forest_planet") \
				or GameState1B.array_to_vec(inc.get("position")) == null:
			errs.append("pet incident invalid")
		elif p.status == STATUS_CRITICAL:
			if not _is_int(inc.get("remaining_ms")) or int(inc.remaining_ms) < 0 or int(inc.remaining_ms) > int(cfg("critical.duration_ms", 25000)):
				errs.append("critical time invalid")
		elif inc.get("remaining_ms") != null:
			errs.append("pod incident must not have a timer")
	if _is_int(p.hp):
		var down: bool = p.status == STATUS_DEAD or p.status == STATUS_CRITICAL
		if down != (int(p.hp) == 0):
			errs.append("pet hp does not match status")
	if p.status == STATUS_DEAD and save_difficulty != "hardcore":
		errs.append("only Hardcore pets can die")
	return errs


