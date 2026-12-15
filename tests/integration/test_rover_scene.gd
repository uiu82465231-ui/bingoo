extends "res://tests/integration/test_lookout_survey.gd"
## Phase 4A rover in the main scene (F5), real physics at 60 Hz, sim input.
## Locked before the survey, repair with 2 cells, board (queued orders
## dropped), drive the ForkBand east through the forest gap and the quarry
## road across the x = 28 chunk seam, stopping distances on the straight and
## at the seam, wall/boulder, river edge and steep ramp blocks, exit checks
## (blocked exit keeps driving), mine at the quarry, load cargo, drive back,
## unload into the locker and craft a cell from the hauled ore. Saves while
## driving and parked with cargo, chunk unload and return, recovery from bad
## positions, Spore moon round trip, going down at the wheel, and old saves.

const ROVER_SAVE := "user://test_saves/rover_it.json"
const QUARRY_FIXTURE := "res://tests/fixtures/saves/save_v3_rover_quarry.json"

var heights: Array[float] = []


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = ROVER_SAVE
	scene.saver = SaveService.new(ROVER_SAVE)
	scene.saver.delete_save()
	await _layout_and_lock()
	await _repair_and_board()
	await _stopping_on_straight()
	await _gap_road_and_seam()
	await _pit_obstacles_and_exit()
	await _mine_and_load()
	await _save_while_driving()
	await _chunk_unload_and_return()
	await _drive_home_unload_craft()
	await _land_limits()
	await _blocked_exit()
	await _reload_parked_with_cargo()
	await _recovery()
	await _moon_round_trip()
	await _down_at_the_wheel()
	await _old_save()
	await _quarry_fixture()
	await _wall_side_board()
	await _pond_passage()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func V() -> RoverController:
	return scene.rover_ctl


func body() -> CharacterBody3D:
	return V().body


func _rover_point(n: String) -> Vector3:
	return (body().get_node(n) as Node3D).global_position


## Stand beside the rover seat (or the cargo hold) and face it.
func _at_rover(n := "Seat") -> void:
	var p := _rover_point(n)
	if n == "Seat":
		# The seat point is the rover centre: stand on a checked exit spot.
		var spot = V().find_exit_spot()
		await _place(spot if spot != null else p + Vector3(-1.6, 0, 0), p)
		return
	var out := (p - body().global_position)
	out.y = 0.0
	out = out.normalized()
	await _place(p + out * 0.6, p)


func _heading_to(target: Vector3) -> float:
	var d := target - body().global_position
	var want := atan2(d.x, d.z)
	return wrapf(want - body().rotation.y, -PI, PI)


## Steer toward each point in turn at the given throttle (sim input).
func _drive(points: Array, throttle := 1.0, max_frames := 1500) -> bool:
	var frames := 0
	for p: Vector3 in points:
		while frames < max_frames:
			var d := Vector2(p.x - body().global_position.x, p.z - body().global_position.z)
			if d.length() < 0.8:
				break
			var diff := _heading_to(p)
			var steer := -clampf(diff * 2.5, -1.0, 1.0)
			var th := throttle if absf(diff) < 1.0 else 0.45
			player.sim_move = Vector2(steer, -th)
			await t.physics_frame
			heights.append(body().global_position.y)
			frames += 1
	player.sim_move = Vector2.ZERO
	await t.physics_frame
	var last: Vector3 = points[-1]
	return Vector2(last.x - body().global_position.x, last.z - body().global_position.z).length() < 1.2


func _stop() -> int:
	var n := 0
	V().sim_handbrake = true
	while absf(V().speed) > 0.01 and n < 300:
		await t.physics_frame
		n += 1
	V().sim_handbrake = false
	await _frames(2)
	return n


func _brake_distance() -> float:
	var a := body().global_position
	player.sim_move = Vector2(0, 1)   # S: brake
	var n := 0
	while V().speed > 0.05 and n < 240:
		await t.physics_frame
		n += 1
	player.sim_move = Vector2.ZERO
	var d := Vector2(body().global_position.x - a.x, body().global_position.z - a.z).length()
	await _stop()
	return d


