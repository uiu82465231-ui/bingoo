extends SceneTree
## Phase 4A seam stutter check with the real renderer (needs a display):
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/seam_drive_rover.gd
## Drives the rover back and forth across the quarry chunk seam (x 28) and the
## road chunk's load edge several times, then prints frame times (process
## delta) per lap, the worst frame within 0.5 s of a chunk load/unload, floor
## height range, and the renderer/GPU string. Throwaway save, no autosave.

const SCENE := "res://scenes/world/forest_landing.tscn"
const LAPS := 4

var scene: ForestLanding
var deltas: Array[float] = []
var near_stream: Array[float] = []
var ys: Array[float] = []
var _stream_left := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _process(delta: float) -> bool:
	if scene and scene.rover_ctl and scene.rover_ctl.driving:
		deltas.append(delta)
		if _stream_left > 0.0:
			near_stream.append(delta)
			_stream_left -= delta
	return false


func _run() -> void:
	root.size = Vector2i(1280, 720)
	InputSetup.ensure_actions()
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/seam_drive.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.hide_os_cursor = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	current_scene = scene
	for i in 12:
		await physics_frame
	var st := scene.state
	for id in st.survey.part_ids():
		st.survey.gather_part(id, st.bag)
	st.survey.repair(st.bag)
	st.bag.add("battery", 2)
	st.rover.repair(st.bag, true)
	st.rover.park(Vector3(16.0, -0.05, 5.0), PI * 0.5)
	scene.rover_ctl.apply_world()
	scene.player.use_sim_input = true
	scene.player.use_sim_aim = true
	scene.player.reset_to(Vector3(16.0, 0, 6.2))
	for i in 10:
		await physics_frame
	scene.rover_ctl.board()
	var ctl := scene.rover_ctl
	print("renderer: %s | %s | %s" % [RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_name(),
		ProjectSettings.get_setting("rendering/renderer/rendering_method")])
	for lap in LAPS:
		var start := deltas.size()
		var events := ctl.loads + ctl.unloads
		await _drive_to(Vector3(33.0, 0, 5.0), events)
		await _drive_to(Vector3(9.0, 0, 5.0), ctl.loads + ctl.unloads)
		var lap_d := deltas.slice(start)
		lap_d.sort()
		print("lap %d: frames %d median %.1f ms p95 %.1f ms max %.1f ms · loads %d unloads %d" % [lap + 1, lap_d.size(),
			lap_d[lap_d.size() / 2] * 1000.0, lap_d[int(lap_d.size() * 0.95)] * 1000.0, lap_d[-1] * 1000.0, ctl.loads, ctl.unloads])
	var all := deltas.duplicate()
	all.sort()
	near_stream.sort()
	print("all: median %.1f ms max %.1f ms · within 0.5 s of a chunk load/unload: %d frames, max %.1f ms" % [all[all.size() / 2] * 1000.0,
		all[-1] * 1000.0, near_stream.size(), (near_stream[-1] if not near_stream.is_empty() else 0.0) * 1000.0])
	print("floor height %.3f..%.3f · distance %.0f m · last block '%s'" % [ys.min(), ys.max(), ctl.distance_driven, ctl.last_block])
	scene.free()
	quit(0)


func _drive_to(target: Vector3, events: int) -> void:
	var b := scene.rover_ctl.body
	var ctl := scene.rover_ctl
	for i in 2400:
		var d := target - b.global_position
		if Vector2(d.x, d.z).length() < 1.5:
			break
		var diff := wrapf(atan2(d.x, d.z) - b.rotation.y, -PI, PI)
		# Turn around in place-ish: reverse while the target is behind.
		var th := 1.0 if absf(diff) < 1.4 else -0.6
		var steer := -clampf(diff * 2.5, -1, 1) * (1.0 if th > 0 else -1.0)
		scene.player.sim_move = Vector2(steer, -th)
		await physics_frame
		ys.append(b.global_position.y)
		if ctl.loads + ctl.unloads != events:
			events = ctl.loads + ctl.unloads
			_stream_left = 0.5
	scene.player.sim_move = Vector2.ZERO
	ctl.sim_handbrake = true
	for i in 40:
		await physics_frame
	ctl.sim_handbrake = false
