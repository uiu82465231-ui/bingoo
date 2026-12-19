extends RefCounted
## Phase 4W-02C: the two Guardian companion items act on the 4L companion rules. Both are permanent unlocks read live
## from `guardian4r.crafted_tech`; nothing about them is saved in the companion blocks.

var t


func run(runner) -> void:
	t = runner
	_harness_damage()
	_harness_stamina()
	_pressure_gear()
	_both_and_lifecycle()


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


# --- C2: Companion Bio Harness, +25 % stamina capacity ------------------------------------------

func _harness_stamina() -> void:
	var gs := _fresh()
	var uid := _beast(gs)
	var worker := _beast(gs, "moss_shellback", false)
	var c := gs.comp.find(uid)
	var w := gs.comp.find(worker)
	var base := gs.comp.stamina_max(c)
	var base_w := gs.comp.stamina_max(w)
	var speed := gs.comp.speed(c)
	var mount := str(gs.comp.mount_of(c))
	c.stamina = 40
	w.stamina = base_w
	t.check(base == 100, "4W-02C stamina: baseline capacity %d" % base)
	_craft(gs, "companion_bio_harness")
	t.check(gs.comp.stamina_max(c) == 125 and gs.comp.stamina_max(w) == int(round(base_w * 1.25)),
		"4W-02C stamina: capacity %d -> %d (labour pool, every companion)" % [base, gs.comp.stamina_max(c)])
	t.check(int(c.stamina) == 40 and int(w.stamina) == base_w, "4W-02C stamina: crafting refills nothing")
	t.check(gs.comp.speed(c) == speed and str(gs.comp.mount_of(c)) == mount, "4W-02C stamina: speed and mount numbers unchanged")
	# Swapping the companion out and in neither refills nor drains.
	for i in 5:
		gs.comp.recall(uid)
		gs.comp.set_active(worker, false)
		gs.comp.recall(worker)
		gs.comp.set_active(uid, false)
	t.check(int(c.stamina) == 40 and int(w.stamina) == base_w, "4W-02C stamina: swapping refills nothing", "%d %d" % [c.stamina, w.stamina])
	# The existing recovery rule fills up to the new capacity and stops there.
	c.stamina = 110
	gs.comp.tick_ms(1000)
	t.check(int(c.stamina) == 114, "4W-02C stamina: recovery rate unchanged (4 per second)", "got %d" % c.stamina)
	gs.comp.tick_ms(60000)
	t.check(int(c.stamina) == 125, "4W-02C stamina: recovery stops at 125", "got %d" % c.stamina)
	var g2 := _reload(_reload(gs, "stamina"), "stamina twice")
	var c2 := g2.comp.find(uid)
	t.check(int(c2.stamina) == 125 and g2.comp.stamina_max(c2) == 125, "4W-02C stamina: 125 survives two loads, not stacked",
		"%d/%d" % [c2.stamina, g2.comp.stamina_max(c2)])
	# Without the unlock in the file the capacity is 100 again and the value is clamped by the next step.
	var bad := _snap(g2)
	bad.guardians_4r.crafted_tech.erase("companion_bio_harness")
	var g3 := GameState1B.new(g2.db)
	t.check(g3.load_dict(bad).is_empty(), "4W-02C stamina: file without the unlock still loads")
	g3.comp.tick_ms(100)
	t.check(int(g3.comp.find(uid).stamina) == 100, "4W-02C stamina: lower capacity clamps", "got %d" % g3.comp.find(uid).stamina)
	g2.reset_new_game()
	var fresh := _beast(g2)
	t.check(g2.comp.stamina_max(g2.comp.find(fresh)) == 100, "4W-02C stamina: a new game starts at 100")


# --- C3: Abyssal Companion Suit, +20 % protection for the active companion ----------------------

## Health lost to `hits` attacks of strength `amount`, with the companion healed between hits so it never falls.
func _taken(gs: GameState1B, uid: String, amount: int, hits: int) -> Array:
	var c := gs.comp.find(uid)
	var out: Array = []
	for i in hits:
		c.health = gs.comp.max_health(c)
		gs.comp.damage(uid, amount)
		out.append(gs.comp.max_health(c) - int(c.health))
	return out


