extends RefCounted
## Phase 4O SaveV3 compatibility (10 cases) and anti-duplication.
## Every file goes through SaveService under user://test_saves/ (never the player save).
##   1-3  older saves (SaveV1 1B, SaveV2 2A, SaveV3 4N) load with fresh 4O standing
##   4    a full 4O save round-trips every 4O block exactly
##   5-9e a bad 4O block rejects the whole file and leaves the running state untouched
##        (9b-9e: raid phases must carry their wave's raiders / their recorded result)
##   10   4O blocks inside a SaveV2 are rejected
## Anti-duplication: dungeon reward, quest reward, shop trades and turret ammo cannot be
## doubled through save + reload.

const DIR := "user://test_saves/compat_4o"
const FIX := "res://tests/fixtures/saves/"

var t


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(DIR)
	_older_saves()
	_full_round_trip()
	_bad_blocks()
	_v2_with_4o()
	_anti_duplication()


func _fresh() -> GameState1B:
	return GameState1B.new(ContentDB.load_default())


func _write(name: String, data: Dictionary) -> SaveService:
	var path := DIR + "/" + name + ".json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return SaveService.new(path)


func _load_fixture(fname: String) -> Dictionary:
	var gs := _fresh()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIX + fname))
	var svc := _write("fx_" + fname.get_basename(), data)
	var st := svc.load_into(gs)
	return {"status": st, "state": gs, "error": svc.last_error}


func _older_saves() -> void:
	var cases := [["save_v1_from_1b.json", "1: SaveV1 (1B)"], ["save_v2_from_2a.json", "2: SaveV2 (2A)"], ["save_v3_4n_web.json", "3: SaveV3 (4N, no 4O blocks)"]]
	for c in cases:
		var r := _load_fixture(String(c[0]))
		var gs: GameState1B = r.state
		var ok: bool = r.status == SaveService.Status.OK
		t.check(ok, "compat %s loads" % String(c[1]), String(r.error))
		if ok:
			t.check(gs.market.credits == 40 and gs.civ.reputation("verdari") == 5 and gs.civ.reputation("ashen") == -5
				and gs.dungeons.discovered.is_empty() and gs.defense.phase() == "IDLE" and not gs.in_dungeon(),
				"compat %s: fresh 4O standing, wallet, dungeons, defense" % String(c[1]))
	# The 4N save is late-game enough that predicates credit progress on the first poll.
	var r4: Dictionary = _load_fixture("save_v3_4n_web.json")
	if r4.status == SaveService.Status.OK:
		var gs4: GameState1B = r4.state
		gs4.quests.poll()
		t.check(gs4.quests.is_claimed("main_01_rescue_lumen"), "compat 3: old progress credits main step 1 on the first poll")


func _rich_state() -> GameState1B:
	var gs := _fresh()
	gs.market.add_credits(321)
	gs.civ.add_rep("kharuun", 33)
	gs.civ.discover("verdari_grove")
	gs.civ.meet("thal_verdane")
	gs.quests.poll()
	gs.dungeons.discover("broken_foundry")
	gs.dungeons.inside = "broken_foundry"
	gs.dungeons.switch_relay("broken_foundry", "r2", 1)
	var op := gs.outpost
	for row in [["defense_turret", Vector3(6, 0, 12)], ["defense_ammo_depot", Vector3(8, 0, 12)]]:
		var sid := "s%d" % op.next_id
		op.next_id += 1
		op.structures[sid] = op._make_structure(sid, String(row[0]), row[1], 0.0)
	gs.defense.sync_structures()
	gs.defense.start_raid()
	gs.checkpoint_position = gs.dungeons.origin("broken_foundry") + Vector3(-3.5, 0, 0)
	return gs


func _blocks(d: Dictionary) -> Dictionary:
	var out := {}
	for k in ["civilization_4o", "economy_4o", "quests_4o", "dungeons_4o", "defense_4o"]:
		out[k] = d.get(k)
	return out


func _full_round_trip() -> void:
	var gs := _rich_state()
	var svc := SaveService.new(DIR + "/full.json")
	t.check(svc.save(gs), "4: a 4O state saves", svc.last_error)
	var back := _fresh()
	var st := SaveService.new(DIR + "/full.json").load_into(back)
	t.check(st == SaveService.Status.OK, "4: the 4O save loads back")
	var a := _blocks(svc.snapshot(gs))
	var b := _blocks(svc.snapshot(back))
	t.check(JSON.stringify(a) == JSON.stringify(b), "4: every 4O block round-trips exactly")
	t.check(back.in_dungeon() and back.defense.phase() == "WARNING" and back.market.credits == gs.market.credits, "4: inside-dungeon + raid + wallet restored")


