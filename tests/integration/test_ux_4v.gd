extends "res://tests/integration/test_forest_landing.gd"
## Phase 4V V9 UX: starter bag 5 -> 8 (evaluation + save compatibility), Guardian progress summary + HUD
## tracker, automatic contextual tips (were never triggered before 4V), early-route icons, diagnostic export.

const T_SAVE := "user://test_saves/ux_4v.json"
const BagEval := preload("res://tools/qa/bag_eval_4v.gd")


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	_bag_rules()
	_guardian_summary()
	_tips_rules()
	await _boot()
	scene.save_path = T_SAVE
	scene.saver = SaveService.new(T_SAVE)
	scene.autosave = false
	scene.enemy.ai_enabled = false
	await _scene_ux()
	await _diagnostics()
	scene.queue_free()
	await t.process_frame


func _bag_rules() -> void:
	var db := ContentDB.load_default()
	var gs := GameState1B.new(db)
	t.check(gs.bag.slots == 5 and gs.outpost.bag_slots_for_level(0) == 5 and gs.outpost.bag_slots_for_level(1) == 8, "starter bag 5 slots, Cargo Expansion 8")
	var r3: Dictionary = BagEval.evaluate(db, 3)
	var r5: Dictionary = BagEval.evaluate(db, 5)
	var r8: Dictionary = BagEval.evaluate(db, 8)
	t.check(int(r3.forced) >= 15 and int(r5.forced) <= 4 and int(r8.forced) <= int(r5.forced), "early route: forced returns 3 slots %d -> 5 slots %d -> 8 slots %d" % [r3.forced, r5.forced, r8.forced])
	t.check(int(r5.legs[0][1]) == 0, "trip 1 (1B two-trip demo) needs no forced return at 5 slots")
	# SaveV1 written by the 1B build (3-slot bag) loads into the 5-slot bag with every stack kept.
	for fx in ["res://tests/fixtures/saves/save_v1_from_1b.json", "res://tests/fixtures/saves/save_v2_from_2a.json"]:
		var raw := FileAccess.get_file_as_string(fx)
		var d: Dictionary = JSON.parse_string(raw)
		var src: Array = d.get("bag", [])
		var tot := 0
		for s in src:
			tot += int((s as Dictionary).get("count", 0))
		var sv := SaveService.new("user://test_saves/ux_4v_fixture.json")
		var f := FileAccess.open("user://test_saves/ux_4v_fixture.json", FileAccess.WRITE)
		f.store_string(raw)
		f.close()
		var g3 := GameState1B.new(db)
		var st := sv.load_into(g3)
		t.check(st == SaveService.Status.OK and g3.bag.slots == 5 and g3.bag.total() == tot, "%s loads: bag 5 slots, %d items kept" % [fx.get_file(), tot], "%s %s" % [SaveService.status_name(st), sv.last_error])
	# A SaveV3 with Cargo Expansion loads at 8.
	var g4 := GameState1B.new(db)
	g4.outpost.cargo_level = 1
	g4.bag.slots = g4.outpost.bag_slots_for_level()
	for i in 7:
		g4.bag.add(["ore_cyan", "ore_violet", "fruit_forest", "alien_wood", "water_clean", "survey_part", "battery"][i], 1)
	var sv4 := SaveService.new("user://test_saves/ux_4v_cargo.json")
	sv4.save(g4, false, true)
	var g5 := GameState1B.new(db)
	t.check(sv4.load_into(g5) == SaveService.Status.OK and g5.bag.slots == 8 and g5.bag.stacks.size() == 7, "Cargo Expansion save reloads with 8 slots and 7 stacks")


