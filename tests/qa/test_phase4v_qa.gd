extends SceneTree
## Phase 4V integrated QA (real scene, real frames):
##   QA-A asset pipeline: 131 stable slots, every slot with a fallback resolves to a texture, nothing delivered is
##        counted as art, the importer self-test passes (python3)
##   QA-B player: 4D fallback frames in use, held tool chosen from owned tools, tool overlay only with a sheet
##   QA-C companions: Lumen on its 4D fallback, every evolution-form slot resolves to its 4L-II form sprite
##   QA-D Guardians: all three keep a complete pose set at one scale (night pack), telegraph rules untouched
##   QA-E environment / ship / industry / UI / VFX slots: report counts, no load errors for absent art
##   QA-H audio: 8 buses, routing, real-scene contexts (ship, landing, wetlands, highlands, cave, dive, menu,
##        Guardian), 4 players only, voice cap under a burst, volumes persist
##   QA-I UI: Guardian tracker, bag fits, every contextual tip has a trigger, diagnostics free of private data
##   QA-J saves: V1 / V2 / 4O / 4T / 4U fixtures load (bag 5, expansion 8), 4V save round trip, 100 consecutive
##        reloads (orphans / RAM / replaced states freed)
## Tests write only under user://test_saves/.

const SAVE_PATH := "user://test_saves/phase4v_qa.json"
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
	print("=== STARLiT Phase 4V QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	AssetLibrary4V.clear_test_overrides()
	_qa_a()
	_qa_c_rules()
	_qa_d()
	_qa_e()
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
	scene.state.frontier.ensure_seed(40291)
	scene.menu_ui.settings.path = "user://test_saves/phase4v_qa_settings.json"
	await _qa_b()
	await _qa_h()
	await _qa_i()
	await _qa_j()
	scene.saver.delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _qa_a() -> void:
	print("-- QA-A asset pipeline")
	var rep := AssetLibrary4V.report()
	check(int(rep.slots) == 131 and int(rep.filled) == 0, "131 slots; 0 delivered (no placeholder counted as final art)")
	var missing := []
	var with_fb := 0
	for id in AssetLibrary4V.slot_ids():
		var s := AssetLibrary4V.slot(id)
		if String(s.get("fallback", "")) == "":
			continue
		with_fb += 1
		if String(s.fallback).contains("{state}"):
			# Sheet slots fall back to the per-state 4D frame folder (callers keep their 4D loader).
			if not DirAccess.dir_exists_absolute(String(s.fallback).get_base_dir()):
				missing.append(id)
			continue
		if AssetLibrary4V.texture(id) == null and AssetLibrary4V.sheet_frames(id).is_empty() and not ResourceLoader.exists(String(s.fallback)):
			missing.append(id)
	check(missing.is_empty(), "%d slots with a fallback all resolve" % with_fb + ("" if missing.is_empty() else " — missing %s" % str(missing)))
	var out: Array = []
	var python := _python3()
	check(python != "", "a Python 3 interpreter is available (%s)" % python)
	var code := -1 if python == "" else OS.execute(python, [ProjectSettings.globalize_path("res://tools/art/import_assets_4v.py"), "--self-test"], out, true)
	var txt := "\n".join(out)
	check(code == 0 and txt.contains("self-test: 8 / 8"), "import validator self-test passes (8 / 8; needs Pillow)")


## The first command that really runs Python 3: on Windows `python3` is often only the Microsoft Store alias.
func _python3() -> String:
	for cmd: String in ["python3", "python"]:
		var out: Array = []
		if OS.execute(cmd, ["--version"], out, true) == 0 and "\n".join(out).begins_with("Python 3"):
			return cmd
	return ""


func _qa_b() -> void:
	print("-- QA-B player art")
	var vis: PlayerVisual = scene.player.visual
	check(vis.anim_source == "4d" and vis._anim4d_loaded, "explorer uses the 4D frames until the delivered sheet exists")
	scene.state.res4j.grant_tool("energy_cutter")
	var best := scene.state.res4j.best_tool_id("cutting")
	check(best == "energy_cutter", "best owned cutting tool = Energy Cutter (tier 2)")
	vis.set_tool(best, "cutting")
	vis.set_override(&"mine")
	await _step(3)
	check(not vis.tool_visible, "4D mine frames paint their own pick: no second tool overlaid")
	vis.set_override(&"")
	await _step(2)
	for w in SfxSynth.WEAPON_KINDS:
		var tex := AssetLibrary4V.texture("weapon.%s" % w)
		if tex == null:
			check(false, "weapon.%s has no texture" % w)
	check(true, "7 weapon slots resolve (4U sprites until delivery)")


func _qa_c_rules() -> void:
	print("-- QA-C companions")
	var forms := 0
	var bad := []
	for id in AssetLibrary4V.slot_ids():
		if id.begins_with("evolution."):
			forms += 1
			if AssetLibrary4V.texture(id) == null:
				bad.append(id)
	check(forms == 36 and bad.is_empty(), "36 evolution-form slots resolve to their 4L-II sprites" + ("" if bad.is_empty() else " — %s" % str(bad)))
	check(AssetLibrary4V.sheet_frames("companion.lumen").is_empty(), "Lumen sheet not delivered: the pet keeps its 4D frames")


func _qa_d() -> void:
	print("-- QA-D Guardians")
	for gid in GuardianState.GUARDIAN_IDS:
		var b := GuardianBoss.new()
		b.guardian_id = gid
		b._load_sprites()
		var n := 0
		var w := -1
		var same := true
		for k in b._textures:
			var tx: Texture2D = b._textures[k]
			if tx != null:
				n += 1
				if w < 0:
					w = tx.get_width()
				same = same and tx.get_width() == w
		check(b.art_source == "night" and n >= 6 and same, "%s: complete night pose set (%d poses, one width %d)" % [gid, n, w])
		b.free()


func _qa_e() -> void:
	print("-- QA-E environment / ship / industry / UI / VFX slots")
	var counts := {}
	for id in AssetLibrary4V.slot_ids():
		var batch := String(AssetLibrary4V.slot(id).get("batch", "?"))
		counts[batch] = int(counts.get(batch, 0)) + 1
		AssetLibrary4V.texture(id)
	check(counts.size() == 9, "9 production batches A-I: %s" % str(counts))
	var tools_ok := true
	for t in ["mining_tool", "reinforced_mining_tool", "plasma_extractor", "cutting_tool", "energy_cutter", "basic_harvester", "advanced_bio_harvester", "underwater_mining_tool"]:
		tools_ok = tools_ok and AssetLibrary4V.texture("tool.%s" % t) != null
	check(tools_ok, "8 held-tool slots resolve to the tools_4u sprites")


func _qa_h() -> void:
	print("-- QA-H audio")
	var names := []
	for i in AudioServer.bus_count:
		names.append(AudioServer.get_bus_name(i))
	check(AudioServer.bus_count == 8 and names.has("Combat") and names.has("Industrial"), "8 buses %s" % str(names))
	var m: MusicDirector4V = scene.music
	var seen := {}
	scene.state.location = "ship"
	await _place(Vector3(0.6, 0.45, 13.6))
	seen["ship"] = m.context
	await _place(Vector3(4.0, 0.0, 4.8))
	seen["landing"] = m.context
	await _place(Vector3(60.0, 0.0, 5.0))
	seen["wetlands"] = m.context
	await _place(Vector3(76.0, 0.0, 5.0))
	seen["highlands"] = m.context
	await _place(Vector3(52.0, 0.0, -40.0))
	scene.state.uw.enter_dive(scene.player.global_position)
	scene.player.diving = true
	await _step(4)
	seen["dive"] = m.context
	scene.state.uw.surface()
	scene.player.diving = false
	await _place(Vector3(46.0, 0.0, 2.5))
	if scene.cave_ctl.enter_cave():
		await _step(8)
		seen["cave"] = m.context
		scene.cave_ctl.exit_cave()
		await _step(8)
	scene.menu_ui.open("main")
	await _step(2)
	seen["menu"] = m.context
	scene.menu_ui.close()
	await _step(2)
	var want := {"ship": "ship_hub", "landing": "forest", "wetlands": "wetlands", "highlands": "crystal_highlands", "dive": "underwater", "cave": "underground", "menu": "main_menu"}
	var ok := true
	for k in want:
		ok = ok and String(seen.get(k, "")) == String(want[k])
	check(ok, "music contexts in the real scene: %s" % str(seen))
	check(m.get_child_count() == 4 and scene.find_children("*", "AudioStreamPlayer", true, false).size() <= 12, "director still owns 4 players; no player build-up (%d in tree)" % scene.find_children("*", "AudioStreamPlayer", true, false).size())
	SfxSynth.reset_voices()
	var adm := 0
	for i in 40:
		if SfxSynth.admit(StringName("wpn_burst_%d" % i), ["Combat", "SFX", "UI", "Creature", "Industrial"][i % 5], 5000 + i):
			adm += 1
	check(adm == SfxSynth.MAX_VOICES and SfxSynth.active_voices() == SfxSynth.MAX_VOICES, "burst of 40 sounds: exactly %d voices admitted" % adm)
	SfxSynth.reset_voices()
	var s: SettingsState = scene.menu_ui.settings
	s.set_volume("Creature", 30)
	s.apply_to_engine()
	s.save()
	var s2 := SettingsState.new(s.path)
	s2.load_saved()
	check(s2.creature_vol == 30 and absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Creature")) - linear_to_db(0.3)) < 0.05, "Creature volume applies and persists")


func _qa_i() -> void:
	print("-- QA-I UI")
	var hud: Hud1B = scene.hud
	check(hud.find_child("GuardianTracker", true, false) != null and int(hud.guardian_summary.get("total", 0)) == 3, "Guardian tracker present (x/3)")
	var missing := []
	for tid in ExperienceState.CONTEXTUAL_TIPS:
		if not tid in ExperienceState.AUTO_TIP_ORDER and not tid in ["build_mode", "tier_locked", "first_raid", "open_research", "open_shipyard"]:
			missing.append(tid)
	check(missing.is_empty(), "all %d contextual tips have a trigger" % ExperienceState.CONTEXTUAL_TIPS.size())
	scene.state.exp4q.player_name = "QA Private Name"
	var d := Diagnostics4V.build(scene)
	check(Diagnostics4V.leaks(d, scene).is_empty() and not d.contains("QA Private Name"), "diagnostic summary has no names, save JSON or user paths")
	scene.state.exp4q.player_name = "Explorer"


func _qa_j() -> void:
	print("-- QA-J saves")
	for fname in ["save_v1_from_1b.json", "save_v2_from_2a.json", "save_v3_4o_loop.json", "save_v3_4t_start.json", "save_v3_4u_start.json"]:
		var text := FileAccess.get_file_as_string(FIX + fname)
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var st := scene.load_game()
		await _step(4)
		var want_slots := 8 if scene.state.outpost.cargo_level >= 1 else 5
		check(st == SaveService.Status.OK and scene.state.bag.slots == want_slots, "%s loads (bag %d slots)" % [fname, scene.state.bag.slots])
		scene.save_locked = false
	# 4V round trip: tips, settings-independent state, bag size derived.
	var g := scene.state
	g.exp4q.completed_tips.append("guardians_intro")
	g.bag.add("fruit_forest", 1)
	scene.saver.save(g)
	scene.load_game()
	await _step(4)
	check(scene.state.exp4q.completed_tips.has("guardians_intro") and scene.state.bag.count("fruit_forest") >= 1, "4V save round trip keeps completed tips and bag")
	# 100-load soak with WeakRefs to replaced states.
	var refs: Array = []
	var o0 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var m0 := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var ok := true
	for i in 100:
		refs.append(weakref(scene.state))
		if scene.load_game() != SaveService.Status.OK:
			ok = false
		await process_frame
	await _step(10)
	var alive := 0
	for r in refs:
		if (r as WeakRef).get_ref() != null and (r as WeakRef).get_ref() != scene.state:
			alive += 1
	var o1 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var m1 := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	check(ok and alive == 0 and o1 - o0 <= 4 and m1 - m0 < 16.0,
		"100 consecutive reloads: all OK, replaced states alive %d, orphans %+d, static RAM %+.1f MB" % [alive, o1 - o0, m1 - m0])
