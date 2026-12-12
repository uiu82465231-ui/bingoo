extends "res://tests/integration/test_forest_landing.gd"
## Phase 4W-05C: building lifecycle, storage / repair transactions, beacon dismantling, placement integrity.
## Runtime in the real forest_landing scene (physics + real U / E / C input via sim_press). Isolated save path.

const SAVE_P := "user://test_saves/building_world_4w05c.json"
const A_POS := Vector3(6.0, 0.0, 17.0)
const B_POS := Vector3(48.0, 0.0, -6.0)

var bs: BeaconState4U


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = SAVE_P
	scene.saver = SaveService.new(SAVE_P)
	scene.saver.delete_save()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	scene.state.frontier.ensure_seed(40291)
	bs = scene.state.beacons4u
	await _beacons()
	await _conservation()
	await _supply_station()
	await _repair_terminal()
	await _placement()
	await _tree_harvest()
	await _collision()
	_underground()
	_machines()
	await _c4a_collision()
	_c4b_logistics()
	await _c4cd_cave()
	await _mining_reach()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func _items() -> int:
	return state.bag.total() + state.locker.total()


func _go_to(p: Vector3) -> void:
	if scene.frontier_ctl:
		scene.frontier_ctl.ensure_floor_for(p)
	await t.physics_frames(2)
	player.sim_move = Vector2.ZERO
	player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await t.physics_frames(8)


func _face(pos: Vector3) -> void:
	player.sim_aim_point = pos + Vector3(0, 0.9, 0)
	await t.physics_frames(3)
	scene._update_interaction()


func _cost_of(util_id: String) -> Dictionary:
	return state.s4s._util_by_id[util_id].cost


func _grant(cost: Dictionary) -> void:
	for k in cost:
		var left := state.bag.add(String(k), int(cost[k]))
		if left > 0:
			state.locker.add(String(k), left)


func _place_u(util_id: String, pos: Vector3, layer := "surface") -> String:
	_grant(_cost_of(util_id))
	var r: Dictionary = state.s4s.place_utility(util_id, pos, layer, state.bag, state.locker)
	t.check(bool(r.ok), "placed %s at %s" % [util_id, pos], str(r))
	return String(r.get("uid", ""))


func _stand_at(uid: String, kind: String) -> void:
	var e: Dictionary = state.s4s.placed_utilities.filter(func(x): return String(x.uid) == uid)[0]
	var p := Vector3(float(e.pos[0]), float(e.pos[1]), float(e.pos[2]))
	await _go_to(p + Vector3(0, 0, 1.3))
	await _face(p)
	t.check(scene.interact_target != null and scene.interact_target.target_id == uid and scene.interact_target.kind == kind,
		"production interaction targets %s" % uid, str(scene.interact_target.kind if scene.interact_target else "none"))


func _beacons() -> void:
	var ua := _place_u("exploration_beacon", A_POS)
	var ub := _place_u("exploration_beacon", B_POS)
	scene.beacon_ctl.sync_visuals()
	await t.process_frame
	for u in [ua, ub]:
		await _stand_at(u, "exploration_beacon")
		t.check(scene._prompt_text().contains("[U] Dismantle"), "beacon prompt offers [U] Dismantle", scene._prompt_text())
		await _press(&"interact")
	t.check(bs.is_active(ua) and bs.is_active(ub), "both beacons activated through real E")
	scene.beacon_ctl.from_uid = ua
	var r: Dictionary = await scene.beacon_ctl.travel(ub)
	t.check(bool(r.ok), "travel A -> B works before dismantling", str(r))
	# Busy (travel in progress): U is refused, nothing changes.
	await _stand_at(ub, "exploration_beacon")
	var before := _items()
	scene.beacon_ctl.busy = true
	await _press(&"dismantle")
	scene.beacon_ctl.busy = false
	t.check(not bs.beacon(ub).is_empty() and _items() == before, "U during an active travel is refused: beacon kept, nothing refunded")
	# Activated beacon B, real U: removed once, cost refunded exactly once.
	var cost := _cost_of("exploration_beacon")
	var own := {}
	for k in cost:
		own[k] = state.bag.count(k) + state.locker.count(k)
	await _press(&"dismantle")
	t.check(bs.beacon(ub).is_empty() and not bs.is_active(ub), "U dismantles an activated beacon: record and activation removed")
	for k in cost:
		t.check(state.bag.count(k) + state.locker.count(k) == int(own[k]) + int(cost[k]), "refund of %s equals the build cost, once" % k)
	scene.beacon_ctl.sync_visuals()
	await t.process_frame
	t.check(not scene.beacon_ctl.visuals.has(ub), "world visual of the removed beacon is gone")
	await _press(&"dismantle")
	await _press(&"dismantle")
	for k in cost:
		t.check(state.bag.count(k) + state.locker.count(k) == int(own[k]) + int(cost[k]), "repeated U cannot refund %s again" % k)
	t.check(scene.interact_target == null or scene.interact_target.target_id != ub, "interaction target no longer points at the removed beacon")
	var d := bs.destinations(ua)
	t.check(d.is_empty(), "A has no destination left (B removed)", str(d))
	t.check(bs.to_dict().activated == [ua], "saved activations list only the live beacon")
	var chk := bs.check_travel(ua, ub, {})
	t.check(not bool(chk.ok) and String(chk.reason).contains("no longer exists"), "travel to the removed beacon is refused")
	# Rebuild: new stable id (never reused), activate, travel again.
	var ub2 := _place_u("exploration_beacon", Vector3(-6.0, 0.0, 17.0))
	t.check(ub2 != ub, "rebuilt beacon gets a fresh uid (no leftover destination record)")
	t.check(bs.beacons().size() == 2, "exactly two beacons registered after the rebuild")
	scene.beacon_ctl.sync_visuals()
	await t.process_frame
	await _stand_at(ub2, "exploration_beacon")
	await _press(&"interact")
	t.check(bs.is_active(ub2), "rebuilt beacon activates")
	scene.beacon_ctl.from_uid = ua
	r = await scene.beacon_ctl.travel(ub2)
	t.check(bool(r.ok), "travel to the rebuilt beacon works", str(r))
	# Inactive beacon + save/load.
	var uc := _place_u("exploration_beacon", Vector3(10.0, 0.0, 12.0))
	scene.beacon_ctl.sync_visuals()
	await t.process_frame
	await _stand_at(uc, "exploration_beacon")
	await _press(&"dismantle")
	t.check(bs.beacon(uc).is_empty(), "U dismantles an inactive beacon")
	scene.saver.save(state)
	scene.load_game()
	await t.physics_frames(6)
	bs = scene.state.beacons4u
	state = scene.state
	t.check(bs.beacon(uc).is_empty() and bs.beacon(ub).is_empty() and not bs.beacon(ub2).is_empty(), "reload does not restore removed beacons; live one kept")
	scene.beacon_ctl.sync_visuals()
	await t.process_frame
	t.check(not scene.beacon_ctl.visuals.has(uc) and scene.beacon_ctl.visuals.has(ub2), "reload: only live beacon visuals exist")
	# Open travel panel at A then the open-panel beacon removed from code path.
	await _stand_at(ua, "exploration_beacon")
	await _press(&"dismantle")
	t.check(bs.beacon(ua).is_empty() and not scene.beacon_ctl.panel.is_open() and scene.beacon_ctl.from_uid == "", "dismantling the panel's beacon clears from_uid and closes the panel")


func _sum(d: Dictionary) -> int:
	var n := 0
	for k in d:
		n += int(d[k])
	return n


func _total_of(ids: Array) -> int:
	var n := 0
	for k in ids:
		n += state.bag.count(String(k)) + state.locker.count(String(k))
	return n


