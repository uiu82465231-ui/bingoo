extends SceneTree
## 4X-fix P1-A reproduction (works on the pre-fix candidate 0599791 AND on the fix): the explorer's Lumen stands inside ThornsNorth
## when the explorer goes down. No enemy exists (enemy AI off); the death is finished directly. Prints where the pod ends up.
##   godot --headless --path . --fixed-fps 60 --script res://tools/qa/repro_pod_thorns_4x.gd
func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	InputSetup.ensure_actions()
	var scene: ForestLanding = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = "user://test_saves/repro_pod_4x.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	for i in 15:
		await physics_frame
	var north := scene.get_node("Level/Detour/ThornsNorth") as ThornPatch
	scene.state.pet_status = GameState1B.STATUS_FOLLOWING
	scene.pet.set_status(GameState1B.STATUS_FOLLOWING, true)
	scene.pet.global_position = north.global_position + Vector3(0.4, 0.2, 0.3)
	scene.player.global_position = north.global_position + Vector3(0.0, 0.2, 0.0)
	scene.last_safe_position = Vector3(16.2, 0, -7.5)
	await physics_frame
	scene.dying = true
	scene._down_left = 0.0
	scene._finish_death()
	var pod: Vector3 = scene.state.pod_position
	var l := north.global_transform.affine_inverse() * pod
	var inside := absf(l.x) <= north.size.x * 0.5 and absf(l.z) <= north.size.z * 0.5
	print("REPRO pod=%s thorns_north_center=%s size=%s local=(%.2f, %.2f) INSIDE_THORNS=%s" % [str(pod), str(north.global_position), str(north.size), l.x, l.z, str(inside)])
	quit(0)
