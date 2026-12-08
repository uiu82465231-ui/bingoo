extends SceneTree
## STARLiT Phase 4J Automated QA Suite — Resource Expansion, Harvesting, Tool Tiers,
## Creature Loot, Inventory/Crafting/Codex UI, 3 Processing Machines, Pre-4J SaveV3
## Compatibility, and Full End-to-End Real-Input Gameplay Playthrough.
## Run: godot --headless --path . -s res://tests/qa/test_phase4j_qa.gd

const SAVE_PATH := "user://test_saves/phase4j_qa.json"

var passed := 0
var failed := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: %s" % msg)
	else:
		failed += 1
		print("  FAIL: %s" % msg)


func _initialize() -> void:
	call_deferred("_run")


func _wait_physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _run() -> void:
	print("=== STARLiT Phase 4J Comprehensive QA Suite (A–H) ===")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	var db := ContentDB.load_default()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	# =========================================================================
	# A. Resource Registry & Data Integrity
	# =========================================================================
	var reg_errs := db.registry.validate_against_db(db)
	_check(db.is_valid() and reg_errs.is_empty(),
		"A1. ContentDB & ResourceRegistry pass validation with 0 errors (%s)" % ", ".join(reg_errs))
	var required_12 := [
		"alien_wood", "basalt_core", "bio_filament", "lumina_sap", "cavern_prism",
		"shed_shell", "chitin_plate", "spore_dust", "luminous_tissue",
		"crystal_fragment", "abyssal_resin", "refined_alloy"
	]
	var all_12_ok := true
	for iid: String in required_12:
		if not db.registry.has_resource(iid) or not db.has_item(iid):
			all_12_ok = false
	_check(all_12_ok and db.registry.all_resource_ids().size() >= 15,
		"A2. All 12 new resources + processed components registered (%d total)" % db.registry.all_resource_ids().size())
	_check(db.registry.tool_tiers.size() >= 7 and db.registry.creature_loot.size() >= 10,
		"A3. Tool progression (%d tools T1-T3) & creature loot tables (%d species) loaded" % [
			db.registry.tool_tiers.size(), db.registry.creature_loot.size()])

	# =========================================================================
	# G. Pre-4J SaveV3 Backwards Compatibility (no "resources_4j" block)
	# =========================================================================
	var pre := GameState1B.new(db)
	pre.frontier.ensure_seed(40291)
	pre.locker.add("ore_cyan", 5)
	var svc := SaveService.new(SAVE_PATH)
	var snap := svc.snapshot(pre)
	snap.erase("resources_4j")
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(snap, "\t"))
	f.close()

	var packed := load("res://scenes/world/forest_landing.tscn") as PackedScene
	var scene := packed.instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	root.add_child(scene)
	await _wait_physics(12)
	scene.enemy.ai_enabled = false

	_check(scene.load_status == SaveService.Status.OK and scene.state.locker.count("ore_cyan") == 5
		and scene.state.res4j.tool_tier("mining") == 1 and scene.state.res4j.tool_tier("cutting") == 1,
		"G1. Pre-4J SaveV3 (missing 'resources_4j') loads cleanly with starter T1 tools & legacy Locker intact")

	# =========================================================================
	# B. Harvesting Mechanics, Stump/Rubble Colliders, Cancel & Tool Tier Gate
	# =========================================================================
	var tree_node: HarvestNode = scene.harvest_ctl.world_nodes["hn_start_tree_a"]
	var rock_node: HarvestNode = scene.harvest_ctl.world_nodes["hn_start_basalt_a"]
	var flora_node: HarvestNode = scene.harvest_ctl.world_nodes["hn_start_flora_a"]
	var prism_node: HarvestNode = scene.harvest_ctl.world_nodes["hn_cave_prism_a"]

	# B1. Move next to starter tree and test WASD cancellation before strike preserves charges!
	scene.player.reset_to(tree_node.global_position + Vector3(1.2, 0.0, 0.0))
	await _wait_physics(4)
	var started_c := scene.harvest_ctl.start_harvest(tree_node)
	await _wait_physics(6)
	scene.player.use_sim_input = true
	scene.player.sim_move = Vector2(1.0, 0.0)
	await _wait_physics(4)
	scene.player.sim_move = Vector2.ZERO
	scene.player.use_sim_input = false
	_check(started_c and not scene.harvest_ctl.is_harvesting()
		and scene.state.res4j.node_charges_left("hn_start_tree_a", 3) == 3,
		"B1. WASD movement cancels timed harvest before strike and preserves full charges (3/3)")

	# B2. Complete 3 real timed harvests of tree -> Alien Wood x3, stump visual, shrunken collider, Codex unlocked!
	var intact_r := (tree_node._col.shape as CylinderShape3D).radius
	for _k in range(3):
		scene.player.reset_to(tree_node.global_position + Vector3(1.15, 0.0, 0.0))
		await _wait_physics(3)
		scene.harvest_ctl.start_harvest(tree_node)
		await _wait_physics(48)
	var stump_r := (tree_node._col.shape as CylinderShape3D).radius
	_check(scene.state.bag.count("alien_wood") == 3
		and scene.state.res4j.node_charges_left("hn_start_tree_a", 3) == 0
		and not tree_node.enabled and stump_r < intact_r
		and scene.state.res4j.is_discovered("alien_wood"),
		"B2. Cutting tree yields Alien Wood x3, transitions to stump collider (%.2f->%.2f), unlocks Codex" % [intact_r, stump_r])

	# B3. Integer-ms respawn timer restores tree charges & intact collider!
	scene.state.res4j.tick_ms(65000, true)
	scene.harvest_ctl.sync_all_nodes()
	_check(scene.state.res4j.node_charges_left("hn_start_tree_a", 3) >= 1 and tree_node.enabled
		and (tree_node._col.shape as CylinderShape3D).radius == intact_r,
		"B3. Tree regenerates via integer-ms timer and restores intact collider")

	# B4. Mine basalt rock & harvest glowing flora
	scene.player.reset_to(rock_node.global_position + Vector3(1.2, 0.0, 0.0))
	await _wait_physics(3)
	scene.harvest_ctl.start_harvest(rock_node)
	await _wait_physics(52)
	scene.player.reset_to(flora_node.global_position + Vector3(1.0, 0.0, 0.0))
	await _wait_physics(3)
	scene.harvest_ctl.start_harvest(flora_node)
	await _wait_physics(38)
	_check(scene.state.bag.count("basalt_core") == 1 and scene.state.bag.count("bio_filament") == 1
		and scene.state.res4j.is_discovered("basalt_core") and scene.state.res4j.is_discovered("bio_filament"),
		"B4. Basalt outcrop mining & Bio Filament flora harvesting succeed and unlock Codex")

	scene.state.bag.slots = 3   # full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	# B5. Full bag safety preserves node charges!
	# Bag currently has 3 stacks (alien_wood, basalt_core, bio_filament) on 3-slot starter bag -> FULL for spore_dust!
	var spore_node: HarvestNode = scene.harvest_ctl.world_nodes["hn_start_spore_a"]
	var full_chk := scene.state.res4j.can_harvest_node("hn_start_spore_a", "spore_dust", 3, scene.state.bag)
	_check(not full_chk.ok and String(full_chk.reason).to_lower().contains("bag full")
		and scene.state.res4j.node_charges_left("hn_start_spore_a", 3) == 3,
		"B5. Full bag blocks harvest safely without deducting node charges")

	# B6. Tool tier gating: Tier 1 Mining CANNOT mine Tier 2 Cavern Prism!
	scene.state.deposit()
	var t1_prism := scene.state.res4j.can_harvest_node("hn_cave_prism_a", "cavern_prism", 3, scene.state.bag)
	_check(not t1_prism.ok and String(t1_prism.reason).contains("Tier 2")
		and scene.state.res4j.node_charges_left("hn_cave_prism_a", 3) == 3,
		"B6. Cavern Prism blocked with Tier 1 Mining Tool (%s)" % String(t1_prism.reason))

	# =========================================================================
	# C. World Distribution & Seeded Frontier Determinism + Clean Unload
	# =========================================================================
	var spec00_a := scene.state.frontier.generate_chunk_spec(0, 0)
	var spec00_b := scene.state.frontier.generate_chunk_spec(0, 0)
	var spec10 := scene.state.frontier.generate_chunk_spec(1, 0)
	var spec20 := scene.state.frontier.generate_chunk_spec(2, 0)
	_check(spec00_a.harvest_nodes.size() >= 2 and spec00_a.harvest_nodes.size() == spec00_b.harvest_nodes.size()
		and spec10.harvest_nodes.size() >= 2 and spec20.harvest_nodes.size() >= 2,
		"C1. Seeded Frontier generates deterministic biome harvest nodes across all 3 biomes (%d/%d/%d)" % [
			spec00_a.harvest_nodes.size(), spec10.harvest_nodes.size(), spec20.harvest_nodes.size()])

	var nodes_before_f := scene.get_tree().get_nodes_in_group("harvest_nodes").size()
	scene.player.reset_to(Vector3(40.0, 0.0, 5.0))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(10)
	var nodes_in_f := scene.get_tree().get_nodes_in_group("harvest_nodes").size()
	scene.player.reset_to(Vector3(0.0, 0.0, 4.0))
	await _wait_physics(10)
	var nodes_after_f := scene.get_tree().get_nodes_in_group("harvest_nodes").size()
	_check(nodes_in_f > nodes_before_f and nodes_after_f == nodes_before_f,
		"C2. Frontier HarvestNodes stream in (%d->%d) and unload cleanly to exact baseline (%d)" % [
			nodes_before_f, nodes_in_f, nodes_after_f])

	# =========================================================================
	# D. Creature Loot, Full-Bag Persistence & Zero Duplication
	# =========================================================================
	scene.player.reset_to(Vector3(40.0, 0.0, 5.0))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _wait_physics(10)
	var killed_body: WildlifeBody = null
	for k in scene.frontier_ctl.resident:
		for c: Dictionary in scene.frontier_ctl.resident[k].get("creatures", []):
			if is_instance_valid(c.node) and c.node is WildlifeBody and (c.node as WildlifeBody).is_alive():
				killed_body = c.node as WildlifeBody
				break
		if killed_body != null:
			break
	_check(killed_body != null, "D1. Located live Frontier wildlife (%s)" % (killed_body.display_name if killed_body else "none"))
	var lid := killed_body.stable_loot_id
	scene.player.click_orders.lock_target(killed_body)
	while killed_body.is_alive():
		killed_body.apply_shot(2)
	await _wait_physics(4)
	var drop_node: Interactable = scene.harvest_ctl.loot_nodes.get(lid, null)
	_check(not killed_body.is_alive() and killed_body.collision_layer == 0
		and not scene.player.click_orders.has_locked_target() and drop_node != null,
		"D2. Defeating wildlife clears lock, disables body, and spawns persistent loot pod (%s)" % lid)

	# Test full bag retains loot pod, then empty bag collects once & never duplicates!
	scene.state.bag.stacks.clear()
	scene.state.bag.slots = 3   # full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	scene.state.bag.add("alien_wood", 1)
	scene.state.bag.add("basalt_core", 1)
	scene.state.bag.add("bio_filament", 1)
	scene.harvest_ctl.interact(drop_node)
	var still_waiting := scene.harvest_ctl.loot_nodes.has(lid) and not bool(scene.state.res4j.loot_drops[lid].claimed)
	scene.state.deposit()
	scene.harvest_ctl.interact(drop_node)
	var collected_ok := not scene.harvest_ctl.loot_nodes.has(lid) and bool(scene.state.res4j.loot_drops[lid].claimed) \
		and scene.state.bag.count(String(scene.state.res4j.loot_drops[lid].item_id)) >= 1
	# Re-registering same loot_id must NOT duplicate or unclaim it
	scene.state.res4j.register_creature_loot(lid, killed_body.species_id, killed_body.global_position)
	var no_dup := bool(scene.state.res4j.loot_drops[lid].claimed) and not scene.harvest_ctl.loot_nodes.has(lid)
	_check(still_waiting and collected_ok and no_dup,
		"D3. Loot pod stays when bag full, collects cleanly when space opens, and cannot duplicate")

	# =========================================================================
	# F. Processing Machines (Material Processor, Alloy Furnace, Bio Reactor)
	# =========================================================================
	scene.player.reset_to(Vector3(4.5, 0.0, 4.0))
	await _wait_physics(8)
	# Keep-out check on Cave Mouth
	var cave_block := scene.state.outpost.validate_placement("alloy_furnace", Vector3(46.0, 0.0, -0.5), 0.0)
	_check(not cave_block.ok, "F1. Processing machine blocked on Cave Mouth keep-out zone (%s)" % String(cave_block.reason))

	# Stock materials to build Power Unit + Alloy Furnace + Material Processor + Bio Reactor
	scene.state.locker.add("alien_wood", 10)
	scene.state.locker.add("basalt_core", 10)
	scene.state.locker.add("bio_filament", 6)
	scene.state.locker.add("lumina_sap", 6)
	scene.state.locker.add("spore_dust", 6)
	scene.state.locker.add("ore_cyan", 10)
	scene.state.locker.add("battery", 2)

	var r_pu := scene.state.outpost.place_module("power_unit", Vector3(4.2, 0.0, 3.6), 0.0, scene.state.bag, scene.state.locker)
	# Phase 4M: nests are protected (1.0 m keep-out). The furnace stood at (6.2, 7.6), its edge 0.6 m from
	# the Crystal nest at (6.2, 6.4); moved 0.6 m north (still inside the Power Unit's 7.5 m radius).
	var r_af := scene.state.outpost.place_module("alloy_furnace", Vector3(6.2, 0.0, 8.2), 0.0, scene.state.bag, scene.state.locker)
	var r_mp := scene.state.outpost.place_module("material_processor", Vector3(3.8, 0.0, 7.6), 0.0, scene.state.bag, scene.state.locker)
	var r_br := scene.state.outpost.place_module("bio_reactor", Vector3(1.8, 0.0, 3.6), 0.0, scene.state.bag, scene.state.locker)
	scene.outpost_ctl.sync_all()
	_check(r_pu.ok and r_af.ok and r_mp.ok and r_br.ok,
		"F2. Built Power Unit + Alloy Furnace + Material Processor + Bio Reactor in Outpost")

	# Load Alloy Furnace without power -> pauses with status "no_power"
	var ld_af := scene.state.outpost.load_machine_input(String(r_af.id), scene.state.bag, scene.state.locker)
	scene.state.outpost.tick_ms(5000, true)
	var paused_no_pwr := String(scene.state.outpost.structures[String(r_af.id)].status) == "no_power" \
		and int(scene.state.outpost.structures[String(r_af.id)].output_units) == 0

	# Bio Reactor runs autonomously even with Power Unit empty -> produces Bio-Fuel Cell!
	var ld_br := scene.state.outpost.load_machine_input(String(r_br.id), scene.state.bag, scene.state.locker)
	scene.state.outpost.tick_ms(14500, true)
	scene.state.deposit()
	var col_br := scene.state.outpost.collect_machine_output(String(r_br.id), scene.state.bag, scene.state.res4j)
	_check(ld_af.ok and paused_no_pwr and ld_br.ok and col_br.ok and scene.state.bag.count("bio_fuel_cell") == 1,
		"F3. Alloy Furnace pauses without power; Bio Reactor produces Bio-Fuel Cell autonomously")

	# Fuel Power Unit with Bio-Fuel Cell (+90s) -> Alloy Furnace & Material Processor run & produce!
	var ld_mp := scene.state.outpost.load_machine_input(String(r_mp.id), scene.state.bag, scene.state.locker)
	# Remove battery from locker momentarily so insert_battery uses Bio-Fuel Cell (+90s)!
	var bat_n := scene.state.locker.count("battery")
	if bat_n > 0:
		scene.state.locker.remove({"battery": bat_n})
	var fuel_r := scene.state.outpost.insert_battery(String(r_pu.id), scene.state.bag, scene.state.locker)
	scene.state.outpost.tick_ms(16000, true)
	var col_af := scene.state.outpost.collect_machine_output(String(r_af.id), scene.state.bag, scene.state.res4j)
	var col_mp := scene.state.outpost.collect_machine_output(String(r_mp.id), scene.state.bag, scene.state.res4j)
	_check(ld_mp.ok and fuel_r.ok and String(fuel_r.fuel) == "bio_fuel_cell" and col_af.ok and col_mp.ok
		and scene.state.bag.count("refined_alloy") == 1 and scene.state.bag.count("treated_timber") == 1,
		"F4. Bio-Fuel Cell fuels Power Unit (+90s); Furnace produces Refined Alloy & Processor produces Treated Timber")

	# =========================================================================
	# E. UI Panels ([I], [O], [J]) & Atomic Tool Progression Crafting
	# =========================================================================
	scene.phase4j_ui.open_panel("inventory")
	await _wait_physics(3)
	var inv_open_blocks := scene.phase4j_ui.is_open() and scene.player.ui_modal_open
	scene.phase4j_ui.set_inv_filter("processed")
	scene.phase4j_ui.cycle_inv_sort()
	scene.phase4j_ui.open_panel("crafting")
	await _wait_physics(3)
	scene.phase4j_ui.select_craft_category("tools")
	# Attempt Tier 3 Plasma Extractor without Cavern Prism -> atomic fail (0 materials deducted)
	var alloy_before := scene.state.bag.count("refined_alloy") + scene.state.locker.count("refined_alloy")
	var t3_fail := scene.phase4j_ui.craft_recipe("craft_plasma_extractor")
	var alloy_after_fail := scene.state.bag.count("refined_alloy") + scene.state.locker.count("refined_alloy")
	_check(inv_open_blocks and t3_fail != "" and alloy_before == alloy_after_fail,
		"E1. Modal UI blocks world actions; failed craft is 100% atomic (0 materials lost)")

	# Craft Tier 2 Reinforced Mining Tool (needs 2 Refined Alloy + 2 Basalt Core + 2 Alien Wood)
	scene.state.locker.add("refined_alloy", 2)
	var t1_dur := scene.state.res4j.harvest_duration_ms("basalt_core")
	var t2_err := scene.phase4j_ui.craft_recipe("craft_reinforced_mining_tool")
	var t2_dur := scene.state.res4j.harvest_duration_ms("basalt_core")
	scene.phase4j_ui.open_panel("codex")
	await _wait_physics(3)
	scene.phase4j_ui.select_codex_item("refined_alloy")
	scene.phase4j_ui.close()
	await _wait_physics(3)
	_check(t2_err == "" and scene.state.res4j.tool_tier("mining") == 2 and t2_dur < t1_dur
		and not scene.player.ui_modal_open,
		"E2. Crafted Tier 2 Reinforced Mining Tool (faster %.0fms->%.0fms) & Codex UI opens/closes cleanly" % [t1_dur, t2_dur])

	# =========================================================================
	# H. End-to-End Cave Tier-2 Cavern Prism, Save, Reload & High-Tier Persistence
	# =========================================================================
	scene.state.deposit()
	scene.cave_ctl.enter_cave()
	await _wait_physics(8)
	var cave_prism: HarvestNode = scene.harvest_ctl.world_nodes["hn_cave_prism_a"]
	scene.player.reset_to(cave_prism.global_position + Vector3(1.1, 0.0, 0.0))
	await _wait_physics(4)
	var started_p := scene.harvest_ctl.start_harvest(cave_prism)
	await _wait_physics(45)
	_check(started_p and scene.state.bag.count("cavern_prism") == 1
		and scene.state.res4j.is_discovered("cavern_prism"),
		"H1. Entered Luminous Cavern & mined Tier-2 Cavern Prism with Reinforced Mining Tool")

	# Craft Tier 3 Plasma Extractor after depositing & adding crystal_fragment
	scene.state.locker.add("refined_alloy", 3)
	scene.state.locker.add("crystal_fragment", 3)
	scene.state.locker.add("cavern_prism", 1)
	var t3_err := scene.state.craft("craft_plasma_extractor")
	_check(t3_err == "" and scene.state.res4j.tool_tier("mining") == 3,
		"H2. Crafted Tier 3 Plasma Extractor (mining tier = 3)")

	# Save & Reload into live scene -> verify tools, Codex, Cavern Prism, Machines & Loot all persist!
	var saved := scene.save_game("manual")
	var codex_before := scene.state.res4j.discovered_count()
	var struct_before := scene.state.outpost.structures.size()
	var prism_bag_before := scene.state.bag.count("cavern_prism")
	var reloaded := scene.load_game()
	await _wait_physics(10)
	_check(saved and reloaded == SaveService.Status.OK
		and scene.state.res4j.tool_tier("mining") == 3
		and scene.state.res4j.discovered_count() == codex_before
		and scene.state.outpost.structures.size() == struct_before
		and scene.state.bag.count("cavern_prism") == prism_bag_before
		and scene.state.cave.in_cave,
		"H3. Save -> Reload preserves T3 tools, Codex (%d), Outpost machines (%d), Cavern Prism & cave layer" % [
			codex_before, struct_before])

	# Mine a second Cavern Prism AFTER reload to prove post-reload high-tier harvesting works!
	var prism_after_load: HarvestNode = scene.harvest_ctl.world_nodes["hn_cave_prism_a"]
	scene.player.reset_to(prism_after_load.global_position + Vector3(1.1, 0.0, 0.0))
	await _wait_physics(4)
	scene.harvest_ctl.start_harvest(prism_after_load)
	await _wait_physics(38)
	_check(scene.state.bag.count("cavern_prism") == prism_bag_before + 1,
		"H4. Post-reload Tier 3 harvesting extracts second Cavern Prism smoothly")

	print("PHASE 4J QA RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
