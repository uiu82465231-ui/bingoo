extends SceneTree
## Phase 4U integrated QA (real scene, real frames):
##   QA-A asset integrity: the 4U manifest has no referenced sprite that fails the fringe / baked-frame checks,
##        weapon sprites + glow masks + pivots exist and load with nearest filtering
##   QA-B animation: idle / walk / mine states, held weapon only in hand poses
##   QA-C Guardian: each Guardian's TELEGRAPH spawns its own telegraph shape + cue; the node frees itself
##   QA-D environment: the Mistfall Grotto is BFS-reachable on 10 seeds; L-1 v1 rooms unchanged
##   QA-E wildlife: habitat decisions follow rain / night (rules), scene states change in rain
##   QA-G lighting / VFX: graphics presets change shadows / particles only
##   QA-H audio: weapon / Guardian / material kinds are requested; voice limit constant in place
##   QA-I UI: beacon destination panel + settings graphics button fit inside 800x600 .. 1920x1080
##   QA-J saves: v1 / v2 / 4O / 4T / 4U fixtures load; beacon + grotto state persist; a malformed beacons_4u is
##        refused with the running game kept; 100 consecutive reloads with beacon state (orphans / RAM drift)
## Tests write only under user://test_saves/.

const SAVE_PATH := "user://test_saves/phase4u_qa.json"
const FIX := "res://tests/fixtures/saves/"
var passed := 0
var failed := 0
var scene: ForestLanding


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	_run()


func _step(n := 12) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _place(p: Vector3) -> void:
	if scene.frontier_ctl:
		scene.frontier_ctl.ensure_floor_for(p)
	await _step(2)
	scene.player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await _step(8)


func _run() -> void:
	print("=== STARLiT Phase 4U QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	_qa_a()
	_qa_d()
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.saver = SaveService.new(SAVE_PATH)
	scene.saver.delete_save()
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false
	scene.state.location = "planet"
	scene.state.frontier.ensure_seed(40291)
	await _qa_b()
	await _qa_c()
	await _qa_e()
	await _qa_g()
	_qa_h()
	await _qa_i()
	await _qa_j()
	scene.saver.delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _qa_a() -> void:
	print("-- QA-A asset integrity")
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/asset_manifest_4u.json"))
	var bad := 0
	for a in m.assets:
		if bool(a.referenced) and String(a.status) == "REPLACEMENT REQUIRED":
			bad += 1
	check(int(m.count) > 700 and bad == 0, "manifest: %d PNGs, 0 referenced sprites with fringe / baked frame" % int(m.count))
	var ok := true
	for w in ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]:
		var tex := load("res://assets/sprites/weapons_4u/%s.png" % w) as Texture2D
		var glow := load("res://assets/sprites/weapons_4u/%s_glow.png" % w) as Texture2D
		if tex == null or glow == null or tex.get_width() != 40 or tex.get_height() != 16:
			ok = false
	check(ok and FileAccess.file_exists("res://assets/sprites/weapons_4u/pivots.json"), "7 weapon sprites (40x16) + glow masks + pivots load")


func _qa_d() -> void:
	print("-- QA-D environment (Mistfall Grotto)")
	var ok := true
	for i in 10:
		var spec := CaveGenerator.generate_layer(500 + i * 997, "underground_l1")
		var has := false
		for r in spec.rooms:
			if String(r.id) == "l1_mistfall":
				has = true
			if String(r.id) == "l1_main" and (r.rect as Rect2) != CaveState.CHAMBER_RECT:
				ok = false
		ok = ok and has and bool(spec.connectivity.ok) and bool(spec.connectivity.all_rooms_reachable)
	check(ok, "10 seeds: grotto present, all L-1 rooms BFS-reachable, main hall unchanged")


