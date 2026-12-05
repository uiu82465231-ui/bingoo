extends SceneTree
## Probe: can a real player beat the Sanctuary's Ancient Defender by lock + hold fire only?
##   godot --headless --path . -s res://tools/qa/probe_defender_fight.gd
## Reports explorer HP over time, the defender's HP and the outcome (no cheats, no heals).

const SCENE := "res://scenes/world/forest_landing.tscn"
var scene: ForestLanding


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	InputSetup.ensure_actions()
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.load_save_on_start = false
	scene.save_path = "user://test_saves/probe_defender.json"
	root.add_child(scene)
	current_scene = scene
	for i in 8:
		await physics_frame
	var g := scene.state
	g.location = "planet"
	var did := "sanctuary_lost_roots"
	scene.player.reset_to(Vector3(40.0, 0.05, 27.2))
	for i in 6:
		await physics_frame
	scene.dungeon_ctl.enter(did)
	for i in 10:
		await physics_frame
	g.dungeons.room(did, "r2").solved = true
	var c := scene.dungeon_ctl.room_center(did, 2)
	scene.player.reset_to(c + Vector3(-3.5, 0.05, 0.0))
	scene.camera_rig.snap_to_target()
	var en: Enemy4O = null
	for e in scene.dungeon_ctl.enemies:
		if String(e.rid) == "r3":
			en = e.node
	print("player hp %d/%d, defender hp %d" % [scene.player.hp, scene.player.max_hp, en.hp])
	scene.player.click_orders.lock_target(en)
	Input.action_press(&"shoot")
	var t := 0
	var dodge := 0
	var dodge_keys: Array = []
	while t < 60 * 90:
		await physics_frame
		t += 1
		if t % 60 == 0:
			print("t=%ds me hp %d down %s | defender hp %s state %s dist %.1f locked %s" % [t / 60, scene.player.hp, str(scene.player.is_down),
				str(en.hp) if is_instance_valid(en) else "-", en.state_name() if is_instance_valid(en) else "-",
				scene.player.global_position.distance_to(en.global_position) if is_instance_valid(en) else -1.0,
				str(scene.player.click_orders.has_locked_target())])
		if not is_instance_valid(en) or not en.is_alive():
			print("DEFENDER DOWN at t=%.1fs, me hp %d" % [t / 60.0, scene.player.hp])
			break
		if scene.player.is_down or scene.player.hp <= 0:
			print("EXPLORER DOWN at t=%.1fs" % (t / 60.0))
			break
		if not scene.player.click_orders.has_locked_target():
			scene.player.click_orders.lock_target(en)
		# A player steps back out of the telegraphed ring (0.7 s warning).
		if is_instance_valid(en) and en.state_name() == "TELEGRAPH" and dodge == 0:
			var away := scene.player.global_position - en.global_position
			var cam_yaw := deg_to_rad(scene.camera_rig.yaw_deg)
			var right := away.x * cos(cam_yaw) - away.z * sin(cam_yaw)
			var down := away.x * sin(cam_yaw) + away.z * cos(cam_yaw)
			dodge_keys = []
			if absf(right) > absf(down) * 0.42:
				dodge_keys.append(&"move_right" if right > 0 else &"move_left")
			if absf(down) > absf(right) * 0.42:
				dodge_keys.append(&"move_down" if down > 0 else &"move_up")
			for k in dodge_keys:
				Input.action_press(k)
			dodge = 36
		if dodge > 0:
			dodge -= 1
			if dodge == 0:
				for k in dodge_keys:
					Input.action_release(k)
	Input.action_release(&"shoot")
	quit(0)
