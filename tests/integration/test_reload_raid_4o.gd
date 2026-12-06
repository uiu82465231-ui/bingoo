extends "res://tests/integration/test_forest_landing.gd"
## Phase 4O P1 regressions in the main scene (F5):
##  A. Ten loads in a row free every replaced GameState1B (QuestState must not keep its owner
##     alive through a strong back-reference), the live QuestState points at the live state,
##     and quests still progress after the loads.
##  B. A SaveV3 whose raid is ASSAULT (or WARNING / APPROACH) with no raiders, or with raiders
##     that do not match its wave, is rejected as INVALID: the running game and the file on disk
##     are unchanged. A real mid-raid save made by the game, and older valid saves, still load.
## Saves live under user://test_saves/ only.

const RL_SAVE := "user://test_saves/reload_raid_4o.json"
const FIX := "res://tests/fixtures/saves/"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = RL_SAVE
	scene.saver = SaveService.new(RL_SAVE)
	scene.saver.delete_save()
	scene.autosave = false
	await _reload_frees_old_states()
	await _raid_without_raiders_rejected()
	await _valid_saves_still_load()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func _claim(gs: GameState1B, qid: String) -> void:
	var prog: Array = []
	for o in gs.quests.def(qid).objectives:
		prog.append(int(o.get("count", 1)))
	gs.quests.records[qid] = {"status": QuestState.CLAIMED, "progress": prog, "done": 1, "cooldown_ms": 0}


## Raider rows as "kind:hp:lane" (JSON numbers come back as floats).
func _raider_rows(rows: Array) -> Array:
	return rows.map(func(r): return "%s:%d:%d" % [String(r.kind), int(r.hp), int(r.lane)])


func _snap(gs: GameState1B) -> String:
	return JSON.stringify(SaveService.new("user://test_saves/reload_raid_snap.json").snapshot(gs))


# --- A. reload lifecycle --------------------------------------------------------------------

func _reload_frees_old_states() -> void:
	_claim(scene.state, "main_01_rescue_lumen")
	t.check(scene.save_game("test"), "A: base save written")
	state = null   # harness var from _boot(): the test itself must not pin the boot state
	var olds: Array = []
	var loads_ok := 0
	for i in 10:
		olds.append(weakref(scene.state))
		if scene.load_game() == SaveService.Status.OK:
			loads_ok += 1
		await t.physics_frames(2)
	await t.process_frame
	await t.physics_frames(4)
	var alive := 0
	var alive_idx: Array = []
	for i in olds.size():
		if (olds[i] as WeakRef).get_ref() != null:
			alive += 1
			alive_idx.append(i)
	t.check(loads_ok == 10, "A: ten loads in a row succeed (%d/10)" % loads_ok)
	t.check(alive == 0, "A: every replaced GameState1B is freed after 10 loads", "%d of 10 old states still alive (load #%s)" % [alive, str(alive_idx)])
	var gs: GameState1B = scene.state
	t.check(gs.quests.gs == gs, "A: the live QuestState reads the live GameState1B")
	# Quests still work on the loaded state: First Contact (explore + talk), paid on completion.
	var c0 := gs.market.credits
	gs.civ.discover("verdari_grove")
	gs.quests.event("talk", "thal_verdane", 1)
	gs.quests.poll()
	var st := gs.quests.status("main_02_first_contact")
	t.check(st in [QuestState.COMPLETED, QuestState.CLAIMED], "A: First Contact progresses after the loads (%s)" % st)
	# A deliver quest reads the live bag (predicate through QuestState.gs).
	var acc: Dictionary = gs.quests.accept("vq_wood_roof")
	gs.bag.add("alien_wood", 4)
	gs.quests.poll()
	var cl: Dictionary = gs.quests.claim("vq_wood_roof")
	t.check(bool(acc.ok) and bool(cl.ok) and gs.bag.count("alien_wood") == 0 and gs.market.credits > c0,
		"A: a deliver quest takes items from the live bag and pays (%d -> %d cr)" % [c0, gs.market.credits])


# --- B. raid phases need their raiders --------------------------------------------------------

func _place_module(mid: String, near: Vector3) -> String:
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


