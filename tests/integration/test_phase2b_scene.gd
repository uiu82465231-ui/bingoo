extends RefCounted
## Phase 2B on the real forest_landing.tscn (Jolt physics, 60 Hz), starting
## from the real SaveV2 written by the 2A build: Star Map at the cockpit,
## fly to the Spore moon (Emberling without gear waits aboard, Lumen keeps
## working), walk where the forest ridge used to be, mine spore crystals,
## save + reload on the moon, craft and fit the rebreather, take Emberling
## out, save + reload, fly home with everything intact. Test-only save path.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SAVE := "user://test_saves/phase2b_it.json"
const V2_FIXTURE := "res://tests/fixtures/saves/save_v2_from_2a.json"

var t
var scene: ForestLanding
var player: PlayerController


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	SaveService.new(SAVE).delete_save()
	await _boot()
	await _test_scene_parts()
	await _test_load_2a_save_and_star_map()
	await _test_land_alone_and_mine()
	await _test_rebreather_and_ember_out()
	await _test_fly_home()
	scene.queue_free()
	await t.process_frame
	SaveService.new(SAVE).delete_save()


# --- harness -------------------------------------------------------------------

func _boot() -> void:
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE
	scene.load_save_on_start = false
	scene.enemy_ai_enabled = false
	scene.hide_os_cursor = false
	t.root.add_child(scene)
	t.current_scene = scene
	await t.physics_frames(4)
	player = scene.player
	player.use_sim_input = true
	player.use_sim_aim = true
	await t.physics_frames(2)


func st() -> GameState1B:
	return scene.state


func _press(action: StringName) -> void:
	scene.sim_press(action)
	await t.physics_frame
	await t.physics_frame


func _place(pos: Vector3, aim: Vector3) -> void:
	player.sim_move = Vector2.ZERO
	player.reset_to(pos)
	player.sim_aim_point = aim
	await t.physics_frames(4)


func _walk(points: Array, max_frames := 1200) -> bool:
	var frames := 0
	for p: Vector3 in points:
		while frames < max_frames:
			var d := Vector2(p.x - player.global_position.x, p.z - player.global_position.z)
			if d.length() < 0.35:
				break
			player.sim_move = d.normalized()
			player.sim_aim_point = Vector3(player.global_position.x + d.normalized().x * 3.0,
				player.global_position.y, player.global_position.z + d.normalized().y * 3.0)
			await t.physics_frame
			frames += 1
	player.sim_move = Vector2.ZERO
	await t.physics_frame
	var last: Vector3 = points[-1]
	return Vector2(last.x - player.global_position.x, last.z - player.global_position.z).length() < 0.5


func _point(path: String) -> Vector3:
	return (scene.get_node(path) as Node3D).global_position


func _reload() -> void:
	t.check(scene.save_game("manual"), "save before reload", scene.saver.last_error)
	await t.physics_frame
	scene.load_game()
	await t.physics_frames(3)


func _at_cockpit() -> void:
	var use := _point("Level/Ship/Cockpit/Use")
	await _place(Vector3(use.x + 0.35, 0.45, use.z), use)


func _forest_active() -> bool:
	var n := scene.get_node("Level/Blockers") as Node3D
	return n.visible and n.can_process()


func _mine(node_id: String, times: int) -> int:
	var ore := _point("SporeMoon/Ores/%s" % node_id)
	await _place(ore + Vector3(0.0, 0, 1.2), ore)
	var got := 0
	for i in times:
		var before := st().bag.count("ore_spore")
		await _press(&"interact")
		await t.physics_frames(40)
		got += st().bag.count("ore_spore") - before
	return got


# --- tests -----------------------------------------------------------------------

func _test_scene_parts() -> void:
	t.check(scene.phase2b != null and scene.has_node("Level/Ship/Cockpit/Use") and scene.has_node("SporeMoon"), "Star Map console and Spore moon zone in the scene")
	var moon := scene.get_node("SporeMoon") as Node3D
	t.check(not moon.visible and not moon.can_process() and _forest_active(), "boot: forest active, Spore moon hidden and disabled")
	var cv := scene.get_node("Level/Ship/Cockpit/Visual")
	t.check(cv.get_parent().get_node("Body") is StaticBody3D and cv.get_node_or_null("Body") == null, "console visuals separate from its collider")
	await _at_cockpit()
	t.check(scene.interact_target != null and scene.interact_target.kind == "star_map", "console is the interaction target", str(scene.interact_target))
	# The console does not steal the 1B targets next to it.
	var bat := _point("Level/Ship/BatteryStation/Use")
	await _place(bat + Vector3(0, 0, 0.3), bat + Vector3(0, 0, -1))
	t.check(scene.interact_target != null and scene.interact_target.kind == "station", "battery station still the target at the station")


