class_name GameState1B
extends RefCounted
## Authoritative run state and rules (no scene nodes). Scene scripts call
## these methods and render the result; the save body is to_dict() plus the
## phase blocks added by SaveService (phase2a = state.p2, phase2b = state.p2b).
##
## Pet status uses the Kit PetInstance enum subset: ship (resting on the ship,
## no role), following, working, in_pod.

const STATUS_SHIP := "ship"
const STATUS_FOLLOWING := "following"
const STATUS_WORKING := "working"
const STATUS_IN_POD := "in_pod"
const PET_STATUSES := [STATUS_SHIP, STATUS_FOLLOWING, STATUS_WORKING, STATUS_IN_POD]
const ROLES := ["follow", "work"]
const ROUTES := ["shortcut", "detour"]

signal changed(reason: String)

var db: ContentDB
var bag: Inventory
var locker: Inventory
var station: BatteryStationModel
var habitat: HabitatStateS14

var game_time_ms := 0.0
var location := "ship"                       # ship | planet
var checkpoint_position := Vector3.ZERO
var hp := 5
var max_hp := 5
## Diagnostics only (never saved): the max HP the last loaded file claimed when it differed from its equipment, else 0.
var max_hp_normalized_from := 0
## Upper sanity bound for a saved max HP (base 5 + armour bonuses are far below this).
const MAX_HP_SANITY := 64
## Base max HP of an explorer without armour (Phase 4W-02A: the one place that number lives).
const BASE_MAX_HP := 5
## Healing queued by rules code (supplies); the scene applies it to the player node and clears it. Never saved.
var pending_heal := 0
var tools: Array = ["mining_tool", "flashlight"]
var flashlight_charge := 12.0
var flashlight_on := false

var pet_instance_id := "lumen_01"
var pet_creature_id := "glow_pet"
var pet_status := STATUS_SHIP
var pod_position = null                      # Vector3 or null
var released_pod_position = null             # Vector3 or null (visual open Pod shell after rescue)

var ore_charges: Dictionary = {}             # node_id -> charges left
var beacon = null                            # null or {id, planet_id, position: Vector3, loot: Array}
var shortcut_open := false
var trip := {"active": false, "role": "", "started_ms": 0, "routes": []}
var trips: Array = []                        # [{role, routes, violet, duration_ms}]
var deaths := 0
## Current planet (Phase 2B travel changes it). Each planet's progress stays
## in this state while the ship is elsewhere.
var planet_id := "forest_planet"
## Phase 2A state (nest, eggs, incubator, Emberling). Saved as the SaveV2
## "phase2a" block; a SaveV1 file loads with fresh 2A defaults.
var p2: Phase2AState
## Phase 2B state (Star Map travel, atmosphere, rebreather): SaveV3 "phase2b".
var p2b: Phase2BState
var camp: ForestCamp
## Phase 3 forest route (needs, gathered points): SaveV3 "forest_route".
var route: ForestRoute
## Lookout survey route (parts, station, return ramp): SaveV3 "lookout_survey".
var survey: LookoutSurvey
## Phase 4A rover (unlock, parking, cargo): SaveV3 "rover".
var rover: RoverState
## Phase 4B survey drone (unlock, found sites, pin): SaveV3 "drone".
var drone: DroneState
## Phase 4E living ecosystem (wetland pollen pods, weather clock): SaveV3 "ecosystem".
var eco: EcosystemState
## Phase 4N Living Planet clock (seed, world_ms, seasons, weather): SaveV3 "planet_4n".
var planet: PlanetState
## Phase 4F underwater exploration (oxygen, pressure, equipment, nodes, objectives): SaveV3 "underwater".
var uw: UnderwaterState
## Phase 4G planet guardians progression, cores, codex & weapon/armor upgrades: SaveV3 "guardians".
var guardians: GuardianState
## Phase 4H outpost building, production & ship cargo expansion: SaveV3 "outpost".
var outpost: OutpostState
## Phase 4I seeded frontier world generation & delta persistence: SaveV3 "frontier".
var frontier: FrontierState
## Underground cavern layer state & vein persistence: SaveV3 "cave".
var cave: CaveState
## Phase 4J unified harvesting, tool progression, creature loot & resource codex: SaveV3 "resources_4j".
var res4j: HarvestState
## Phase 4K 5-layer underground world, destructible walls, ruins, Aethron & survival: SaveV3 "underground_4k".
var ug: UndergroundState
## Phase 4L creature collection, taming, eggs, evolution, breeding, companion
## gear and needs: SaveV3 "companions_4l".
var comp: CompanionState
## Phase 4L-II habitats, creature labor, saddles: SaveV3 "companions_4l2".
var compx: CompanionAdvanced
var _comp_ms_acc := 0.0
## Phase 4M industrial automation (machines, logistics, power, drones, lifts,
## research, creature factory labor): SaveV3 "industry_4m".
var ind: IndustryState
## Phase 4O civilization: factions/reputation/settlements ("civilization_4o"), Star Credits
## and shops ("economy_4o"), quests ("quests_4o"). Rules in civilization_state.gd,
## economy_state.gd, quest_state.gd; data civilization_4o.json.
var civ: CivilizationState
var market: EconomyState
var quests: QuestState
## Phase 4O dungeons ("dungeons_4o", dungeon_state.gd) and base defense / raids / patrols
## ("defense_4o", defense_state.gd; defense buildings are outpost modules).
var dungeons: DungeonState
var defense: DefenseState
## Phase 4P advanced multi-level construction ("construction_4p", construction_state.gd).
var construction: ConstructionState
## Phase 4P factory blueprints & ghost build plans ("blueprints_4p", blueprint_state.gd).
var blueprints: BlueprintState
## Phase 4P vehicle engineering ("vehicles_4p", vehicle_engineering.gd).
var vehicles: VehicleEngineering
## Phase 4P modular spaceship construction & departure readiness ("ship_4p", spaceship_state.gd).
var ship: SpaceshipState
## Phase 4Q new player experience, contextual tips, 7-chapter story & planet completion ("experience_4q").
var exp4q: ExperienceState
## Phase 4R core survival sandbox: Guardian attunement, rematch, 12 materials, 6 modules, 15 recipes & Energy Capsule ("guardians_4r").
var guardian4r: GuardianProgression4R
## Phase 4S player freedom & sandbox depth: 7 weapon families, 3 loadouts, 6-slot quickbar,
## companion abilities & cargo, functional base utilities, supplies, batch/nearby crafting ("sandbox_4s").
var s4s: SandboxState4S
## Phase 4T world exploration: Frontier features, discoveries, shortcuts, waypoints ("exploration_4t").
var exp4t: ExplorationState4T
## Phase 4U Exploration Beacon fast travel ("beacons_4u", optional strict SaveV3 block).
var beacons4u: BeaconState4U
## Sprint 3 living survival loop: Farm Plot crops ("farming_s3") and water / meals / Dew & Rain Collectors ("survival_s3");
## both optional strict SaveV3 blocks (farming_state.gd, survival_s3.gd; data survival_s3.json).
var farm: FarmingState
var surv3: SurvivalS3
## Sprint 5: chopped / mined 3D world props, stumps and regrowth timers ("destructible_s5", optional strict SaveV3 block).
var dest5: DestructibleWorldS5
## Sprint 6: dug pits, opened mine shafts and the shaft the explorer went down ("dig_s6", optional strict SaveV3 block).
var dig6: DigWorldS6
## Sprint 8: canopy harvest timers, breached monoliths, baits, L-1 tremor cooldowns ("symbiosis_s8", optional strict SaveV3 block).
var symb8: SymbiosisS8
## Sprint 9: bioluminescent weather (clear / spore_rain / starfall; "weather_s9", optional strict SaveV3 block).
var weather9: WeatherS9
## Sprint 10: Field Journal scans + Planet Loop sectors / milestones ("journal_s10", optional strict SaveV3 block).
var journal10: JournalS10
var _civ_ms_acc := 0.0
var _quest_poll_ms := 0


func _init(p_db: ContentDB = null) -> void:
	db = p_db if p_db != null else ContentDB.load_default()
	reset_new_game()


## Phase 4M: structures moved off protected areas by the last load (shown as a toast).
var relocated_on_load: Array = []
## Nest keep-out radius: the nest ring (0.55 m) plus room for the explorer's feet; E reaches 1.8 m,
## so the egg stays reachable from the open sides. (The 4H yard layout keeps 1.07 m from the Crystal nest.)
const NEST_KEEPOUT_M := 1.0


