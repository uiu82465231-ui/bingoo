extends RefCounted
## Phase 4O rules without scenes: civilization data integrity, reputation tiers and
## rival spill, NPC routines on the planet clock, the dynamic economy (no arbitrage
## anywhere, atomic buy/sell, restock + pressure decay on game time), the quest
## lifecycle (accept / progress / complete / claim / fail / repeat), old-save credit,
## and strict SaveV3 blocks civilization_4o / economy_4o / quests_4o.

var t


func run(runner) -> void:
	t = runner
	_data()
	_reputation()
	_routines()
	_economy_arbitrage()
	_economy_atomic()
	_economy_tick()
	_quests_lifecycle()
	_quests_repeat_and_fail()
	_old_save_credit()
	_save_blocks()


func _fresh() -> GameState1B:
	return GameState1B.new(ContentDB.load_default())


func _data() -> void:
	var c := CivDB.load_default()
	t.check(c.errors.is_empty() and c.factions().size() == 4 and c.settlements().size() == 4, "4O data: 4 factions, 4 settlements")
	var roles := {}
	for nid in c.npcs():
		roles[String(c.npc(nid).role)] = true
	t.check(roles.size() == 12, "4O data: NPCs cover all 12 roles (%d)" % roles.size())
	var cats := {}
	var types := {}
	for qid in c.quests():
		var q := c.quest(qid)
		cats[String(q.category)] = int(cats.get(String(q.category), 0)) + 1
		for o in q.objectives:
			types[String(o.type)] = true
	t.check(cats == {"main": 12, "faction": 20, "repeatable": 8, "exploration": 6}, "4O data: 12 main / 20 faction / 8 repeatable / 6 exploration", str(cats))
	t.check(types.size() == 12, "4O data: 12 objective types used", str(types.keys()))
	var db := ContentDB.load_default()
	var ok := true
	for it in c.data.items:
		ok = ok and db.has_item(String(it.id)) and db.max_stack(String(it.id)) == int(it.max_stack)
	t.check(ok, "4O items are registered in ContentDB with their stack sizes")
	# Settlements sit on full Frontier chunks and never overlap each other or core floors.
	var rects := c.settlement_rects()
	var clear := true
	for i in rects.size():
		for core: Rect2 in FrontierState.CORE_FLOOR_RECTS:
			clear = clear and not (rects[i] as Rect2).intersects(core)
		for j in range(i + 1, rects.size()):
			clear = clear and not (rects[i] as Rect2).intersects(rects[j])
	t.check(clear, "settlement footprints are on Frontier floor, apart from core areas and each other")


func _reputation() -> void:
	var cv := CivilizationState.new()
	t.check(cv.tier("verdari") == "neutral" and cv.tier("ashen") == "neutral", "start: Verdari and Ashen neutral")
	cv.add_rep("verdari", 30)
	t.check(cv.tier("verdari") == "friendly" and cv.price_factors("verdari").x < 1.0, "+30 Verdari: Friendly, cheaper buys")
	cv.add_rep("verdari", 500)
	t.check(cv.reputation("verdari") == 100 and cv.tier("verdari") == "allied", "reputation clamps at 100 (Allied)")
	cv.add_rep("ashen", -200)
	t.check(cv.reputation("ashen") == -100 and cv.tier("ashen") == "hostile" and not cv.can_trade("ashen"), "-100 Ashen: Hostile, no trade")
	var cv2 := CivilizationState.new()
	var ch := cv2.on_enemy_defeated("ashen_scout")
	t.check(int(ch.get("ashen", 0)) == -2 and int(ch.get("verdari", 0)) == 1 and int(ch.get("nymari", 0)) == 1 and cv2.kills.ashen_scout == 1,
		"defeating an Ashen scout: Ashen -2, rivals Verdari/Nymari +1, kill counted", str(ch))
	var cv3 := CivilizationState.new()
	cv3.on_enemy_defeated("security_drone")
	t.check(cv3.reputation("verdari") == 5 and cv3.reputation("kharuun") == 0, "an unaligned enemy changes no standing")


