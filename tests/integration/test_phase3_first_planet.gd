extends RefCounted
## Phase 3 first-planet traverse on streamed chunks (real physics, 60 Hz):
## swim across the river where the x = 12 chunk seam runs, both ways, without
## snagging or sinking; climb the lookout ladder up and down while chunks load
## and unload; gather fruit and water, craft a ration, walk until those chunks
## are freed and come back to find the sources still gathered; save, close,
## reopen. Uses its own save under user://test_saves.

const SCENE := "res://experiments/phase_3_first_planet/first_planet_traverse.tscn"
const SAVE := "user://test_saves/phase3_first_planet.json"

var t
var lab


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	_remove_save()
	await _open()
	t.check(lab.player.is_on_floor() and lab.chunks.size() == 9 and lab.cell() == Vector2i(0, 0), "spawn on the west bank, 3 x 3 chunks resident")
	await _gather_fruit()
	await _swim_east_across_seam()
	await _spring_and_swim_back()
	await _climb_with_streaming()
	await _craft_and_climb_down()
	await _leave_and_return()
	await _save_close_reopen()
	await _bad_save_kept()
	lab.queue_free()
	await t.process_frame
	_remove_save()


func _remove_save() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _open() -> void:
	lab = (load(SCENE) as PackedScene).instantiate()
	lab.save_path = SAVE
	t.root.add_child(lab)
	lab.set_physics_process(false)
	await _step(Vector2.ZERO, 6)


func _step(dir: Vector2, frames: int) -> void:
	for i in frames:
		await t.physics_frame
		lab.step_player(dir, 1.0 / 60.0)


## Walk/swim straight toward a ground point (x, z). Records the worst water
## height and the slowest progress so tests can assert "no snag, no sink".
var max_depth := 0.0
var min_step := INF
var max_rise := -INF

func _go(x: float, z: float, max_frames := 900) -> bool:
	max_depth = 0.0
	min_step = INF
	max_rise = -INF
	var frames := 0
	var stuck := 0
	while frames < max_frames:
		var p: Vector3 = lab.player.global_position
		var d := Vector2(x - p.x, z - p.z)
		if d.length() < 0.25:
			break
		await t.physics_frame
		lab.step_player(d.normalized(), 1.0 / 60.0)
		var q: Vector3 = lab.player.global_position
		var moved := Vector2(q.x - p.x, q.z - p.z).length()
		if lab.swimming:
			max_depth = maxf(max_depth, lab.SWIM_Y - q.y)
			max_rise = maxf(max_rise, q.y - lab.SWIM_Y)
			if frames > 20:
				min_step = minf(min_step, moved)
		stuck = stuck + 1 if moved < 0.001 else 0
		if stuck > 30:
			break
		frames += 1
	var e: Vector3 = lab.player.global_position
	return Vector2(x - e.x, z - e.z).length() < 0.4


func _gather_fruit() -> void:
	t.check(not lab.interact(), "nothing to gather at spawn")
	t.check(await _go(3.0, 4.2), "walked to the fruit")
	t.check(lab.interact() and lab.state.fruit == 1, "E gathers fruit")
	t.check(not lab.interact() and lab.state.fruit == 1, "the same fruit cannot be gathered twice")


func _swim_east_across_seam() -> void:
	t.check(await _go(8.6, 3.0), "walked to the west bank")
	var loads: int = lab.loads
	var unloads: int = lab.unloads
	t.check(await _go(10.5, 3.0), "stepped off the bank into the river")
	t.check(lab.swimming and absf(lab.player.global_position.y - lab.SWIM_Y) < 0.12, "swimming at the surface",
		str(lab.player.global_position))
	t.check(await _go(13.5, 3.0), "swam east across the x = 12 seam")
	t.check(lab.cell() == Vector2i(1, 0) and lab.loads > loads and lab.unloads > unloads,
		"crossing the seam streamed chunks (loaded %d, freed %d)" % [lab.loads - loads, lab.unloads - unloads])
	t.check(max_depth < 0.15 and max_rise < 0.15 and min_step > 0.02,
		"eastward: no sinking or snag (max below surface %.3f m, above %.3f m, slowest step %.3f m/frame)" % [max_depth, max_rise, min_step])
	t.check(await _go(16.5, 3.0), "climbed out on the east bank")
	await _step(Vector2.ZERO, 4)
	t.check(not lab.swimming and lab.player.is_on_floor() and absf(lab.player.global_position.y) < 0.08, "standing on the east bank",
		str(lab.player.global_position))


func _spring_and_swim_back() -> void:
	t.check(await _go(17.3, 3.0) and lab.interact() and lab.state.water == 1, "filled a flask at the spring")
	t.check(not lab.interact() and lab.state.water == 1, "the spring gives once")
	t.check(await _go(13.5, 3.0) and lab.swimming, "back into the river from the east bank")
	t.check(await _go(10.5, 3.0) and lab.cell() == Vector2i(0, 0), "swam west across the seam")
	t.check(max_depth < 0.15 and max_rise < 0.15 and min_step > 0.02,
		"westward: no sinking or snag (max below surface %.3f m, above %.3f m, slowest step %.3f m/frame)" % [max_depth, max_rise, min_step])
	t.check(await _go(7.5, 3.0), "climbed out on the west bank")
	await _step(Vector2.ZERO, 4)
	t.check(not lab.swimming and lab.player.is_on_floor() and absf(lab.player.global_position.y) < 0.08, "standing on the west bank")
	t.check(await _go(13.5, 2.0) and await _go(17.0, 2.0), "and across once more to the east bank")