## Protected placement circles for a layer: every creature nest (eggs are taken with E there).
func protected_areas(layer_id: String) -> Array:
	var out: Array = []
	if layer_id == "surface" and exp4t != null:
		out.append_array(exp4t.protected_circles())
	if layer_id == "surface" and habitat != null and habitat.enabled:
		var center := HomeControllerS11.CENTER
		out.append({"x": center.x, "z": center.z, "r": 2.1, "id": "habitat_dome",
			"reason": "Leave the Habitat airlock clear"})
		for uid: String in HabitatStateS14.FIXED_PLOTS:
			var plot: Array = HabitatStateS14.FIXED_PLOTS[uid]
			out.append({"x": float(plot[0]), "z": float(plot[2]), "r": 0.7, "id": uid,
				"reason": "Leave the hydroponic planters clear"})
	if comp == null or comp.reg == null:
		return out
	for n in comp.reg.nests():
		if String(n.get("layer_id", "")) != layer_id:
			continue
		var p = CompanionState.nest_world_position(n, ug.world_seed if ug != null else FrontierState.DEFAULT_SEED)
		if p is Vector3:
			out.append({"x": (p as Vector3).x, "z": (p as Vector3).z, "r": NEST_KEEPOUT_M, "id": String(n.nest_id),
				"reason": "Keep clear of the %s nest (eggs are collected here)" % String(n.kind).capitalize()})
	return out


## Phase 4M: connect the industrial rules to the outpost, underground and companions.
func _wire_industry() -> void:
	ind.outpost = outpost
	ind.ug = ug
	ind.labor.comp = comp
	ind.labor.compx = compx
	outpost.placement_hook = ind.placement_block
	outpost.dismantle_hook = ind.on_dismantle
	outpost.dismantle_block_hook = ind.dismantle_block
	_wire_planet()


## Phase 4N: the planet clock drives the wetland weather view, rain on beds and factory noise.
func _wire_planet() -> void:
	if planet == null:
		return
	planet.eco = eco
	planet.outpost = outpost
	planet.ind = ind
	if ind != null:
		ind.bind_planet(planet)
	planet._apply_views()


func reset_new_game() -> void:
	p2 = Phase2AState.new(db, self)
	camp = ForestCamp.new()
	route = ForestRoute.new(db)
	survey = LookoutSurvey.new(db)
	rover = RoverState.new(db)
	drone = DroneState.new(db)
	eco = EcosystemState.new(db)
	planet = PlanetState.new(db)
	uw = UnderwaterState.new(db)
	guardians = GuardianState.new(db)
	outpost = OutpostState.new(db)
	frontier = FrontierState.new(db)
	cave = CaveState.new(db)
	res4j = HarvestState.new(db)
	ug = UndergroundState.new(db)
	comp = CompanionState.new(db)
	compx = CompanionAdvanced.new(comp, outpost, db)
	ind = IndustryState.new(outpost, db)
	civ = CivilizationState.new()
	market = EconomyState.new()
	quests = QuestState.new()
	quests.gs = self
	dungeons = DungeonState.new(civ.cdb)
	defense = DefenseState.new(outpost, civ.cdb)
	construction = ConstructionState.new(outpost)
	outpost.bind_construction(construction)
	defense.bind_construction(construction)
	blueprints = BlueprintState.new(outpost, ind)
	vehicles = VehicleEngineering.new(rover, drone, outpost, ind)
	ship = SpaceshipState.new(ind, guardians, ug)
	exp4q = ExperienceState.new(self)
	guardian4r = GuardianProgression4R.new(self)
	ship.bind_guardian4r(guardian4r)
	ind.bind_guardian4r(guardian4r)
	comp.bind_guardian4r(guardian4r)
	s4s = SandboxState4S.new(self)
	exp4t = ExplorationState4T.new(self)
	beacons4u = BeaconState4U.new(self)
	habitat = HabitatStateS14.new()
	farm = FarmingState.new(self)
	surv3 = SurvivalS3.new(self)
	dest5 = DestructibleWorldS5.new()
	dig6 = DigWorldS6.new()
	symb8 = SymbiosisS8.new()
	weather9 = WeatherS9.new()
	journal10 = JournalS10.new()
	outpost.frontier = frontier
	outpost.ug = ug
	outpost.protect_provider = protected_areas
	_wire_industry()
	p2b = Phase2BState.new(db, self)
	bag = Inventory.new(db, int(db.tune("bag_slots", 3)))
	locker = Inventory.new(db, 0)
	station = BatteryStationModel.new().configure(db.tune("station", {}))
	game_time_ms = 0.0
	location = "ship"
	checkpoint_position = Vector3.ZERO
	hp = max_hp
	tools = db.tune("starting_tools", ["mining_tool", "flashlight"]).duplicate()
	flashlight_charge = float(db.tune("flashlight.start_s", 12.0))
	flashlight_on = false
	pet_instance_id = String(db.tune("pet.instance_id", "lumen_01"))
	pet_creature_id = String(db.tune("pet.creature_id", "glow_pet"))
	pet_status = STATUS_SHIP
	pod_position = null
	released_pod_position = null
	ore_charges.clear()
	for nid: String in db.ore_node_ids():
		ore_charges[nid] = int(db.ore_node(nid).get("charges", 1))
	beacon = null
	shortcut_open = false
	trip = {"active": false, "role": "", "started_ms": 0, "routes": []}
	trips = []
	deaths = 0
	planet_id = "forest_planet"


# --- Time ----------------------------------------------------------------

## Advance gameplay time. Returns events: {"produced": int, "flashlight_empty": bool}.
func tick(delta: float, freeze_suit := false) -> Dictionary:
	game_time_ms += delta * 1000.0
	var produced := station.tick(delta) if pet_status == STATUS_WORKING else 0
	var emptied := false
	var auto_cell := false
	if flashlight_on and not (habitat.enabled and freeze_suit):
		flashlight_charge = maxf(0.0, flashlight_charge - delta * lamp_drain_per_s())
		if flashlight_charge <= 0.0:
			# A carried cell swaps in by itself so the light never blinks out mid-route.
			if use_battery():
				auto_cell = true
			else:
				flashlight_on = false
				emptied = true
	if produced > 0:
		changed.emit("produced")
	var diff_mult: float = p2.survival_drain_mult() if p2 != null else 1.0
	# Sprint 3: water sickness makes hunger and thirst drain faster for a short while
	route.tick(delta * diff_mult * (surv3.drain_mult() if surv3 != null else 1.0))
	eco.tick(delta, planet_id == Phase2BState.HOME)
	if exp4q != null:
		exp4q.tick(delta)
	var dt_ms_4r := int(roundf(maxf(0.0, delta) * 1000.0))
	if guardian4r != null:
		guardian4r.tick_ms(dt_ms_4r)
	if s4s != null:
		s4s.tick_ms(dt_ms_4r)
	# Sprint 9: the S9 weather runs on the home planet only; spore rain makes crops grow 1.5x (clear stays exactly 1.0x).
	if weather9 != null and planet_id == Phase2BState.HOME:
		weather9.tick(dt_ms_4r, planet.world_seed if planet != null else 0)
	if habitat.enabled and planet_id == Phase2BState.HOME and not freeze_suit:
		habitat.tick_grid(delta, ind.light_level("surface"))
	if farm != null and surv3 != null:
		var wet := planet_id == Phase2BState.HOME and planet != null and planet.is_raining()
		if planet_id == Phase2BState.HOME and not (habitat.enabled and freeze_suit):
			var farm_ms := habitat.crop_step_ms(delta) if habitat.enabled else dt_ms_4r
			farm.tick_ms(farm_ms, wet, weather9.crop_growth_pm() if weather9 != null else 1000)
		surv3.tick_ms(dt_ms_4r, wet)
	if dest5 != null and planet_id == Phase2BState.HOME:
		dest5.tick_ms(dt_ms_4r)
	if symb8 != null and planet_id == Phase2BState.HOME:
		symb8.tick_ms(dt_ms_4r)
	if journal10 != null:
		journal10.tick_ms(dt_ms_4r)
	planet.tick(delta, planet_id == Phase2BState.HOME)
	outpost.tick(delta, planet_id == Phase2BState.HOME)
	ind.tick(delta, planet_id == Phase2BState.HOME)
	frontier.tick(delta, planet_id == Phase2BState.HOME)
	res4j.tick(delta, planet_id == Phase2BState.HOME)
	var o2_mul := guardian4r.oxygen_drain_mult() if guardian4r != null else 1.0
	var p_imm := guardian4r.pressure_immune() if guardian4r != null else false
	var uwev := uw.tick(delta, planet_id == Phase2BState.HOME, false, o2_mul, p_imm or (habitat.enabled and tools.has("pressure_seal")), not habitat.enabled,
		not (habitat.enabled and freeze_suit), freeze_suit)
	var p2ev := p2.tick(delta)
	# Phase 4L: whole milliseconds into the companion rules.
	_comp_ms_acc += delta * 1000.0
	var comp_ms := int(floor(_comp_ms_acc))
	_comp_ms_acc -= float(comp_ms)
	compx.apply_module_effects()
	var compev := comp.tick_ms(comp_ms, {"region": companion_region(), "hardcore": p2.difficulty == "hardcore"})
	if not (compev.work as Array).is_empty():
		comp.deliver_work(compev.work, locker)
	compev["jobs"] = compx.tick_ms(comp_ms)
	if ship != null and planet_id == Phase2BState.HOME:
		ship.tick_ms(comp_ms)
	_tick_civ(delta)
	return {"produced": produced, "flashlight_empty": emptied, "auto_cell": auto_cell, "comp": compev,
		"hatch_ready": p2ev.hatch_ready, "critical_expired": p2ev.critical_expired,
		"oxygen_dmg": uwev.oxygen_dmg, "pressure_dmg": uwev.pressure_dmg}


