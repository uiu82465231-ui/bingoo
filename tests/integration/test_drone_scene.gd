extends "res://tests/integration/test_rover_scene.gd"
## Phase 4B survey drone in the main scene (F5), real physics at 60 Hz, sim
## input. From a new game: survey (rules), rover repaired with the survey
## cells, replacement cells mined and crafted on foot, drone set up at the
## cradle, launch (refused on the ship), fly east across the quarry chunk
## seams while the explorer waits at the bay, scan the hidden vein (pin), scan
## again (same pin), K + reload mid-flight, auto-return at the range limit and
## on low energy (held keys do nothing after), hurt/down/moon/bad position,
## drive the rover to the pin, mine the vein out, chunk unload and return
## (no extra ore), haul to the bay, unload, craft. Old saves start locked.

const DRONE_SAVE := "user://test_saves/drone_it.json"
const VEIN := Vector3(32.0, 0.0, -7.0)


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = DRONE_SAVE
	scene.saver = SaveService.new(DRONE_SAVE)
	scene.saver.delete_save()
	await _new_game_to_cradle()
	await _launch_rules()
	await _fly_and_scan()
	await _save_mid_flight()
	await _auto_returns_and_input()
	await _hurt_moon_and_bad_position()
	await _drive_to_pin_and_mine()
	await _vein_after_unload()
	await _haul_and_craft()
	await _old_saves()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func D() -> DroneController:
	return scene.drone_ctl


func _fly_to(target: Vector3, max_frames := 900) -> bool:
	for i in max_frames:
		if D().mode != DroneController.FLYING:
			break
		var d := Vector2(target.x - D().body.global_position.x, target.z - D().body.global_position.z)
		if d.length() < 0.8:
			break
		player.sim_move = d.normalized() if d.length() > 2.0 else d.normalized() * 0.4
		await t.physics_frame
	player.sim_move = Vector2.ZERO
	await _frames(20)
	var p := D().body.global_position
	return Vector2(target.x - p.x, target.z - p.z).length() < 1.5


func _wait_docked(max_frames := 900) -> int:
	var n := 0
	while D().flying() and n < max_frames:
		await t.physics_frame
		n += 1
	await _frames(2)
	return n


func _drone_bodies() -> int:
	return scene.get_node("Level/ForestRoute").find_children("Drone", "Node3D", false, false).size()


func _mine_at(ore: Vector3, times: int, item := "ore_cyan") -> int:
	await _place(ore + Vector3(0.0, 0, 1.25), ore)
	var got := 0
	for i in times:
		var before := st().bag.count(item)
		await _press(&"interact")
		await _frames(40)
		got += st().bag.count(item) - before
	return got


# --- tests --------------------------------------------------------------------------

func _new_game_to_cradle() -> void:
	var cradle := scene.get_node("Level/ForestRoute/Quarry/DroneCradle") as Node3D
	t.check(_drone_bodies() == 1 and not D().body.visible and not (cradle.get_node("Visual") as Node3D).visible
		and not D().cradle_use.enabled, "new game: one drone body, stowed; cradle hidden before the rover runs")
	# Survey by the rules (Web/headless survey suites play it), reward cells.
	for id in st().survey.part_ids():
		st().survey.gather_part(id, st().bag)
	st().survey.repair(st().bag)
	st().survey.claim_reward(st().bag)
	st().survey.note_shortcut()
	st().survey.arrive_at_ship()
	await _at_rover("Seat")
	await _press(&"interact")
	t.check(st().rover.unlocked and st().bag.count("battery") == 0, "rover repaired with the survey reward cells")
	await _frames(2)
	t.check((cradle.get_node("Visual") as Node3D).visible and D().cradle_use.enabled, "after the repair the drone cradle shows at the bay")
	t.check(scene._objective_text().begins_with("Drone: Set up"), "objective: set up the drone", scene._objective_text())
	# Found in the 4B Web QA: the cradle stood beside the rover's east side
	# and took E from a player boarding there. Facing the rover boards it.
	await _place(Vector3(-0.9, 0, 6.9), body().global_position)
	t.check(scene.interact_target == V().seat, "east of the rover, facing it: E means the rover, not the cradle",
		str(scene.interact_target.kind if scene.interact_target else null))
	var cp := D().cradle_use.global_position
	await _place(cp + Vector3(0, 0, 1.0), cp)
	t.check(scene.interact_target == D().cradle_use and scene._prompt_text().contains("have 0") and scene._prompt_text().contains("battery station"),
		"cradle prompt: 2 cells, have 0, where to get them", scene._prompt_text())
	await _press(&"interact")
	t.check(not st().drone.unlocked and scene.hud.toast_text().contains("have 0"), "no cells: not set up")
	# Survey reward already spent: cells from landing cyan, on foot.
	var got: int = await _mine_at(_point("Level/Ores/cyan_landing_a"), 2) + await _mine_at(_point("Level/Ores/cyan_landing_b"), 2)
	t.check(got == 4, "4 cyan mined at the landing on foot")
	var stn := _point("Level/Ship/BatteryStation/Use")
	await _place(Vector3(stn.x, 0.45, stn.z + 0.8), stn)
	await _press(&"craft")
	await _press(&"craft")
	t.check(st().bag.count("battery") == 2, "2 cells crafted at the station")
	await _place(cp + Vector3(0, 0, 1.0), cp)
	await _press(&"interact")
	t.check(st().drone.unlocked and st().bag.count("battery") == 0 and scene.hud.toast_text().contains("G launches"), "drone set up with exactly 2 cells")
	t.check(scene._objective_text().begins_with("Drone: Launch"), "objective: launch and scan", scene._objective_text())


