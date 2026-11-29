extends RefCounted
## Phase 2A on the real forest_landing.tscn (Jolt physics, 60 Hz): walk into
## the brood nest, defeat the Brood Mother, pick up the egg, hatch it on the
## ship, take Emberling out, burn thorns with X, then Critical / Pod / Hardcore.
## Saves and reloads between the steps. Test-only save path.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SAVE := "user://test_saves/phase2a_it.json"

var t
var scene: ForestLanding
var player: PlayerController


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	SaveService.new(SAVE).delete_save()
	await _boot()
	await _test_nest_walkable_and_boss()
	await _test_egg_pickup_with_reload()
	await _test_hatch_with_reloads()
	await _test_companions_and_skill()
	await _test_critical_and_pod()
	await _test_boss_fights_back()
	await _test_hardcore()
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


func p2() -> Phase2AState:
	return scene.state.p2


func _press(action: StringName) -> void:
	scene.sim_press(action)
	await t.physics_frame
	await t.physics_frame


func _place(pos: Vector3, aim: Vector3) -> void:
	player.sim_move = Vector2.ZERO
	player.reset_to(pos)
	player.sim_aim_point = aim
	await t.physics_frames(4)


func _walk(points: Array, max_frames := 900) -> bool:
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


func _wait_game_seconds(seconds: float, scale := 8.0) -> void:
	Engine.time_scale = scale
	var start := scene.state.game_time_ms
	while scene.state.game_time_ms - start < seconds * 1000.0:
		await t.physics_frame
	Engine.time_scale = 1.0


func _reload() -> void:
	t.check(scene.save_game("manual"), "save before reload", scene.saver.last_error)
	await t.physics_frame
	scene.load_game()
	await t.physics_frames(3)


func _at_incubator() -> void:
	var use := _point("Level/Ship/Incubator/Use")
	await _place(Vector3(use.x, 0.45, use.z - 0.6), use)


# --- tests -----------------------------------------------------------------------

func _test_nest_walkable_and_boss() -> void:
	t.check(scene.has_node("Level/Nest") and scene.phase2a != null, "nest and Phase 2A controller in the scene")
	t.check(scene.phase2a.boss != null and p2().nest.boss_alive, "Brood Mother spawned at the nest")
	t.check(scene.phase2a.boss.max_hp == 14 and (scene.phase2a.boss.get_node("CollisionShape3D").shape as CylinderShape3D).radius == 1.0,
		"boss: 14 HP, bigger collider (own shape, not scaled)")
	# Walk from the violet clearing into the carved nest clearing.
	await _place(Vector3(-3, 0, -9), Vector3(-6, 0, -9))
	var ok := await _walk([Vector3(-6.5, 0, -9.0), Vector3(-9.5, 0, -7.0)], 600)
	t.check(ok and player.is_on_floor() and absf(player.global_position.y) < 0.1, "nest clearing is walkable from the violet clearing", str(player.global_position))
	# Shoot the Brood Mother (AI paused for determinism).
	var boss := scene.phase2a.boss
	var shots := 0
	while p2().nest.boss_alive and shots < 30:
		player.fire_at(boss.global_position + Vector3.UP * 0.9, true)
		shots += 1
		await t.physics_frames(2)
	t.check(not p2().nest.boss_alive and shots == 14, "14 hits defeat the Brood Mother", "shots %d" % shots)
	await t.physics_frames(3)
	t.check(p2().ground_drop != null and p2().ground_drop.item_id == "egg_ember" and p2().ground_drop.reason == "first", "first clear drops the Ember egg")
	t.check(scene.phase2a.drop_point != null and scene.phase2a.drop_point.global_position.distance_to(_point("Level/Nest/DropPoint")) < 0.05,
		"egg lies at the nest drop point")
	t.check(scene.hud.toast_text().contains("EMBER EGG"), "player is told", scene.hud.toast_text())


func _test_egg_pickup_with_reload() -> void:
	await _reload()
	t.check(p2().ground_drop != null and not p2().nest.boss_alive and (scene.phase2a.boss == null or not is_instance_valid(scene.phase2a.boss)),
		"reload before pickup: egg still there, boss stays defeated")
	var drop := _point("Level/Nest/DropPoint")
	await _place(drop + Vector3(0, 0, 1.0), drop)
	t.check(scene.interact_target != null and scene.interact_target.kind == "nest_drop", "egg is the interaction target")
	await _press(&"interact")
	await t.physics_frames(30)
	await _press(&"interact")
	t.check(scene.state.bag.count("egg_ember") == 1 and p2().ground_drop == null and scene.phase2a.drop_point == null, "E picks up exactly one egg")
	await _reload()
	t.check(scene.state.bag.count("egg_ember") == 1 and p2().ground_drop == null, "reload after pickup: still one egg")


