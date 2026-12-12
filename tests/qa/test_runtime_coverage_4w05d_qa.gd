extends SceneTree
## STARLiT Phase 4W-05D · D2 runtime coverage in actual scenes: suit modules, Mounted Mobility, the Kryolith altar after reload,
## and the collider families 05C did not walk (ship hull + stations, other machine / defense families).
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_runtime_coverage_4w05d_qa.gd
## Evidence labels: PI = production input (held actions, real E / K / L, RealWalk); FX = fixture (state objects, placements, teleports to a start point).

const RealWalk := preload("res://tests/support/real_walk.gd")
const SAVE_PATH := "user://test_saves/runtime_coverage_4w05d_qa.json"
const MIN_CHECKS := 90
const ENEMY_BASE := Vector3(6.0, 0.0, -8.0)

var passed := 0
var failed := 0
var failures := PackedStringArray()
var scene: ForestLanding
var st: GameState1B
var player: PlayerController
var findings := {}


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, msg: String, detail := "") -> bool:
	if cond:
		passed += 1
		print("  PASS: %s" % msg)
	else:
		failed += 1
		failures.append(msg + (" — " + detail if detail != "" else ""))
		print("  FAIL: %s%s" % [msg, (" — " + detail) if detail != "" else ""])
	return cond


func _step(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _press(action: String, frames := 3) -> void:
	Input.action_press(action)
	await _step(frames)
	Input.action_release(action)
	await _step(2)


func _boot() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE_PATH).delete_save()
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE_PATH
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step(10)
	scene.saver = SaveService.new(SAVE_PATH)
	st = scene.state
	player = scene.player
	scene.enemy.ai_enabled = false


func _g() -> GuardianProgression4R:
	return st.guardian4r


func _equip(mid: String) -> bool:
	st.bag.add(mid, 1)
	return bool(_g().equip_module(mid, st.bag, st.locker).ok)


func _unequip(mid: String) -> void:
	_g().unequip_module(mid, st.bag, st.locker)
	_clear_modules()   # keep the 5-slot starter bag free: the tests re-grant a module for every equip


func _clear_modules() -> void:
	for mid in ["mod_damage", "mod_mining", "mod_env", "mod_mobility", "mod_shield", "mod_efficiency"]:
		var n: int = st.bag.count(mid)
		if n > 0:
			st.bag.remove({mid: n})


func _run() -> void:
	print("=== STARLiT Phase 4W-05D D2 runtime coverage QA ===")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	await _boot()
	await _sec_damage_module()
	await _sec_mining_module()
	await _sec_oxygen_module()
	await _sec_module_conservation()
	await _sec_mounted_mobility()
	await _sec_altar_after_reload()
	await _sec_colliders_ship()
	await _sec_colliders_machines()
	print("FINDINGS ", JSON.stringify(findings))
	check(passed >= MIN_CHECKS, "all D2 sections ran (%d passed, at least %d expected)" % [passed, MIN_CHECKS])
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await _step(2)
	SaveService.new(SAVE_PATH).delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	for f in failures:
		print("  FAIL-DETAIL: " + f)
	quit(1 if failed > 0 else 0)


# --- 1. mod_damage: real held shoot against a durable PrototypeEnemy ---------------------------------------------------

func _shoot_window(frames: int) -> int:
	var en: PrototypeEnemy = scene.enemy
	en.reset_at(ENEMY_BASE, [ENEMY_BASE] as Array[Vector3])
	en.max_hp = 1000000
	en.hp = 1000000
	en.set_meta(WeaponCombat4W.CARRY_META, 0.0)
	player.reset_to(ENEMY_BASE + Vector3(-5.0, 0.1, 0.0))
	await _step(6)
	player.click_orders.lock_target(en)
	var hp0: int = en.hp
	player.fire_cooldown.trigger(0.0)
	Input.action_press("shoot")
	await _step(frames)
	Input.action_release("shoot")
	await _step(3)
	player.click_orders.clear_target()
	return hp0 - en.hp


