extends RefCounted
## Phase 4O rules without scenes (O5–O7): dungeon puzzles (light, crystal, power, pressure,
## repair), door gating, fight-room kills, the one-time atomic reward, Silent Archive seal,
## enemy loot RNG and kill awards, defense structures (HP, shields, power, ammo, depots, filters),
## the raid lifecycle (won / lost / cooldown / quest hooks), patrol respawn and the strict
## SaveV3 blocks dungeons_4o / defense_4o.

var t


func run(runner) -> void:
	t = runner
	_dungeon_data()
	_puzzles_solve()
	_pressure_and_repair()
	_gating_fights_reward()
	_archive_seal()
	_enemy_rules()
	_dungeon_save()
	_defense_structures()
	_turrets()
	_raid_lifecycle()
	_raid_due_and_quest()
	_patrols()
	_defense_save()


func _fresh() -> GameState1B:
	return GameState1B.new(ContentDB.load_default())


## Solves every puzzle room of `did` through the public moves (brute force where needed).
func _solve_room(ds: DungeonState, did: String, rid: String, gs = null) -> bool:
	var rdef := ds.room_def(did, rid)
	var rec := ds.room(did, rid)
	var n := (rec.p as Array).size()
	match DungeonState.puzzle_type(rdef):
		"light":
			for i in n:
				var guard := 0
				while int(ds.room(did, rid).p[i]) != ds.light_target(did, rid, i) and guard < 4:
					ds.rotate_mirror(did, rid, i)
					guard += 1
		"crystal":
			for i in n:
				var guard := 0
				while int(ds.room(did, rid).p[i]) != 0 and guard < 4:
					ds.turn_crystal(did, rid, i)
					guard += 1
		"power":
			var start: Array = (rec.p as Array).duplicate()
			for mask in (1 << n):
				var p: Array = start.duplicate()
				for i in n:
					if (mask >> i) & 1 == 1:
						DungeonState._power_flip(p, i)
				if DungeonState._all_eq(p, 1):
					for i in n:
						if (mask >> i) & 1 == 1:
							ds.switch_relay(did, rid, i)
					break
		"pressure":
			for k in ds.pressure_order(did, rid):
				ds.step_plate(did, rid, int(k))
		"repair":
			var parts := DungeonState._puzzle_n(rdef)
			for k in parts:
				ds.pick_part(did, rid, k)
			ds.install_parts(did, rid, gs.bag if gs != null else null)
	return ds.is_solved(did, rid)


func _dungeon_data() -> void:
	var ds := DungeonState.new()
	t.check(ds.ids().size() == 4, "4O: 4 dungeons", str(ds.ids()))
	var types := {}
	var fight_kinds := {}
	var all_unsolved := true
	for did in ds.ids():
		ds.discover(did)
		for r in ds.room_defs(did):
			var pt := DungeonState.puzzle_type(r)
			if pt != "":
				types[pt] = true
				all_unsolved = all_unsolved and not ds.is_solved(did, String(r.id))
			for e in r.get("enemies", []):
				fight_kinds[String(e)] = true
	t.check(types.size() == 5 and types.has("light") and types.has("crystal") and types.has("power") and types.has("pressure") and types.has("repair"),
		"4O dungeons use all 5 puzzle types", str(types.keys()))
	t.check(all_unsolved, "every puzzle starts unsolved")
	t.check(fight_kinds.has("ancient_defender") and fight_kinds.has("security_drone") and fight_kinds.has("crystal_warden"), "dungeon fights use the ancient enemy kinds")
	# Start states are deterministic (same ids -> same puzzle).
	var ds2 := DungeonState.new()
	ds2.discover("broken_foundry")
	t.check(ds2.room("broken_foundry", "r2").p == ds.room("broken_foundry", "r2").p, "puzzle start states are deterministic per dungeon/room")
	var order: Array = ds.pressure_order("silent_archive", "r5")
	var sorted_o: Array = order.duplicate()
	sorted_o.sort()
	t.check(sorted_o == [0, 1, 2, 3] and order != [0, 1, 2, 3], "pressure order is a shuffled permutation", str(order))


