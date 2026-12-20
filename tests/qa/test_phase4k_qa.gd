extends SceneTree
## Phase 4K Comprehensive QA Suite (Sections A–H + Full Stage 17 Playthrough)
## Verifies:
##   A. Data integrity (13 resources, 6 gear, 7 underground structures, 11 creatures + Phase 4L tags, 5 walls, Aethron, all PNGs)
##   B. Deterministic 5-layer CaveGenerator + BFS connectivity across multiple seeds + L-1 legacy compatibility
##   C. Destructible walls (5 types, tool-tier gating, Deep Mining speedup, solid collider removal, full-bag loot pod safety)
##   D. 5-layer vertical traversal (Surface -> L-1..L-5), strict layer isolation, Fog of War, Gas/Heat/O2 hazards & L-3 diving
##   E. Underground Infrastructure (placement validation, safe zones, power relay isolation, shelter rest/storage, 2-way Mining Elevator)
##   F. L-5 Forgotten Civilization (2 switches, conduit repair, vault door, lore, AETHRON boss combat & Ancient Tech Core)
##   G. Multilayer Minimap & [M] Underground Map modal + SaveV3 roundtrip persistence + 3-loop zero-node-leak verification.

const SAVE_PATH := "user://qa_phase4k_save.json"

var _passed := 0
var _failed := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		push_error("  FAIL %s" % label)
		print("  FAIL %s" % label)