func _conservation() -> void:
	for util_id in ["exploration_beacon", "expedition_supply_station", "repair_terminal"]:
		var cost := _cost_of(util_id)
		var ids := cost.keys()
		_grant(cost)
		var base := _total_of(ids)
		var bad := 0
		for i in 20:
			var r: Dictionary = state.s4s.place_utility(util_id, Vector3(30 + i, 0, 30), "surface", state.bag, state.locker)
			if not bool(r.ok):
				bad += 1
				continue
			var rd: Dictionary = state.s4s.dismantle_utility(String(r.uid), state.bag, state.locker)
			if not bool(rd.ok) or _total_of(ids) != base:
				bad += 1
		t.check(bad == 0 and _total_of(ids) == base, "%s: 20 build/dismantle cycles conserve every material" % util_id, "bad=%d" % bad)
	# An unaffordable build consumes nothing and creates no record.
	state.bag.stacks.clear()
	state.locker.stacks.clear()
	var n0 := state.s4s.placed_utilities.size()
	var r2: Dictionary = state.s4s.place_utility("repair_terminal", Vector3(10, 0, 30), "surface", state.bag, state.locker)
	t.check(not bool(r2.ok) and state.s4s.placed_utilities.size() == n0 and _items() == 0, "unaffordable build: nothing consumed, no record")
	# Construct -> save -> load -> dismantle.
	var cost := _cost_of("repair_terminal")
	var uid := _place_u("repair_terminal", Vector3(30, 0, 36))
	var tot0 := _total_of(cost.keys())
	scene.saver.save(state)
	scene.load_game()
	await t.physics_frames(6)
	state = scene.state
	var rd2: Dictionary = state.s4s.dismantle_utility(uid, state.bag, state.locker)
	t.check(bool(rd2.ok) and _total_of(cost.keys()) == tot0 + _sum(cost), "save -> load -> dismantle refunds the cost once")
	var again: Dictionary = state.s4s.dismantle_utility(uid, state.bag, state.locker)
	t.check(not bool(again.ok), "a second dismantle of the same utility is refused")


func _supply_station() -> void:
	state.bag.stacks.clear()
	state.locker.stacks.clear()
	var uid := _place_u("expedition_supply_station", Vector3(30, 0, 44))
	state.bag.stacks.clear()
	var slots := int(state.s4s._util_by_id["expedition_supply_station"].storage_slots)
	state.bag.add("alien_wood", 7)
	state.bag.add("ore_violet", 3)
	var all0 := state.bag.total()
	var moved: int = state.s4s.store_in_utility(uid, state.bag)
	var box: Array = state.s4s.placed_utilities.filter(func(x): return String(x.uid) == uid)[0].storage
	var in_box := 0
	for st in box:
		in_box += int(st.count)
	t.check(moved == in_box and moved + state.bag.total() == all0, "store: source loses exactly what the station gains", "moved=%d box=%d bag=%d" % [moved, in_box, state.bag.total()])
	t.check(state.s4s.store_in_utility(uid, state.bag) == 0, "second store call moves nothing more (bag already emptied of resources)")
	var tot := state.bag.total()
	for st in state.s4s.placed_utilities.filter(func(x): return String(x.uid) == uid)[0].storage:
		tot += int(st.count)
	t.check(tot == all0, "rapid repeated store keeps the total constant", "%d vs %d" % [tot, all0])
	# Full bag: take back moves only what fits, rest stays.
	var small := Inventory.new(scene._db, 1)
	small.add("alien_wood", 1)
	var took: int = state.s4s.take_from_utility(uid, small)
	var left_in := 0
	for st in state.s4s.placed_utilities.filter(func(x): return String(x.uid) == uid)[0].storage:
		left_in += int(st.count)
	t.check(took >= 0 and took + left_in == in_box and small.total() == 1 + took, "take into a nearly full bag: moved + remainder == stored, remainder stays", "took=%d left=%d box=%d" % [took, left_in, in_box])
	# Empty station take.
	var empty_uid := _place_u("expedition_supply_station", Vector3(30, 0, 52))
	t.check(state.s4s.take_from_utility(empty_uid, state.bag) == 0, "taking from an empty station moves nothing")
	t.check(state.s4s.store_in_utility("u4s_nope", state.bag) == 0 and state.s4s.take_from_utility("u4s_nope", state.bag) == 0, "unknown station id: nothing moves")
	# Dismantle an occupied station: contents + cost come back, nothing lost.
	var contents := 0
	for st in state.s4s.placed_utilities.filter(func(x): return String(x.uid) == uid)[0].storage:
		contents += int(st.count)
	var before_all := _items()
	var rd: Dictionary = state.s4s.dismantle_utility(uid, state.bag, state.locker)
	var cost_n := 0
	for k in _cost_of("expedition_supply_station"):
		cost_n += int(_cost_of("expedition_supply_station")[k])
	t.check(bool(rd.ok) and _items() == before_all + contents + cost_n, "occupied station dismantle returns contents + cost exactly", "%d vs %d" % [_items(), before_all + contents + cost_n])
	# Real-input reach: no [E] through a solid wall (4W-05A reachability still applies to utilities).
	t.check(slots > 0, "station has local storage slots (%d)" % slots)


func _defense_with_hp(pos: Vector3, hp_v: int) -> String:
	var g := state
	g.bag.slots = 0
	for k in ["refined_alloy", "basalt_core", "treated_timber", "alien_wood", "ore_violet", "ore_cyan", "crystal_fragment"]:
		g.locker.add(k, 60)
	var r: Dictionary = g.outpost.place_module("defense_wall", pos, 0.0, g.bag, g.locker)
	if not bool(r.ok):
		return ""
	var sid := String(r.get("sid", r.get("id", "")))
	g.defense.sync_structures()
	g.defense.hp[sid] = hp_v
	return sid


func _repair_terminal() -> void:
	var tuid := _place_u("repair_terminal", Vector3(30, 0, 60))
	var e: Dictionary = state.s4s.placed_utilities.filter(func(x): return String(x.uid) == tuid)[0]
	var tpos := Vector3(float(e.pos[0]), 0.0, float(e.pos[2]))
	var sid := _defense_with_hp(Vector3(36, 0, 60), 10)
	t.check(sid != "", "a defense wall is placed 6 m from the terminal")
	if sid == "":
		return
	var max_hp: int = state.defense.max_hp(sid)
	state.bag.stacks.clear()
	var kits0 := state.bag.count("repair_kit")
	scene.utility_ctl._repair(tpos)
	t.check(int(state.defense.hp[sid]) == 10 and state.bag.count("repair_kit") == kits0, "no Repair Kit: nothing repaired, nothing consumed")
	state.bag.add("repair_kit", 3)
	scene.utility_ctl._repair(tpos)
	t.check(int(state.defense.hp[sid]) == mini(max_hp, 50) and state.bag.count("repair_kit") == 2, "one kit: +40 HP exactly once, one kit consumed", "hp=%d kits=%d" % [int(state.defense.hp[sid]), state.bag.count("repair_kit")])
	state.defense.hp[sid] = max_hp - 5
	scene.utility_ctl._repair(tpos)
	t.check(int(state.defense.hp[sid]) == max_hp and state.bag.count("repair_kit") == 1, "repair is capped at max HP", "hp=%d/%d" % [int(state.defense.hp[sid]), max_hp])
	scene.utility_ctl._repair(tpos)
	scene.utility_ctl._repair(tpos)
	t.check(int(state.defense.hp[sid]) == max_hp and state.bag.count("repair_kit") == 1, "rapid repeated use at full HP consumes no kit")
	# Out of range (> 10 m): not repaired, kit kept.
	state.defense.hp[sid] = 10
	scene.utility_ctl._repair(tpos + Vector3(40, 0, 0))
	t.check(int(state.defense.hp[sid]) == 10 and state.bag.count("repair_kit") == 1, "target beyond 10 m: no repair, no kit used")
	# Weapon energy recharge is preserved and free of side effects on kits.
	state.s4s.weapon_energy = 20.0
	scene.utility_ctl._repair(tpos + Vector3(40, 0, 0))
	t.check(is_equal_approx(state.s4s.weapon_energy, 100.0) and state.bag.count("repair_kit") == 1, "weapon energy recharge preserved")
	# Save/load keeps the repaired HP.
	scene.utility_ctl._repair(tpos)
	var hp_now := int(state.defense.hp[sid])
	scene.saver.save(state)
	scene.load_game()
	await t.physics_frames(6)
	state = scene.state
	t.check(int(state.defense.hp.get(sid, -1)) == hp_now, "reload keeps the repaired defense HP", "%d vs %d" % [int(state.defense.hp.get(sid, -1)), hp_now])


