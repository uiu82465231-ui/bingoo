extends SceneTree
## Phase 4O screenshot set (section 20, shots 1-23) from the real main scene with a display:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       -s res://tools/qa/capture_4o_screens.gd -- docs/screenshots/4o
## Shot 24 (live Web F3 SHA) comes from tools/qa/capture_4o_live.mjs against the deployed site.
## Each shot carries a caption bar: shot name, area, seed, explorer position, weather, build SHA
## (QA_SHA env or `git rev-parse --short HEAD`). The scene state is staged directly (fixtures);
## gameplay QA with real input lives in tests/qa/test_phase4o_qa.gd and tests/web/web_playthrough_4o.mjs.
## Writes <out>/*.png and <out>/captions.json. Uses a throwaway save under user://test_saves.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SEED := 40291

var scene: ForestLanding
var out_dir := "docs/screenshots/4o"
var sha := ""
var cap_label: Label
var captions := {}


func _initialize() -> void:
	_run.call_deferred()


func S() -> GameState1B:
	return scene.state


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _at(pos: Vector3, settle := 24) -> void:
	scene.player.reset_to(pos + Vector3(0, 0.05, 0))
	scene.camera_rig.snap_to_target()
	await _frames(settle)


func _shot(name: String, area: String, note := "") -> void:
	var p: Vector3 = scene.player.global_position
	var text := "%s · %s · seed %d · pos (%.1f, %.1f, %.1f) · %s/%s · SHA %s%s" % [name, area, SEED, p.x, p.y, p.z,
		S().planet.kind(), S().planet.phase(), sha, (" · " + note) if note != "" else ""]
	cap_label.text = text
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	captions["%s.png" % name] = text
	print("captured ", text)


func _claim(qid: String) -> void:
	var prog: Array = []
	for o in S().quests.def(qid).objectives:
		prog.append(int(o.get("count", 1)))
	S().quests.records[qid] = {"status": QuestState.CLAIMED, "progress": prog, "done": 1, "cooldown_ms": 0}


func _place(mid: String, near: Vector3) -> String:
	var op := S().outpost
	for ring in 14:
		for k in 16:
			var c := near + Vector3(cos(k * TAU / 16.0), 0.0, sin(k * TAU / 16.0)) * (0.8 * ring)
			if bool(op.validate_placement(mid, c, 0.0).ok):
				for item in op.module_def(mid).get("cost", {}):
					S().locker.add(String(item), int(op.module_def(mid).cost[item]))
				var r := op.place_module(mid, c, 0.0, S().bag, S().locker, "surface")
				if bool(r.ok):
					return String(r.id)
	return ""


func _press(name: String) -> void:
	var b: Button = scene.dialogue_ui.buttons.get(name)
	if b and not b.disabled:
		b.pressed.emit()
	await _frames(4)