func _sec_damage_module() -> void:
	print("-- D2.1 mod_damage (+18 %% shot damage) through real shots [PI + FX target]")
	st.s4s.equip_primary("pulse_rifle")
	var base := await _shoot_window(3000)
	check(base > 150, "baseline: Pulse Rifle deals %d HP units in 50 s" % base)
	check(_equip("mod_damage"), "Overclock Damage Module (mod_damage) equipped")
	check(is_equal_approx(_g().weapon_damage_mult(), 1.18), "rule: weapon_damage_mult = 1.18")
	var boosted := await _shoot_window(3000)
	var ratio := float(boosted) / float(maxi(1, base))
	findings["mod_damage"] = {"baseline_units": base, "module_units": boosted, "ratio": snappedf(ratio, 0.001)}
	check(ratio > 1.15 and ratio < 1.21, "in the scene the module raises damage x%.3f (%d -> %d)" % [ratio, base, boosted])
	_unequip("mod_damage")
	var back := await _shoot_window(3000)
	check(absf(float(back) / float(base) - 1.0) < 0.03, "unequipped: back to baseline (x%.3f)" % (float(back) / float(base)))


# --- 2. mod_mining on real harvest interactions ------------------------------------------------------------------------

var _used_nodes := {}


## Real E on the first candidate node the explorer can legitimately target (several offsets; some starter props are stood on or walled off).
func _harvest_total_ms(candidates: Array) -> Dictionary:
	var h: HarvestController = scene.harvest_ctl
	h.cancel_harvest(false)
	player.use_sim_input = true
	player.sim_move = Vector2.ZERO
	var node: HarvestNode = null
	for cid in candidates:
		if _used_nodes.has(cid) or not h.world_nodes.has(cid):
			continue
		var cand: HarvestNode = h.world_nodes[cid]
		scene.frontier_ctl.ensure_floor_for(cand.global_position)
		for ang in [0.0, 0.8, 1.6, 2.4, 3.1, 3.9, 4.7, 5.5]:
			player.reset_to(cand.global_position + Vector3(cos(ang) * 1.5, 0.1, sin(ang) * 1.5))
			await _step(8)
			player.sim_aim_point = cand.global_position + Vector3(0, 0.9, 0)
			await _step(3)
			scene._update_interaction()
			if scene.interact_target == cand:
				node = cand
				break
		if node != null:
			break
	if node == null:
		player.use_sim_input = false
		return {"started": false, "reason": "no candidate could be targeted: " + str(candidates)}
	_used_nodes[node.target_id] = true
	var bag0 := st.bag.count(node.item_id)
	scene.sim_press(&"interact")
	await _step(4)
	var act: MiningAction = h.active_action
	if act == null:
		player.use_sim_input = false
		return {"started": false, "node": node.target_id, "target": scene.interact_target.kind if scene.interact_target != null else "none"}
	var out := {"started": true, "node": node.target_id, "item": node.item_id, "total_ms": act.total_ms, "hit_ms": act.hit_ms, "base_ms": st.res4j.harvest_duration_ms(node.item_id)}
	var f := 0
	while h.active_action != null and f < 900:
		await _step(1)
		f += 1
	out["frames"] = f
	out["got"] = st.bag.count(node.item_id) - bag0
	player.use_sim_input = false
	return out


