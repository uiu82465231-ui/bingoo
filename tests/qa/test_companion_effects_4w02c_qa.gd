extends SceneTree
## Phase 4W-02C scene checks: both Guardian companion items through real companion combat in the main scene (the actor's
## own attack and contact-damage ticks), a Guardian target, peaceful and dead targets, a downed companion, a cave round
## trip, diving, and the game's own save and load. FIXTURES: creatures are placed beside the explorer, the companion is
## created directly and kept healthy between contact hits, materials and attunement are given. Writes only under
## user://test_saves/.
##   godot --headless --path . --fixed-fps 60 -s res://tests/qa/test_companion_effects_4w02c_qa.gd

const SAVE_PATH := "user://test_saves/companion_effects_4w02c_qa.json"
const OPEN := Vector3(1.0, 0.0, 9.0)

var passed := 0
var failed := 0
var scene: ForestLanding
var _n := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	_run()


func _step(n := 4) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _cc() -> CompanionController:
	return scene.companion_ctl


func _cs() -> CompanionState:
	return scene.state.comp


func _craft(rid: String) -> void:
	var st: GameState1B = scene.state
	var def: Dictionary = st.guardian4r.recipe_def(rid)
	st.guardian4r.attuned[String(def.guardian)] = true
	for iid in def.cost:
		st.locker.add(String(iid), int(def.cost[iid]))
	check(bool(st.guardian4r.craft_guardian_item(rid, st.bag, st.locker).ok), "craft %s in the live scene" % rid)


func _wild(sid: String, pos: Vector3, hp: int) -> WildlifeBody:
	_n += 1
	var w := WildlifeBody.new()
	w.name = "QaWild%d" % _n
	w.stable_loot_id = "loot_qa4w02c_%d" % _n
	w.configure(sid, _cs().reg.display_name(sid), hp, 0.6, 1.1, 0.55)
	w.position = pos
	scene.add_child(w)
	return w


func _lock(w: Node3D) -> void:
	scene.player.click_orders.lock_target(w)
	scene.player.sim_aim_point = w.global_position + Vector3.UP * 0.6
	await _step(2)


## Let the companion fight `foe` for `hits` attacks. Returns the damage the target took.
func _attack_hits(foe: WildlifeBody, hits: int) -> int:
	var h0 := _cc().hits
	var hp0 := foe.hp
	for _i in 6000:
		var c := _cs().find(_cs().active_uid)
		c.health = _cs().max_health(c)
		c.stamina = 0                      # no skills: every hit is the plain attack
		await _step(1)
		if _cc().hits - h0 >= hits:
			break
	check(_cc().hits - h0 == hits, "%d companion attacks landed" % (_cc().hits - h0))
	return hp0 - foe.hp


## Let a hostile creature beside the companion hit it `hits` times. Returns the health lost.
func _contact_hits(foe: WildlifeBody, uid: String, hits: int) -> int:
	var lost := 0
	var seen := _cc().hits_taken
	var c := _cs().find(uid)
	c.health = _cs().max_health(c)
	var last := int(c.health)
	var got := 0
	for _i in 6000:
		foe.global_position = _cc().actor.global_position + Vector3(0.8, 0, 0)
		await _step(1)
		if _cc().hits_taken > seen:
			seen = _cc().hits_taken
			got += 1
			lost += last - int(c.health)
			c.health = _cs().max_health(c)
		last = int(c.health)
		if got >= hits:
			break
	check(got == hits, "%d contact hits arrived" % got)
	return lost


## Capacity expected with the harness, at the companion's current level.
func _cap(c: Dictionary) -> int:
	return int(round(_cs()._grow(c, float(_cs().reg.tune("stamina_max", 100)), "stamina", "stamina") * 1.25))