func _test_load_2a_save_and_star_map() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string(V2_FIXTURE))
	f.close()
	t.check(scene.load_game() == SaveService.Status.OK, "the real 2A save (SaveV2) loads in the scene", scene.saver.last_error)
	await t.physics_frames(3)
	t.check(st().p2.ember_following() and st().pet_status == "working" and st().planet_id == "forest_planet", "Emberling following, Lumen working, at home")
	t.check(st().objective().contains("Star Map"), "objective points at the Star Map", st().objective())
	await _at_cockpit()
	await _press(&"interact")
	t.check(scene.phase2b.map_open and player.movement_locked, "E opens the Star Map (movement locked)")
	var txt := scene.phase2b.map_text_plain()
	t.check(scene.phase2b.selected == "spore_moon" and txt.contains("Spore moon") and txt.contains("YOU ARE HERE"), "map lists both planets, Spore moon selected", txt)
	t.check(txt.contains("Emberling cannot breathe spore haze without a Spore rebreather: it waits aboard")
		and txt.contains("explore alone") and txt.contains("Lumen (WORK) stays on the ship"), "atmosphere rule shown before travelling", txt)
	await _press(&"star_map_close")
	t.check(not scene.phase2b.map_open and not player.movement_locked and st().planet_id == "forest_planet", "Esc closes without flying")
	await _press(&"interact")
	await _press(&"move_right")
	t.check(scene.phase2b.selected == "forest_planet", "D moves the selection", scene.phase2b.selected)
	await _press(&"interact")
	t.check(st().planet_id == "forest_planet" and scene.hud.toast_text().contains("already"), "cannot fly to where you are", scene.hud.toast_text())
	await _press(&"move_left")
	var stored := st().station.stored
	await _press(&"interact")
	t.check(st().planet_id == "spore_moon" and scene.phase2b.zone == "spore_moon" and not scene.phase2b.map_open, "E flies to the Spore moon")
	t.check(not _forest_active() and (scene.get_node("SporeMoon") as Node3D).visible and scene.get_node("SporeMoon").can_process(),
		"forest zone hidden/disabled, Spore moon shown")
	t.check(not scene.enemy.visible and not scene.enemy.can_process(), "forest bug not on the moon")
	t.check(st().p2.ember_status() == "ship" and st().pet_status == "working" and st().station.running, "Emberling waits aboard, Lumen keeps working")
	t.check(scene.hud.toast_text().contains("Emberling waits aboard") and scene.hud.toast_text().contains("Lumen keeps making cells"), "landing message", scene.hud.toast_text())
	t.check(player.click_orders.zone == "spore_moon", "click orders use the Spore moon navmesh")
	await t.physics_frames(2)
	t.check(st().station.stored >= stored, "station unaffected by the flight")


func _test_land_alone_and_mine() -> void:
	await _place(Vector3(0, 0.45, 14.5), Vector3(0, 0.45, 10))
	var stored := st().station.stored
	var time_left := int(st().station.time_left_ms)
	var ok := await _walk([Vector3(0, 0, 10.0), Vector3(2.0, 0, 0.0)])
	t.check(ok and absf(player.global_position.y) < 0.15, "walked where the forest ridge stands at home (its collider is off)", str(player.global_position))
	t.check(st().location == "planet" and not st().trip.active, "out on the moon alone, no forest trip started")
	t.check(scene.phase2a.ember.global_position.distance_to(_point("Level/Ship/Incubator/EmberBed")) < 1.5, "Emberling stays at its bed aboard")
	# The moon navmesh is baked from the moon zone: (2, 0, 0) is open floor there.
	var co := player.click_orders
	co._update_map()
	# A fixed number of physics ticks can elapse before the server publishes
	# its new mesh (especially in --fixed-fps headless runs).
	for frame in 120:
		await t.physics_frame
		if NavigationServer3D.map_get_iteration_id(co._map) != co._map_iteration_before_change:
			break
	var cp := NavigationServer3D.map_get_closest_point(co._map, Vector3(2, 0, 0))
	t.check(cp.distance_to(Vector3(2, 0, 0)) < 0.5, "moon navmesh covers open moon floor", str(cp))
	var got := await _mine("spore_a", 2)
	t.check(got == 2 and int(st().ore_charges.spore_a) == 0, "two swings = two spore crystals", "%d" % got)
	t.check(scene.hud.toast_text().contains("Spore crystal") or st().bag.count("ore_spore") == 2, "+1 Spore crystal toast")
	t.check(st().objective().contains("Craft a Spore rebreather"), "objective: craft the rebreather", st().objective())
	t.check(st().station.stored > stored or int(st().station.time_left_ms) < time_left, "Lumen's station worked while exploring",
		"%d/%d -> %d/%d" % [stored, time_left, st().station.stored, int(st().station.time_left_ms)])
	# Save inside the home ridge's footprint: the reload must check the
	# checkpoint against the moon zone, not the forest ridge collider.
	await _walk([Vector3(-3.5, 0, -0.5)])
	var at := player.global_position
	await _reload()
	t.check(st().planet_id == "spore_moon" and scene.phase2b.zone == "spore_moon" and not _forest_active(), "reload on the moon: same planet and zone")
	t.check(player.global_position.distance_to(at) < 0.6 and st().location == "planet", "reload: same spot on the moon", "%s vs %s" % [player.global_position, at])
	t.check(st().bag.count("ore_spore") == 2 and int(st().ore_charges.spore_a) == 0 and st().bag.count("battery") == 3, "reload: bag and node kept")
	t.check(st().p2.cleared_thorns == ["ThornsSouth"] and st().trips.size() == 1 and st().locker.count("ore_violet") == 1 and not st().p2.nest.boss_alive,
		"reload: home progress kept")
	t.check(st().p2.ember_status() == "ship" and st().pet_status == "working", "reload: Emberling aboard, Lumen working")


