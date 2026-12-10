extends RefCounted
## Phase 4W-02D: companion stamina recovers over real physics ticks.

var t


func run(runner) -> void:
	t = runner
	_stamina()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.locker.slots = 200
	return gs


func _beast(gs: GameState1B, sid := "moss_shellback", active := true) -> String:
	var uid := gs.comp.create_instance(sid, "captured")
	var c := gs.comp.find(uid)
	c.hunger = 100
	c.health = gs.comp.max_health(c)
	if active:
		var why := gs.comp.set_active(uid, false)
		t.check(why == "", "4W-02D: %s is out" % sid, why)
	return uid


func _craft(gs: GameState1B, rid: String) -> void:
	var r: Dictionary = gs.guardian4r.recipe_def(rid)
	gs.guardian4r.attuned[String(r.guardian)] = true
	for iid in r.cost:
		gs.locker.add(String(iid), int(r.cost[iid]))
	var res: Dictionary = gs.guardian4r.craft_guardian_item(rid, gs.bag, gs.locker)
	t.check(bool(res.ok), "4W-02D: craft %s" % rid, String(res.get("reason", "")))


func _reload(gs: GameState1B, label: String) -> GameState1B:
	var snap = JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/companion_completion_4w02d.json").snapshot(gs)))
	var g := GameState1B.new(ContentDB.load_default())
	var errs := g.load_dict(snap)
	t.check(errs.is_empty(), "4W-02D: %s reloads" % label, ", ".join(errs))
	return g


## `seconds` of the game's own tick at `hz` physics frames per second.
func _live(gs: GameState1B, seconds: float, hz: int) -> void:
	for i in int(round(seconds * hz)):
		gs.tick(1.0 / float(hz))


func _gain(hz: int, seconds: float, status := "", hunger := 100) -> int:
	var gs := _fresh()
	var uid := _beast(gs)
	var c := gs.comp.find(uid)
	if status != "":
		c.active_status = status
	c.hunger = hunger
	c.stamina = 10
	_live(gs, seconds, hz)
	return int(c.stamina) - 10


# --- D1: stamina recovery ------------------------------------------------------------------------

func _stamina() -> void:
	for hz in [30, 60, 120]:
		var got := _gain(hz, 10.0)
		t.check(got >= 39 and got <= 40, "4W-02D stamina: %d Hz, 10 s -> +40" % hz, "+%d" % got)
	for status: String in [CompanionState.STATUS_RESTING, CompanionState.STATUS_WORKER, CompanionState.STATUS_STORAGE]:
		var got := _gain(60, 10.0, status)
		t.check(got >= 39 and got <= 40, "4W-02D stamina: %s recovers at the same rate" % status, "+%d" % got)
	t.check(_gain(60, 10.0, CompanionState.STATUS_DOWNED) == 0, "4W-02D stamina: downed does not recover")
	var starving := _gain(60, 10.0, "", 0)
	t.check(starving >= 9 and starving <= 10, "4W-02D stamina: starving recovers at a quarter", "+%d" % starving)
	# Permanent death, riding and the cap.
	var gs := _fresh()
	var uid := _beast(gs, "shard_strider")
	var c := gs.comp.find(uid)
	c.stamina = 50
	gs.comp.ridden_uid = uid
	_live(gs, 10.0, 60)
	t.check(int(c.stamina) == 50, "4W-02D stamina: the ridden companion has no passive recovery", "got %d" % c.stamina)
	gs.comp.ridden_uid = ""
	c.permanent_death_status = true
	_live(gs, 5.0, 60)
	t.check(int(c.stamina) == 50, "4W-02D stamina: a dead companion does not recover")
	c.permanent_death_status = false
	_live(gs, 20.0, 60)
	t.check(int(c.stamina) == gs.comp.stamina_max(c) and gs.comp.stamina_max(c) == 100, "4W-02D stamina: stops at 100", "got %d" % c.stamina)
	# No fraction is banked while full.
	_live(gs, 0.2, 60)
	c.stamina = 50
	gs.comp.tick_ms(1)
	t.check(int(c.stamina) == 50, "4W-02D stamina: nothing banked at the cap", "got %d" % c.stamina)
	_craft(gs, "companion_bio_harness")
	t.check(int(c.stamina) == 50 and gs.comp.stamina_max(c) == 125, "4W-02D stamina: harness raises the cap only")
	_live(gs, 30.0, 60)
	t.check(int(c.stamina) == 125, "4W-02D stamina: fills to 125", "got %d" % c.stamina)
	# Reloading never adds stamina: continuous play against save/load every quarter second.
	var a := _fresh()
	var b := _fresh()
	var au := _beast(a)
	var bu := _beast(b)
	a.comp.find(au).stamina = 10
	b.comp.find(bu).stamina = 10
	for i in 20:
		_live(a, 0.25, 60)
		_live(b, 0.25, 60)
		b = _reload(b, "quarter %d" % i)
		t.check(int(b.comp.find(bu).stamina) <= int(a.comp.find(au).stamina), "4W-02D stamina: reload %d gives nothing extra" % i)
	var cont := int(a.comp.find(au).stamina)
	t.check(cont >= 29 and cont <= 30, "4W-02D stamina: 5 s continuous -> +20", "got %d" % cont)