func _launch_rules() -> void:
	await _place(Vector3(0, 0.45, 15.3), Vector3(0, 0.45, 12))
	t.check(D().launch_block().contains("outside the ship") and not D().hud_line.text.contains("[G]"), "on the ship: no launch, no G hint")
	await _press(&"drone")
	t.check(not D().flying(), "G on the ship does nothing")
	await _place(Vector3(-1.0, 0, 5.0), Vector3(5, 0, 5))
	t.check(D().launch_block() == "" and D().hud_line.text.contains("[G] Launch drone"), "open ground: G hint shows", D().hud_line.text)


func _fly_and_scan() -> void:
	var at := player.global_position
	player.click_orders.place_order({"valid": true, "kind": "floor", "surface": Vector3(3, 0, 5)})
	await _press(&"drone")
	t.check(D().flying() and player.remote_control and scene.camera_rig.target == D().body and D().body.visible, "G: drone up, camera on it, explorer on hold")
	t.check(scene._prompt_text().begins_with("DRONE") and scene._prompt_text().contains("[G] Recall") and not scene._prompt_text().contains("[E] Scan"),
		"HUD: energy, range, fly and recall (no scan out of range)", scene._prompt_text())
	t.check(D().hud_line.text.contains("Scanner signal"), "scanner signal shown", D().hud_line.text)
	if SpriteManifest.study_id() == "B":
		var rotor := D().body.get_node("Visual/DroneSprite/Sprite") as Sprite3D
		var frames := {}
		for step in 12:
			await t.physics_frames(1)
			frames[rotor.texture] = true
		t.check(frames.size() == 4, "four survey rotor phases in flight")
	var seen := {}
	var pin_before := st().drone.pin
	var ok := false
	for leg in [Vector3(14, 0, 5.0), Vector3(26, 0, 5.0), Vector3(34.0, 0, 0.5), Vector3(32.0, 0, -5.5)]:
		ok = await _fly_to(leg)
		for id in V().resident:
			seen[id] = true
	t.check(ok, "flew east over the quarry to the hollow", str(D().body.global_position))
	t.check(seen.has("QuarryRoad") and seen.has("QuarryPit") and seen.has("QuarryHollow"), "road, pit and hollow chunks streamed around the drone", str(seen.keys()))
	t.check(player.global_position.distance_to(at) < 0.1 and player.is_on_floor(), "explorer still standing at the launch point")
	t.check(not player.click_orders.has_method("is_active") or not player.click_orders.is_active(), "click order from before launch dropped")
	t.check(D().scan_available() and scene._prompt_text().contains("[E] Scan"), "in range: [E] Scan offered", scene._prompt_text())
	t.check(pin_before == "", "no pin before the scan")
	await _press(&"interact")
	t.check(st().drone.pin == "hollow_cyan_vein" and st().drone.found == ["hollow_cyan_vein"] and D().pin_marker.visible
		and scene.hud.toast_text().contains("found and pinned"), "E: vein found, pinned", scene.hud.toast_text())
	var vein := _vein_node()
	t.check(vein != null and vein.enabled and vein.prop.visible and not (vein.get_node("Rubble") as Node3D).visible, "the vein is revealed")
	await _press(&"interact")
	t.check(st().drone.found.size() == 1 and st().drone.pin == "hollow_cyan_vein" and scene.hud.toast_text().contains("already pinned"), "scan again: same pin")
	t.check(D().hud_line.text.contains("PIN · Hollow cyan vein"), "pin line on the HUD", D().hud_line.text)


