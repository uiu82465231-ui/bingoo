extends RefCounted
## Phase 4W-02E: morale and labour run on elapsed time (not physics frames), care recovers morale, and the Abyssal
## Companion Suit covers water pressure for Phase 4L creatures.

const RATES := [30, 60, 120]
const SAVE_PATH := "user://test_saves/companion_integrity_4w02e.json"

var t


func run(runner) -> void:
	t = runner
	_morale_over_time()
	_morale_states()
	_care_loop()
	_habitat_care()
	_labour()
	_labour_across_reload()
	_suit_pressure()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.locker.slots = 200
	gs.bag.slots = 12
	return gs


func _beast(gs: GameState1B, status: String, hunger: int, morale: int, sid := "moss_shellback") -> String:
	var uid := gs.comp.create_instance(sid, "captured")
	var c := gs.comp.find(uid)
	c.active_status = status
	c.hunger = hunger
	c.morale = morale
	c.health = gs.comp.max_health(c)
	return uid


func _morale(gs: GameState1B, uid: String) -> int:
	return int(gs.comp.find(uid).morale)


## `seconds` of whole-millisecond frames at `hz`; the milliseconds add up exactly.
func _ticks(seconds: int, hz: int, step: Callable) -> void:
	for i in seconds * hz:
		step.call((i + 1) * 1000 / hz - i * 1000 / hz)


func _comp_run(gs: GameState1B, seconds: int, hz: int) -> void:
	_ticks(seconds, hz, func(ms: int) -> void: gs.comp.tick_ms(ms))


func _after(status: String, hunger: int, morale: int, seconds: int, hz: int) -> int:
	var gs := _fresh()
	var uid := _beast(gs, status, hunger, morale)
	_comp_run(gs, seconds, hz)
	return _morale(gs, uid)


func _reload(gs: GameState1B, label: String) -> GameState1B:
	var snap = JSON.parse_string(JSON.stringify(SaveService.new(SAVE_PATH).snapshot(gs)))
	var g := GameState1B.new(ContentDB.load_default())
	var errs := g.load_dict(snap)
	t.check(errs.is_empty(), "4W-02E: %s reloads" % label, ", ".join(errs))
	return g


func _morale_over_time() -> void:
	# Starving: 0.1 / s from 60.
	for row in [[10, 59], [60, 54], [300, 30]]:
		var got := []
		for hz in RATES:
			got.append(_after("resting", 0, 60, row[0], hz))
		t.check(got == [row[1], row[1], row[1]], "4W-02E: starving, %d s -> %d at 30/60/120 Hz" % [row[0], row[1]], str(got))
	# Fed and resting: 0.2 / s from 20.
	for row in [[10, 22], [60, 32], [300, 80]]:
		var got := []
		for hz in RATES:
			got.append(_after("resting", 100, 20, row[0], hz))
		t.check(got == [row[1], row[1], row[1]], "4W-02E: fed and resting, %d s -> %d at 30/60/120 Hz" % [row[0], row[1]], str(got))
	t.check(_after("resting", 100, 99, 300, 60) == 100, "4W-02E: recovery stops at 100")
	t.check(_after("resting", 0, 1, 300, 60) == 0, "4W-02E: penalty stops at 0")
	# The game's own tick (its millisecond carry), not just the rules call.
	for hz in RATES:
		var gs := _fresh()
		var uid := _beast(gs, "resting", 0, 60)
		for i in 60 * hz:
			gs.tick(1.0 / float(hz))
		t.check(absi(_morale(gs, uid) - 54) <= 1, "4W-02E: GameState tick, 60 s starving at %d Hz" % hz, str(_morale(gs, uid)))