func _accelerate_east(frames: int) -> void:
	for i in frames:
		var diff := _heading_to(body().global_position + Vector3(10, 0, 5.0 - body().global_position.z))
		player.sim_move = Vector2(-clampf(diff * 2.5, -1, 1), -1)
		await t.physics_frame


func _exit() -> bool:
	await _press(&"interact")
	await _frames(2)
	return not V().driving


func _board() -> void:
	await _at_rover("Seat")
	await _press(&"interact")
	await _frames(2)


# --- tests --------------------------------------------------------------------------

func _layout_and_lock() -> void:
	var bodies := scene.get_node("Level/ForestRoute").find_children("Rover", "CharacterBody3D", false, false)
	t.check(bodies.size() == 1 and body().global_position.distance_to(RoverState.BAY) < 0.05, "one rover, parked at the bay")
	t.check(scene.has_node("Level/ForestRoute/Quarry/Floor") and V().resident.is_empty(), "static quarry floor; quarry chunks not resident at the ship")
	# Visible from the end of the return ramp: on screen from there.
	await _place(Vector3(-8.9, 0, 2.0), Vector3(-6, 0, 2))
	await _frames(30)
	var cam := scene.camera_rig.camera
	var sp := cam.unproject_position(body().global_position + Vector3.UP * 0.8)
	var vp := scene.get_viewport().get_visible_rect().size
	t.check(not cam.is_position_behind(body().global_position) and Rect2(Vector2.ZERO, vp).has_point(sp),
		"rover bay on screen from the return-ramp bottom", str(sp))
	await _at_rover("Seat")
	t.check(scene.interact_target == V().seat and scene._prompt_text().contains("survey station online first"),
		"locked before the survey: prompt says why", scene._prompt_text())
	st().bag.add("battery", 2)
	await _press(&"interact")
	t.check(not st().rover.unlocked and st().bag.count("battery") == 2, "E does nothing before the survey; cells kept")
	# Survey done (rules path tested in the survey suites).
	for id in st().survey.part_ids():
		st().survey.gather_part(id, st().bag)
	st().survey.repair(st().bag)
	st().survey.note_shortcut()
	st().survey.arrive_at_ship()
	st().bag.remove({"battery": 1})
	await _frames(2)
	t.check(scene._prompt_text().contains("Repair rover") and scene._prompt_text().contains("have 1") and scene._prompt_text().contains("battery station"),
		"prompt lists the cells needed, what you have, and where to get them", scene._prompt_text())
	t.check(scene._objective_text().begins_with("Rover: Repair"), "objective points at the rover", scene._objective_text())
	await _press(&"interact")
	t.check(not st().rover.unlocked and st().bag.count("battery") == 1, "1 cell: not repaired, nothing used")


func _repair_and_board() -> void:
	# Replacement cells on foot: the landing cyan crafts one at the station.
	st().bag.add("ore_cyan", 2)
	var stn := _point("Level/Ship/BatteryStation/Use")
	await _place(Vector3(stn.x, 0.45, stn.z + 0.8), stn)
	await _press(&"craft")
	t.check(st().bag.count("battery") == 2, "second cell crafted at the station from 2 cyan")
	await _at_rover("Seat")
	await _press(&"interact")
	t.check(st().rover.unlocked and st().bag.count("battery") == 0, "rover repaired with exactly 2 cells")
	t.check(scene._prompt_text() == "[E] Drive rover", "prompt: drive", scene._prompt_text())
	# Orders queued before boarding: a dash request and a click order.
	player.request_dash()
	player.click_orders.place_order({"valid": true, "kind": "floor", "surface": Vector3(-3, 0, 12)})
	await _press(&"interact")
	t.check(V().driving and player.in_vehicle and not player.visible and scene.camera_rig.target == body(), "boarded: explorer hidden, camera on the rover")
	t.check(not player.click_orders.has_method("is_active") or not player.click_orders.is_active(), "click order dropped on boarding")
	t.check(scene._prompt_text().begins_with("DRIVING") and scene._prompt_text().contains("E get out"), "HUD shows the driving keys", scene._prompt_text())
	player.hp = player.max_hp
	player.take_hit(2)
	t.check(player.hp == player.max_hp, "no damage while aboard")
	# Leave right away: nothing queued fires afterwards.
	player.sim_shoot = true
	var shots := player.last_shot.duplicate()
	t.check(await _exit(), "E with the rover standing: out")
	var at := player.global_position
	await _frames(20)
	t.check(player.visible and not player.in_vehicle and scene.camera_rig.target == player, "on foot: visible, camera back on the explorer")
	t.check(at.distance_to(player.global_position) < 0.05 and not player.dash.is_active(), "no dash or click move after leaving",
		"%s -> %s" % [at, player.global_position])
	t.check(player.last_shot == shots, "held shoot does not fire until released")
	player.sim_shoot = false
	await _frames(2)
	t.check(player.is_on_floor() and absf(player.global_position.y) < 0.1 and body().global_position.distance_to(at) < 2.6,
		"exit spot is walkable floor beside the rover")
	await _board()
	t.check(V().driving, "boarded again")


