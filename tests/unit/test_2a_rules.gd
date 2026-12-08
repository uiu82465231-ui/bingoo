extends RefCounted
## Phase 2A rules without scenes: content, nest drops (guaranteed first egg,
## chance + pity + shards), incubator (trait roll, boost, claim once), shard
## crafting, Emberling roles (ship only, one companion), Ember burn + XP/levels,
## Critical 25 s (revive, Standard recovery, Hardcore death, left area, player
## death) and the Emberling Pod.

const DT := 1.0 / 60.0


func run(t) -> void:
	_content(t)
	_drops(t)
	_pity_and_shards(t)
	_incubator(t)
	_roles(t)
	_skill_and_xp(t)
	_critical(t)
	_pod(t)


func _new_state(p_drop := -1.0) -> GameState1B:
	var db := ContentDB.load_default()
	if p_drop >= 0.0:
		var c := db.content.duplicate(true)
		for pl in c.planets:
			for n in pl.nests:
				n.drop_probability = p_drop
		db = ContentDB.from_dictionaries(c, db.tuning)
	return GameState1B.new(db)


func _hatch_ember(s: GameState1B) -> void:
	s.p2.boss_defeated(Vector3(-11, 0, -8))
	s.p2.pickup_drop()
	s.p2.insert_egg()
	s.p2.tick(60.0)
	s.p2.claim_hatch()


func _content(t) -> void:
	var db := ContentDB.load_default()
	t.check(db.is_valid(), "content with eggs/nests validates", ", ".join(db.errors))
	t.check(db.egg("egg_ember").creature_id == "ember_beetle" and int(db.egg("egg_ember").hatch_ms) == 40000, "egg_ember hatches Emberling in 40 s")
	t.check(float(db.nest("forest_planet", "brood_nest").drop_probability) == 0.35, "brood nest drop chance 0.35 (Planet.nests)")
	t.check(int(db.pet_skill("ember_burn").max_level) == 2, "Ember burn max level 2")
	var bad := db.content.duplicate(true)
	bad.eggs[0].creature_id = "ghost"
	bad.planets[0].nests[0].egg_id = "nope"
	t.check(ContentDB.from_dictionaries(bad, db.tuning).errors.size() >= 2, "egg -> unknown creature and nest -> unknown egg rejected")


func _drops(t) -> void:
	var s := _new_state()
	t.check(s.p2.nest.boss_alive and s.p2.ground_drop == null, "new game: boss alive, nothing on the ground")
	var d := s.p2.boss_defeated(Vector3(-11, 0, -8))
	t.check(d.item_id == "egg_ember" and d.reason == "first", "first clear always drops an egg (guaranteed_first)")
	t.check(s.p2.boss_defeated(Vector3.ZERO).is_empty(), "a dead boss cannot drop twice")
	s.set_location("planet")
	s.set_location("ship")
	s.trip = {"active": false, "role": "", "started_ms": 0, "routes": []}
	s.set_location("planet")
	t.check(not s.p2.nest.boss_alive, "nest does not regrow while its loot is still on the ground")
	t.check(s.p2.pickup_drop() == "" and s.bag.count("egg_ember") == 1, "pick up the egg into the bag")
	t.check(s.p2.pickup_drop() != "" and s.bag.count("egg_ember") == 1, "pressing E again picks up nothing")
	s.set_location("ship")
	s.trip = {"active": false, "role": "", "started_ms": 0, "routes": []}
	s.set_location("planet")
	t.check(s.p2.nest.boss_alive, "next trip after pickup: the Brood Mother is back")
	# Full bag keeps the loot on the ground.
	var f := _new_state()
	f.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	f.p2.boss_defeated(Vector3.ZERO)
	f.bag.add("ore_cyan", 12)
	t.check(f.p2.pickup_drop() == "Bag full" and f.p2.ground_drop != null and f.bag.count("egg_ember") == 0, "full bag: egg stays on the ground")


