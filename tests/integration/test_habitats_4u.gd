extends "res://tests/integration/test_forest_landing.gd"
## Phase 4U U0: wildlife habitats react to the saved Planet Clock / weather / light (HabitatRules4U).
##   rules: decision table per species, deterministic, untouched species keep their older behaviour;
##   scene: Shard Strider (Frontier) shelters in rain and ranges in crystal mist; Root Weaver / Hollow Grazer
##   (cave L-2) retreat / huddle in rain, weave / rest at night, graze by day; Lantern Stalker (Luminous
##   Cavern) recoils from the flashlight; the Glowfin school drops deep in rain; a Frontier chunk unloaded and
##   reloaded keeps the same animals (no duplicates).

const H_SAVE := "user://test_saves/habitats_4u.json"
const SEED := 40291


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	_rules()
	await _boot()
	scene.save_path = H_SAVE
	scene.saver = SaveService.new(H_SAVE)
	scene.saver.delete_save()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	scene.state.frontier.ensure_seed(SEED)
	await _frontier()
	await _glowfins()
	await _cave_l1()
	await _cave_l2()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func P() -> PlanetState:
	return scene.state.planet


func _rules() -> void:
	var rain := {"raining": true}
	var night := {"night": true}
	var day := {}
	t.check(String(HabitatRules4U.decide("moss_shellback", rain).state) == "sheltering" and HabitatRules4U.decide("moss_shellback", day).is_empty(), "Shellback: rain -> shelter, else its 4N behaviour")
	t.check(String(HabitatRules4U.decide("shard_strider", rain).state) == "sheltering_in_habitat" and String(HabitatRules4U.decide("shard_strider", {"mist": true}).state) == "ranging_in_mist", "Shard Strider: rain shelter, mist ranging")
	t.check(String(HabitatRules4U.decide("root_weaver", rain).state) == "retreating_to_roots" and String(HabitatRules4U.decide("root_weaver", night).state) == "weaving" and String(HabitatRules4U.decide("root_weaver", day).state) == "resting_in_roots", "Root Weaver: rain / night / day")
	t.check(String(HabitatRules4U.decide("hollow_grazer", day).state) == "grazing" and String(HabitatRules4U.decide("hollow_grazer", night).state) == "resting" and String(HabitatRules4U.decide("hollow_grazer", rain).state) == "huddling", "Hollow Grazer: graze by day, rest at night, huddle in rain")
	t.check(String(HabitatRules4U.decide("glowfin", rain).state) == "sheltering_deep" and String(HabitatRules4U.decide("glowfin", {"windy": true}).state) == "riding_current", "Glowfin: deep in rain, current in spore wind")
	t.check(String(HabitatRules4U.decide("lantern_stalker", {"flashlight_near": true}).state) == "recoiling_from_light" and String(HabitatRules4U.decide("lantern_stalker", night).state) == "lurking", "Lantern Stalker: recoils from a lamp, lurks at night")
	t.check(HabitatRules4U.decide("wetland_moth", rain).is_empty() and HabitatRules4U.decide("unknown_species", rain).is_empty(), "other species keep their existing behaviour")
	var same := true
	for i in 20:
		var ctx := {"raining": i % 3 == 0, "night": i % 2 == 0, "mist": i % 5 == 0, "windy": i % 7 == 0}
		for sp in HabitatRules4U.SPECIES:
			if str(HabitatRules4U.decide(sp, ctx)) != str(HabitatRules4U.decide(sp, ctx.duplicate())):
				same = false
	t.check(same, "decisions are deterministic for the same context")
	var away := HabitatRules4U.goal_point({"goal": "away"}, Vector3.ZERO, Vector3.ONE, Vector3.INF, Vector3(0, 0, 5), Vector3(0, 0, 3), 0.0, 0.0)
	t.check(away.z < 3.0, "'away' goal points away from the lamp")
	var shel := HabitatRules4U.goal_point({"goal": "shelter"}, Vector3(1, 0, 1), Vector3.ZERO, Vector3.INF, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0)
	t.check(shel == Vector3(1, 0, 1), "no shelter in the chunk: falls back to home")