func _run() -> void:
	print("=== STARLiT Phase 4W-02C companion effects scene QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	scene.enemy_ai_enabled = false
	scene.hide_os_cursor = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.saver.delete_save()
	var st: GameState1B = scene.state
	st.location = "field"
	st.locker.slots = 400
	scene.player.use_sim_input = true
	scene.player.use_sim_aim = true
	scene.player.reset_to(OPEN + Vector3(0, 0.1, 3.0))

	var uid := _cs().create_instance("moss_shellback", "captured")
	var c := _cs().find(uid)
	c.hunger = 100
	c.health = _cs().max_health(c)
	check(_cs().set_active(uid, false) == "", "moss shellback is out")
	await _step(30)
	_cc().mode = "assist"
	var atk := _cs().attack(c)

	# --- damage through the actor's own attack tick ---
	var foe := _wild("cave_stalker", scene.player.global_position + Vector3(2.0, 0, -1.0), 500)
	await _lock(foe)
	var base := await _attack_hits(foe, 10)
	check(base == atk * 10, "without the harness 10 attacks do %d (got %d)" % [atk * 10, base])
	_craft("companion_bio_harness")
	var boosted := await _attack_hits(foe, 10)
	check(boosted == atk * 13, "with the harness 10 attacks do %d (got %d)" % [atk * 13, boosted])
	check(_cs().stamina_max(c) == _cap(c), "stamina capacity %d (+25 %%) in the live scene" % _cs().stamina_max(c))

	# --- contact damage through the actor's own hurt tick ---
	var raw := int(_cs().reg.species("cave_stalker").base_attack)
	var post := maxi(1, raw - _cs().defense(c) / 2)
	scene.player.click_orders.clear_target()
	_cc().mode = "passive"
	var taken := await _contact_hits(foe, uid, 5)
	check(taken == post * 5, "without the suit 5 hits take %d (got %d)" % [post * 5, taken])
	_craft("pressure_companion_gear")
	taken = await _contact_hits(foe, uid, 5)
	check(taken == (post * 5 * 80 + 99) / 100, "with the suit 5 hits take %d (got %d)" % [(post * 5 * 80 + 99) / 100, taken])
	foe.queue_free()
	await _step(4)

	# --- targets that must be left alone ---
	_cc().mode = "assist"
	var calm := _wild("wetland_moth", scene.player.global_position + Vector3(2.0, 0, 0), 4)
	await _lock(calm)
	var h0 := _cc().hits
	await _step(200)
	check(calm.hp == 4 and _cc().hits == h0, "a docile creature only locked is not attacked")
	calm.queue_free()
	var kills := _cc().kills
	var weak := _wild("cave_stalker", scene.player.global_position + Vector3(1.5, 0, -1.0), 1)
	await _lock(weak)
	for _i in 900:
		await _step(1)
		if not weak.is_alive():
			break
	h0 = _cc().hits
	var loot: int = st.res4j.to_dict().hash()
	await _step(200)
	check(not weak.is_alive() and _cc().kills == kills + 1 and _cc().hits == h0 and st.res4j.to_dict().hash() == loot,
		"a dead target is counted once, never hit or looted again")

	var gone := _wild("cave_stalker", scene.player.global_position + Vector3(2.0, 0, -1.0), 500)
	await _lock(gone)
	h0 = _cc().hits
	for _i in 900:
		await _step(1)
		if _cc().hits > h0:
			break
	var engaged := _cc().hits > h0
	gone.get_parent().remove_child(gone)
	gone.free()
	h0 = _cc().hits
	await _step(200)
	check(engaged and _cc().hits == h0, "a target unloaded mid-fight is dropped: no further hits")
	scene.player.click_orders.clear_target()

	# --- downed companion ---
	var target := _wild("cave_stalker", scene.player.global_position + Vector3(2.0, 0, -1.0), 500)
	_cs().damage(uid, 9999)
	await _lock(target)
	h0 = _cc().hits
	await _step(200)
	check(String(c.active_status) == CompanionState.STATUS_DOWNED and target.hp == 500 and _cc().hits == h0, "downed: no attacks")
	target.queue_free()
	scene.player.click_orders.clear_target()
	check(_cs().revive(uid) == "" and _cs().set_active(uid, false) == "", "revived and out again")
	await _step(30)

	# --- Guardian target ---
	c.health = _cs().max_health(c)
	scene.player.reset_to(Vector3(-12.0, 0.3, -7.0))
	var boss: GuardianBoss = null
	for _k in 240:
		await _step(1)
		boss = scene.guardian_ctl.bosses.get("vespara")
		if boss != null:
			break
		if _k % 10 == 0:
			scene.guardian_ctl.apply_world()
	check(boss != null, "Vespara is present")
	if boss != null:
		scene.player.reset_to(boss.global_position + Vector3(0, 0.3, 3.0))
		await _step(30)
		_cc().mode = "assist"
		await _lock(boss)
		var dmgs: Array = []
		var last := _cc().hits
		for _i in 3000:
			boss._gap = 999.0
			c.health = _cs().max_health(c)
			c.stamina = 0
			scene.player.hp = scene.player.max_hp
			await _step(1)
			if _cc().hits > last:
				last = _cc().hits
				dmgs.append(float(boss.last_hit.raw))
				if dmgs.size() >= 10:
					break
		var total := 0.0
		for d in dmgs:
			total += float(d)
		check(dmgs.size() == 10 and absf(total - atk * 13.0) <= 1.0 and boss.hp < boss.max_hp,
			"Guardian takes the boosted attacks once each: raw %s" % str(dmgs))
		scene.player.click_orders.clear_target()

	# --- cave round trip and diving ---
	scene.player.reset_to(OPEN + Vector3(0, 0.1, 3.0))
	await _step(30)
	check(scene.cave_ctl.enter_cave(), "entered cave L-1")
	await _step(30)
	c = _cs().find(uid)
	check(_cs().active_uid == uid and _cs().stamina_max(_cs().find(uid)) == _cap(_cs().find(uid)) and _cc().actor != null, "underground: same companion, same capacity")
	check(scene.cave_ctl.exit_cave(), "left the cave")
	await _step(30)
	scene.player.diving = true
	st.uw.diving = true
	check(_cs().outgoing_damage(uid, 10) == 13, "diving: the unlocks are not tied to a place")
	scene.player.diving = false
	st.uw.diving = false

	# --- the game's own save and load ---
	await _step(8)
	c = _cs().find(uid)
	var full := _cap(c)
	c.stamina = full
	scene._sync_player_into_state()
	check(scene.saver.save(scene.state), "save with both items")
	for pass_no in 2:
		scene.load_game()
		c = _cs().find(uid)
		check(_cs().active_uid == uid and _cs().stamina_max(c) == full and int(c.stamina) == full,
			"load %d: companion out, stamina %d/%d" % [pass_no + 1, int(c.stamina), full])
		var sum := 0
		for i in 10:
			sum += _cs().outgoing_damage(uid, 10)
		check(sum == 130, "load %d: harness applied once (10 x 10 -> %d)" % [pass_no + 1, sum])
		check(scene.saver.save(scene.state), "resave after load %d" % (pass_no + 1))

	# --- existing recovery in real play (recorded, not changed here) ---
	c = _cs().find(uid)
	c.stamina = 50
	await _step(600)
	print("  NOTE: stamina after 600 live frames (10 s) from 50: %d" % int(_cs().find(uid).stamina))
	scene.saver.delete_save()
	print("COMPANION EFFECTS 4W-02C QA RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