func _test_rebreather_and_ember_out() -> void:
	t.check(await _walk([Vector3(-1.0, 0, 6.0), Vector3(0, 0, 10.5), Vector3(0, 0.45, 14.5)]), "walked back aboard")
	var pad := _point("Level/Ship/PetPad/Use")
	await _place(Vector3(pad.x, 0.45, pad.z - 0.8), pad)
	t.check(scene._prompt_text().contains("[C] Craft Spore rebreather"), "pet pad offers the rebreather", scene._prompt_text())
	await _press(&"craft")
	t.check(st().p2b.gear_items() == 1 and st().bag.count("ore_spore") == 0 and st().bag.count("battery") == 2, "C crafts it (2 spore + 1 cell)")
	t.check(scene._prompt_text().contains("[C] Fit rebreather"), "then offers to fit it", scene._prompt_text())
	await _press(&"craft")
	t.check(st().p2.ember().gear_id == "spore_rebreather" and st().p2b.gear_items() == 0, "C fits it on Emberling")
	var use := _point("Level/Ship/Incubator/Use")
	await _place(Vector3(use.x, 0.45, use.z - 0.6), use)
	await _press(&"interact")
	t.check(st().p2.ember_following(), "Emberling can follow on the moon now", scene.hud.toast_text())
	await _place(Vector3(0, 0.45, 14.5), Vector3(0, 0.45, 10))
	await t.physics_frames(30)
	await _walk([Vector3(0, 0, 10.0), Vector3(-1.0, 0, 6.0)])
	await t.physics_frames(60)
	var d := scene.phase2a.ember.global_position.distance_to(player.global_position)
	t.check(st().location == "planet" and scene.phase2a.ember.visible and d < 3.0, "Emberling walks out on the Spore moon with you", "distance %.2f" % d)
	await _reload()
	t.check(st().planet_id == "spore_moon" and st().p2.ember_following() and st().p2.ember().gear_id == "spore_rebreather" and st().p2b.gear_items() == 0,
		"reload outside: Emberling following with its rebreather, no spare duplicated")


func _test_fly_home() -> void:
	t.check(await _walk([Vector3(0, 0, 10.5), Vector3(0, 0.45, 14.5)]), "back aboard")
	await _at_cockpit()
	await _press(&"interact")
	t.check(scene.phase2b.selected == "forest_planet" and scene.phase2b.map_text_plain().contains("Emberling breathes forest air"), "map: home selected, Emberling breathes there",
		scene.phase2b.map_text_plain())
	await _press(&"interact")
	t.check(st().planet_id == "forest_planet" and _forest_active() and not (scene.get_node("SporeMoon") as Node3D).visible, "flew home: forest zone back")
	t.check(st().p2.ember_following() and st().pet_status == "working" and st().p2b.travels == 2, "Emberling still following, Lumen working")
	t.check(st().p2.cleared_thorns == ["ThornsSouth"] and not (scene.get_node("Level/Detour/ThornsSouth") as Node3D).visible, "burned thorns stay burned")
	t.check(int(st().ore_charges.violet_field_a) == 1 and int(st().ore_charges.cyan_landing_a) == 0 and st().trips.size() == 1, "home ores and trips as left")
	t.check(scene.enemy.visible and scene.enemy.can_process(), "forest bug back")
	await _reload()
	t.check(st().planet_id == "forest_planet" and _forest_active() and st().p2.ember().gear_id == "spore_rebreather" and st().p2b.visited.has("spore_moon"),
		"reload at home: forest, gear and travel history kept")
	await _walk([Vector3(0, 0, 10.0), Vector3(0, 0, 6.0)])
	t.check(st().trip.active and absf(player.global_position.y) < 0.15, "walking out at home starts a forest trip again")
