class_name Phase2BState
extends RefCounted
## Phase 2B rules (no scene nodes): Star Map travel between the Verdant moon
## (forest, home) and the Spore moon, the spore-haze atmosphere rule and the
## Spore rebreather pet gear.
##
## The current planet is GameState1B.planet_id (the save body's planet_id).
## This object saves the travel history as the SaveV3 "phase2b" block. Every
## planet's own progress (ores, thorns, nest, trips) stays in the shared
## state, so flying away never resets it.
##
## Atmosphere rule: a companion goes out only where it can breathe
## (ContentDB.can_breathe: creature environments or fitted gear). Travel is
## never blocked by a companion: one that cannot breathe the destination
## rests on the ship, and the player can still land and explore alone.

const HOME := "forest_planet"
const MOON := "spore_moon"
const GEAR_ID := "spore_rebreather"
const RECIPE_ID := "craft_rebreather"
const SPORE_ID := "ore_spore"

var db: ContentDB
## Owning GameState1B, held weakly (see Phase2AState.host).
var host:
	get: return _host_ref.get_ref() if _host_ref != null else null
	set(v): _host_ref = weakref(v) if v != null else null
var _host_ref: WeakRef

var travels := 0
var visited: Array = [HOME]


func _init(p_db: ContentDB, p_host = null) -> void:
	db = p_db
	host = p_host


func planet_name(planet_id: String) -> String:
	return String(db.planet(planet_id).get("name", planet_id))


func environment(planet_id: String) -> String:
	return String(db.planet(planet_id).get("environment_id", ""))


func env_name(planet_id: String) -> String:
	var env := environment(planet_id)
	return String(db.tune("phase2b.environment_names", {}).get(env, env.replace("_", " ")))


func lumen_can_go_out(planet_id: String) -> bool:
	return db.can_breathe(host.pet_creature_id, null, planet_id)


func ember_can_go_out(planet_id: String) -> bool:
	var e: Dictionary = host.p2.ember()
	if e.is_empty():
		return true
	return db.can_breathe(String(e.creature_id), e.gear_id, planet_id)


func ember_gear() -> Variant:
	var e: Dictionary = host.p2.ember()
	return null if e.is_empty() else e.gear_id


func gear_items() -> int:
	return host.bag.count(GEAR_ID) + host.locker.count(GEAR_ID)


func spores() -> int:
	return host.bag.count(SPORE_ID) + host.locker.count(SPORE_ID)


# --- Star Map --------------------------------------------------------------------

## The single place that decides whether the ship may fly to `dest`.
## Returns {ok, blockers: [String], notes: [String]}. Notes describe what each
## companion will do there (shown on the Star Map before travelling).
func travel_check(dest: String) -> Dictionary:
	var blockers: Array = []
	if not db.has_planet(dest):
		blockers.append("Unknown destination")
	elif dest == host.planet_id:
		blockers.append("You are already on the %s" % planet_name(dest))
	if host.location != "ship":
		blockers.append("Board the ship to fly")
	if host.beacon != null:
		blockers.append("Recover your Beacon here first")
	if host.pet_status == GameState1B.STATUS_IN_POD:
		blockers.append("Lumen is in a stasis pod out here: rescue it first")
	match host.p2.ember_status():
		Phase2AState.STATUS_CRITICAL:
			blockers.append("Emberling is down: revive it first")
		Phase2AState.STATUS_IN_POD:
			blockers.append("Emberling is in a stasis pod out here: rescue it first")
	var notes: Array = []
	if db.has_planet(dest):
		notes.append_array(companion_notes(dest))
	return {"ok": blockers.is_empty(), "blockers": blockers, "notes": notes}


func companion_notes(dest: String) -> Array:
	var out: Array = []
	var env := env_name(dest)
	match host.pet_status:
		GameState1B.STATUS_WORKING:
			out.append("Lumen (WORK) stays on the ship and keeps making battery cells")
		GameState1B.STATUS_FOLLOWING:
			if lumen_can_go_out(dest):
				out.append("Lumen follows you out")
			else:
				out.append("Lumen cannot breathe %s: it will rest on the ship (it can still Work)" % env)
		GameState1B.STATUS_SHIP:
			out.append("Lumen rests on the ship")
	if host.p2.ember_alive():
		var st: String = host.p2.ember_status()
		if st == Phase2AState.STATUS_SHIP or st == Phase2AState.STATUS_FOLLOWING:
			if ember_can_go_out(dest):
				if ember_gear() != null and not db.can_breathe(String(host.p2.ember().creature_id), null, dest):
					out.append("Emberling: Spore rebreather fitted, it can go out in %s" % env)
				else:
					out.append("Emberling breathes %s" % env)
			else:
				out.append("Emberling cannot breathe %s without a Spore rebreather: it waits aboard. You can still land and explore alone" % env)
	return out