func _morale_states() -> void:
	for status in ["active", "worker", "breeding"]:
		t.check(_after(status, 0, 60, 60, 60) == 54, "4W-02E: starving %s companion loses morale" % status,
			str(_after(status, 0, 60, 60, 60)))
		t.check(_after(status, 100, 40, 60, 60) == 40, "4W-02E: fed %s companion has no passive recovery" % status)
	t.check(_after("resting", 50, 40, 60, 60) == 40, "4W-02E: a hungry resting companion does not recover")
	t.check(_after("resting", 1, 40, 30, 60) == 40, "4W-02E: peckish is neither penalty nor recovery")
	t.check(_after("storage", 0, 40, 300, 60) == 40, "4W-02E: storage is suspended, no penalty")
	t.check(_after("storage", 100, 40, 300, 60) == 40, "4W-02E: storage is suspended, no recovery")
	t.check(_after("downed", 0, 40, 30, 60) == 40 and _after("downed", 100, 40, 30, 60) == 40, "4W-02E: downed morale is frozen")
	# Permanent death (Hardcore).
	var gs := _fresh()
	var uid := _beast(gs, "downed", 100, 40)
	gs.comp.tick_ms(60000, {"hardcore": true})
	t.check(bool(gs.comp.find(uid).permanent_death_status), "4W-02E: an untreated Hardcore companion dies")
	var before := _morale(gs, uid)
	_comp_run(gs, 120, 60)
	t.check(_morale(gs, uid) == before and String(gs.comp.find(uid).active_status) == "dead",
		"4W-02E: nothing restores the dead")


func _care_loop() -> void:
	var gs := _fresh()
	var uid := _beast(gs, "resting", 0, 30)
	_comp_run(gs, 100, 60)
	t.check(_morale(gs, uid) == 20, "4W-02E: neglect costs 10 over 100 s", str(_morale(gs, uid)))
	var food := String(gs.comp.reg.species("moss_shellback").preferred_food)
	gs.bag.add(food, 2)
	t.check(bool(gs.comp.feed_companion(uid, food, gs.bag).ok), "4W-02E: feeding works")
	t.check(_morale(gs, uid) == 30 and gs.bag.count(food) == 1, "4W-02E: one food, one +10")
	gs.comp.feed_companion(uid, food, gs.bag)
	t.check(not bool(gs.comp.feed_companion(uid, food, gs.bag).ok) and _morale(gs, uid) == 40,
		"4W-02E: no food, no more morale")
	_comp_run(gs, 60, 60)
	t.check(_morale(gs, uid) == 52, "4W-02E: fed rest then recovers 12 in 60 s", str(_morale(gs, uid)))
	# Switching the active companion duplicates nothing: only the resting one gains, only for its resting time.
	var other := _beast(gs, "resting", 100, 40)
	gs.comp.find(uid).morale = 40
	gs.comp.find(uid).hunger = 100
	var a := uid
	var b := other
	for i in 60:
		gs.comp.set_active(a, false)
		_comp_run(gs, 1, 60)
		var swap := a
		a = b
		b = swap
	var total := _morale(gs, uid) + _morale(gs, other)
	t.check(total >= 90 and total <= 92, "4W-02E: 60 s of switching gives one companion's rest, 12 points", str(total))
	# Recall and redeploy, many times over, without time passing.
	var held := _morale(gs, uid)
	for i in 50:
		gs.comp.set_active(uid, false)
		gs.comp.recall(uid)
	t.check(_morale(gs, uid) == held, "4W-02E: recall / redeploy alone gives nothing")
	# Save and load, repeatedly, without time passing.
	var starving := _beast(gs, "resting", 0, 40)
	_comp_run(gs, 15, 60)
	var kept := _morale(gs, starving)
	var g := gs
	for i in 5:
		g = _reload(g, "morale %d" % i)
	_comp_run(g, 0, 60)
	t.check(_morale(g, starving) == kept, "4W-02E: reloading neither restores nor charges morale")
	# A downed companion can be fed but is not brought back by morale.
	var down := _beast(gs, "downed", 0, 90)
	gs.comp.find(down).health = 0
	gs.bag.add(food, 1)
	gs.comp.feed_companion(down, food, gs.bag)
	t.check(_morale(gs, down) == 100 and String(gs.comp.find(down).active_status) == "downed" and int(gs.comp.find(down).health) == 0,
		"4W-02E: full morale does not revive")


