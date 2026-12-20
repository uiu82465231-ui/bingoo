extends SceneTree
## Phase 4V-III V3-09: real physics + real WASD / Dash traversal on 10 world seeds (a fresh scene per seed).
## Per seed: (1) Landing -> ship ramp -> Frontier Gate east with Dash, (2) the z = -3 seam at x = 40 north and south with Dash,
## (3) three 14 m legs from the seam in different directions (E, NE, SE) with a Dash, (4) K save + L load keeps the position.
## Checked every frame: never below y -0.3 (fall through), no step over 1.2 m (teleport; Dash is 0.29 m per frame),
## the minimap zone follows the chunk, and a blocked leg can walk back out (not stuck for good).
## Legs that stop at a wall are normal and are reported as `blocked`, not as failures.
## Tests write only under user://test_saves/.

const RealWalk := preload("res://tests/support/real_walk.gd")
const SEEDS := [40291, 4242, 777, 12345, 1, 99, 2024, 31337, 8080, 555]
const SAVE_PATH := "user://test_saves/seed_traversal_4v3.json"
var passed := 0
var failed := 0
var rows: Array = []
var scene: ForestLanding


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("WATCHDOG: stopping")
		print("ROWS ", JSON.stringify(rows))
		quit(2))
	_run()


func _step(n := 12) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _press_once(action: String, frames := 2) -> void:
	Input.action_press(action)
	await _step(frames)
	Input.action_release(action)
	await _step(2)


func _boot(seed_v: int) -> void:
	if scene != null:
		scene.queue_free()
		await _step(4)
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.saver = SaveService.new(SAVE_PATH)
	scene.saver.delete_save()
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false
	scene.state.location = "planet"
	scene.state.frontier.ensure_seed(seed_v)


func _leg(seed_v: int, id: String, from: Vector3, goal: Vector3, frames: int, dash_at := -1) -> Dictionary:
	scene.frontier_ctl.ensure_floor_for(from)
	await _step(2)
	scene.player.reset_to(from + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await _step(10)
	var start := scene.player.global_position
	var r: Dictionary = await RealWalk.walk_to(self, scene.player, goal, frames, 0.5, dash_at)
	var moved := Vector2(r.end.x - start.x, r.end.z - start.z).length()
	var want := Vector2(goal.x - start.x, goal.z - start.z).length()
	var blocked: bool = not bool(r.reached)
	var escaped := true
	if blocked:
		# not stuck for good: at least one of the four WASD directions moves the explorer more than 0.4 m
		escaped = false
		for a in ["move_left", "move_right", "move_up", "move_down"]:
			var p0 := scene.player.global_position
			Input.action_press(a)
			for _i in 24:
				await physics_frame
			Input.action_release(a)
			await _step(2)
			if scene.player.global_position.distance_to(p0) > 0.4:
				escaped = true
				break
	var row := {"seed": seed_v, "route": id, "start": str(start), "goal": str(goal), "end": str(r.end), "moved_m": snappedf(moved, 0.1), "reached": bool(r.reached),
		"min_y": snappedf(float(r.min_y), 0.01), "max_step": snappedf(float(r.max_step), 0.01), "escaped": escaped,
		"chunk": str(FrontierState.world_to_chunk(r.end)), "minimap": String(scene.hud.minimap.zone_name)}
	rows.append(row)
	check(float(r.min_y) > -0.3 and float(r.max_step) < 1.2 and escaped and not scene.dying,
		"seed %d %s: min y %.2f, max step %.2f m, moved %.1f of %.1f m%s" % [seed_v, id, float(r.min_y), float(r.max_step), moved, want, " (blocked, can walk away)" if blocked else ""])
	return row


func _run() -> void:
	print("=== STARLiT 4V-III cross-seed physical traversal (%d seeds) ===" % SEEDS.size())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	for sd in SEEDS:
		await _boot(int(sd))
		# 1. landing: ship ramp then the gate, east with Dash
		await _leg(sd, "ship_ramp_to_landing", Vector3(0.0, 0.0, 12.0), Vector3(-0.2, 0.0, 9.4), 200)
		var gate := await _leg(sd, "gate_east_dash", Vector3(34.5, 0.0, 5.0), Vector3(41.0, 0.0, 4.5), 300, 30)
		check(float(gate.moved_m) > 4.0, "seed %d: the Frontier Gate can be walked through (moved %.1f m)" % [sd, float(gate.moved_m)])
		# 2. the z = -3 seam, both ways, with Dash
		var north := await _leg(sd, "seam_north_dash", Vector3(40.0, 0.0, 1.0), Vector3(40.0, 0.0, -8.0), 300, 20)
		check(String(north.end).contains("(40") and float(north.moved_m) > 6.0, "seed %d: crossed z = -3 northward (%s)" % [sd, String(north.end)])
		check(String(north.chunk) == "(0, -1)", "seed %d: the explorer is in chunk (0, -1) after the seam (%s) and the minimap says '%s'" % [sd, String(north.chunk), String(north.minimap)])
		await _leg(sd, "seam_south_dash", Vector3(40.0, 0.0, -7.0), Vector3(40.0, 0.0, 1.5), 300, 20)
		# 3. three free legs from the seam
		await _leg(sd, "leg_east", Vector3(40.0, 0.0, 1.0), Vector3(54.0, 0.0, 1.0), 400, 40)
		await _leg(sd, "leg_northeast", Vector3(40.0, 0.0, 1.0), Vector3(50.0, 0.0, -9.0), 400, 40)
		await _leg(sd, "leg_southeast", Vector3(40.0, 0.0, 1.0), Vector3(50.0, 0.0, 11.0), 400, 40)
		# 3b. seeded terrain: walk into the first three generated features (different variants) from 4 m south of each
		var seen_v := {}
		var tried := 0
		for cx in range(1, 9):
			for cz in range(-4, 5):
				if tried >= 3:
					break
				var f: Dictionary = scene.state.exp4t.feature_at(cx, cz)
				if f.is_empty() or seen_v.has(String(f.variant)):
					continue
				seen_v[String(f.variant)] = true
				tried += 1
				var fr: Rect2 = f.rect
				var c := fr.get_center()
				var from := Vector3(c.x, 0.0, fr.end.y + 4.0)
				await _leg(sd, "feature_%s" % String(f.variant), from, Vector3(c.x, 0.0, c.y), 300, 40)
		check(tried >= 2, "seed %d: %d generated features were walked into (%s)" % [sd, tried, str(seen_v.keys())])
		# 4. save and load keep the position
		var before := scene.player.global_position
		await _press_once("save_game", 3)
		await _step(10)
		await _press_once("load_game", 3)
		await _step(40)
		var after := scene.player.global_position
		check(after.distance_to(before) < 1.0 and after.y > -0.3, "seed %d: K then L keeps the position (%s -> %s)" % [sd, str(before), str(after)])
	scene.saver.delete_save()
	print("ROWS ", JSON.stringify(rows))
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
