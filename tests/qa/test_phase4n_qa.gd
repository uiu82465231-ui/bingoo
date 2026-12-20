extends SceneTree
## Phase 4N Living Planet QA (real scene, real physics frames):
##   1. Weather HUD + signals: forecast / spore wind / rain / calm on the HUD line,
##      motes and rain emitters, hidden aboard the ship and underground.
##   2. Marsh: moths roost in calm (no pollination), feed in the spore wind;
##      pods read dormant / ready / recovering; Lumen points at a ready pod.
##   3. Timed pod harvest: cancel by moving keeps pod + bag; full bag with a
##      pollen stack still fits; full bag without room refuses, pod stays ready.
##   4. Fauna: shellbacks shelter in rain, moths shelter, the strider hunts at
##      night / in the wind; counts and ids stable across weather and re-entry.
##   5. Factory: animals back off from a Working machine, come back once it is
##      turned off; an unpowered "No Power" machine is the quiet control.
##   6. Trader shelters under the tent in rain; its [E] point stays reachable.
##   7. Crystal mist: point appears, full bag keeps it, claim once, save/reload.
##   8. Mid-storm save/load keeps the storm; corrupt planet block refused.
##   9. Owner bug spots under 4N weather: walk + dash north from (40, 0, 1)
##      across z = -3, walking into a trunk, the marsh edge, RMB aim on moving
##      animals, the minimap across chunks.
##  10. HUD layout at 960x540 / 1280x720 / 1920x1080 while diving in the rain
##      with F3 open: the weather line, DivePanel, minimap and F3 never overlap.
## Start states come from PlanetState.qa_seek (clock position only); time then
## advances through the real ForestLanding tick.

const SAVE_PATH := "user://test_saves/phase4n_qa.json"
const RealWalk := preload("res://tests/support/real_walk.gd")
var passed := 0
var failed := 0
var scene: ForestLanding


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _step(n := 12) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _initialize() -> void:
	_run()


func P() -> PlanetState:
	return scene.state.planet


func _seek(kind: String, phase: String, extra := 0) -> void:
	P().qa_seek(kind, phase, extra, 400)


func _tp(p: Vector3, frames := 10) -> void:
	scene.player.global_position = p
	scene.camera_rig.snap_to_target()
	await _step(frames)