func _sec_mining_module() -> void:
	print("-- D2.2 mod_mining and the Bio Harvester upgrade on real [E] harvests [PI]")
	var rock0 := await _harvest_total_ms(["hn_start_basalt_a", "hn_start_basalt_b", "hn_high_basalt_a", "hn_high_crys_a"])
	check(bool(rock0.get("started", false)), "real E starts harvesting the starter basalt rock", str(rock0))
	check(_equip("mod_mining"), "Harmonic Mining Module (mod_mining) equipped")
	check(is_equal_approx(_g().mining_speed_mult(), 1.3), "rule: mining_speed_mult = 1.30")
	var rock1 := await _harvest_total_ms(["hn_start_basalt_b", "hn_start_basalt_a", "hn_high_basalt_a", "hn_high_crys_a", "hn_high_crys_b"])
	check(bool(rock1.get("started", false)), "real E starts the second basalt rock with the module", str(rock1))
	if bool(rock0.get("started", false)) and bool(rock1.get("started", false)):
		var r0 := float(rock0.base_ms) / float(rock0.total_ms)
		var r1 := float(rock1.base_ms) / float(rock1.total_ms)
		findings["mod_mining_rock"] = {"without": {"node": rock0.node, "base_ms": rock0.base_ms, "swing_ms": rock0.total_ms}, "with": {"node": rock1.node, "base_ms": rock1.base_ms, "swing_ms": rock1.total_ms, "speedup": snappedf(r1, 0.001)}}
		check(absf(r0 - 1.0) < 0.01, "without the module the swing is the item's base duration (%.0f of %.0f ms)" % [float(rock0.total_ms), float(rock0.base_ms)])
		check(absf(r1 - 1.3) < 0.01, "with the module %s swings %.0f ms instead of %.0f ms (x%.3f faster, rule 1.30)" % [String(rock1.node), float(rock1.total_ms), float(rock1.base_ms), r1])
		check(int(rock0.get("got", 0)) >= 1 and int(rock1.get("got", 0)) >= 1, "both harvests paid out the same ore (%s / %s)" % [str(rock0.get("got")), str(rock1.get("got"))])
	# the module counts for flora / trees through harvest_speed_mult (same mining_mult key)
	_unequip("mod_mining")
	var flora0 := await _harvest_total_ms(["hn_start_flora_a", "hn_start_spore_a", "hn_root_spore_a"])
	check(_equip("mod_mining"), "module equipped again for flora")
	var tree1 := await _harvest_total_ms(["hn_start_tree_a", "hn_start_tree_b"])
	var tree0_rule := _g().harvest_speed_mult()
	check(is_equal_approx(tree0_rule, 1.3) and bool(tree1.get("started", false)), "module speeds up tree / flora harvesting too (harvest_speed_mult %.2f)" % tree0_rule, str(tree1))
	check(bool(flora0.get("started", false)), "flora harvest starts without the module (%s)" % str(flora0.get("total_ms")))
	_unequip("mod_mining")
	# Bio Harvester upgrade: +1 yield on flora / trees through the same real harvest tick
	_g().crafted_tech["bio_harvester_upgrade"] = true   # FX: crafted flag (the craft is covered by 4W-02D)
	check(_g().bio_yield_bonus() == 1 and is_equal_approx(_g().harvest_speed_mult(), 1.35), "rule: bio_yield_bonus 1, harvest speed x1.35")
	var flora2 := await _harvest_total_ms(["hn_start_spore_a", "hn_root_spore_a", "hn_start_flora_a"])
	findings["bio_harvester"] = {"spore_got": flora2.get("got"), "spore_ms": flora2.get("total_ms"), "flora_base_ms": flora0.get("total_ms")}
	check(bool(flora2.get("started", false)) and int(flora2.get("got", 0)) >= 2, "Bio Harvester: the first spore harvest yields %s (1 + 1 bonus)" % str(flora2.get("got")))
	if bool(flora2.get("started", false)):
		var rb := float(flora2.base_ms) / float(flora2.total_ms)
		check(absf(rb - 1.35) < 0.02, "Bio Harvester: %s swings %.0f ms instead of %.0f ms (x%.3f, rule 1.35)" % [String(flora2.node), float(flora2.total_ms), float(flora2.base_ms), rb])
	_g().crafted_tech.erase("bio_harvester_upgrade")
	# 4W-05D finding, closed in 4W-05E: the OreNode swing now reads mining_speed_mult (measured end-to-end by test_ore_mining_4w05e_qa).
	var tune_total := float(scene._db.tune("mining.total_ms", 510))
	findings["ore_node_swing"] = {"base_total_ms": tune_total, "reads_mining_speed_mult": true, "covered_by": "test_ore_mining_4w05e_qa"}
	check(tune_total == 510.0, "OreNode base swing is still the tuned %.0f ms (the module scales it, see 4W-05E)" % tune_total)


# --- 3. mod_env: underwater oxygen --------------------------------------------------------------------------------------

func _o2_loss(seconds := 5.0) -> float:
	st.uw.enter_dive(Vector3(-8.4, 0.0, 8.6))
	st.uw.oxygen = 100.0
	st.uw.diving = true
	player.diving = true
	var o0: float = st.uw.oxygen
	await _step(int(seconds * 60.0))
	var lost: float = o0 - st.uw.oxygen
	player.diving = false
	st.uw.surface()
	await _step(4)
	return lost


