extends RefCounted
## Phase 4W-02C: the two Guardian companion items act on the 4L companion rules. Both are permanent unlocks read live
## from `guardian4r.crafted_tech`; nothing about them is saved in the companion blocks.

var t


func run(runner) -> void:
	t = runner
	_harness_damage()


# --- helpers -----------------------------------------------------------------------------------

func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.locker.slots = 200
	return gs


func _craft(gs: GameState1B, rid: String) -> void:
	var r: Dictionary = gs.guardian4r.recipe_def(rid)
	gs.guardian4r.attuned[String(r.guardian)] = true
	for iid in r.cost:
		gs.locker.add(String(iid), int(r.cost[iid]))
	var res: Dictionary = gs.guardian4r.craft_guardian_item(rid, gs.bag, gs.locker)
	t.check(bool(res.ok), "4W-02C: craft %s" % rid, String(res.get("reason", "")))


## A companion of `sid`, out and following unless `active` is false.
func _beast(gs: GameState1B, sid := "shard_strider", active := true) -> String:
	var uid := gs.comp.create_instance(sid, "captured")
	var c := gs.comp.find(uid)
	c.hunger = 100
	c.health = gs.comp.max_health(c)
	if active:
		var why := gs.comp.set_active(uid, false)
		t.check(why == "", "4W-02C: %s is out" % sid, why)
	return uid


func _snap(gs: GameState1B) -> Dictionary:
	return JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/companion_effects_4w02c.json").snapshot(gs)))


func _reload(gs: GameState1B, label: String) -> GameState1B:
	var g := GameState1B.new(ContentDB.load_default())
	var errs := g.load_dict(_snap(gs))
	t.check(errs.is_empty(), "4W-02C: %s reloads" % label, ", ".join(errs))
	return g


func _dealt(gs: GameState1B, uid: String, base: int, hits: int) -> Array:
	var out: Array = []
	for i in hits:
		out.append(gs.comp.outgoing_damage(uid, base))
	return out


func _sum(a: Array) -> int:
	var s := 0
	for v in a:
		s += int(v)
	return s


# --- C1: Companion Bio Harness, +30 % combat damage ---------------------------------------------

func _harness_damage() -> void:
	var gs := _fresh()
	var uid := _beast(gs)
	for base in [1, 2, 3, 7, 12]:
		t.check(_sum(_dealt(gs, uid, base, 100)) == base * 100, "4W-02C dmg: no harness, base %d unchanged over 100 hits" % base)
	_craft(gs, "companion_bio_harness")
	for base in [1, 2, 3, 7, 12]:
		var g := _reload(gs, "harness (base %d)" % base)       # a fresh carry for every base
		var ten := _dealt(g, uid, base, 10)
		t.check(_sum(ten) == base * 13, "4W-02C dmg: base %d -> %d over 10 hits" % [base, base * 13], str(ten))
		var worst := 0
		var run := 0
		for i in 200:
			run += g.comp.outgoing_damage(uid, base)
			worst = maxi(worst, run * 100 - base * 130 * (i + 1))
		t.check(worst <= 0 and run == base * 260, "4W-02C dmg: base %d never runs above +30 %%, exact over 200 hits" % base,
			"%d (worst %d)" % [run, worst])
	var other := _beast(gs, "moss_shellback", false)
	t.check(_sum(_dealt(gs, other, 3, 10)) == 30, "4W-02C dmg: a companion that is not out gets no bonus")
	t.check(_sum(_dealt(gs, "cr_999", 3, 10)) == 30, "4W-02C dmg: an unknown id gets no bonus")
	# Crafting twice is refused; the remainder is never saved, so a load cannot add damage.
	t.check(not bool(gs.guardian4r.craft_guardian_item("companion_bio_harness", gs.bag, gs.locker).ok), "4W-02C dmg: cannot be crafted twice")
	var again := gs
	var total := 0
	for i in 5:
		again = _reload(again, "reload %d" % i)
		total += again.comp.outgoing_damage(uid, 3)
	t.check(total == 15, "4W-02C dmg: save-load between hits never beats +30 %", "got %d" % total)
