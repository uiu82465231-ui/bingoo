extends SceneTree
## Phase 4W-00 review measurement (a tool, not a pass / fail test): per weapon, how often a held `shoot` fires and how much
## Guardian HP one trigger removes. Vespara's AI is off and its HP is raised to 100000 for the measurement only.
##   godot --headless --path . -s res://tools/qa/measure_weapon_rates_4w0.gd
## Result at 4W-00: every weapon fires every 0.24 s (PlayerController.fire_interval) whatever its attack_interval_ms;
## Plasma Shotgun removes 150 per trigger (5 pellets x the 30-point tier value). See NEON-HANDOFF-GUARDIANS-4W.
## Review measurement (not a test): shots per second while `shoot` is held, per weapon, and damage per trigger on Vespara.
func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		print("WATCHDOG")
		quit(2))
	var scene := (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/measure_weapon_rates_4w0.json"
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	for i in 20: await physics_frame
	scene.enemy.ai_enabled = false
	var st: GameState1B = scene.state
	var home: Vector3 = GuardianController.ARENAS["vespara"].home
	scene.player.reset_to(home + Vector3(4.0, 0.1, 0.0))
	for i in 20: await physics_frame
	var boss: GuardianBoss = scene.guardian_ctl.bosses.get("vespara")
	boss.ai_enabled = false
	boss.max_hp = 100000.0
	boss.hp = 100000.0
	print("boss=", boss, " locked=", scene.player.click_orders.lock_target(boss))
	# warm-up: let the camera, aim and the boss settle (the first weapon measured otherwise reads low)
	for i in 120: await physics_frame
	for wid in ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "arc_blaster", "pulse_rifle"]:
		st.s4s.owned_weapons[wid] = true
		st.s4s.primary_weapon = wid
		for i in 30: await physics_frame
		var hp_a := boss.hp
		var prev := boss.hp
		var drops: Array = []
		var frames_with_drop := 0
		scene.player.click_orders.lock_target(boss)
		Input.action_press("shoot")
		for i in 240:
			await physics_frame
			if boss.hp < prev - 0.01:
				drops.append(int(round(prev - boss.hp)))
				frames_with_drop += 1
			prev = boss.hp
		Input.action_release("shoot")
		var dealt := hp_a - boss.hp
		print("%-26s data %4d ms | cooldown %.2f s | %d damage frames in 4 s | lost %.0f | first drops %s | locked %s" % [wid, int(st.s4s.weapon_def(wid).get("attack_interval_ms", 0)), scene.player.fire_cooldown.interval, frames_with_drop, dealt, str(drops.slice(0, 6)), str(scene.player.click_orders.target == boss)])
		boss.hp = 100000.0
	quit(0)