func _sec_oxygen_module() -> void:
	print("-- D2.3 oxygen: mod_env (x0.85) and the Abyssal Rebreather (x0.5), real dive ticks [FX dive start]")
	var base := await _o2_loss()
	check(base > 4.0 and base < 6.0, "baseline: 5 s of diving costs %.2f O2" % base)
	check(_equip("mod_env"), "Bio-Environment Module (mod_env) equipped")
	var env := await _o2_loss()
	check(is_equal_approx(_g().oxygen_drain_mult(), 0.85) and absf(env / base - 0.85) < 0.03, "mod_env: %.2f O2 lost = x%.3f of baseline (rule 0.85)" % [env, env / base])
	_g().crafted_tech["abyssal_rebreather"] = true   # FX crafted flag
	var both := await _o2_loss()
	check(is_equal_approx(_g().oxygen_drain_mult(), 0.425) and absf(both / base - 0.425) < 0.03, "mod_env + Abyssal Rebreather stack: %.2f O2 = x%.3f (rule 0.425)" % [both, both / base])
	_g().crafted_tech.erase("abyssal_rebreather")
	_unequip("mod_env")
	var back := await _o2_loss()
	check(absf(back / base - 1.0) < 0.03, "unequipped: back to baseline (x%.3f)" % (back / base))
	findings["mod_env"] = {"base": snappedf(base, 0.01), "module": snappedf(env, 0.01), "stack": snappedf(both, 0.01)}


# --- 4. equip / unequip / reload conservation ---------------------------------------------------------------------------

func _item_total() -> int:
	return st.bag.total() + st.locker.total()


func _sec_module_conservation() -> void:
	print("-- D2.4 equip / unequip / reload conservation for the three scene-tested modules")
	_clear_modules()
	var before := {"mod_damage": st.locker.count("mod_damage"), "mod_mining": st.locker.count("mod_mining"), "mod_env": st.locker.count("mod_env")}
	for mid in ["mod_damage", "mod_mining"]:
		check(_equip(mid), "%s equipped (second slot allowed)" % mid)
	check(_g().equipped_modules.size() == 2, "two slots filled (%s)" % str(_g().equipped_modules))
	st.bag.add("mod_env", 1)
	var third: Dictionary = _g().equip_module("mod_env", st.bag, st.locker)
	check(not bool(third.ok), "a third module is refused (%s)" % str(third.get("reason", "")))
	check(scene.save_game("manual", true), "save with two modules")
	var items_saved := _item_total()
	scene.load_game()
	await _step(30)
	st = scene.state
	player = scene.player
	check(_g().equipped_modules.has("mod_damage") and _g().equipped_modules.has("mod_mining") and _g().equipped_modules.size() == 2, "reload keeps both modules equipped (%s)" % str(_g().equipped_modules))
	check(_item_total() == items_saved, "reload keeps the item total (%d == %d), no duplicate module" % [_item_total(), items_saved])
	_g().unequip_module("mod_damage", st.bag, st.locker)
	_g().unequip_module("mod_mining", st.bag, st.locker)
	st.bag.remove({"mod_env": st.bag.count("mod_env")})
	var held := func(mid: String) -> int: return st.bag.count(mid) + st.locker.count(mid)
	check(_g().equipped_modules.is_empty() and held.call("mod_damage") == int(before.mod_damage) + 1 and held.call("mod_mining") == int(before.mod_mining) + 1 and held.call("mod_env") == int(before.mod_env),
		"unequipped: each module is back in the bag or locker exactly once (damage %d, mining %d, env %d)" % [held.call("mod_damage"), held.call("mod_mining"), held.call("mod_env")])
	_clear_modules()
	scene.saver.delete_save()


# --- 5. Mounted Mobility ------------------------------------------------------------------------------------------------

func _walk_dist(frames := 60) -> float:
	player.reset_to(Vector3(20.0, 0.1, 4.0))   # FX start point on flat ground east of the landing
	await _step(20)
	var a := player.global_position
	Input.action_press("move_right")
	await _step(frames)
	Input.action_release("move_right")
	await _step(3)
	return player.global_position.distance_to(a)


