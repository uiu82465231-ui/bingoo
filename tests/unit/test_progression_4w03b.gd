extends RefCounted
## Phase 4W-03B rules: recipe requirement text, material hints, refusal without loss.

var t


func run(runner) -> void:
	t = runner
	var db := ContentDB.load_default()
	_crafting(db)
	_resources(db)
	_utilities(db)
	_tips(db)
	_playstyles(db)


func _crafting(db: ContentDB) -> void:
	var gs := GameState1B.new(db)
	var cost := CraftInfo.inputs_of(db.recipe("craft_cargo_expansion"))
	gs.locker.add("ore_cyan", 2)
	t.check(CraftInfo.counts_text(db, gs, cost).contains("2/3"), "4W-03B: owned / required counts come from bag + locker",
		CraftInfo.counts_text(db, gs, cost))
	var missing := CraftInfo.missing_text(db, gs, cost, [], 5)
	t.check(missing.contains("Missing 1 ") and missing.contains("Missing 2 "), "4W-03B: each short material is listed", missing)
	t.check(missing.contains("Quarry"), "4W-03B: the cyan hint names an area from the resource registry", missing)

	var before_bag := gs.bag.to_array()
	var before_locker := gs.locker.to_array()
	var err := gs.craft("craft_cargo_expansion")
	t.check(err != "" and gs.bag.to_array() == before_bag and gs.locker.to_array() == before_locker,
		"4W-03B: a refused craft consumes nothing", err)
	t.check(CraftInfo.refusal(db, gs, "craft_cargo_expansion", err).begins_with(err), "4W-03B: the refusal keeps the rule's reason")

	# Undiscovered material: areas only (what the Codex already shows), no source name.
	var fresh := GameState1B.new(db)
	var hidden := CraftInfo.source_hint(db, fresh, "cavern_prism")
	t.check(hidden.begins_with("look in "), "4W-03B: an unrecorded material shows only its habitat", hidden)
	fresh.locker.add("cavern_prism", 1)
	t.check(not CraftInfo.source_hint(db, fresh, "cavern_prism").begins_with("look in "), "4W-03B: a carried material names its source")
	t.check(not CraftInfo.source_hint(db, fresh, "cavern_prism").contains("Phase"), "4W-03B: no internal phase labels in hints")

	var no_effect: Array[String] = []
	for rid in db.recipe_ids():
		for iid in CraftInfo.inputs_of(db.recipe(rid)):
			if CraftInfo.item_name(db, iid) == iid:
				no_effect.append(String(iid))
	t.check(no_effect.is_empty(), "4W-03B: every recipe ingredient has a display name", str(no_effect))


## The cyan question: the landing is one short of lamp cell + bag expansion, and the shortfall has real sources.
func _resources(db: ContentDB) -> void:
	var nodes: Dictionary = db.tuning.ore_nodes
	var landing := 0
	for nid in ["cyan_landing_a", "cyan_landing_b", "cyan_detour_a"]:
		landing += int(nodes[nid].charges)
	var need := int(CraftInfo.inputs_of(db.recipe("craft_cargo_expansion")).ore_cyan) \
		+ int(CraftInfo.inputs_of(db.recipe("craft_battery")).ore_cyan)
	t.check(landing == 6 and need == 5, "4W-03B: landing holds 6 cyan, bag expansion (without its cell) needs 3 + 2", "%d %d" % [landing, need])
	var quarry := int(nodes.quarry_cyan_a.charges) + int(nodes.hollow_cyan_vein.charges)
	t.check(quarry >= 7 - landing, "4W-03B: quarry nodes cover the shortfall of 7 early cyan", str(quarry))
	for seed_value in [40291, 4201, 7, 777, 123456]:
		var f := FrontierState.new(db)
		f.ensure_seed(seed_value)
		var found := 0
		for cx in 3:
			for cz in [-1, 0, 1]:
				for n: Dictionary in f.generate_chunk_spec(cx, cz).get("nodes", []):
					if String(n.item_id) == "ore_cyan":
						found += int(n.max_charges)
		t.check(found >= 7 - landing, "4W-03B: seed %d has regrowing frontier cyan near the gate" % seed_value, str(found))
	var no_route: Array[String] = []
	for rid in ["craft_battery", "craft_cargo_expansion", "craft_basic_rebreather", "craft_ration"]:
		if db.recipe(rid).is_empty():
			continue
		for iid: String in CraftInfo.inputs_of(db.recipe(rid)):
			var made := false
			for other in db.recipe_ids():
				if String(db.recipe(other).output.item_id) == iid:
					made = true
			if CraftInfo.source_hint(db, GameState1B.new(db), iid) == "" and not made:
				no_route.append(iid)
	t.check(no_route.is_empty(), "4W-03B: every essential early ingredient has a habitat or a recipe", str(no_route))