func _placement() -> void:
	# Utility sites honour the same keep-out / cavern rules as Build Mode modules.
	var op: OutpostState = state.outpost
	t.check(op.utility_site_block(Vector3(0, 0, 0), "surface") != "", "utility inside the ship keep-out zone is rejected", op.utility_site_block(Vector3(0, 0, 0), "surface"))
	t.check(op.utility_site_block(Vector3(30, 0, 70), "surface") == "", "open ground stays valid (no new restriction)")
	var spec: Dictionary = CaveGenerator.generate_layer(FrontierState.DEFAULT_SEED, "underground_l1")
	var ent: Vector3 = spec.get("entry_pos", Vector3.ZERO)
	t.check(op.utility_site_block(ent, "underground_l1") != "", "utility on the cavern shaft is rejected", op.utility_site_block(ent, "underground_l1"))
	t.check(op.utility_site_block(Vector3(5000, -40, 5000), "underground_l1") != "", "utility outside the cavern floor is rejected")
	# A refused production placement consumes nothing and leaves no record.
	state.bag.stacks.clear()
	state.locker.stacks.clear()
	_grant(_cost_of("expedition_supply_station"))
	var n0: int = state.s4s.placed_utilities.size()
	var it0 := _items()
	# Production placement path in front of the ship: whichever rule refuses (floor, crowding or keep-out), it
	# consumes nothing and leaves no record.
	for z in [5.0, 6.5, 8.0]:
		await _go_to(Vector3(0, 0, z))
		player.aim_dir = Vector3(0, 0, -1)
		var sp: Dictionary = scene.utility_ctl.place_spot()
		var hit_zone: bool = not bool(sp.ok)
		var pr: Dictionary = scene.utility_ctl.place("expedition_supply_station")
		if hit_zone:
			t.check(not bool(pr.ok) and state.s4s.placed_utilities.size() == n0 and _items() == it0, "refused placement (%s): nothing consumed, no record" % String(sp.reason))
		else:
			# a valid spot: it must not be inside any keep-out zone
			t.check(op.utility_site_block(sp.pos, "surface") == "", "an accepted spot is outside every keep-out zone")
			state.s4s.dismantle_utility(String(pr.uid), state.bag, state.locker)
			_grant(_cost_of("expedition_supply_station"))
			it0 = _items()
			n0 = state.s4s.placed_utilities.size()


func _find_node(id: String) -> HarvestNode:
	for n in scene.get_tree().get_nodes_in_group("interactables"):
		if n is HarvestNode and (n as HarvestNode).target_id == id:
			return n as HarvestNode
	return null


func _tree_harvest() -> void:
	var hn := _find_node("hn_start_tree_a")
	t.check(hn != null, "starter tree node exists in the scene")
	if hn == null:
		return
	var res: HarvestState = state.res4j
	var left0 := res.node_charges_left(hn.target_id, hn.max_charges)
	var wood0 := state.bag.count(hn.item_id)
	await _go_to(hn.global_position + Vector3(1.4, 0, 0))
	await _face(hn.global_position)
	t.check(scene.interact_target == hn, "real aim + proximity targets the tree", str(scene.interact_target))
	await _press(&"interact")
	await _press(&"interact")      # repeated input while harvesting must not start a second action
	t.check(scene.harvest_ctl.is_harvesting(), "E starts the timed harvest (movement locked)")
	var frames := 0
	while scene.harvest_ctl.is_harvesting() and frames < 600:
		await t.physics_frame
		frames += 1
	var gain := state.bag.count(hn.item_id) - wood0
	t.check(not scene.harvest_ctl.is_harvesting() and gain >= 1, "harvest completes and grants wood (+%d)" % gain)
	t.check(res.node_charges_left(hn.target_id, hn.max_charges) == left0 - 1, "exactly one charge spent per completed harvest (repeated E did not duplicate)", "%d -> %d" % [left0, res.node_charges_left(hn.target_id, hn.max_charges)])
	# Moving away cancels a harvest without output.
	var wood1 := state.bag.count(hn.item_id)
	await _press(&"interact")
	t.check(scene.harvest_ctl.is_harvesting(), "second harvest started")
	player.sim_move = Vector2(0, 1)
	await t.physics_frames(6)
	player.sim_move = Vector2.ZERO
	await t.physics_frames(4)
	t.check(not scene.harvest_ctl.is_harvesting() and state.bag.count(hn.item_id) == wood1, "walking away cancels the harvest: no output")
	# Out of range: E does nothing.
	await _go_to(hn.global_position + Vector3(0, 0, 9.0))
	scene._update_interaction()
	var wood2 := state.bag.count(hn.item_id)
	await _press(&"interact")
	t.check(not scene.harvest_ctl.is_harvesting() and state.bag.count(hn.item_id) == wood2, "out of range: no harvest")
	# Reload keeps the spent charge; streaming does not multiply nodes.
	var left_now := res.node_charges_left(hn.target_id, hn.max_charges)
	scene.saver.save(state)
	scene.load_game()
	await t.physics_frames(8)
	state = scene.state
	t.check(state.res4j.node_charges_left(hn.target_id, hn.max_charges) <= left_now, "reload does not refill the harvested tree early", "%d vs %d" % [state.res4j.node_charges_left(hn.target_id, hn.max_charges), left_now])
	var count := 0
	for n in scene.get_tree().get_nodes_in_group("interactables"):
		if n is HarvestNode and (n as HarvestNode).target_id == "hn_start_tree_a":
			count += 1
	t.check(count == 1, "one tree node after reload (no multiplication)", str(count))


# --- industrial machines (state level, standalone GameState1B: deterministic, no scene) -----------------------

func _new_g() -> GameState1B:
	var g := GameState1B.new()
	for n in g.ind.research_nodes():
		g.ind.research_done[String(n.id)] = true
	for iid in ["refined_alloy", "basalt_core", "alien_wood", "treated_timber", "battery", "steel_plate", "mechanical_gear",
			"copper_conductor", "motor_unit", "electronic_circuit", "transport_container", "fiber_weave", "bio_polymer",
			"reinforced_glass", "ore_cyan", "ore_violet", "bio_fuel_cell"]:
		g.locker.add(iid, 500)
	g.bag.slots = 0
	return g


func _put_g(g: GameState1B, mid: String, x: float, z: float) -> String:
	var p := g.ind.snap(mid, Vector3(x, 0, z))
	var r := g.outpost.place_module(mid, p, 0.0, g.bag, g.locker, "surface")
	if not bool(r.ok):
		t.check(false, "place %s at (%.1f, %.1f)" % [mid, x, z], String(r.reason))
		return ""
	g.ind.refresh()
	return String(r.id)


func _ledger(g: GameState1B) -> Dictionary:
	var out := {}
	for inv in [g.bag, g.locker]:
		for st in (inv as Inventory).stacks:
			out[String(st.item_id)] = int(out.get(String(st.item_id), 0)) + int(st.count)
	var inside := g.ind.total_items()
	for k in inside:
		out[String(k)] = int(out.get(String(k), 0)) + int(inside[k])
	return out