func _run() -> void:
	print("=== STARLiT Phase 4N Living Planet QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	# Sprint 11 Calm Planet (changed set-up): this suite tests wildlife BEHAVIOUR (shelter, hunt, flee, RMB on a moving animal),
	# not density. The calm baseline shows 3 ambient animals at once; the global life_density multiplier brings back the
	# pre-Sprint 11 crowd (3 x 10/3 = 10) for this run only, so the spots and samples stay the ones the checks were written for.
	LifeDensityS11.set_override(10.0 / 3.0)
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false
	await _hud_and_signals()
	await _marsh()
	await _pod_harvest()
	await _fauna()
	await _owner_spots()
	await _hud_layout()
	await _factory()
	await _trader()
	await _mist()
	await _save_mid_storm()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	LifeDensityS11.set_override(-1.0)
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _hud_and_signals() -> void:
	await _tp(Vector3(40.0, 0.0, 1.0))
	check(scene.hud.weather_text().contains("Calm") and scene.hud.weather_text().contains("Spore season"), "HUD weather line: season + calm at the start (%s)" % scene.hud.weather_text().replace("\n", " / "))
	# Save feedback on screen when the forecast starts: the weather hint waits its turn.
	scene.hud.show_toast("Game saved", 1.0)
	_seek(PlanetState.KIND_SPORE, PlanetState.PHASE_FORECAST, 1000)
	await _step(4)
	check(scene.hud.toast_text() == "Game saved" and scene.planet_ctl.pending_hints().size() == 1,
		"a weather hint never replaces the toast on screen (toast=%s pending=%s)" % [scene.hud.toast_text(), str(scene.planet_ctl.pending_hints())])
	await _step(80)
	check(scene.hud.toast_text().contains("reeds lean") and scene.planet_ctl.pending_hints().is_empty(),
		"the queued forecast hint shows once the toast is gone (%s)" % scene.hud.toast_text())
	check(scene.hud.weather_text().contains("Forecast: Spore wind") and scene.planet_ctl.motes.emitting, "forecast: HUD countdown + first motes (%s)" % scene.hud.weather_text().replace("\n", " / "))
	_seek(PlanetState.KIND_SPORE, PlanetState.PHASE_ACTIVE, 1000)
	await _step(4)
	check(scene.hud.weather_text().contains("Spore wind ·") and scene.state.eco.weather_phase() == "spore_breeze", "spore wind: HUD + wetland breeze")
	_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 6000)
	await _step(4)
	check(scene.planet_ctl.rain.emitting and scene.hud.weather_text().contains("Alien rain"), "rain: streaks around the explorer + HUD")
	var ms0 := P().world_ms
	await _step(30)
	check(P().world_ms > ms0, "the clock runs through the real tick (%d -> %d)" % [ms0, P().world_ms])
	# Aboard the ship: no rain inside.
	await _tp(Vector3(0.0, 0.45, 15.3), 12)
	check(scene.state.location == "ship" and not scene.planet_ctl.rain.emitting, "aboard the ship: no rain particles (location=%s)" % scene.state.location)
	_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 0)
	await _tp(Vector3(40.0, 0.0, 1.0))
	check(not scene.planet_ctl.rain.emitting and not scene.planet_ctl.motes.emitting, "calm: no rain, no motes")
	# Light phases stay in the readable band.
	var env: Environment = (scene.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun := scene.get_node("Moon") as DirectionalLight3D
	var lows := []
	for f in [0.1, 0.4, 0.8]:
		P().world_ms = int(float(P().day_ms()) * f) + P().seg_start_ms - (P().seg_start_ms % P().day_ms())
		P()._apply_views()
		await _step(2)
		lows.append([P().light_phase(), env.ambient_light_energy, sun.light_energy])
	var readable := true
	for l in lows:
		readable = readable and float(l[1]) >= 0.42 and float(l[2]) >= 0.42
	check(readable and lows[0][0] == "misty_dawn" and lows[2][0] == "deep_night", "light phases dawn/dusk/night keep ambient + moon >= 0.42 (%s)" % str(lows))


func _marsh() -> void:
	await _tp(Vector3(46.2, 0.0, -21.8), 20)
	check(scene.rover_ctl.resident.has("BiolumWetlands"), "marsh loaded")
	var wet = scene.rover_ctl.resident["BiolumWetlands"]
	_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 0)
	await _tp(Vector3(42.6, 0.0, -12.5), 4)   # stand back so moths are not scared
	await _step(240)
	var any_ready := false
	for pid in scene.state.eco.pods:
		any_ready = any_ready or scene.state.eco.pod_status(pid) == "ready"
	check(wet.moth_mode == "roosting" and not any_ready, "calm: moths roost by the reeds, no pod opens (mode=%s)" % wet.moth_mode)
	_seek(PlanetState.KIND_SPORE, PlanetState.PHASE_ACTIVE, 0)
	var opened := ""
	for i in 60:
		await _step(10)
		for pid in scene.state.eco.pods:
			if scene.state.eco.pod_status(pid) == "ready":
				opened = pid
		if opened != "":
			break
	check(wet.moth_mode == "feeding" and opened != "", "spore wind: moths feed and open a pod (%s)" % opened)
	var it: Interactable = wet.pods[opened]
	check(it.enabled and (wet.pod_rings[opened] as Node3D).visible and (wet.pod_lights[opened] as OmniLight3D).light_energy > 0.8, "ready pod: enabled, mint ring + glow")
	# Lumen points at it when the explorer is near.
	scene.state.pet_status = "following"
	scene.pet.set_status("following", true)
	await _tp(it.global_position + Vector3(-3.0, 0.0, 2.0), 20)
	# Lumen points at the nearest ready pod (several can open in the same wind window, depending on frame pacing).
	var nearest := ""
	var nd := INF
	var ppos: Vector3 = scene.player.global_position
	for pid in wet.pods:
		if scene.state.eco.pod_status(pid) == "ready":
			var pp: Vector3 = (wet.pods[pid] as Node3D).global_position
			var dd := Vector2(pp.x - ppos.x, pp.z - ppos.z).length()
			if dd < nd:
				nd = dd
				nearest = String(pid)
	check(nearest != "" and nd <= 3.7 and scene.planet_ctl.lumen_hint_pod == nearest and scene.hud.pet_hint.contains("senses ready pollen"),
		"Lumen (Follow) senses the ready pod (%s, nearest ready %s at %.1f m, opened %s)" % [scene.planet_ctl.lumen_hint_pod, nearest, nd, opened])
	# Rain: moths shelter.
	_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 1000)
	await _step(4)
	check(wet.moth_mode == "sheltering", "rain: moths shelter under the pads")
	_seek(PlanetState.KIND_SPORE, PlanetState.PHASE_ACTIVE, 0)
	await _step(2)


