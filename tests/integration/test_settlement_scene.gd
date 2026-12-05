extends "res://tests/integration/test_forest_landing.gd"
## Phase 4O settlements in the main scene (F5), real physics at 60 Hz, sim input:
## four settlements built once with stable ids and colliders, streamed active near
## the explorer only, discovery by walking in, no Frontier props inside, NPC routines
## (WORK -> TALK/TRADE, rain SHELTER, alert DEFEND/ALERT, RETURN), E opens the
## dialogue (modal, Esc closes), quest accept / turn-in through the panel buttons,
## trade buy / sell through the panel, settlements off underground, save + reload.

const CIV_SAVE := "user://test_saves/settlement_it.json"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = CIV_SAVE
	scene.saver = SaveService.new(CIV_SAVE)
	scene.saver.delete_save()
	scene.enemy.ai_enabled = false
	await _built()
	await _discover_and_stream()
	await _ambient_and_alerts()
	await _routines()
	await _dialogue_and_quest()
	await _trade()
	await _journal_ui()
	await _underground_off()
	await _save_reload()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func S() -> SettlementController:
	return scene.settlement_ctl


func _tp(p: Vector3, frames := 8) -> void:
	player.reset_to(p)
	scene.frontier_ctl.ensure_floor_for(p)
	scene.camera_rig.snap_to_target()
	await t.physics_frames(frames)


func _built() -> void:
	var root := scene.get_node_or_null("Level/Settlements")
	t.check(root != null and root.get_child_count() == 4, "Level/Settlements holds 4 settlements")
	var ids := {}
	var bodies := 0
	for n in root.get_children():
		ids[String(n.name)] = true
		for b in n.get_node("Buildings").get_children():
			if b is StaticBody3D and (b as StaticBody3D).collision_layer == 1:
				bodies += 1
	t.check(ids.has("Settlement_verdari_grove") and ids.has("Settlement_kharuun_forgehold") and ids.has("Settlement_nymari_haven")
		and ids.has("Settlement_ashen_outpost"), "stable settlement node names")
	t.check(bodies == 16, "16 buildings with world-layer colliders (%d)" % bodies)
	t.check(S().npc_nodes.size() == 16, "16 NPC actors")
	t.check(not S().is_active("verdari_grove") and not S().is_active("ashen_outpost"), "far away at the ship: all settlements inactive")
	var nymari := scene.get_node("Level/Settlements/Settlement_nymari_haven/Buildings")
	t.check(nymari.get_child_count() == 4, "no duplicate buildings")


func _discover_and_stream() -> void:
	await _tp(Vector3(44.0, 0.0, 10.0), 12)
	t.check(S().is_active("verdari_grove") and not S().is_active("ashen_outpost"), "near the grove: Verdari Grove active, Ashen outpost not")
	t.check(not state.civ.is_discovered("verdari_grove"), "not discovered before entering")
	var ok := await _walk([Vector3(44.0, 0.0, 14.0), Vector3(44.0, 0.0, 16.5)], 600)
	await t.physics_frames(4)
	t.check(ok and state.civ.is_discovered("verdari_grove"), "walking through the gate discovers Verdari Grove")
	t.check(scene.hud.toast_text().contains("Verdari Grove"), "discovery toast (%s)" % scene.hud.toast_text())
	t.check(state.quests.status("main_02_first_contact") == QuestState.IN_PROGRESS, "First Contact: explore objective done")
	# No procedural Frontier props / nodes inside the settlement footprint.
	var inside := 0
	for k in scene.frontier_ctl.resident:
		var spec: Dictionary = scene.frontier_ctl.resident[k].get("spec", {})
		for group in ["nodes", "props", "harvest_nodes"]:
			for n in spec.get(group, []):
				if String(n.get("kind", "")) != "trail_lamp" and CivDB.load_default().settlement_at(n.position.x, n.position.z, 1.0) != "":
					inside += 1
	t.check(inside == 0, "no Frontier nodes or props inside the grove (%d)" % inside)
	# Building colliders block the explorer.
	await _tp(Vector3(41.0, 0.0, 21.2), 4)
	var r := await _walk([Vector3(41.0, 0.0, 17.0)], 200)
	t.check(not r and player.global_position.z > 19.2, "the Root Longhouse wall blocks the explorer (z %.2f)" % player.global_position.z)