func _stopping_on_straight() -> void:
	heights.clear()
	t.check(await _drive([Vector3(-3, 0, 5.0), Vector3(-1.0, 0, 5.0)], 0.6), "pulled out of the bay onto the fork band")
	await _accelerate_east(110)
	var top: float = V().speed
	var d := await _brake_distance()
	t.check(top > 7.5, "reaches top speed on the straight (%.2f m/s)" % top)
	var expect: float = top * top / (2.0 * float(st().db.tune("rover.brake", 10.0)))
	t.check(d > expect * 0.8 and d < expect + 0.6, "straight: S stops from %.1f m/s in %.2f m (expected ~%.2f)" % [top, d, expect])
	t.check(V().speed == 0.0 and absf(body().global_position.y) < 0.08, "stopped on the floor")
	# Reverse a little, then forward again.
	player.sim_move = Vector2(0, 1)
	await _frames(40)
	t.check(V().speed < -0.5, "S from standing reverses (%.2f m/s)" % V().speed)
	var s0: float = V().speed
	player.sim_move = Vector2(0, -1)
	await _frames(10)
	t.check(V().speed > s0 + 1.2 and V().speed <= 0.05, "W while reversing brakes first (%.2f -> %.2f)" % [s0, V().speed])
	await _stop()


func _gap_road_and_seam() -> void:
	heights.clear()
	var ok := await _drive([Vector3(16.0, 0, 5.0), Vector3(19.5, 0, 5.0), Vector3(21.5, 0, 5.0)], 1.0, 1200)
	t.check(ok, "drove the fork band east into the forest gap", str(body().global_position))
	t.check(V().resident.has("QuarryRoad") and V().resident.has("QuarryPit"), "both quarry chunks stream in around the rover")
	t.check(scene.forest_route.resident.is_empty() if "resident" in scene.forest_route else true, "west chunks are not kept around the rover")
	await _stop()
	# Approach the seam at speed and brake across it.
	var n := 0
	while body().global_position.x < V().SEAM_X - 1.6 and n < 200:
		await _accelerate_east(1)
		n += 1
	var top: float = V().speed
	var x0 := body().global_position.x
	var d := await _brake_distance()
	var x1 := body().global_position.x
	var expect: float = top * top / (2.0 * float(st().db.tune("rover.brake", 10.0)))
	t.check(top > 6.0 and x0 < V().SEAM_X and x1 > V().SEAM_X, "braked across the x 28 seam (%.1f -> %.1f)" % [x0, x1])
	t.check(d > expect * 0.8 and d < expect + 0.6, "seam: stops from %.1f m/s in %.2f m (expected ~%.2f)" % [top, d, expect])
	var lo: float = heights.min() if not heights.is_empty() else 0.0
	var hi: float = heights.max() if not heights.is_empty() else 0.0
	t.check(absf(lo) < 0.06 and absf(hi) < 0.06, "floor height steady along fork band, gap and road (%.3f..%.3f)" % [lo, hi])
	t.check(V().distance_driven > 20.0, "odometer counts the drive (%.1f m)" % V().distance_driven)