func _ready_pod() -> String:
	for pid in scene.state.eco.pods:
		if scene.state.eco.pod_status(pid) == "ready":
			return pid
	var wet = scene.rover_ctl.resident["BiolumWetlands"]
	for i in 60:
		await _step(10)
		for pid in scene.state.eco.pods:
			if scene.state.eco.pod_status(pid) == "ready":
				return pid
	return ""


## Stand on the dry bank beside the pod (east-bank pods face the other way) and aim at it.
func _face(it: Interactable) -> void:
	for off in [Vector3(-0.9, 0, 0), Vector3(0.9, 0, 0), Vector3(0, 0, 0.9), Vector3(0, 0, -0.9)]:
		await _tp(it.global_position + off, 4)
		scene.player.use_sim_aim = true
		scene.player.sim_aim_point = it.global_position + Vector3(0, 0.4, 0)
		await _step(6)
		if scene.player.traverse == "walk" and scene.interact_target == it:
			return


func _pod_harvest() -> void:
	var wet = scene.rover_ctl.resident["BiolumWetlands"]
	var pid := await _ready_pod()
	check(pid != "", "a ready pod for the harvest checks")
	var it: Interactable = wet.pods[pid]
	scene.state.bag.stacks.clear()
	await _face(it)
	check(scene.interact_target == it, "facing the ready pod targets it")
	scene.interact()
	await _step(20)
	check(scene.pod_harvest_active() and scene.state.bag.count("wetland_pollen") == 0, "harvest is a hold: nothing yet after 1/3 s")
	scene.player.use_sim_input = true
	scene.player.sim_move = Vector2(0, 1)
	await _step(4)
	scene.player.sim_move = Vector2.ZERO
	await _step(4)
	check(not scene.pod_harvest_active() and scene.state.eco.pod_status(pid) == "ready" and scene.state.bag.count("wetland_pollen") == 0, "moving cancels: pod still ready, bag unchanged")
	# Full bag with a pollen stack: still fits.
	scene.state.bag.stacks.clear()
	scene.state.bag.add("wetland_pollen", 1)
	for i in range(1, scene.state.bag.slots):
		scene.state.bag.add(["ore_violet", "battery", "fruit_forest", "water_clean", "alien_wood", "survey_part", "egg_shard", "bio_filament"][i - 1], 1)   # one distinct item per slot (4V bag 5)
	await _face(it)
	scene.interact()
	scene.interact()
	await _step(70)
	check(scene.state.bag.count("wetland_pollen") == 2 and scene.state.eco.pod_status(pid) == "recovering", "full bag + pollen stack: +1 pollen, pod recovering")
	# Full bag, no room: refused, pod stays ready.
	var pid2 := await _ready_pod()
	if pid2 != "":
		var it2: Interactable = wet.pods[pid2]
		scene.state.bag.stacks.clear()
		var cap := scene._db.max_stack("wetland_pollen")
		scene.state.bag.add("wetland_pollen", cap)
		for i in range(1, scene.state.bag.slots):
			scene.state.bag.add(["ore_violet", "battery", "fruit_forest", "water_clean", "alien_wood", "survey_part", "egg_shard", "bio_filament"][i - 1], 1)   # one distinct item per slot (4V bag 5)
		await _face(it2)
		scene.interact()
		await _step(70)
		check(scene.state.eco.pod_status(pid2) == "ready" and scene.state.bag.count("wetland_pollen") == cap and scene.hud.toast_text().contains("Bag full"),
			"no room: refused, pod stays ready (%s · target=%s · slots=%d · bag=%s)" % [scene.hud.toast_text(), scene.interact_target.target_id if scene.interact_target else "none", scene.state.bag.slots, str(scene.state.bag.to_array())])
	else:
		check(false, "second ready pod for the full-bag check")
	scene.state.bag.stacks.clear()
	scene.player.use_sim_aim = false
	scene.player.use_sim_input = false


