extends SceneTree
## Phase 4W-01A combat performance probe (CPU / headless only; not a GPU measurement). Runs the same scenarios on the
## pre-fix and post-fix code so the two outputs compare (it uses only APIs both versions have).
##   godot --headless --path . --fixed-fps 60 -s res://tools/qa/perf_weapons_4w1.gd -- label=after out=res://docs/data/perf_4w1_after.json
## Scenarios (600 physics frames each, held `shoot`, RMB lock): rifle on Vespara, shotgun into a pack of 6 ordinary enemies,
## Venom on Vespara, Plasma Blade in the pack, Arc Blaster in the pack; then 10 save -> load -> fire cycles.
## Reports physics-process time per frame (mean / p95 / p99, ms), node / object / orphan counts and static memory.
## FIXTURES: AI off, target HP raised, explorer placed, weapons owned through the state.

const BIG := 1000000
var scene: ForestLanding
var st: GameState1B
var label := "run"
var out_path := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := String(a).split("=", true, 1)
		if kv.size() == 2 and kv[0] == "label":
			label = kv[1]
		elif kv.size() == 2 and kv[0] == "out":
			out_path = kv[1]
	create_timer(1200.0).timeout.connect(func() -> void:
		print("WATCHDOG")
		quit(2))
	_run()


func _step(n: int) -> void:
	for i in n:
		await physics_frame


func _own(wid: String) -> void:
	st.s4s.owned_weapons[wid] = true
	if wid in ["venom_pulse_weapon", "crystal_resonance_weapon", "tidal_pulse_weapon"]:
		st.guardian4r.crafted_tech[wid] = true
		st.guardian4r.select_guardian_equipment(wid)
	st.s4s.primary_weapon = wid


func _sample(frames: int) -> Dictionary:
	var t: Array = []
	Input.action_press("shoot")
	for i in frames:
		await physics_frame
		t.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	Input.action_release("shoot")
	t.sort()
	var s := 0.0
	for v in t:
		s += float(v)
	return {"frames": frames, "physics_ms_mean": snappedf(s / float(t.size()), 0.001),
		"physics_ms_p95": snappedf(float(t[int(t.size() * 0.95)]), 0.001), "physics_ms_p99": snappedf(float(t[int(t.size() * 0.99)]), 0.001),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT))}


func _run() -> void:
	InputSetup.ensure_actions()
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/perf_weapons_4w1.json"
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	await _step(30)
	scene.saver = SaveService.new("user://test_saves/perf_weapons_4w1.json")
	st = scene.state
	scene.enemy.ai_enabled = false
	var rep := {"label": label, "godot": Engine.get_version_info().string, "note": "CPU / headless only (dummy renderer); no GPU claim",
		"start": {"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "static_mb": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.01)},
		"scenarios": {}}
	# Vespara target
	var home: Vector3 = GuardianController.ARENAS["vespara"].home
	scene.player.reset_to(home + Vector3(4.0, 0.1, 0.0))
	scene.guardian_ctl.apply_world()
	await _step(30)
	var b: GuardianBoss = scene.guardian_ctl.bosses.get("vespara")
	b.ai_enabled = false
	b.max_hp = float(BIG)
	b.hp = float(BIG)
	scene.player.click_orders.lock_target(b)
	await _step(120)
	_own("pulse_rifle")
	rep.scenarios["rifle_guardian"] = await _sample(600)
	b.hp = float(BIG)
	_own("venom_pulse_weapon")
	rep.scenarios["venom_guardian"] = await _sample(600)
	b.hp = float(BIG)
	await _step(240)
	# pack of 6 ordinary enemies at the 1B enemy's spawn
	var base: Vector3 = scene.enemy.global_position
	var pack: Array = [scene.enemy]
	for i in 5:
		var e := scene.enemy.duplicate() as PrototypeEnemy
		scene.add_child(e)
		pack.append(e)
	await _step(2)
	for i in pack.size():
		var e: PrototypeEnemy = pack[i]
		e.ai_enabled = false
		var pos := base + Vector3(0.0, 0.0, -1.5 + 0.6 * float(i))
		e.reset_at(pos, [pos] as Array[Vector3])
		e.max_hp = BIG
		e.hp = BIG
	scene.player.reset_to(base + Vector3(2.0, 0.1, 0.0))
	await _step(20)
	scene.player.click_orders.lock_target(pack[2])
	await _step(30)
	for wid in ["plasma_shotgun", "plasma_blade", "arc_blaster"]:
		_own(wid)
		rep.scenarios[wid + "_pack6"] = await _sample(600)
		for e in pack:
			(e as PrototypeEnemy).hp = BIG
	# direct cost of one attack (fire_at, forced past the cooldown), 400 calls per weapon into the pack, median of 5 rounds
	var micro := {}
	for wid in ["pulse_rifle", "plasma_shotgun", "plasma_blade", "arc_blaster", "venom_pulse_weapon"]:
		_own(wid)
		var rounds: Array = []
		for r in 5:
			var t0 := Time.get_ticks_usec()
			for i in 400:
				scene.player.fire_at((pack[2] as Node3D).global_position + Vector3.UP * 0.8, true)
			rounds.append(float(Time.get_ticks_usec() - t0) / 400.0)
			for e in pack:
				(e as PrototypeEnemy).hp = BIG
			await _step(1)
		rounds.sort()
		micro[wid] = snappedf(float(rounds[2]), 0.1)
	rep["fire_at_us_median"] = micro
	await _step(120)
	rep["after_combat"] = {"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "static_mb": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.01)}
	for i in range(1, pack.size()):
		(pack[i] as Node).queue_free()
	await _step(5)
	# repeated combat + reload cycles
	_own("venom_pulse_weapon")
	var cyc: Array = []
	for c in 10:
		scene.save_game()
		scene.load_game()
		await _step(20)
		st = scene.state
		_own("venom_pulse_weapon")
		var bb: GuardianBoss = scene.guardian_ctl.bosses.get("vespara")
		scene.player.reset_to(home + Vector3(4.0, 0.1, 0.0))
		await _step(10)
		if bb != null and is_instance_valid(bb):
			bb.ai_enabled = false
			scene.player.click_orders.lock_target(bb)
		Input.action_press("shoot")
		await _step(60)
		Input.action_release("shoot")
		await _step(200)
		cyc.append({"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))})
	rep["reload_cycles"] = {"first": cyc[0], "last": cyc[-1], "static_mb_end": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.01)}
	scene.saver.delete_save()
	var txt := JSON.stringify(rep, "  ")
	print(txt)
	if out_path != "":
		var abs_path := ProjectSettings.globalize_path(out_path) if out_path.begins_with("res://") else out_path
		DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
		var f := FileAccess.open(abs_path, FileAccess.WRITE)
		f.store_string(txt)
		f.close()
	print("PERF_DONE ", label)
	quit(0)
