extends SceneTree
## Phase 4W-02E in the main scene, on real physics frames: morale decay and recovery, a paused tree, and the Abyssal
## Companion Suit through a real dive and surface. FIXTURES: creatures are created directly, materials and attunement
## are granted, the explorer is placed at the wetlands pool. Writes only under user://test_saves/.
##   godot --headless --path . --fixed-fps 60 -s res://tests/qa/test_companion_integrity_4w02e_qa.gd

const SAVE_PATH := "user://test_saves/companion_integrity_4w02e_qa.json"
const POOL := Vector3(51.8, 0.1, -23.2)

var passed := 0
var failed := 0
var scene: ForestLanding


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


func _beast(sid: String, hunger: int, morale: int) -> String:
	var cs := scene.state.comp
	var uid := cs.create_instance(sid, "captured")
	var c := cs.find(uid)
	c.active_status = CompanionState.STATUS_RESTING
	c.hunger = hunger
	c.morale = morale
	c.health = cs.max_health(c)
	return uid


func _morale(uid: String) -> int:
	return int(scene.state.comp.find(uid).morale)


func _run() -> void:
	print("=== STARLiT Phase 4W-02E companion integrity scene QA ===")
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
	scene.state.location = "field"
	scene.state.locker.slots = 400
	if scene.menu_ui.is_open:
		scene.menu_ui.close()
	await _step(8)

	await _morale_live()
	await _suit_dive()

	scene.saver.delete_save()
	print("COMPANION INTEGRITY 4W-02E QA RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _morale_live() -> void:
	var starving := _beast("moss_shellback", 0, 60)
	var fed := _beast("moss_shellback", 100, 20)
	await _step(600)
	check(_morale(starving) == 59, "10 s of real frames: starving 60 -> %d" % _morale(starving))
	check(_morale(fed) == 22, "10 s of real frames: fed and resting 20 -> %d" % _morale(fed))
	var held := [_morale(starving), _morale(fed)]
	paused = true
	await _step(1200)
	check([_morale(starving), _morale(fed)] == held, "a paused tree changes nothing: %s" % str([_morale(starving), _morale(fed)]))
	paused = false
	await _step(600)
	check(_morale(starving) == 58 and _morale(fed) == 24, "after unpausing it continues: %d / %d" % [_morale(starving), _morale(fed)])


func _suit_dive() -> void:
	var cs := scene.state.comp
	var g4r := scene.state.guardian4r
	var uid := _beast("pale_shellback", 100, 60)
	var c := cs.find(uid)
	scene.player.reset_to(POOL)
	await _step(20)
	check(cs.set_active(uid, false) == "", "pale shellback is out on the bank")
	await _step(30)
	scene.companion_ctl.mode = "passive"
	check(scene.toggle_dive() and scene.player.diving, "real dive at the wetlands pool")
	await _step(60)
	check(scene.companion_ctl.waiting_reason != "", "without the suit it waits: %s" % scene.companion_ctl.waiting_reason)
	var def: Dictionary = g4r.recipe_def("pressure_companion_gear")
	g4r.attuned[String(def.guardian)] = true
	for iid in def.cost:
		scene.state.locker.add(String(iid), int(def.cost[iid]))
	check(bool(g4r.craft_guardian_item("pressure_companion_gear", scene.state.bag, scene.state.locker).ok), "craft the Abyssal Companion Suit")
	await _step(60)
	check(scene.companion_ctl.waiting_reason == "" and scene.companion_ctl.actor != null and scene.companion_ctl.actor.visible,
		"with the suit it follows underwater")
	check(scene.toggle_dive() and not scene.player.diving, "surface")
	await _step(60)
	check(scene.companion_ctl.waiting_reason == "" and cs.active_uid == uid and String(c.active_status) == "active", "still out on land")