func _vein_node() -> OreNode:
	var hollow: Node = V().resident.get("QuarryHollow")
	return hollow.get_node_or_null("HollowCyanVein") as OreNode if hollow else null


func _save_mid_flight() -> void:
	var launch := D().launch_point
	t.check(D().flying(), "still flying before K")
	await _reload()
	t.check(not D().flying() and not player.remote_control and scene.camera_rig.target == player and not D().body.visible,
		"reload of a mid-flight save: on foot, drone stowed, camera on the explorer")
	t.check(player.global_position.distance_to(launch) < 0.3 and _drone_bodies() == 1, "explorer at the launch point; one drone",
		"%s vs %s" % [player.global_position, launch])
	t.check(st().drone.pin == "hollow_cyan_vein" and D().pin_marker.visible and D().launch_block() == "", "pin kept; the drone can launch again")


func _auto_returns_and_input() -> void:
	# Range limit: fly west and keep W held through the return.
	await _press(&"drone")
	var start := player.global_position
	player.sim_move = Vector2(-1, 0)
	var n := 0
	while D().mode == DroneController.FLYING and n < 900:
		await t.physics_frame
		n += 1
	t.check(D().mode == DroneController.RETURNING and D().return_reason == "range" and D().max_range_seen <= float(st().db.tune("drone.radius_m", 45)) + 0.01,
		"range limit: returns by itself (%.1f m)" % D().max_range_seen)
	player.sim_shoot = true
	var shots := player.last_shot.duplicate()
	await _wait_docked()
	t.check(not D().flying() and not player.remote_control and scene.camera_rig.target == player, "docked: control and camera back")
	await _frames(30)
	t.check(player.global_position.distance_to(start) < 0.05 and player.last_shot == shots, "held move and shoot keys do nothing after the return",
		"%s -> %s" % [start, player.global_position])
	player.sim_move = Vector2.ZERO
	player.sim_shoot = false
	await _frames(2)
	player.sim_move = Vector2(1, 0)
	await _frames(10)
	player.sim_move = Vector2.ZERO
	t.check(player.global_position.distance_to(start) > 0.3, "fresh press after release walks again")
	await _frames(2)
	# Low energy.
	await _press(&"drone")
	t.check(D().flying(), "launched again", "%s / %s" % [D().launch_block(), scene.hud.toast_text()])
	D().energy = float(st().db.tune("drone.low_energy_s", 10.0)) + 0.05
	await _frames(10)
	t.check(D().mode != DroneController.FLYING and D().return_reason == "low energy", "low energy: returns by itself",
		"%s %s" % [D().mode, D().return_reason])
	await _wait_docked()
	t.check(not D().flying() and D().auto_returns >= 2, "back after the low-energy return")


func _hurt_moon_and_bad_position() -> void:
	await _press(&"drone")
	player.take_hit(1)
	await _frames(2)
	t.check(not D().flying() and scene.hud.toast_text().contains("hit"), "hurt at the launch point: drone recalled at once")
	player.hp = player.max_hp
	await _press(&"drone")
	D().body.global_position = Vector3(NAN, 0, 0)
	await _frames(2)
	t.check(not D().flying() and _drone_bodies() == 1 and scene.camera_rig.target == player, "bad drone position: stowed, one drone, camera back")
	# Down mid-flight (bag emptied first so no Beacon blocks the moon trip below).
	st().bag.take_all()
	await _press(&"drone")
	t.check(D().flying(), "launched before going down", "%s / %s" % [D().launch_block(), scene.hud.toast_text()])
	scene._on_player_downed()
	await _frames(150)
	t.check(not D().flying() and not player.remote_control and not scene.dying, "going down mid-flight: drone stowed, revived normally",
		"flying %s remote %s dying %s" % [D().flying(), player.remote_control, scene.dying])
	t.check(st().drone.pin == "hollow_cyan_vein", "pin survives the death")
	await _at_cockpit()
	t.check(scene.phase2b.travel_to("spore_moon"), "flew to the Spore moon")
	await _frames(3)
	t.check(not D().pin_marker.visible and D().launch_block() != "" and not D().hud_line.visible, "moon: no pin, no drone")
	scene.phase2b.travel_to("forest_planet")
	await _frames(3)
	t.check(D().pin_marker.visible and st().drone.found == ["hollow_cyan_vein"], "home: pin back, scan kept")