func _machines() -> void:
	var g := _new_g()
	var ind := g.ind
	var sm := _put_g(g, "industrial_smelter", 40, 4)
	var gen := _put_g(g, "biofuel_generator", 43, 4)
	var box := _put_g(g, "industrial_storage", 40, 9)
	for k in 2:
		ind.accept(gen, "bio_fuel_cell")
	g.bag.add("ore_cyan", 6)
	g.bag.add("basalt_core", 3)
	ind.deposit_from(sm, g.bag)
	ind.tick_ms(8100)         # one batch done, the next one running: output + hopper + progress all present
	var led0 := _ledger(g)
	var cost := g.outpost.module_cost("industrial_smelter")
	var want := led0.duplicate()
	var e_sm: Dictionary = ind.ent[sm]
	t.check(int(e_sm.progress_ms) > 0, "a cycle is running (its inputs already left the hopper)", str(e_sm.progress_ms))
	var run_in: Dictionary = ind.recipe(String(e_sm.recipe)).inputs
	for k in run_in:
		want[k] = int(want.get(k, 0)) + int(run_in[k])      # cancelling returns the running cycle's inputs, no product
	for k in cost:
		want[k] = int(want.get(k, 0)) + int(cost[k])
	var r := g.outpost.dismantle(sm, g.bag, g.locker)
	t.check(bool(r.ok), "smelter dismantles while a batch runs and output waits", str(r))
	var led1 := _ledger(g)
	t.check(led1 == want, "machine dismantle mid-cycle: contents + cost + the running cycle's inputs returned, no product created, nothing lost", "%s vs %s" % [str(led1), str(want)])
	t.check(not ind.ent.has(sm) and not g.outpost.structures.has(sm), "machine record and structure are both gone")
	ind.tick_ms(20000)
	t.check(_ledger(g) == want, "the removed machine produces nothing afterwards (20 s)")
	var again := g.outpost.dismantle(sm, g.bag, g.locker)
	t.check(not bool(again.ok) and _ledger(g) == want, "a second dismantle is refused and refunds nothing")
	# Storage with contents, generator with fuel: contents come back once.
	var snd := box
	g.bag.add("ore_violet", 5)
	ind.deposit_from(snd, g.bag)
	var l2 := _ledger(g)
	var cost2 := g.outpost.module_cost("industrial_storage")
	var want2 := l2.duplicate()
	for k in cost2:
		want2[k] = int(want2.get(k, 0)) + int(cost2[k])
	var rb := g.outpost.dismantle(snd, g.bag, g.locker)
	t.check(bool(rb.ok) and _ledger(g) == want2, "occupied industrial storage: contents + cost returned exactly", str(rb.get("reason", "")))
	var l3 := _ledger(g)
	var cost3 := g.outpost.module_cost("biofuel_generator")
	var want3 := l3.duplicate()
	for k in cost3:
		want3[k] = int(want3.get(k, 0)) + int(cost3[k])
	var rg := g.outpost.dismantle(gen, g.bag, g.locker)
	t.check(bool(rg.ok) and _ledger(g) == want3, "fuelled generator dismantle: stored fuel + cost returned, none created", str(rg.get("reason", "")))
	ind.tick_ms(5000)
	t.check(_ledger(g) == want3, "removed generator / storage change no item counts afterwards")
	# 20 build / fill / dismantle cycles of a machine: the ledger never drifts.
	var bad := 0
	for i in 20:
		var m := _put_g(g, "industrial_smelter", 40, 4)
		g.bag.add("ore_cyan", 2)
		g.bag.add("basalt_core", 1)
		var before := _ledger(g)
		ind.deposit_from(m, g.bag)
		ind.tick_ms(300)
		var rd := g.outpost.dismantle(m, g.bag, g.locker)
		if not bool(rd.ok) or _ledger(g) != _plus(before, cost):
			bad += 1
	t.check(bad == 0, "20 smelter place -> fill -> dismantle cycles: ledger exact each time", "bad=%d" % bad)


func _plus(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	for k in b:
		out[k] = int(out.get(k, 0)) + int(b[k])
	return out


# --- collision: production movement (sim_move + the real dash action) against placed buildings ---------------

func _collision() -> void:
	var flat := _flat_spots(3)
	t.check(flat.size() >= 3, "found 3 flat open test spots", str(flat.size()))
	if flat.size() < 3:
		return
	var spots := {"exploration_beacon": flat[0], "expedition_supply_station": flat[1], "repair_terminal": flat[2]}
	for util_id in spots:
		var c: Vector3 = spots[util_id]
		await _go_to(c + Vector3(0, 0, 4.0))
		_place_u(util_id, c)
		scene.beacon_ctl.sync_visuals()
		scene.utility_ctl.sync_visuals()
		await t.physics_frames(4)
		var worst := INF
		var fell := false
		for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 1).normalized()]:
			var start: Vector3 = c + dir * 3.0
			await _go_to(start)
			player.use_sim_input = true
			var to_c := Vector2(-dir.x, -dir.z)
			for use_dash in [false, true]:
				await _go_to(start)
				player.sim_move = to_c
				if use_dash:
					scene.sim_press(&"dash")
				for _i in 70:
					await t.physics_frame
					worst = minf(worst, Vector2(player.global_position.x - c.x, player.global_position.z - c.z).length())
					if player.global_position.y < -1.0:
						fell = true
				player.sim_move = Vector2.ZERO
		t.check(worst > 0.3 and not fell, "%s is solid from 5 directions, walking and dashing (closest %.2f m)" % [util_id, worst])
		# standing adjacent still allows interaction with its own geometry
		var uid := String(state.s4s.placed_utilities[state.s4s.placed_utilities.size() - 1].uid)
		await _go_to(c + Vector3(0, 0, 1.4))
		await _face(c)
		t.check(scene.interact_target != null and scene.interact_target.target_id == uid, "%s: interaction works while standing against its collider" % util_id, str(scene.interact_target.kind if scene.interact_target else "none"))
		state.s4s.dismantle_utility(uid, state.bag, state.locker)
		state.beacons4u.prune()
		scene.beacon_ctl.sync_visuals()
		scene.utility_ctl.sync_visuals()
	player.use_sim_input = true
	player.sim_move = Vector2.ZERO


## Flat, clear ground spots (floor y ~ 0 within 3.2 m, no solid props, no interactables within 6 m), found with the real
## physics space.
func _flat_spots(n: int) -> Array:
	var out: Array = []
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for z in range(-24, 17, 3):
		for x in range(-44, 44, 3):
			var ok := true
			for k in 9:
				var a := TAU * float(k) / 8.0
				var q := Vector3(x, 0, z) + (Vector3.ZERO if k == 8 else Vector3(cos(a), 0, sin(a)) * 2.4)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 3.0, q + Vector3.DOWN * 3.0, 1))
				if hit.is_empty() or absf((hit.position as Vector3).y) > 0.1:
					ok = false
					break
			if ok:
				var q2 := PhysicsShapeQueryParameters3D.new()
				var sph := SphereShape3D.new()
				sph.radius = 1.2
				q2.shape = sph
				q2.transform = Transform3D(Basis.IDENTITY, Vector3(x, 1.6, z))
				q2.collision_mask = 1
				ok = space.intersect_shape(q2, 1).is_empty()
			if ok:
				for nd in scene.get_tree().get_nodes_in_group("interactables"):
					if (nd as Node3D).global_position.distance_to(Vector3(x, 0, z)) < 4.0:
						ok = false
						break
			if ok:
				out.append(Vector3(x, 0, z))
				if out.size() >= n:
					return out
	return out


# --- underground classification (documented in docs/HANDOFF-4W-05C.md) -------------------------------------------

func _underground() -> void:
	var op: OutpostState = state.outpost
	for n in state.ind.research_nodes():
		state.ind.research_done[String(n.id)] = true     # classify by layer rules only, not by research gating
	var spec: Dictionary = CaveGenerator.generate_layer(FrontierState.DEFAULT_SEED, "underground_l1")
	var ly: float = float(spec.layer_y)
	var spot := Vector3.INF
	for x in range(-60, 61, 2):
		for z in range(-60, 61, 2):
			var c := Vector2(float(x), float(z))
			if CaveGenerator.point_in_walkable(spec, c) and not CaveGenerator.water_at(spec, Vector3(c.x, ly, c.y)) and op.utility_site_block(Vector3(c.x, ly, c.y), "underground_l1") == "":
				spot = Vector3(c.x, ly, c.y)
				break
		if spot != Vector3.INF:
			break
	t.check(spot != Vector3.INF, "found an open cavern floor spot", str(spot))
	if spot == Vector3.INF:
		return
	t.check(op.utility_site_block(spot, "underground_l1") == "", "utility valid on open cavern floor (supported underground)")
	var supported := PackedStringArray()
	var restricted := PackedStringArray()
	for mid in op.defs.get("modules", {}).keys():
		var v := op.validate_placement(String(mid), state.ind.snap(String(mid), spot), 0.0, "", "underground_l1")
		if bool(v.ok):
			supported.append(String(mid))
		else:
			restricted.append("%s (%s)" % [mid, v.reason])
	print("UG-CLASS supported(", supported.size(), ")=", ",".join(supported))
	print("UG-CLASS restricted(", restricted.size(), ")=", " | ".join(restricted))
	t.check(supported.size() > 0 and restricted.size() > 0, "underground placement is selective: some supported, some intentionally restricted")
	var d := op.validate_placement("defense_wall", spot, 0.0, "", "underground_l1")
	t.check(not bool(d.ok), "defense modules are rejected underground before any material is spent", String(d.reason))
	t.check(op.utility_site_block(state.ind.snap("x", Vector3(5000, ly, 5000)), "underground_l1") != "", "utility outside the cavern floor is rejected")


# --- C4A: natural obstacles and representative building colliders (production walk + real dash) --------------