func _puzzles_solve() -> void:
	var gs := _fresh()
	var ds: DungeonState = gs.dungeons
	var ok := true
	var detail := ""
	for did in ds.ids():
		ds.discover(did)
		ds.inside = did
		var rs := ds.room_defs(did)
		for i in rs.size():
			var r: Dictionary = rs[i]
			var rid := String(r.id)
			if String(r.kind) == "fight":
				for k in (r.enemies as Array).size():
					ds.defeat_enemy(did, rid, k)
			elif String(r.kind) == "puzzle":
				gs.bag.add("repair_kit", 2)
				if not _solve_room(ds, did, rid, gs):
					ok = false
					detail += "%s/%s " % [did, rid]
	t.check(ok, "every puzzle in every dungeon is solvable through its moves", detail)
	# Light beam reach grows as mirrors line up.
	var d2 := DungeonState.new()
	d2.discover("sanctuary_lost_roots")
	d2.inside = "sanctuary_lost_roots"
	t.check(d2.beam_reach("sanctuary_lost_roots", "r2") < 3, "light: beam stops at the first mis-turned mirror")
	var before: Array = d2.room("sanctuary_lost_roots", "r2").p.duplicate()
	d2.turn_crystal("sanctuary_lost_roots", "r2", 0)
	t.check(d2.room("sanctuary_lost_roots", "r2").p == before, "a move of the wrong puzzle type changes nothing")
	# Crystal coupling: turning crystal 0 also turns crystal 1.
	var d3 := DungeonState.new()
	d3.discover("drowned_observatory")
	d3.inside = "drowned_observatory"
	var c0: Array = d3.room("drowned_observatory", "r2").p.duplicate()
	d3.turn_crystal("drowned_observatory", "r2", 0)
	var c1: Array = d3.room("drowned_observatory", "r2").p
	t.check(int(c1[0]) == (int(c0[0]) + 1) % 4 and int(c1[1]) == (int(c0[1]) + 1) % 4 and int(c1[2]) == int(c0[2]), "crystal: turning one turns its right neighbour")
	# Power: flipping a relay flips its neighbours.
	var d4 := DungeonState.new()
	d4.discover("broken_foundry")
	d4.inside = "broken_foundry"
	var p0: Array = d4.room("broken_foundry", "r2").p.duplicate()
	d4.switch_relay("broken_foundry", "r2", 1)
	var p1: Array = d4.room("broken_foundry", "r2").p
	t.check(int(p1[0]) == 1 - int(p0[0]) and int(p1[1]) == 1 - int(p0[1]) and int(p1[2]) == 1 - int(p0[2]), "power: a switch flips itself and both neighbours")
	# Moves only work inside the dungeon.
	d4.inside = ""
	t.check(not bool(d4.switch_relay("broken_foundry", "r2", 0).ok), "puzzles cannot be worked from outside the dungeon")


func _pressure_and_repair() -> void:
	var ds := DungeonState.new()
	var did := "sanctuary_lost_roots"
	ds.discover(did)
	ds.inside = did
	ds.defeat_enemy(did, "r3", 0)
	_solve_room(ds, did, "r2")
	var order: Array = ds.pressure_order(did, "r4")
	var res: Dictionary = ds.step_plate(did, "r4", int(order[0]))
	t.check(int(res.step) == 1, "pressure: the first plate in glyph order counts")
	var again: Dictionary = ds.step_plate(did, "r4", int(order[0]))
	t.check(int(again.step) == 1 and not bool(again.reset), "pressure: standing on the same plate again does nothing")
	var wrong := int(order[2])
	var rs: Dictionary = ds.step_plate(did, "r4", wrong)
	t.check(bool(rs.reset) and int(rs.step) == 0, "pressure: a wrong plate resets the sequence")
	for k in order:
		ds.step_plate(did, "r4", int(k))
	t.check(ds.is_solved(did, "r4"), "pressure: the full glyph order solves the room")
	# Repair: parts or a Repair Kit.
	var gs := _fresh()
	var d2: DungeonState = gs.dungeons
	var bf := "broken_foundry"
	d2.discover(bf)
	d2.inside = bf
	_solve_room(d2, bf, "r2")
	d2.defeat_enemy(bf, "r3", 0)
	d2.defeat_enemy(bf, "r3", 1)
	var none: Dictionary = d2.install_parts(bf, "r4", gs.bag)
	t.check(not bool(none.ok) and String(none.reason).contains("spare part"), "repair: nothing carried and no kit -> refused")
	d2.pick_part(bf, "r4", 0)
	t.check(not bool(d2.pick_part(bf, "r4", 0).ok), "repair: a part can be picked up once")
	var one: Dictionary = d2.install_parts(bf, "r4", gs.bag)
	t.check(bool(one.ok) and int(one.installed) == 1 and not bool(one.solved), "repair: one of two parts installed")
	gs.bag.add("repair_kit", 1)
	var kit: Dictionary = d2.install_parts(bf, "r4", gs.bag)
	t.check(bool(kit.used_kit) and bool(kit.solved) and gs.bag.count("repair_kit") == 0, "repair: a Repair Kit stands in for the missing part")
	t.check(d2.parts_carried(bf, "r4") == 0, "repair: nothing left carried after the kit")


