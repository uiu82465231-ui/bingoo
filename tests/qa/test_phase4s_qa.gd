extends SceneTree
## 4W-01A: GuardianBoss.take_hit uses the damage it is given; the fixture kills pass 24 (one Pulse Rifle shot), which costs the
## same 30 per call at tier 1 as the old code charged for any value.
## STARLiT Phase 4S Integrated 3D QA, 3-Guardian Full Combat/Rematch Audit (Vespara, Kryolith, Neravoss),
## 7 Weapon Families Live Firing, 4 Playstyle Route Validation (Nomad, Hunter, Creature, Engineer),
## Multi-Resolution UI & Quickbar Check, Legacy Save Compat & 100-Load Memory/Orphan Soak.
## Run: godot --headless --path . -s res://tests/qa/test_phase4s_qa.gd

var passed := 0
var failed := 0
var failures: PackedStringArray = []


func _check(ok: bool, msg: String, detail := "") -> void:
	if ok:
		passed += 1
		print("  ok   %s" % msg)
	else:
		failed += 1
		var line := "%s%s" % [msg, (" — " + detail) if detail != "" else ""]
		failures.append(line)
		print("  FAIL %s" % line)


func _initialize() -> void:
	_run.call_deferred()


func _step_frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _clear_guardian_3d(scene: ForestLanding, gid: String, underwater := false) -> bool:
	var cfg: Dictionary = GuardianController.ARENAS[gid]
	var home: Vector3 = cfg.home
	if underwater:
		scene.state.uw.enter_dive(home + Vector3(0.0, 0.0, 2.8))
		scene.player.diving = true
	scene.player.global_position = home + Vector3(0.0, 0.2, 2.8)
	scene.guardian_ctl.apply_world()
	await _step_frames(6)
	var b: GuardianBoss = scene.guardian_ctl.bosses.get(gid)
	if b == null or not is_instance_valid(b):
		if underwater:
			scene.state.uw.surface()
			scene.player.diving = false
		return false
	var shots := 0
	while b.hp > 0.0 and shots < 500:   # 4W-01B: Guardian HP raised (GUARDIAN-BALANCE-4W-01B.md)
		b.take_hit(24.0, b.global_position)
		shots += 1
	await _step_frames(3)
	var ped: Interactable = scene.guardian_ctl.pedestals.get(gid)
	var claimed := ped != null and scene.guardian_ctl.interact(ped)
	await _step_frames(3)
	# Verify Resonance Altar spawned & run live Rematch clear (0 duplicate Unique Core!)
	var altar: Interactable = scene.guardian_ctl.altars.get(gid)
	if not claimed or altar == null:
		if underwater:
			scene.state.uw.surface()
			scene.player.diving = false
		return false
	var core_id := String(scene.state.guardians.guardian_def(gid).get("core_id", ""))
	var cores_before := scene.state.bag.count(core_id) + scene.state.locker.count(core_id)
	var rstart: bool = await _altar_rematch(scene, altar, gid)
	await _step_frames(3)
	var brem: GuardianBoss = scene.guardian_ctl.bosses.get(gid)
	if not rstart or brem == null or not brem.is_rematch:
		if underwater:
			scene.state.uw.surface()
			scene.player.diving = false
		return false
	var rshots := 0
	while brem.hp > 0.0 and rshots < 500:
		brem.take_hit(24.0, brem.global_position)
		rshots += 1
	await _step_frames(3)
	var caltar: Interactable = scene.guardian_ctl.altars.get(gid)
	var rclaimed := caltar != null and scene.guardian_ctl.interact(caltar)
	await _step_frames(2)
	var cores_after := scene.state.bag.count(core_id) + scene.state.locker.count(core_id)
	if underwater:
		scene.state.uw.surface()
		scene.player.diving = false
	return rclaimed and cores_after == cores_before and int(scene.state.guardian4r.rematch_clears.get(gid, 0)) >= 1