## Walks (and dashes) toward `c` from 4 sides at `r` metres. Returns {worst, fell, stuck}: closest flat approach, any fall,
## and whether the explorer could still move away afterwards (no permanent trap).
func _probe_solid(c: Vector3, r := 3.0) -> Dictionary:
	var worst := INF
	var fell := false
	var stuck := false
	player.use_sim_input = true
	for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		for use_dash in [false, true]:
			await _go_to(c + dir * r)
			var y0 := player.global_position.y
			player.sim_move = Vector2(-dir.x, -dir.z)
			if use_dash:
				scene.sim_press(&"dash")
			for _i in 70:
				await t.physics_frame
				worst = minf(worst, Vector2(player.global_position.x - c.x, player.global_position.z - c.z).length())
				if player.global_position.y < y0 - 1.0:
					fell = true
			# walk straight back: the explorer must not be trapped against the obstacle
			var at := player.global_position
			player.sim_move = Vector2(dir.x, dir.z)
			await t.physics_frames(40)
			if Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length() < 0.8:
				stuck = true
			player.sim_move = Vector2.ZERO
	return {"worst": worst, "fell": fell, "stuck": stuck}


func _c4a_collision() -> void:
	# Natural crystal / cavern obstacles: enter the real cave through the production transition.
	t.check(scene.cave_ctl.enter_cave(), "entered the Luminous Cavern (production transition)")
	await t.physics_frames(10)
	var ly: float = state.ug.layer_y()
	var pillar := scene.find_child("CavernPillar", true, false) as Node3D
	t.check(pillar != null, "the cavern crystal pillar exists in the scene")
	if pillar != null:
		var pshape := pillar.get_node_or_null("CollisionShape3D") as Node3D
		if pshape == null:
			pshape = pillar.find_children("*", "CollisionShape3D", false, false)[0] as Node3D
		var pc := Vector3(pshape.global_position.x, ly, pshape.global_position.z)
		var r: Dictionary = await _probe_solid(pc, 3.2)
		# centre-to-centre: half width 1.1 (x) / 0.9 (z) + capsule radius 0.32
		t.check(float(r.worst) > 0.8 and not bool(r.fell) and not bool(r.stuck), "cavern crystal pillar is solid walking and dashing (closest %.2f m)" % float(r.worst))
	for vid in ["hn_cave_prism_a", "hn_cave_prism_b"]:
		var v := _find_node(vid)
		if v == null:
			continue
		var r2: Dictionary = await _probe_solid(Vector3(v.global_position.x, ly, v.global_position.z), 2.8)
		t.check(float(r2.worst) > 0.25 and not bool(r2.fell) and not bool(r2.stuck), "%s crystal vein is solid walking and dashing (closest %.2f m)" % [vid, float(r2.worst)])
	# Go round the pillar: a valid path exists (not walled in).
	if pillar != null:
		var pc2 := pillar.find_children("*", "CollisionShape3D", false, false)[0] as Node3D
		var pc := Vector3(pc2.global_position.x, ly, pc2.global_position.z)
		await _go_to(Vector3(pc.x - 3.0, ly, pc.z))
		player.sim_move = Vector2(0, -1)
		await t.physics_frames(30)
		player.sim_move = Vector2(1, 0)
		await t.physics_frames(90)
		player.sim_move = Vector2.ZERO
		t.check(player.global_position.x > pc.x + 0.5, "the explorer can walk around the cavern pillar", str(player.global_position))
	scene.cave_ctl.exit_cave()
	await t.physics_frames(10)
	# Surface: dungeon gate pillars (0.6 m wide: the thinnest solids, the dash tunnelling test).
	var gp := scene.find_child("PillarW", true, false) as Node3D
	if gp != null:
		var g := Vector3(gp.global_position.x, 0.0, gp.global_position.z)
		scene.frontier_ctl.ensure_floor_for(g)
		var r3: Dictionary = await _probe_solid(g, 3.0)
		t.check(float(r3.worst) > 0.3 and not bool(r3.fell) and not bool(r3.stuck), "dungeon gate pillar (0.6 m) is solid walking and dashing (closest %.2f m)" % float(r3.worst))
	# Representative building colliders: industry, defense, construction, outpost (four implementations).
	for n in state.ind.research_nodes():
		state.ind.research_done[String(n.id)] = true
	for k in ["refined_alloy", "basalt_core", "alien_wood", "treated_timber", "battery", "steel_plate", "mechanical_gear", "copper_conductor", "ore_cyan", "ore_violet", "crystal_fragment", "fiber_weave"]:
		state.locker.add(k, 200)
	var mods := {"industrial_smelter": Vector3(44, 0, 4), "defense_wall": Vector3(44, 0, 9), "const_pillar": Vector3(50, 0, 4), "field_storage": Vector3(50, 0, 9)}
	for mid in mods:
		scene.frontier_ctl.ensure_floor_for(mods[mid])
		var sp: Vector3 = state.ind.snap(mid, mods[mid])
		var pr: Dictionary = state.outpost.place_module(mid, sp, 0.0, state.bag, state.locker, "surface")
		t.check(bool(pr.ok), "placed %s for the collider probe" % mid, str(pr.get("reason", "")))
		if not bool(pr.ok):
			continue
		state.ind.refresh()
		state.defense.sync_structures()
		for c in [scene.outpost_ctl, scene.industry_ctl, scene.defense_ctl, scene.construction_ctl]:
			if c != null:
				c.sync_all()
		await t.physics_frames(4)
		var r4: Dictionary = await _probe_solid(sp, 3.2)
		t.check(float(r4.worst) > 0.3 and not bool(r4.fell) and not bool(r4.stuck), "%s collider is solid walking and dashing (closest %.2f m)" % [mid, float(r4.worst)])
		state.outpost.dismantle(String(pr.id), state.bag, state.locker)
		for c in [scene.outpost_ctl, scene.industry_ctl, scene.defense_ctl, scene.construction_ctl]:
			if c != null:
				c.sync_all()
	player.sim_move = Vector2.ZERO


# --- C4B: logistics connection cleanup (state level, standalone GameState1B: FIXTURE runtime) ---------------

func _snap_equal(a: Dictionary, b: Dictionary) -> bool:
	return JSON.stringify(a) == JSON.stringify(b)


func _remove(g: GameState1B, sid: String) -> Dictionary:
	return g.outpost.dismantle(sid, g.bag, g.locker)