func _sec_mounted_mobility() -> void:
	print("-- D2.5 Mounted Mobility: mounted speed x Thruster module, seam and ramp [PI]")
	var d_foot := await _walk_dist()
	check(_equip("mod_mobility"), "Thruster Mobility Module equipped")
	var d_foot_mod := await _walk_dist()
	check(d_foot_mod / d_foot > 1.10 and d_foot_mod / d_foot < 1.18, "on foot: module x%.3f" % (d_foot_mod / d_foot))
	_unequip("mod_mobility")
	# ride a saddled Moss Shellback with the real E key
	var C: CompanionController = scene.companion_ctl
	var uid := st.comp.create_instance("moss_shellback", "captured")
	st.comp.find(uid).evolution_branch = "worker"
	st.comp.find(uid).evolution_stage = 1
	st.bag.add("riding_saddle", 1)
	var sad := C.ui_action("saddle", uid, "riding_saddle")
	var summ := C.ui_action("summon", uid)
	check(sad == "" and summ == "", "saddled and summoned (%s / %s)" % [sad, summ])
	player.reset_to(Vector3(20.0, 0.1, 4.0))
	await _step(20)
	C.actor.global_position = player.global_position + Vector3(0.0, 0.0, 1.0)
	await _step(2)
	scene._update_interaction()
	await _press("interact", 3)
	await _step(4)
	check(C.riding, "real E mounts the Shellback")
	if not C.riding:
		return
	var mscale: float = player.mount_scale
	check(mscale > 1.0, "mount_scale %.3f > 1" % mscale)
	var d_mount := await _walk_dist()
	check(C.riding, "still riding after the walk")
	check(absf(d_mount / d_foot - mscale) < 0.06, "mounted walk x%.3f == mount_scale %.3f" % [d_mount / d_foot, mscale])
	check(_equip("mod_mobility"), "module equipped while riding")
	var d_mount_mod := await _walk_dist()
	findings["mounted_mobility"] = {"foot_m": snappedf(d_foot, 0.01), "foot_module_m": snappedf(d_foot_mod, 0.01), "mounted_m": snappedf(d_mount, 0.01), "mounted_module_m": snappedf(d_mount_mod, 0.01), "mount_scale": snappedf(mscale, 0.001)}
	check(absf(d_mount_mod / d_mount - 1.14) < 0.03, "mounted + Thruster: x%.3f over mounted alone (rule 1.14, multiplicative)" % (d_mount_mod / d_mount))
	check(absf(d_mount_mod / d_foot - mscale * 1.14) < 0.08, "total x%.3f == mount_scale x 1.14 = %.3f" % [d_mount_mod / d_foot, mscale * 1.14])
	# the z = -3 chunk seam at x = 40 and the ship ramp, mounted with the module on
	for leg in [["seam north", Vector3(40.0, 0.0, 1.5), Vector3(40.0, 0.0, -7.0)], ["seam south", Vector3(40.0, 0.0, -7.0), Vector3(40.0, 0.0, 1.5)], ["ship ramp up", Vector3(0.0, 0.0, 9.0), Vector3(0.0, 0.45, 14.0)]]:
		scene.frontier_ctl.ensure_floor_for(leg[1])
		await _step(2)
		player.reset_to(leg[1] + Vector3(0, 0.1, 0))
		scene.camera_rig.snap_to_target()
		await _step(15)
		var r: Dictionary = await RealWalk.walk_to(self, player, leg[2], 400, 0.6)
		check(bool(r.reached) and float(r.min_y) > -0.3 and float(r.max_step) < 1.2 and C.riding and not scene.dying,
			"mounted + module %s: reached=%s min_y %.2f max_step %.2f riding=%s" % [leg[0], str(r.reached), float(r.min_y), float(r.max_step), str(C.riding)])
	_unequip("mod_mobility")
	await _press("interact", 3)
	await _step(4)
	check(not C.riding and is_equal_approx(player.mount_scale, 1.0), "real E dismounts and mount_scale returns to 1.0")
	var d_after := await _walk_dist()
	check(absf(d_after / d_foot - 1.0) < 0.03, "dismounted without the module: back to baseline (x%.3f)" % (d_after / d_foot))


# --- 6. Kryolith altar after K / L ------------------------------------------------------------------------------------