## Phase 4O: the explorer stands inside a dungeon zone (surface systems treat it like underground).
func in_dungeon() -> bool:
	return dungeons != null and dungeons.inside != ""


## Phase 4O: whole milliseconds into shops, quest cooldowns and settlement alerts;
## quest predicates are polled twice a second (old saves get credit on the first poll).
func _tick_civ(delta: float) -> void:
	_civ_ms_acc += delta * 1000.0
	var ms := int(floor(_civ_ms_acc))
	_civ_ms_acc -= float(ms)
	if ms <= 0:
		return
	if planet_id == Phase2BState.HOME:
		market.tick_ms(ms)
		defense.sync_structures()
		defense.tick_ms(ms, self)
	quests.tick_ms(ms)
	civ.tick_ms(ms)
	_quest_poll_ms -= ms
	if _quest_poll_ms <= 0:
		_quest_poll_ms = 500
		quests.poll()


## Phase 4L environment region the explorer is in (companion gear rules).
func companion_region() -> String:
	if planet_id != Phase2BState.HOME:
		return "spore_moon"
	if ug != null and ug.is_underground():
		return ug.current_layer
	return "surface"


## True while Lumen or Emberling follows (one follower at a time).
func legacy_following() -> bool:
	return pet_status == STATUS_FOLLOWING or p2.ember_following()


# --- Pet roles -----------------------------------------------------------

## Assign Follow or Work. Only allowed on the ship, and not while the pet is
## stuck in a Pod. Returns "" on success or a short reason.
func assign_role(role: String, player_on_ship: bool) -> String:
	if not ROLES.has(role):
		return "unknown role"
	if not player_on_ship:
		return "Roles can only be set on the ship"
	if pet_status == STATUS_IN_POD:
		return "Lumen is in a stasis pod in the field"
	if role == "follow" and not db.can_breathe(pet_creature_id, null, planet_id):
		return "Lumen cannot breathe %s here. It can still Work on the ship" % p2b.env_name(planet_id)
	if role == "follow" and p2.ember_following():
		return "Emberling is following. Only one companion goes out: send Emberling to rest first"
	if role == "follow" and comp != null and comp.active_uid != "":
		return "%s is your companion now. Only one companion goes out: recall it first ([H])" % String(comp.active().get("nickname", "A creature"))
	if role == "work":
		pet_status = STATUS_WORKING
		station.start()
		# The shortcut needs Lumen's light; it re-seals for a Work trip.
		shortcut_open = false
	else:
		pet_status = STATUS_FOLLOWING
		station.pause()
	changed.emit("role")
	return ""


func pet_role() -> String:
	match pet_status:
		STATUS_FOLLOWING:
			return "follow"
		STATUS_WORKING:
			return "work"
	return "none"


# --- Trips ---------------------------------------------------------------

func set_location(new_location: String) -> void:
	if new_location == location:
		return
	location = new_location
	if new_location == "ship" and p2.ember_status() == Phase2AState.STATUS_CRITICAL:
		# Walking back aboard without the downed Emberling leaves it behind.
		p2.resolve_critical_lost("left_area")
	# Trips (and the nest regrowing) belong to the forest landing.
	if new_location == "planet" and not trip.active and planet_id == Phase2BState.HOME:
		trip = {"active": true, "role": pet_role(), "started_ms": int(game_time_ms), "routes": []}
		p2.on_trip_start()
		changed.emit("trip_start")


func note_route(route: String) -> void:
	if trip.active and ROUTES.has(route) and not trip.routes.has(route):
		trip.routes.append(route)


## Moves ores from bag to locker. A trip completes when violet ore is
## deposited. Returns {"moved": {item: n}, "trip_completed": bool}.
func deposit() -> Dictionary:
	return deposit_from(bag)


## Same as deposit() from any source (Phase 4A: the rover cargo at the bay).
func deposit_from(source: Inventory) -> Dictionary:
	var moved := {}
	var deposit_ids := [
		"ore_violet", "ore_cyan",
		"alien_wood", "basalt_core", "bio_filament", "lumina_sap",
		"cavern_prism", "shed_shell", "chitin_plate", "spore_dust",
		"luminous_tissue", "crystal_fragment", "abyssal_resin",
		"refined_alloy", "treated_timber", "fiber_weave",
		"cave_crystal_dust", "mycelium_cluster", "root_fiber", "deep_cavern_prism",
		"dense_mineral_core", "thermal_crystal", "obsidian_alloy", "void_alloy",
		"relic_core", "ancient_circuit", "alien_memory_crystal", "proto_tech_fragment",
		"ancient_technology_core",
	]
	for item_id in deposit_ids:
		var n := source.count(item_id)
		if n == 0:
			continue
		var fit := mini(n, locker.space_for(item_id))
		if fit > 0 and source.remove({item_id: fit}):
			locker.add(item_id, fit)
			moved[item_id] = fit
	var completed := false
	if moved.get("ore_violet", 0) > 0 and trip.active:
		trips.append({
			"role": trip.role,
			"routes": trip.routes.duplicate(),
			"violet": int(moved["ore_violet"]),
			"duration_ms": int(game_time_ms) - int(trip.started_ms),
		})
		trip = {"active": false, "role": "", "started_ms": 0, "routes": []}
		completed = true
	if not moved.is_empty():
		changed.emit("deposit")
	return {"moved": moved, "trip_completed": completed}


func roles_tried() -> Array:
	var out := []
	for t in trips:
		if ROLES.has(t.role) and not out.has(t.role):
			out.append(t.role)
	return out


func demo_complete() -> bool:
	return roles_tried().size() >= 2


func objective() -> String:
	if p2.ember_status() == Phase2AState.STATUS_CRITICAL:
		return p2.objective()
	if pet_status == STATUS_IN_POD:
		return "Recover Lumen from the stasis pod"
	if beacon != null:
		if planet_id != Phase2BState.HOME:
			return "Recover your Beacon before flying on"
		return "Recover your Beacon, then bring violet ore home"
	if planet_id != Phase2BState.HOME:
		return p2b.objective()
	var p2_goal := p2.objective()
	# Phase 2B: once Emberling has used Ember burn, point at the Star Map.
	if p2b.travels == 0 and p2.ember_alive() and not p2.cleared_thorns.is_empty() \
			and (p2_goal == "" or p2_goal.begins_with("Ember burn")):
		return "Fly to the Spore moon: Star Map in the cockpit (E)"
	if p2_goal != "":
		return p2_goal
	if demo_complete():
		if not p2.has_ember():
			return "Demo complete: both roles tried (%d trips). Next: beat the Brood Mother at the west nest for an egg" % trips.size()
		if p2b.travels == 0:
			return "Demo complete: both roles tried (%d trips). Next: the Star Map in the cockpit" % trips.size()
		return "Demo complete: both roles tried (%d trips)" % trips.size()
	if trip.active:
		if bag.count("ore_violet") > 0:
			return "Bring the violet ore to the cargo locker"
		return "Find violet ore in the north clearing"
	if trips.is_empty():
		if pet_status == STATUS_SHIP:
			return "Set Lumen at the pet pad: Follow or Work"
		return "Head north for violet ore (Lumen: %s)" % pet_role().capitalize()
	var tried: String = trips[-1].role
	var other := "work" if tried == "follow" else "follow"
	# 4X-fix P2: the "try the other role" step is answered by selecting it (it is the trip that then counts). While that role is
	# already set, point at the trip instead of repeating the pad instruction (it stayed on screen after the selection and a reload).
	if ROLES.has(pet_role()) and not roles_tried().has(pet_role()):
		return "Head north for violet ore (Lumen: %s)" % pet_role().capitalize()
	return "Trip %d done with %s. Now try %s at the pet pad" % [trips.size(), tried.capitalize(), other.capitalize()]