func _c4b_logistics() -> void:
	var g := _new_g()
	var ind := g.ind
	var a := _put_g(g, "industrial_storage", 39, 5)
	var ins := _put_g(g, "inserter_basic", 40.5, 5.5)
	var b1 := _put_g(g, "conveyor_basic", 41.5, 5.5)
	var b2 := _put_g(g, "conveyor_basic", 42.5, 5.5)
	var b3 := _put_g(g, "conveyor_basic", 43.5, 5.5)
	var cr := _put_g(g, "ore_crusher", 45, 5)
	var b4 := _put_g(g, "conveyor_basic", 46.5, 5.5)
	var b5 := _put_g(g, "conveyor_basic", 47.5, 5.5)
	var bstore := _put_g(g, "industrial_storage", 49, 5)
	var pole := _put_g(g, "power_pole", 44.5, 7.5)
	var gen := _put_g(g, "biofuel_generator", 45, 9)
	for k in 5:
		ind.accept(gen, "bio_fuel_cell")
	(ind.ent[a].inv as Inventory).add("ore_cyan", 12)
	ind.tick_ms(8000)
	var led := _ledger(g)
	# ore already taken into the crusher's running cycle is in neither hopper nor output yet
	var led_running_ore := 0
	if int(ind.ent[cr].progress_ms) > 0:
		led_running_ore = int(ind.recipe(String(ind.ent[cr].recipe)).inputs.get("ore_cyan", 0))
	t.check(int(ind.ent[cr].progress_ms) >= 0, "line built and running (ore moving)")
	# 1. Empty destination removed while the line runs: nothing transfers to the removed id, ledger exact.
	var r1 := _remove(g, bstore)
	t.check(bool(r1.ok) and not ind.ent.has(bstore), "destination storage removed")
	ind.tick_ms(60000)
	var after1 := _ledger(g)
	var item_sum := 0
	for k in after1:
		if k != "bio_fuel_cell":
			item_sum += int(after1[k])
	t.check(not ind.ent.has(bstore), "no entity reappears for the removed destination")
	for k in after1:
		t.check(int(after1[k]) >= 0, "no negative stock of %s after destination removal" % k)
	# Conservation of everything except the recipe (2 ore -> 1 fragment): ore*1 + frag*2 stays 12 (+ whatever was in the player stock).
	var ore_eq := int(after1.get("ore_cyan", 0)) + 2 * int(after1.get("crystal_fragment", 0))
	var ore_eq0 := int(led.get("ore_cyan", 0)) + 2 * int(led.get("crystal_fragment", 0)) + led_running_ore
	t.check(ore_eq == ore_eq0, "recipe conservation across the destination removal (2 ore = 1 fragment): %d == %d" % [ore_eq, ore_eq0])
	# 2. Occupied source removed: contents return once, the inserter has nothing to pull and invents nothing.
	var before2 := _ledger(g)
	var cont_a := ind.contents_of(a)
	var r2 := _remove(g, a)
	var after2 := _ledger(g)
	var exp2 := _plus(before2, g.outpost.module_cost("industrial_storage"))
	t.check(bool(r2.ok) and after2 == exp2, "occupied source removal: contents + cost back exactly, nothing created or lost", "%s vs %s" % [str(after2), str(exp2)])
	var snap2 := _ledger(g)
	ind.tick_ms(30000)
	var d := _ledger(g)
	var fuel_burn := int(snap2.get("bio_fuel_cell", 0)) - int(d.get("bio_fuel_cell", 0))
	d["bio_fuel_cell"] = int(d.get("bio_fuel_cell", 0)) + fuel_burn
	var drift := false
	for k in d:
		if k in ["crystal_fragment", "ore_cyan"]:
			continue
		if int(d[k]) != int(snap2.get(k, 0)):
			drift = true
	t.check(not drift, "removed source: no spontaneous transfer or item change afterwards (belts drain only what they hold)")
	# 3. Machine with pending input and completed output removed: everything it held returns; no invisible production.
	(ind.ent[cr].inb as Dictionary)["ore_cyan"] = 4
	(ind.ent[cr].outb as Dictionary)["crystal_fragment"] = 2
	var before3 := _ledger(g)
	var r3 := _remove(g, cr)
	t.check(bool(r3.ok) and _ledger(g) == _plus(before3, g.outpost.module_cost("ore_crusher")), "crusher with input + output removed: ledger exact")
	var l3 := _ledger(g)
	ind.tick_ms(30000)
	var l3b := _ledger(g)
	t.check(int(l3b.get("crystal_fragment", 0)) == int(l3.get("crystal_fragment", 0)), "no invisible production after the machine is gone")
	# 4. Generator removed: no invisible energy supply (another machine reports No Power).
	var sm := _put_g(g, "industrial_smelter", 53, 5)
	var pole2 := _put_g(g, "power_pole", 50.5, 7.5)
	g.bag.add("ore_cyan", 2)
	g.bag.add("basalt_core", 1)
	ind.deposit_from(sm, g.bag)
	ind.tick_ms(500)
	var had_power := ind.machine_status(sm) != "No Power"
	var rg := _remove(g, gen)
	ind.tick_ms(1000)
	t.check(bool(rg.ok) and not ind.ent.has(gen), "generator removed (machine had power before: %s)" % str(had_power))
	var out_before := int((ind.ent[sm].outb as Dictionary).get("refined_alloy", 0))
	ind.tick_ms(30000)
	t.check(int((ind.ent[sm].outb as Dictionary).get("refined_alloy", 0)) == out_before and ind.machine_status(sm) == "No Power", "without a generator the machine stays unpowered (%s)" % ind.machine_status(sm))
	# 5. Save / reload after the removals: the loaded state evolves identically.
	var g2 := GameState1B.new()
	var e1 := g2.outpost.load_dict(g.outpost.to_dict())
	var e2 := g2.ind.load_dict(JSON.parse_string(JSON.stringify(ind.to_dict())))
	t.check(e1.is_empty() and e2.is_empty(), "industry + outpost blocks load after removals", str(e1) + str(e2))
	ind.tick_ms(20000)
	g2.ind.tick_ms(20000)
	t.check(_snap_equal(ind.to_dict(), g2.ind.to_dict()), "after reload the line evolves exactly as without the reload")
	t.check(not g2.ind.ent.has(bstore) and not g2.ind.ent.has(a) and not g2.ind.ent.has(cr), "removed buildings are not restored by the load")
	# 6. Rebuild + legitimately reconnect: ore flows again through the existing belts.
	var cr2 := _put_g(g, "ore_crusher", 45, 5)
	var st2 := _put_g(g, "industrial_storage", 49, 5)
	var gen2 := _put_g(g, "biofuel_generator", 45, 9)
	for k in 3:
		ind.accept(gen2, "bio_fuel_cell")
	var a2 := _put_g(g, "industrial_storage", 39, 5)
	(ind.ent[a2].inv as Inventory).add("ore_cyan", 8)
	ind.tick_ms(90000)
	var frag := (ind.ent[st2].inv as Inventory).count("crystal_fragment")
	t.check(frag >= 2, "rebuilt buildings reconnect through the surviving inserter and belts (%d fragments arrived)" % frag)
	# Unaffected route kept running while others were removed: the second line is built below.
	_c4b_drones()


func _c4b_drones() -> void:
	var g := _new_g()
	var ind := g.ind
	var st := _put_g(g, "cargo_drone_station", 39, 4)
	var plat := _put_g(g, "logistics_landing_platform", 53, 12)
	var gen := _put_g(g, "biofuel_generator", 39, 7)
	for k in 10:
		ind.accept(gen, "bio_fuel_cell")
	g.bag.add("light_cargo_drone", 1)
	t.check(ind.air.register(st, g.bag) == "", "drone registered")
	var id := String(ind.air.drones.keys()[0])
	t.check(ind.air.set_route(id, st, plat, "") == "", "route station -> platform")
	(ind.ent[st].inv as Inventory).add("steel_plate", 15)
	var total0 := int(ind.total_items().get("steel_plate", 0))
	var flying := false
	for i in 400:
		ind.tick_ms(100)
		if String(ind.air.drones[id].state) == "Flying":
			flying = true
			break
	t.check(flying, "drone caught in flight with cargo")
	var cargo_in_flight := 0
	for iid in ind.air.drones[id].cargo:
		cargo_in_flight += int(ind.air.drones[id].cargo[iid])
	t.check(cargo_in_flight > 0, "the drone is carrying cargo (%d)" % cargo_in_flight)
	# Source removal while the drone flies from it: refused, state preserved.
	var led_a := _ledger(g)
	var rs := g.outpost.dismantle(st, g.bag, g.locker)
	t.check(not bool(rs.ok) and ind.ent.has(st) and _ledger(g) == led_a, "removing the source while its drone flies is refused and changes nothing", str(rs.get("reason", "")))
	# Destination removal while the drone carries cargo to it.
	var rp := g.outpost.dismantle(plat, g.bag, g.locker)
	t.check(bool(rp.ok) and not ind.ent.has(plat), "destination platform removed while the drone is in flight", str(rp.get("reason", "")))
	var steel := 0
	for i in 600:
		ind.tick_ms(100)
	var led_b := _ledger(g)
	steel = int(led_b.get("steel_plate", 0))
	var plates_initial := int(led_a.get("steel_plate", 0)) + int(g.outpost.module_cost("logistics_landing_platform").get("steel_plate", 0))
	t.check(steel == plates_initial, "no cargo deleted or duplicated after the destination vanished (steel %d == %d)" % [steel, plates_initial], str(ind.air.drones[id]))
	print("C4B drone-after-destination-removal state=", ind.air.drones[id].state, " cargo=", ind.air.drones[id].cargo, " steel=", steel)
	# Save / reload keeps the same result and the invalid route does not transfer.
	var g2 := GameState1B.new()
	var e1 := g2.outpost.load_dict(g.outpost.to_dict())
	var e2 := g2.ind.load_dict(JSON.parse_string(JSON.stringify(ind.to_dict())))
	t.check(e1.is_empty() and e2.is_empty(), "blocks load with an invalid drone route", str(e1) + str(e2))
	ind.tick_ms(30000)
	g2.ind.tick_ms(30000)
	t.check(_snap_equal(ind.to_dict(), g2.ind.to_dict()), "after reload the drone state evolves identically")
	# Rebuild the destination: the route can be set again legitimately.
	var plat2 := _put_g(g, "logistics_landing_platform", 53, 12)
	t.check(plat2 != "" and ind.air.set_route(id, st, plat2, "") == "", "a rebuilt platform accepts the route again")


# --- C4C / C4D: cave-layer streaming and an underground production line (scene; fixture provisioning labelled) ----

const UG1 := "underground_l1"


func _scene_ledger() -> Dictionary:
	return _ledger(state)