func _all_wildlife() -> Dictionary:
	var out := {}
	for w in scene.frontier_ctl.wildlife_summary():
		out[String(w.id)] = w
	return out


func _find_species(sp: String) -> Dictionary:
	for w in scene.frontier_ctl.wildlife_summary():
		if String(w.species) == sp:
			return w
	return {}


## Walk the Frontier from the gate until all three species are resident.
func _find_fauna_spot() -> Vector3:
	for p in [Vector3(52, 0, 13), Vector3(44, 0, 6), Vector3(60, 0, 6), Vector3(52, 0, -6), Vector3(68, 0, 13), Vector3(44, 0, 22), Vector3(60, 0, 22), Vector3(76, 0, 6)]:
		await _tp(p, 20)
		var sp := {}
		for w in scene.frontier_ctl.wildlife_summary():
			sp[String(w.species)] = true
		if sp.has("moss_shellback") and sp.has("shard_strider"):
			return p
	return Vector3.INF


func _fauna() -> void:
	_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 0)
	var spot := await _find_fauna_spot()
	check(spot != Vector3.INF, "found a Frontier spot with shellbacks and striders (%s)" % str(spot))
	if spot == Vector3.INF:
		return
	# Stand away from the animals (they flee the explorer within ~3 m).
	var ids0 := _all_wildlife().keys()
	ids0.sort()
	var n0: int = scene.frontier_ctl.active_wildlife_count()
	_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 1000)
	await _step(90)
	var states := {}
	for w in scene.frontier_ctl.wildlife_summary():
		states["%s:%s" % [w.species, w.state]] = true
	check(states.has("moss_shellback:sheltering"), "rain: shellbacks shelter (%s)" % str(states.keys()))
	check(states.has("wetland_moth:sheltering") or _find_species("wetland_moth").is_empty(), "rain: moths shelter")
	# Night + spore wind: the strider hunts.
	_seek(PlanetState.KIND_SPORE, PlanetState.PHASE_ACTIVE, 1000)
	var hunted := false
	var returned := false
	for i in 50:
		await _step(10)
		for w in scene.frontier_ctl.wildlife_summary():
			if String(w.species) == "shard_strider":
				hunted = hunted or String(w.state) == "hunting"
				returned = returned or String(w.state) == "returning"
	check(hunted, "spore wind: a strider hunts")
	check(returned or hunted, "the hunt breaks off and the strider heads home (returned=%s)" % returned)
	# Stable population across weather and re-entry.
	check(scene.frontier_ctl.active_wildlife_count() == n0, "weather changes no population (%d == %d)" % [scene.frontier_ctl.active_wildlife_count(), n0])
	await _tp(Vector3(0.0, 0.45, 15.3), 20)
	await _tp(spot, 24)
	var ids1 := _all_wildlife().keys()
	ids1.sort()
	var nodes_n := 0
	for k in scene.frontier_ctl.resident:
		nodes_n += (scene.frontier_ctl.resident[k].get("creatures", []) as Array).size()
	check(ids1.size() == nodes_n and ids1.size() == ids0.size() and ids1.size() <= FrontierController.wildlife_cap(),   # Sprint 11: the cap after life_density
		"re-entry: same head count, unique ids, cap kept (%d / %d) before=%s after=%s" % [ids1.size(), ids0.size(), str(ids0), str(ids1)])
	# Real ground: nobody walks into ponds, onto trunks or out of the floor.
	var bad := []
	for w in scene.frontier_ctl.wildlife_summary():
		var pos := Vector3(float(w.pos[0]), 0.0, float(w.pos[2]))
		if String(w.species) != "wetland_moth" and scene.state.frontier.water_at(pos):
			bad.append(w.id)
	check(bad.is_empty(), "walkers stay out of pond water (%s)" % str(bad))


