extends SceneTree
## Phase 4W-01B Guardian encounter performance probe (CPU / headless only; NOT a GPU or RTX measurement).
##   godot --headless --path . --fixed-fps 60 -s res://tools/qa/perf_guardians_4w1b.gd -- label=after out=res://docs/data/perf_4w1b_after.json
## Runs on the pre-4W-01B code too (0cdb173): it only uses APIs both versions have, and reads hazard counts when present.
## Scenarios per Guardian (900 physics frames each): the Guardian AI running its phase-3 attack loop on a stationary explorer.
## Then: 10 encounter cycles (leave the arena -> reset -> re-enter) on Kryolith and 10 world reloads (apply_world).
## Reports physics-process time per frame (mean / p95 / p99, ms), whole-frame wall time p95 / p99 (ms), node / object /
## orphan counts, static memory, live hazards / telegraph markers.
## FIXTURES: the explorer is placed and kept at full HP / oxygen (this measures cost, not the fight).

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
	create_timer(1500.0).timeout.connect(func() -> void:
		print("WATCHDOG")
		quit(2))
	_run()


func _step(n: int) -> void:
	for i in n:
		await physics_frame


func _keep_alive() -> void:
	scene.player.hp = scene.player.max_hp
	scene.player.is_down = false
	if scene.player.diving:
		st.uw.oxygen = st.uw.max_oxygen()


func _markers(b: Node) -> int:
	var n := 0
	if b == null or not is_instance_valid(b):
		return 0
	for c in b.get_children():
		if c.has_meta("shape"):
			n += 1
	return n


func _sample(frames: int, gid: String) -> Dictionary:
	var phys: Array = []
	var wall: Array = []
	var hz_peak := 0
	var mk_peak := 0
	var last := Time.get_ticks_usec()
	for i in frames:
		_keep_alive()
		await physics_frame
		var now := Time.get_ticks_usec()
		wall.append(float(now - last) / 1000.0)
		last = now
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		var b = scene.guardian_ctl.bosses.get(gid)
		if b != null and is_instance_valid(b):
			if "hazards" in b:
				hz_peak = maxi(hz_peak, (b.hazards as Array).size())
			mk_peak = maxi(mk_peak, _markers(b))
	phys.sort()
	wall.sort()
	var s := 0.0
	for v in phys:
		s += float(v)
	return {"frames": frames, "physics_ms_mean": snappedf(s / float(phys.size()), 0.001),
		"physics_ms_p95": snappedf(float(phys[int(phys.size() * 0.95)]), 0.001), "physics_ms_p99": snappedf(float(phys[int(phys.size() * 0.99)]), 0.001),
		"frame_wall_ms_p95": snappedf(float(wall[int(wall.size() * 0.95)]), 0.001), "frame_wall_ms_p99": snappedf(float(wall[int(wall.size() * 0.99)]), 0.001),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01),
		"hazards_peak": hz_peak, "markers_peak": mk_peak}


func _place(gid: String) -> GuardianBoss:
	var cfg: Dictionary = GuardianController.ARENAS[gid]
	var home: Vector3 = cfg.home
	scene.frontier_ctl.ensure_floor_for(home)
	var spot := home + Vector3(2.5, 0.1, 0.0)
	if bool(cfg.underwater):
		for rid in ["craft_basic_rebreather", "craft_pressure_suit"]:
			for ing in st.db.recipe(rid).inputs:
				st.locker.add(String(ing.item_id), int(ing.count))
			st.craft(rid)
		st.uw.enter_dive(spot)
		scene.player.diving = true
	scene.player.reset_to(spot)
	var b: GuardianBoss = null
	for k in 90:
		await physics_frame
		b = scene.guardian_ctl.bosses.get(gid)
		if b != null and is_instance_valid(b):
			break
		if k % 10 == 0:
			scene.guardian_ctl.apply_world()
	return b


func _run() -> void:
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/perf_guardians_4w1b.json"
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	st = scene.state
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false
	st.location = "planet"
	st.frontier.ensure_seed(40291)
	var out := {"label": label, "engine": Engine.get_version_info().string, "note": "CPU / headless only; no GPU measurement"}
	await _step(30)
	out["idle_start"] = await _sample(300, "vespara")
	for gid in ["vespara", "kryolith", "neravoss"]:
		var b := await _place(gid)
		if b == null:
			out[gid] = {"error": "no boss"}
			continue
		b.max_hp = 1000000.0
		b.hp = 1000000.0
		b.phase = 3   # FIXTURE: the phase-3 attack mix (most attacks and zones at once)
		await _step(60)
		out[gid + "_fight"] = await _sample(900, gid)
		print("  ", gid, " ", JSON.stringify(out[gid + "_fight"]))
		if scene.player.diving:
			st.uw.surface()
			scene.player.diving = false
	# 10 encounter cycles on Kryolith: engage, fight 3 s, leave (reset), come back
	var n0 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var o0 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var per: Array = []
	for c in 10:
		var b := await _place("kryolith")
		if b != null:
			b.max_hp = 1000000.0
			b.hp = 1000000.0
		for i in 180:
			_keep_alive()
			await physics_frame
		scene.player.reset_to(Vector3(51.8, 0.1, -21.0))
		await _step(240)
		per.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	out["encounter_cycles"] = {"cycles": 10, "nodes_before": n0, "nodes_after": per[-1], "nodes_per_cycle": per, "orphans_before": o0,
		"orphans_after": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))}
	# 10 world reloads in the middle of a fight
	var r0 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var per2: Array = []
	for c in 10:
		var b := await _place("vespara")
		if b != null:
			b.max_hp = 1000000.0
			b.hp = 1000000.0
		for i in 150:
			_keep_alive()
			await physics_frame
		scene.guardian_ctl.apply_world()
		await _step(5)
		per2.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	out["reload_cycles"] = {"cycles": 10, "nodes_before": r0, "nodes_after": per2[-1], "nodes_per_cycle": per2,
		"orphans_after": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))}
	out["idle_end"] = await _sample(300, "vespara")
	print("PERF ", JSON.stringify(out))
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "  "))
		f.close()
	quit(0)