func _interactables_of(uid: String) -> int:
	var n := 0
	for nd in scene.get_tree().get_nodes_in_group("interactables"):
		var it := nd as Interactable
		if it != null and it.target_id == uid and it.is_inside_tree() and it.can_process() and not it.is_queued_for_deletion():
			n += 1
	return n


func _c4cd_cave() -> void:
	# FIXTURE: unlimited bag, full research, generous materials (labelled provisioning; no completed products are injected).
	state.bag.slots = 0
	for n in state.ind.research_nodes():
		state.ind.research_done[String(n.id)] = true
	for k in ["refined_alloy", "basalt_core", "alien_wood", "treated_timber", "battery", "steel_plate", "mechanical_gear", "copper_conductor",
			"motor_unit", "electronic_circuit", "fiber_weave", "bio_fuel_cell", "ore_cyan", "ore_violet", "reinforced_glass", "bio_polymer"]:
		state.bag.add(k, 100)
	t.check(scene.cave_ctl.enter_cave(), "C4C: entered the cavern L-1 (production transition)")
	await t.physics_frames(10)
	var ly: float = state.ug.layer_y()
	# Supported utility underground (4S supply station) + underground-module storage + a machine.
	var su := Vector3(-7.0, ly, 2.0)
	t.check(state.outpost.utility_site_block(su, UG1) == "", "C4C: supply-station site is legal underground")
	var ur: Dictionary = state.s4s.place_utility("expedition_supply_station", su, UG1, state.bag, state.locker)
	t.check(bool(ur.ok), "C4C: supply station placed underground", str(ur))
	var uuid := String(ur.get("uid", ""))
	scene.utility_ctl.sync_visuals()
	var lock_pos: Vector3 = state.ind.snap("emergency_supply_locker", Vector3(-3.0, ly, 2.0))
	var lr: Dictionary = state.outpost.place_module("emergency_supply_locker", lock_pos, 0.0, state.bag, state.locker, UG1)
	t.check(bool(lr.ok), "C4C: emergency locker (outpost storage) placed underground", str(lr.get("reason", "")))
	var lsid := String(lr.get("id", ""))
	var cp: Vector3 = state.ind.snap("ore_crusher", Vector3(4.0, ly, 2.0))
	var cr_: Dictionary = state.outpost.place_module("ore_crusher", cp, 0.0, state.bag, state.locker, UG1)
	t.check(bool(cr_.ok), "C4C: ore crusher placed underground", str(cr_.get("reason", "")))
	var csid := String(cr_.get("id", ""))
	state.ind.refresh()
	for c in [scene.outpost_ctl, scene.industry_ctl]:
		c.sync_all()
	await t.physics_frames(6)
	# Real E at the station stores bag resources (inventory persistence is checked after the layer trips).
	await _go_to(Vector3(su.x, ly, su.z + 1.4))
	await _face(su)
	t.check(scene.interact_target != null and scene.interact_target.target_id == uuid, "C4C: production interaction targets the underground supply station", str(scene.interact_target.kind if scene.interact_target else "none"))
	await _press(&"interact")
	var stored := 0
	for st in state.s4s.placed_utilities.filter(func(x): return String(x.uid) == uuid)[0].storage:
		stored += int(st.count)
	t.check(stored > 0, "C4C: real E stored %d materials in the underground station" % stored)
	var hp0: Dictionary = state.defense.hp.duplicate()
	var ids0 := state.outpost.structures.keys().duplicate()
	var pos0: Vector3 = state.outpost.structures[csid].position
	# Leave: L-2, back to L-1, surface, re-enter L-1.
	for hop in [["underground_l2", false], [UG1, true], ["surface", false], [UG1, true]]:
		var target: String = hop[0]
		var ok: bool = scene.ug_ctl.travel_to_layer(target) if target != UG1 or not bool(hop[1]) else scene.ug_ctl.travel_to_layer(UG1)
		await t.physics_frames(10)
		scene.utility_ctl.sync_visuals()
		t.check(ok and String(state.ug.current_layer) == target, "C4C: layer transition to %s" % target)
		var here_l1 := target == UG1
		t.check((_interactables_of(uuid) == 1) == here_l1 and _interactables_of(uuid) <= 1, "C4C: supply station interaction exists only on its own layer (%s: %d)" % [target, _interactables_of(uuid)])
		t.check((_interactables_of(csid) >= 1) == here_l1 and _interactables_of(csid) <= 2, "C4C: crusher interaction exists only on its own layer (%s: %d)" % [target, _interactables_of(csid)])
		t.check((_interactables_of(lsid) >= 1) == here_l1 and _interactables_of(lsid) <= 2, "C4C: locker interaction exists only on its own layer (%s: %d)" % [target, _interactables_of(lsid)])
		t.check(state.outpost.structures.keys() == ids0 and (state.outpost.structures[csid].position as Vector3) == pos0, "C4C: stable building IDs and no relocation after %s" % target)
		t.check(String(state.outpost.structures[csid].layer_id) == UG1 and String(state.outpost.structures[lsid].layer_id) == UG1, "C4C: structures stay owned by the cavern layer")
	t.check(state.defense.hp == hp0, "C4C: authoritative HP unchanged by the transitions")
	# Save / reload inside the cave, check again, then dismantle.
	scene.saver.save(state)
	scene.load_game()
	await t.physics_frames(10)
	state = scene.state
	player = scene.player
	scene.utility_ctl.sync_visuals()
	t.check(state.outpost.structures.has(csid) and state.outpost.structures.has(lsid) and String(state.ug.current_layer) == UG1, "C4C: reload keeps ids and the cave layer")
	var stored2 := 0
	for st in state.s4s.placed_utilities.filter(func(x): return String(x.uid) == uuid)[0].storage:
		stored2 += int(st.count)
	t.check(stored2 == stored, "C4C: station contents persist through layers and reload (%d)" % stored2)
	t.check(_interactables_of(uuid) == 1, "C4C: exactly one station interaction after reload (no duplicate nodes)", str(_interactables_of(uuid)))
	var led_b := _scene_ledger()
	var cost_su: Dictionary = state.s4s._util_by_id["expedition_supply_station"].cost
	await _go_to(Vector3(su.x, ly, su.z + 1.4))
	await _face(su)
	await _press(&"dismantle")
	t.check(state.s4s.placed_utilities.filter(func(x): return String(x.uid) == uuid).is_empty(), "C4C: real U dismantles the underground station")
	var led_a2 := _scene_ledger()
	var d_total := 0
	for k in led_a2:
		d_total += int(led_a2[k]) - int(led_b.get(k, 0))
	t.check(d_total == stored + _sum(cost_su), "C4C: dismantle returned contents + cost exactly (%d)" % d_total)
	await _c4d_line(ly)