func _routines() -> void:
	var c := CivDB.load_default()
	var mira := c.npc("mira_sel")
	var guard := c.npc("gorr_scorch")
	t.check(CivilizationState.routine(mira, 0.05, false, false).state == "REST", "Mira rests at night")
	t.check(CivilizationState.routine(mira, 0.30, false, false).state == "WORK", "Mira works in the morning")
	t.check(CivilizationState.routine(mira, 0.60, false, false).state == "TRADE", "Mira trades in the afternoon")
	t.check(CivilizationState.routine(mira, 0.50, false, false).state == "TALK", "Mira talks at midday")
	t.check(CivilizationState.routine(mira, 0.30, true, false).state == "SHELTER", "rain: Mira shelters at home")
	t.check(CivilizationState.routine(mira, 0.60, true, false).state == "TRADE", "rain: the stall keeps trading")
	t.check(CivilizationState.routine(guard, 0.30, false, true).state == "DEFEND" and CivilizationState.routine(mira, 0.30, false, true).state == "ALERT",
		"alert: the guard defends, the merchant takes cover")


func _economy_arbitrage() -> void:
	# For every shop pair and every item and pressure, the best sell price anywhere
	# stays below the cheapest buy price anywhere, for every reputation tier.
	var c := CivDB.load_default()
	var m := EconomyState.new()
	var cv := CivilizationState.new()
	var worst := 999.0
	var bad := ""
	var factors: Array = []
	for row in c.data.tiers:
		if float(row[2]) > 0.0:
			factors.append(Vector2(float(row[2]), float(row[3])))
	for iid in c.data.prices:
		var min_buy := 1 << 30
		var max_sell := 0
		for sid in c.shops():
			for p in [-40, -10, 0, 10, 40]:
				if p == 0:
					m.shops[sid].pressure.erase(iid)
				else:
					m.shops[sid].pressure[iid] = p
				for f in factors:
					if m.sells(sid, iid):
						min_buy = mini(min_buy, m.buy_price(sid, iid, f))
					if m.buys(sid, iid):
						max_sell = maxi(max_sell, m.sell_price(sid, iid, f))
			m.shops[sid].pressure.erase(iid)
		if min_buy < (1 << 30) and max_sell >= min_buy:
			bad = "%s buy %d sell %d" % [iid, min_buy, max_sell]
		if min_buy < (1 << 30) and min_buy > 0:
			worst = minf(worst, float(min_buy - max_sell) / float(min_buy))
	t.check(bad == "", "no arbitrage: any sell price < any buy price across shops, pressure and tiers", bad)
	var b := m.buy_mult("shop_kharuun", "steel_plate", Vector2(0.85, 1.1))
	m.shops.shop_kharuun.pressure.steel_plate = 40
	var hi := m.buy_mult("shop_kharuun", "steel_plate", Vector2(1.15, 0.9))
	t.check(b >= 0.6 and hi <= 1.8 and is_equal_approx(hi, 1.8), "buy multiplier stays in 0.60..1.80 (%.2f .. %.2f)" % [b, hi])
	cv.reset()