## Utility storage is bounded and conserves items; dismantle returns cost and contents once.
func _utilities(db: ContentDB) -> void:
	var gs := GameState1B.new(db)
	var s: SandboxState4S = gs.s4s
	gs.locker.add("alien_wood", 3)
	gs.locker.add("steel_plate", 1)
	var placed := s.place_utility("expedition_supply_station", Vector3(1, 0, 1), "surface", gs.bag, gs.locker)
	t.check(bool(placed.ok) and gs.locker.count("alien_wood") == 0 and gs.locker.count("steel_plate") == 0,
		"4W-03B: a build takes its cost once")
	t.check(not bool(s.place_utility("expedition_supply_station", Vector3(4, 0, 1), "surface", gs.bag, gs.locker).ok),
		"4W-03B: a second build without materials is refused")
	var uid := String(placed.uid)
	gs.bag.add("ore_cyan", 3)
	gs.bag.add("battery", 1)
	var stored := s.store_in_utility(uid, gs.bag)
	t.check(stored == 3 and gs.bag.count("ore_cyan") == 0 and gs.bag.count("battery") == 1,
		"4W-03B: raw materials move into the station, other items stay", str(stored))
	var copy := SandboxState4S.new(gs)
	var data: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	t.check(copy.validate_dict(data) == "", "4W-03B: save with a filled station validates", copy.validate_dict(data))
	copy.load_dict(data)
	t.check(copy.placed_utilities.size() == 1 and copy.take_from_utility(uid, gs.bag) == 3 and gs.bag.count("ore_cyan") == 3,
		"4W-03B: stored materials survive a JSON round trip, exactly once")
	t.check(copy.take_from_utility(uid, gs.bag) == 0, "4W-03B: an empty station gives nothing")
	s.take_from_utility(uid, Inventory.new(db, 0))
	var back := s.dismantle_utility(uid, gs.bag, gs.locker)
	t.check(bool(back.ok) and gs.bag.count("alien_wood") + gs.locker.count("alien_wood") == 3
		and gs.bag.count("steel_plate") + gs.locker.count("steel_plate") == 1, "4W-03B: dismantle refunds the build cost")
	t.check(not bool(s.dismantle_utility(uid, gs.bag, gs.locker).ok), "4W-03B: a second dismantle gives nothing")


## Contextual tips: state-triggered, once each, never during a fight, legacy tip lists still load.
func _tips(db: ContentDB) -> void:
	var gs := GameState1B.new(db)
	var ex: ExperienceState = gs.exp4q
	ex.live_hurt = true
	ex.live_in_combat = true
	t.check(ex.auto_tips() == "", "4W-03B: no tip while in a fight")
	ex.live_in_combat = false
	t.check(ex.auto_tips().contains("Restorative Broth"), "4W-03B: the first damage taken explains healing once calm")
	ex._tip_cooldown_ms = 0
	ex._active_tip_ms = 0
	t.check(ex.auto_tips() == "", "4W-03B: the same tip does not repeat")
	gs.flashlight_on = true
	t.check(ex.auto_tips().contains("Battery Cell"), "4W-03B: switching the lamp on explains its power")
	t.check(ex.trigger_tip("build_mode") != "", "4W-03B: a guidance tip never swallows an event tip")
	t.check(ex.trigger_tip("tier_locked") == "", "4W-03B: event tips still pace each other")
	var copy := GameState1B.new(db)
	var data: Dictionary = JSON.parse_string(JSON.stringify(ex.to_dict()))
	copy.exp4q.load_dict(data)
	t.check(copy.exp4q.completed_tips.has("first_damage") and copy.exp4q.completed_tips.has("lamp_power"), "4W-03B: new tip ids survive a save")
	t.check(GuardianState.GUARDIAN_IDS.size() == 3 and not GuardianState.GUARDIAN_IDS.has("aethron"), "4W-03B: three planetary Guardians, AETHRON excluded")


## DEPENDENCY ANALYSIS only (not a playthrough): each playstyle's early goals resolve to gathered materials,
## with no smelter output, factory or Guardian material unless the goal is that.
func _playstyles(db: ContentDB) -> void:
	var gs := GameState1B.new(db)
	var modules := {}
	for m: Dictionary in gs.guardian4r.defs.get("modules", []):
		modules[String(m.id)] = m.get("cost", {})
	var goals := {
		"explorer": [CraftInfo.inputs_of(db.recipe("craft_cargo_expansion")), CraftInfo.inputs_of(db.recipe("craft_basic_rebreather")),
			CraftInfo.inputs_of(db.recipe("craft_enhanced_explorer_lamp"))],
		"hunter": [modules.mod_mobility, modules.mod_env, modules.mod_damage, gs.s4s.supply_def("restorative_broth").cost,
			CraftInfo.inputs_of(db.recipe("craft_uw_mining_tool")), CraftInfo.inputs_of(db.recipe("craft_pressure_suit"))],
		"companion": [CraftInfo.inputs_of(db.recipe("craft_capture_capsule_basic")), gs.s4s.supply_def("companion_feed_pack").cost],
		"builder": [gs.outpost.module_def("field_storage").cost, gs.outpost.module_def("power_unit").cost,
			gs.outpost.module_def("alloy_furnace").cost],
	}
	for style: String in goals:
		var blocked: Array[String] = []
		for cost: Dictionary in goals[style]:
			for id in cost:
				if not _gatherable(db, String(id), 0):
					blocked.append(String(id))
		t.check(not goals[style].is_empty() and blocked.is_empty(),
			"4W-03B graph: %s early goals need only gathered materials" % style, str(blocked))


func _gatherable(db: ContentDB, id: String, depth: int) -> bool:
	var areas: Array = db.registry.resource(id).get("biome", [])
	var in_world := not areas.is_empty() and not areas.has("base_outpost") and not str(areas).contains("Sanctuary") \
		and not str(areas).contains("Ship Hub")
	for node: Dictionary in (db.tuning.get("underwater", {}) as Dictionary).get("nodes", {}).values():
		in_world = in_world or String(node.item_id) == id   # reef and cavern dive nodes
	if in_world or (db.tuning.get("route", {}) as Dictionary).get("sources", {}).values().has(id):
		return true
	if depth > 3:
		return false
	for rid in db.recipe_ids():
		if String(db.recipe(rid).get("output", {}).get("item_id", "")) != id:
			continue
		var all := true
		for iid in CraftInfo.inputs_of(db.recipe(rid)):
			all = all and _gatherable(db, String(iid), depth + 1)
		if all:
			return true
	return false