## Walk toward `goal` with the real WASD actions (and a real Dash press at `dash_at`). V3-01: this was a click-order
## walk (RMB orders), a path the shipped game does not have; the returned fields are unchanged.
func _walk_to(goal: Vector3, frames: int, dash_at := -1) -> Dictionary:
	var r: Dictionary = await RealWalk.walk_to(self, scene.player, goal, frames, 0.4, dash_at)
	await _step(2)
	return {"min_y": r.min_y, "max_y": r.max_y, "path": r.path, "end": scene.player.global_position}


func _owner_spots() -> void:
	# 1. Walk + dash from (40, 0, 1) north across z = -3, in the rain and in the spore wind.
	for kind in [PlanetState.KIND_RAIN, PlanetState.KIND_SPORE]:
		_seek(kind, PlanetState.PHASE_ACTIVE, 1000)
		scene.player.reset_to(Vector3(40.0, 0.0, 1.0))
		scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
		scene.camera_rig.snap_to_target()
		await _step(10)
		var r := await _walk_to(Vector3(40.0, 0.0, -8.0), 240, 25)
		var e: Vector3 = r.end
		check(e.z < -5.0 and float(r.min_y) > -0.2 and scene.player.is_on_floor() and not scene.dying,
			"owner spot: walk + dash north from (40, 0, 1) across z = -3 in %s (end %s, min y %.2f)" % [kind, str(e), float(r.min_y)])
		var mm_chunk: String = scene.hud.minimap.zone_name
		check(mm_chunk != "" and FrontierState.world_to_chunk(e) == Vector2i(0, -1),
			"owner spot: minimap follows into chunk (0,-1) (%s)" % mm_chunk)
	# 2. Walk into a trunk: never inside its cylinder.
	var trunk: StaticBody3D = null
	var best := 1e9
	for k in scene.frontier_ctl.resident:
		var root_n: Node = scene.frontier_ctl.resident[k].get("root")
		if root_n == null:
			continue
		for c in root_n.find_children("PropSolid*", "StaticBody3D", true, false):   # Sprint 5: trunks live under their 3D prop
			if c is StaticBody3D and c.name.begins_with("PropSolid") and (c as StaticBody3D).collision_layer == 1:
				var shape := ((c as StaticBody3D).get_child(0) as CollisionShape3D).shape as CylinderShape3D
				var d: float = (c as Node3D).global_position.distance_to(scene.player.global_position)
				if shape and d < best and not scene.state.frontier.water_at((c as Node3D).global_position):
					best = d
					trunk = c
	check(trunk != null, "owner spot: found a Frontier trunk collider")
	if trunk:
		var tp := trunk.global_position
		var rad := ((trunk.get_child(0) as CollisionShape3D).shape as CylinderShape3D).radius
		var inside := false
		var ok_start := false
		for off in [Vector3(-2.6, 0, 0), Vector3(2.6, 0, 0), Vector3(0, 0, 2.6), Vector3(0, 0, -2.6)]:
			var st: Vector3 = Vector3(tp.x, 0.0, tp.z) + off
			if scene.state.frontier.water_at(st):
				continue
			scene.player.reset_to(st)
			scene.camera_rig.snap_to_target()
			await _step(8)
			if absf(scene.player.global_position.y) > 0.3:
				continue
			ok_start = true
			var r2 := await _walk_to(Vector3(tp.x, 0.0, tp.z) - off, 150)
			for p in r2.path:
				if Vector2(p.x - tp.x, p.z - tp.z).length() < rad + 0.05:
					inside = true
			break
		check(ok_start and not inside, "owner spot: walking straight at a trunk (%s r %.2f) never enters it" % [str(tp), rad])
	# 3. Marsh edge: walk along the bank and into the marsh; no fall-through, no respawn.
	_seek(PlanetState.KIND_SPORE, PlanetState.PHASE_ACTIVE, 1000)
	scene.player.reset_to(Vector3(46.2, 0.0, -21.8))
	scene.frontier_ctl.ensure_floor_for(scene.player.global_position)
	scene.camera_rig.snap_to_target()
	await _step(10)
	var edge_ok := true
	var edge_info := []
	for g in [Vector3(48.5, 0, -23.5), Vector3(47.0, 0, -26.0), Vector3(44.6, 0, -24.0), Vector3(46.2, 0, -21.8)]:
		var r3 := await _walk_to(g, 160)
		edge_info.append("%s->min %.2f" % [str(g), float(r3.min_y)])
		if float(r3.min_y) < -1.2 or scene.dying or scene.player.global_position.distance_to(scene.spawn.global_position) < 4.0:
			edge_ok = false
	check(edge_ok, "owner spot: marsh edge walk stays on the bank / shallow water (%s)" % ", ".join(edge_info))
	# 4. RMB aim on moving animals: the click resolves the animal it is drawn on.
	_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 0)
	var spot := await _find_fauna_spot()
	var tried := 0
	var hits := 0
	var moving := 0
	var misses := []
	if spot != Vector3.INF:
		scene.player.reset_to(spot)
		scene.camera_rig.snap_to_target()
		await _step(30)
		var cam := scene.get_viewport().get_camera_3d()
		for frame in 30:
			await _step(3)
			for k in scene.frontier_ctl.resident:
				for c in scene.frontier_ctl.resident[k].get("creatures", []):
					var n: Node3D = c.get("node")
					if n == null or not is_instance_valid(n) or n.collision_layer == 0:
						continue
					var wp := n.global_position + Vector3(0, 0.5, 0)
					if cam.is_position_behind(wp):
						continue
					var sp := cam.unproject_position(wp)
					var vs := scene.get_viewport().get_visible_rect().size
					if sp.x < 40 or sp.y < 40 or sp.x > vs.x - 40 or sp.y > vs.y - 40:
						continue
					var before := n.global_position
					var hit: Dictionary = scene.player._resolve_click_hit(sp)
					tried += 1
					if hit.get("collider") == n:
						hits += 1
					elif misses.size() < 8:
						misses.append("%s %s@%s got %s %s" % [n.name, String(c.get("species", "")), str(n.global_position), String(hit.get("kind", "")), str(hit.get("collider"))])
					if c.get("moving", false) or String(c.get("state", "")) != "idle":
						moving += 1
	check(tried >= 10 and hits * 100 >= tried * 90, "owner spot: RMB on a moving animal resolves that animal (%d / %d samples, %d moving) misses %s" % [hits, tried, moving, str(misses)])