func _pit_obstacles_and_exit() -> void:
	# Straight into boulder A (31.5, 2): stops, no tunnelling.
	await _drive([Vector3(30.2, 0, 4.2)], 0.5)
	await _stop()
	for i in 90:
		var diff := _heading_to(Vector3(31.5, 0, 2.0))
		player.sim_move = Vector2(-clampf(diff * 2.5, -1, 1), -1)
		await t.physics_frame
	player.sim_move = Vector2.ZERO
	var p := body().global_position
	t.check(p.distance_to(Vector3(31.5, 0, 2.0)) > 1.0 and absf(V().speed) < 1.5 and absf(p.y) < 0.1, "boulder stops the rover", str(p))
	await _stop()
	t.check(await _drive([Vector3(30.0, 0, 6.6)], 0.5), "backed off and lined up by the ore", str(body().global_position))
	await _stop()
	t.check(await _exit(), "out beside the quarry ore")
	t.check(absf(player.global_position.y) < 0.1 and player.global_position.x > 28.0, "standing on the quarry floor")


func _mine_and_load() -> void:
	var ore := Vector3(33.0, 0, 6.6)
	# Rover parked right beside the ore: facing the ore, E mines (not boards).
	var keep := body().global_position
	var keep_yaw := body().rotation.y
	V()._place(Vector3(31.2, -0.05, 5.6), PI * 0.5)
	await _place(Vector3(31.8, 0, 6.6), ore)
	t.check(scene.interact_target != null and scene.interact_target.kind == "ore", "facing the ore beside the rover: the ore is the E target",
		str(scene.interact_target.kind if scene.interact_target else null))
	await _place(Vector3(31.8, 0, 6.6), Vector3(31.2, 0, 5.6))
	t.check(scene.interact_target != null and scene.interact_target.kind.begins_with("rover"), "facing the rover: the rover is")
	V()._place(keep, keep_yaw)
	await _frames(2)
	await _place(ore + Vector3(-1.2, 0, 0), ore)
	var got := 0
	for i in 3:
		var before := st().bag.count("ore_cyan")
		await _press(&"interact")
		await _frames(40)
		got += st().bag.count("ore_cyan") - before
	t.check(got == 3 and int(st().ore_charges.quarry_cyan_a) == 3, "mined 3 cyan at quarry_cyan_a (3 left)")
	await _at_rover("Cargo")
	t.check(scene.interact_target == V().cargo_point and scene._prompt_text().contains("Load ore from bag"), "cargo prompt away from the bay", scene._prompt_text())
	await _press(&"interact")
	t.check(st().rover.cargo.count("ore_cyan") == 3 and st().bag.count("ore_cyan") == 0
		and scene.hud.toast_text().contains("Loaded 3 Cyan ore"), "E: 3 cyan into the cargo, toast shows the amount", scene.hud.toast_text())
	if SpriteManifest.study_id() == "B":
		t.check(body().get_node("Visual/PortCase").visible, "case appears on loading")
	await _press(&"interact")
	t.check(st().rover.cargo.count("ore_cyan") == 3 and scene.hud.toast_text().contains("No ore"), "second E moves nothing")
	await _press(&"craft")
	t.check(st().bag.count("ore_cyan") == 3 and st().rover.cargo.is_empty() and scene.hud.toast_text().contains("Took 3"), "C: cargo back into the bag")
	if SpriteManifest.study_id() == "B":
		t.check(not body().get_node("Visual/PortCase").visible, "case clears after unloading")
	await _press(&"interact")
	t.check(st().rover.cargo.count("ore_cyan") == 3, "and loaded again")


func _save_while_driving() -> void:
	await _board()
	t.check(await _drive([Vector3(29.0, 0, 5.0)], 0.5), "driving in the pit")
	await _stop()
	var at := body().global_position
	await _press(&"save_game")
	await _frames(2)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROVER_SAVE))
	var cp: Variant = GameState1B.array_to_vec(saved.checkpoint_position)
	t.check(saved.rover.position != null and GameState1B.array_to_vec(saved.rover.position).distance_to(at) < 0.05,
		"save while driving: rover saved where it stands")
	t.check(cp != null and cp.distance_to(at) < 2.6 and cp.distance_to(at) > 1.0, "explorer saved on the exit spot beside it", str(cp))
	scene.load_game()
	await _frames(3)
	t.check(not V().driving and player.visible and player.global_position.distance_to(at) < 2.6 and body().global_position.distance_to(at) < 0.05,
		"reload: on foot beside the rover (documented rule)")
	t.check(st().rover.cargo.count("ore_cyan") == 3 and scene.hud.toast_text() == "Save loaded", "cargo intact, plain load", scene.hud.toast_text())


