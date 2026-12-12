extends SceneTree
## 4X-fix P2 · does a "Work" objective / hint stay on screen after Lumen is set to Work and after save + reload?
## Prints every text that could carry it: the HUD objective, the Opening Sequence step, the active tip, the pad prompt, the pet label.
##   godot --headless --path . --fixed-fps 60 --script res://tools/qa/repro_work_objective_4x.gd
const SAVE := "user://test_saves/repro_work_objective_4x.json"
var scene: ForestLanding


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func _dump(tag: String) -> void:
	var st: GameState1B = scene.state
	var eq = st.exp4q
	var step := ""
	if eq != null:
		var steps: Array = ExperienceState.OPENING_STEPS
		step = "done" if eq.opening_done else str(steps[clampi(eq.opening_step, 0, steps.size() - 1)].id)
	print("[%s] pet_status=%s role=%s trip_active=%s trips=%d location=%s" % [tag, st.pet_status, st.pet_role(), str(st.trip.active), st.trips.size(), st.location])
	print("      objective     : %s" % scene._objective_text())
	print("      state.objective: %s" % st.objective())
	print("      opening step  : %s   active tip: %s" % [step, (eq.active_tip_text() if eq != null and eq.has_method("active_tip_text") else "-")])
	print("      pad prompt    : %s" % scene._prompt_text())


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
	var pad: Vector3 = scene.pet_pad.global_position
	scene.player.reset_to(pad + Vector3(0, 0.05, 0.9))
	scene.player.sim_aim_point = pad
	await _frames(30)
	_dump("fresh, at the pad")
	scene.sim_press(&"interact")
	await _frames(20)
	_dump("after 1st E (Follow)")
	scene.sim_press(&"interact")
	await _frames(20)
	_dump("after 2nd E (Work)")
	await _frames(300)
	_dump("Work, 5 s later")
	scene.save_game("manual")
	scene.load_game()
	await _frames(30)
	_dump("after save + reload (Work)")
	scene.player.reset_to(Vector3(0, 0.05, 8.0))
	await _frames(60)
	_dump("Work, stepped off the ship (trip)")
	# Second scenario: the demo asks to try the OTHER role after a trip. Finish a Follow trip, then select Work.
	var st: GameState1B = scene.state
	st.trips.append({"role": "follow", "routes": [], "violet": 1, "duration_ms": 60000})
	st.trip = {"active": false, "role": "", "started_ms": 0, "routes": []}
	scene.player.reset_to(pad + Vector3(0, 0.05, 0.9))
	scene.player.sim_aim_point = pad
	await _frames(30)
	_dump("Follow trip done, still on Work from before")
	scene.sim_press(&"interact")      # Work -> Follow
	await _frames(20)
	_dump("selected Follow again")
	scene.sim_press(&"interact")      # Follow -> Work
	await _frames(20)
	_dump("Follow trip done, Work now selected (the case: objective asks for Work)")
	scene.save_game("manual")
	scene.load_game()
	await _frames(30)
	_dump("same, after save + reload")
	quit(0)
