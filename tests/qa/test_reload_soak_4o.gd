extends SceneTree
## Phase 4O reload soak (P1 hotfix): the main scene loads the same save 100 times.
##   godot --headless --path . -s res://tests/qa/test_reload_soak_4o.gd [-- 100]
## After a 5-load warm-up it samples nodes / orphan nodes / objects / static RAM and checks, at
## 10, 50 and 100 loads, that every replaced GameState1B has been freed (weak references) and
## that nothing grows from load to load. Afterwards Quest, NPC (dialogue, no duplicate actors),
## Trading and a full Raid still work on the live state. Saves under user://test_saves/ only.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SAVE := "user://test_saves/reload_soak_4o.json"

var scene: ForestLanding
var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, name: String, detail := "") -> void:
	if ok:
		passed += 1
		print("  ok   " + name)
	else:
		failed += 1
		print("  FAIL " + name + ((" — " + detail) if detail != "" else ""))


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _metrics() -> Dictionary:
	return {"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)}


func _claim(gs: GameState1B, qid: String) -> void:
	var prog: Array = []
	for o in gs.quests.def(qid).objectives:
		prog.append(int(o.get("count", 1)))
	gs.quests.records[qid] = {"status": QuestState.CLAIMED, "progress": prog, "done": 1, "cooldown_ms": 0}


func _place(mid: String, near: Vector3) -> String:
	var op := scene.state.outpost
	for ring in 14:
		for k in 16:
			var c := near + Vector3(cos(k * TAU / 16.0), 0.0, sin(k * TAU / 16.0)) * (0.8 * ring)
			if bool(op.validate_placement(mid, c, 0.0).ok):
				for item in op.module_def(mid).get("cost", {}):
					scene.state.locker.add(String(item), int(op.module_def(mid).cost[item]))
				var r := op.place_module(mid, c, 0.0, scene.state.bag, scene.state.locker, "surface")
				if bool(r.ok):
					return String(r.id)
	return ""


func _run() -> void:
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	var total := int(args[0]) if args.size() > 0 else 100
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE
	scene.load_save_on_start = false
	scene.enemy_ai_enabled = false
	scene.hide_os_cursor = false
	root.add_child(scene)
	current_scene = scene
	await _frames(6)
	scene.saver = SaveService.new(SAVE)
	scene.saver.delete_save()
	scene.autosave = false
	scene.player.use_sim_input = true
	# A save with quests, a found settlement, credits and a powered base with a turret.
	var gs: GameState1B = scene.state
	_claim(gs, "main_01_rescue_lumen")
	gs.civ.discover("verdari_grove")
	gs.market.add_credits(200)
	var base := Vector3(5.0, 0.0, 8.0)
	scene.player.reset_to(base)
	var pu := _place("power_unit", base + Vector3(2.4, 0.0, 0.0))
	if pu != "":
		gs.outpost.structures[pu].power_ms = 170000
	var ts := _place("defense_turret", base + Vector3(2.0, 0.0, 2.0))
	if ts != "":
		gs.defense.ammo[ts] = 40
	gs.defense.sync_structures()
	scene.defense_ctl.sync_all()
	gs = null
	check(scene.save_game("soak"), "soak save written (turret %s)" % ts)
	print("=== reload soak: %d loads after a 5-load warm-up ===" % total)
	for i in 5:
		scene.load_game()
		await _frames(3)
	await process_frame
	await _frames(4)
	var m0 := _metrics()
	print("after warm-up: %s" % str(m0))
	var refs: Array = []
	var marks := {10: true, 50: true, 100: true}
	var samples := {}
	var load_fail := 0
	for i in range(1, total + 1):
		refs.append(weakref(scene.state))
		if scene.load_game() != SaveService.Status.OK:
			load_fail += 1
		await _frames(3)
		if marks.has(i) or i == total:
			await process_frame
			await _frames(4)
			var alive := 0
			for w in refs:
				if (w as WeakRef).get_ref() != null:
					alive += 1
			var m := _metrics()
			# The soak itself holds one WeakRef object per load (to prove the old states are gone);
			# they are not game objects, so they are taken out of the object count.
			m.objects -= refs.size()
			samples[i] = m
			print("after %d loads: alive old states %d · %s (objects without the soak's WeakRefs)" % [i, alive, str(m)])
			check(alive == 0, "%d loads: every replaced GameState1B freed" % i, "%d of %d still alive" % [alive, refs.size()])
			check(scene.state.quests.gs == scene.state, "%d loads: QuestState points at the live state" % i)
			check(m.nodes <= m0.nodes and m.orphans <= m0.orphans, "%d loads: node / orphan count not above the warm-up (%d / %d vs %d / %d)" % [i, m.nodes, m.orphans, m0.nodes, m0.orphans])
			check(m.objects <= m0.objects + 50 and m.static_mb <= m0.static_mb + 2.0,
				"%d loads: objects and static RAM flat (%d vs %d objects, %.1f vs %.1f MB)" % [i, m.objects, m0.objects, m.static_mb, m0.static_mb])
	check(load_fail == 0, "all %d loads returned OK" % total, "%d failed" % load_fail)
	# Settle (toasts / tweens from the loads finish) and sample again.
	var t_end := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < t_end:
		await process_frame
	var ms := _metrics()
	ms.objects -= refs.size()
	print("after settling 5 s (objects without the soak's %d WeakRefs): %s" % [refs.size(), str(ms)])
	check(ms.nodes <= m0.nodes and ms.orphans == 0 and ms.objects <= m0.objects + 50 and ms.static_mb <= m0.static_mb + 2.0,
		"after settling: nodes %d / orphans %d / objects %d / static %.1f MB vs warm-up %d / %d / %d / %.1f" % [ms.nodes, ms.orphans, ms.objects, ms.static_mb, m0.nodes, m0.orphans, m0.objects, m0.static_mb])
	if samples.has(10) and samples.has(total):
		var a: Dictionary = samples[10]
		var b: Dictionary = samples[total]
		check(b.nodes - a.nodes <= 0 and b.objects - a.objects <= 50 and b.static_mb - a.static_mb <= 1.0,
			"no growth from load 10 to load %d (nodes %+d, objects %+d, static %+.1f MB)" % [total, b.nodes - a.nodes, b.objects - a.objects, b.static_mb - a.static_mb])
	# --- systems on the live state after the loads ---
	gs = scene.state
	# Quest: First Contact (explore + talk) then a deliver quest from the live bag.
	gs.quests.event("talk", "thal_verdane", 1)
	gs.quests.poll()
	var acc: Dictionary = gs.quests.accept("vq_wood_roof")
	gs.bag.add("alien_wood", 4)
	gs.quests.poll()
	var cl: Dictionary = gs.quests.claim("vq_wood_roof")
	check(gs.quests.is_claimed("main_02_first_contact") and bool(acc.ok) and bool(cl.ok) and gs.bag.count("alien_wood") == 0,
		"Quest after %d loads: First Contact completes, a deliver quest takes the wood and pays" % total)
	# NPC: one actor per NPC, all valid, dialogue opens on the live state.
	var sc: SettlementController = scene.settlement_ctl
	var valid := 0
	for nid in sc.npc_nodes:
		if is_instance_valid(sc.npc_nodes[nid]) and (sc.npc_nodes[nid] as Node).is_inside_tree():
			valid += 1
	var talk_nodes := 0
	for n in get_nodes_in_group("interactables"):
		if (n as Interactable).kind == "npc_talk":
			talk_nodes += 1
	scene.player.reset_to(Vector3(47.0, 0.0, 20.6))
	await _frames(10)
	sc.open_dialogue("mira_sel")
	await _frames(3)
	check(valid == 16 and talk_nodes == 16 and scene.dialogue_ui.is_open() and sc.talking_to == "mira_sel",
		"NPC after %d loads: 16 actors, 16 talk points (no duplicates), dialogue opens" % total, "valid %d talk %d" % [valid, talk_nodes])
	# Trading: buy one item, credits and bag move once.
	var c0 := gs.market.credits
	var rb: Dictionary = gs.market.buy("shop_verdari", "trail_ration", 1, gs.bag, gs.civ.price_factors("verdari"))
	check(bool(rb.get("ok", false)) and gs.market.credits < c0 and gs.bag.count("trail_ration") == 1,
		"Trading after %d loads: buy a Trail ration (%d -> %d cr)" % [total, c0, gs.market.credits], str(rb))
	scene.dialogue_ui.close()
	# Raid: start, run to ASSAULT, kill the raiders, won once.
	scene.player.reset_to(base)
	await _frames(6)
	var h0 := (gs.defense.history as Array).size()
	var started := gs.defense.start_raid()
	for i in 900:
		if gs.defense.phase() == "ASSAULT":
			break
		if int(gs.defense.raid.ms) > 1:
			gs.defense.raid.ms = 1
		await physics_frame
	await _frames(6)
	for e in scene.defense_ctl.raiders.values():
		var guard := 0
		while is_instance_valid(e) and (e as Enemy4O).is_alive() and guard < 80:
			(e as Enemy4O).apply_shot(5)
			guard += 1
	await _frames(20)
	var h: Array = gs.defense.history
	check(started and h.size() == h0 + 1 and String(h[-1].result) == "won", "Raid after %d loads: started, ASSAULT, won once" % total)
	scene.saver.delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