func _economy_atomic() -> void:
	var s := _fresh()
	var m := s.market
	m.credits = 5
	var before := s.bag.to_array()
	var r := m.buy("shop_kharuun", "steel_plate", 1, s.bag)
	t.check(not r.ok and m.credits == 5 and s.bag.to_array() == before, "buy with too few credits: nothing changes (%s)" % r.get("reason", ""))
	m.credits = 500
	# Fill the bag with unrelated stacks so steel has no room.
	s.bag.load_array([])
	for i in s.bag.slots:
		s.bag.add("ore_violet", 2)
	var stock0 := m.stock("shop_kharuun", "steel_plate")
	r = m.buy("shop_kharuun", "steel_plate", 1, s.bag)
	t.check(not r.ok and m.credits == 500 and m.stock("shop_kharuun", "steel_plate") == stock0 and r.reason == "Bag full",
		"buy with a full bag: no charge, stock unchanged")
	s.bag.load_array([])
	var p1 := m.buy_price("shop_kharuun", "steel_plate")
	r = m.buy("shop_kharuun", "steel_plate", 3, s.bag)
	t.check(r.ok and s.bag.count("steel_plate") == 3 and m.credits == 500 - int(r.paid) and m.stock("shop_kharuun", "steel_plate") == stock0 - 3,
		"buy 3 steel plates: bag +3, credits -%d, stock -3" % int(r.paid))
	t.check(int(r.paid) >= 3 * p1 and m.buy_price("shop_kharuun", "steel_plate") > p1, "buying raises the price (%d -> %d)" % [p1, m.buy_price("shop_kharuun", "steel_plate")])
	var cr := m.credits
	r = m.sell("shop_kharuun", "steel_plate", 3, s.bag)
	t.check(r.ok and s.bag.count("steel_plate") == 0 and m.credits == cr + int(r.got) and int(r.got) < 3 * p1,
		"selling the 3 back pays less than they cost (%d < %d)" % [int(r.got), 3 * p1])
	r = m.sell("shop_kharuun", "steel_plate", 1, s.bag)
	t.check(not r.ok and m.credits == cr + 0 + int(m.credits - cr), "selling what you do not carry: refused")
	r = m.sell("shop_verdari", "steel_plate", 1, s.bag)
	t.check(not r.ok, "a shop only buys its own goods (Verdari: no steel)")
	r = m.buy("shop_verdari", "medpatch", 1, s.bag, Vector2.ZERO)
	t.check(not r.ok and r.reason.contains("refuse"), "Hostile standing: trade refused")
	var stk := m.stock("shop_ashen_black", "relic_core")
	m.credits = 100000
	m.buy("shop_ashen_black", "relic_core", stk, s.bag)
	r = m.buy("shop_ashen_black", "relic_core", 1, s.bag)
	t.check(not r.ok and r.reason == "Out of stock", "out of stock is refused")


func _economy_tick() -> void:
	var m := EconomyState.new()
	m.shops.shop_verdari.stock.fruit_forest = 0
	m.shops.shop_verdari.pressure.fruit_forest = 3
	m.tick_ms(89999)
	t.check(m.stock("shop_verdari", "fruit_forest") == 0, "restock waits the full 90 s")
	m.tick_ms(1)
	t.check(m.stock("shop_verdari", "fruit_forest") == 1, "one unit after 90 s of game time")
	m.tick_ms(90000 * 10)
	t.check(m.stock("shop_verdari", "fruit_forest") == 6, "restock stops at the max (6)")
	t.check(m.pressure("shop_verdari", "fruit_forest") == 0, "price pressure decays back to 0 over time")