func _pity_and_shards(t) -> void:
	var s := _new_state(0.0)   # never by chance
	s.p2.nest.eggs_dropped = 1   # first egg already taken
	s.p2.nest.clears = 1
	s.p2.nest.boss_alive = true
	var reasons := []
	for i in 3:
		var d := s.p2.boss_defeated(Vector3.ZERO)
		reasons.append(d.reason)
		s.p2.pickup_drop()
		s.p2.nest.boss_alive = true
	t.check(reasons == ["miss", "miss", "pity"], "0% chance: miss, miss, then pity egg", str(reasons))
	t.check(s.bag.count("egg_shard") == 2 and s.bag.count("egg_ember") == 1, "misses give shards; pity gives the egg")
	t.check(int(s.p2.nest.misses) == 0, "pity resets the miss counter")
	var r := _new_state(1.0)
	r.p2.nest.eggs_dropped = 1
	r.p2.nest.clears = 1
	t.check(r.p2.boss_defeated(Vector3.ZERO).reason == "roll", "100% chance after the first egg drops by roll")
	# Shard crafting: 3 shards -> 1 egg, atomic.
	var c := _new_state()
	c.bag.add("egg_shard", 2)
	t.check(c.p2.craft_egg() != "" and c.bag.count("egg_shard") == 2, "2 shards: refused, nothing consumed")
	c.locker.add("egg_shard", 1)
	t.check(c.p2.craft_egg() == "" and c.bag.count("egg_ember") == 1 and c.bag.count("egg_shard") == 0 and c.locker.count("egg_shard") == 0,
		"3 shards (bag + locker) -> 1 egg")
	# Same seed -> same results (a reload cannot re-roll).
	var a := _new_state(0.35)
	var b := _new_state(0.35)
	for st in [a, b]:
		st.p2.nest.eggs_dropped = 1
		st.p2.nest.clears = 1
	var ra := []
	var rb := []
	for i in 6:
		ra.append(a.p2.boss_defeated(Vector3.ZERO).reason)
		a.p2.nest.boss_alive = true
		a.p2.ground_drop = null
		rb.append(b.p2.boss_defeated(Vector3.ZERO).reason)
		b.p2.nest.boss_alive = true
		b.p2.ground_drop = null
	t.check(ra == rb, "drops come from the saved RNG state (deterministic)", "%s vs %s" % [ra, rb])
	t.check(ra.count("miss") <= 4 and not str(ra).contains("\"miss\", \"miss\", \"miss\""), "never 3 misses in a row (pity)", str(ra))


func _incubator(t) -> void:
	var s := _new_state()
	t.check(s.p2.insert_egg() != "", "no egg -> cannot insert")
	s.p2.boss_defeated(Vector3.ZERO)
	s.p2.pickup_drop()
	t.check(s.p2.insert_egg() == "" and s.p2.incubator_state() == "hatching" and s.bag.count("egg_ember") == 0, "egg goes from bag into the incubator")
	t.check(["ember_red", "ember_gold"].has(s.p2.incubator.trait_id), "trait rolled from the egg's weighted variants")
	t.check(s.p2.boost_incubator() == "Need a battery cell", "boost needs a cell")
	s.bag.add("battery", 2)
	var before := float(s.p2.incubator.remaining_ms)
	t.check(s.p2.boost_incubator() == "" and absf(float(s.p2.incubator.remaining_ms) - before * 0.5) < 1.0, "a cell halves the hatch time")
	t.check(s.p2.boost_incubator() != "" and s.bag.count("battery") == 1, "boost works once per egg")
	t.check(s.p2.claim_hatch().error != "", "cannot claim while hatching")
	var ev := {}
	var ready_ticks := 0
	for i in 60 * 25:
		ev = s.tick(DT)
		if ev.hatch_ready:
			ready_ticks += 1
	t.check(ready_ticks == 1 and s.p2.incubator_state() == "ready", "hatch-ready fires once on gameplay time")
	var r := s.p2.claim_hatch()
	t.check(r.result == "new_pet" and s.p2.has_ember() and s.p2.ember().status == "ship", "claim: Emberling joins, resting on the ship")
	var e := s.p2.ember()
	t.check(e.level == 1 and e.xp == 0 and e.hp == 6 and e.gear_id == null and e.skill_levels == {"ember_burn": 1} and e.incident == null,
		"Emberling uses the Kit PetInstance shape", str(e))
	t.check(s.p2.claim_hatch().error != "" and s.p2.hatched_total == 1, "claiming again gives nothing")
	# A later egg feeds XP instead of a second pet.
	s.p2.incubator = {"egg_id": "egg_ember", "trait_id": "ember_red", "remaining_ms": 0, "boosted": false}
	t.check(s.p2.claim_hatch().result == "xp" and s.p2.pets.size() == 1 and int(s.p2.ember().xp) == 40 and int(s.p2.ember().level) == 2,
		"second egg -> +40 XP (level 2), still one Emberling")