# --- Station, craft, battery ---------------------------------------------

## Take produced batteries into the bag. Returns how many were taken.
func collect_station() -> int:
	var room := bag.space_for("battery")
	var n := station.collect(mini(room, station.stored))
	if n > 0:
		bag.add("battery", n)
		changed.emit("collect")
	return n


## Craft at the station from ore in the bag first, then the locker. Atomic:
## either every input and energy cost is consumed and the output placed, or nothing changes.
func craft(recipe_id: String, station_id := "") -> String:
	var r := db.recipe(recipe_id)
	if r.is_empty():
		return "unknown recipe"
	var at_habitat: bool = r.station_id == HabitatControllerS14.FABRICATOR
	if at_habitat and (not habitat.enabled or station_id != r.station_id or not habitat.life_support() or habitat.energy_kj < 1.0):
		return "Requires a powered Habitat Fabricator"
	var need := {}
	for st in r.inputs:
		var c := int(st.count)
		if c <= 0:
			return "invalid recipe"
		need[String(st.item_id)] = int(need.get(String(st.item_id), 0)) + c
	for item_id: String in need:
		if bag.count(item_id) + locker.count(item_id) < need[item_id]:
			return "Need %d %s" % [need[item_id], db.item(item_id).get("name", item_id)]
	var out_id := String(r.output.item_id)
	var out_n := int(r.output.count)
	if out_id.is_empty() or out_n <= 0:
		return "invalid recipe"
	# Plan removal so we can validate all preconditions and output capacity before mutating anything.
	var from_bag := {}
	var from_locker := {}
	for item_id: String in need:
		var b := mini(bag.count(item_id), need[item_id])
		from_bag[item_id] = b
		from_locker[item_id] = need[item_id] - b
	var is_protection := HabitatStateS14.PROTECTION.has(out_id)
	var is_uw_gear := not is_protection and UnderwaterState.GEAR_IDS.has(out_id)
	var is_upgrade := not is_protection and not is_uw_gear and ["craft_weapon_t2", "craft_weapon_t3", "craft_armor_t1", "craft_armor_t2"].has(recipe_id)
	var is_cargo := not is_protection and not is_uw_gear and not is_upgrade and recipe_id == "craft_cargo_expansion"
	var is_ug_gear := not is_protection and not is_uw_gear and not is_upgrade and not is_cargo and UndergroundState.GEAR_IDS.has(out_id) and out_id != "emergency_oxygen_canister"
	var is_tool := not is_protection and not is_uw_gear and not is_upgrade and not is_cargo and not is_ug_gear and db.registry != null and db.registry.tool_tiers.has(out_id)
	var is_item_output := not (is_protection or is_uw_gear or is_upgrade or is_cargo or is_ug_gear or is_tool)
	if is_protection and tools.has(out_id):
		return "Already installed"
	if is_uw_gear and uw.has_gear(out_id):
		return "%s already equipped" % db.item(out_id).get("name", out_id)
	if is_upgrade:
		var uerr := guardians.can_apply_upgrade(recipe_id)
		if uerr != "":
			return uerr
	if is_cargo and outpost.cargo_level >= 1:
		return "Ship Cargo Expansion already installed"
	if is_ug_gear and ug.has_gear(out_id):
		return "%s already equipped" % db.item(out_id).get("name", out_id)
	if is_tool and res4j.has_tool(out_id):
		return "%s already owned" % db.item(out_id).get("name", out_id)
	var to_bag := 0
	var to_locker := 0
	if is_item_output:
		var trial_bag := Inventory.new(db, bag.slots)
		trial_bag.load_array(bag.to_array())
		var trial_locker := Inventory.new(db, locker.slots)
		trial_locker.load_array(locker.to_array())
		if not trial_bag.remove(from_bag) or not trial_locker.remove(from_locker):
			return "craft failed"
		to_bag = mini(out_n, trial_bag.space_for(out_id))
		to_locker = out_n - to_bag
		if trial_locker.space_for(out_id) < to_locker:
			return "Insufficient storage space"
	# Snapshot pre-transaction state for true atomic rollback on any commit failure.
	var bag_before := bag.to_array()
	var locker_before := locker.to_array()
	var energy_before := habitat.energy_kj
	if not bag.remove(from_bag):
		return "craft failed"
	if not locker.remove(from_locker):
		bag.load_array(bag_before)
		return "craft failed"
	if at_habitat and not habitat.draw_energy(1.0):
		bag.load_array(bag_before)
		locker.load_array(locker_before)
		habitat.energy_kj = energy_before
		return "Requires a powered Habitat Fabricator"
	if is_protection:
		tools.append(out_id)
	elif is_uw_gear:
		uw.equip_gear(out_id, not habitat.enabled)
	elif is_upgrade:
		var apply_err := guardians.apply_upgrade(recipe_id)
		if apply_err != "":
			bag.load_array(bag_before)
			locker.load_array(locker_before)
			habitat.energy_kj = energy_before
			return apply_err
		sync_max_hp()
		hp = mini(max_hp, hp + 2)
	elif is_cargo:
		outpost.apply_cargo_expansion(bag)
	elif is_ug_gear:
		ug.grant_gear(out_id)
		res4j.discover_resource(out_id)
	elif is_tool:
		res4j.grant_tool(out_id)
		if not tools.has(out_id):
			tools.append(out_id)
	else:
		var left_bag := bag.add(out_id, to_bag)
		var left_locker := locker.add(out_id, to_locker + left_bag)
		if left_locker != 0:
			bag.load_array(bag_before)
			locker.load_array(locker_before)
			habitat.energy_kj = energy_before
			return "Insufficient storage space"
		res4j.discover_resource(out_id)
	changed.emit("craft")
	return ""


func use_oxygen_capsule(id: String) -> Dictionary:
	if id not in ["oxygen_capsule", "emergency_oxygen_canister"] or bag.count(id) == 0:
		return {"ok": false, "reason": "No oxygen capsule in your bag"}
	if uw.oxygen >= uw.max_oxygen() - 0.01:
		return {"ok": false, "reason": "Suit oxygen tank already full"}
	bag.remove({id: 1})
	uw.oxygen = minf(uw.max_oxygen(), uw.oxygen + 60.0)
	return {"ok": true, "message": "Oxygen capsule used · %d%% O2" % int(roundf(uw.oxygen * 100.0 / uw.max_oxygen()))}



## Phase 4W-04: charge units drained per second of light now. Base rate (tuning) x Enhanced Explorer Lamp (x0.5, 4K gear)
## x Flux Efficiency Module (the 4R module's `energy_save`, advertised "-25% flashlight & O2 drain"; floor x0.25).
## Capacity, cell charge and recipes are unchanged: only how fast the charge is spent.
func lamp_drain_per_s() -> float:
	var m := 0.5 if (ug != null and ug.has_gear("enhanced_explorer_lamp")) else 1.0
	if guardian4r != null:
		m *= guardian4r.lamp_drain_mult()
	return float(db.tune("flashlight.drain_per_s", 1.0)) * m


## Real seconds of light left at the current drain (what "LOW" and the HUD count show).
func lamp_seconds_left() -> float:
	var d := lamp_drain_per_s()
	return flashlight_charge / d if d > 0.0 else INF


## Phase 4W-04: hunger and thirst run from the first frame of active play (the scene calls this each simulated frame, never
## while loading or paused). Before this the needs only started after the first resource gather. Idempotent.
func begin_survival() -> void:
	if route != null and not route.started:
		route.started = true


func flashlight_capacity() -> float:
	return float(db.tune("flashlight.capacity_s", 40.0))