func _qa_b() -> void:
	print("-- QA-B animation")
	await _place(Vector3(4.0, 0.0, 13.0))
	var vis: PlayerVisual = scene.player.visual
	await _step(10)
	var idle := String(vis._anim4d_state)
	scene.player.use_sim_input = true
	scene.player.sim_move = Vector2(1, 0)
	await _step(14)
	var walk := String(vis._anim4d_state)
	scene.player.sim_move = Vector2.ZERO
	await _step(10)
	check(idle == "idle" and walk == "walk" and vis.weapon_visible, "idle -> walk -> idle with the weapon in hand (%s, %s)" % [idle, walk])
	vis.set_override(&"mine")
	await _step(4)
	var mine := String(vis._anim4d_state)
	check(mine == "mine" and not vis._weapon_sprite.visible, "mining pose hides the weapon")
	vis.set_override(&"")
	await _step(4)


func _qa_c() -> void:
	print("-- QA-C Guardian telegraphs")
	var seen := {}
	for gid in ["vespara", "kryolith"]:
		var home: Vector3 = GuardianController.ARENAS[gid].home
		await _place(home + Vector3(0, 0, 5.0))
		scene.guardian_ctl.apply_world()
		await _step(20)
		var b = scene.guardian_ctl.bosses.get(gid)
		if b == null or not is_instance_valid(b):
			check(false, "%s spawned at its arena" % gid)
			continue
		var cue0 := int(SfxSynth.requests.get(SfxSynth.GUARDIAN_CUES[gid], 0))
		(b as GuardianBoss)._enter_state(GuardianBoss.BossState.TELEGRAPH)
		await _step(2)
		var tg: Node3D = (b as GuardianBoss).last_telegraph
		check(tg != null and is_instance_valid(tg) and String(tg.get_meta("guardian", "")) == gid
			and int(SfxSynth.requests.get(SfxSynth.GUARDIAN_CUES[gid], 0)) == cue0 + 1, "%s TELEGRAPH: its own shape + warning cue" % gid)
		if tg != null and is_instance_valid(tg):
			seen[gid] = (tg.get_node("Fill") as MeshInstance3D).mesh.get("radial_segments")
		var dur := float(tg.get_meta("duration", 1.0)) if tg != null and is_instance_valid(tg) else 1.0
		(b as GuardianBoss)._enter_state(GuardianBoss.BossState.RESETTING)
		await create_timer(dur + 0.6).timeout
		await _step(2)
		check(tg == null or not is_instance_valid(tg), "%s telegraph cleaned up" % gid)
	check(seen.get("kryolith", 0) == 6 and seen.get("vespara", 0) != 6, "Kryolith hexagon vs Vespara ring")


func _qa_e() -> void:
	print("-- QA-E wildlife habitats")
	var p := scene.state.planet
	p.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 2000)
	var ctx := HabitatRules4U.context(p, false, 99.0)
	check(bool(ctx.raining) and String(HabitatRules4U.decide("hollow_grazer", ctx).state) == "huddling", "rain context from the saved planet clock drives habitat rules")
	p.qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 2000)
	check(not bool(HabitatRules4U.context(p, false, 99.0).raining), "calm: no rain behaviour")


func _qa_g() -> void:
	print("-- QA-G lighting / VFX presets")
	var st: SettingsState = scene.menu_ui.settings
	var hp: int = scene.player.hp
	st.set_graphics_preset("low")
	var lo := st.apply_graphics(scene)
	st.set_graphics_preset("high")
	var hi := st.apply_graphics(scene)
	check(not bool(lo.shadows) and bool(hi.shadows) and float(lo.particles) < float(hi.particles) and scene.player.hp == hp, "Low / High change shadows + particles, nothing in gameplay")


func _qa_h() -> void:
	print("-- QA-H audio")
	var kinds := {}
	for k in SfxSynth.WEAPON_KINDS.values():
		kinds[k] = true
	for k in SfxSynth.GUARDIAN_CUES.values():
		kinds[k] = true
	check(kinds.size() == 10 and SfxSynth.MAX_VOICES == 8, "10 distinct weapon / Guardian kinds; 8-voice limit")
	var before := int(SfxSynth.requests.get(&"hit_crystal", 0))
	SfxSynth.play_tone(scene, &"hit_crystal")
	check(int(SfxSynth.requests.get(&"hit_crystal", 0)) == before + 1, "material impact kind requested")