func _drive_to_pin_and_mine() -> void:
	await _place(Vector3(-1.0, 0, 9.0), Vector3(-3, 0, 7))
	await _board()
	t.check(V().driving and D().launch_block() != "", "in the rover: no launch")
	await _frames(2)
	t.check(D().hud_line.text.contains("PIN") and scene._prompt_text().begins_with("DRIVING"), "pin on its own line while driving; prompt unchanged",
		D().hud_line.text)
	t.check(scene._objective_text().contains("Drive the rover to the pin"), "objective: drive to the pin", scene._objective_text())
	var ok := await _drive([Vector3(-3, 0, 5.0), Vector3(8, 0, 5.0), Vector3(19.5, 0, 5.0), Vector3(27.0, 0, 5.0), Vector3(34.0, 0, 3.5),
		Vector3(34.0, 0, -1.5), Vector3(33.2, 0, -4.6)], 0.6, 2400)
	await _stop()
	t.check(ok and V().resident.has("QuarryHollow"), "drove through the pit gap into the hollow", str(body().global_position))
	t.check(await _exit(), "out in the hollow")
	var got := await _mine_at(VEIN, 5)
	t.check(got == 4 and int(st().ore_charges.hollow_cyan_vein) == 0, "mined the vein out: 4 cyan, then nothing")
	t.check((_vein_node().get_node("Sign") as Label3D).text.contains("MINED OUT") and D().pin_text().contains("mined out"),
		"vein and pin say mined out", D().pin_text())


func _vein_after_unload() -> void:
	var cyan := st().bag.count("ore_cyan")
	await _place(Vector3(0, 0.45, 15.3), Vector3(0, 0.45, 12))
	await _frames(4)
	t.check(not V().resident.has("QuarryHollow"), "hollow chunk freed at the ship")
	await _place(VEIN + Vector3(0, 0, 1.25), VEIN)
	await _frames(4)
	t.check(V().resident.has("QuarryHollow") and not _vein_node().enabled, "back: the vein is still mined out")
	await _press(&"interact")
	await _frames(40)
	t.check(st().bag.count("ore_cyan") == cyan and int(st().ore_charges.hollow_cyan_vein) == 0, "no extra ore after the chunk came back")


func _haul_and_craft() -> void:
	await _at_rover("Cargo")
	await _press(&"interact")
	t.check(st().rover.cargo.count("ore_cyan") == 4 and st().bag.count("ore_cyan") == 0, "4 scanned cyan into the rover")
	await _board()
	var ok := await _drive([Vector3(34.0, 0, -1.5), Vector3(34.0, 0, 3.5), Vector3(26.0, 0, 5.0), Vector3(19.5, 0, 5.0), Vector3(8.0, 0, 5.0),
		Vector3(-1.5, 0, 5.2), Vector3(-3.0, 0, 7.0)], 0.7, 2400)
	await _stop()
	t.check(ok and V().in_bay(), "drove the ore back to the bay", str(body().global_position))
	await _exit()
	await _at_rover("Cargo")
	var before := st().locker.count("ore_cyan")
	await _press(&"interact")
	t.check(st().locker.count("ore_cyan") == before + 4 and st().drone.hauled, "unloaded into the locker: scanned ore delivered")
	var stn := _point("Level/Ship/BatteryStation/Use")
	await _place(Vector3(stn.x, 0.45, stn.z + 0.8), stn)
	var cells := st().bag.count("battery")
	await _press(&"craft")
	t.check(st().bag.count("battery") == cells + 1 and st().locker.count("ore_cyan") == before + 2 and st().drone.crafted,
		"craft_battery from the scanned ore: loop complete")
	t.check(not scene._objective_text().begins_with("Drone"), "drone objective done", scene._objective_text())
	await _reload()
	t.check(st().drone.crafted and st().drone.pin == "hollow_cyan_vein" and int(st().ore_charges.hollow_cyan_vein) == 0, "reload keeps it all")


func _old_saves() -> void:
	for fx in ["res://tests/fixtures/saves/save_v3_rover_quarry.json", "res://tests/fixtures/saves/save_v3_lookout_presurvey.json",
			"res://tests/fixtures/saves/save_v3_drone_start.json"]:
		var w := FileAccess.open(DRONE_SAVE, FileAccess.WRITE)
		w.store_string(FileAccess.get_file_as_string(fx))
		w.close()
		scene.load_game()
		await _frames(3)
		t.check(scene.load_status == SaveService.Status.OK and not st().drone.unlocked and st().drone.pin == "" and not D().pin_marker.visible
			and _drone_bodies() == 1, "%s (no drone block): drone locked, no pin" % fx.get_file())
	t.check(st().rover.unlocked and st().bag.count("battery") == 2 and D().cradle_use.enabled, "Web 4B start save: rover repaired, 2 cells, cradle shown")