func _chunk_unload_and_return() -> void:
	var at := body().global_position
	await _place(Vector3(0, 0.45, 15.3), Vector3(0, 0.45, 12))
	await _frames(4)
	t.check(V().resident.is_empty() and V().unloads >= 2, "walked away: quarry chunks freed")
	await _place(Vector3(24.0, 0, 5.0), Vector3(30, 0, 5))
	await _frames(4)
	t.check(V().resident.has("QuarryRoad") and V().resident.has("QuarryPit") and body().global_position.distance_to(at) < 0.02 and st().rover.cargo.count("ore_cyan") == 3,
		"back: chunks streamed in, rover and cargo where they were")


func _drive_home_unload_craft() -> void:
	await _board()
	var ok := await _drive([Vector3(26.0, 0, 5.0), Vector3(19.5, 0, 5.0), Vector3(8.0, 0, 5.0), Vector3(-1.5, 0, 5.2), Vector3(-3.0, 0, 7.0)], 0.8, 1800)
	await _stop()
	t.check(ok and V().in_bay(), "drove back into the rover bay", str(body().global_position))
	t.check(V().resident.is_empty(), "quarry chunks freed behind the rover")
	t.check(await _exit(), "parked in the bay")
	await _at_rover("Cargo")
	t.check(scene._prompt_text().contains("Unload ore into the ship locker"), "cargo prompt in the bay", scene._prompt_text())
	var before := st().locker.count("ore_cyan")
	await _press(&"interact")
	t.check(st().locker.count("ore_cyan") == before + 3 and st().rover.cargo.is_empty() and st().rover.delivered
		and scene.hud.toast_text().contains("Unloaded 3 Cyan ore"), "E: 3 cyan into the ship locker", scene.hud.toast_text())
	await _press(&"interact")
	t.check(st().locker.count("ore_cyan") == before + 3 and scene.hud.toast_text().contains("empty"), "repeat E moves nothing")
	t.check(scene._objective_text().contains("Craft a battery cell"), "objective: craft", scene._objective_text())
	var stn := _point("Level/Ship/BatteryStation/Use")
	await _place(Vector3(stn.x, 0.45, stn.z + 0.8), stn)
	var cells := st().bag.count("battery")
	await _press(&"craft")
	t.check(st().bag.count("battery") == cells + 1 and st().locker.count("ore_cyan") == before + 1 and st().rover.crafted,
		"craft used the hauled cyan: +1 cell in the bag, haul complete")
	t.check(not scene._objective_text().begins_with("Rover"), "rover objective done", scene._objective_text())


func _land_limits() -> void:
	# River edge: drive west along z 7 at the trench (east bank x -11),
	# south of the landing cyan rock.
	await _board()
	await _drive([Vector3(-4.5, 0, 6.0), Vector3(-7.0, 0, 7.0)], 0.6)
	await _drive([Vector3(-15.0, 0, 7.0)], 1.0, 300)
	await _stop()
	var p := body().global_position
	t.check(p.x > -11.0 + HALF_X() and absf(p.y) < 0.1 and V().last_block == "water ahead", "river edge: the rover stops on the bank (%s)" % V().last_block, str(p))
	t.check(V().find_exit_spot() != null and V().find_exit_spot().x > -11.0, "exit spot is on land, not the water side")
	# Steep: the ship ramp (16.7 deg) from the north.
	await _drive([Vector3(-3.0, 0, 9.0), Vector3(0.0, 0, 9.5)], 0.6)
	await _drive([Vector3(0.0, 0, 15.0)], 0.8, 240)
	await _stop()
	p = body().global_position
	t.check(p.z < 11.6 and absf(p.y) < 0.1, "ship ramp too steep: rover stays on the ground (%s)" % V().last_block, str(p))
	# Steeper still: the survey return ramp from its bottom.
	await _drive([Vector3(-6.5, 0, 6.0), Vector3(-7.5, 0, 2.0)], 0.6, 900)
	await _drive([Vector3(-14.0, 0, 2.0)], 0.8, 300)
	await _stop()
	p = body().global_position
	t.check(p.y < 0.2 and p.x > -10.2, "survey ramp too steep: the rover does not climb it", str(p))
	t.check(await _drive([Vector3(-6.5, 0, 4.5), Vector3(-3.0, 0, 6.0), Vector3(-3.0, 0, 7.2)], 0.5, 900), "back to the bay", str(body().global_position))
	await _stop()


