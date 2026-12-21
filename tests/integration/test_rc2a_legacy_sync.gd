extends RefCounted
## RC2-A Legacy regression fixes verification:
##   A. Ship HUD prompt syncs on the same physics tick interact_target switches to CargoLocker
##      (no stale prompt across multi-physics-step frames).
##   B. CameraRig._process clamps frame-hitch delta so WorldWrap chunk streaming never whips the camera.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SAVE_PATH := "user://test_saves/rc2a_legacy_sync.json"

var t


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE_PATH).delete_save()

	# A. Ship HUD prompt immediate sync on physics tick
	var sc := (load(SCENE) as PackedScene).instantiate() as ForestLanding
	sc.save_path = SAVE_PATH
	sc.survival_rules = "legacy"
	sc.load_save_on_start = false
	sc.autosave = false
	sc.enemy_ai_enabled = false
	sc.hide_os_cursor = false
	t.root.add_child(sc)
	t.current_scene = sc
	await t.physics_frames(6)
	sc.new_game()
	await t.physics_frames(6)
	await t.process_frame

	var pet_pad: Node3D = sc.get_node("Level/Ship/PetPad")
	var locker: Node3D = sc.get_node("Level/Ship/CargoLocker")
	sc.player.use_sim_input = true
	sc.player.use_sim_aim = true
	sc.player.reset_to(Vector3(pet_pad.global_position.x, 0.45, pet_pad.global_position.z + 1.0))
	sc.player.sim_aim_point = pet_pad.global_position
	await t.physics_frames(4)
	await t.process_frame
	t.check(sc.hud._ship_hud.visible, "RC2-A Legacy A: Ship HUD is visible aboard ship")
	# Move to CargoLocker and check immediately after 1 physics frame (without awaiting _process!)
	sc.player.reset_to(Vector3(locker.global_position.x, 0.45, locker.global_position.z + 1.1))
	sc.player.sim_aim_point = locker.global_position
	await t.physics_frames(2)
	var prompt_now := sc._prompt_text()
	t.check(sc.interact_target != null and sc.interact_target.kind == "locker"
		and not prompt_now.is_empty() and sc.hud._ship_hud.offer == prompt_now and sc.hud._prompt.text == prompt_now,
		"RC2-A Legacy A: CargoLocker prompt syncs to Ship HUD on same physics tick without process lag",
		"prompt='%s' ship_hud='%s'" % [prompt_now, sc.hud._ship_hud.offer])

	# B. CameraRig hitch clamp prevents >1.0 m whip on large frame delta (e.g., 0.25s chunk load hitch)
	var rig := sc.camera_rig
	var target_pt := rig._target_point()
	rig.global_position = target_pt + Vector3(0.0, 0.0, 2.6)
	var before := rig.global_position
	rig._process(0.25)
	var step_dist := rig.global_position.distance_to(before)
	t.check(step_dist > 0.2 and step_dist < 0.75,
		"RC2-A Legacy B: CameraRig clamps 0.25s hitch delta so rover boarding/wrap never whips >1.0 m",
		"step_dist=%.3f" % step_dist)
	# Normal 60 FPS frame delta behaves identically to unclamped exponential smoothing
	rig.global_position = target_pt + Vector3(0.0, 0.0, 2.6)
	var b60 := rig.global_position
	rig._process(1.0 / 60.0)
	var expected_60 := 2.6 * (1.0 - exp(-rig.follow_speed / 60.0))
	t.check(absf(rig.global_position.distance_to(b60) - expected_60) < 0.005,
		"RC2-A Legacy B: normal 60 FPS camera smoothing is unchanged",
		"got=%.4f exp=%.4f" % [rig.global_position.distance_to(b60), expected_60])

	sc.queue_free()
	await t.process_frame
	await t.process_frame
	SaveService.new(SAVE_PATH).delete_save()