func _frontier_strider() -> Dictionary:
	for k in scene.frontier_ctl.resident:
		for c in (scene.frontier_ctl.resident[k] as Dictionary).get("creatures", []):
			if String((c as Dictionary).species) == "shard_strider":
				return {"key": k, "c": c}
	return {}


func _frontier() -> void:
	# Stream Frontier chunks until a Shard Strider is resident.
	var found := {}
	for p in [Vector3(48, 0, -6), Vector3(60, 0, -20), Vector3(76, 0, -10), Vector3(60, 0, 10), Vector3(90, 0, -30), Vector3(44, 0, -30), Vector3(100, 0, 0)]:
		scene.frontier_ctl.ensure_floor_for(p)
		player.reset_to(p + Vector3(0, 0.1, 0))
		await t.physics_frames(20)
		found = _frontier_strider()
		if not found.is_empty():
			break
	if found.is_empty():
		t.check(false, "a Shard Strider is resident near the route (seed %d)" % SEED)
		return
	var c: Dictionary = found.c
	var node: Node3D = c.node
	player.reset_to(node.global_position + Vector3(8.5, 0.1, 0))
	await t.physics_frames(4)
	P().qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 1000, 400)
	await t.physics_frames(30)
	t.check(String(c.state) == "sheltering_in_habitat", "rain: the Shard Strider heads for cover", String(c.state))
	P().qa_seek(PlanetState.KIND_MIST, PlanetState.PHASE_ACTIVE, 1000, 400)
	await t.physics_frames(30)
	t.check(String(c.state) == "ranging_in_mist", "crystal mist: the Shard Strider ranges out", String(c.state))
	# Unload + reload the chunk: same animals, no duplicates.
	var k: String = found.key
	var ids_before: Array = []
	for cc in (scene.frontier_ctl.resident[k] as Dictionary).creatures:
		ids_before.append(String(cc.id))
	ids_before.sort()
	var total_before := 0
	for kk in scene.frontier_ctl.resident:
		total_before += ((scene.frontier_ctl.resident[kk] as Dictionary).get("creatures", []) as Array).size()
	scene.frontier_ctl.clear_all_chunks()
	await t.physics_frames(3)
	scene.frontier_ctl.ensure_floor_for(node.global_position if is_instance_valid(node) else player.global_position)
	await t.physics_frames(20)
	var ids_after: Array = []
	if scene.frontier_ctl.resident.has(k):
		for cc in (scene.frontier_ctl.resident[k] as Dictionary).creatures:
			ids_after.append(String(cc.id))
	ids_after.sort()
	t.check(ids_after == ids_before and not ids_after.is_empty(), "chunk reload: the same animals by id", "%s vs %s" % [ids_before, ids_after])
	var wb := 0
	for n in scene.get_tree().get_nodes_in_group("enemy"):
		if n is WildlifeBody and String((n as WildlifeBody).name) in ids_after:
			wb += 1
	t.check(wb == ids_after.size(), "chunk reload: one body per animal (no duplicates)", "%d bodies for %d ids" % [wb, ids_after.size()])
	P().qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 1000, 400)


func _glowfins() -> void:
	scene.frontier_ctl.ensure_floor_for(Vector3(54.0, 0.0, -30.0))
	player.reset_to(Vector3(54.0, 0.1, -38.0))
	var reef: Node = null
	for i in 60:
		await t.physics_frame
		reef = scene.rover_ctl.resident.get("ShallowGlowReef")
		if reef != null and reef.get("glowfins") is Array and not (reef.glowfins as Array).is_empty():
			break
	if reef == null or not reef.get("glowfins") is Array or (reef.glowfins as Array).is_empty():
		t.check(false, "the Shallow Glow Reef has a glowfin school", "resident=%s pos=%s" % [scene.rover_ctl.resident.keys(), player.global_position])
		return
	P().qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 1000, 400)
	var y0 := 0.0
	for i in 80:
		await t.physics_frame
	for f in reef.glowfins:
		y0 += (f as Node3D).position.y
	y0 /= float((reef.glowfins as Array).size())
	t.check(String(reef.glowfin_state) == "sheltering_deep" and y0 < 0.72, "rain: the Glowfin school drops deeper", "%s y=%.2f" % [reef.glowfin_state, y0])
	P().qa_seek(PlanetState.KIND_SPORE, PlanetState.PHASE_ACTIVE, 1000, 400)
	await t.physics_frames(4)
	t.check(String(reef.glowfin_state) == "riding_current", "spore wind: the school rides the current", String(reef.glowfin_state))
	P().qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 1000, 400)


