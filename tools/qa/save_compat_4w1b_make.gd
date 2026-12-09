extends SceneTree
## Phase 4W-01B save compatibility: run make on 0cdb173, then load on this branch (see docs/TESTING-4W-01B.md).
# Run on the 0cdb173 worktree: writes a SaveV3 with Vespara defeated (reward pending) and Kryolith defeated + claimed.
func _initialize() -> void:
	_run()
func _run() -> void:
	var scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate()
	scene.save_path = "user://test_saves/compat_4w1b_old.json"
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	for _i in 8:
		await physics_frame
	scene.saver = SaveService.new("user://test_saves/compat_4w1b_old.json")
	var st = scene.state
	st.location = "planet"
	st.guardians.mark_defeated("vespara")
	st.guardians.mark_defeated("kryolith")
	var r = st.guardians.claim_reward("kryolith", st.bag, st.locker)
	st.guardian4r.on_first_clear_claimed("kryolith", st.bag, st.locker)
	scene.player.reset_to(Vector3(-9.0, 0.1, -8.0))
	await physics_frame
	print("claim ", r.ok, " save ", scene.save_game())
	print("OLD_ITEMS ", st.bag.total() + st.locker.total(), " CORES ", st.guardians.cores)
	quit(0)