## Insert a battery cell into the flashlight. Returns true if one was used.
func use_battery() -> bool:
	if bag.count("battery") == 0 or flashlight_charge >= flashlight_capacity() - 0.5:
		return false
	bag.remove({"battery": 1})
	flashlight_charge = minf(flashlight_capacity(), flashlight_charge + float(db.tune("flashlight.battery_charge_s", 25.0)))
	changed.emit("battery")
	return true


## Turn the flashlight on/off. Turning on with no charge auto-inserts a cell
## when one is carried. Returns the resulting on/off state.
func set_flashlight(on: bool) -> bool:
	if on and flashlight_charge <= 0.0 and not use_battery():
		flashlight_on = false
		return false
	flashlight_on = on
	return flashlight_on


# --- Mining --------------------------------------------------------------

## Called at the strike frame of a mining swing. Returns "" when one ore was
## granted, otherwise the reason nothing happened (no charges, bag full).
func mine_hit(node_id: String) -> String:
	if not ore_charges.has(node_id):
		return "unknown ore node"
	if int(ore_charges[node_id]) <= 0:
		return "Depleted"
	var item_id := String(db.ore_node(node_id).item_id)
	if bag.space_for(item_id) < 1:
		return "Bag full"
	ore_charges[node_id] = int(ore_charges[node_id]) - 1
	bag.add(item_id, 1)
	res4j.discover_resource(item_id)
	changed.emit("mine")
	return ""


# --- Standard death & recovery ---------------------------------------------

## Standard death in the field. `drop_position` must already be a safe,
## reachable floor point on the level where the player died.
func claim_ship_part(gid: String) -> bool:
	if not habitat.enabled or not ExpeditionS15.ENCOUNTERS.has(gid) or not guardians.is_defeated(gid):
		return false
	var part: String = ExpeditionS15.ENCOUNTERS[gid].part
	if part in habitat.claimed_parts or part in habitat.installed or locker.count(part) != 0:
		return false
	if locker.add(part, 1) != 0:
		return false
	habitat.claimed_parts.append(part)
	changed.emit("ship_part_claimed")
	return true


func install_ship_part(part: String) -> bool:
	if not habitat.enabled or part not in HabitatStateS14.PARTS or part not in habitat.claimed_parts:
		return false
	if part in habitat.installed or not locker.remove({part: 1}):
		return false
	habitat.installed.append(part)
	changed.emit("ship_part_installed")
	return true


func valid_ship_parts() -> bool:
	for gid in ExpeditionS15.ENCOUNTERS:
		var part: String = ExpeditionS15.ENCOUNTERS[gid].part
		var claimed := part in habitat.claimed_parts
		var installed_part := part in habitat.installed
		if installed_part and not claimed:
			return false
		var expected := int(claimed and not installed_part)
		if locker.count(part) != expected or bag.count(part) != 0:
			return false
		if (claimed or installed_part) and (not habitat.enabled or not guardians.is_defeated(gid)):
			return false
		if beacon != null:
			for stack in beacon.loot:
				if stack.item_id == part:
					return false
	if habitat.expedition_complete:
		if not habitat.enabled or habitat.installed.size() != HabitatStateS14.PARTS.size():
			return false
		for gid in ExpeditionS15.ENCOUNTERS:
			if not guardians.is_defeated(gid):
				return false
	return true


## Returns {"beacon": "created"|"kept"|"none", "kept_items": Array, "pod": bool,
## "ember": ""|"pod"|"recovered"|"dead"} (Phase 2A Emberling outcome).
func die(drop_position: Vector3, pet_position: Vector3, clone_bay: Vector3, ember_position := Vector3.ZERO) -> Dictionary:
	deaths += 1
	if cave != null and cave.in_cave:
		var surf_ret := cave.exit()
		drop_position = surf_ret
		pet_position = surf_ret
	if ug != null and ug.is_underground():
		ug.exit_to_surface()
		drop_position = CaveState.SURFACE_RETURN
		pet_position = CaveState.SURFACE_RETURN
	var result := {"beacon": "none", "kept_items": [], "pod": false, "ember": ""}
	result.ember = p2.on_player_died(ember_position if ember_position != Vector3.ZERO else pet_position)
	if not bag.is_empty():
		if beacon == null:
			beacon = {
				"id": "beacon_%d" % deaths,
				"planet_id": planet_id,
				"position": drop_position,
				"loot": bag.take_all(),
			}
			result.beacon = "created"
		else:
			# One Beacon only: the old one stays, this run's loot stays on you.
			result.beacon = "kept"
			result.kept_items = bag.to_array()
	if pet_status == STATUS_FOLLOWING:
		pet_status = STATUS_IN_POD
		pod_position = pet_position
		released_pod_position = null
		result.pod = true
	sync_max_hp()
	hp = max_hp
	location = "ship"
	checkpoint_position = clone_bay
	flashlight_on = false
	if habitat.enabled:
		uw.surface()
		uw.oxygen = maxf(uw.oxygen, HabitatStateS14.EMERGENCY_O2)
	changed.emit("death")
	return result


## Move Beacon loot into the bag as far as it fits; the rest stays in the
## Beacon. Returns {"moved": Array, "remaining": int, "cleared": bool}.
func recover_beacon() -> Dictionary:
	var out := {"moved": [], "remaining": 0, "cleared": false}
	if beacon == null:
		return out
	var left: Array = []
	for s in beacon.loot:
		var not_fit := bag.add(String(s.item_id), int(s.count))
		var moved := int(s.count) - not_fit
		if moved > 0:
			out.moved.append({"item_id": String(s.item_id), "count": moved})
		if not_fit > 0:
			left.append({"item_id": String(s.item_id), "count": not_fit})
	if left.is_empty():
		beacon = null
		out.cleared = true
	else:
		beacon.loot = left
		for s in left:
			out.remaining += int(s.count)
	if not out.moved.is_empty() or out.cleared:
		changed.emit("beacon")
	return out


func release_pod() -> bool:
	if pet_status != STATUS_IN_POD:
		return false
	pet_status = STATUS_FOLLOWING
	released_pod_position = pod_position
	pod_position = null
	changed.emit("pod")
	return true


# --- Serialization (SaveV1 body) ------------------------------------------