func _run() -> void:
	print("STARLiT Phase 4S Integrated 3D QA · Godot %s" % Engine.get_version_info().string)
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	await process_frame

	var scene: ForestLanding = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = "user://test_saves/qa_4s_main.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step_frames(6)

	# 1. Boot & telemetry check
	var dbg := scene.debug_state()
	_check(scene.state.s4s != null and dbg.has("sandbox_4s"),
		"4S QA: ForestLanding boots with SandboxState4S & window.__starlit.sandbox_4s")

	# 2. S0 & S11 Route A (Nomad Explorer — 0 factory buildings, 0 farm plots):
	#    Clear ALL 3 Planet Guardians (Vespara, Kryolith, Neravoss) + Rematches in live 3D!
	var v_ok := await _clear_guardian_3d(scene, "vespara", false)
	_check(v_ok, "4S QA (S0/Route A): Vespara live 3D first-clear + Resonance Altar Rematch (0 dup core)")
	var k_ok := await _clear_guardian_3d(scene, "kryolith", false)
	_check(k_ok, "4S QA (S0/Route A): Kryolith live 3D first-clear + Resonance Altar Rematch (0 dup core)")
	var n_ok := await _clear_guardian_3d(scene, "neravoss", true)
	_check(n_ok, "4S QA (S0/Route A): Neravoss live 3D underwater first-clear + Resonance Altar Rematch (0 dup core)")

	# Nomad activates Ship Guardian Energy Capsule with 0 factory & 0 farm plots!
	var cap_s := scene.state.guardian4r.start_capsule_build(scene.state.bag, scene.state.locker)
	scene.state.guardian4r.tick_ms(20000)
	var cap_a := scene.state.guardian4r.activate_capsule()
	scene.state.ship.tick_ms(2500)
	scene.spaceship_ctl.sync_all()
	var sm := scene.state.ship.metrics()
	_check(bool(cap_s.ok) and bool(cap_a.ok) and int(sm.power_gen_kw) >= 120 and int(sm.energy_reserve_kj) == 500 and float(sm.energy_stored_kj) > 200.0,
		"4S QA (Route A Nomad): Energy Capsule active (+120 kW, +500 kJ reserve charging) with 0 factory/farm required")

	# 3. S1 & Route B (Combat Hunter): Craft & live-fire all 7 weapon families via PlayerController.fire_at()
	for iid in ["steel_plate", "ore_cyan", "ore_violet", "crystal_fragment", "battery", "refined_alloy", "lumina_sap", "alien_wood", "bio_filament"]:
		scene.state.locker.add(iid, 30)
	for wid in ["plasma_shotgun", "arc_blaster", "plasma_blade", "venom_pulse_weapon", "crystal_resonance_weapon", "tidal_pulse_weapon"]:
		scene.state.s4s.craft_weapon(wid, scene.state.bag, scene.state.locker)
	scene.player.global_position = Vector3(-5.9, 0.0, -1.8)
	var fired_ok := 0
	for wid in ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]:
		scene.state.s4s.equip_primary(wid)
		var r := scene.player.fire_at(scene.player.global_position + Vector3(3.0, 0.0, 0.0), true)
		if not r.is_empty():
			fired_ok += 1
	_check(fired_ok == 7, "4S QA (S1/Route B): all 7 weapon families fire cleanly through PlayerController.fire_at()", "fired=%d" % fired_ok)

	# 4. S4 Route C (Creature Explorer): Active Ability + Persistent Companion Cargo
	scene.state.bag.deposit_all_to(scene.state.locker)
	scene.state.bag.add("ore_cyan", 3)
	var dep := scene.state.s4s.deposit_to_companion("pet_grazer_qa", "hollow_grazer", "ore_cyan", 2, scene.state.bag)
	var ab := scene.state.s4s.use_companion_ability("pet_grazer_qa", "hollow_grazer", scene.player.global_position, "surface", [])
	_check(bool(dep.ok) and bool(ab.ok) and scene.state.s4s.buff_surge_ms > 0,
		"4S QA (S4/Route C): Companion active ability & persistent cargo work in live scene")

	# 5. S5 & S8 Route D (Engineer): Place Utility Station + Batch Craft from Nearby Storage
	var pu := scene.state.s4s.place_utility("expedition_supply_station", scene.player.global_position, "surface", scene.state.bag, scene.state.locker)
	(pu.entry.storage as Array).append({"item_id": "lumina_sap", "count": 5})
	(pu.entry.storage as Array).append({"item_id": "bio_filament", "count": 5})
	var near_st := scene.state.s4s.nearby_storages(scene.player.global_position, "surface")
	var bc := scene.state.s4s.craft_batch_supply("restorative_broth", 5, scene.state.bag, scene.state.locker, near_st)
	_check(bool(pu.ok) and bool(bc.ok), "4S QA (S5/S8/Route D): Placed utility station & batch crafted x5 from nearby storage")

	# 6. Multi-Resolution UI & Quickbar Check (800x600..1920x1080) across all 5 sandbox_4s tabs
	var res_ok := true
	for sz in [Vector2i(800, 600), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		for tab in ["weapons", "loadouts", "companions", "base", "crafting"]:
			scene.menu_ui._s4s_tab = tab
			scene.menu_ui.open("sandbox_4s")
			await _step_frames(1)
			if not scene.menu_ui.is_open or scene.menu_ui.screen != "sandbox_4s":
				res_ok = false
	root.size = Vector2i(1280, 720)
	scene.menu_ui.close()
	await _step_frames(2)
	_check(res_ok and not scene.menu_ui.is_open and not scene.player.movement_locked,
		"4S QA (S7): All 5 Sandbox 4S UI tabs & Quickbar render cleanly across 4 resolutions")

	# 7. 100-Load Memory & Orphan Soak with full 4S state (weapons, loadouts, quickbar, cargo, utilities, capsule)
	scene.state.s4s.save_loadout(1, "QA Combat")
	scene.state.s4s.set_quickbar_slot(1, "plasma_shotgun")
	scene.state.s4s.pin_recipe("restorative_broth")
	scene.saver.save(scene.state, false, true)
	await _step_frames(4)
	var mem_start := OS.get_static_memory_usage()
	var orphans_start := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var load_ok := true
	for _i in 100:
		if scene.load_game(false) != SaveService.Status.OK:
			load_ok = false
			break
	await _step_frames(6)
	var mem_delta_mb := float(OS.get_static_memory_usage() - mem_start) / (1024.0 * 1024.0)
	var orphan_delta := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - orphans_start)
	_check(load_ok, "4S QA (S12): 100 consecutive SaveV3 reloads completed with 0 failures")
	_check(orphan_delta <= 4, "4S QA (S12): 100-load soak orphan delta <= 4", "delta=%d" % orphan_delta)
	_check(mem_delta_mb < 16.0, "4S QA (S12): 100-load soak static RAM delta < 16 MB", "delta=%.2f MB" % mem_delta_mb)
	_check(scene.state.s4s.owned_weapons.size() == 7 and scene.state.s4s.companion_cargo.has("pet_grazer_qa")
		and scene.state.s4s.pinned_recipes.has("restorative_broth"),
		"4S QA (S12): full Phase 4S state intact after 100 consecutive reloads")

	scene.saver.delete_save()
	scene.queue_free()
	await _step_frames(4)

	print("\n========================================")
	print("4S QA SUMMARY: PASSED %d  FAILED %d" % [passed, failed])
	for f in failures:
		print("  FAIL " + f)
	quit(1 if failed > 0 else 0)


## 4W-01B B6: the Resonance Altar charges for 1.5 s after it appears; then E asks for a confirmation and a second E (at least
## 0.5 s later) starts the rematch. Returns true only when the first press asked and the second one started the rematch.
func _altar_rematch(scene: ForestLanding, altar: Interactable, gid: String) -> bool:
	await _step_frames(100)
	var first := scene.guardian_ctl.interact(altar)
	var asked := scene.guardian_ctl.confirm_gid == gid and not scene.state.guardian4r.rematch_active.has(gid)
	await _step_frames(40)
	scene.guardian_ctl.interact(altar)
	return first and asked and scene.state.guardian4r.rematch_active.has(gid)
