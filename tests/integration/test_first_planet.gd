extends RefCounted

const SCENE := preload("res://experiments/first_planet/planet.tscn")
const SAVE := "user://test_saves/first_planet_v1.json"

func open_scene(t, initial_seed := 3104):
	var scene = SCENE.instantiate()
	scene.save_path = SAVE
	scene.world_seed = initial_seed
	t.root.add_child(scene)
	return scene

func ores(chunk: Node3D) -> Dictionary:
	var result := {}
	for node in chunk.get_children():
		if node.has_meta("ore_id"):
			result[node.get_meta("ore_id")] = node.global_position
	return result

func walk(t, scene, action: String, axis: String, target: float) -> void:
	Input.action_press(action)
	var start: float = scene.explorer.position[axis]
	for i in 450:
		await t.physics_frame
		if (scene.explorer.position[axis] - target) * signf(target - start) >= 0:
			break
	Input.action_release(action)
	await t.physics_frame

func run(t) -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	var scene = open_scene(t)
	var key := Vector2i(1, 0)
	var original := ores(scene.chunks[key])
	var id := "1/0/0"
	var point: Vector3 = original[id]
	await walk(t, scene, "move_right", "x", point.x)
	await walk(t, scene, "move_down" if point.z > 6 else "move_up", "z", point.z)
	t.check(scene.cell() == key, "walk crossed into resource chunk")
	Input.action_press("interact")
	await t.physics_frames(2)
	Input.action_release("interact")
	var remaining := original.duplicate()
	remaining.erase(id)
	t.check(ores(scene.chunks[key]) == remaining, "E removes exactly the nearby crystal")
	var old_chunk: WeakRef = weakref(scene.chunks[key])
	await walk(t, scene, "move_right", "x", 37)
	await t.process_frame
	t.check(not scene.chunks.has(key) and old_chunk.get_ref() == null and scene.chunks.size() == 9, "distant chunk freed, nine neighbors resident")
	await walk(t, scene, "move_left", "x", point.x)
	t.check(ores(scene.chunks[key]) == remaining, "regenerated crystals keep original positions and harvested slot stays empty")
	var saved_pos: Vector3 = scene.explorer.position
	Input.action_press("save_game")
	await t.physics_frames(2)
	Input.action_release("save_game")
	t.check(FileAccess.file_exists(SAVE), "K wrote experimental snapshot")
	scene.free()
	scene = open_scene(t, 42)
	t.check(scene.explorer.position.is_equal_approx(saved_pos) and scene.notice == "Loaded", "fresh scene restores saved position")
	t.check(ores(scene.chunks[key]) == remaining and scene.collected.size() == 1, "fresh scene restores seed layout and depletion")
	scene.free()
	DirAccess.remove_absolute(SAVE)