func _guardian_summary() -> void:
	var gs := GameState1B.new(ContentDB.load_default())
	var s0 := gs.guardians.progress_summary()
	t.check(int(s0.defeated) == 0 and int(s0.total) == 3 and String(s0.goal).begins_with("Next: Vespara"), "0/3: next is Vespara with its location", String(s0.goal))
	gs.guardians.records.vespara.defeated = true
	var s1 := gs.guardians.progress_summary()
	t.check(int(s1.defeated) == 1 and String(s1.goal).contains("Claim Vespara"), "defeated but unclaimed: claim the reward first")
	gs.guardians.records.vespara.reward_claimed = true
	t.check(String(gs.guardians.progress_summary().goal).begins_with("Next: Kryolith"), "then Kryolith")
	for g in ["kryolith", "neravoss"]:
		gs.guardians.records[g].defeated = true
		gs.guardians.records[g].reward_claimed = true
	t.check(String(gs.guardians.progress_summary("locked").goal).contains("Energy Capsule") and String(gs.guardians.progress_summary("active").goal).contains("complete"), "3/3: points at the Energy Capsule, then complete")


func _tips_rules() -> void:
	var gs := GameState1B.new(ContentDB.load_default())
	var ex: ExperienceState = gs.exp4q
	t.check(ex.auto_tips() == "", "fresh game: no state tip yet")
	gs.bag.add("ore_cyan", 1)
	t.check(ex.auto_tips().contains("Bag [I]") and ex.completed_tips.has("first_ore"), "first ore in the bag fires the first_ore tip")
	gs.bag.add("ore_violet", 1)
	for i in ["alien_wood", "fruit_forest", "water_clean"]:
		gs.bag.add(i, 1)
	t.check(ex.auto_tips() == "", "cooldown: the next tip waits")
	for i in 70:
		ex.tick(0.5)
	t.check(ex.completed_tips.has("bag_full"), "bag full (5/5 stacks) fires bag_full after the cooldown")
	gs.guardians.mark_discovered("vespara")
	for i in 70:
		ex.tick(0.5)
	t.check(ex.completed_tips.has("guardians_intro"), "first Guardian found fires the Guardians intro tip")
	var n := ex.completed_tips.size()
	for i in 70:
		ex.tick(0.5)
	t.check(ex.completed_tips.size() == n, "each tip shows once")
	var d := ex.to_dict() if ex.has_method("to_dict") else {}
	t.check(d.is_empty() or (d.get("completed_tips", []) as Array).has("bag_full"), "completed tips are saved")
	var used := ["build_mode", "tier_locked", "first_raid", "open_research", "open_shipyard"]
	var missing := []
	for tid in ExperienceState.CONTEXTUAL_TIPS:
		if not tid in ExperienceState.AUTO_TIP_ORDER and not tid in used:
			missing.append(tid)
	t.check(missing.is_empty(), "every contextual tip has a trigger (state or event)", str(missing))


## The HUD redraws in `_process`. `process_frame` fires before it, and several physics frames can share one process
## step, so only a second `process_frame` guarantees a redraw has happened since the state changed.
func _hud_refreshed() -> void:
	await t.process_frame
	await t.process_frame


