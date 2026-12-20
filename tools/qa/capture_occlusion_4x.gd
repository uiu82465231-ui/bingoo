extends SceneTree
## 4X-fix P1-B · rendered captures of the explorer beside the landed ship from the shipped camera (Xvfb + OpenGL 3, llvmpipe).
## Works on the pre-fix candidate and on the fix (compare the two output folders).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tools/qa/capture_occlusion_4x.gd -- <out_dir> <tag>
const SPOTS := {
	"A_west_of_ramp": Vector3(-2.0, 0.0, 12.0),
	"B_east_of_ramp": Vector3(2.5, 0.0, 12.0),
	"C_east_flank": Vector3(4.0, 0.0, 15.0),
	"D_clear_trail": Vector3(0.0, 0.0, 8.0),
}
var scene: ForestLanding


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := String(args[0]) if args.size() > 0 else "docs/evidence-4x"
	var tag := String(args[1]) if args.size() > 1 else "shot"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	InputSetup.ensure_actions()
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = "user://test_saves/capture_occlusion_4x.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	scene.hide_os_cursor = false
	root.add_child(scene)
	current_scene = scene
	for i in 20:
		await physics_frame
	scene.player.use_sim_input = true
	for name in SPOTS:
		scene.player.reset_to(SPOTS[name] + Vector3(0, 0.05, 0))
		scene.camera_rig.snap_to_target()
		scene.player.sim_aim_point = SPOTS[name] + Vector3(0, 0, 4.0)
		for i in 60:
			await physics_frame
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var f := "%s/%s_%s.png" % [out_dir, name, tag]
		root.get_texture().get_image().save_png(f)
		var itr = scene.interior
		var wa = itr.get("wall_alpha")
		print("captured %s player=%s roof_alpha=%.2f wall_alpha=%s" % [f, str(scene.player.global_position), itr.roof_alpha, str(wa) if wa != null else "n/a"])
	quit(0)