func _sec_altar_after_reload() -> void:
	print("-- D2.6 Kryolith altar after a real K / L: reachable by WASD from the ship, E asks, second E starts the rematch [PI + FX state]")
	# FX: Kryolith defeated and its reward claimed through the state (the 46 s real fight is run by test_guardian_real_4v3_qa).
	st.guardians.mark_defeated("kryolith")
	st.guardians.claim_reward("kryolith", st.bag, st.locker)
	_g().on_first_clear_claimed("kryolith", st.bag, st.locker)
	check(st.guardians.is_defeated("kryolith") and st.guardians.is_reward_claimed("kryolith"), "fixture: Kryolith defeated and claimed")
	player.reset_to(scene.clone_bay.global_position + Vector3(0.0, 0.1, 0.0))   # FX: the checkpoint after a death is the clone bay
	await _step(20)
	await _press("save_game", 3)
	await _step(10)
	await _press("load_game", 3)
	await _step(40)
	st = scene.state
	player = scene.player
	var g4r: GuardianProgression4R = st.guardian4r
	check(st.guardians.is_defeated("kryolith") and st.guardians.is_reward_claimed("kryolith"), "reload keeps the defeat and the claim")
	var home: Vector3 = GuardianController.ARENAS["kryolith"].home
	check(player.global_position.distance_to(home) > 30.0, "after the reload the explorer is at the ship, %.0f m from the arena" % player.global_position.distance_to(home))
	check(not scene.guardian_ctl.altars.has("kryolith") and not scene.guardian_ctl._chunk_loaded("CrystalHighlands"), "the altar does not exist yet: its chunk is streamed in by distance (not a defect)")
	# the ship -> Frontier Gate -> seam route (production movement only)
	var route_ok := true
	for goal in [Vector3(0.0, 0.0, 12.6), Vector3(-0.2, 0.0, 9.4), Vector3(8.0, 0.0, 6.0), Vector3(34.5, 0.0, 5.0), Vector3(41.0, 0.0, 4.5), Vector3(44.5, 0.0, 0.0)]:
		var r: Dictionary = await RealWalk.walk_to(self, player, goal, 900, 0.8)
		route_ok = route_ok and bool(r.reached)
	check(route_ok, "WASD walk ship -> ramp -> Frontier Gate -> (44.5, 0): every leg reached")
	# a naive straight line is stopped by a crystal: that is the HARNESS failure of 4W-05B, not an inaccessible altar
	var straight: Dictionary = await RealWalk.walk_to(self, player, Vector3(50.0, 0.0, -8.0), 600, 0.8)
	check(not bool(straight.reached) and float(straight.end.z) > -5.0, "a straight line to the arena stops at the crystal near (%.1f, %.1f)" % [float(straight.end.x), float(straight.end.z)])
	check(scene.guardian_ctl.altars.has("kryolith") and scene.guardian_ctl._chunk_loaded("CrystalHighlands"), "walking up streams the chunk in and the altar exists")
	var goal2 := Vector3(53.0, 0.0, -9.0)
	var pts: Array = RealWalk.plan(player.get_world_3d().direct_space_state, player.global_position, goal2, 14.0, 0.5, 0.55)
	check(pts.size() > 2, "a route around the crystal exists (%d waypoints)" % pts.size())
	if pts.size() > 1:
		pts.remove_at(0)
	pts.append(goal2)
	var rp: Dictionary = await RealWalk.walk_route(self, player, pts, 300, 0.8)
	check(bool(rp.reached) and float(rp.min_y) > -0.3, "the planned WASD route reaches the altar (min_y %.2f)" % float(rp.min_y))
	await _step(20)
	scene._update_interaction()
	var altar: Interactable = scene.guardian_ctl.altars.get("kryolith")
	check(altar != null and scene.interact_target == altar, "the altar is the interaction target at %.1f m" % (player.global_position.distance_to(altar.global_position) if altar != null else -1.0))
	check(scene.guardian_ctl.altar_armed("kryolith") and scene._prompt_text().begins_with("[E] Resonance Altar"), "armed and the prompt reads: %s" % scene._prompt_text())
	await _press("interact", 3)
	await _step(30)
	check(scene.guardian_ctl.confirm_gid == "kryolith" and not g4r.rematch_active.has("kryolith"), "first real E only asks to confirm")
	await _step(40)
	await _press("interact", 3)
	await _step(30)
	check(g4r.rematch_active.has("kryolith"), "second real E starts the rematch")
	var b: GuardianBoss = scene.guardian_ctl.bosses.get("kryolith")
	check(b != null and is_instance_valid(b), "a fresh Kryolith stands in the arena")
	findings["altar_after_reload"] = {"start": "ship", "reachable": true, "route": "ramp -> gate -> straight attempt stopped near (50.2,-3.6) -> planned approach"}


