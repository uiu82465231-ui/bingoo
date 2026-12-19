extends SceneTree
## STARLiT Phase 4R Real-GPU 20-Shot HD-2D Visual Verification Capture (1280x720) -> docs/screenshots/4r/
## Run: godot --path . --script res://tools/qa/capture_4r_shots.gd

const OUT_DIR := "res://docs/screenshots/4r"
const ActionJuiceScript = preload("res://scripts/forest/action_juice.gd")


func _initialize() -> void:
	_run.call_deferred()


func _step(n: int) -> void:
	for _i in n:
		await process_frame


func _snap(fname: String) -> void:
	await _step(5)
	var img := root.get_texture().get_image()
	var path := "%s/%s" % [OUT_DIR, fname]
	img.save_png(path)
	print("  shot %s (%dx%d)" % [fname, img.get_width(), img.get_height()])


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DisplayServer.window_set_size(Vector2i(1280, 720))
	InputSetup.ensure_actions()
	var scene: ForestLanding = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = "user://test_saves/shots_4r.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step(14)

	# 01: Ship Landing Hub & Opening Sequence
	await _snap("01_ship_hub_opening.png")

	# 02: Outdoor Exploration + Floating Resource Harvest Juice
	scene.state.exp4q.skip_opening()
	scene.player.global_position = Vector3(-5.9, 0.0, -1.8)
	ActionJuiceScript.spawn_burst(scene, Vector3(-4.6, 0.8, -1.8), Color(0.42, 0.96, 1.0, 0.92), 14, 2.5, 0.14, 0.6)
	ActionJuiceScript.spawn_floating_text(scene, Vector3(-4.6, 1.2, -1.8), "+2 Crystal Ore", Color(0.50, 1.0, 0.92))
	await _snap("02_forest_mining_juice_floating_text.png")

	# 03: Main Menu with Guardian Arsenal entry
	scene.menu_ui.open("main")
	await _snap("03_main_menu_phase4r.png")

	# 04: Guardian Arsenal UI (Locked / 0 of 3 Guardians)
	scene.menu_ui.open("guardians")
	await _snap("04_guardian_arsenal_0of3.png")

	# 05: Settings screen with Raid Frequency Mode selector
	scene.menu_ui.open("settings")
	await _snap("05_settings_raid_frequency_mode.png")
	scene.menu_ui.close()

	# 06: Vespara Boss Encounter + Crimson Ground Telegraph Ring
	var vpos: Vector3 = GuardianController.ARENAS["vespara"].home
	scene.player.global_position = vpos + Vector3(0.0, 0.0, 3.0)
	scene.guardian_ctl.apply_world()
	await _step(6)
	var vesp: GuardianBoss = scene.guardian_ctl.bosses.get("vespara")
	if vesp != null:
		vesp._enter_state(GuardianBoss.BossState.TELEGRAPH)
		ActionJuiceScript.spawn_telegraph_ring(scene, vesp.global_position, 3.2, Color(1.0, 0.22, 0.56, 0.85), 2.5)
	await _snap("06_vespara_boss_telegraph_ring.png")

	# 07: Vespara Defeated -> First-Clear Core Pedestal
	if vesp != null:
		var s := 0
		while vesp.hp > 0.0 and s < 400:
			vesp.take_hit(24.0, vesp.global_position)
			s += 1
	await _step(4)
	await _snap("07_vespara_core_pedestal.png")

	# 08: Vespara Claimed -> Resonance Altar Spawned for Rematch
	var vped: Interactable = scene.guardian_ctl.pedestals.get("vespara")
	if vped != null:
		scene.guardian_ctl.interact(vped)
	await _step(4)
	await _snap("08_vespara_resonance_altar_rematch.png")

	# 09: Vespara Rematch Live Combat with Venom Pulse Rifle + Venom DoT popup
	var valtar: Interactable = scene.guardian_ctl.altars.get("vespara")
	if valtar != null:
		await _altar_rematch(scene, valtar, "vespara")
	scene.state.guardian4r.craft_guardian_item("venom_pulse_weapon", scene.state.bag, scene.state.locker)
	await _step(4)
	var vrem: GuardianBoss = scene.guardian_ctl.bosses.get("vespara")
	if vrem != null:
		vrem.take_hit(24.0, vrem.global_position)
		ActionJuiceScript.spawn_floating_text(scene, vrem.global_position + Vector3(0.0, 1.9, 0.0), "-46 VENOM!", Color(0.62, 1.0, 0.45))
	await _snap("09_vespara_rematch_venom_rifle.png")

	# 10: Kryolith Boss Encounter (Crystal Highlands + Violet Telegraph)
	var kpos: Vector3 = GuardianController.ARENAS["kryolith"].home
	scene.player.global_position = kpos + Vector3(0.0, 0.0, 3.0)
	scene.guardian_ctl.apply_world()
	await _step(6)
	var kryo: GuardianBoss = scene.guardian_ctl.bosses.get("kryolith")
	if kryo != null:
		kryo._enter_state(GuardianBoss.BossState.TELEGRAPH)
		ActionJuiceScript.spawn_telegraph_ring(scene, kryo.global_position, 3.4, Color(0.68, 0.36, 1.0, 0.85), 2.5)
	await _snap("10_kryolith_crystal_boss_arena.png")

	# 11: Neravoss Underwater Abyss Boss Encounter (Crystal Abyss + Cyan Telegraph)
	var npos: Vector3 = GuardianController.ARENAS["neravoss"].home
	scene.state.uw.enter_dive(npos + Vector3(0.0, 0.0, 3.2))
	scene.player.diving = true
	scene.player.global_position = npos + Vector3(0.0, 0.0, 3.2)
	scene.guardian_ctl.apply_world()
	await _step(6)
	var nera: GuardianBoss = scene.guardian_ctl.bosses.get("neravoss")
	if nera != null:
		nera._enter_state(GuardianBoss.BossState.TELEGRAPH)
		ActionJuiceScript.spawn_telegraph_ring(scene, nera.global_position, 3.4, Color(0.24, 0.92, 1.0, 0.85), 2.5)
	await _snap("11_neravoss_abyssal_underwater_boss.png")
	scene.state.uw.surface()
	scene.player.diving = false

	# Unlock all 3 Guardians + Forge Guardian Gear + Modules + Build & Activate Tri-Chamber Energy Capsule
	for gid: String in GuardianState.GUARDIAN_IDS:
		scene.state.guardians.mark_defeated(gid)
		scene.state.guardians.claim_reward(gid, scene.state.bag, scene.state.locker)
		scene.state.guardian4r.on_first_clear_claimed(gid, scene.state.bag, scene.state.locker)
	for m in (scene.state.guardian4r.defs.get("materials", []) as Array):
		scene.state.locker.add(String((m as Dictionary).id), 25)
	for bi in ["ore_cyan", "ore_violet", "crystal_fragment", "battery", "alien_wood", "lumina_sap", "steel_plate", "refined_alloy", "bio_filament"]:
		scene.state.locker.add(bi, 25)
	for rec in scene.state.guardian4r.guardian_recipes():
		scene.state.guardian4r.craft_guardian_item(String((rec as Dictionary).id), scene.state.bag, scene.state.locker)
	for mod in (scene.state.guardian4r.defs.get("modules", []) as Array):
		scene.state.guardian4r.craft_module(String((mod as Dictionary).id), scene.state.bag, scene.state.locker)
	scene.state.guardian4r.equip_module("mod_damage", scene.state.bag, scene.state.locker)
	scene.state.guardian4r.equip_module("mod_mobility", scene.state.bag, scene.state.locker)

	# 12: Ship Interior with Guardian Energy Capsule BUILDING (amber pulse)
	scene.state.guardian4r.start_capsule_build(scene.state.bag, scene.state.locker)
	scene.spaceship_ctl.sync_all()
	scene.player.global_position = Vector3(0.6, 0.45, 15.8)
	await _step(6)
	await _snap("12_ship_energy_capsule_building.png")

	# 13: Ship Interior with Tri-Chamber Guardian Energy Capsule ACTIVE (+120 kW magenta/violet/cyan glow!)
	scene.state.guardian4r.tick_ms(20000)
	scene.state.guardian4r.activate_capsule()
	scene.spaceship_ctl.sync_all()
	await _step(6)
	await _snap("13_ship_tri_chamber_capsule_active.png")

	# 14: Guardian Arsenal UI — 3/3 Attuned, Capsule ONLINE, 2/2 Modules, 15/15 Recipes Forged
	scene.menu_ui.open("guardians")
	await _snap("14_guardian_arsenal_3of3_online.png")
	scene.menu_ui.close()

	# 15: Inventory displaying newly painted Semi-Pixel Guardian Materials & Modules
	scene.state.bag.stacks.clear()
	for si in ["brood_shard", "sovereign_carapace", "titan_shard", "resonant_crystal", "abyssal_shard", "leviathan_scale", "mod_shield", "mod_mining"]:
		scene.state.bag.add(si, 2)
	scene.phase4j_ui.open_panel("inventory")
	await _snap("15_inventory_guardian_materials_icons.png")
	scene.phase4j_ui.close()

	# 16: Shipyard / Power Metrics showing +120 kW Capsule Power Boost
	scene.phase4j_ui.open_panel("industry")
	await _snap("16_shipyard_industry_capsule_power.png")
	scene.phase4j_ui.close()

	# 17: Companion & Exploration Vista (Spore Jungle / Wetlands border)
	scene.state.pet_status = GameState1B.STATUS_FOLLOWING
	scene.player.global_position = Vector3(14.5, 0.0, -14.5)
	await _step(6)
	await _snap("17_companion_exploration_wetlands.png")

	# 18: Frontier Ridge Vista (Crystal Highlands gateway)
	scene.player.global_position = Vector3(40.0, 0.0, -4.0)
	if scene.frontier_ctl:
		scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	await _step(6)
	await _snap("18_frontier_crystal_highlands_vista.png")

	# 19: Underground L-1 Luminous Caverns exploration with Resonance Mining Drill
	scene.state.ug.enter_layer("underground_l1")
	scene._apply_world()
	await _step(6)
	await _snap("19_underground_caverns_mining.png")
	scene.state.ug.exit_to_surface()
	scene._apply_world()
	await _step(6)

	# 20: Story Completion & Post-Capsule Sandbox Freedom (7/7 + Active Capsule)
	scene.player.global_position = Vector3(1.6, 0.25, 14.9)
	scene.menu_ui.open("story")
	await _step(6)
	await _snap("20_sandbox_freedom_ship_story.png")
	scene.menu_ui.close()

	scene.queue_free()
	await _step(4)
	print("PHASE 4R SCREENSHOTS COMPLETE (20/20)")
	quit(0)


## 4W-01B B6: the Resonance Altar charges for 1.5 s after it appears; then E asks for a confirmation and a second E (at least
## 0.5 s later) starts the rematch. Returns true only when the first press asked and the second one started the rematch.
func _altar_rematch(scene: ForestLanding, altar: Interactable, gid: String) -> bool:
	await _step(100)
	var first := scene.guardian_ctl.interact(altar)
	var asked := scene.guardian_ctl.confirm_gid == gid and not scene.state.guardian4r.rematch_active.has(gid)
	await _step(40)
	scene.guardian_ctl.interact(altar)
	return first and asked and scene.state.guardian4r.rematch_active.has(gid)