func _gating_fights_reward() -> void:
	var gs := _fresh()
	var ds: DungeonState = gs.dungeons
	var did := "sanctuary_lost_roots"
	ds.enter(did, gs.quests)
	t.check(ds.inside == did and ds.is_discovered(did), "entering discovers and sets the zone")
	t.check(not ds.door_open(did, 1), "door after the light puzzle starts closed")
	var order: Array = ds.pressure_order(did, "r4")
	ds.step_plate(did, "r4", int(order[0]))
	t.check(int(ds.room(did, "r4").p[0]) == 0, "a puzzle behind a closed door cannot be worked")
	_solve_room(ds, did, "r2")
	t.check(ds.door_open(did, 1) and not ds.door_open(did, 2), "solving room 2 opens its door; the fight room stays shut")
	var fr: Dictionary = ds.defeat_enemy(did, "r3", 0)
	t.check(bool(fr.solved) and ds.door_open(did, 2), "defeating the room's enemy opens the fight door")
	t.check(not bool(ds.defeat_enemy(did, "r3", 0).ok), "an enemy counts once")
	t.check(not bool(ds.claim_reward(gs, did).ok), "reward stays sealed until every room before it is solved")
	_solve_room(ds, did, "r4")
	# Atomic reward: a full bag refuses and changes nothing.
	for i in gs.bag.slots:
		gs.bag.add("ore_cyan", 99)
	var credits0: int = gs.market.credits
	var full: Dictionary = ds.claim_reward(gs, did)
	t.check(not bool(full.ok) and gs.market.credits == credits0 and not ds.is_cleared(did), "full bag: reward refused, nothing granted")
	gs.bag.load_array([])
	gs.quests.poll()
	credits0 = gs.market.credits
	for qid in gs.quests.records.keys():
		if gs.quests.status(qid) == QuestState.COMPLETED:
			gs.quests.records[qid].status = QuestState.FAILED   # isolate the reward from quest payouts
	var rw: Dictionary = ds.claim_reward(gs, did)
	t.check(bool(rw.ok) and gs.market.credits == credits0 + 60 and gs.bag.count("sanctuary_seed") == 1 and ds.is_cleared(did), "reward: credits + items, dungeon cleared")
	t.check(not bool(ds.claim_reward(gs, did).ok) and gs.bag.count("sanctuary_seed") == 1, "reward cannot be claimed twice")
	t.check(gs.quests._predicate({"type": "dungeon", "target": did, "count": 1}) == 1, "quest dungeon objective credits the cleared site")
	t.check(gs.quests._predicate({"type": "explore", "target": did, "count": 1}) == 1, "quest explore objective credits the discovered site")


func _archive_seal() -> void:
	var gs := _fresh()
	var ce: Dictionary = gs.dungeons.can_enter("silent_archive", gs.quests)
	t.check(not bool(ce.ok) and String(ce.reason).contains("Sealed"), "Silent Archive is sealed before its quest", String(ce.reason))
	t.check(bool(gs.dungeons.can_enter("broken_foundry", gs.quests).ok), "other dungeons are open")
	gs.quests.records["main_09_guardian_cores"] = {"status": QuestState.CLAIMED, "progress": [0, 0, 0], "done": 1, "cooldown_ms": 0}
	t.check(bool(gs.dungeons.can_enter("silent_archive", gs.quests).ok), "Silent Archive opens once its quest is done")