## Fly the ship. Companions that cannot breathe there rest on the ship.
## An unfinished forest trip ends (nothing in the bag is lost); the next walk
## out on the forest starts a new trip. Returns {ok, error, rested: [names]}.
func travel(dest: String) -> Dictionary:
	var chk := travel_check(dest)
	if not chk.ok:
		return {"ok": false, "error": String(chk.blockers[0]), "rested": []}
	var rested: Array = []
	if host.pet_status == GameState1B.STATUS_FOLLOWING and not lumen_can_go_out(dest):
		host.pet_status = GameState1B.STATUS_SHIP
		rested.append("Lumen")
	if host.p2.ember_following() and not ember_can_go_out(dest):
		host.p2.ember().status = Phase2AState.STATUS_SHIP
		rested.append("Emberling")
	host.planet_id = dest
	host.trip = {"active": false, "role": "", "started_ms": 0, "routes": []}
	travels += 1
	if not visited.has(dest):
		visited.append(dest)
	host.changed.emit("travel")
	return {"ok": true, "error": "", "rested": rested}


# --- Spore rebreather -----------------------------------------------------------

## Craft the rebreather at the pet pad (inputs from bag, then locker).
func craft_rebreather() -> String:
	if gear_items() > 0 or ember_gear() == GEAR_ID:
		return "You already have a Spore rebreather"
	return host.craft(RECIPE_ID)


## Fit a crafted rebreather on Emberling (on the ship). Atomic.
func fit_rebreather(on_ship: bool) -> String:
	if not host.p2.has_ember():
		return "No pet to fit: hatch an Emberling first"
	if not on_ship:
		return "Pet gear is fitted on the ship"
	var st: String = host.p2.ember_status()
	if st != Phase2AState.STATUS_SHIP and st != Phase2AState.STATUS_FOLLOWING:
		return "Emberling needs rescuing first"
	if ember_gear() == GEAR_ID:
		return "Emberling already wears the Spore rebreather"
	if gear_items() == 0:
		return "Craft a Spore rebreather first (2 spore crystals + 1 battery cell)"
	if host.bag.count(GEAR_ID) > 0:
		host.bag.remove({GEAR_ID: 1})
	else:
		host.locker.remove({GEAR_ID: 1})
	host.p2.ember().gear_id = GEAR_ID
	host.changed.emit("gear")
	return ""


# --- Objective ------------------------------------------------------------------

func objective() -> String:
	if host.planet_id == HOME:
		return ""
	if host.p2.has_ember() and host.p2.ember_alive() and ember_gear() == null:
		if gear_items() > 0:
			return "Fit the Spore rebreather on Emberling: pet pad on the ship, C"
		if spores() < 2:
			return "Spore moon: mine spore crystals (%d/2) for Emberling's rebreather" % spores()
		return "Craft a Spore rebreather at the pet pad (C): 2 spore crystals + 1 battery cell"
	if host.p2.ember_alive() and host.p2.ember_status() == Phase2AState.STATUS_SHIP:
		return "Take Emberling out (incubator: E): its rebreather filters the spore haze"
	return "Explore the %s. The Star Map in the cockpit flies you home" % planet_name(host.planet_id)


# --- SaveV3 block -----------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"travels": travels, "visited": visited.duplicate()}


## Strict validation against the already-loaded host (planet_id set).
func load_dict(d: Variant) -> PackedStringArray:
	var errs := PackedStringArray()
	if not d is Dictionary:
		return PackedStringArray(["phase2b block missing"])
	for k in d:
		if not ["travels", "visited"].has(k):
			errs.append("phase2b has unknown field %s" % k)
	var t = d.get("travels")
	if not Phase2AState._is_int(t) or int(t) < 0:
		errs.append("phase2b travels invalid")
	var v = d.get("visited")
	var seen := {}
	if not v is Array:
		errs.append("phase2b visited invalid")
	else:
		for id in v:
			if not id is String or not db.has_planet(id) or seen.has(id):
				errs.append("visited planet %s invalid" % str(id))
			else:
				seen[id] = true
		if not seen.has(HOME):
			errs.append("visited must include the home planet")
	if host != null and not seen.has(host.planet_id):
		errs.append("current planet was never visited")
	if Phase2AState._is_int(t) and int(t) == 0 and host != null and host.planet_id != HOME:
		errs.append("away from home without travelling")
	if not errs.is_empty():
		return errs
	travels = int(t)
	visited = v.duplicate()
	return errs