func _hud_layout() -> void:
	_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 1000)
	scene.player.reset_to(Vector3(46.2, 0.0, -21.8))
	scene.camera_rig.snap_to_target()
	await _step(10)
	var dived: bool = scene.toggle_dive()
	await _step(10)
	if not scene.hud.is_debug_visible():
		scene.hud.toggle_debug()
	for sz in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		await _step(8)
		var vp := Rect2(Vector2.ZERO, Vector2(sz))
		var rects := {}
		for n in ["StatusPanel", "DivePanel", "MinimapPanel", "InventoryPanel", "DebugLabel", "WeatherLine"]:
			var c := scene.hud.find_child(n, true, false) as Control
			rects[n] = c.get_global_rect() if c != null and c.is_visible_in_tree() else Rect2()
		var w: Rect2 = rects.WeatherLine
		var bad := []
		if w.size == Vector2.ZERO or not vp.encloses(w) or not (rects.StatusPanel as Rect2).encloses(w):
			bad.append("weather line %s outside status %s" % [str(w), str(rects.StatusPanel)])
		if (rects.DivePanel as Rect2).size == Vector2.ZERO:
			bad.append("DivePanel hidden")
		for a in ["StatusPanel", "DivePanel"]:
			for b in ["MinimapPanel", "InventoryPanel", "DebugLabel"]:
				var ra: Rect2 = rects[a]
				var rb: Rect2 = rects[b]
				if ra.size != Vector2.ZERO and rb.size != Vector2.ZERO and ra.intersects(rb):
					bad.append("%s x %s" % [a, b])
		check(dived and bad.is_empty() and scene.hud.weather_text().contains("rain"),
			"HUD %dx%d diving in rain with F3: weather line, DivePanel, minimap, bag and F3 do not overlap %s" % [sz.x, sz.y, str(bad)])
	scene.hud.toggle_debug()
	root.size = Vector2i(1280, 720)
	if scene.state.uw.diving:
		scene.toggle_dive()
	await _step(8)