func _build(gs: GameState1B, mid: String, pos: Vector3) -> String:
	var sid := "op_%d" % gs.outpost.next_id
	gs.outpost.next_id += 1
	gs.outpost.structures[sid] = gs.outpost._make_structure(sid, mid, pos, 0.0, "surface")
	gs.compx.apply_module_effects()
	return sid


## The Creature Habitat's +1 a minute follows the same "no recovery while hungry" rule.
func _habitat_care() -> void:
	for row in [[100, 11], [45, 10], [0, 10]]:
		var gs := _fresh()
		var hab := _build(gs, "creature_habitat", Vector3(0, 0, 4))
		var uid := _beast(gs, "resting", row[0], 10)
		t.check(gs.compx.assign_habitat(uid, hab) == "", "4W-02E: housed")
		gs.compx.tick_ms(60000)
		t.check(_morale(gs, uid) == row[1], "4W-02E: habitat minute at hunger %d -> morale %d" % row, str(_morale(gs, uid)))


func _worker(gs: GameState1B, level: int) -> String:
	var uid := _beast(gs, "resting", 100, 60, "shard_strider")
	gs.comp.find(uid).level = level
	t.check(gs.comp.assign_role(uid, "mining") == "", "4W-02E: mining role")
	return uid


## Milliseconds of work a worker has done: finished cycles plus the part cycle.
func _worked(gs: GameState1B, uid: String, cycles: int) -> int:
	return cycles * int(gs.comp.reg.work_role("mining").cycle_s) * 1000 + int(gs.comp.find(uid).work_ms)


func _labour() -> void:
	# Role workers (CompanionState).
	var got := []
	var want := 0
	for hz in RATES:
		var gs := _fresh()
		var uid := _worker(gs, 4)
		var eff := gs.comp.work_efficiency(gs.comp.find(uid))
		want = int(300000.0 * eff)
		var done := [0]
		_ticks(300, hz, func(ms: int) -> void: done[0] += (gs.comp.tick_ms(ms).work as Array).size())
		got.append(_worked(gs, uid, done[0]))
	t.check(got.all(func(v): return absi(v - want) <= 1), "4W-02E: role work is %d ms at 30/60/120 Hz" % want, str(got))
	# Habitat jobs and the Processor Assistant (CompanionAdvanced).
	var jobs := []
	var assists := []
	var job_want := 0
	var assist_want := 0
	for hz in RATES:
		var gs := _fresh()
		var hab := _build(gs, "creature_habitat", Vector3(0, 0, 4))
		_build(gs, "field_storage", Vector3(3, 0, 4))
		var furnace := _build(gs, "alloy_furnace", Vector3(-3, 0, 4))
		var m: Dictionary = gs.outpost.structures[furnace]
		m.input_batches = 1
		m.powered = true
		var ids := []
		for job in ["miner", "processor_assistant"]:
			var uid := _beast(gs, "resting", 100, 60)
			var c := gs.comp.find(uid)
			c.level = 8
			c.evolution_branch = "worker"
			c.evolution_stage = 2 if job == "processor_assistant" else 1
			t.check(gs.compx.assign_habitat(uid, hab) == "" and gs.compx.assign_job(uid, job) == "", "4W-02E: %s assigned" % job)
			ids.append(uid)
		var before := int(m.progress_ms)
		job_want = int(20000.0 * gs.comp.work_efficiency(gs.comp.find(ids[0])))
		assist_want = int(20000.0 * float(gs.compx.job_def("processor_assistant").speedup) * gs.comp.work_efficiency(gs.comp.find(ids[1])))
		_ticks(20, hz, func(ms: int) -> void: gs.compx.tick_ms(ms))
		jobs.append(int(gs.compx.jobs[ids[0]].progress_ms))
		assists.append(int(m.progress_ms) - before)
	t.check(jobs.all(func(v): return absi(v - job_want) <= 1), "4W-02E: miner job progress is %d ms at 30/60/120 Hz" % job_want, str(jobs))
	t.check(assists.all(func(v): return absi(v - assist_want) <= 1), "4W-02E: assistant adds %d ms at 30/60/120 Hz" % assist_want, str(assists))


