extends SceneTree
## --fixed-fps 30 -s tools/qa/study_views.gd -- /tmp/captures [--art=A|--art=B]
## Original world, test save, fixed placements. Without flags this tests the production art and an explicit QA save.
var world: ForestLanding
var out: String
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _frames(number: int) -> void:
	for i in number:
		await process_frame

func _capture(label: String) -> void:
	for dims in [Vector2i(800,600),Vector2i(1920,1080),Vector2i(1280,720)]:
		root.size = dims
		await _frames(4)
		await RenderingServer.frame_post_draw
		var qb := world.menu_ui._qb_panel.get_global_rect()
		var help := world.hud.get_node("Root/Help").get_global_rect() as Rect2
		var menu := world.menu_ui._banner_panel
		var clash := qb.intersects(help) or (menu.visible and menu.get_global_rect().intersects(Rect2(16,16,263,98)))
		var frame := root.get_texture().get_image()
		print(label," ",frame.get_size()," at ",world.player.global_position," Lumen ",world.state.pet_status," camera ",world.player.camera.global_transform," HUD overlap ",clash)
		if frame.get_size()!=dims or clash or frame.save_png(out.path_join("%s-%d.png"%[label,dims.x])) != OK:
			failures += 1

func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280,720)
	InputSetup.ensure_actions()
	world = preload("res://scenes/world/forest_landing.tscn").instantiate()
	world.save_path = "user://test_saves/field_review.json"
	world.autosave = false
	world.load_save_on_start = false
	world.enemy_ai_enabled = false
	root.add_child(world)
	current_scene = world
	world.player.use_sim_input = true
	world.player.use_sim_aim = true
	await _frames(8)
	var spots := {"ship":Vector3(0,.5,15.2),"wetlands":Vector3(46.2,.1,-21.8),"guardian":Vector3(-10.2,.1,-7.7)}
	for label in spots:
		if label == "wetlands":
			world.player.reset_to(world.pet_pad.global_position+Vector3(-.3,.05,-.9))
			await _frames(4)
			world.sim_press(&"interact")
			await _frames(5)
			if world.state.pet_status != "following": failures += 1
			world.state.exp4q.skip_opening()
		var point: Vector3 = spots[label]
		world.player.reset_to(point)
		world.frontier_ctl.ensure_floor_for(point)
		world.camera_rig.snap_to_target()
		world.player.sim_aim_point = point+Vector3(2,0,4)
		await _frames(18)
		await _capture(label)
	var boss := world.guardian_ctl.bosses.get("vespara") as GuardianBoss
	boss.ai_enabled = true
	boss.take_hit(1, world.player.global_position)
	for i in 140:
		await process_frame
		if boss.boss_state == GuardianBoss.BossState.TELEGRAPH: break
	print("Guardian ",boss.state_name()," ",boss.attack_warning)
	if boss.boss_state != GuardianBoss.BossState.TELEGRAPH or boss.attack_warning.is_empty():
		failures += 1
	else:
		await _capture("warning")
	print("VIEW FAILURES ",failures)
	quit(int(failures>0))