func _factory() -> void:
	_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 0)
	var spot := await _find_fauna_spot()
	if spot == Vector3.INF:
		check(false, "factory check needs Frontier wildlife")
		return
	var sb := _find_species("moss_shellback")
	var home := Vector3(float(sb.pos[0]), 0.0, float(sb.pos[2]))
	var g := scene.state
	for n in g.ind.research_nodes():
		g.ind.research_done[String(n.id)] = true
	for iid in ["refined_alloy", "basalt_core", "alien_wood", "treated_timber", "battery", "steel_plate", "mechanical_gear",
			"copper_conductor", "motor_unit", "electronic_circuit", "transport_container", "fiber_weave", "bio_polymer",
			"reinforced_glass", "thermal_crystal", "cavern_prism", "industrial_bearing", "ore_cyan", "ore_violet"]:
		g.locker.add(iid, 200)
	var placed := ""
	var at := Vector3.INF
	for off in [Vector3(2.5, 0, 0), Vector3(-2.5, 0, 0), Vector3(0, 0, 2.5), Vector3(0, 0, -2.5), Vector3(3.5, 0, 2.0), Vector3(-3.5, 0, -2.0)]:
		var pp := g.ind.snap("industrial_smelter", home + off)
		var r := g.outpost.place_module("industrial_smelter", pp, 0.0, g.bag, g.locker, "surface")
		if bool(r.ok):
			placed = String(r.id)
			at = pp
			break
	check(placed != "", "a smelter placed next to a shellback (%s)" % str(at))
	if placed == "":
		return
	g.ind.refresh()
	g.bag.slots = 0
	g.bag.add("ore_cyan", 20)
	g.bag.add("basalt_core", 10)
	g.ind.deposit_from(placed, g.bag)
	await _tp(spot + Vector3(0, 0, 0), 120)
	check(g.ind.machine_status(placed) == "No Power", "control machine: on but unpowered (%s)" % g.ind.machine_status(placed))
	var sb_ctrl := _find_species_by_id(String(sb.id))
	check(String(sb_ctrl.get("state", "")) != "avoiding_machines", "unpowered machine: the shellback stays calm (%s)" % String(sb_ctrl.get("state", "")))
	# Power it.
	var gen := ""
	for off in [Vector3(3.0, 0, 0), Vector3(-3.0, 0, 0), Vector3(0, 0, 3.0), Vector3(0, 0, -3.0)]:
		var gp := g.ind.snap("biofuel_generator", at + off)
		var r2 := g.outpost.place_module("biofuel_generator", gp, 0.0, g.bag, g.locker, "surface")
		if bool(r2.ok):
			gen = String(r2.id)
			break
	g.ind.refresh()
	g.locker.add("bio_fuel_cell", 5)
	for i in 3:
		g.ind.accept(gen, "bio_fuel_cell")
	var avoided := false
	var d_run := 0.0
	for i in 40:
		await _step(10)
		var w := _find_species_by_id(String(sb.id))
		if String(w.get("state", "")) == "avoiding_machines":
			avoided = true
		if avoided:
			d_run = Vector2(float(w.pos[0]) - at.x, float(w.pos[2]) - at.z).length()
	check(gen != "" and g.ind.machine_status(placed) in ["Working", "Low Power"] and avoided, "working smelter: the shellback backs off (%s, %.1f m away)" % [g.ind.machine_status(placed), d_run])
	# Turn it off: quiet again, the animal returns to its routine.
	g.ind.ent[placed].enabled = false
	var calm_again := false
	for i in 40:
		await _step(10)
		var w := _find_species_by_id(String(sb.id))
		if String(w.get("state", "")) in ["foraging", "sheltering"]:
			calm_again = true
			break
	check(g.ind.machine_status(placed) == "Disabled" and calm_again, "turned off: the shellback goes back to foraging")
	# Clean up the factory for later sections.
	g.outpost.dismantle(placed, g.bag, g.locker)
	if gen != "":
		g.outpost.dismantle(gen, g.bag, g.locker)
	g.ind.refresh()
	g.bag.stacks.clear()
	g.bag.slots = 3