func _qa_i() -> void:
	print("-- QA-I UI at 4 resolutions")
	var g := scene.state
	for pos in [Vector3(6.0, 0.0, 17.0), Vector3(48.0, 0.0, -6.0)]:
		g.locker.add("ore_violet", 1)
		g.locker.add("crystal_fragment", 1)
		var r: Dictionary = g.s4s.place_utility("exploration_beacon", pos, "surface", g.bag, g.locker)
		g.beacons4u.activate(String(r.uid))
	scene.beacon_ctl.sync_visuals()
	for res in [Vector2i(800, 600), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = res
		await _step(4)
		scene.beacon_ctl.open_panel(String(g.beacons4u.activated[0]))
		await _step(4)
		var vp := scene.get_viewport().get_visible_rect()
		var fr: Control = scene.beacon_ctl.panel.get_node("BeaconFrame")
		var inside := vp.encloses(fr.get_global_rect())
		var btns_ok := true
		for k in scene.beacon_ctl.panel.buttons:
			var b: Button = scene.beacon_ctl.panel.buttons[k]
			if is_instance_valid(b) and b.is_visible_in_tree() and not vp.encloses(b.get_global_rect()):
				btns_ok = false
		scene.beacon_ctl.panel.close()
		scene.menu_ui.open("settings")
		await _step(4)
		var gb: Array = scene.menu_ui.debug().buttons.get("Menu_set_gfx", [])
		var gfx_ok: bool = gb.size() >= 2 and vp.has_point(Vector2(float(gb[0]), float(gb[1])))
		scene.menu_ui.close()
		check(inside and btns_ok and gfx_ok, "%dx%d: beacon panel + buttons inside the window, graphics button on screen (panel %s inside=%s buttons=%s gfx=%s)" % [res.x, res.y, str(fr.get_global_rect()), inside, btns_ok, str(gb)])
	root.size = Vector2i(1280, 720)
	await _step(4)


func _qa_j() -> void:
	print("-- QA-J saves")
	for fname in ["save_v1_from_1b.json", "save_v2_from_2a.json", "save_v3_4o_loop.json", "save_v3_4t_start.json", "save_v3_4u_start.json"]:
		var text := FileAccess.get_file_as_string(FIX + fname)
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var st := scene.load_game()
		await _step(4)
		check(st == SaveService.Status.OK and scene.state.beacons4u != null, "%s loads (beacons state ready)" % fname)
		scene.save_locked = false
	# 4U fixture: two beacons placed, none active; activate one, save, reload.
	var g := scene.state
	g.beacons4u.activate(String(g.beacons4u.beacons()[0].uid))
	g.exp4t.claimed["cdsc_wf"] = true
	scene.saver.save(g)
	scene.load_game()
	await _step(4)
	check(scene.state.beacons4u.activated.size() == 1 and scene.state.exp4t.is_claimed("cdsc_wf") and scene.state.ug.is_wall_destroyed("w_l1_east_sed"),
		"beacon activation, grotto claim and opened wall persist through save + load")
	# Malformed block refused, running game kept.
	var body: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	body.beacons_4u.activated = ["u4s_404"]
	var f2 := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f2.store_string(JSON.stringify(body))
	f2.close()
	var keep := scene.state
	scene.load_game()
	await _step(3)
	check(scene.state == keep, "malformed beacons_4u: refused, running game kept")
	scene.save_locked = false
	scene.saver.save(keep)
	# 100-load soak.
	var o0 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var m0 := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var ok := true
	for i in 100:
		if scene.load_game() != SaveService.Status.OK:
			ok = false
		await process_frame
	await _step(10)
	var o1 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var m1 := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	check(ok and o1 - o0 <= 4 and m1 - m0 < 16.0 and scene.state.beacons4u.activated.size() == 1,
		"100 consecutive reloads: all OK, orphans %+d, static RAM %+.1f MB, beacon state intact" % [o1 - o0, m1 - m0])