func _ambient_and_alerts() -> void:
	var dbg: Dictionary = S().debug()
	t.check(bool(dbg.ambient.get("verdari_grove", false)) and not bool(dbg.ambient.get("ashen_outpost", true)),
		"ambient loop plays in the active grove only (%s)" % str(dbg.ambient))
	var amb: AudioStreamPlayer3D = S().ambient["verdari_grove"]
	t.check(amb.stream is AudioStreamWAV and (amb.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "settlement ambient is a forward loop")
	# Hostile standing inside the grove raises its alert; NPCs go ALERT/DEFEND.
	var rep0 := state.civ.reputation("verdari")
	state.civ.add_rep("verdari", -100 - rep0)
	await t.physics_frames(6)
	t.check(state.civ.alert_ms.has("verdari_grove") and scene.hud.toast_text().contains("alert"), "a Hostile explorer inside puts the grove on alert (%s)" % scene.hud.toast_text())
	await t.physics_frames(30)
	var alerted := 0
	for nid in S().npc_runtime:
		if String(CivDB.load_default().npc(nid).settlement) == "verdari_grove" and String(S().npc_runtime[nid].state) in ["ALERT", "DEFEND"]:
			alerted += 1
	t.check(alerted > 0, "grove NPCs react to the alert (%d)" % alerted)
	state.civ.add_rep("verdari", rep0 - state.civ.reputation("verdari"))
	state.civ.alert_ms.clear()
	await t.physics_frames(4)
	t.check(not state.civ.alert_ms.has("verdari_grove"), "standing restored: no new alert")


## Puts the clock at a day fraction inside a calm stretch (no rain).
func _calm_at(frac: float) -> bool:
	var pl: PlanetState = state.planet
	var s: Dictionary = pl.seg
	var day := pl.day_ms()
	for i in 400:
		var off := posmod(int(frac * day) - int(s.start_ms) % day, day)
		if off < int(s.calm_ms) - 15000:
			pl.seg = s
			pl.seg_idx = int(s.idx)
			pl.seg_start_ms = int(s.start_ms)
			pl.world_ms = int(s.start_ms) + off
			pl._apply_views()
			return true
		s = pl._make_segment(int(s.idx) + 1, int(s.start_ms) + int(s.total_ms))
	return false


func _routines() -> void:
	var pl: PlanetState = state.planet
	var mira: Node3D = S().npc_nodes["mira_sel"]
	_calm_at(0.30)
	await t.physics_frames(2)
	t.check(S().npc_state("mira_sel") in ["WORK", "WALK"], "morning: Mira works or walks to work (%s)" % S().npc_state("mira_sel"))
	var p0 := mira.global_position
	_calm_at(0.47)
	var moved := false
	for i in 500:
		await t.physics_frame
		if S().npc_state("mira_sel") == "WALK":
			moved = true
	t.check(moved and mira.global_position.distance_to(p0) > 1.0 and S().npc_state("mira_sel") == "TALK",
		"midday: Mira walks to the plaza and talks (%s, moved %.1f m)" % [S().npc_state("mira_sel"), mira.global_position.distance_to(p0)])
	pl.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 2000)
	for i in 260:
		await t.physics_frame
	var lys := S().npc_state("lys_hollow")
	t.check(lys == "SHELTER" or lys == "REST" or lys == "WALK", "rain: Lys shelters / rests (%s)" % lys)
	pl.qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 0)
	_calm_at(0.30)
	await t.physics_frames(300)
	state.civ.raise_alert("verdari_grove", 3000)
	await t.physics_frames(4)
	t.check(S().npc_state("thal_verdane") in ["ALERT", "WALK"], "alert: the elder takes cover (%s)" % S().npc_state("thal_verdane"))
	var saw_alert := false
	var saw_return := false
	for i in 600:
		await t.physics_frame
		var o := S().npc_state("orun_moss")
		saw_alert = saw_alert or o == "ALERT"
		if saw_alert and o == "RETURN":
			saw_return = true
			break
	t.check(saw_alert and saw_return, "Orun takes cover at home, then RETURNs to the planters after the alert")