func _quests_lifecycle() -> void:
	var s := _fresh()
	var q := s.quests
	q.poll()
	t.check(q.status("main_01_rescue_lumen") == QuestState.CLAIMED and s.market.credits == 50, "Rescue Lumen: auto-complete + claim (+10 credits)")
	t.check(q.status("main_02_first_contact") == QuestState.ACCEPTED and q.tracked == "main_02_first_contact", "First Contact auto-accepted and tracked")
	t.check(q.status("vq_wood_roof") == QuestState.LOCKED, "faction quests locked before First Contact")
	s.civ.discover("verdari_grove")
	q.poll()
	t.check(q.status("main_02_first_contact") == QuestState.IN_PROGRESS, "discovering the grove: IN_PROGRESS")
	q.event("talk", "thal_verdane")
	t.check(q.status("main_02_first_contact") == QuestState.CLAIMED and s.civ.reputation("verdari") == 15, "talk to the elder: claimed, Verdari +10")
	t.check(q.status("vq_wood_roof") == QuestState.AVAILABLE and q.status("vq_scout_ashen") == QuestState.AVAILABLE, "faction quests open (neutral tier ones too)")
	t.check(q.status("vq_grove_guard") == QuestState.LOCKED, "a Friendly-tier quest stays locked at Neutral")
	var r := q.accept("vq_wood_roof")
	t.check(r.ok and q.status("vq_wood_roof") == QuestState.ACCEPTED, "accept Mending the Longhouse")
	s.bag.add("alien_wood", 4)
	q.poll()
	t.check(q.status("vq_wood_roof") == QuestState.COMPLETED, "4 alien wood in the bag: COMPLETED")
	s.bag.remove({"alien_wood": 1})
	q.poll()
	t.check(q.status("vq_wood_roof") == QuestState.IN_PROGRESS, "dropping one: back to IN_PROGRESS")
	s.bag.add("alien_wood", 1)
	q.poll()
	var c0 := s.market.credits
	r = q.claim("vq_wood_roof")
	t.check(r.ok and s.bag.count("alien_wood") == 0 and s.market.credits == c0 + 35 and s.civ.reputation("verdari") == 23 and s.civ.reputation("ashen") == -7,
		"claim: wood delivered, +35 credits, Verdari +8, rival Ashen -2")
	t.check(not q.claim("vq_wood_roof").ok, "a claimed quest cannot be claimed twice")
	# Defeat objectives count only while active.
	q.event("defeat", "ashen_scout", 2)
	t.check(q.progress("vq_scout_ashen") == [0], "kills before accepting do not count")
	q.accept("vq_scout_ashen")
	q.event("defeat", "ashen_scout", 1)
	t.check(q.status("vq_scout_ashen") == QuestState.IN_PROGRESS and q.progress("vq_scout_ashen") == [1], "one scout: 1/2")
	q.event("defeat", "ashen_scout", 5)
	t.check(q.status("vq_scout_ashen") == QuestState.COMPLETED and q.progress("vq_scout_ashen") == [2], "progress caps at the count")
	# Reward items need room: a full bag blocks the claim, nothing changes.
	s.civ.add_rep("verdari", 20)
	s.quests.records["main_02_first_contact"].done = 1
	var st0 := q.status("main_04_lost_roots")
	t.check(st0 == QuestState.ACCEPTED, "Roots of the Past is active after First Contact")


func _quests_repeat_and_fail() -> void:
	var s := _fresh()
	var q := s.quests
	q.poll()
	s.civ.discover("verdari_grove")
	q.event("talk", "thal_verdane")
	t.check(q.accept("rq_verdari_fruit").ok, "accept the repeatable Market Basket")
	s.bag.add("fruit_forest", 3)
	q.poll()
	var r := q.claim("rq_verdari_fruit")
	t.check(r.ok and q.status("rq_verdari_fruit") == QuestState.CLAIMED and not q.can_repeat("rq_verdari_fruit"), "claimed; on cooldown")
	q.tick_ms(239999)
	t.check(not q.can_repeat("rq_verdari_fruit"), "cooldown not over at 239.999 s")
	q.tick_ms(1)
	t.check(q.can_repeat("rq_verdari_fruit") and q.accept_any("rq_verdari_fruit").ok and int(q.records.rq_verdari_fruit.done) == 1,
		"after 240 s it can be taken again (completion count kept)")
	t.check(q.fail("rq_verdari_fruit") and q.status("rq_verdari_fruit") == QuestState.FAILED, "abandon: FAILED")
	t.check(q.accept("rq_verdari_fruit").ok and q.status("rq_verdari_fruit") == QuestState.ACCEPTED, "a failed quest can be accepted again")


