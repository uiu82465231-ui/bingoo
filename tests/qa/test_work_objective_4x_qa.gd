extends SceneTree
## STARLiT 4X-fix P2 · the "Now try Work at the pet pad" objective ends once Work is selected, also after save + reload; the other
## objectives and the Opening Sequence are not disturbed. Real E presses at the pad.
##   godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_work_objective_4x_qa.gd
const MIN_CHECKS := 16
const SAVE := "user://test_saves/work_objective_4x.json"
var passed := 0
var failed := 0
var scene: ForestLanding


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: " + msg)
	else:
		failed += 1
		print("  FAIL: " + msg)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func _at_pad() -> void:
	var pad: Vector3 = scene.pet_pad.global_position
	scene.player.reset_to(pad + Vector3(0, 0.05, 0.9))
	scene.player.sim_aim_point = pad
	await _frames(30)


func _press_e() -> void:
	scene.sim_press(&"interact")
	await _frames(20)


func _run() -> void:
	InputSetup.ensure_actions()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE).delete_save()
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _frames(20)
	scene.player.use_sim_input = true
	scene.player.use_sim_aim = true
	var st: GameState1B = scene.state
	await _at_pad()
	check(scene._objective_text() == "Set Lumen at the pet pad: Follow or Work", "fresh game: the first objective asks for a role")
	await _press_e()
	check(st.pet_role() == "follow" and scene._objective_text().begins_with("Head north for violet ore (Lumen: Follow"), "Follow selected: objective -> head north")
	await _press_e()
	check(st.pet_role() == "work" and scene._objective_text() == "Head north for violet ore (Lumen: Work)", "Work selected first: objective -> head north (Lumen: Work)")
	scene.save_game("manual")
	scene.load_game()
	st = scene.state
	await _frames(30)
	check(st.pet_role() == "work" and scene._objective_text() == "Head north for violet ore (Lumen: Work)", "...and the same after save + reload")

	# The demo's second step: a Follow trip is done, the game asks for Work.
	st.assign_role("follow", true)
	st.trips.append({"role": "follow", "routes": [], "violet": 1, "duration_ms": 60000})
	st.trip = {"active": false, "role": "", "started_ms": 0, "routes": []}
	await _at_pad()
	check(scene._objective_text() == "Trip 1 done with Follow. Now try Work at the pet pad", "Follow trip done, still on Follow: the objective asks for Work")
	await _press_e()
	check(st.pet_role() == "work", "E at the pad selects Work")
	check(scene._objective_text() == "Head north for violet ore (Lumen: Work)", "Work selected: the pad instruction is gone (%s)" % scene._objective_text())
	check(not scene._objective_text().contains("Now try Work"), "no 'Now try Work' left on screen")
	await _frames(300)
	check(scene._objective_text() == "Head north for violet ore (Lumen: Work)", "still correct 5 s later")
	scene.save_game("manual")
	scene.load_game()
	st = scene.state
	await _frames(30)
	check(st.pet_role() == "work" and st.trips.size() == 1, "reload: Work role and the finished Follow trip are kept")
	check(scene._objective_text() == "Head north for violet ore (Lumen: Work)", "reload: the objective is still the trip, not the pad instruction (%s)" % scene._objective_text())
	# Back to Follow: the step is open again (Work not tried yet).
	await _at_pad()
	await _press_e()
	check(st.pet_role() == "follow" and scene._objective_text() == "Trip 1 done with Follow. Now try Work at the pet pad", "selecting Follow again reopens 'try Work'")
	await _press_e()
	check(st.pet_role() == "work", "and Work again closes it")
	# Leaving the ship starts the Work trip: the in-field objective takes over, then the Work trip completes the demo step.
	scene.player.reset_to(Vector3(0, 0.05, 8.0))
	await _frames(60)
	check(st.trip.active and st.trip.role == "work" and scene._objective_text() == "Find violet ore in the north clearing", "leaving with Work: the field objective takes over")
	st.bag.add("ore_violet", 1)
	scene.player.reset_to(Vector3(0, 0.45, 15.0))
	st.set_location("ship")
	st.deposit()
	check(st.trips.size() == 2 and st.demo_complete(), "the Work trip counts: both roles tried")
	check(st.objective().begins_with("Demo complete"), "after both roles the demo-complete objective shows (%s)" % st.objective())
	check(passed >= MIN_CHECKS, "all checks ran (%d)" % passed)
	scene.queue_free()
	SaveService.new(SAVE).delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