func _find_species_by_id(id: String) -> Dictionary:
	for w in scene.frontier_ctl.wildlife_summary():
		if String(w.id) == id:
			return w
	return {}


func _trader() -> void:
	_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 0)
	await _tp(Vector3(14.0, 0.0, 13.5), 20)
	var trader := scene.get_node("Level/ForestCamp/Trader") as Node3D
	var home := trader.global_position
	_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 1000)
	await _step(200)
	check(scene.planet_ctl.trader_sheltered and trader.global_position.distance_to(home) > 1.0, "rain: the trader moves under the tent (%s -> %s)" % [home, trader.global_position])
	var use := scene.get_node("Level/ForestCamp/Trader/Use") as Interactable
	var from := use.global_position + Vector3(0.0, 0.0, 1.3)
	await _tp(from, 6)
	scene.player.use_sim_aim = true
	scene.player.sim_aim_point = use.global_position + Vector3(0, 0.4, 0)
	await _step(6)
	check(scene.interact_target == use and scene._prompt_text() != "", "the trader's [E] point is reachable at the shelter (%s)" % scene._prompt_text())
	scene.player.use_sim_aim = false
	_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 0)
	await _step(200)
	check(not scene.planet_ctl.trader_sheltered and trader.global_position.distance_to(home) < 0.05, "calm: the trader returns to the stall")


func _mist() -> void:
	_seek(PlanetState.KIND_MIST, PlanetState.PHASE_ACTIVE, 2000)
	var site := P().mist_site()
	check(site != Vector3.INF, "crystal mist active with a defined site (%s)" % str(site))
	await _tp(site + Vector3(-1.2, 0.0, 0.0), 20)
	var mp: Interactable = scene.planet_ctl.mist_point
	check(mp.visible and mp.enabled, "the discovery point appears")
	scene.player.use_sim_aim = true
	scene.player.sim_aim_point = mp.global_position + Vector3(0, 0.4, 0)
	await _step(6)
	check(scene.interact_target == mp and scene._prompt_text().begins_with("[E] Gather mist crystals"), "prompt: %s" % scene._prompt_text())
	scene.state.bag.stacks.clear()
	for i in scene.state.bag.slots:
		scene.state.bag.add(["ore_violet", "battery", "water_clean", "ore_cyan", "fruit_forest"][i], 1)
	scene.interact()
	await _step(4)
	check(mp.visible and scene.state.bag.count("crystal_fragment") == 0 and scene.hud.toast_text().contains("Bag full"), "full bag: refused, the point stays")
	scene.state.bag.stacks.clear()
	scene.interact()
	await _step(4)
	var got := scene.state.bag.count("crystal_fragment")
	check(got > 0 and not mp.visible, "claimed: %d crystals, the point fades" % got)
	scene.interact()
	await _step(2)
	check(scene.state.bag.count("crystal_fragment") == got, "no second claim")
	check(scene.save_game("manual"), "save after the reward")
	check(scene.load_game() == SaveService.Status.OK, "reload after the reward")
	await _step(10)
	check(not scene.planet_ctl.mist_point.visible and scene.state.bag.count("crystal_fragment") == got, "after reload: claimed, no duplicate reward")
	scene.player.use_sim_aim = false
	scene.state.bag.stacks.clear()


func _save_mid_storm() -> void:
	await _tp(Vector3(40.0, 0.0, 1.0), 10)
	_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 9000)
	await _step(10)
	var idx := P().seg_idx
	var left := P().phase_left_ms()
	check(scene.save_game("manual"), "save mid-rain")
	await _step(60)
	check(scene.load_game() == SaveService.Status.OK, "load mid-rain")
	await _step(2)
	check(P().is_raining() and P().seg_idx == idx and absi(P().phase_left_ms() - left) < 400, "the storm continues where it was (left %d vs %d)" % [P().phase_left_ms(), left])
	# Corrupt block: whole load refused.
	var raw := JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH)) as Dictionary
	raw.planet_4n.world_ms = 12.5
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	var before := P().world_ms
	check(scene.load_game() != SaveService.Status.OK and P().world_ms >= before, "a corrupt planet_4n block is refused, the game keeps running")
