extends SceneTree
## Phase 4D QA Suite:
##   1. Multi-frame animations for Explorer (10 states), Lumen (7 states), Emberling (7 states)
##   2. Tree Occlusion Fade behind Giant Alien Trees
##   3. Map Expansion: Giant Root Forest, Bioluminescent Wetlands (swim!), Crystal Highlands + SaveV3 reload
##   4. HUD Tactical Minimap, integrated Hunger/Thirst bars, and F3 debug toggle

const SAVE_PATH := "user://test_saves/phase4d_qa.json"
var passed := 0
var failed := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _step(n := 12) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _initialize() -> void:
	_run()


func _run() -> void:
	print("=== STARLiT Phase 4D QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	var scene := (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false

	# 1. Multi-frame animations
	var pv := scene.player.visual
	for req in [
		["idle", 4], ["walk", 6], ["dash", 4], ["mine", 6], ["shoot", 4],
		["swim", 6], ["climb", 6], ["hit", 2], ["down", 2], ["revive", 3],
	]:
		check(pv.anim_4d_frame_count(req[0]) >= req[1], "Explorer anim '%s' has %d frames" % [req[0], pv.anim_4d_frame_count(req[0])])
	for st in ["idle", "follow", "work", "skill", "hit", "critical", "recovery"]:
		check(scene.pet.anim_4d_frame_count(st) >= 2, "Lumen anim '%s' loaded (%d frames)" % [st, scene.pet.anim_4d_frame_count(st)])
		check(scene.phase2a.ember.anim_4d_frame_count(st) >= 2, "Emberling anim '%s' loaded (%d frames)" % [st, scene.phase2a.ember.anim_4d_frame_count(st)])

	# 2. Tree Occlusion Fade
	var giant := scene.get_node_or_null("Level/Decor/GiantTreeEastTrail") as ForestProp
	check(giant != null and giant.occlude_fade, "GiantTreeEastTrail exists with occlude_fade enabled")
	if giant != null:
		scene.player.global_position = giant.global_position + Vector3(0, 0, -1.6)
		await _step(24)
		check(giant.current_occlude_alpha() < 0.55, "Tree fades behind trunk (alpha=%.2f)" % giant.current_occlude_alpha())
		scene.player.global_position = giant.global_position + Vector3(0, 0, 2.2)
		await _step(24)
		check(giant.current_occlude_alpha() > 0.90, "Tree restores when stepping clear (alpha=%.2f)" % giant.current_occlude_alpha())

	# 3. Map Expansion: Giant Root Forest -> Bioluminescent Wetlands (swim) -> Crystal Highlands + SaveV3 reload
	scene.player.global_position = Vector3(34.0, 0.1, -23.5)
	await _step(16)
	check(scene.rover_ctl.resident.has("GiantRootForest"), "GiantRootForest chunk streamed in")
	check(scene.player.global_position.y > -0.5, "GiantRootForest floor supports explorer (y=%.2f)" % scene.player.global_position.y)
	check(scene.hud.minimap != null and scene.hud.minimap.zone_name == "Giant Root Forest", "Minimap reports Giant Root Forest")

	scene.player.global_position = Vector3(51.5, 0.1, -23.0)
	await _step(18)
	check(scene.rover_ctl.resident.has("BiolumWetlands"), "BiolumWetlands chunk streamed in")
	check(scene.player.traverse == "swim", "BiolumWetlands pool activates swim state (%s)" % scene.player.traverse)
	check(pv.current_anim_state() == "swim", "PlayerVisual switches to swim multi-frame clip (%s)" % pv.current_anim_state())
	check(scene.hud.minimap.zone_name == "Biolum Wetlands", "Minimap reports Biolum Wetlands")

	scene.player.global_position = Vector3(51.5, 0.1, -11.0)
	await _step(18)
	check(scene.rover_ctl.resident.has("CrystalHighlands"), "CrystalHighlands chunk streamed in")
	check(scene.player.global_position.y > -0.5, "CrystalHighlands floor supports explorer (y=%.2f)" % scene.player.global_position.y)
	check(scene.hud.minimap.zone_name == "Crystal Highlands", "Minimap reports Crystal Highlands")

	# SaveV3 reload inside Crystal Highlands
	var saved := scene.save_game("manual")
	check(saved, "SaveV3 succeeded in Crystal Highlands")
	scene.player.global_position = Vector3(0.0, 0.45, 15.3)
	await _step(6)
	var st_load := scene.load_game()
	await _step(12)
	check(st_load == SaveService.Status.OK, "SaveV3 reload returned OK")
	check(scene.player.global_position.distance_to(Vector3(51.5, 0.0, -11.0)) < 1.5,
		"Reload restored explorer in Crystal Highlands (%s)" % str(scene.player.global_position))

	# 4. HUD Minimap & Needs integration
	check(scene.hud.get_node_or_null("Root/RightStack/MinimapPanel") != null, "MinimapPanel exists in HUD")
	check(scene.hud.get_node_or_null("Root/LeftStack/StatusPanel") != null, "StatusPanel exists in HUD")
	check(not scene.forest_route.hud_line.visible, "Duplicate RouteLine hidden cleanly")
	var dbg_before := scene.hud.is_debug_visible()
	scene.hud.toggle_debug()
	check(scene.hud.is_debug_visible() != dbg_before, "F3 debug toggle flips debug_label visibility")
	scene.hud.toggle_debug()

	# Cleanup isolated test save
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
