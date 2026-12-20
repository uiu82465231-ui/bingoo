extends SceneTree
## STARLiT Phase 4W-05E E3 · Core / progression integrity when the explorer goes down at 1 HP right after a Guardian victory.
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_guardian_aftermath_4w05e_qa.gd
## FIXTURES (labelled): the Guardian defeat + claim are applied through the shipped state API (the real fights are covered by
## test_guardian_real_4v3_qa), HP is set to 1, the lethal hit goes through the real Player.take_hit -> downed -> death path.

const SAVE_PATH := "user://test_saves/guardian_aftermath_4w05e_qa.json"
const MIN_CHECKS := 20
var passed := 0
var failed := 0
var failures := PackedStringArray()
var scene: ForestLanding
var st: GameState1B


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


func _total(item: String) -> int:
	var n: int = st.bag.count(item) + st.locker.count(item)
	if st.beacon != null:
		for s in st.beacon.loot:
			if String(s.item_id) == item:
				n += int(s.count)
	return n


func _snapshot() -> Dictionary:
	var g4r: GuardianProgression4R = st.guardian4r
	return {"defeated": GuardianState.GUARDIAN_IDS.filter(func(g): return st.guardians.is_defeated(g)),
		"claimed": GuardianState.GUARDIAN_IDS.filter(func(g): return st.guardians.is_reward_claimed(g)),
		"cores": st.guardians.cores.duplicate(), "attuned": g4r.attuned.duplicate(), "first_loot": g4r.first_loot_claimed.duplicate(),
		"rev": g4r.rev}


func _make() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE_PATH).delete_save()
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE_PATH
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step(15)
	st = scene.state


func _run() -> void:
	print("=== STARLiT Phase 4W-05E E3 Guardian aftermath integrity QA ===")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	await _make()
	await _sec_claimed()
	await _sec_unclaimed()
	check(passed >= MIN_CHECKS, "all sections ran (%d passed, at least %d expected)" % [passed, MIN_CHECKS])
	scene.queue_free()
	await _step(2)
	SaveService.new(SAVE_PATH).delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	for f in failures:
		print("  FAIL-DETAIL: " + f)
	quit(1 if failed > 0 else 0)


func _die_at_one_hp() -> void:
	scene.player.hp = 1   # FIXTURE: the explorer limps away from the arena
	st.hp = 1
	scene.player.take_hit(3, scene.player.global_position + Vector3(1, 0, 0))
	await _step(5)
	check(scene.dying, "a lethal hit at 1 HP starts the down / death sequence")
	await _step(150)
	check(not scene.dying and st.location == "ship", "revived at the Clone Bay (location %s)" % st.location)


func _sec_claimed() -> void:
	print("-- E3.A Kryolith defeated AND claimed, then death at 1 HP")
	st.guardians.mark_defeated("kryolith")
	st.guardians.claim_reward("kryolith", st.bag, st.locker)
	st.guardian4r.on_first_clear_claimed("kryolith", st.bag, st.locker)
	var before := _snapshot()
	var mats := {}
	for item in ["guardian_core_kryolith", "crystal_shard", "kryolith_shard", "kryolith_core_fragment"]:
		mats[item] = _total(item)
	var all_before := {}
	for s in st.bag.to_array() + st.locker.to_array():
		all_before[String(s.item_id)] = int(all_before.get(String(s.item_id), 0)) + int(s.count)
	check(st.guardians.is_defeated("kryolith") and st.guardians.is_reward_claimed("kryolith") and st.guardians.cores.size() == 1, "fixture: defeated, claimed, 1 Core in the progression slots", str(before))
	await _die_at_one_hp()
	var after := _snapshot()
	check(after.defeated == before.defeated and after.claimed == before.claimed, "defeat and claim survive the death", str(after))
	check(after.cores == before.cores and after.cores.size() == 1, "the unique Core is still exactly once in the progression slots (%s)" % str(after.cores))
	check(after.attuned == before.attuned and after.first_loot == before.first_loot, "attunement and the first-clear flag are unchanged")
	var all_after := {}
	for s in st.bag.to_array() + st.locker.to_array():
		all_after[String(s.item_id)] = int(all_after.get(String(s.item_id), 0)) + int(s.count)
	if st.beacon != null:
		for s in st.beacon.loot:
			all_after[String(s.item_id)] = int(all_after.get(String(s.item_id), 0)) + int(s.count)
	check(all_after == all_before, "every item is conserved across bag + locker + Recovery Beacon (nothing lost, nothing duplicated)", "%s vs %s" % [str(all_before), str(all_after)])
	check(st.guardian4r.can_start_rematch("kryolith").ok, "Rematch is still available at the altar after the death")
	# the claim cannot be taken twice (no duplicate Core / reward)
	var again: Dictionary = st.guardians.claim_reward("kryolith", st.bag, st.locker)
	check(not bool(again.ok) and st.guardians.cores.size() == 1, "a second claim is refused and the Core is not duplicated")
	# recover the beacon (if any) and reload
	var rec: Dictionary = st.recover_beacon()
	check(st.beacon == null or int(rec.remaining) > 0, "Beacon loot can be recovered (%s)" % str(rec))
	scene.save_game("manual", true)
	scene.load_game()
	await _step(30)
	st = scene.state
	var reloaded := _snapshot()
	check(reloaded.defeated == before.defeated and reloaded.claimed == before.claimed and reloaded.cores == before.cores, "save + reload after the death keeps defeat, claim and Core", str(reloaded))
	check(reloaded.attuned == before.attuned, "reload keeps attunement")


func _sec_unclaimed() -> void:
	print("-- E3.B Vespara defeated but NOT yet claimed, then death at 1 HP")
	st.guardians.mark_defeated("vespara")
	check(st.guardians.is_defeated("vespara") and not st.guardians.is_reward_claimed("vespara"), "fixture: defeated, reward waiting")
	await _die_at_one_hp()
	check(st.guardians.is_defeated("vespara") and not st.guardians.is_reward_claimed("vespara"), "the unclaimed victory is still recorded after the death")
	var cores0: int = st.guardians.cores.size()
	var claim: Dictionary = st.guardians.claim_reward("vespara", st.bag, st.locker)
	check(bool(claim.ok) and st.guardians.cores.size() == cores0 + 1, "the reward can still be claimed once after respawning (Core added once)", str(claim))
	var again: Dictionary = st.guardians.claim_reward("vespara", st.bag, st.locker)
	check(not bool(again.ok) and st.guardians.cores.size() == cores0 + 1, "and only once")
	scene.save_game("manual", true)
	scene.load_game()
	await _step(30)
	st = scene.state
	check(st.guardians.is_reward_claimed("vespara") and st.guardians.cores.size() == cores0 + 1, "reload keeps the claimed Core once")
	check(GuardianState.GUARDIAN_IDS.size() == 3 and st.guardians.is_defeated("kryolith") and st.guardians.is_defeated("vespara") and not st.guardians.is_defeated("neravoss"), "planetary counter reads 2 of 3 (AETHRON not counted)")
