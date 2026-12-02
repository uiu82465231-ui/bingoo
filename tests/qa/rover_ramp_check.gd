extends SceneTree
## Rover parked at the edge of the bay, next to the ship ramp foot (headless):
##   godot --headless --path . --script res://tests/qa/rover_ramp_check.gd
## Loads save_v3_rover_quarry.json (rover repaired, 3 cyan aboard), parks the
## rover where Web runs left it near the ramp, then: get out (E), unload the
## cargo into the ship locker (E at the rover's rear), and walk aboard to the
## battery station with the normal keys (sim input, sideways detours like a
## player). Repeated for each parking pose. Prints PASS/FAIL lines.

const SCENE := "res://scenes/world/forest_landing.tscn"
const FIXTURE := "res://tests/fixtures/saves/save_v3_rover_quarry.json"
const SAVE := "user://test_saves/rover_ramp_check.json"
## [label, position, yaw]: bay default; the Web stall spots near the ramp;
## the TESTING-DRONE observation (-0.86, 10.02); and right on the ramp line.
const PARKS := [
	["bay default", Vector3(-3.0, -0.05, 7.2), PI],
	["web stall (-4.21, 7.13)", Vector3(-4.21, -0.05, 7.13), -0.422],
	["web stall (-2.34, 10.57)", Vector3(-2.34, -0.05, 10.57), 1.162],
	["ramp foot (-0.86, 10.02)", Vector3(-0.86, -0.05, 10.02), PI],
	["across the ramp line (0, 10.0)", Vector3(0.0, -0.05, 10.0), PI * 0.5],
]
## The ramp route the Web suite walks: to the ramp foot, up the ramp, aboard.
const ABOARD := [Vector3(-1.0, 0, 9.6), Vector3(0.0, 0, 10.6), Vector3(0.0, 0, 12.6), Vector3(0.3, 0.45, 14.2), Vector3(-2.1, 0.45, 14.7)]

var failed := 0
var scene: ForestLanding


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String, detail := "") -> void:
	if not ok:
		failed += 1
	print("%s %s%s" % ["PASS" if ok else "FAIL", what, (" — " + detail) if detail != "" else ""])


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	InputSetup.ensure_actions()
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	for park in PARKS:
		await _case(park[0], park[1], park[2])
	print("ROVER RAMP CHECK FAILED %d" % failed)
	quit(0 if failed == 0 else 1)


func _case(label: String, at: Vector3, yaw: float) -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path(FIXTURE), ProjectSettings.globalize_path(SAVE))
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE
	scene.load_save_on_start = true
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	current_scene = scene
	await _frames(30)
	var st := scene.state
	var ctl := scene.rover_ctl
	var p := scene.player
	p.use_sim_input = true
	p.use_sim_aim = true
	st.rover.park(at, yaw)
	ctl.apply_world()
	await _frames(10)
	# Board from wherever the explorer is, as the save left them beside it.
	ctl.board()
	await _frames(10)
	var parked: Vector3 = ctl.body.global_position
	_check(ctl.driving, "%s: driving the parked rover" % label, "body %s" % str(parked.snapped(Vector3.ONE * 0.01)))
	_check(ctl.try_exit(), "%s: E gets out" % label, "player %s" % str(p.global_position.snapped(Vector3.ONE * 0.01)))
	await _frames(10)
	# Unload at the rear (needs the rover in the bay).
	var bay := ctl.in_bay()
	var cargo_pt: Interactable = ctl.cargo_point
	var before := st.locker.count("ore_cyan")
	var unloaded := false
	if bay:
		unloaded = await _use(cargo_pt)
	_check(not bay or unloaded, "%s: in bay %s, unload %s" % [label, str(bay), "ok" if unloaded else "n/a"],
		"locker cyan %d -> %d" % [before, st.locker.count("ore_cyan")])
	var walked := await _aboard()
	_check(walked and st.location == "ship", "%s: walked aboard to the battery station" % label,
		"pos %s location %s" % [str(p.global_position.snapped(Vector3.ONE * 0.01)), st.location])
	scene.free()
	await _frames(3)


## To the ramp foot (0, 12.0) like a player: straight, else round either
## side of the parked rover (1.8 m out from its centre, on the ramp side),
## then up the ramp to the battery station.
func _aboard() -> bool:
	var foot := Vector3(0.0, 0, 12.0)
	var reached := await _walk_leg(foot)
	if not reached:
		var b: Vector3 = scene.rover_ctl.body.global_position
		for side in [Vector3(1.8, 0, 0), Vector3(-1.8, 0, 0)]:
			var round_pts := [b + side + Vector3(0, 0, -1.8), b + side + Vector3(0, 0, 1.8), foot]
			reached = true
			for pt: Vector3 in round_pts:
				if not await _walk_leg(pt):
					reached = false
					break
			if reached:
				break
	if not reached:
		return false
	for pt: Vector3 in [Vector3(0.0, 0, 12.6), Vector3(0.3, 0.45, 14.2), Vector3(-2.1, 0.45, 14.7)]:
		if not await _walk_to(pt):
			return false
	return true


## Stand behind the point (away from the rover) and press E.
func _use(it: Interactable) -> bool:
	var p := scene.player
	var away := it.global_position - scene.rover_ctl.body.global_position
	away.y = 0.0
	var stand := it.global_position + away.normalized() * 0.8
	if not await _walk_to(stand):
		return false
	p.sim_aim_point = it.global_position
	await _frames(10)
	var n0 := scene.state.locker.count("ore_cyan")
	scene.interact()
	await _frames(20)
	return scene.state.locker.count("ore_cyan") > n0


## Straight walker with sideways detours on a stall (as the Web walker).
func _walk_to(target: Vector3) -> bool:
	if await _walk_leg(target):
		return true
	for off in [Vector3(-2.2, 0, 0), Vector3(2.2, 0, 0), Vector3(0, 0, 2.2), Vector3(0, 0, -2.2)]:
		await _walk_leg(scene.player.global_position + off)
		if await _walk_leg(target):
			return true
	return false


func _walk_leg(target: Vector3) -> bool:
	var p := scene.player
	var best := INF
	var still := 0
	for i in 900:
		var d := target - p.global_position
		var flat := Vector2(d.x, d.z)
		if flat.length() < 0.3:
			p.sim_move = Vector2.ZERO
			await _frames(4)
			return true
		p.sim_move = flat.normalized()
		p.sim_aim_point = p.global_position + Vector3(d.x, 0, d.z)
		await _frames(1)
		if flat.length() < best - 0.01:
			best = flat.length()
			still = 0
		else:
			still += 1
			if still > 90:
				break
	p.sim_move = Vector2.ZERO
	await _frames(4)
	return false