func _enemy_rules() -> void:
	var c := CivDB.load_default()
	t.check(c.enemies().size() == 6, "4O: 6 enemy kinds")
	var a := EnemyRules.roll_loot(c.enemy("ashen_heavy"), 12345)
	var b := EnemyRules.roll_loot(c.enemy("ashen_heavy"), 12345)
	t.check(a == b, "loot rolls are deterministic for a seed")
	t.check(int(a.seed) != 12345 and int(a.seed) > 0, "the loot seed advances")
	var always := true
	var s := 7
	for i in 30:
		var r := EnemyRules.roll_loot(c.enemy("ashen_heavy"), s)
		s = int(r.seed)
		var has_scrap := false
		for it in r.items:
			if String(it[0]) == "ashen_scrap":
				has_scrap = true
		always = always and has_scrap
	t.check(always, "100% loot always drops (Ashen Heavy scrap)")
	var gs := _fresh()
	gs.quests.poll()   # settle auto-claimed quests first so only the kill moves credits
	var rep0: int = gs.civ.reputation("ashen")
	var nym0: int = gs.civ.reputation("nymari")
	var cr0: int = gs.market.credits
	var aw := EnemyRules.award_kill(gs, "ashen_scout", 99)
	t.check(gs.civ.reputation("ashen") == rep0 - 2 and gs.civ.reputation("nymari") == nym0 + 1, "killing an Ashen raider: Ashen -2, rivals +1")
	t.check(gs.market.credits == cr0 + int(c.enemy("ashen_scout").credits) and int(aw.credits) > 0, "kills pay their Star Credits")
	t.check(int(gs.civ.kills.get("ashen_scout", 0)) == 1, "kills are counted per kind")
	var aw2 := EnemyRules.award_kill(gs, "ancient_defender", int(aw.seed))
	t.check(gs.civ.reputation("ashen") == rep0 - 2 and (aw2.rep as Dictionary).is_empty(), "ancient machines carry no faction")


func _dungeon_save() -> void:
	var ds := DungeonState.new()
	ds.discover("broken_foundry")
	ds.discover("sanctuary_lost_roots")
	ds.inside = "broken_foundry"
	ds.switch_relay("broken_foundry", "r2", 0)
	ds.rng = 5555
	var d := ds.to_dict()
	var back := DungeonState.new()
	t.check(back.restore(JSON.parse_string(JSON.stringify(d))), "dungeons_4o round-trips through JSON")
	t.check(back.to_dict() == d and back.inside == "broken_foundry" and back.rng == 5555, "dungeons_4o restores rooms, inside and RNG")
	var bad: Array = []
	var x: Dictionary = d.duplicate(true)
	x["extra"] = 1
	bad.append(x)
	x = d.duplicate(true)
	x.inside = "drowned_observatory"
	bad.append(x)
	x = d.duplicate(true)
	x.cleared = ["broken_foundry"]
	bad.append(x)
	x = d.duplicate(true)
	x.rooms.broken_foundry.r2.p = [1, 1]
	bad.append(x)
	x = d.duplicate(true)
	x.rooms.broken_foundry.r2.p = [2, 1, 1]
	bad.append(x)
	x = d.duplicate(true)
	x.rng = 1.5
	bad.append(x)
	x = d.duplicate(true)
	x.rooms.broken_foundry.r1.solved = false
	bad.append(x)
	x = d.duplicate(true)
	(x.rooms as Dictionary).erase("sanctuary_lost_roots")
	bad.append(x)
	var rejected := 0
	for b in bad:
		var probe := DungeonState.new()
		if not probe.restore(b):
			rejected += 1
	t.check(rejected == bad.size(), "dungeons_4o strict: %d/%d bad records rejected" % [rejected, bad.size()])
	var keep := DungeonState.new()
	keep.discover("drowned_observatory")
	var snap := keep.to_dict()
	keep.restore(bad[0])
	t.check(keep.to_dict() == snap, "a rejected dungeons_4o record leaves the state untouched")


func _place(gs: GameState1B, mid: String, pos: Vector3) -> String:
	var sid := "s%d" % gs.outpost.next_id
	gs.outpost.next_id += 1
	gs.outpost.structures[sid] = gs.outpost._make_structure(sid, mid, pos, 0.0)
	gs.defense.sync_structures()
	return sid