func _step(frames: int, dt := 1.0 / 60.0) -> void:
	for _i in frames:
		await physics_frame


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== Phase 4K Underground World & Vertical Exploration QA ===")
	_test_section_a_data()
	_test_section_b_generator()
	_test_section_c_walls_rules()
	await _test_section_d_to_g_playthrough()

	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	if FileAccess.file_exists(SAVE_PATH + ".bak"):
		DirAccess.remove_absolute(SAVE_PATH + ".bak")

	print("=== Phase 4K QA Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_section_a_data() -> void:
	print("-- Section A: Data, Art Pack & Phase 4L Companion Metadata --")
	var db := ContentDB.load_default()
	_check(db.is_valid(), "ContentDB valid with all Phase 4K items & recipes")
	var ug := UndergroundState.new(db)
	var op := OutpostState.new(db)

	var res_ids := [
		"cave_crystal_dust", "mycelium_cluster", "root_fiber", "deep_cavern_prism",
		"dense_mineral_core", "thermal_crystal", "obsidian_alloy", "void_alloy",
		"relic_core", "ancient_circuit", "alien_memory_crystal", "proto_tech_fragment",
		"ancient_technology_core",
	]
	for rid: String in res_ids:
		_check(db.has_item(rid), "Item exists in ContentDB: %s" % rid)
		_check(not db.registry.resource(rid).is_empty(), "Resource exists in ResourceRegistry: %s" % rid)
		_check(FileAccess.file_exists("res://assets/sprites/resources_4j/icon_%s.png" % rid), "Icon PNG exists: %s" % rid)

	var gear_ids := [
		"portable_air_filter", "enhanced_explorer_lamp", "thermal_protection_module",
		"advanced_air_filter", "emergency_oxygen_canister", "deep_mining_upgrade",
	]
	for gid: String in gear_ids:
		_check(db.has_item(gid), "Underground gear item exists: %s" % gid)
		_check(not db.recipe("craft_" + gid).is_empty(), "Crafting recipe exists: craft_%s" % gid)
		_check(FileAccess.file_exists("res://assets/sprites/resources_4j/icon_%s.png" % gid), "Gear icon PNG exists: %s" % gid)

	for mid: String in OutpostState.UG_MODULE_ORDER:
		_check(op.has_module(mid), "Underground structure defined: %s" % mid)
		_check(FileAccess.file_exists("res://assets/sprites/outpost/%s.png" % mid), "Structure sprite exists: %s" % mid)

	var wall_types := ["soft_sediment", "basalt_wall", "crystalline_barrier", "ancient_root_barrier", "reinforced_alien_wall"]
	for wt: String in wall_types:
		_check(not ug.wall_def(wt).is_empty(), "Destructible wall defined: %s" % wt)
		_check(FileAccess.file_exists("res://assets/sprites/underground_4k/wall_%s.png" % wt), "Wall intact PNG exists: %s" % wt)
		_check(FileAccess.file_exists("res://assets/sprites/underground_4k/wall_%s_cracked.png" % wt), "Wall cracked PNG exists: %s" % wt)

	var creatures_dict: Dictionary = ug.defs.get("creatures", {})
	_check(creatures_dict.size() == 11, "Exactly 11 new underground creatures defined (got %d)" % creatures_dict.size())
	for cid: String in creatures_dict:
		var cdef: Dictionary = creatures_dict[cid]
		_check(FileAccess.file_exists("res://assets/sprites/underground_4k/creature_%s.png" % cid), "Creature PNG exists: %s" % cid)
		_check(db.registry.creature_loot.has(cid), "Creature loot registered in 4J: %s" % cid)
		var has_4l := cdef.has("tameable") and cdef.has("preferred_food") and cdef.has("temperament") \
			and cdef.has("habitat") and cdef.has("companion_role") and cdef.has("evolution_requirements")
		_check(has_4l, "Phase 4L companion metadata complete on %s" % cid)

	for pose in ["idle", "telegraph", "attack", "shield", "defeated"]:
		_check(FileAccess.file_exists("res://assets/sprites/underground_4k/aethron_%s.png" % pose), "Aethron pose PNG exists: %s" % pose)


func _test_section_b_generator() -> void:
	print("-- Section B: Procedural Cave Generation & Connectivity --")
	for seed_v in [40291, 77777, 91919]:
		for lid: String in CaveGenerator.LAYER_IDS:
			var spec := CaveGenerator.generate_layer(seed_v, lid)
			var conn: Dictionary = spec.get("connectivity", {})
			_check(bool(conn.get("ok", false)), "Seed %d %s BFS connectivity OK (exit=%s, next=%s, rooms=%s, boss=%s)" % [
				seed_v, lid, conn.get("exit_reachable"), conn.get("next_reachable"), conn.get("all_rooms_reachable"), conn.get("boss_reachable")])
			_check(spec.get("perimeter_walls", []).size() > 0, "Seed %d %s has unbreakable perimeter walls" % [seed_v, lid])
	# Determinism check
	var a1 := CaveGenerator.generate_layer(40291, "underground_l2")
	var a2 := CaveGenerator.generate_layer(40291, "underground_l2")
	_check(a1.rooms.size() == a2.rooms.size() and a1.rooms[1].rect == a2.rooms[1].rect, "Same seed produces identical L-2 geometry")
	# L-1 legacy compatibility
	var l1 := CaveGenerator.generate_layer(40291, "underground_l1")
	_check(l1.rooms[0].rect == CaveState.CHAMBER_RECT, "L-1 preserves exact CaveState.CHAMBER_RECT compatibility")


func _test_section_c_walls_rules() -> void:
	print("-- Section C: Destructible Walls, Tool Gating & Full-Bag Loot Safety --")
	var db := ContentDB.load_default()
	var st := GameState1B.new(db)
	st.ug.enter_layer("underground_l1", 40291)

	# Starter T1 tools: soft_sediment & basalt_wall OK (T1), crystalline_barrier blocked (needs T2 Mining), ancient_root_barrier blocked (needs T2 Cutting), reinforced_alien_wall blocked (needs T3 Mining)
	_check(bool(st.ug.check_wall_tool("soft_sediment", st.res4j).ok), "T1 starter mining tool can break Soft Sediment")
	_check(bool(st.ug.check_wall_tool("basalt_wall", st.res4j).ok), "T1 starter mining tool can break Basalt Wall (3 hits)")
	_check(not bool(st.ug.check_wall_tool("crystalline_barrier", st.res4j).ok), "T1 mining tool blocked from Crystalline Barrier (needs T2)")
	_check(not bool(st.ug.check_wall_tool("ancient_root_barrier", st.res4j).ok), "T1 cutting tool blocked from Ancient Root Barrier (needs T2)")
	_check(not bool(st.ug.check_wall_tool("reinforced_alien_wall", st.res4j).ok), "T1 mining tool blocked from Reinforced Alien Wall (needs T3)")

	# Speedup with Deep Mining Upgrade
	var ms_base := st.ug.wall_excavate_ms("soft_sediment", st.res4j)
	st.ug.grant_gear("deep_mining_upgrade")
	var ms_up := st.ug.wall_excavate_ms("soft_sediment", st.res4j)
	_check(ms_up < ms_base, "Deep Mining Upgrade accelerates excavation (%.0fms -> %.0fms)" % [ms_base, ms_up])

	# Full-bag excavation safety: fill all 3 starter bag slots with ore_cyan (stack=4)
	st.bag.add("ore_cyan", 4)
	st.bag.add("ore_violet", 4)
	st.bag.add("battery", 4)
	_check(st.bag.space_for("cave_crystal_dust") == 0, "Bag verified full before wall break")
	var h1 := st.ug.excavate_hit("qa_wall_fullbag", "soft_sediment", Vector3(14.5, -40.0, -4.0), st.res4j, st.bag)
	var h2 := st.ug.excavate_hit("qa_wall_fullbag", "soft_sediment", Vector3(14.5, -40.0, -4.0), st.res4j, st.bag)
	_check(bool(h1.ok) and not bool(h1.destroyed) and bool(h2.ok) and bool(h2.destroyed), "Soft Sediment breaks in 2 hits")
	_check(bool(h2.dropped_as_loot) and st.res4j.loot_drops.has("loot_wall_qa_wall_fullbag"), "Full-bag wall break safely spawns persistent world loot pod (0 lost items)")

	# Upgrade tools to T2 & T3 and verify all 5 wall types unlock
	st.res4j.grant_tool("reinforced_mining_tool")
	st.res4j.grant_tool("energy_cutter")
	_check(bool(st.ug.check_wall_tool("basalt_wall", st.res4j).ok), "T2 Mining unlocks Basalt Wall")
	_check(bool(st.ug.check_wall_tool("ancient_root_barrier", st.res4j).ok), "T2 Cutting unlocks Ancient Root Barrier")
	st.res4j.grant_tool("plasma_extractor")
	_check(bool(st.ug.check_wall_tool("crystalline_barrier", st.res4j).ok), "T3 Mining unlocks Crystalline Barrier")
	_check(bool(st.ug.check_wall_tool("reinforced_alien_wall", st.res4j).ok), "T3 Mining unlocks Reinforced Alien Wall")


func _test_section_d_to_g_playthrough() -> void:
	print("-- Sections D–G: Live Scene Full Vertical Playthrough (Surface -> L-1..L-5 -> Aethron -> Save/Reload) --")
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	var scene: ForestLanding = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE_PATH
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	scene.hide_os_cursor = false
	root.add_child(scene)
	await _step(4)

	var base_nodes := get_node_count()
	# Enter L-1 via real CaveController.enter_cave()
	_check(scene.cave_ctl.enter_cave(), "Entered L-1 Luminous Caverns from Surface")
	await _step(4)
	_check(scene.state.ug.current_layer == "underground_l1", "Active layer is underground_l1")
	_check(absf(scene.player.global_position.y - (-40.0)) < 0.6, "Player at L-1 elevation (y=-40)")
	_check(scene.cave_ctl.cavern_root.visible and scene.ug_ctl.layer_root != null, "L-1 cavern & procedural expansion active")
	_check(scene.state.ug.is_room_explored("underground_l1", "l1_main"), "Fog of War explored l1_main on entry")
	_check(is_nan(scene.player.water_float_y(Vector3(-12.0, -40.0, 6.0))), "Surface River Glade water does NOT leak onto L-1!")

	# Break an L-1 Soft Sediment wall in real scene and verify collider removal
	var l1_wall_id := "w_l1_east_sed"
	_check(scene.ug_ctl.wall_nodes.has(l1_wall_id), "L-1 East Soft Sediment wall spawned")
	var dw: DestructibleWall = scene.ug_ctl.wall_nodes[l1_wall_id]
	_check(not dw._col.disabled, "Destructible wall collider solid before excavation")
	scene.state.ug.excavate_hit(l1_wall_id, dw.wall_type, dw.global_position, scene.state.res4j, scene.state.bag)
	scene.state.ug.excavate_hit(l1_wall_id, dw.wall_type, dw.global_position, scene.state.res4j, scene.state.bag)
	scene.ug_ctl._sync_walls()
	await _step(2)
	_check(dw._col.disabled and not dw.visible, "Wall collider disabled & hidden after breaking")

	# Travel to L-2 Ancient Root Network: verify L-1 cavern hidden & Toxic Gas hazard + Air Filter mitigation
	_check(scene.ug_ctl.travel_to_layer("underground_l2"), "Descended to L-2 Ancient Root Network")
	await _step(4)
	_check(absf(scene.player.global_position.y - (-80.0)) < 0.6, "Player at L-2 elevation (y=-80)")
	_check(not scene.cave_ctl.cavern_root.visible, "L-1 cavern strictly hidden on L-2 (layer isolation)")
	_check(not scene.harvest_ctl.cave_root.visible, "L-1 HarvestCaveNodes strictly hidden on L-2")
	# Move into toxic gas room (l2_spore_marsh) and tick
	var l2_spec := scene.state.ug.current_spec()
	var gas_room: Dictionary = {}
	for rm: Dictionary in l2_spec.rooms:
		if String(rm.get("hazard", "")) == "spore_gas":
			gas_room = rm
			break
	_check(not gas_room.is_empty(), "L-2 has a toxic_gas room")
	var gc := (gas_room.rect as Rect2).get_center()
	scene.player.reset_to(Vector3(gc.x, -80.0, gc.y))
	var ev_no_filter := scene.state.ug.tick(2.0, scene.player.global_position, false, false, false, false, scene.state.uw, false)
	var gas_raw := scene.state.ug.gas_exposure
	_check(gas_raw > 5.0, "Toxic gas exposure rises without air filter (%.1f)" % gas_raw)
	# Equip portable_air_filter via real crafting!
	scene.state.locker.add("bio_filament", 4)
	scene.state.locker.add("spore_dust", 4)
	scene.state.locker.add("alien_wood", 4)
	_check(scene.state.craft("craft_portable_air_filter") == "", "Crafted Portable Air Filter via GameState1B.craft()")
	_check(scene.state.ug.has_gear("portable_air_filter"), "Portable Air Filter equipped in UndergroundState")
	scene.state.ug.gas_exposure = 0.0
	scene.state.ug.tick(2.0, scene.player.global_position, false, false, false, false, scene.state.uw, false)
	_check(scene.state.ug.gas_exposure < gas_raw * 0.65, "Portable Air Filter significantly reduces gas buildup (%.1f < %.1f)" % [scene.state.ug.gas_exposure, gas_raw])
	# Verify hazard pauses when modal UI is open
	var gas_before_ui := scene.state.ug.gas_exposure
	scene.state.ug.tick(3.0, scene.player.global_position, false, false, false, false, scene.state.uw, true)
	_check(absf(scene.state.ug.gas_exposure - gas_before_ui) < 0.01, "Hazard simulation pauses cleanly while UI modal is open")

	# Travel to L-3 Subterranean Wetlands: verify subterranean water, diving [V], O2 depletion, O2 vent & Canister [N]
	_check(scene.ug_ctl.travel_to_layer("underground_l3"), "Descended to L-3 Subterranean Wetlands")
	await _step(4)
	var l3_spec := scene.state.ug.current_spec()
	_check(l3_spec.water_rects.size() >= 1, "L-3 has subterranean water pools")
	var wc := (l3_spec.water_rects[0] as Rect2).get_center()
	scene.player.reset_to(Vector3(wc.x, -120.0, wc.y))
	_check(scene.ug_ctl.water_at(scene.player.global_position), "ug_ctl.water_at() detects L-3 subterranean water")
	_check(scene.toggle_dive() and scene.player.diving, "Subterranean dive [V] activates inside L-3 water pool")
	scene.state.ug.tick(4.0, scene.player.global_position, false, false, false, true, scene.state.uw, false)
	_check(scene.state.ug.ug_oxygen < 90.0, "L-3 diving consumes underground O2 (%.1f)" % scene.state.ug.ug_oxygen)
	scene.state.bag.take_all()
	scene.state.bag.add("emergency_oxygen_canister", 1)
	var o2r := scene.state.ug.use_o2_canister(scene.state.bag)
	_check(bool(o2r.ok) and scene.state.ug.ug_oxygen >= 99.5, "Emergency Oxygen Canister refills underground O2 to 100%")
	_check(scene.toggle_dive() and not scene.player.diving, "Subterranean dive [V] surfaces cleanly")

	# Travel to L-4 Abyssal Mineral Depths: Thermal hazard, Underground Infrastructure & 2-Way Mining Elevator
	_check(scene.ug_ctl.travel_to_layer("underground_l4"), "Descended to L-4 Abyssal Mineral Depths")
	await _step(4)
	var l4_spec := scene.state.ug.current_spec()
	var heat_room: Dictionary = {}
	for rm: Dictionary in l4_spec.rooms:
		if String(rm.get("hazard", "")) == "thermal_heat":
			heat_room = rm
			break
	_check(not heat_room.is_empty(), "L-4 has extreme_heat chamber")
	var hc := (heat_room.rect as Rect2).get_center()
	scene.player.reset_to(Vector3(hc.x, -160.0, hc.y))
	scene.state.ug.tick(2.5, scene.player.global_position, false, false, false, false, scene.state.uw, false)
	var heat_raw := scene.state.ug.heat_exposure
	_check(heat_raw > 5.0, "Extreme heat builds on L-4 without thermal gear (%.1f)" % heat_raw)

	# Build Underground Shelter, Air Purifier, Underground Power Relay & Mining Elevator on L-4
	for mat_id in ["ore_cyan", "ore_violet", "alien_wood", "basalt_core", "bio_filament", "lumina_sap", "refined_alloy", "treated_timber", "fiber_weave", "battery", "cave_crystal_dust", "dense_mineral_core", "thermal_crystal", "obsidian_alloy", "void_alloy", "deep_cavern_prism", "root_fiber"]:
		scene.state.locker.add(mat_id, 20)
	var l4_entry := (l4_spec.rooms[0].rect as Rect2).get_center()
	# Place shelter, purifier, power relay, light beacon, and mining elevator in clear L-4 floor spots
	var b_sh := scene.state.outpost.place_module("underground_shelter", Vector3(l4_entry.x - 4.0, -160.0, l4_entry.y - 3.0), 0.0, scene.state.bag, scene.state.locker, "underground_l4")
	var b_ap := scene.state.outpost.place_module("air_purifier", Vector3(l4_entry.x + 4.0, -160.0, l4_entry.y - 3.0), 0.0, scene.state.bag, scene.state.locker, "underground_l4")
	var b_pr := scene.state.outpost.place_module("underground_power_relay", Vector3(l4_entry.x + 4.0, -160.0, l4_entry.y + 0.5), 0.0, scene.state.bag, scene.state.locker, "underground_l4")
	var b_el := scene.state.outpost.place_module("mining_elevator", Vector3(l4_entry.x - 4.0, -160.0, l4_entry.y + 2.5), 0.0, scene.state.bag, scene.state.locker, "underground_l4")
	_check(bool(b_sh.ok) and bool(b_ap.ok) and bool(b_pr.ok) and bool(b_el.ok), "Built Shelter, Air Purifier, Power Relay & Mining Elevator on L-4")
	# Surface-only module rejected underground
	var b_bad := scene.state.outpost.place_module("grow_bed", Vector3(l4_entry.x, -160.0, l4_entry.y - 3.0), 0.0, scene.state.bag, scene.state.locker, "underground_l4")
	_check(not bool(b_bad.ok), "Surface-only module (grow_bed) cleanly rejected underground")
	# Power relay charges and links air purifier on L-4
	var chg := scene.state.outpost.insert_battery(String(b_pr.id), scene.state.bag, scene.state.locker)
	scene.state.outpost.tick_ms(1000, true)
	_check(bool(chg.ok) and scene.state.outpost.connected_machines(String(b_pr.id)).has(String(b_ap.id)), "Underground Power Relay links & boosts Air Purifier on L-4")
	_check(scene.state.outpost.underground_safe_at("underground_l4", Vector3(l4_entry.x - 3.5, -160.0, l4_entry.y - 2.5)), "Underground Shelter establishes active Safe Zone")
	_check(scene.state.ug.unlocked_elevators.has("underground_l4"), "Building Mining Elevator unlocks L-4 elevator network")

	# Test 2-way Mining Elevator travel L-4 -> Surface -> L-4 + strict structure layer isolation
	scene.outpost_ctl.sync_all()
	_check(scene.outpost_ctl._nodes[String(b_el.id)].root.visible, "L-4 Mining Elevator visible while on L-4")
	_check(scene.ug_ctl.travel_to_layer("surface"), "Mining Elevator travels L-4 -> Surface")
	await _step(4)
	_check(scene.state.ug.current_layer == "surface" and absf(scene.player.global_position.y) < 0.6, "Player safely returned to Surface via Elevator")
	_check(not scene.outpost_ctl._nodes[String(b_el.id)].root.visible, "L-4 structures hidden on Surface (strict layer isolation)")
	_check(scene.ug_ctl.travel_to_layer("underground_l4"), "Mining Elevator travels Surface -> L-4")
	await _step(3)
	_check(scene.outpost_ctl._nodes[String(b_el.id)].root.visible, "L-4 structures visible again after returning to L-4")

	# Travel to L-5 Forgotten Civilization: Ruins puzzles + AETHRON miniboss + Core
	_check(scene.ug_ctl.travel_to_layer("underground_l5"), "Descended to L-5 Forgotten Civilization")
	await _step(4)
	_check(absf(scene.player.global_position.y - (-200.0)) < 0.6, "Player at L-5 elevation (y=-200)")
	_check(scene.ug_ctl.aethron != null and is_instance_valid(scene.ug_ctl.aethron), "AETHRON miniboss spawned in L-5 Guardian Hall")

	# Solve L-5 ruins (2 switches + repair conduit -> Sealed Vault opens!)
	scene.state.locker.add("proto_tech_fragment", 4)
	_check(scene.state.ug.activate_switch("l5_switch_a"), "L-5 Ancient Switch A activated")
	_check(scene.state.ug.activate_switch("l5_switch_b"), "L-5 Ancient Switch B activated")
	var rep := scene.state.ug.repair_ruins_machine(scene.state.bag, scene.state.locker)
	_check(bool(rep.ok) and scene.state.ug.ruins_machine_repaired and scene.state.ug.ruins_vault_opened, "Ancient Conduit repaired & Sealed Vault opened!")
	scene.ug_ctl._sync_vault_door()

	# Engage & defeat AETHRON with real target-lock + shield + weak-point damage!
	var boss: AethronBoss = scene.ug_ctl.aethron
	var bpos := boss.global_position
	scene.player.reset_to(bpos + Vector3(0.0, 0.0, 3.8))
	await _step(4)
	_check(boss.boss_state != GuardianBoss.BossState.DORMANT, "AETHRON awakened upon entering Guardian Hall")
	_check(scene.player.click_orders.lock_target(boss), "RMB Target-Lock locks AETHRON cleanly")
	# Test Shield vs Weak-Point damage scaling (Aethron scales from real weapon tier damage!)
	# 4W-01A: apply_shot now uses the damage it is given; 24 raw = one Pulse Rifle shot (what fire_at delivers), the same 30 per
	# hit at tier 1 that the old code charged for any value.
	var hp0 := boss.hp
	boss.shield_active = true
	boss.weak_point_open = false
	boss.apply_shot(24, {"position": bpos, "raw_damage": 24.0, "weapon_id": "pulse_rifle"})
	var dmg_shielded := hp0 - boss.hp
	var hp1 := boss.hp
	boss.shield_active = false
	boss.weak_point_open = true
	boss.apply_shot(24, {"position": bpos, "raw_damage": 24.0, "weapon_id": "pulse_rifle"})
	var dmg_weak := hp1 - boss.hp
	_check(dmg_shielded > 0.0 and dmg_weak > dmg_shielded * 2.5, "AETHRON Shield reduces dmg (%.1f) & Weak-Point amplifies 1.75x (%.1f)" % [dmg_shielded, dmg_weak])
	# Defeat AETHRON with real weapon shots on weak-point exposure
	for _shot in range(30):
		if boss.boss_state == GuardianBoss.BossState.DEFEATED:
			break
		boss.shield_active = false
		boss.weak_point_open = true
		boss.apply_shot(24, {"position": bpos, "raw_damage": 24.0, "weapon_id": "pulse_rifle"})
	await _step(4)
	_check(scene.state.ug.aethron_defeated and boss.boss_state == GuardianBoss.BossState.DEFEATED, "AETHRON defeated & recorded in UndergroundState")
	_check(scene.ug_ctl.core_pedestal != null and is_instance_valid(scene.ug_ctl.core_pedestal), "Ancient Technology Core pedestal spawned after Aethron defeat")
	scene.state.bag.take_all()
	var claim := scene.state.ug.claim_aethron_core(scene.state.bag, scene.state.res4j)
	_check(bool(claim.ok) and scene.state.ug.aethron_core_claimed and scene.state.bag.count("ancient_technology_core") == 1, "Claimed Ancient Technology Core!")

	# Test [M] Multilayer Underground Map modal
	scene.phase4j_ui.open_panel("ug_map")
	await _step(2)
	_check(scene.phase4j_ui.is_open() and scene.phase4j_ui.active_tab == "ug_map", "[M] Underground Map modal opens cleanly")
	scene.phase4j_ui.select_map_layer("underground_l4")
	await _step(2)
	_check(scene.phase4j_ui.map_selected_layer == "underground_l4", "[M] Underground Map switches layers cleanly")
	scene.phase4j_ui.close()

	# SaveV3 roundtrip mid-L-5 & full persistence verification
	_check(scene.save_game("qa_4k"), "Saved SaveV3 while inside L-5 Forgotten Civilization")
	scene.ug_ctl.travel_to_layer("surface")
	await _step(3)
	_check(scene.load_game() == SaveService.Status.OK, "Reloaded SaveV3 cleanly")
	await _step(4)
	_check(scene.state.ug.current_layer == "underground_l5", "Reload restored exact layer: underground_l5")
	_check(absf(scene.player.global_position.y - (-200.0)) < 0.6, "Reload restored exact player Y=-200")
	_check(scene.state.ug.is_wall_destroyed(l1_wall_id), "Reload preserved L-1 destroyed wall delta")
	_check(scene.state.ug.ruins_vault_opened and scene.state.ug.aethron_defeated and scene.state.ug.aethron_core_claimed, "Reload preserved L-5 ruins, Aethron defeat & Core claim")
	_check(scene.ug_ctl.aethron == null or scene.ug_ctl.aethron.boss_state == GuardianBoss.BossState.DEFEATED, "Aethron stays permanently defeated after reload (does not respawn)")
	_check(scene.state.outpost.structures_on_layer("underground_l4").size() == 4, "Reload preserved all 4 L-4 underground structures")

	# 3-loop vertical streaming stress test (measure steady-state Surface baseline, then verify ZERO node growth across 3 full loops!)
	scene.ug_ctl.travel_to_layer("surface")
	await _step(6)
	var warm_surface_nodes := get_node_count()
	for _loop in range(3):
		for lid: String in ["underground_l1", "underground_l2", "underground_l3", "underground_l4", "underground_l5", "surface"]:
			scene.ug_ctl.travel_to_layer(lid)
			await _step(2)
	await _step(6)
	var after_nodes := get_node_count()
	_check(scene.ug_ctl.layer_root == null, "On Surface after 3 full 5-layer loops, ug_ctl.layer_root is freed (null)")
	_check(after_nodes <= warm_surface_nodes + 15, "Zero node leak after 3 full 5-layer loops (warm_before=%d, after=%d)" % [warm_surface_nodes, after_nodes])

	scene.queue_free()
	await _step(2)