func _cave_l1() -> void:
	t.check(scene.cave_ctl.enter_cave(), "entered the Luminous Cavern")
	await t.physics_frames(10)
	var stalker := {}
	for c in scene.cave_ctl._creatures:
		if String(c.species) == "lantern_stalker":
			stalker = c
			break
	if stalker.is_empty():
		t.check(false, "Luminous Cavern has a Lantern Stalker")
		return
	var sn: Node3D = stalker.node
	player.reset_to(sn.global_position + Vector3(4.6, 0.1, 0))
	await t.physics_frames(4)
	scene.state.flashlight_on = true
	player.set_flashlight(true)
	var d0 := sn.global_position.distance_to(player.global_position)
	await t.physics_frames(60)
	t.check(String(stalker.state) == "recoiling_from_light" and sn.global_position.distance_to(player.global_position) > d0, "flashlight on: the Lantern Stalker backs away", "%s %.2f -> %.2f" % [stalker.state, d0, sn.global_position.distance_to(player.global_position)])
	scene.state.flashlight_on = false
	player.set_flashlight(false)
	await t.physics_frames(10)
	t.check(String(stalker.state) != "recoiling_from_light", "flashlight off: it stops recoiling", String(stalker.state))


func _ug_creature(species: String) -> Dictionary:
	for c in scene.ug_ctl.creatures:
		if String(c.species) == species:
			return c
	return {}


func _cave_l2() -> void:
	t.check(scene.ug_ctl.travel_to_layer("underground_l2"), "travelled to cave L-2 (Ancient Root Network)")
	await t.physics_frames(20)
	var weaver := _ug_creature("root_weaver")
	var grazer := _ug_creature("hollow_grazer")
	if weaver.is_empty() or grazer.is_empty():
		t.check(false, "L-2 has a Root Weaver and a Hollow Grazer")
		return
	# Keep the explorer far so nobody flees or chases.
	player.reset_to(Vector3(0.0, -79.9, -24.0))
	await t.physics_frames(4)
	var far := (weaver.node as Node3D).global_position + Vector3(0, 0, 30)
	player.global_position = Vector3(far.x, player.global_position.y, far.z)
	P().qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 1000, 400)
	await t.physics_frames(10)
	t.check(String(weaver.state) == "retreating_to_roots" and String(grazer.state) == "huddling", "rain: weaver retreats into the roots, grazer huddles", "%s / %s" % [weaver.state, grazer.state])
	P().qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 1000, 400)
	# Seek the clock to night.
	var guard := 0
	while P().light_phase() != PlanetState.LIGHT_NIGHT and guard < 400:
		P().tick_ms(60000, true)
		guard += 1
	if P().is_raining() or P().mist_active():
		P().qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 0, 400)
	await t.physics_frames(10)
	if P().light_phase() == PlanetState.LIGHT_NIGHT and not P().is_raining():
		t.check(String(weaver.state) == "weaving" and String(grazer.state) == "resting", "night: weaver weaves, grazer rests", "%s / %s" % [weaver.state, grazer.state])
	else:
		t.check(false, "could not reach a dry night on the clock", P().light_phase())
	guard = 0
	while P().light_phase() == PlanetState.LIGHT_NIGHT and guard < 400:
		P().tick_ms(60000, true)
		guard += 1
	if P().is_raining():
		P().qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 0, 400)
	await t.physics_frames(10)
	t.check(String(grazer.state) == "grazing", "day: the grazer grazes", String(grazer.state))