func _defense_structures() -> void:
	var gs := _fresh()
	var defs := 0
	for mid in gs.civ.cdb.defenses():
		if gs.outpost.has_module(String(mid)) and gs.outpost.is_defense_module(String(mid)):
			defs += 1
	t.check(defs == 10, "10 defense buildings are Build Mode outpost modules", str(defs))
	t.check(not gs.outpost.module_cost("defense_turret").is_empty(), "defense modules carry their build cost")
	var ug_v: Dictionary = gs.outpost.validate_placement("defense_wall", Vector3(-30, -40, 0), 0.0, "", "underground_l1")
	t.check(not bool(ug_v.ok), "defense modules are surface-only")
	var wall := _place(gs, "defense_wall", Vector3(10, 0, 10))
	t.check(int(gs.defense.hp[wall]) == 60 and gs.defense.count_built("defense_wall") == 1, "a new wall starts at full HP")
	t.check(gs.quests._predicate({"type": "build", "target": "defense_wall", "count": 1}) == 1, "quest build objective counts defense buildings")
	var dealt: int = gs.defense.damage_structure(wall, 10)
	t.check(dealt == 10 and int(gs.defense.hp[wall]) == 50, "unshielded damage lands in full")
	var pylon := _place(gs, "defense_shield_pylon", Vector3(11, 0, 10))
	var dealt2: int = gs.defense.damage_structure(wall, 10)
	t.check(dealt2 == 10, "an unpowered Shield Pylon does not absorb")
	var pu := _place(gs, "power_unit", Vector3(12, 0, 12))
	gs.outpost.structures[pu].power_ms = 60000
	var dealt3: int = gs.defense.damage_structure(wall, 10)
	t.check(dealt3 == 5, "a powered Shield Pylon absorbs half", str(dealt3))
	t.check(gs.defense.is_powered(pylon), "the pylon is powered by the Power Unit in range")
	gs.bag.add("repair_kit", 1)
	var rep: Dictionary = gs.defense.repair_with_kit(wall, gs.bag)
	t.check(bool(rep.ok) and int(gs.defense.hp[wall]) == 60 and gs.bag.count("repair_kit") == 0, "a Repair Kit restores up to max HP")
	gs.defense.damage_structure(wall, 999)
	t.check(gs.defense.is_broken(wall), "a structure at 0 HP is broken (not removed)")
	gs.outpost.structures.erase(wall)
	gs.defense.sync_structures()
	t.check(not gs.defense.hp.has(wall), "dismantled structures drop their defense record")


func _turrets() -> void:
	var gs := _fresh()
	var tur := _place(gs, "defense_turret", Vector3(10, 0, 10))
	t.check(gs.defense.ammo_of(tur) == 10, "a new turret has one ammo pack loaded")
	t.check(gs.defense.turret_block(tur) == "no power" and not gs.defense.fire(tur), "turret: no power, no shot")
	var pu := _place(gs, "power_unit", Vector3(12, 0, 10))
	gs.outpost.structures[pu].power_ms = 60000
	t.check(gs.defense.turret_block(tur) == "" and gs.defense.fire(tur) and gs.defense.ammo_of(tur) == 9, "turret: powered, fires, spends ammo")
	for i in 9:
		gs.defense.fire(tur)
	t.check(gs.defense.turret_block(tur) == "no ammo", "turret: empty magazine blocks")
	gs.bag.add("turret_ammo", 10)
	var ld: Dictionary = gs.defense.load_ammo(tur, gs.bag)
	t.check(bool(ld.ok) and int(ld.packs) == 4 and gs.defense.ammo_of(tur) == 40 and gs.bag.count("turret_ammo") == 6, "turret: loads whole packs up to 40 shots")
	t.check(not bool(gs.defense.load_ammo(tur, gs.bag).ok), "turret: a full magazine takes no more")
	var dep := _place(gs, "defense_ammo_depot", Vector3(14, 0, 10))
	gs.defense.load_ammo(dep, gs.bag)
	t.check(gs.defense.ammo_of(dep) == 6, "depot stores ammo packs")
	for i in 40:
		gs.defense.fire(tur)
	t.check(gs.defense.ammo_of(tur) == 10 and gs.defense.ammo_of(dep) == 5, "depot in range refills an empty turret by a pack", "%d/%d" % [gs.defense.ammo_of(tur), gs.defense.ammo_of(dep)])
	t.check(gs.defense.turret_targets(tur, "ashen") and gs.defense.turret_targets(tur, "") and not gs.defense.turret_targets(tur, "verdari"), "filter 'hostile': raiders and machines, never friendly factions")
	t.check(gs.defense.cycle_filter(tur) == "all" and gs.defense.turret_targets(tur, "verdari"), "filter 'all' shoots anything")