func _calm() -> void:
	S().planet.qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 2000)
	await _frames(2)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = String(args[0])
	sha = OS.get_environment("QA_SHA")
	if sha == "":
		var o: Array = []
		OS.execute("git", ["rev-parse", "--short", "HEAD"], o)
		sha = String(o[0]).strip_edges() if not o.is_empty() else "local"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	InputSetup.ensure_actions()
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/capture_4o.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.hide_os_cursor = false
	root.add_child(scene)
	current_scene = scene
	await _frames(12)
	var layer := CanvasLayer.new()
	layer.layer = 120
	root.add_child(layer)
	cap_label = Label.new()
	cap_label.add_theme_font_size_override("font_size", 12)
	cap_label.add_theme_color_override("font_color", Color(0.8, 0.95, 0.9))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.02, 0.03, 0.08, 0.8)
	bg.content_margin_left = 8
	bg.content_margin_top = 3
	bg.content_margin_bottom = 3
	cap_label.add_theme_stylebox_override("normal", bg)
	cap_label.anchor_left = 0.0
	cap_label.anchor_right = 1.0
	cap_label.anchor_top = 1.0
	cap_label.anchor_bottom = 1.0
	cap_label.offset_top = -22
	layer.add_child(cap_label)
	var g := S()
	g.location = "planet"
	g.frontier.ensure_seed(SEED)
	scene.player.use_sim_input = true
	_claim("main_01_rescue_lumen")
	await _calm()

	# 1. Marsh entrance after the fix (the z -18 gap).
	await _at(Vector3(43.6, 0.0, -18.0), 40)
	await _shot("4o_01_marsh_gap_fixed", "Marsh gap (x 41.6..44.2, z -18)")
	# 2-5. Settlements.
	var cdb: CivDB = g.civ.cdb
	var n := 2
	for sid in ["verdari_grove", "kharuun_forgehold", "nymari_haven", "ashen_outpost"]:
		g.civ.discover(sid)
		var s := cdb.settlement(sid)
		await _at(Vector3(float(s.center[0]), 0.0, float(s.center[1]) + 2.0), 40)
		await _shot("4o_%02d_%s" % [n, sid], String(s.name))
		n += 1
	# 6. Dialogue with the Verdari elder.
	await _at(Vector3(44.0, 0.0, 20.0), 30)
	scene.settlement_ctl.open_dialogue("thal_verdane")
	await _frames(6)
	await _shot("4o_06_npc_dialogue", "Verdari Grove · Elder Thal Verdane")
	scene.dialogue_ui.close()
	# 7. Daily routine (Kharuun at work, states in the caption).
	var k := cdb.settlement("kharuun_forgehold")
	await _at(Vector3(float(k.center[0]), 0.0, float(k.center[1]) + 3.0), 200)
	var st: Array = []
	for nid in scene.settlement_ctl.npc_nodes:
		if String(cdb.npc(String(nid)).settlement) == "kharuun_forgehold":
			st.append("%s %s" % [String(cdb.npc(String(nid)).name).get_slice(" ", 0), scene.settlement_ctl.npc_state(String(nid))])
	await _shot("4o_07_npc_routine", "Kharuun Forgehold", ", ".join(st))
	# 8. Shelter during rain (Verdari).
	g.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 2000)
	await _at(Vector3(44.0, 0.0, 21.0), 240)
	st = []
	for nid in scene.settlement_ctl.npc_nodes:
		if String(cdb.npc(String(nid)).settlement) == "verdari_grove":
			st.append("%s %s" % [String(cdb.npc(String(nid)).name).get_slice(" ", 0), scene.settlement_ctl.npc_state(String(nid))])
	await _shot("4o_08_npc_shelter_rain", "Verdari Grove in alien rain", ", ".join(st))
	await _calm()
	# 9. Reputation UI.
	g.civ.add_rep("verdari", 30)
	g.civ.add_rep("ashen", -25)
	scene.civ_ui.open_tab("factions")
	await _frames(6)
	await _shot("4o_09_reputation_ui", "Journal · Factions tab")
	scene.civ_ui.close()
	# 10-11. Market UI + buying.
	g.market.add_credits(120)
	await _at(Vector3(47.0, 0.0, 20.6), 20)
	scene.settlement_ctl.open_dialogue("mira_sel")
	await _frames(4)
	await _press("Opt_trade")
	await _shot("4o_10_market_ui", "Grove Market (Mira Sel)", "credits %d" % g.market.credits)
	await _press("Buy_trail_ration")
	await _shot("4o_11_buy_item", "Grove Market (Mira Sel)", "after Buy: credits %d, rations %d" % [g.market.credits, g.bag.count("trail_ration")])
	scene.dialogue_ui.close()
	# 12. Selling factory output at Kharuun.
	g.bag.add("steel_plate", 3)
	await _at(Vector3(float(k.center[0]), 0.0, float(k.center[1]) + 3.0), 10)
	scene.settlement_ctl.open_dialogue(String(cdb.shop("shop_kharuun").npc))
	await _frames(4)
	await _press("Opt_trade")
	await _press("Sell_steel_plate")
	await _shot("4o_12_sell_factory_output", "Kharuun market", "sold a Steel plate: credits %d" % g.market.credits)
	scene.dialogue_ui.close()
	# 13-14. Journal + main story progression.
	for qid in g.quests.ids_in("main"):
		if int(g.quests.def(String(qid)).get("step", 99)) <= 4:
			_claim(String(qid))
	g.quests.accept("vq_wood_roof")
	g.quests.poll()
	scene.civ_ui.open_tab("journal")
	await _frames(6)
	await _shot("4o_13_quest_journal", "Journal · Quests tab")
	scene.civ_ui.open_tab("atlas")
	await _frames(6)
	await _shot("4o_14_main_story", "Journal · Atlas / main story", "stage: %s" % String(g.quests.progression_stage().get("name", "")))
	scene.civ_ui.close()
	# 15-18. The four ancient sites (room 2 of each), 19 a puzzle, 20 combat + loot.
	for id in g.quests.ids_in("main"):
		if String(id).begins_with("main_09"):
			_claim(String(id))
	var dn := 15
	for did in ["sanctuary_lost_roots", "broken_foundry", "drowned_observatory", "silent_archive"]:
		var gate: Array = cdb.dungeon(did).gate
		await _at(Vector3(float(gate[0]), 0.0, float(gate[1]) + 1.2), 8)
		scene.dungeon_ctl.enter(did)
		await _frames(10)
		await _at(scene.dungeon_ctl.room_center(did, 1) + Vector3(-2.0, 0.0, 1.0), 20)
		await _shot("4o_%02d_%s" % [dn, did], String(cdb.dungeon(did).name), "room 2")
		if did == "sanctuary_lost_roots":
			await _at(scene.dungeon_ctl.room_center(did, 1) + Vector3(0.5, 0.0, 1.5), 12)
			await _shot("4o_19_dungeon_puzzle", "Sanctuary · Hall of Light (mirrors)")
			g.dungeons.room(did, String(g.dungeons.room_defs(did)[1].id)).solved = true
			await _at(scene.dungeon_ctl.room_center(did, 2) + Vector3(-3.0, 0.0, 0.0), 30)
			var en: Enemy4O = null
			for e in scene.dungeon_ctl.enemies:
				if is_instance_valid(e.node) and (e.node as Enemy4O).is_alive():
					en = e.node
					break
			if en:
				scene.player.click_orders.lock_target(en)
				en.apply_shot(6)
				await _frames(8)
				await _shot("4o_20_enemy_combat", "Sanctuary · Thorn Court", "Ancient Defender %d HP, locked" % en.hp)
				var guard := 0
				var bag0 := g.bag.to_array().duplicate(true)
				while is_instance_valid(en) and en.is_alive() and guard < 600:
					en.apply_shot(4)
					await _frames(3)
					guard += 1
				await _frames(6)
				await _shot("4o_20b_enemy_loot", "Sanctuary · Thorn Court", "defender down: %s · bag %s -> %s" % [
					scene.hud.toast_text(), str(bag0.map(func(e): return "%s x%d" % [e.item_id, e.count])),
					str(g.bag.to_array().map(func(e): return "%s x%d" % [e.item_id, e.count]))])
		scene.dungeon_ctl.leave()
		await _frames(8)
		dn += 1
	# 21. Base defense construction (Build Mode ghost of a Pulse Turret).
	var base := Vector3(5.0, 0.0, 8.0)
	await _at(base, 20)
	var pu := _place("power_unit", base + Vector3(2.4, 0.0, 0.0))
	if pu != "":
		g.outpost.structures[pu].power_ms = 170000
	_place("defense_wall", base + Vector3(0.0, 0.0, 4.0))
	scene.defense_ctl.sync_all()
	scene.outpost_ctl.toggle_build_mode()
	await _frames(4)
	var turret_at := base + Vector3(2.0, 0.0, 2.6)
	scene.outpost_ctl.set_ghost_for_test("defense_turret", turret_at, 0.0)
	await _frames(6)
	await _shot("4o_21_defense_construction", "Landing base · Build Mode", "Pulse Turret ghost")
	scene.outpost_ctl.toggle_build_mode()
	var tsid := _place("defense_turret", turret_at)
	if tsid != "":
		g.defense.ammo[tsid] = 40
	scene.defense_ctl.sync_all()
	# 22-23. Active raid with a guarding companion.
	var uid := g.comp.create_instance("moss_shellback", "captured")
	scene.companion_ctl.ui_action("summon", uid)
	await _frames(10)
	g.defense.start_raid()
	g.defense.raid.ms = 1
	for i in 90:
		await physics_frame
		if g.defense.phase() == "APPROACH":
			g.defense.raid.ms = 1
	await _frames(90)
	await _shot("4o_22_active_raid", "Landing base raid", "phase %s, raiders %d, turret shots %d" % [g.defense.phase(), scene.defense_ctl.raiders.size(), scene.defense_ctl.shots_fired])
	scene.companion_ctl.ui_action("mode", uid, "guard")
	await _frames(60)
	var cp: Vector3 = scene.companion_ctl.actor.global_position if scene.companion_ctl.actor else Vector3.ZERO
	await _shot("4o_23_companion_defense", "Landing base raid", "Moss Shellback guarding at (%.1f, %.1f)" % [cp.x, cp.z])
	var f := FileAccess.open("%s/captions.json" % out_dir, FileAccess.WRITE)
	f.store_string(JSON.stringify(captions, "\t"))
	f.close()
	if scene.saver:
		scene.saver.delete_save()
	quit(0)