func _roles(t) -> void:
	var s := _new_state()
	t.check(s.p2.set_ember_follow(true, true, false) != "", "no Emberling yet")
	_hatch_ember(s)
	t.check(s.p2.set_ember_follow(true, false, false) != "", "assign only on the ship")
	t.check(s.p2.set_ember_follow(true, true, true) != "", "refused while Lumen follows (one companion)")
	t.check(s.p2.set_ember_follow(true, true, false) == "" and s.p2.ember_following(), "Emberling follows")
	t.check(s.assign_role("follow", true) != "" and s.pet_status == "ship", "Lumen cannot follow while Emberling does")
	t.check(s.assign_role("work", true) == "" and s.pet_status == "working", "Lumen can still Work (station + Emberling)")
	t.check(s.p2.set_ember_follow(false, true, false) == "" and s.p2.ember_status() == "ship", "send Emberling to rest")


func _skill_and_xp(t) -> void:
	var s := _new_state()
	_hatch_ember(s)
	t.check(s.p2.use_skill("ThornsSouth") != "", "skill needs Emberling following")
	s.p2.set_ember_follow(true, true, false)
	t.check(s.p2.use_skill("") != "", "no thorns in range -> nothing")
	t.check(s.p2.use_skill("ThornsSouth") == "" and s.p2.cleared_thorns == ["ThornsSouth"], "Ember burn clears a thorn patch")
	t.check(int(s.p2.ember().xp) == 10 and s.p2.skill_cooldown_ms == 8000.0, "+10 XP, 8 s cooldown at Lv1")
	t.check(s.p2.use_skill("ThornsMid") != "", "recharging")
	s.p2.tick(8.1)
	t.check(s.p2.use_skill("ThornsSouth") == "Already burned", "a burned patch stays burned")
	t.check(s.p2.use_skill("ThornsMid") == "", "second patch")
	s.p2.tick(8.1)
	t.check(s.p2.skill_range() == 3.5, "Lv1 range 3.5 m")
	t.check(s.p2.use_skill("ThornsNorth") == "" and int(s.p2.ember().level) == 2, "30 XP -> Lv2")
	t.check(int(s.p2.ember().skill_levels.ember_burn) == 2 and s.p2.skill_range() == 5.0 and s.p2.skill_cooldown_total() == 5000.0,
		"Lv2 skill: 5 m range, 5 s cooldown")
	t.check(not s.p2.add_xp(500) and int(s.p2.ember().level) == 2, "level capped at the skill's max_level")
	t.check(s.p2.use_skill("Nowhere") != "", "unknown patch id rejected")


