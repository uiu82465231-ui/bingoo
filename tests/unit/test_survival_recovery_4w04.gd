extends RefCounted
## Phase 4W-04 rule checks (no scene): the atomic use of supplies / consumables, Medpatch data, the player-node HP contract.
## These run the real `SandboxState4S.use_item` / `use_quickbar_slot` on a real `GameState1B`; no formula is copied here.

var t


func run(runner) -> void:
	t = runner
	_medpatch_rules()
	_transaction_rules()
	_player_node_contract()
	_save_round_trip()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.bag.slots = 8
	return gs


func _civ_item(iid: String) -> Dictionary:
	for e in (CivDB.load_default().data.get("items", []) as Array):
		if String((e as Dictionary).get("id", "")) == iid:
			return e
	return {}


func _medpatch_rules() -> void:
	var gs := _fresh()
	var s4s := gs.s4s
	var def := s4s.consumable_def("medpatch")
	t.check(not def.is_empty() and int(def.effects.heal_hp) == 2, "4W-04: Medpatch is data-driven (sandbox_4s.json consumables, heal_hp 2)")
	var broth := s4s.supply_def("restorative_broth")
	t.check(int(broth.effects.heal_hp) == 3 and int(def.effects.heal_hp) < int(broth.effects.heal_hp),
		"4W-04: Medpatch (2) stays below Broth (3 + food + water): neither item makes the other obsolete; Broth value unchanged")
	t.check(String(def.desc).contains("+2 HP") and String(_civ_item("medpatch").get("desc", "")).contains("+2 HP"),
		"4W-04: both Medpatch descriptions state the implemented +2 HP")
	t.check(not String(_civ_item("medpatch").get("desc", "")).contains("Not usable yet"), "4W-04: the 'not usable yet' text is gone")
	gs.bag.add("medpatch", 3)
	gs.hp = 2
	var r := s4s.use_item("medpatch", gs.bag, gs.locker)
	t.check(bool(r.ok) and gs.bag.count("medpatch") == 2 and gs.hp == 4 and gs.pending_heal == 2, "4W-04: use: one consumed, HP projected 2 -> 4, 2 queued for the player node")
	r = s4s.use_item("medpatch", gs.bag, gs.locker)
	t.check(bool(r.ok) and gs.hp == 5 and int(r.applied.hp) == 1, "4W-04: second use heals only the missing 1 HP (Max 5)")
	r = s4s.use_item("medpatch", gs.bag, gs.locker)
	t.check(not bool(r.ok) and gs.bag.count("medpatch") == 1, "4W-04: at full HP the third use is refused and keeps the item")
	gs.hp = 0
	gs.pending_heal = 0
	r = s4s.use_item("medpatch", gs.bag, gs.locker)
	t.check(not bool(r.ok) and gs.bag.count("medpatch") == 1 and gs.hp == 0 and gs.pending_heal == 0, "4W-04: down (HP 0): refused, item kept, nothing queued, HP stays 0")
	var empty := _fresh()
	empty.hp = 2
	r = empty.s4s.use_item("medpatch", empty.bag, empty.locker)
	t.check(not bool(r.ok) and String(r.reason).contains("None remaining"), "4W-04: none owned: refused")
	# the item can be taken from the ship locker like every supply
	var lk := _fresh()
	lk.locker.add("medpatch", 1)
	lk.hp = 1
	r = lk.s4s.use_item("medpatch", lk.bag, lk.locker)
	t.check(bool(r.ok) and lk.locker.count("medpatch") == 0 and lk.hp == 3, "4W-04: Medpatch is used from the ship locker when the bag has none")
	# Quickbar path (the Esc menu button)
	var q := _fresh()
	q.bag.add("medpatch", 1)
	q.hp = 1
	q.s4s.set_quickbar_slot(0, "medpatch")
	r = q.s4s.use_quickbar_slot(0, q.bag, q.locker)
	t.check(bool(r.ok) and q.bag.count("medpatch") == 0 and q.hp == 3, "4W-04: Quickbar slot reaches the same use")


