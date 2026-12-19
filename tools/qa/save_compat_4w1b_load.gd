extends SceneTree
## Phase 4W-01B save compatibility: run make on 0cdb173, then load on this branch (see docs/TESTING-4W-01B.md).
# Run on the new code: loads the 0cdb173 save and checks the Guardian state, pedestal / altar and items.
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
	var status = scene.load_game()
	for _i in 30:
		await physics_frame
	var st = scene.state
	var ok_state: bool = st.guardians.is_defeated("vespara") and not st.guardians.is_reward_claimed("vespara") and st.guardians.is_reward_claimed("kryolith") and st.guardians.cores.count("crystal_core") == 1
	var ped = scene.guardian_ctl.pedestals.get("vespara")
	print("COMPAT load_status=%s state_ok=%s vespara_pedestal=%s pedestal_pos=%s items=%d cores=%s" % [str(status), str(ok_state), str(ped != null and is_instance_valid(ped)), str(ped.global_position) if ped != null else "-", st.bag.total() + st.locker.total(), str(st.guardians.cores)])
	if ped != null:
		var c = scene.guardian_ctl.interact(ped)
		await physics_frame
		print("COMPAT claim_vespara=%s cores=%s" % [str(c and st.guardians.has_core("brood_core")), str(st.guardians.cores)])
	scene.saver.delete_save()
	quit(0)