func _raid_lifecycle() -> void:
	var gs := _fresh()
	var dfs: DefenseState = gs.defense
	t.check(not dfs.start_raid(), "no base, no raid")
	var tur := _place(gs, "defense_turret", Vector3(10, 0, 10))
	_place(gs, "defense_sensor", Vector3(9, 0, 10))
	var pu := _place(gs, "power_unit", Vector3(10, 0, 12))
	gs.outpost.structures[pu].power_ms = 170000
	t.check(dfs.start_raid() and dfs.phase() == "WARNING", "raid: starts with a warning")
	t.check(int(dfs.raid.ms) == 45000, "Sensor Mast adds 15 s of warning", str(dfs.raid.ms))
	t.check(dfs.raiders_alive() == 2, "first raid sends wave 1 (2 scouts)")
	dfs.tick_ms(45000, gs)
	t.check(dfs.phase() == "APPROACH", "warning -> approach")
	var pw0: int = int(gs.outpost.structures[pu].power_ms)
	dfs.tick_ms(20000, gs)
	t.check(dfs.phase() == "ASSAULT", "approach -> assault")
	t.check(int(gs.outpost.structures[pu].power_ms) < pw0, "powered defenses draw power during a raid")
	for i in (dfs.raid.raiders as Array).size():
		dfs.set_raider_hp(i, 0)
	dfs.tick_ms(100, gs)
	t.check(dfs.phase() == "RETREAT" and String(dfs.raid.result) == "won", "every raider down -> won, retreat")
	dfs.tick_ms(8000, gs)
	t.check(dfs.phase() == "RECOVERY", "retreat -> recovery")
	t.check(not dfs.start_raid(), "no new raid during recovery")
	dfs.damage_structure(tur, 20)
	var hp0: int = int(dfs.hp[tur])
	_place(gs, "defense_repair_station", Vector3(11, 0, 11))
	dfs.tick_ms(5000, gs)
	t.check(int(dfs.hp[tur]) == mini(40, hp0 + 10), "a powered Repair Station heals 2 HP/s in range", "%d -> %d" % [hp0, int(dfs.hp[tur])])
	dfs.tick_ms(60000, gs)
	t.check(dfs.phase() == "COMPLETED", "recovery -> completed")
	dfs.tick_ms(1, gs)
	t.check(dfs.phase() == "IDLE" and dfs.cooldown_ms == 480000, "completed -> idle with an 8 min cooldown")
	t.check(dfs.history.size() == 1 and String(dfs.history[0].result) == "won", "raid history records the win")
	# Second raid escalates and can be lost.
	dfs.cooldown_ms = 0
	dfs.start_raid()
	t.check(int(dfs.raid.wave) == 1 and dfs.raiders_alive() == 3, "second raid is wave 2 (3 raiders)")
	dfs.tick_ms(45000, gs)
	dfs.tick_ms(20000, gs)
	dfs.tick_ms(90000, gs)
	t.check(String(dfs.raid.result) == "lost" and dfs.phase() == "RETREAT", "assault timer runs out -> lost")


func _raid_due_and_quest() -> void:
	var gs := _fresh()
	var dfs: DefenseState = gs.defense
	_place(gs, "field_storage", Vector3(10, 0, 10))
	t.check(not dfs.raid_due(gs), "no raid before the Ashen Threat or the Archive")
	gs.quests.records["main_11_ashen_threat"] = {"status": QuestState.ACCEPTED, "progress": [0, 0], "done": 0, "cooldown_ms": 0}
	t.check(not dfs.raid_due(gs), "Ashen Threat active but no turret yet -> no raid")
	_place(gs, "defense_turret", Vector3(11, 0, 10))
	t.check(dfs.raid_due(gs), "Ashen Threat + a turret -> raid due")
	dfs.tick_ms(10, gs)
	t.check(dfs.phase() == "WARNING", "the scheduler starts the warning")
	for i in (dfs.raid.raiders as Array).size():
		dfs.set_raider_hp(i, 0)
	dfs.tick_ms(30000, gs)
	dfs.tick_ms(10, gs)
	var st: String = gs.quests.status("main_11_ashen_threat")
	t.check(int(gs.quests.records["main_11_ashen_threat"].progress[1]) == 1, "a won raid advances the defend objective", st)
	# A lost raid fails defend objectives.
	var gs2 := _fresh()
	_place(gs2, "defense_turret", Vector3(11, 0, 10))
	gs2.quests.records["main_11_ashen_threat"] = {"status": QuestState.ACCEPTED, "progress": [0, 0], "done": 0, "cooldown_ms": 0}
	gs2.defense.start_raid()
	gs2.defense.tick_ms(30000, gs2)
	gs2.defense.tick_ms(20000, gs2)
	gs2.defense.tick_ms(90000, gs2)
	t.check(gs2.quests.status("main_11_ashen_threat") == QuestState.FAILED, "a lost raid fails the defend quest")