func _transaction_rules() -> void:
	var gs := _fresh()
	var s4s := gs.s4s
	gs.bag.add("restorative_broth", 6)
	gs.route.hunger = 100.0
	gs.route.thirst = 100.0
	gs.hp = gs.max_hp
	var r := s4s.use_item("restorative_broth", gs.bag, gs.locker)
	t.check(not bool(r.ok) and gs.bag.count("restorative_broth") == 6, "4W-04: Broth with HP, food and water full: refused, kept")
	gs.route.hunger = 60.0
	r = s4s.use_item("restorative_broth", gs.bag, gs.locker)
	t.check(bool(r.ok) and gs.bag.count("restorative_broth") == 5 and absf(gs.route.hunger - 85.0) < 0.001 and gs.pending_heal == 0 and not r.applied.has("hp"),
		"4W-04: Broth at full HP but hungry: Food applied, no HP, no queue")
	gs.hp = 2
	gs.route.hunger = 90.0
	gs.route.thirst = 95.0
	r = s4s.use_item("restorative_broth", gs.bag, gs.locker)
	t.check(bool(r.ok) and gs.hp == 5 and gs.route.hunger == 100.0 and gs.route.thirst == 100.0 and gs.pending_heal == 3,
		"4W-04: Broth caps Food and Water at 100 and HP at Max (+3, value unchanged)")
	gs.hp = 0
	r = s4s.use_item("restorative_broth", gs.bag, gs.locker)
	t.check(not bool(r.ok) and gs.bag.count("restorative_broth") == 4, "4W-04: Broth while down: refused, kept")
	# effects without a runtime consumer are not a reason to consume
	var md := _fresh()
	md.bag.add("mineral_drink", 1)
	md.route.thirst = 100.0
	r = md.s4s.use_item("mineral_drink", md.bag, md.locker)
	t.check(not bool(r.ok) and md.bag.count("mineral_drink") == 1, "4W-04: Mineral Drink with Water full: refused (stamina_boost_s has no consumer, so it is not counted)")
	md.route.thirst = 20.0
	r = md.s4s.use_item("mineral_drink", md.bag, md.locker)
	t.check(bool(r.ok) and absf(md.route.thirst - 60.0) < 0.001, "4W-04: Mineral Drink at Water 20: +40")
	var cp := _fresh()
	cp.bag.add("companion_feed_pack", 1)
	r = cp.s4s.use_item("companion_feed_pack", cp.bag, cp.locker)
	t.check(not bool(r.ok) and cp.bag.count("companion_feed_pack") == 1, "4W-04: Companion Nutrient Pack with no active companion: refused, kept")
	var unknown := _fresh().s4s.use_item("nonsense", null, null)
	t.check(not bool(unknown.ok), "4W-04: unknown item refused")


func _player_node_contract() -> void:
	# PlayerController: heal() ignores a downed explorer, teleport_to keeps HP and the downed flag, reset_to restores both.
	var p := PlayerController.new()
	p.max_hp = 5
	p.hp = 3
	p.is_down = false
	p.heal(10)
	t.check(p.hp == 5, "4W-04: heal caps at Max HP")
	p.hp = 0
	p.is_down = true
	p.heal(3)
	t.check(p.hp == 0, "4W-04: heal on a downed explorer does nothing")
	p.free()


func _save_round_trip() -> void:
	var gs := _fresh()
	gs.bag.add("medpatch", 2)
	gs.hp = 2
	gs.s4s.use_item("medpatch", gs.bag, gs.locker)
	var snap: Dictionary = JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/survival_4w04_unit.json").snapshot(gs)))
	var back := GameState1B.new(ContentDB.load_default())
	var errs := back.load_dict(snap)
	t.check(errs.is_empty() and back.hp == 4 and back.bag.count("medpatch") == 1,
		"4W-04: a snapshot after the use loads back with HP 4 and one patch fewer (the queued +2 is already inside HP, never added twice)")
	t.check(gs.pending_heal == 2 and back.pending_heal == 0, "4W-04: the queue is runtime only and is not saved")
	# a malformed snapshot is refused and the running state is untouched
	var keep_hp := back.hp
	var bad: Dictionary = snap.duplicate(true)
	bad.player.hp = 99
	var bad_errs := back.load_dict(bad)
	t.check(not bad_errs.is_empty() and back.hp == keep_hp and back.bag.count("medpatch") == 1, "4W-04: a rejected save changes neither HP nor the bag")
	var down: Dictionary = snap.duplicate(true)
	down.player.hp = 0
	t.check(not back.load_dict(down).is_empty(), "4W-04: HP 0 is not a loadable state (why a save while down is refused by the scene)")