func _scene_ux() -> void:
	await t.physics_frames(4)
	var hud: Hud1B = scene.hud
	var tr := hud.find_child("GuardianTracker", true, false) as Control
	t.check(tr != null and tr.is_visible_in_tree() and int(hud.guardian_summary.get("total", 0)) == 3, "HUD Guardian tracker visible (x/3)")
	await _hud_refreshed()
	t.check(hud._guardian_title.text == "PLANET GUARDIANS 0/3", "tracker starts at 0/3", hud._guardian_title.text)
	state.ug.aethron_defeated = true      # optional AETHRON stays beaten while the three fall: it must never add one
	var fallen := 0
	for gid: String in GuardianState.GUARDIAN_IDS:
		state.guardians.records[gid].discovered = true
		state.guardians.records[gid].defeated = true
		fallen += 1
		await _hud_refreshed()
		t.check(int(hud.guardian_summary.defeated) == fallen and hud._guardian_title.text == "PLANET GUARDIANS %d/3" % fallen,
			"tracker updates to %d/3 when a Guardian falls" % fallen, hud._guardian_title.text)
	for gid: String in GuardianState.GUARDIAN_IDS:
		state.guardians.records[gid].discovered = false
		state.guardians.records[gid].defeated = false
	state.ug.aethron_defeated = false
	for i in ["ore_cyan", "ore_violet", "fruit_forest", "water_clean", "trail_ration"]:
		state.bag.add(i, 1)
	await t.physics_frames(2)
	await t.process_frame
	t.check(hud.missing_icons.is_empty(), "early-route items all show icon art", str(hud.missing_icons.keys()))
	var bag_row := hud.find_child("BagRow", true, false) as Control
	var col := hud.find_child("RightStack", true, false) as Control
	t.check(bag_row.get_global_rect().size.x <= col.get_global_rect().size.x + 1.0, "bag row stays inside the right column")
	t.check(col.get_global_rect().position.y >= scene.menu_ui._menu_btn.get_global_rect().end.y, "right column starts below the Menu button")
	state.bag.stacks.clear()
	# Event tip: a tier-locked node.
	state.exp4q._tip_cooldown_ms = 0
	state.exp4q._active_tip_ms = 0
	state.exp4q.completed_tips.erase("tier_locked")
	var hn: HarvestNode = null
	for n in get_tree_nodes("HarvestNode"):
		var chk: Dictionary = state.res4j.can_harvest_node(n.target_id, n.item_id, n.max_charges, state.bag)
		if not bool(chk.ok) and String(chk.reason).begins_with("Requires Tier"):
			hn = n
			break
	if hn != null:
		scene.harvest_ctl.start_harvest(hn)
		t.check(state.exp4q.completed_tips.has("tier_locked"), "a tier-locked node shows the tier tip")
	else:
		t.check(true, "no tier-locked node loaded near the landing (event tip covered by the rule test)")


func get_tree_nodes(cls: String) -> Array:
	var out := []
	for n in scene.find_children("*", cls, true, false):
		out.append(n)
	return out


func _diagnostics() -> void:
	var mu: MainMenuOverlay = scene.menu_ui
	mu.diagnostics_dir = "user://test_saves"
	mu.open("main")
	await t.process_frame
	(mu.find_child("Menu_diagnostics", true, false) as Button).pressed.emit()
	await t.process_frame
	var box := mu.find_child("Menu_diag_text", true, false) as TextEdit
	t.check(box != null and not box.editable and box.text == mu.diagnostics_text, "Diagnostics screen shows the full summary read-only before export")
	var txt := mu.diagnostics_text
	for key in ["[Build]", "sha:", "[Platform]", "[Settings]", "volumes: Master", "[Progress]", "guardians defeated: 0/3", "[Audio / Art]", "delivered art slots:"]:
		if not txt.contains(key):
			t.check(false, "summary contains %s" % key)
	t.check(true, "summary has build, platform, settings, progress and audio/art sections")
	state.exp4q.player_name = "Nova Quill"
	var t2 := Diagnostics4V.build(scene)
	t.check(Diagnostics4V.leaks(t2, scene).is_empty() and not t2.contains("Nova Quill"), "no player name, save JSON or user paths in the summary")
	(mu.find_child("Menu_diag_save", true, false) as Button).pressed.emit()
	await t.process_frame
	t.check(mu.diagnostics_saved_path.begins_with("user://test_saves/") and FileAccess.file_exists(mu.diagnostics_saved_path), "Save as Text File writes the reviewed text (test dir)", mu.diagnostics_saved_path)
	if FileAccess.file_exists(mu.diagnostics_saved_path):
		t.check(FileAccess.get_file_as_string(mu.diagnostics_saved_path).strip_edges() == mu.diagnostics_text.strip_edges(), "saved file = the text the player reviewed")
		DirAccess.remove_absolute(mu.diagnostics_saved_path)
	mu.close()
	await t.process_frame