func _bad_blocks() -> void:
	var gs := _rich_state()
	var base := SaveService.new(DIR + "/base.json").snapshot(gs)
	var cases := [
		["5: civilization_4o rep out of range", func(d): d.civilization_4o.rep.verdari = 150],
		["6: economy_4o fractional credits", func(d): d.economy_4o.credits = 10.5],
		["7: quests_4o unknown quest id", func(d): d.quests_4o.records["no_such_quest"] = {"status": "ACCEPTED", "progress": [], "done": 0, "cooldown_ms": 0}],
		["8: dungeons_4o inside an undiscovered site", func(d): d.dungeons_4o.inside = "silent_archive"],
		["9: defense_4o names a missing structure", func(d): d.defense_4o.hp["s999"] = 10],
		["9b: defense_4o raid ASSAULT with no raiders", func(d): d.defense_4o.raid.phase = "ASSAULT"; d.defense_4o.raid.raiders = []],
		["9c: defense_4o raid WARNING with no raiders", func(d): d.defense_4o.raid.raiders = []],
		["9d: defense_4o raid raiders not matching the wave", func(d): d.defense_4o.raid.raiders.append(d.defense_4o.raid.raiders[0].duplicate())],
		["9e: defense_4o raid RECOVERY without a history row", func(d): d.defense_4o.raid.phase = "RECOVERY"; d.defense_4o.raid.result = "won"],
	]
	for c in cases:
		var d: Dictionary = JSON.parse_string(JSON.stringify(base))
		(c[1] as Callable).call(d)
		var running := _fresh()
		running.market.add_credits(7)
		var before := JSON.stringify(SaveService.new(DIR + "/x.json").snapshot(running))
		var st := _write("bad_%d" % cases.find(c), d).load_into(running)
		var after := JSON.stringify(SaveService.new(DIR + "/x.json").snapshot(running))
		t.check(st == SaveService.Status.INVALID and before == after, "compat %s: whole file rejected, running state untouched" % String(c[0]))


func _v2_with_4o() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIX + "save_v2_from_2a.json"))
	data["economy_4o"] = {"version": 1, "credits": 999, "shops": {}, "earned": 0, "spent": 0}
	var gs := _fresh()
	var st := _write("v2_4o", data).load_into(gs)
	t.check(st != SaveService.Status.OK and gs.market.credits == 40, "compat 10: a SaveV2 carrying a 4O block is rejected")


func _reload(gs: GameState1B, name: String) -> GameState1B:
	var path := DIR + "/" + name + ".json"
	SaveService.new(path).save(gs)
	var back := _fresh()
	SaveService.new(path).load_into(back)
	return back


func _anti_duplication() -> void:
	# Dungeon reward: claim, save, reload, claim again -> refused, one seed only.
	var gs := _fresh()
	var did := "sanctuary_lost_roots"
	gs.dungeons.enter(did, gs.quests)
	for r in gs.dungeons.room_defs(did):
		if String(r.kind) != "reward":
			gs.dungeons.room(did, String(r.id)).solved = true
	t.check(bool(gs.dungeons.claim_reward(gs, did).ok), "anti-dup: dungeon reward claimed once")
	var back := _reload(gs, "dup_dungeon")
	t.check(not bool(back.dungeons.claim_reward(back, did).ok) and back.bag.count("sanctuary_seed") == 1, "anti-dup: reload cannot claim the dungeon reward again")
	# Quest reward: claimed status survives reload; claim again refused.
	var gq := _fresh()
	gq.quests.poll()
	var claimed := gq.quests.is_claimed("main_01_rescue_lumen")
	var cr := gq.market.credits
	var bq := _reload(gq, "dup_quest")
	t.check(claimed and not bool(bq.quests.claim("main_01_rescue_lumen").ok) and bq.market.credits == cr, "anti-dup: a claimed quest pays once across reloads")
	# Shop: buy then reload keeps stock and credits in step (no free restock).
	var gm := _fresh()
	gm.market.add_credits(500)
	var item := String(gm.civ.cdb.shop("shop_kharuun").sells[0].item_id)
	var stock0: int = gm.market.stock("shop_kharuun", item)
	var res: Dictionary = gm.market.buy("shop_kharuun", item, 2, gm.bag)
	var bm := _reload(gm, "dup_shop")
	t.check(bool(res.ok) and bm.market.stock("shop_kharuun", item) == stock0 - 2 and bm.bag.count(item) == 2
		and bm.market.credits == gm.market.credits, "anti-dup: a purchase is saved with its stock and credits")
	var sell: Dictionary = bm.market.sell("shop_kharuun", item, 3, bm.bag)
	t.check(not bool(sell.ok) and bm.bag.count(item) == 2, "anti-dup: selling more than you hold changes nothing")
	# Turret ammo: loaded packs leave the bag exactly once.
	var gd := _rich_state()
	var tur := ""
	for sid in gd.defense.defense_sids():
		if String(gd.outpost.structures[sid].module_id) == "defense_turret":
			tur = sid
	gd.defense.fire(tur)
	gd.bag.add("turret_ammo", 1)
	gd.defense.load_ammo(tur, gd.bag)
	var bd := _reload(gd, "dup_ammo")
	t.check(bd.defense.ammo_of(tur) == gd.defense.ammo_of(tur) and bd.bag.count("turret_ammo") == 0, "anti-dup: turret ammo and packs survive reload exactly once")