func _patrols() -> void:
	var gp := _fresh()
	t.check(not DefenseState.patrols_active(gp), "no Ashen patrols for a fresh explorer")
	gp.civ.discover("ashen_outpost")
	t.check(DefenseState.patrols_active(gp), "patrols roam once the Ashen outpost is found")
	var dfs := DefenseState.new(OutpostState.new(ContentDB.load_default()))
	t.check(dfs.patrol_alive("burnt_road", 0) and dfs.patrol_alive("burnt_road", 1), "patrols start alive")
	dfs.defeat_patrol_member("burnt_road", 0)
	t.check(int(dfs.patrols.burnt_road.respawn_ms) == 0, "respawn waits until the whole squad is down")
	dfs.defeat_patrol_member("burnt_road", 1)
	t.check(int(dfs.patrols.burnt_road.respawn_ms) == 300000, "a wiped squad respawns after 5 min of game time")
	dfs.tick_ms(299999)
	t.check(not dfs.patrol_alive("burnt_road", 0), "still gone just before the timer")
	dfs.tick_ms(1)
	t.check(dfs.patrol_alive("burnt_road", 0) and dfs.patrol_alive("burnt_road", 1), "squad back on the road")


func _defense_save() -> void:
	var gs := _fresh()
	var tur := _place(gs, "defense_turret", Vector3(10, 0, 10))
	_place(gs, "defense_ammo_depot", Vector3(12, 0, 10))
	gs.defense.damage_structure(tur, 7)
	gs.defense.cycle_filter(tur)
	gs.defense.start_raid()
	gs.defense.tick_ms(30000, gs)
	gs.defense.set_raider_hp(0, 3)
	gs.defense.defeat_patrol_member("slag_ridge", 1)
	var d: Dictionary = gs.defense.to_dict()
	var gs2 := _fresh()
	gs2.outpost.load_dict(gs.outpost.to_dict())
	gs2.defense.outpost = gs2.outpost
	t.check(gs2.defense.restore(JSON.parse_string(JSON.stringify(d))), "defense_4o round-trips through JSON (mid-raid)")
	t.check(gs2.defense.to_dict() == d, "defense_4o restores HP, ammo, filters, raid, patrols")
	t.check(gs2.defense.phase() == "APPROACH" and int(gs2.defense.raid.raiders[0].hp) == 3, "a reload mid-raid keeps the phase and raider HP")
	var bad: Array = []
	var x: Dictionary = d.duplicate(true)
	x.hp["s999"] = 10
	bad.append(x)
	x = d.duplicate(true)
	x.hp[tur] = 999
	bad.append(x)
	x = d.duplicate(true)
	x.raid.phase = "PARTY"
	bad.append(x)
	x = d.duplicate(true)
	x.raid.raiders[0].hp = 99
	bad.append(x)
	x = d.duplicate(true)
	x.filters[tur] = "friends"
	bad.append(x)
	x = d.duplicate(true)
	x.cooldown_ms = 0.5
	bad.append(x)
	x = d.duplicate(true)
	(x.patrols as Dictionary).erase("burnt_road")
	bad.append(x)
	x = d.duplicate(true)
	x["more"] = true
	bad.append(x)
	var rejected := 0
	for b in bad:
		var probe := _fresh()
		probe.outpost.load_dict(gs.outpost.to_dict())
		probe.defense.outpost = probe.outpost
		if not probe.defense.restore(b):
			rejected += 1
	t.check(rejected == bad.size(), "defense_4o strict: %d/%d bad records rejected" % [rejected, bad.size()])
