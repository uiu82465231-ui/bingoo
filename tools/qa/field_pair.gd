extends SceneTree
var scene: ForestLanding
func _initialize():
	_run.call_deferred()
func _run():
	var out=OS.get_cmdline_user_args()[0]
	root.size=Vector2i(1280,720)
	InputSetup.ensure_actions()
	scene=preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path="user://test_saves/look.json"
	scene.autosave=false
	scene.load_save_on_start=false
	scene.enemy_ai_enabled=false
	root.add_child(scene)
	current_scene=scene
	scene.player.use_sim_input=true
	scene.player.use_sim_aim=true
	for i in 10: await physics_frame
	var spots={"ship":Vector3(0,.5,15.2),"wetlands":Vector3(46.2,.1,-21.8)}
	for k in spots:
		var point:Vector3=spots[k]
		scene.player.reset_to(point)
		scene.frontier_ctl.ensure_floor_for(point)
		scene.camera_rig.snap_to_target()
		scene.player.sim_aim_point=point+Vector3(2,0,4)
		for i in 28: await physics_frame
		await RenderingServer.frame_post_draw
		print(k," at ",scene.player.global_position," camera ",scene.player.camera.global_transform)
		root.get_texture().get_image().save_png(out+"/"+k+".png")
	quit()