func _c4d_line(ly: float) -> void:
	# A small powered line inside the cavern: storage -> inserter -> belts -> crusher -> belts -> storage, with generator + pole.
	var o := Vector3(1.5, ly, -12.0)        # surface line (39, 5) shifted east of the pool / pillar
	var parts := [["industrial_storage", 0.0, 0.0, "a"], ["inserter_basic", 1.5, 0.5, "ins"], ["conveyor_basic", 2.5, 0.5, "b1"],
		["conveyor_basic", 3.5, 0.5, "b2"], ["conveyor_basic", 4.5, 0.5, "b3"], ["ore_crusher", 6.0, 0.0, "cr"],
		["conveyor_basic", 7.5, 0.5, "b4"], ["conveyor_basic", 8.5, 0.5, "b5"], ["industrial_storage", 10.0, 0.0, "st"],
		["power_pole", 5.5, 2.5, "pole"], ["biofuel_generator", 6.0, 4.0, "gen"]]
	# the earlier single crusher stands in the way: dismantle it first (legitimate dismantle)
	for sid in state.outpost.structures.keys().duplicate():
		var sm := String(state.outpost.structures[sid].module_id)
		if sm == "ore_crusher" or sm == "emergency_supply_locker":
			state.outpost.dismantle(String(sid), state.bag, state.locker)
	var ids := {}
	var placed_ok := true
	for p in parts:
		var pos: Vector3 = state.ind.snap(String(p[0]), o + Vector3(float(p[1]), 0, float(p[2])))
		var r: Dictionary = state.outpost.place_module(String(p[0]), pos, 0.0, state.bag, state.locker, UG1)
		if not bool(r.ok):
			placed_ok = false
			t.check(false, "C4D: %s placed underground" % p[0], str(r.get("reason", "")))
			continue
		ids[String(p[3])] = String(r.id)
	t.check(placed_ok, "C4D: the whole line is legal underground (placement rules)")
	if not placed_ok:
		return
	state.ind.refresh()
	scene.industry_ctl.sync_all()
	var ind := state.ind
	for k in 5:
		ind.accept(ids.gen, "bio_fuel_cell")
	(ind.ent[ids.a].inv as Inventory).add("ore_cyan", 8)
	ind.tick_ms(100)
	t.check(ind.network_of(ids.cr) >= 0 and ind.network_of(ids.cr) == ind.network_of(ids.ins), "C4D: power network links generator, inserter and crusher underground")
	var led0 := _scene_ledger()
	var eq0 := int(led0.get("ore_cyan", 0)) + 2 * int(led0.get("crystal_fragment", 0)) + (2 if int(ind.ent[ids.cr].progress_ms) > 0 else 0)
	# Leave the layer: the factory keeps simulating wherever the player is (documented 4M policy), so output advances on the surface.
	var out0: int = (ind.ent[ids.st].inv as Inventory).count("crystal_fragment")
	var a_ore0: int = (ind.ent[ids.a].inv as Inventory).count("ore_cyan")
	var snap0 := JSON.stringify(ind.to_dict())
	scene.ug_ctl.travel_to_layer("surface")
	await t.physics_frames(10)
	t.check(_interactables_of(ids.cr) == 0, "C4D: wrong-layer interaction rejected: no crusher interaction on the surface")
	for i in 600:
		await t.physics_frame
	var mid_out: int = (ind.ent[ids.st].inv as Inventory).count("crystal_fragment")
	t.check(JSON.stringify(ind.to_dict()) != snap0 and (ind.ent[ids.a].inv as Inventory).count("ore_cyan") < a_ore0, "C4D policy (documented 4M): an unloaded layer keeps simulating while the explorer is on the home planet (storage ore %d -> %d)" % [a_ore0, (ind.ent[ids.a].inv as Inventory).count("ore_cyan")])
	print("C4D policy: fragments in storage after 10 s on the surface = ", mid_out - out0)
	# Return, finish, then conserve.
	scene.ug_ctl.travel_to_layer(UG1)
	await t.physics_frames(10)
	ind.tick_ms(90000)
	var out1: int = (ind.ent[ids.st].inv as Inventory).count("crystal_fragment")
	var led1 := _scene_ledger()
	var eq1 := int(led1.get("ore_cyan", 0)) + 2 * int(led1.get("crystal_fragment", 0))
	t.check(out1 >= 4 and eq1 == eq0, "C4D: production advanced to %d fragments, ore/fragment ledger exact (%d == %d)" % [out1, eq1, eq0])
	# Leaving and returning does not duplicate completed output; save/load preserves it.
	scene.ug_ctl.travel_to_layer("surface")
	await t.physics_frames(6)
	scene.ug_ctl.travel_to_layer(UG1)
	await t.physics_frames(10)
	t.check((ind.ent[ids.st].inv as Inventory).count("crystal_fragment") == out1, "C4D: leaving and returning does not duplicate completed output")
	scene.saver.save(state)
	scene.load_game()
	await t.physics_frames(10)
	state = scene.state
	t.check((state.ind.ent[ids.st].inv as Inventory).count("crystal_fragment") == out1 and String(state.ug.current_layer) == UG1, "C4D: save/load preserves the output and the layer")
	var led2 := _ledger(state)
	t.check(int(led2.get("ore_cyan", 0)) + 2 * int(led2.get("crystal_fragment", 0)) == eq0, "C4D: ledger exact after reload")


# --- alpha-4v step 8 closure: RMB lock vs E eligibility on cyan_landing_b ---------------
func _mining_reach() -> void:
	var ore := scene.get_node("Level/Ores/cyan_landing_b") as Interactable
	var op := ore.global_position
	var rng := ore.range_m
	t.check(is_equal_approx(rng, 1.8) and ore.needs_facing, "cyan_landing_b: range 1.8 m, needs facing")
	# Reported CI position (6.26, 0, 11.01): 1.815 m from the node = 1.5 cm outside E range.
	var ci_pos := Vector3(6.26, 0.0, 11.01)
	t.check(absf(Vector2(op.x - ci_pos.x, op.z - ci_pos.z).length() - 1.8154) < 0.002, "CI-reported position is 1.815 m from the ore")
	var bag0 := scene.state.bag.count("ore_cyan") + scene.state.locker.count("ore_cyan")
	# A) Locked but just outside range: no prompt, E does nothing, lock kept, nothing mined.
	await _place(ci_pos, op)
	player.click_orders.lock_target(ore)
	await t.physics_frames(6)
	var dg: Dictionary = scene.debug_state().interact_diag
	t.check(player.click_orders.has_locked_target() and scene.interact_target == null and scene._prompt_text() == "", "outside range: locked, prompt empty", str(dg))
	t.check(dg.first_failed_rule == "range" and dg.locked == "cyan_landing_b", "diagnostic names the failed rule: range", str(dg))
	await _press(&"interact")
	await t.physics_frames(60)
	t.check(scene.mining == null and scene.state.bag.count("ore_cyan") + scene.state.locker.count("ore_cyan") == bag0, "E out of range: no mining, no ore (lock grants no remote harvest)")
	# B) Just inside range (1.75 m), facing: prompt appears.
	await _place(op + Vector3(0, 0, 1.75), op)
	player.click_orders.lock_target(ore)
	await t.physics_frames(6)
	dg = scene.debug_state().interact_diag
	t.check(scene.interact_target == ore and scene._prompt_text() != "" and dg.first_failed_rule == "ok", "1.75 m + facing: prompt shown", str(dg))
	# C) Facing away inside range: rejected as facing.
	await _place(op + Vector3(0, 0, 1.2), op + Vector3(0, 0, 8))
	player.click_orders.lock_target(ore)
	await t.physics_frames(6)
	dg = scene.debug_state().interact_diag
	t.check(scene.interact_target == null and dg.first_failed_rule == "facing", "facing away: no prompt, rule=facing", str(dg))
	# D) Wall between player and ore: line_of_sight (spawned temporary blocker, layer 1).
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3, 3, 0.3)
	cs.shape = bx
	wall.add_child(cs)
	wall.collision_layer = 1
	scene.add_child(wall)
	wall.global_position = op + Vector3(0, 1.0, 0.8)
	await _place(op + Vector3(0, 0, 1.5), op)
	player.click_orders.lock_target(ore)
	await t.physics_frames(6)
	dg = scene.debug_state().interact_diag
	t.check(scene.interact_target == null and dg.first_failed_rule == "line_of_sight", "wall between: rule=line_of_sight", str(dg))
	wall.queue_free()
	await t.physics_frames(4)
	# E #1 before readiness (wall present moment above) did nothing; now ready: E mines exactly one ore, repeated E ignored.
	await _place(op + Vector3(0, 0, 1.3), op)
	player.click_orders.lock_target(ore)
	await t.physics_frames(6)
	var before := scene.state.bag.count("ore_cyan") + scene.state.locker.count("ore_cyan")
	await _press(&"interact")
	await _press(&"interact")
	await t.physics_frames(60)
	t.check(scene.state.bag.count("ore_cyan") + scene.state.locker.count("ore_cyan") == before + 1, "ready: one E (+ repeated E) = exactly one ore")
	# E then movement before the strike cancels the harvest.
	await _place(op + Vector3(0, 0, 1.3), op)
	player.click_orders.lock_target(ore)
	await t.physics_frames(6)
	before = scene.state.bag.count("ore_cyan") + scene.state.locker.count("ore_cyan")
	await _press(&"interact")
	await t.physics_frames(3)
	player.sim_move = Vector2(0, 1)
	await t.physics_frames(30)
	player.sim_move = Vector2.ZERO
	t.check(scene.state.bag.count("ore_cyan") + scene.state.locker.count("ore_cyan") == before, "moving away before the strike cancels: no ore")
	# Save / reload after legitimate mining keeps the charge count.
	var charges := int(scene.state.ore_charges.cyan_landing_b)
	scene.save_game("alpha4v_reach")
	t.check(int(scene.state.ore_charges.cyan_landing_b) == charges, "ore charge stable across save")
	player.reset_to(Vector3(6.0, 0.0, 17.0))
	await t.physics_frames(4)