func _critical(t) -> void:
	var s := _new_state()
	_hatch_ember(s)
	s.p2.set_ember_follow(true, true, false)
	t.check(not s.p2.damage_ember(2, Vector3(1, 0, 1)) and int(s.p2.ember().hp) == 4, "boss hit: 6 -> 4 HP")
	t.check(s.p2.damage_ember(9, Vector3(1, 0, 1)) and s.p2.ember_status() == "critical", "0 HP -> Critical")
	t.check(int(s.p2.ember().incident.remaining_ms) == 25000 and s.p2.ember().incident.planet_id == "forest_planet", "Critical: 25 s, planet + position")
	s.tick(10.0)
	t.check(absf(float(s.p2.ember().incident.remaining_ms) - 15000.0) < 1.0, "timer runs on gameplay time")
	t.check(s.p2.revive_ember() and s.p2.ember_following() and int(s.p2.ember().hp) == 3, "revived in time: follows again with half HP")
	# Standard timeout: back to ship, XP penalty, never below the level floor.
	s.p2.add_xp(15)
	s.p2.damage_ember(9, Vector3.ZERO)
	var expired := ""
	for i in 26:
		var ev := s.tick(1.0)
		if ev.critical_expired != "":
			expired = ev.critical_expired
	t.check(expired == "recovered" and s.p2.ember_status() == "ship" and int(s.p2.ember().hp) == 6, "Standard timeout: Emberling back on the ship")
	t.check(int(s.p2.ember().xp) == 5, "Standard timeout costs 10 XP", str(s.p2.ember().xp))
	# Hardcore timeout: gone for good.
	var h := _new_state()
	h.p2.difficulty = "hardcore"
	_hatch_ember(h)
	h.p2.set_ember_follow(true, true, false)
	h.p2.damage_ember(9, Vector3.ZERO)
	h.tick(25.1)
	t.check(h.p2.ember_status() == "dead" and int(h.p2.ember().hp) == 0, "Hardcore timeout: Emberling dies")
	t.check(h.p2.set_ember_follow(true, true, false) != "" and not h.p2.revive_ember(), "a dead Emberling cannot follow or be revived")
	# Leaving the area (walking back aboard) while Critical.
	for diff in ["standard", "hardcore"]:
		var l := _new_state()
		l.p2.difficulty = diff
		_hatch_ember(l)
		l.p2.set_ember_follow(true, true, false)
		l.set_location("planet")
		l.p2.damage_ember(9, Vector3.ZERO)
		l.set_location("ship")
		t.check(l.p2.ember_status() == ("ship" if diff == "standard" else "dead"), "%s: leaving the area while Critical -> %s" % [diff, l.p2.ember_status()])
	# Player dies during Critical.
	for diff in ["standard", "hardcore"]:
		var d := _new_state()
		d.p2.difficulty = diff
		_hatch_ember(d)
		d.p2.set_ember_follow(true, true, false)
		d.p2.damage_ember(9, Vector3.ZERO)
		var r := d.die(Vector3.ZERO, Vector3.ZERO, Vector3(0, 0.45, 16), Vector3(2, 0, 2))
		t.check(r.ember == ("recovered" if diff == "standard" else "dead"), "%s: explorer dies during Critical -> %s" % [diff, r.ember])
	t.check(s.objective() != "", "objective present")


func _pod(t) -> void:
	var s := _new_state()
	_hatch_ember(s)
	s.p2.set_ember_follow(true, true, false)
	var r := s.die(Vector3.ZERO, Vector3.ZERO, Vector3(0, 0.45, 16), Vector3(3, 0, -2))
	t.check(r.ember == "pod" and s.p2.ember_status() == "in_pod" and s.p2.incident_position() == Vector3(3, 0, -2), "explorer dies: Emberling waits in a Pod where it was")
	t.check(s.p2.ember().incident.remaining_ms == null, "a Pod has no timer")
	t.check(s.objective().contains("Emberling"), "objective points at the Emberling Pod", s.objective())
	t.check(s.p2.release_ember_pod() and s.p2.ember_following() and not s.p2.release_ember_pod(), "Pod opens once: Emberling follows")