func _labour_across_reload() -> void:
	var gs := _fresh()
	var uid := _worker(gs, 4)
	var eff := gs.comp.work_efficiency(gs.comp.find(uid))
	var total := 0
	var items := 0
	for part in 6:
		var done := [0]
		_ticks(50, 60, func(ms: int) -> void:
			var ev: Dictionary = gs.comp.tick_ms(ms)
			done[0] += (ev.work as Array).size()
			gs.comp.deliver_work(ev.work, gs.locker))
		items += done[0]
		gs = _reload(gs, "work part %d" % part)
	total = _worked(gs, uid, items)
	var want := int(300000.0 * eff)
	t.check(total <= want and want - total <= 6, "4W-02E: six reloads lose under 1 ms each, never gain", "%d / %d" % [total, want])
	var item := String(gs.comp.reg.work_role("mining").item_id)
	t.check(gs.locker.count(item) == items, "4W-02E: one item per finished cycle", "%d / %d" % [gs.locker.count(item), items])


func _craft(gs: GameState1B, rid: String) -> void:
	var r: Dictionary = gs.guardian4r.recipe_def(rid)
	gs.guardian4r.attuned[String(r.guardian)] = true
	for iid in r.cost:
		gs.locker.add(String(iid), int(r.cost[iid]))
	var res: Dictionary = gs.guardian4r.craft_guardian_item(rid, gs.bag, gs.locker)
	t.check(bool(res.ok), "4W-02E: craft %s" % rid, String(res.get("reason", "")))


func _hazards(gs: GameState1B, uid: String, region := "underwater") -> Array:
	return gs.comp.env_check(uid, region).hazards


func _suit_pressure() -> void:
	var gs := _fresh()
	var pale := _beast(gs, "resting", 100, 60, "pale_shellback")      # swims, pressure 1 of the 2 needed
	var land := _beast(gs, "resting", 100, 60, "moss_shellback")
	var harnessed := _beast(gs, "resting", 100, 60, "moss_shellback")
	gs.comp.find(harnessed).equipped_gear = "companion_aquatic_harness"  # swims, pressure 1
	t.check(_hazards(gs, pale) == ["pressure"], "4W-02E: without the suit the pale shellback is stopped by pressure", str(_hazards(gs, pale)))
	t.check(gs.comp.set_active(pale, false, "underwater") != "", "4W-02E: and cannot be sent out underwater")
	var moss_before := _hazards(gs, land)
	_craft(gs, "pressure_companion_gear")
	t.check(_hazards(gs, pale).is_empty(), "4W-02E: with the suit it can", str(_hazards(gs, pale)))
	t.check(_hazards(gs, harnessed).is_empty(), "4W-02E: an aquatic harness plus the suit is enough", str(_hazards(gs, harnessed)))
	t.check(_hazards(gs, land).has("water") and not _hazards(gs, land).has("pressure"),
		"4W-02E: the suit teaches no land creature to swim", "%s -> %s" % [moss_before, _hazards(gs, land)])
	t.check(gs.comp.set_active(land, false, "underwater") != "", "4W-02E: land creature still refused underwater")
	t.check(_hazards(gs, pale, "thermal_region").has("heat") and _hazards(gs, pale, "toxic_region").has("toxic"),
		"4W-02E: no protection from heat or gas")
	t.check(gs.comp.set_active(pale, false, "underwater") == "", "4W-02E: sent out underwater")
	var g := _reload(gs, "suit underwater")
	t.check(g.comp.active_uid == pale and _hazards(g, pale).is_empty(), "4W-02E: still out and protected after a load")
	t.check(g.comp.recall(pale) == "" and g.comp.set_active(pale, false, "underwater") == "", "4W-02E: recall and redeploy underwater")
	g.comp.damage(pale, 999)
	t.check(String(g.comp.find(pale).active_status) == "downed" and g.comp.set_active(pale, false, "underwater") != "",
		"4W-02E: the suit does not revive the downed")
	g.comp.tick_ms(60000, {"hardcore": true})
	t.check(g.comp.set_active(pale, false, "underwater").contains("died"), "4W-02E: nor the dead")