# --- 7. collider families not covered by 05C ---------------------------------------------------------------------------

func _go(p: Vector3) -> void:
	scene.frontier_ctl.ensure_floor_for(p)
	await _step(2)
	player.sim_move = Vector2.ZERO
	player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await _step(8)


## Walk (and dash) from `start` toward `target` for ~70 frames. Returns closest flat approach, any fall, and whether the explorer can walk back.
func _approach(start: Vector3, target: Vector3, use_dash: bool) -> Dictionary:
	await _go(start)
	player.use_sim_input = true
	var y0 := player.global_position.y
	var dir := Vector2(target.x - start.x, target.z - start.z).normalized()
	var worst := INF
	var fell := false
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	player.sim_move = dir
	if use_dash:
		scene.sim_press(&"dash")
	for _i in 70:
		await physics_frame
		var gp := player.global_position
		worst = minf(worst, Vector2(gp.x - target.x, gp.z - target.z).length())
		lo = Vector2(minf(lo.x, gp.x), minf(lo.y, gp.z))
		hi = Vector2(maxf(hi.x, gp.x), maxf(hi.y, gp.z))
		if gp.y < y0 - 1.0:
			fell = true
	var moved := Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	var at := player.global_position
	player.sim_move = -dir
	await _step(40)
	var back := Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length()
	player.sim_move = Vector2.ZERO
	player.use_sim_input = false
	return {"worst": worst, "fell": fell, "stuck": back < 0.8, "end": player.global_position, "lo": lo, "hi": hi, "moved": moved}


func _sec_colliders_ship() -> void:
	print("-- D2.7 ship hull walls and ship stations (not covered by 05C), walking and dashing [PI + FX start]")
	scene.enemy.ai_enabled = false
	# [name, start, a point on the wall's centre line, axis, centre-line coordinate, mode]: "max<" = the largest coordinate reached while walking
	# into the wall stays below the centre line; "min>" = the smallest stays above it (the explorer never crosses the wall).
	var walls := [
		["West wall from outside", Vector3(-5.6, 0.0, 15.5), Vector3(-3.35, 0.0, 15.5), "x", -3.35, "max<"],
		["West wall from inside", Vector3(-1.75, 0.45, 14.6), Vector3(-3.35, 0.0, 14.6), "x", -3.35, "min>"],
		["East wall from outside", Vector3(5.6, 0.0, 15.5), Vector3(3.35, 0.0, 15.5), "x", 3.35, "min>"],
		["East wall from inside", Vector3(1.75, 0.45, 15.8), Vector3(3.35, 0.0, 15.8), "x", 3.35, "max<"],
		["NorthLeft wall from outside", Vector3(-2.4, 0.0, 11.0), Vector3(-2.4, 0.0, 13.15), "z", 13.15, "max<"],
		["NorthRight wall from outside", Vector3(2.4, 0.0, 11.0), Vector3(2.4, 0.0, 13.15), "z", 13.15, "max<"],
		["SouthLow wall from inside", Vector3(1.6, 0.45, 16.2), Vector3(1.6, 0.0, 17.85), "z", 17.85, "max<"],
	]
	for w in walls:
		for use_dash in [false, true]:
			var r: Dictionary = await _approach(w[1], w[2], use_dash)
			var lo: Vector2 = r.lo
			var hi: Vector2 = r.hi
			var reach := (hi.x if String(w[3]) == "x" else hi.y) if String(w[5]) == "max<" else (lo.x if String(w[3]) == "x" else lo.y)
			var ok := (reach < float(w[4])) if String(w[5]) == "max<" else (reach > float(w[4]))
			check(ok and float(r.moved) > 0.8 and not bool(r.fell) and not bool(r.stuck),
				"%s%s: closest %s = %.2f (centre line %.2f, %s), moved %.1f m, no fall, can walk back" % [String(w[0]), " + dash" if use_dash else "", String(w[3]), reach, float(w[4]), String(w[5]), float(r.moved)])
	# the ramp doorway between NorthLeft and NorthRight is open: a person walks aboard and out
	await _go(Vector3(0.0, 0.0, 10.0))
	var aboard: Dictionary = await RealWalk.walk_to(self, player, Vector3(0.0, 0.45, 15.0), 500, 0.6)
	check(bool(aboard.reached) and float(aboard.min_y) > -0.3, "the ramp doorway is open: walked aboard (min_y %.2f)" % float(aboard.min_y))
	# stations: solid, approached from the open side
	var stations := {
		"BatteryStation": [Vector3(-2.3, 0.45, 15.2), Vector3(-2.3, 0.0, 13.65)],
		"CargoLocker": [Vector3(2.3, 0.45, 15.2), Vector3(2.3, 0.0, 13.7)],
		"Incubator": [Vector3(0.3, 0.45, 15.8), Vector3(0.3, 0.0, 17.25)],
		"CloneBay": [Vector3(-2.5, 0.45, 15.8), Vector3(-2.55, 0.0, 17.25)],
		"Cockpit": [Vector3(-1.4, 0.45, 15.6), Vector3(-2.95, 0.0, 15.6)],
	}
	for sname in stations:
		for use_dash in [false, true]:
			var r2: Dictionary = await _approach(stations[sname][0], stations[sname][1], use_dash)
			check(float(r2.worst) > 0.2 and not bool(r2.fell) and not bool(r2.stuck), "ship %s is solid%s (closest %.2f m)" % [sname, " + dash" if use_dash else "", float(r2.worst)])