func _test_hatch_with_reloads() -> void:
	await _at_incubator()
	t.check(scene.interact_target != null and scene.interact_target.kind == "incubator", "incubator is the target on the ship")
	t.check(scene._prompt_text().contains("Place the Ember egg"), "prompt: place the egg", scene._prompt_text())
	await _press(&"interact")
	t.check(p2().incubator_state() == "hatching" and scene.state.bag.count("egg_ember") == 0, "E places the egg")
	await _wait_game_seconds(10.0)
	var left := float(p2().incubator.remaining_ms)
	await _reload()
	t.check(p2().incubator_state() == "hatching" and absf(float(p2().incubator.remaining_ms) - left) < 200.0, "reload during hatching keeps the time left",
		"%.0f vs %.0f" % [p2().incubator.remaining_ms, left])
	scene.state.bag.add("battery", 1)
	await _at_incubator()
	var before := float(p2().incubator.remaining_ms)
	await _press(&"craft")
	t.check(p2().incubator.boosted and float(p2().incubator.remaining_ms) < before * 0.55 and scene.state.bag.count("battery") == 0, "C feeds a cell: hatch time halved")
	await _wait_game_seconds(16.0)
	t.check(p2().incubator_state() == "ready", "egg hatched on gameplay time")
	await _at_incubator()
	await _press(&"interact")
	t.check(p2().has_ember() and p2().ember_status() == "ship" and scene.phase2a.ember.visible, "claim: Emberling rests on the ship")
	t.check(scene.phase2a.ember.global_position.distance_to(_point("Level/Ship/Incubator/EmberBed")) < 0.2, "Emberling sits on the incubator bed")
	await _reload()
	t.check(p2().pets.size() == 1 and p2().hatched_total == 1 and p2().incubator_state() == "empty", "reload after claim: one Emberling, nothing to claim")


func _test_companions_and_skill() -> void:
	await _at_incubator()
	await _press(&"interact")
	t.check(p2().ember_following(), "E at the incubator: Emberling follows")
	var pad := _point("Level/Ship/PetPad")
	await _place(Vector3(pad.x - 0.3, 0.45, pad.z - 0.9), pad)
	await _press(&"interact")
	t.check(scene.state.pet_status != "following" and scene.hud.toast_text().contains("one companion"), "Lumen cannot follow too (one companion)",
		scene.hud.toast_text())
	# Ember burn on ThornsSouth.
	var patch := scene.get_node("Level/Detour/ThornsSouth") as ThornPatch
	await _place(patch.global_position + Vector3(0, 0, 3.2), patch.global_position)
	await t.physics_frames(40)
	await _press(&"pet_skill")
	t.check(p2().cleared_thorns.has("ThornsSouth") and not patch.visible and not patch.is_in_group("thorns"), "X: Ember burn clears ThornsSouth")
	t.check(int(p2().ember().xp) == 10, "+10 XP for the burn")
	await _press(&"pet_skill")
	t.check(p2().cleared_thorns.size() == 1, "second X while recharging does nothing")
	# Walk through the burned patch in the dark: no damage.
	if scene.state.flashlight_on:
		await _press(&"flashlight")
	var hp := player.hp
	await _walk([patch.global_position + Vector3(0, 0, 1.5), patch.global_position + Vector3(0, 0, -1.6)], 300)
	t.check(player.hp == hp and player.speed_scale == 1.0, "burned patch: no scratches, no slow-down")
	await _reload()
	t.check(p2().cleared_thorns.has("ThornsSouth") and not (scene.get_node("Level/Detour/ThornsSouth") as ThornPatch).visible, "burned thorns stay burned after reload")


