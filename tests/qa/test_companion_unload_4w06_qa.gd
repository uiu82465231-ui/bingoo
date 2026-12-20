extends SceneTree
## STARLiT 4W-06 · a companion's engaged target that is removed from the tree (its chunk / zone unloaded, node not freed yet)
## must be dropped, not read (4W-05E found `get_global_transform` engine errors from this). Run through tools/qa/qa_guard.sh so an
## engine ERROR line also fails the run.
##   godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_companion_unload_4w06_qa.gd
const MIN_CHECKS := 6
var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: " + msg)
	else:
		failed += 1
		print("  FAIL: " + msg)


func _run() -> void:
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	var scene: ForestLanding = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = "user://test_saves/companion_unload_4w06.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	for i in 15:
		await physics_frame
	var cc = scene.companion_ctl
	check(cc != null, "companion controller exists")
	var body := WildlifeBody.new()
	body.configure("test_beast", "Test beast", 5)
	scene.add_child(body)
	body.global_position = scene.player.global_position + Vector3(3, 0, 0)
	await physics_frame
	check(cc._valid_enemy(body), "an attached, living creature is a valid target")
	cc.mode = "assist"
	cc.engaged = body
	cc._choose_target(scene.player.global_position)
	check(cc.engaged == body or cc.engaged == null, "attached target handled without error")
	cc.engaged = body
	scene.remove_child(body)   # the chunk / zone unloaded: detached, still a valid instance
	check(is_instance_valid(body) and not body.is_inside_tree(), "fixture: target is detached but not freed")
	check(not cc._valid_enemy(body), "a detached target is not valid")
	cc._choose_target(scene.player.global_position)
	check(cc.engaged == null, "a detached engaged target is dropped")
	for i in 30:
		await physics_frame
	body.free()
	check(passed >= MIN_CHECKS, "all checks ran (%d)" % passed)
	scene.queue_free()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