func _pressure_gear() -> void:
	var plain := _fresh()
	var p := _beast(plain)
	var half_def := plain.comp.defense(plain.comp.find(p)) / 2
	var gs := _fresh()
	var uid := _beast(gs)
	_craft(gs, "pressure_companion_gear")
	# One point after defence, repeated: four of every five land, never none for long, and the first one lands.
	for post in [1, 2, 3]:
		var g := _reload(gs, "suit (hit %d)" % post)
		var a := _sum(_taken(plain, p, post + half_def, 10))
		var seq := _taken(g, uid, post + half_def, 10)
		t.check(a == post * 10 and _sum(seq) == post * 8 and int(seq[0]) >= 1,
			"4W-02C suit: %d after defence x10: %d -> %d" % [post, post * 10, post * 8], str(seq))
	var big := _reload(gs, "suit (big hit)")
	var h := big.comp.find(uid)
	h.level = 30        # enough health for the hit not to end at zero
	var big_hit := 20 + big.comp.defense(h) / 2
	t.check(_sum(_taken(big, uid, big_hit, 1)) == 16, "4W-02C suit: a 20-point hit does 16", str(big.comp.max_health(h)))
	# Loading between hits never turns a hit into nothing.
	var again := gs
	for i in 5:
		again = _reload(again, "suit reload %d" % i)
		t.check(_sum(_taken(again, uid, 1 + half_def, 1)) == 1, "4W-02C suit: the first hit after load %d still hurts" % i)
	# Only the companion that is out; never heals.
	var other := _beast(gs, "moss_shellback", false)
	var od := gs.comp.defense(gs.comp.find(other)) / 2
	t.check(_sum(_taken(gs, other, 1 + od, 5)) == 5, "4W-02C suit: a companion that is not out gets no protection")
	var c := gs.comp.find(uid)
	c.health = gs.comp.max_health(c) - 1
	var low := int(c.health)
	for i in 3:
		gs.comp.damage(uid, 1 + half_def)
		t.check(int(c.health) <= low, "4W-02C suit: a hit never heals")
		low = int(c.health)
	# Downed, revive and Hardcore permanent death keep their rules.
	var r := ""
	for i in 200:
		if String(c.active_status) == CompanionState.STATUS_DOWNED:
			break
		r = gs.comp.damage(uid, 1 + half_def)
	t.check(r == "downed" and int(c.health) == 0 and gs.comp.active_uid == "", "4W-02C suit: it still goes down at 0 health", "%s hp %d %s" % [r, c.health, c.active_status])
	t.check(gs.comp.damage(uid, 99) == "" and int(c.health) == 0, "4W-02C suit: a downed companion takes no more hits")
	t.check(gs.comp.revive(uid) == "" and int(c.health) == maxi(1, int(gs.comp.max_health(c) * 0.4)), "4W-02C suit: revive restores the usual 40 %")
	t.check(gs.comp.set_active(uid, false) == "", "4W-02C suit: out again after revival")
	gs.comp.damage(uid, 999)
	var ev := gs.comp.tick_ms(3600000, {"hardcore": true})
	t.check(bool(c.permanent_death_status) and (ev.downed_lost as Array).has(uid),
		"4W-02C suit: Hardcore death is unchanged", str(ev))


# --- Both items, lifecycle ----------------------------------------------------------------------

func _both_and_lifecycle() -> void:
	var gs := _fresh()
	_craft(gs, "companion_bio_harness")
	_craft(gs, "pressure_companion_gear")
	var uid := _beast(gs)
	var c := gs.comp.find(uid)
	t.check(_sum(_dealt(gs, uid, 3, 10)) == 39 and gs.comp.stamina_max(c) == 125, "4W-02C both: harness works with the suit")
	var half_def := gs.comp.defense(c) / 2
	t.check(_sum(_taken(gs, uid, 5 + half_def, 5)) == 20, "4W-02C both: suit works with the harness")
	t.check(gs.guardian4r.companion_aquatic_safe(), "4W-02C both: the suit keeps its underwater safety flag")
	# Evolution stats stack once on top of the unlocks.
	var before := gs.comp.stamina_max(c)
	var atk := gs.comp.attack(c)
	c.evolution_branch = "worker"
	c.evolution_stage = 1
	c.level = 12
	var evolved := gs.comp.stamina_max(c)
	var grow := int(round(gs.comp._grow(c, float(gs.comp.reg.tune("stamina_max", 100)), "stamina", "stamina") * 1.25))
	t.check(evolved == grow and evolved > before and gs.comp.attack(c) >= atk, "4W-02C both: evolution then +25 %% (%d -> %d)" % [before, evolved])
	var n := gs.comp.attack(c)
	t.check(_sum(_dealt(gs, uid, n, 100)) == n * 130, "4W-02C both: evolved attack %d gets +30 %% once" % n)
	gs.comp.recall(uid)
	t.check(_sum(_dealt(gs, uid, 3, 10)) == 30, "4W-02C both: recalled, no combat bonus")
	gs.comp.set_active(uid, false)
	var g := gs
	for i in 10:
		g = _reload(g, "both %d" % i)
	t.check(g.comp.stamina_max(g.comp.find(uid)) == evolved and _sum(_dealt(g, uid, 10, 10)) == 130, "4W-02C both: ten loads do not stack")
	# The companion rules never keep the Guardian state alive.
	var old: WeakRef = weakref(g.guardian4r)
	var comp := g.comp
	g = null
	t.check(old.get_ref() == null and comp != null, "4W-02C both: CompanionState holds Guardian progression only weakly")