func HALF_X() -> float:
	return 0.8


func _blocked_exit() -> void:
	# A cage of crates around the rover: no walkable spot beside it.
	var cage := StaticBody3D.new()
	cage.collision_layer = 1
	scene.add_child(cage)
	var b := body().global_position
	for off in [Vector3(-1.6, 0.6, 0), Vector3(1.6, 0.6, 0), Vector3(0, 0.6, -2.2), Vector3(0, 0.6, 2.2)]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.2 if off.x == 0 else 0.8, 1.2, 0.8 if off.x == 0 else 5.4)
		cs.shape = bs
		cs.position = b + off
		cage.add_child(cs)
	await _frames(2)
	await _press(&"interact")
	t.check(V().driving and scene.hud.toast_text().contains("Can't get out here"), "no safe spot: stays driving and says why", scene.hud.toast_text())
	cage.queue_free()
	await _frames(2)
	t.check(await _exit(), "cage gone: out")


func _reload_parked_with_cargo() -> void:
	st().bag.add("ore_violet", 1)
	await _at_rover("Cargo")
	# In the bay E unloads; load from outside the bay instead (rules tested in the unit suite).
	st().rover.load_from(st().bag)
	await _press(&"save_game")
	var pos := body().global_position
	scene.load_game()
	await _frames(3)
	t.check(st().rover.cargo.count("ore_violet") == 1 and body().global_position.distance_to(pos) < 0.05 and not V().driving,
		"reload parked with cargo: rover and cargo kept")
	if SpriteManifest.study_id() == "B":
		t.check(body().get_node("Visual/PortCase").visible, "loaded case restored")