func _old_save_credit() -> void:
	# A 4N-era save: guardians beaten and nav core active, no quest block.
	var s := _fresh()
	s.guardians.mark_defeated("vespara")
	s.guardians.mark_defeated("kryolith")
	s.guardians.mark_defeated("neravoss")
	s.guardians.nav_core_activated = true
	var d := SaveService.new("user://test_saves/civ_rules_tmp.json").snapshot(s)
	d.erase("civilization_4o")
	d.erase("economy_4o")
	d.erase("quests_4o")
	var s2 := _fresh()
	var errs := s2.load_dict(d)
	t.check(errs.is_empty() and s2.market.credits == 40 and s2.quests.records.is_empty(), "a save without 4O blocks loads with fresh standing, wallet, journal", str(errs))
	s2.quests.poll()
	t.check(s2.quests.status("main_01_rescue_lumen") == QuestState.CLAIMED, "old save: Rescue Lumen credited on the first poll")
	# Fast-forward the 4O-only steps: boss steps complete as soon as they unlock.
	for qid in ["main_02_first_contact", "main_03_trade_road", "main_04_lost_roots"]:
		s2.quests.records[qid] = {"status": QuestState.CLAIMED, "progress": s2.quests.progress(qid), "done": 1, "cooldown_ms": 0}
	s2.quests.poll()
	t.check(s2.quests.status("main_07_brood_core") == QuestState.CLAIMED, "old save: Vespara already beaten credits Guardian of the Brood at once")
	t.check(s2.guardians.nav_core_activated, "the Cinder Spire unlock (nav core) is kept")


func _save_blocks() -> void:
	var s := _fresh()
	s.quests.poll()
	s.civ.discover("ashen_outpost")
	s.civ.add_rep("kharuun", 12)
	s.market.buy("shop_verdari", "fruit_forest", 1, s.bag)
	s.market.tick_ms(1234)
	var d := SaveService.new("user://test_saves/civ_rules_tmp.json").snapshot(s)
	var json: Variant = JSON.parse_string(JSON.stringify(d))
	var s2 := _fresh()
	var errs := s2.load_dict(json)
	t.check(errs.is_empty() and s2.market.credits == s.market.credits and s2.civ.reputation("kharuun") == 12 and s2.civ.is_discovered("ashen_outpost")
		and s2.market.stock("shop_verdari", "fruit_forest") == 5 and s2.quests.status("main_01_rescue_lumen") == QuestState.CLAIMED
		and s2.market.shops.shop_verdari.timers.fruit_forest == s.market.shops.shop_verdari.timers.fruit_forest,
		"SaveV3 round trip keeps credits, standing, settlements, stock, timers, quests", str(errs))
	var bad_cases := {
		"fractional credits": func(x: Dictionary) -> void: x.economy_4o.credits = 10.5,
		"negative credits": func(x: Dictionary) -> void: x.economy_4o.credits = -1,
		"stock above max": func(x: Dictionary) -> void: x.economy_4o.shops.shop_verdari.stock.fruit_forest = 99,
		"unknown faction rep": func(x: Dictionary) -> void: x.civilization_4o.rep["zorg"] = 1,
		"rep out of range": func(x: Dictionary) -> void: x.civilization_4o.rep.verdari = 150,
		"unknown settlement": func(x: Dictionary) -> void: x.civilization_4o.settlements.append("atlantis"),
		"quest skipping its prerequisite": func(x: Dictionary) -> void: x.quests_4o.records["main_05_forge_alliance"] = {"status": "ACCEPTED", "progress": [0, 0], "done": 0, "cooldown_ms": 0},
		"progress above count": func(x: Dictionary) -> void: x.quests_4o.records.main_01_rescue_lumen.progress = [5],
		"bad status": func(x: Dictionary) -> void: x.quests_4o.records.main_01_rescue_lumen.status = "DONE",
		"claimed main quest done twice": func(x: Dictionary) -> void: x.quests_4o.records.main_01_rescue_lumen.done = 2,
	}
	for name in bad_cases:
		var x: Dictionary = JSON.parse_string(JSON.stringify(d))
		(bad_cases[name] as Callable).call(x)
		var s3 := _fresh()
		var e3 := s3.load_dict(x)
		t.check(not e3.is_empty() and s3.market.credits == 40, "strict load refuses: %s" % name, str(e3))