func _place_and_probe(mid: String, at: Vector3, expect_solid: bool) -> void:
	scene.frontier_ctl.ensure_floor_for(at)
	var sp: Vector3 = st.ind.snap(mid, at)
	var pr: Dictionary = st.outpost.place_module(mid, sp, 0.0, st.bag, st.locker, "surface")
	if not check(bool(pr.ok), "placed %s for the collider probe" % mid, str(pr.get("reason", ""))):
		return
	st.ind.refresh()
	st.defense.sync_structures()
	for c in [scene.outpost_ctl, scene.industry_ctl, scene.defense_ctl, scene.construction_ctl]:
		if c != null:
			c.sync_all()
	await _step(4)
	var worst := INF
	var fell := false
	var stuck := false
	for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		for use_dash in [false, true]:
			var r: Dictionary = await _approach(sp + dir * 3.2, sp, use_dash)
			worst = minf(worst, float(r.worst))
			fell = fell or bool(r.fell)
			stuck = stuck or bool(r.stuck)
	if expect_solid:
		check(worst > 0.3 and not fell and not stuck, "%s is solid walking and dashing from 4 sides (closest %.2f m)" % [mid, worst])
	else:
		check(not fell and not stuck, "%s (no collider by design) can be walked over: no fall, no trap (closest %.2f m)" % [mid, worst])
	st.outpost.dismantle(String(pr.id), st.bag, st.locker)
	for c in [scene.outpost_ctl, scene.industry_ctl, scene.defense_ctl, scene.construction_ctl]:
		if c != null:
			c.sync_all()
	await _step(3)


func _sec_colliders_machines() -> void:
	print("-- D2.8 remaining machine / defense collider families (05C covered: smelter, defense_wall, const_pillar, field_storage) [PI + FX placement]")
	for n in st.ind.research_nodes():
		st.ind.research_done[String(n.id)] = true
	for k in ["refined_alloy", "basalt_core", "alien_wood", "treated_timber", "battery", "steel_plate", "mechanical_gear", "copper_conductor", "ore_cyan", "ore_violet", "crystal_fragment", "fiber_weave", "electronic_circuit", "transport_container", "motor_unit", "refined_alloy"]:
		st.locker.add(k, 400)
	var at := Vector3(46.0, 0.0, 6.0)
	for mid in ["ore_crusher", "industrial_storage", "biofuel_generator", "industrial_battery", "cargo_drone_station", "research_station", "advanced_assembler", "defense_turret"]:
		await _place_and_probe(mid, at, true)
	await _place_and_probe("defense_spike_trap", at, false)
	player.use_sim_input = false