static func vec_to_array(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


static func array_to_vec(a) -> Variant:
	if typeof(a) != TYPE_ARRAY or a.size() != 3:
		return null
	for n in a:
		if typeof(n) != TYPE_FLOAT and typeof(n) != TYPE_INT:
			return null
	var point := Vector3(a[0], a[1], a[2])
	return point if point.is_finite() else null


## Phase 4W-02A: the one authoritative Max HP calculation. Base 5 + the 4G armour tier bonus (2 per tier) + the bonus of the
## Guardian armour that is legally equipped (4R: crafted and an armour recipe). Pure function of equipment; nothing else
## (a saved number, a stale player value) feeds it, so effects can never stack on reload.
func effective_max_hp() -> int:
	return BASE_MAX_HP + guardians.bonus_max_hp() + (guardian4r.bonus_max_hp() if guardian4r != null else 0)


## Brings `max_hp` to the equipment value. Lowering clamps `hp` to the new maximum; raising never touches `hp` (no free
## healing, and a downed explorer at 0 stays at 0). Returns true when the maximum changed.
func sync_max_hp() -> bool:
	var m := effective_max_hp()
	if m == max_hp:
		return false
	max_hp = m
	hp = mini(hp, max_hp)
	return true


func to_dict() -> Dictionary:
	sync_max_hp()   # a save made in the frame of an equipment change never writes the stale maximum
	var b = null
	if beacon != null:
		b = {"id": beacon.id, "planet_id": beacon.planet_id,
			"position": vec_to_array(beacon.position), "loot": beacon.loot.duplicate(true)}
	return {
		"planet_id": planet_id,
		"game_time_ms": int(game_time_ms),
		"location": location,
		"checkpoint_position": vec_to_array(checkpoint_position),
		"player": {"hp": hp, "max_hp": max_hp, "tools": tools.duplicate(),
			"flashlight_charge_s": snappedf(flashlight_charge, 0.01), "flashlight_on": flashlight_on},
		"bag": bag.to_array(),
		"locker": locker.to_array(),
		"station": station.to_dict(),
		"pet": {"instance_id": pet_instance_id, "creature_id": pet_creature_id, "status": pet_status,
			"pod_position": vec_to_array(pod_position) if pod_position != null else null,
			"released_pod_position": vec_to_array(released_pod_position) if released_pod_position != null else null},
		"ore_nodes": ore_charges.duplicate(),
		"beacon": b,
		"shortcut_open": shortcut_open,
		"trip": trip.duplicate(true),
		"trips": trips.duplicate(true),
		"deaths": deaths,
	}


# Check the serialized types before any GDScript conversions. JSON numbers
# decode as floats, including integers from older SaveV1 writers.
static func _matches(value: Variant, example: Variant) -> bool:
	match typeof(example):
		TYPE_INT:
			return (value is int or value is float) and is_finite(value) and float(int(value)) == value
		TYPE_FLOAT:
			return (value is int or value is float) and is_finite(value)
		TYPE_ARRAY:
			if not value is Array:
				return false
			for item in value:
				if not _matches(item, example[0]):
					return false
			return true
		TYPE_DICTIONARY:
			if not value is Dictionary:
				return false
			for field in example:
				if not value.has(field) or not _matches(value[field], example[field]):
					return false
			return true
	return typeof(value) == typeof(example)


func _valid_shape(d: Dictionary) -> bool:
	var schema := to_dict()
	var stacks := [{"item_id": "", "count": 0}]
	schema.bag = stacks
	schema.locker = stacks
	schema.player.tools = [""]
	schema.checkpoint_position = [0.0]
	schema.trip.routes = [""]
	schema.trips = [{"role": "", "routes": [""], "violet": 0, "duration_ms": 0}]
	schema.pet.pod_position = [0.0] if d.get("pet") is Dictionary and d.pet.get("pod_position") != null else null
	if d.get("pet") is Dictionary and d.pet.has("released_pod_position"):
		schema.pet.released_pod_position = [0.0] if d.pet.get("released_pod_position") != null else null
	else:
		schema.pet.erase("released_pod_position")
	# Ore nodes are checked one by one in load_dict (older saves lack the
	# Spore moon nodes, which then start full).
	schema.ore_nodes = {}
	schema.beacon = null
	if d.get("beacon") != null:
		schema.beacon = {"id": "", "planet_id": "", "position": [0.0], "loot": stacks}
	return _matches(d, schema)


static func _valid_routes(routes: Array) -> bool:
	var seen := {}
	for route in routes:
		if not ROUTES.has(route) or seen.has(route):
			return false
		seen[route] = true
	return true


## Strictly validates and applies a saved body. Returns errors; on any error
## this state is left exactly as it was.
func load_dict(d: Dictionary) -> PackedStringArray:
	var errs := PackedStringArray()
	var s := GameState1B.new(db)
	if not s._valid_shape(d):
		return PackedStringArray(["invalid or missing SaveV1 field"])
	var sv = d.get("save_version")
	var save_version := int(sv) if Phase2AState._is_int(sv) else 0
	s.planet_id = String(d.planet_id)
	if not db.has_planet(s.planet_id):
		errs.append("planet %s unknown" % s.planet_id)
	# Max HP is 5 plus armour bonuses (4G armour tier, 4R Guardian armour), so a valid file can hold more than a fresh state's 5.
	# The old test `!= s.max_hp` rejected the second save after wearing such armour (4W-00B). hp <= max_hp is checked below.
	if d.deaths < 0 or d.player.max_hp < s.max_hp or d.player.max_hp > MAX_HP_SANITY:
		errs.append("inconsistent player state")
	if d.trip.started_ms < 0 or d.trip.started_ms > d.game_time_ms or not _valid_routes(d.trip.routes):
		errs.append("invalid current trip")
	if not d.trip.active and (d.trip.role != "" or not d.trip.routes.is_empty() or d.trip.started_ms != 0):
		errs.append("inactive trip contains progress")
	for record in d.trips:
		if record.violet < 1 or record.duration_ms < 0 or record.duration_ms > d.game_time_ms or not _valid_routes(record.routes):
			errs.append("invalid completed trip")
	var p = d.get("player")
	if typeof(p) != TYPE_DICTIONARY:
		errs.append("player missing")
		return errs
	s.max_hp = int(p.get("max_hp", 0))
	s.hp = int(p.get("hp", 0))
	if s.max_hp < 1 or s.hp < 1 or s.hp > s.max_hp:
		errs.append("player hp %s/%s invalid" % [p.get("hp"), p.get("max_hp")])
	var raw_tools = p.get("tools", [])
	if typeof(raw_tools) != TYPE_ARRAY:
		errs.append("player tools invalid")
	else:
		s.tools = raw_tools.duplicate()
		for t in db.tune("starting_tools", []):
			if not s.tools.has(t):
				errs.append("starting tool %s missing" % t)
		for t in s.tools:
			if typeof(t) != TYPE_STRING or not db.has_item(String(t)):
				errs.append("unknown tool %s" % str(t))
	s.flashlight_charge = float(p.get("flashlight_charge_s", -1))
	if s.flashlight_charge < 0.0 or s.flashlight_charge > s.flashlight_capacity() + 0.01:
		errs.append("flashlight charge out of range")
	s.flashlight_on = p.get("flashlight_on") == true
	s.game_time_ms = float(d.get("game_time_ms", -1))
	if s.game_time_ms < 0.0:
		errs.append("game_time_ms invalid")
	s.location = String(d.get("location", ""))
	if not ["ship", "planet"].has(s.location):
		errs.append("location invalid")
	var cp = array_to_vec(d.get("checkpoint_position"))
	if cp == null:
		errs.append("checkpoint_position invalid")
	else:
		s.checkpoint_position = cp
	if save_version == 3 and d.has("outpost") and typeof(d.outpost) == TYPE_DICTIONARY:
		var cl = d.outpost.get("cargo_level", 0)
		if (typeof(cl) == TYPE_INT or typeof(cl) == TYPE_FLOAT) and int(cl) == 1:
			s.bag.slots = s.outpost.bag_slots_for_level(1)
	errs.append_array(s.bag.load_array(d.get("bag", []) if typeof(d.get("bag")) == TYPE_ARRAY else [{}]))
	errs.append_array(s.locker.load_array(d.get("locker", []) if typeof(d.get("locker")) == TYPE_ARRAY else [{}]))
	if typeof(d.get("station")) == TYPE_DICTIONARY:
		errs.append_array(s.station.load_dict(d.station))
	else:
		errs.append("station missing")
	var pet = d.get("pet")
	if typeof(pet) != TYPE_DICTIONARY:
		errs.append("pet missing")
	else:
		s.pet_instance_id = String(pet.get("instance_id", ""))
		s.pet_creature_id = String(pet.get("creature_id", ""))
		s.pet_status = String(pet.get("status", ""))
		if s.pet_instance_id != pet_instance_id:
			errs.append("unknown pet instance %s" % s.pet_instance_id)
		if not db.has_creature(s.pet_creature_id):
			errs.append("unknown creature %s" % s.pet_creature_id)
		if not PET_STATUSES.has(s.pet_status):
			errs.append("pet status %s not supported in 1B" % s.pet_status)
		s.pod_position = array_to_vec(pet.get("pod_position"))
		if pet.pod_position != null and s.pod_position == null:
			errs.append("invalid pod position")
		var rp = pet.get("released_pod_position")
		if rp != null:
			s.released_pod_position = array_to_vec(rp)
			if s.released_pod_position == null:
				errs.append("released_pod_position invalid")
		if (s.pet_status == STATUS_IN_POD) != (s.pod_position != null):
			errs.append("pet in_pod and pod_position disagree")
		if (s.pet_status == STATUS_WORKING) != s.station.running:
			errs.append("pet working and station running disagree")
	var ores = d.get("ore_nodes")
	if typeof(ores) != TYPE_DICTIONARY:
		errs.append("ore_nodes missing")
	else:
		for nid in ores:
			if not db.has_ore_node(String(nid)):
				errs.append("unknown ore node %s" % nid)
				continue
			if not _matches(ores[nid], 0):
				errs.append("ore node %s charges invalid" % nid)
				continue
			var c := int(ores[nid])
			if c < 0 or c > int(db.ore_node(String(nid)).charges):
				errs.append("ore node %s charges %s out of range" % [nid, ores[nid]])
			s.ore_charges[String(nid)] = c
	var b = d.get("beacon")
	if b != null:
		if typeof(b) != TYPE_DICTIONARY:
			errs.append("beacon invalid")
		else:
			var bp = array_to_vec(b.get("position"))
			var loot := Inventory.new(db, 0)
			var loot_errs := loot.load_array(b.get("loot", []) if typeof(b.get("loot")) == TYPE_ARRAY else [{}])
			errs.append_array(loot_errs)
			if bp == null:
				errs.append("beacon position invalid")
			if loot.is_empty() and loot_errs.is_empty():
				errs.append("beacon has no loot")
			if String(b.get("planet_id", "")) != s.planet_id:
				errs.append("beacon planet %s is not the current planet" % b.get("planet_id"))
			if not db.is_valid_id(String(b.get("id", "")).replace("-", "_")):
				errs.append("beacon id invalid")
			s.beacon = {"id": String(b.get("id", "")), "planet_id": s.planet_id, "position": bp, "loot": loot.to_array()}
	s.shortcut_open = d.get("shortcut_open") == true
	var tr = d.get("trip")
	if typeof(tr) != TYPE_DICTIONARY or typeof(tr.get("active")) != TYPE_BOOL or typeof(tr.get("routes", [])) != TYPE_ARRAY:
		errs.append("trip invalid")
	else:
		s.trip = {"active": tr.active, "role": String(tr.get("role", "")),
			"started_ms": int(tr.get("started_ms", 0)), "routes": Array(tr.get("routes", []))}
		if tr.active and not (ROLES.has(s.trip.role) or s.trip.role == "none"):
			errs.append("trip role invalid")
	var tl = d.get("trips")
	if typeof(tl) != TYPE_ARRAY:
		errs.append("trips invalid")
	else:
		for t in tl:
			if typeof(t) != TYPE_DICTIONARY or not (ROLES.has(String(t.get("role", ""))) or t.get("role") == "none") or typeof(t.get("routes", [])) != TYPE_ARRAY:
				errs.append("trip record invalid")
			else:
				s.trips.append(t.duplicate(true))
	s.deaths = int(d.get("deaths", 0))
	if d.has("phase2a"):
		errs.append_array(s.p2.load_dict(d.phase2a))
	elif save_version >= 2:
		errs.append("SaveV%d is missing its phase2a block" % save_version)
	if d.has("phase2b"):
		errs.append_array(s.p2b.load_dict(d.phase2b))
	elif save_version >= 3:
		errs.append("SaveV3 is missing its phase2b block")
	elif s.planet_id != Phase2BState.HOME:
		errs.append("only SaveV3 can be away from the home planet")
	if d.has("forest_camp") and (save_version != 3 or not s.camp.restore(d.forest_camp)):
		errs.append("invalid forest camp record")
	if d.has("forest_route") and (save_version != 3 or not s.route.restore(d.forest_route)):
		errs.append("invalid forest route record")
	if d.has("lookout_survey") and (save_version != 3 or not s.survey.restore(d.lookout_survey)):
		errs.append("invalid lookout survey record")
	if d.has("rover") and (save_version != 3 or not s.rover.restore(d.rover)):
		errs.append("invalid rover record")
	elif s.rover.unlocked and not s.survey.repaired:
		errs.append("rover repaired before the survey station")
	if d.has("drone") and (save_version != 3 or not s.drone.restore(d.drone)):
		errs.append("invalid drone record")
	elif s.drone.unlocked and not s.rover.unlocked:
		errs.append("drone set up before the rover runs")
	if d.has("ecosystem") and (save_version != 3 or not s.eco.restore(d.ecosystem)):
		errs.append("invalid ecosystem record")
	# Phase 4N block (optional: older saves start a fresh planet clock at the default seed).
	if d.has("planet_4n") and (save_version != 3 or not s.planet.restore(d.planet_4n)):
		errs.append("invalid planet_4n record")
	if d.has("underwater") and (save_version != 3 or not s.uw.restore(d.underwater)):
		errs.append("invalid underwater record")
	if d.has("guardians") and (save_version != 3 or not s.guardians.restore(d.guardians)):
		errs.append("invalid guardians record")
	if d.has("outpost"):
		if save_version != 3:
			errs.append("outpost block requires SaveV3")
		else:
			errs.append_array(s.outpost.load_dict(d.outpost))
			s.bag.slots = s.outpost.bag_slots_for_level()
	if d.has("frontier"):
		if save_version != 3:
			errs.append("frontier block requires SaveV3")
		else:
			errs.append_array(s.frontier.load_dict(d.frontier))
	if d.has("cave"):
		if save_version != 3:
			errs.append("cave block requires SaveV3")
		else:
			errs.append_array(s.cave.load_dict(d.cave))
	if d.has("resources_4j"):
		if save_version != 3:
			errs.append("resources_4j block requires SaveV3")
		else:
			errs.append_array(s.res4j.load_dict(d.resources_4j))
	if d.has("underground_4k"):
		if save_version != 3:
			errs.append("underground_4k block requires SaveV3")
		else:
			errs.append_array(s.ug.load_dict(d.underground_4k))
	elif s.cave.in_cave:
		s.ug.enter_layer("underground_l1")
	if d.has("companions_4l") and (save_version != 3 or not s.comp.restore(d.companions_4l)):
		errs.append("invalid companions_4l record")
	elif s.comp.active_uid != "" and (s.pet_status == STATUS_FOLLOWING or s.p2.ember_following()):
		errs.append("a Phase 4L companion and Lumen/Emberling both following")
	# Phase 4L-II block (optional: 4L saves have none). Needs the roster and outpost restored first.
	if d.has("companions_4l2") and (save_version != 3 or not s.compx.restore(d.companions_4l2)):
		errs.append("invalid companions_4l2 record")
	# Phase 4R Guardian attunement, rematch, modules, tech & Energy Capsule block (optional; strict).
	# 4W-02B: read before the factory block, whose validation needs the crafted battery capacity.
	if d.has("guardians_4r"):
		if save_version != 3:
			errs.append("invalid guardians_4r record")
		else:
			var g4r_err := s.guardian4r.validate_dict(d.guardians_4r)
			if g4r_err != "":
				errs.append(g4r_err)
			else:
				s.guardian4r.load_dict(d.guardians_4r)
	# Phase 4M block (optional: older saves have none). Needs outpost + roster + jobs restored first.
	if d.has("industry_4m"):
		if save_version != 3:
			errs.append("industry_4m block requires SaveV3")
		elif errs.is_empty():
			errs.append_array(s.ind.load_dict(d.industry_4m))
	# Phase 4O blocks (optional: older saves start with fresh standing, wallet and journal).
	if d.has("civilization_4o") and (save_version != 3 or not s.civ.restore(d.civilization_4o)):
		errs.append("invalid civilization_4o record")
	if d.has("economy_4o") and (save_version != 3 or not s.market.restore(d.economy_4o)):
		errs.append("invalid economy_4o record")
	if d.has("quests_4o") and (save_version != 3 or not s.quests.restore(d.quests_4o)):
		errs.append("invalid quests_4o record")
	if d.has("dungeons_4o") and (save_version != 3 or not s.dungeons.restore(d.dungeons_4o)):
		errs.append("invalid dungeons_4o record")
	# Defense records name outpost structures: needs the outpost block restored first.
	if d.has("defense_4o") and (save_version != 3 or not s.defense.restore(d.defense_4o)):
		errs.append("invalid defense_4o record")
	# Phase 4P construction block (optional; names outpost construction modules).
	if d.has("construction_4p") and (save_version != 3 or not s.construction.restore(d.construction_4p)):
		errs.append("invalid construction_4p record")
	# Phase 4P blueprints & ghost plans block (optional; strict).
	if d.has("blueprints_4p"):
		if save_version != 3 or not (d.blueprints_4p is Dictionary):
			errs.append("invalid blueprints_4p record")
		else:
			var bp_err := s.blueprints.load_dict(d.blueprints_4p)
			if bp_err != "":
				errs.append(bp_err)
	# Phase 4P vehicle engineering block (optional; strict).
	if d.has("vehicles_4p"):
		if save_version != 3 or not (d.vehicles_4p is Dictionary):
			errs.append("invalid vehicles_4p record")
		else:
			var vh_err := s.vehicles.load_dict(d.vehicles_4p)
			if vh_err != "":
				errs.append(vh_err)
	# Phase 4P modular spaceship construction block (optional; strict).
	if d.has("ship_4p"):
		if save_version != 3 or not (d.ship_4p is Dictionary):
			errs.append("invalid ship_4p record")
		else:
			var sp_err := s.ship.load_dict(d.ship_4p)
			if sp_err != "":
				errs.append(sp_err)
	# Phase 4Q experience, tutorial, story & discoveries block (optional; strict).
	if d.has("experience_4q"):
		if save_version != 3:
			errs.append("invalid experience_4q record")
		else:
			var eq_err := ExperienceState.validate_dict(d.experience_4q)
			if eq_err != "":
				errs.append(eq_err)
			else:
				s.exp4q.load_dict(d.experience_4q)
	if d.has("exploration_4t"):
		if save_version != 3:
			errs.append("exploration_4t block requires SaveV3")
		else:
			var e4t_err: String = s.exp4t.validate_dict(d.exploration_4t)
			if e4t_err != "":
				errs.append(e4t_err)
			else:
				s.exp4t.load_dict(d.exploration_4t)
	else:
		# Legacy save: features that would land on an existing structure stay off for good.
		s.exp4t.migrated = false
		s.exp4t.migrate_legacy(s)
	if d.has("sandbox_4s"):
		if typeof(d.sandbox_4s) != TYPE_DICTIONARY:
			errs.append("invalid sandbox_4s record")
		else:
			var s4s_err := s.s4s.validate_dict(d.sandbox_4s)
			if s4s_err != "":
				errs.append(s4s_err)
			else:
				s.s4s.load_dict(d.sandbox_4s)
	if d.has("beacons_4u"):
		if save_version != 3:
			errs.append("beacons_4u block requires SaveV3")
		else:
			var b4u_err := BeaconState4U.validate_dict(d.beacons_4u, BeaconState4U.placed_ids(s.s4s))
			if b4u_err != "":
				errs.append(b4u_err)
			else:
				s.beacons4u.load_dict(d.beacons_4u)
	if d.has("habitat_s14") and (save_version != 3 or not s.habitat.restore(d.habitat_s14)):
		errs.append("invalid habitat_s14 block")
	elif not s.valid_ship_parts():
		errs.append("invalid ship assembly inventory or claim")
	elif s.habitat.enabled and s.habitat.expedition_complete and not s.habitat.repaired:
		# Controlled RC1 migration: RC1 FinaleS15.start() did not require habitat.repaired, so a genuine
		# completed RC1 save can have repaired=false alongside all 3 defeated Guardians, all 3 claimed and
		# installed assemblies, console_seen=true and nonzero game_time_ms. Normalize repaired=true without
		# granting free energy; reject forged/inconsistent saves.
		if s.habitat.console_seen and s.game_time_ms > 0.0:
			s.habitat.repaired = true
		else:
			errs.append("completed expedition requires repaired habitat")
	# Sprint 3 farming and water / meals blocks (optional; strict; need SaveV3 and the placed utilities they refer to).
	if d.has("farming_s3"):
		if save_version != 3:
			errs.append("farming_s3 block requires SaveV3")
		else:
			var fm_err := FarmingState.validate_dict(d.farming_s3, FarmingState.placed_ids(s.s4s, s.habitat))
			if fm_err != "":
				errs.append(fm_err)
			else:
				s.farm.load_dict(d.farming_s3)
	if d.has("survival_s3"):
		if save_version != 3:
			errs.append("survival_s3 block requires SaveV3")
		else:
			var sv_err := SurvivalS3.validate_dict(d.survival_s3, SurvivalS3.placed_collectors(s.s4s))
			if sv_err != "":
				errs.append(sv_err)
			else:
				s.surv3.load_dict(d.survival_s3)
	# Sprint 5 chopped / mined world props (optional; strict; SaveV3 only).
	if d.has("destructible_s5"):
		if save_version != 3:
			errs.append("destructible_s5 block requires SaveV3")
		else:
			var d5_err := DestructibleWorldS5.validate_dict(d.destructible_s5)
			if d5_err != "":
				errs.append(d5_err)
			else:
				s.dest5.load_dict(d.destructible_s5)
	# Sprint 6 dug pits / mine shafts (optional; strict; SaveV3 only).
	if d.has("dig_s6"):
		if save_version != 3:
			errs.append("dig_s6 block requires SaveV3")
		else:
			var d6_err := DigWorldS6.validate_dict(d.dig_s6)
			if d6_err != "":
				errs.append(d6_err)
			else:
				s.dig6.load_dict(d.dig_s6)
	# Sprint 8 megafauna symbiosis (optional; strict; SaveV3 only). Older saves: nothing harvested / breached, no baits.
	if d.has("symbiosis_s8"):
		if save_version != 3:
			errs.append("symbiosis_s8 block requires SaveV3")
		else:
			var s8_err := SymbiosisS8.validate_dict(d.symbiosis_s8)
			if s8_err != "":
				errs.append(s8_err)
			else:
				s.symb8.load_dict(d.symbiosis_s8)
	# Sprint 9 weather (optional; strict; SaveV3 only). Older saves: the fresh-game clear window.
	if d.has("weather_s9"):
		if save_version != 3:
			errs.append("weather_s9 block requires SaveV3")
		else:
			var s9_err := WeatherS9.validate_dict(d.weather_s9)
			if s9_err != "":
				errs.append(s9_err)
			else:
				s.weather9.load_dict(d.weather_s9)
	# Sprint 10 Field Journal / Planet Loop (optional; strict; SaveV3 only). Older saves: an empty journal.
	if d.has("journal_s10"):
		if save_version != 3:
			errs.append("journal_s10 block requires SaveV3")
		else:
			var s10_err := JournalS10.validate_dict(d.journal_s10)
			if s10_err != "":
				errs.append(s10_err)
			else:
				s.journal10.load_dict(d.journal_s10)
	# Atmosphere: nobody follows where it cannot breathe.
	if s.pet_status == STATUS_FOLLOWING and not db.can_breathe(s.pet_creature_id, null, s.planet_id):
		errs.append("Lumen follows where it cannot breathe")
	if s.p2.ember_following() and not db.can_breathe(String(s.p2.ember().creature_id), s.p2.ember().gear_id, s.planet_id):
		errs.append("Emberling follows where it cannot breathe")
	# Cross-field: Emberling and Lumen never both follow (one companion rule).
	if s.p2.ember_following() and s.pet_status == STATUS_FOLLOWING:
		errs.append("two companions following")
	if not errs.is_empty():
		return errs
	# Phase 4W-02A save normalisation: the file's max HP is a range-checked number (5..64), not proof. After the Guardian
	# blocks are loaded, the maximum is re-derived from the equipment in the same file. A different saved value (older
	# builds saved it before the armour bonus was applied, or a hand edit) is replaced; HP is only ever clamped down.
	# Nothing is rejected or deleted by this step, and it never heals.
	s.max_hp_normalized_from = s.max_hp if s.max_hp != s.effective_max_hp() else 0
	s.sync_max_hp()
	# Commit.
	for prop in ["game_time_ms", "location", "checkpoint_position", "hp", "max_hp", "max_hp_normalized_from", "tools",
			"flashlight_charge", "flashlight_on", "habitat", "bag", "locker", "station", "pet_instance_id",
			"pet_creature_id", "pet_status", "pod_position", "released_pod_position", "ore_charges", "beacon",
			"shortcut_open", "trip", "trips", "deaths", "planet_id", "p2", "p2b", "camp", "route", "survey", "rover", "drone", "eco", "planet", "uw", "guardians", "outpost", "frontier", "cave", "res4j", "ug", "comp", "compx", "ind", "civ", "market", "quests", "dungeons", "defense", "construction", "blueprints", "vehicles", "ship", "exp4q", "guardian4r", "s4s", "exp4t", "beacons4u", "farm", "surv3", "dest5", "dig6", "symb8", "weather9", "journal10"]:
		set(prop, s.get(prop))
	p2.host = self
	p2b.host = self
	exp4q._gs_ref = weakref(self)
	guardian4r.bind(self)
	ship.bind_guardian4r(guardian4r)
	ind.bind_guardian4r(guardian4r)
	comp.bind_guardian4r(guardian4r)
	s4s.bind(self)
	exp4t.bind(self)
	beacons4u.bind(self)
	farm.bind(self)
	surv3.bind(self)
	outpost.frontier = frontier
	outpost.ug = ug
	outpost.protect_provider = protected_areas
	compx.comp = comp
	compx.outpost = outpost
	compx.apply_module_effects()
	quests.gs = self
	defense.outpost = outpost
	defense.sync_structures()
	construction.outpost = outpost
	outpost.bind_construction(construction)
	defense.bind_construction(construction)
	construction.sync_structures()
	blueprints.bind(outpost, ind)
	vehicles.bind(rover, drone, outpost, ind)
	ship.bind(ind, guardians, ug)
	_quest_poll_ms = 0
	_wire_industry()
	# Older saves can hold a structure on a nest: move it aside, contents untouched.
	relocated_on_load = outpost.relocate_blocking()
	changed.emit("load")
	return errs