func _dialogue_and_quest() -> void:
	_calm_at(0.30)
	await t.physics_frames(120)
	var thal: Node3D = S().npc_nodes["thal_verdane"]
	await _tp(thal.global_position + Vector3(0, 0, 1.2), 6)
	await _aim(thal.global_position)
	await t.physics_frames(2)
	t.check(scene.interact_target != null and scene.interact_target.kind == "npc_talk" and scene._prompt_text().contains("Thal Verdane"),
		"E prompt on the elder (%s)" % scene._prompt_text())
	await _press(&"interact")
	await t.physics_frames(2)
	var D := scene.dialogue_ui
	t.check(D.is_open() and D.npc_id == "thal_verdane" and player.ui_modal_open and S().npc_state("thal_verdane") == "TALK",
		"E opens the dialogue (modal, the elder turns to TALK)")
	t.check(state.quests.status("main_02_first_contact") == QuestState.CLAIMED and state.civ.reputation("verdari") >= 15,
		"talking to the elder completes First Contact (Verdari %d)" % state.civ.reputation("verdari"))
	t.check(D.buttons.has("Opt_lore") and D.buttons.has("Quest_accept_vq_wood_roof"), "dialogue offers lore + the elder's quest")
	(D.buttons["Opt_lore"] as Button).pressed.emit()
	t.check(D.line.contains("Sanctuary"), "lore line")
	(D.buttons["Quest_accept_vq_wood_roof"] as Button).pressed.emit()
	t.check(state.quests.status("vq_wood_roof") == QuestState.ACCEPTED, "Accept button accepts Mending the Longhouse")
	var p0 := player.global_position
	player.sim_move = Vector2(1, 0)
	await t.physics_frames(20)
	player.sim_move = Vector2.ZERO
	t.check(player.global_position.distance_to(p0) < 0.05, "no movement while the dialogue is open")
	await _press(&"star_map_close")
	await t.physics_frames(2)
	t.check(not D.is_open() and not player.ui_modal_open and S().talking_to == "", "Esc closes the dialogue")
	state.bag.add("alien_wood", 4)
	await t.physics_frames(40)
	t.check(state.quests.status("vq_wood_roof") == QuestState.COMPLETED, "4 alien wood: quest complete")
	await _press(&"interact")
	await t.physics_frames(2)
	var c0 := state.market.credits
	t.check(D.buttons.has("Quest_claim_vq_wood_roof"), "Turn in button")
	(D.buttons["Quest_claim_vq_wood_roof"] as Button).pressed.emit()
	t.check(state.quests.status("vq_wood_roof") == QuestState.CLAIMED and state.market.credits == c0 + 35 and state.bag.count("alien_wood") == 0,
		"turn in: wood delivered, +35 Star Credits")
	await _press(&"star_map_close")


func _trade() -> void:
	var mira: Node3D = S().npc_nodes["mira_sel"]
	await _tp(mira.global_position + Vector3(0, 0, 1.2), 6)
	await _aim(mira.global_position)
	await _press(&"interact")
	await t.physics_frames(2)
	var D := scene.dialogue_ui
	t.check(D.is_open() and D.npc_id == "mira_sel" and D.buttons.has("Opt_trade"), "Mira: Trade option")
	(D.buttons["Opt_trade"] as Button).pressed.emit()
	t.check(D.view == "trade" and D.buttons.has("Buy_fruit_forest"), "trade view lists the stall")
	state.bag.load_array([])
	var c0 := state.market.credits
	var p := state.market.buy_price("shop_verdari", "fruit_forest", state.civ.price_factors("verdari"))
	(D.buttons["Buy_fruit_forest"] as Button).pressed.emit()
	t.check(state.bag.count("fruit_forest") == 1 and state.market.credits == c0 - p, "Buy: +1 fruit, -%d cr" % p)
	t.check(D.buttons.has("Sell_fruit_forest"), "the fruit appears in the Sell list")
	var c1 := state.market.credits
	(D.buttons["Sell_fruit_forest"] as Button).pressed.emit()
	t.check(state.bag.count("fruit_forest") == 0 and state.market.credits > c1 and state.market.credits < c0, "Sell: fruit gone, paid back less than it cost")
	await _press(&"star_map_close")
	t.check(D.is_open() and D.view == "talk", "Esc from Trade goes back to Talk")
	await _press(&"star_map_close")
	t.check(not D.is_open(), "second Esc closes")