func _raid_without_raiders_rejected() -> void:
	var gs: GameState1B = scene.state
	var base := Vector3(5.0, 0.0, 8.0)
	scene.player.reset_to(base)
	var pu := _place_module("power_unit", base + Vector3(2.4, 0.0, 0.0))
	if pu != "":
		gs.outpost.structures[pu].power_ms = 170000
	var ts := _place_module("defense_turret", base + Vector3(2.0, 0.0, 2.0))
	gs.defense.sync_structures()
	scene.defense_ctl.sync_all()
	t.check(ts != "" and gs.defense.start_raid(), "B: a raid starts at a base with a turret")
	# Run the real raid into ASSAULT (game time), wound one raider through the scene.
	gs.defense.raid.ms = 1
	for i in 600:
		await t.physics_frame
		if gs.defense.phase() == "APPROACH":
			gs.defense.raid.ms = 1
		if gs.defense.phase() == "ASSAULT":
			break
	await t.physics_frames(4)
	var rd: Array = scene.defense_ctl.raiders.values().filter(func(e): return is_instance_valid(e) and (e as Enemy4O).is_alive())
	if not rd.is_empty():
		(rd[0] as Enemy4O).apply_shot(2)
	await t.physics_frames(2)
	t.check(gs.defense.phase() == "ASSAULT" and gs.defense.raiders_alive() > 0, "B: the game raid reached ASSAULT with live raiders (%d)" % gs.defense.raiders_alive())
	# A real mid-raid save made by the game loads back as the same raid.
	t.check(scene.save_game("test"), "B: mid-raid save written by the game")
	var good_text := FileAccess.get_file_as_string(RL_SAVE)
	var good: Dictionary = JSON.parse_string(good_text)
	var hist0 := (good.defense_4o.history as Array).size()
	t.check(scene.load_game() == SaveService.Status.OK and scene.state.defense.phase() == "ASSAULT"
		and scene.state.defense.raiders_alive() == gs.defense.raiders_alive()
		and _raider_rows(scene.state.defense.raid.raiders) == _raider_rows(good.defense_4o.raid.raiders),
		"B: the game's mid-raid save reloads: ASSAULT, the same raiders and HP")
	await t.physics_frames(2)
	# Forged / broken raid blocks: each one must be INVALID, game and file untouched.
	var cases := [
		["ASSAULT with no raiders", func(d): d.defense_4o.raid.raiders = []],
		["APPROACH with no raiders", func(d): d.defense_4o.raid.phase = "APPROACH"; d.defense_4o.raid.raiders = []],
		["WARNING with no raiders", func(d): d.defense_4o.raid.phase = "WARNING"; d.defense_4o.raid.raiders = []],
		["ASSAULT with raiders that are not its wave", func(d): d.defense_4o.raid.raiders = [d.defense_4o.raid.raiders[0]]],
		["ASSAULT already carrying a result", func(d): d.defense_4o.raid.result = "won"],
		["RETREAT with no recorded result", func(d): d.defense_4o.raid.phase = "RETREAT"; d.defense_4o.raid.result = ""],
	]
	for c in cases:
		var d: Dictionary = JSON.parse_string(good_text)
		(c[1] as Callable).call(d)
		var forged := JSON.stringify(d, "\t")
		var f := FileAccess.open(RL_SAVE, FileAccess.WRITE)
		f.store_string(forged)
		f.close()
		var live_before := _snap(scene.state)
		var live_obj: GameState1B = scene.state
		var st := scene.load_game()
		var live_after := _snap(scene.state)
		var file_after := FileAccess.get_file_as_string(RL_SAVE)
		t.check(st == SaveService.Status.INVALID and scene.state == live_obj and live_before == live_after and file_after == forged,
			"B: %s -> INVALID, running game and file unchanged" % String(c[0]),
			"status %s, state kept %s, snapshot same %s, file same %s" % [SaveService.status_name(st), scene.state == live_obj, live_before == live_after, file_after == forged])
		# A load attempt locks saving (file kept); the forged raid is never counted as won.
		t.check((scene.state.defense.history as Array).size() == hist0, "B: %s is not counted as a won raid" % String(c[0]))
		scene.save_locked = false
	# Put the game's own save back: still loads after the rejected attempts.
	var g := FileAccess.open(RL_SAVE, FileAccess.WRITE)
	g.store_string(good_text)
	g.close()
	t.check(scene.load_game() == SaveService.Status.OK and scene.state.defense.phase() == "ASSAULT", "B: the game's own mid-raid save still loads after the rejected files")
	await t.physics_frames(8)
	# The raid then plays out normally: kill the raiders, won exactly once.
	for e in scene.defense_ctl.raiders.values():
		var guard := 0
		while is_instance_valid(e) and (e as Enemy4O).is_alive() and guard < 80:
			(e as Enemy4O).apply_shot(5)
			guard += 1
	await t.physics_frames(30)
	var h: Array = scene.state.defense.history
	t.check(h.size() == hist0 + 1 and String(h[-1].result) == "won", "B: the reloaded raid is won once by killing its raiders")
	scene.state.defense.raid = DefenseState._idle_raid()
	scene.defense_ctl.apply_world()


# --- valid older saves ---------------------------------------------------------------------

func _valid_saves_still_load() -> void:
	for fname in ["save_v1_from_1b.json", "save_v2_from_2a.json", "save_v3_4n_web.json", "save_v3_4o_loop.json", "save_v3_4o_defense.json"]:
		var text := FileAccess.get_file_as_string(FIX + fname)
		var f := FileAccess.open(RL_SAVE, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var st := scene.load_game()
		await t.physics_frames(2)
		t.check(st == SaveService.Status.OK, "valid %s still loads" % fname, scene.saver.last_error)
		scene.save_locked = false
