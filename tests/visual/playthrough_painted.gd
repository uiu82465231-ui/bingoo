extends SceneTree
## Painted-forest art pass: a rendered route walk with simulated keys (needs
## a display):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tests/visual/playthrough_painted.gd
## New game on the ship -> walk down the ramp and west to the River Glade ->
## swim across -> climb the ladder with E -> climb down -> walk back east ->
## (rover repaired through the rules, as in capture_rover.gd) drive the rover
## east past the pond and back west. Prints PASS/FAIL per step and saves a
## frame per step to STARLIT_CAPTURE_DIR (default user://playthrough_painted).
## Throwaway save, no autosave.

const SCENE := "res://scenes/world/forest_landing.tscn"

var out_dir := ""
var scene: ForestLanding
var passed := 0
var failed := 0
var seen := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("%s %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	out_dir = OS.get_environment("STARLIT_CAPTURE_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("user://playthrough_painted")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	InputSetup.ensure_actions()
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/playthrough_painted.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.hide_os_cursor = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	current_scene = scene
	for i in 20:
		await physics_frame
	var p := scene.player
	p.use_sim_input = true
	p.use_sim_aim = true
	await _shot("p01_start_on_ship")
	# Ship -> ramp mouth -> landing -> trail into the glade.
	_check(await _walk([Vector3(0, 0, 11.0), Vector3(-4.0, 0, 9.6), Vector3(-9.6, 0, 8.6), Vector3(-10.6, 0, 8.6)]), "walked from the ship down the ramp to the river's east bank")
	await _shot("p02_east_bank")
	_check(await _walk([Vector3(-12.2, 0, 8.6)]), "waded into the river")
	_check(p.traverse == "swim" or seen.has("swim"), "swimming in the river")
	await _shot("p03_swimming")
	_check(await _walk([Vector3(-14.6, 0, 8.6), Vector3(-14.9, 0, 9.3)]), "climbed out on the west bank")
	_check(p.traverse != "swim" and p.is_on_floor(), "on foot on the west bank")
	await _shot("p04_west_bank")
	_check(await _walk([Vector3(-15.3, 0, 6.3), Vector3(-15.85, 0, 6.3)]), "walked to the ladder foot")
	p.sim_aim_point = Vector3(-16.4, 0, 6.3)
	await _frames(10)
	scene.interact()
	await _frames(40)
	_check(p.traverse == "climb", "E starts the climb")
	await _shot("p05_climbing_up")
	await _until(func() -> bool: return p.traverse != "climb", 600)
	_check(p.global_position.y > 2.0, "reached the Lookout deck (y %.2f)" % p.global_position.y)
	_check(await _walk([Vector3(-17.6, 2.4, 6.6)]), "walked on the deck")
	await _shot("p06_lookout_deck")
	_check(await _walk([Vector3(-17.25, 2.4, 6.3)]), "back at the ladder top")
	p.sim_aim_point = Vector3(-16.4, 2.4, 6.3)
	await _frames(10)
	scene.interact()
	await _frames(30)
	_check(p.traverse == "climb", "E starts the climb down")
	await _until(func() -> bool: return p.traverse != "climb", 600)
	_check(p.global_position.y < 0.3 and p.is_on_floor(), "back on the glade floor (y %.2f)" % p.global_position.y)
	await _shot("p07_after_climb_down")
	# Swim back east and walk to the bay.
	_check(await _walk([Vector3(-14.6, 0, 9.0), Vector3(-12.2, 0, 9.0), Vector3(-10.4, 0, 9.0), Vector3(-5.0, 0, 9.0)]), "swam back east and walked to the landing")
	# Rover (rules shortcut as in capture_rover.gd: survey + repair).
	var st := scene.state
	for id in st.survey.part_ids():
		st.survey.gather_part(id, st.bag)
	st.survey.repair(st.bag)
	st.bag.add("battery", 2)
	st.rover.repair(st.bag, true)
	scene.rover_ctl.apply_world()
	_check(await _walk([Vector3(-4.6, 0, 7.5)]), "walked to the rover")
	scene.rover_ctl.board()
	await _frames(10)
	_check(scene.rover_ctl.driving, "boarded the rover")
	await _shot("p08_rover_bay_driving")
	_check(await _drive([Vector3(4.0, 0, 5.2), Vector3(10.0, 0, 5.3), Vector3(13.5, 0, 5.3), Vector3(18.5, 0, 5.0)]), "drove east past the pond")
	await _shot("p09_east_of_pond")
	_check(await _drive([Vector3(13.5, 0, 5.3), Vector3(8.0, 0, 5.3), Vector3(2.0, 0, 6.5)]), "drove west past the pond")
	await _shot("p10_back_west_of_pond")
	print("PAINTED PLAYTHROUGH PASSED %d FAILED %d" % [passed, failed])
	scene.free()
	quit(0 if failed == 0 else 1)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		seen[scene.player.traverse] = true


func _until(cond: Callable, limit: int) -> void:
	for i in limit:
		if cond.call():
			return
		await _frames(1)


## Walks through each point (XZ) with the simulated keys; false if stuck.
func _walk(points: Array) -> bool:
	var p := scene.player
	for target: Vector3 in points:
		var best := INF
		var still := 0
		var ok := false
		for i in 900:
			var d := target - p.global_position
			var flat := Vector2(d.x, d.z)
			if flat.length() < 0.25:
				ok = true
				break
			p.sim_move = flat.normalized() * minf(1.0, flat.length() * 2.0 + 0.3)
			p.sim_aim_point = p.global_position + Vector3(d.x, 0, d.z)
			await _frames(1)
			if flat.length() < best - 0.01:
				best = flat.length()
				still = 0
			else:
				still += 1
				if still > 120:
					break
		p.sim_move = Vector2.ZERO
		if not ok:
			print("  stuck at %s heading to %s" % [p.global_position.snapped(Vector3(0.01, 0.01, 0.01)), target])
			return false
	await _frames(6)
	return true


func _drive(points: Array) -> bool:
	var ctl := scene.rover_ctl
	var b := ctl.body
	for target: Vector3 in points:
		var ok := false
		var best := INF
		var still := 0
		for i in 1500:
			var d := target - b.global_position
			if Vector2(d.x, d.z).length() < 1.2:
				ok = true
				break
			var diff := wrapf(atan2(d.x, d.z) - b.rotation.y, -PI, PI)
			var th := 1.0 if absf(diff) < 1.4 else -0.6
			var steer := -clampf(diff * 2.5, -1, 1) * (1.0 if th > 0 else -1.0)
			scene.player.sim_move = Vector2(steer, -th)
			await _frames(1)
			var dist := Vector2(d.x, d.z).length()
			if dist < best - 0.01:
				best = dist
				still = 0
			else:
				still += 1
				if still > 240:
					break
		scene.player.sim_move = Vector2.ZERO
		if not ok:
			print("  rover stuck at %s heading to %s" % [b.global_position.snapped(Vector3(0.01, 0.01, 0.01)), target])
			return false
	ctl.sim_handbrake = true
	await _frames(30)
	ctl.sim_handbrake = false
	return true


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("captured ", name)
