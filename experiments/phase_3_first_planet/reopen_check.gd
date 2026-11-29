extends SceneTree
## Close/reopen check across two real Godot processes (separate save):
##   godot --headless --path . --fixed-fps 60 --script res://experiments/phase_3_first_planet/reopen_check.gd -- write
##   godot --headless --path . --fixed-fps 60 --script res://experiments/phase_3_first_planet/reopen_check.gd -- read
## "write" plays a short route (fruit, swim onto the x = 12 seam) and saves;
## "read" opens the scene from that file and prints what came back.

const SCENE := "res://experiments/phase_3_first_planet/first_planet_traverse.tscn"
const SAVE := "user://test_saves/phase3_reopen.json"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var mode := "read" if OS.get_cmdline_user_args().has("read") else "write"
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	if mode == "write" and FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	var lab = (load(SCENE) as PackedScene).instantiate()
	lab.save_path = SAVE
	root.add_child(lab)
	lab.set_physics_process(false)
	await physics_frame
	if mode == "write":
		for target in [Vector2(3.0, 4.2), Vector2(8.6, 3.0), Vector2(12.2, 3.0)]:
			await _go(lab, target)
			lab.interact()
		print("WRITE pos %s swimming %s fruit %d gathered %s saved %s" % [
			lab.player.global_position, lab.swimming, lab.state.fruit, lab.state.gathered.keys(), lab.save_snapshot()])
	else:
		for i in 3:
			await physics_frame
			lab.step_player(Vector2.ZERO, 1.0 / 60.0)
		print("READ pos %s swimming %s fruit %d gathered %s resident %s message '%s'" % [
			lab.player.global_position, lab.swimming, lab.state.fruit, lab.state.gathered.keys(), lab.resident_sources(), lab.message])
		DirAccess.remove_absolute(SAVE)
	lab.free()
	quit(0)


func _go(lab, target: Vector2) -> void:
	for i in 900:
		var p: Vector3 = lab.player.global_position
		var d := Vector2(target.x - p.x, target.y - p.z)
		if d.length() < 0.25:
			break
		await physics_frame
		lab.step_player(d.normalized(), 1.0 / 60.0)