func _write_rover(pos: Array, cp: Vector3) -> void:
	scene.save_game()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROVER_SAVE))
	d.rover.position = pos
	d.checkpoint_position = GameState1B.vec_to_array(cp)
	d.location = "planet"
	var f := FileAccess.open(ROVER_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func _recovery() -> void:
	for bad in [[-12.25, 0.0, 8.0], [500.0, 0.0, 500.0], [3.0, 1.6, 0.0], [-18.0, 2.4, -2.0]]:
		await _write_rover(bad, Vector3(-5.0, 0, 6.0))
		scene.load_game()
		await _frames(3)
		var n := scene.get_node("Level/ForestRoute").find_children("Rover", "CharacterBody3D", false, false).size()
		t.check(body().global_position.distance_to(RoverState.BAY) < 0.05 and n == 1 and st().rover.cargo.count("ore_violet") == 1,
			"rover at %s recovered to the bay: one rover, cargo intact" % str(bad))
	t.check(scene.hud.toast_text().contains("Rover recovered"), "the player is told", scene.hud.toast_text())
	# Falling out of the world while driving also lands it in the bay.
	await _board()
	body().global_position = Vector3(5, -3, 5)
	await _frames(3)
	t.check(body().global_position.distance_to(RoverState.BAY) < 0.3, "fell below the world while driving: back in the bay")
	await _stop()
	await _exit()


func _moon_round_trip() -> void:
	var pos := body().global_position
	await _at_cockpit()
	t.check(scene.phase2b.travel_to("spore_moon") and st().planet_id == "spore_moon", "flew to the Spore moon", scene.hud.toast_text())
	if st().planet_id != "spore_moon":
		return
	t.check(not body().is_visible_in_tree() and not body().can_process() and not V().seat.can_use_from(V().seat.global_position, Vector3.FORWARD),
		"rover hidden and unusable on the moon")
	scene.phase2b.travel_to("forest_planet")
	await _frames(3)
	await _place(Vector3(-1.0, 0, 9.0), Vector3(-3, 0, 7))
	t.check(st().planet_id == "forest_planet" and body().is_visible_in_tree() and body().global_position.distance_to(pos) < 0.05
		and st().rover.cargo.count("ore_violet") == 1, "home again: rover and cargo as left")


func _down_at_the_wheel() -> void:
	await _board()
	await _drive([Vector3(-3.0, 0, 5.0), Vector3(2.0, 0, 5.0)], 0.6)
	await _stop()
	var at := body().global_position
	scene._on_player_downed()
	t.check(not V().driving and player.visible, "going down at the wheel: out of the rover first")
	await _frames(150)
	t.check(not scene.dying and body().global_position.distance_to(at) < 0.05 and st().rover.cargo.count("ore_violet") == 1,
		"after the death the rover waits where it was, cargo kept")


func _old_save() -> void:
	var f := FileAccess.open(PRESURVEY, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	t.check(not d.has("rover"), "fixture has no rover block")
	var w := FileAccess.open(ROVER_SAVE, FileAccess.WRITE)
	w.store_string(JSON.stringify(d))
	w.close()
	scene.load_game()
	await _frames(3)
	t.check(scene.load_status == SaveService.Status.OK and not st().rover.unlocked and body().global_position.distance_to(RoverState.BAY) < 0.05,
		"pre-rover save: broken rover at the bay")


func _quarry_fixture() -> void:
	# Written by the Phase 4A build: rover parked in the pit with 3 cyan aboard.
	var w := FileAccess.open(ROVER_SAVE, FileAccess.WRITE)
	w.store_string(FileAccess.get_file_as_string(QUARRY_FIXTURE))
	w.close()
	scene.load_game()
	await _frames(3)
	t.check(scene.load_status == SaveService.Status.OK and scene.hud.toast_text() == "Save loaded", "Phase 4A fixture loads as is", scene.hud.toast_text())
	t.check(body().global_position.distance_to(Vector3(30.0, -0.05, 5.0)) < 0.05 and st().rover.cargo.count("ore_cyan") == 3
		and V().resident.has("QuarryRoad") and V().resident.has("QuarryPit") and player.global_position.distance_to(Vector3(30.2, 0, 6.55)) < 0.1,
		"fixture: rover in the pit with its cargo, explorer beside it, quarry streamed")
	t.check(scene._objective_text().begins_with("Rover: Drive the cargo back"), "fixture objective: drive the cargo home", scene._objective_text())
	await _board()
	t.check(V().driving and await _drive([Vector3(26.0, 0, 5.0)], 0.6), "fixture: drives off")
	await _stop()
	await _exit()


## Found in the 4B Web QA: parked with the (old) driver side against the pit's
## west wall, the seat could not be reached. Boarding works from any side.
func _wall_side_board() -> void:
	if V().driving:
		await _stop()
		await _exit()
	V()._place(Vector3(29.85, -0.05, 8.0), 0.0)
	st().rover.park(Vector3(29.85, -0.05, 8.0), 0.0)
	await _frames(3)
	var spot = V().find_exit_spot()
	t.check(spot != null and spot.x > 30.5, "against the west wall: the free side is the exit", str(spot))
	await _place(spot, body().global_position)
	t.check(scene.interact_target == V().seat and scene._prompt_text() == "[E] Drive rover", "seat reachable from the open side", scene._prompt_text())
	await _press(&"interact")
	t.check(V().driving, "boarded from the open side")
	await _stop()
	await _exit()


## Drive with the normal steering helper; fail on a stall (no progress for
## 60 frames with the throttle on). Returns {ok, end, stalled_at, frames}.
func _pass(points: Array, throttle := 0.8, max_frames := 1500) -> Dictionary:
	var n := 0
	var still := 0
	var last := body().global_position
	var stalled = null
	for p: Vector3 in points:
		while n < max_frames:
			var d := Vector2(p.x - body().global_position.x, p.z - body().global_position.z)
			if d.length() < 0.8:
				break
			var diff := _heading_to(p)
			player.sim_move = Vector2(-clampf(diff * 2.5, -1.0, 1.0), -(throttle if absf(diff) < 1.0 else 0.45))
			await t.physics_frame
			n += 1
			var now := body().global_position
			still = still + 1 if now.distance_to(last) < 0.004 else 0
			last = now
			if still >= 60 and stalled == null:
				stalled = now
		if stalled != null:
			break
	player.sim_move = Vector2.ZERO
	await _stop()
	var end: Vector3 = points[-1]
	var e := body().global_position
	return {"ok": stalled == null and Vector2(end.x - e.x, end.z - e.z).length() < 1.2, "end": e, "stalled_at": stalled, "frames": n}


func _start_at(p: Vector3, yaw: float) -> void:
	if V().driving:
		await _stop()
		await _exit()
	V()._place(p, yaw)
	st().rover.park(p, yaw)
	await _frames(2)
	V().board()
	await _frames(2)


## Found in the 4B Web QA: the rover stalled on the pond bank's corners at the
## ends of the fork-band passage (2.45 m free between the bank and the camp).
## Guides chamfer the corners; drive it both ways, centred and off-centre.
func _pond_passage() -> void:
	var guides := scene.get_node_or_null("Level/Pond/PassageGuides")
	t.check(guides != null and guides.get_child_count() == 5, "passage guides in the level")
	var cases := [
		["east, centred", Vector3(6, -0.05, 5.3), PI * 0.5, [Vector3(19.5, 0, 5.3)]],
		["east, hugging the pond", Vector3(6, -0.05, 4.6), PI * 0.5, [Vector3(19.5, 0, 4.6)]],
		["east, hugging the camp", Vector3(6, -0.05, 6.0), PI * 0.5, [Vector3(16.5, 0, 6.0), Vector3(20.0, 0, 5.2)]],
		["east, from the bay", Vector3(-1.5, -0.05, 5.2), PI * 0.5, [Vector3(8, 0, 5.0), Vector3(19.5, 0, 5.0)]],
		["west, centred", Vector3(22, -0.05, 5.0), -PI * 0.5, [Vector3(19.5, 0, 5.3), Vector3(6, 0, 5.3)]],
		["west, hugging the pond", Vector3(22, -0.05, 4.6), -PI * 0.5, [Vector3(6, 0, 4.6)]],
		["west, hugging the camp", Vector3(22, -0.05, 6.0), -PI * 0.5, [Vector3(6, 0, 6.0)]],
		["west, the Web route (26,5) -> (19.5,5) -> (8,5)", Vector3(26, -0.05, 5.0), -PI * 0.5, [Vector3(19.5, 0, 5.0), Vector3(8, 0, 5.0)]],
		["west, drifting into the detour-trail mouth", Vector3(24, -0.05, 5.0), -PI * 0.5, [Vector3(19.0, 0, 3.8), Vector3(8, 0, 5.0)]],
		["south down the detour trail, then west", Vector3(17.75, -0.05, -2.0), 0.0, [Vector3(17.75, 0, 2.6), Vector3(8, 0, 5.0)]],
	]
	for c in cases:
		await _start_at(c[1], c[2])
		var r: Dictionary = await _pass(c[3])
		t.check(r.ok, "pond passage %s: through without a stall" % c[0],
			"end %s stalled at %s after %d frames" % [r.end, r.stalled_at, r.frames])
	# Into the pond's east side on purpose: blocked (water), then reverse out.
	await _start_at(Vector3(18.4, -0.05, 3.0), -PI * 0.5)
	player.sim_move = Vector2(0, -0.8)
	await _frames(90)
	player.sim_move = Vector2.ZERO
	var p := body().global_position
	t.check(p.x > 16.5 and absf(p.y) < 0.1, "straight into the pond side: the bank stops the rover on land", str(p))
	player.sim_move = Vector2(-1.0, 1.0)
	await _frames(70)
	player.sim_move = Vector2.ZERO
	await _stop()
	var r2: Dictionary = await _pass([Vector3(8, 0, 5.0)])
	t.check(r2.ok, "reverse and steer: then through the passage", "end %s stalled at %s" % [r2.end, r2.stalled_at])
	await _stop()
	await _exit()
	V()._place(RoverState.BAY, RoverState.BAY_YAW)
	st().rover.recall()
	await _frames(2)
	# On foot: the band and the detour trail are still walkable.
	await _place(Vector3(6, 0, 5.3), Vector3(10, 0, 5.3))
	t.check(await _walk([Vector3(19.0, 0, 5.3)], 900), "walk east through the passage")
	t.check(await _walk([Vector3(17.75, 0, 3.0), Vector3(17.75, 0, -4.5)], 1200), "walk up the detour trail past the guides")
	t.check(await _walk([Vector3(17.75, 0, 4.8), Vector3(6, 0, 4.8)], 1400), "walk back west through the passage")