func _test_critical_and_pod() -> void:
	await _place(Vector3(0, 0, 6), Vector3(0, 0, 3))
	await t.physics_frames(40)
	var at := scene.phase2a.ember_ground()
	p2().damage_ember(99, at)
	await t.physics_frames(3)
	t.check(p2().ember_status() == "critical" and scene.phase2a.critical_label.visible, "Critical: big warning on the HUD")
	await _wait_game_seconds(3.0, 4.0)
	var left := float(p2().ember().incident.remaining_ms)
	await _reload()
	t.check(p2().ember_status() == "critical" and absf(float(p2().ember().incident.remaining_ms) - left) < 200.0, "reload during Critical keeps the countdown")
	t.check(scene.phase2a.ember.visible and scene.phase2a.ember.global_position.distance_to(at) < 0.6, "Emberling lies where it fell after reload")
	await _place(at + Vector3(0, 0, 1.0), at)
	t.check(scene.interact_target != null and scene.interact_target.kind == "ember_revive", "revive is the target")
	await _press(&"interact")
	t.check(p2().ember_following() and int(p2().ember().hp) == 3, "revived in time: follows with half HP")
	# Critical again, then walk aboard without it (Standard).
	await t.physics_frames(40)
	p2().damage_ember(99, scene.phase2a.ember_ground())
	var xp := int(p2().ember().xp)
	await _walk([Vector3(0, 0, 9.5), Vector3(0, 0, 12.6), Vector3(0, 0.45, 14.5)], 500)
	t.check(scene.state.location == "ship" and p2().ember_status() == "ship", "Standard: leaving it behind returns Emberling to the ship")
	t.check(int(p2().ember().xp) == maxi(0, xp - 10), "-10 XP for leaving it", "%d -> %d" % [xp, p2().ember().xp])
	# Explorer dies with Emberling following -> its own Pod.
	await _at_incubator()
	await _press(&"interact")
	await _walk([Vector3(0, 0, 12.6), Vector3(0, 0, 8.0)], 400)
	await t.physics_frames(40)
	player.take_hit(player.max_hp)
	await t.physics_frames(110)
	t.check(p2().ember_status() == "in_pod" and scene.phase2a.ember_pod != null and not scene.phase2a.ember.visible, "explorer died: Emberling in its own Pod")
	var pod_pos: Vector3 = p2().incident_position()
	await _place(Vector3(pod_pos.x, 0, pod_pos.z + 1.0), pod_pos)
	await t.physics_frames(30)
	if scene.interact_target and scene.interact_target.kind == "pod":
		# Lumen's Pod may sit next to it; step to the Emberling side.
		await _place(Vector3(pod_pos.x + 0.8, 0, pod_pos.z + 0.6), pod_pos)
	await _press(&"interact")
	t.check(p2().ember_following() and scene.phase2a.ember_pod == null, "Pod opened: Emberling follows again")


func _test_boss_fights_back() -> void:
	# Respawn the nest via a new trip, then let the AI run briefly.
	scene.state.trip = {"active": false, "role": "", "started_ms": 0, "routes": []}
	scene.state.location = "ship"
	await _place(Vector3(0, 0, 8), Vector3(0, 0, 5))
	await t.physics_frames(3)
	t.check(p2().nest.boss_alive and scene.phase2a.boss != null, "new trip: the Brood Mother is back")
	scene.enemy.ai_enabled = true
	var boss := scene.phase2a.boss
	await _place(boss.global_position + Vector3(2.4, 0, 1.2), boss.global_position)
	var hp := player.hp
	var lunged := [false]
	boss.lunge_started.connect(func() -> void: lunged[0] = true)
	for i in 150:
		await t.physics_frame
		if player.hp < hp:
			break
	scene.enemy.ai_enabled = false
	t.check(lunged[0] and player.hp <= hp - 2, "boss telegraphs and lunges for 2 damage", "hp %d -> %d" % [hp, player.hp])
	player.reset_to(player.global_position)


func _test_hardcore() -> void:
	await _press(&"new_game_hardcore")
	await t.physics_frames(4)
	t.check(p2().difficulty == "hardcore" and not p2().has_ember() and scene.state.trips.is_empty(), "F10: new Hardcore game")
	t.check(SaveService.new(SAVE).read().data.phase2a.difficulty == "hardcore", "Hardcore is saved")
	p2().boss_defeated(Vector3(-11, 0, -8))
	p2().pickup_drop()
	p2().insert_egg()
	p2().tick(60.0)
	p2().claim_hatch()
	p2().set_ember_follow(true, true, false)
	scene.phase2a.apply_world()
	await _place(Vector3(0, 0, 6), Vector3(0, 0, 3))
	await t.physics_frames(30)
	p2().damage_ember(99, scene.phase2a.ember_ground())
	await _wait_game_seconds(26.0)
	await t.physics_frames(3)
	t.check(p2().ember_status() == "dead" and not scene.phase2a.ember.visible, "Hardcore: Critical timed out, Emberling is gone")
	await _reload()
	t.check(p2().ember_status() == "dead", "still gone after reload")
	await _at_incubator()
	await _press(&"interact")
	t.check(p2().ember_status() == "dead" and scene.hud.toast_text().contains("gone"), "cannot take a dead Emberling out", scene.hud.toast_text())