func _journal_ui() -> void:
	var U := scene.civ_ui
	t.check(U.tracker.visible and U.tracker_text().contains("Star Credits") and U.tracker_text().contains("The Trade Road") and U.tracker_text().contains("Reach the Ashen"),
		"HUD tracker: credits + tracked main quest (%s)" % U.tracker_text().replace("\n", " / "))
	await _press(&"toggle_journal")
	await t.physics_frames(2)
	t.check(U.is_open() and U.tab == "journal" and player.ui_modal_open and not U.tracker.visible, "[F2] opens the Quest Journal (modal, tracker hidden)")
	t.check(U.buttons.has("Q_main_01_rescue_lumen") and U.buttons.has("Q_main_03_trade_road"), "journal lists the main story")
	(U.buttons["Cat_faction"] as Button).pressed.emit()
	t.check(U.category == "faction" and U.buttons.has("Q_vq_wood_roof"), "Faction category lists Verdari quests")
	(U.buttons["Q_vq_wood_roof"] as Button).pressed.emit()
	t.check(U.selected_qid == "vq_wood_roof", "selecting a quest shows its details")
	var fr: Array = U.debug().frame
	t.check(fr[0] >= 0 and fr[1] >= 0 and fr[0] + fr[2] <= 1280 and fr[1] + fr[3] <= 720, "journal fits 1280x720 (%s)" % str(fr))
	await _press(&"toggle_factions")
	await t.physics_frames(2)
	t.check(U.is_open() and U.tab == "factions", "[F4] switches to the Faction Directory")
	t.check(int(U.debug().emblems) == 4, "Faction Directory shows the 4 faction emblems")
	await _press(&"toggle_inventory")
	await t.physics_frames(2)
	t.check(scene.phase4j_ui.is_open() and not U.is_open(), "[I] opens the inventory and closes the directory (one modal)")
	await _press(&"star_map_close")
	await t.physics_frames(2)
	t.check(not scene.phase4j_ui.is_open() and not player.ui_modal_open, "Esc closes")
	var mk: Array = scene.hud.minimap.civ_markers
	var found := mk.filter(func(m): return bool(m.found) and String(m.kind) == "settlement").size()
	t.check(mk.size() == 8 and found == 1, "minimap: 4 settlement + 4 site markers, the grove found (%d)" % found)
	for res in [Vector2i(800, 600), Vector2i(960, 540), Vector2i(1920, 1080), Vector2i(1280, 720)]:
		scene.get_viewport().size = res
		await t.process_frame
		for tb in ["journal", "factions", "atlas", "defense"]:
			U.open_tab(tb)
			U._layout()
			await t.process_frame
			await t.process_frame
			var vis := U._frame.get_viewport_rect()
			t.check(vis.grow(1.0).encloses(U._frame.get_global_rect()), "%s tab fits %dx%d (%s in %s)" % [tb, res.x, res.y, str(U._frame.get_global_rect()), str(vis)])
			U.close()
		scene.dialogue_ui.open_npc("mira_sel")
		await t.process_frame
		await t.process_frame
		var dv := scene.dialogue_ui._frame.get_viewport_rect()
		t.check(dv.grow(1.0).encloses(scene.dialogue_ui._frame.get_global_rect()), "dialogue fits %dx%d" % [res.x, res.y])
		scene.dialogue_ui.close()
	await t.physics_frames(2)


func _underground_off() -> void:
	await _tp(Vector3(46.0, 0.0, 1.5), 6)
	var ok: bool = scene.cave_ctl.enter_cave()
	await t.physics_frames(10)
	t.check(ok and not S().is_active("verdari_grove") and not (S().nodes["verdari_grove"] as Node3D).visible, "underground: settlements off")
	scene.cave_ctl.exit_cave()
	await t.physics_frames(10)


func _save_reload() -> void:
	await _tp(Vector3(44.0, 0.0, 12.0), 8)
	var credits := state.market.credits
	var rep := state.civ.reputation("verdari")
	await _press(&"save_game")
	await t.physics_frames(4)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(CIV_SAVE))
	t.check(saved is Dictionary and saved.has("economy_4o") and int(saved.economy_4o.credits) == credits, "K writes the 4O blocks (%s)" % scene.saver.last_error)
	state.market.credits = 1
	state.civ.add_rep("verdari", -60)
	scene.load_game()
	await t.physics_frames(8)
	state = scene.state
	t.check(state.market.credits == credits and state.civ.reputation("verdari") == rep and state.civ.is_discovered("verdari_grove")
		and state.quests.status("vq_wood_roof") == QuestState.CLAIMED, "save + reload keeps credits, standing, discovery, quests",
		"cr %d/%d rep %d/%d disc %s q %s" % [state.market.credits, credits, state.civ.reputation("verdari"), rep, state.civ.is_discovered("verdari_grove"), state.quests.status("vq_wood_roof")])
	t.check(scene.get_node("Level/Settlements").get_child_count() == 4 and S().npc_nodes.size() == 16, "reload: no duplicated settlements or NPCs")