func _climb_with_streaming() -> void:
	t.check(await _go(20.0, -10.95), "walked to the ladder foot")
	t.check(lab.cell() == Vector2i(1, -1), "ladder foot is in chunk (1, -1)")
	var loads: int = lab.loads
	var unloads: int = lab.unloads
	t.check(lab.interact() and lab.climbing, "E starts the climb")
	t.check(not lab.save_snapshot(), "no saving mid-climb")
	var frames := 0
	while lab.climbing and frames < 200:
		await _step(Vector2.DOWN, 1)   # input is ignored while climbing
		frames += 1
	await _step(Vector2.ZERO, 3)
	var p: Vector3 = lab.player.global_position
	t.check(not lab.climbing and p.y > 2.35 and lab.player.is_on_floor() and lab.cell() == Vector2i(1, -2),
		"reached the deck in chunk (1, -2)", str(p))
	t.check(lab.loads > loads and lab.unloads > unloads, "chunks loaded and freed during the climb (%d / %d)" % [lab.loads - loads, lab.unloads - unloads])
	t.check(lab.chunks.has(Vector2i(1, -1)) and lab.chunks.has(Vector2i(1, -2)), "both cliff chunks resident")


func _craft_and_climb_down() -> void:
	t.check(not lab.craft_at_camp(), "no crafting away from the camp")
	t.check(await _go(20.0, -15.0) and lab.craft_at_camp() and lab.state.rations == 1 and lab.state.fruit == 0 and lab.state.water == 0,
		"crafted a ration at the lookout (fruit + water)")
	t.check(not lab.craft_at_camp(), "nothing left to craft")
	t.check(await _go(20.0, -12.55), "back to the ladder top")
	var loads: int = lab.loads
	t.check(lab.interact() and lab.climbing and not lab.climb_up, "E starts the descent")
	var frames := 0
	while lab.climbing and frames < 200:
		await _step(Vector2.ZERO, 1)
		frames += 1
	await _step(Vector2.ZERO, 4)
	var p: Vector3 = lab.player.global_position
	t.check(p.y < 0.1 and lab.player.is_on_floor() and lab.cell() == Vector2i(1, -1) and lab.loads > loads,
		"down at the foot; chunks streamed back during the descent (%d loaded)" % (lab.loads - loads), str(p))


func _leave_and_return() -> void:
	t.check(await _go(26.0, -9.0) and await _go(62.0, -9.0, 1400), "walked far east")
	t.check(not lab.chunks.has(Vector2i(0, 0)) and not lab.chunks.has(Vector2i(1, 0)) and lab.resident_sources().is_empty(),
		"the source chunks were freed", str(lab.chunks.keys()))
	t.check(await _go(17.0, -9.0, 1400) and await _go(17.0, 1.5), "walked back")
	t.check(lab.resident_sources() == ["fruit_west_b"],
		"rebuilt chunks: spring and first fruit stay gathered", str(lab.resident_sources()))
	t.check(await _go(17.3, 3.0) and not lab.interact() and lab.state.water == 0, "spring gives nothing again")
	t.check(await _go(13.5, 3.0) and await _go(7.5, 3.0) and await _go(3.0, 4.2) and not lab.interact() and lab.state.fruit == 0,
		"first fruit gives nothing again")


func _save_close_reopen() -> void:
	t.check(await _go(5.0, -6.0) and lab.interact() and lab.state.fruit == 1, "gathered the second fruit")
	t.check(await _go(8.6, -2.0) and await _go(12.2, -2.0) and lab.swimming, "swimming on the seam")
	var at: Vector3 = lab.player.global_position
	var hunger: float = lab.state.hunger
	t.check(lab.save_snapshot() and FileAccess.file_exists(SAVE), "K saved while swimming")
	lab.queue_free()
	await t.process_frame
	await _open()
	var p: Vector3 = lab.player.global_position
	t.check(Vector2(p.x - at.x, p.z - at.z).length() < 0.05 and absf(p.y - lab.SWIM_Y) < 0.15 and lab.swimming,
		"reopened: same spot, still afloat", "%s vs %s" % [p, at])
	t.check(lab.state.fruit == 1 and lab.state.water == 0 and lab.state.rations == 1 and absf(lab.state.hunger - hunger) < 0.02,
		"reopened: supplies and needs restored")
	t.check(lab.state.is_gathered("fruit_west_a") and lab.state.is_gathered("fruit_west_b") and lab.state.is_gathered("spring_east")
		and lab.resident_sources().is_empty(), "reopened: gathered sources stay gathered")
	t.check(await _go(16.5, -2.0), "swam on to the east bank after reopening")
	t.check(lab.eat_ration() and lab.state.rations == 0, "ate the ration")


func _bad_save_kept() -> void:
	lab.queue_free()
	await t.process_frame
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string('{"version": 1, "seed": 3104, "position": [0, 0, 0], "gathered": ["no_such_source"], "fruit": 0, "water": 0, "rations": 0, "hunger": 50, "thirst": 50}')
	f.close()
	var text := FileAccess.get_file_as_string(SAVE)
	await _open()
	t.check(lab.message.begins_with("Could not load save") and lab.state.gathered.is_empty()
		and lab.player.global_position.distance_to(lab.PLAYER_START) < 0.3, "invalid save: fresh start", lab.message)
	t.check(FileAccess.get_file_as_string(SAVE) == text, "invalid save file left untouched")
