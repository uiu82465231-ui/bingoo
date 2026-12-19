extends SceneTree
## Phase 4W-02B scene checks: the four Guardian industry upgrades in the real main scene. Frontier chunks unloading and
## reloading around a running factory, the battery label and gauge with the boosted capacity, and the game's own save and
## load. Buildings are placed with `OutpostState.place_module` on valid ground (labelled fixture, not Build Mode input);
## materials and Guardian attunement are given directly. Writes only under user://test_saves/.
##   godot --headless --path . --fixed-fps 60 -s res://tests/qa/test_industry_effects_4w02b_qa.gd

const SAVE_PATH := "user://test_saves/industry_effects_4w02b_qa.json"
const UPGRADES := ["advanced_bio_reactor", "crystal_power_upgrade", "advanced_energy_storage", "industrial_cooling_module"]
const PARTS := [["biofuel_generator", 0.0, 0.0], ["industrial_battery", 3.0, 0.0], ["power_distributor", 4.5, 3.0],
	["industrial_smelter", 7.0, 0.0]]

var passed := 0
var failed := 0
var scene: ForestLanding
var ids := {}


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	_run()


func _step(n := 4) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _ind() -> IndustryState:
	return scene.state.ind


## First frontier origin where every part fits.
func _find_origin() -> Vector3:
	for z in range(2, 14):
		for x in range(37, 52):
			var o := Vector3(x, 0, z)
			var ok := true
			for e in PARTS:
				var p := _ind().snap(String(e[0]), o + Vector3(float(e[1]), 0, float(e[2])))
				if not bool(scene.state.outpost.validate_placement(String(e[0]), p, 0.0).ok):
					ok = false
					break
			if ok:
				return o
	return Vector3.INF


func _stand(pos: Vector3) -> void:
	scene.player.reset_to(pos)
	scene.frontier_ctl.ensure_floor_for(pos)
	await _step(30)


func _label(sid: String) -> String:
	return String((scene.industry_ctl._nodes[sid].lbl as Label3D).text)


func _gauge(sid: String) -> float:
	return (scene.industry_ctl._nodes[sid].gauge as Node3D).scale.x


func _run() -> void:
	print("=== STARLiT Phase 4W-02B industrial effects scene QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	scene.enemy_ai_enabled = false
	scene.hide_os_cursor = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.saver.delete_save()
	var state: GameState1B = scene.state
	state.location = "field"
	scene.player.use_sim_input = true
	state.frontier.ensure_seed()
	for n in _ind().research_nodes():
		_ind().research_done[String(n.id)] = true
	state.locker.slots = 600
	var origin := _find_origin()
	check(origin != Vector3.INF, "free frontier ground for the factory at %s" % str(origin))
	if origin == Vector3.INF:
		_finish()
		return
	for e in PARTS:
		var mid := String(e[0])
		var cost: Dictionary = state.outpost.module_def(mid).get("cost", {})
		for k in cost:
			state.locker.add(String(k), int(cost[k]))
		var r := state.outpost.place_module(mid, _ind().snap(mid, origin + Vector3(float(e[1]), 0, float(e[2]))), 0.0, state.bag, state.locker, "surface")
		check(bool(r.ok), "place %s %s" % [mid, String(r.get("reason", ""))])
		ids[mid] = String(r.get("id", ""))
	_ind().refresh()
	for rid in UPGRADES:
		var def: Dictionary = state.guardian4r.recipe_def(rid)
		state.guardian4r.attuned[String(def.guardian)] = true
		for iid in def.cost:
			state.locker.add(String(iid), int(def.cost[iid]))
		check(bool(state.guardian4r.craft_guardian_item(rid, state.bag, state.locker).ok), "craft %s in the live scene" % rid)

	var gen: String = ids["biofuel_generator"]
	var bat: String = ids["industrial_battery"]
	var sm: String = ids["industrial_smelter"]
	for i in 4:
		_ind().accept(gen, "bio_fuel_cell")
	_ind().set_recipe(sm, "smelt_alloy")
	for i in 12:
		_ind().accept(sm, "ore_cyan")
	for i in 6:
		_ind().accept(sm, "basalt_core")
	_ind().ent[bat].charge_j = 2200000       # above the base 2000000 J: 88 % of the boosted 2500000 J

	await _stand(origin + Vector3(3, 0, 5))
	check(_label(bat).ends_with("88%") or _label(bat).ends_with("89%"), "battery label reads against 2500000 J: %s" % _label(bat).replace("\n", " "))
	check(_gauge(bat) > 0.85 and _gauge(bat) <= 1.0, "battery gauge stays inside the case: %.3f" % _gauge(bat))
	check(_ind().satisfaction(sm) == 1000 and _ind().machine_speed_pct(sm) == 115, "smelter powered and cooled in the scene")

	var resident_near: Array = scene.frontier_ctl.resident.keys()
	var unloads_before := scene.frontier_ctl.unloads
	var progress_before := int(_ind().ent[sm].progress_ms) + int(_ind().ent[sm].crafted) * 8000
	await _stand(origin + Vector3(160, 0, 5))
	await _step(240)
	var gone := true
	for k in resident_near:
		var c := FrontierState.world_to_chunk(origin)
		if String(k) == "%d,%d" % [c.x, c.y]:
			gone = not scene.frontier_ctl.resident.has(k)
	check(gone and scene.frontier_ctl.unloads > unloads_before, "the factory's chunk unloaded (%d unloads)" % (scene.frontier_ctl.unloads - unloads_before))
	var progress_after := int(_ind().ent[sm].progress_ms) + int(_ind().ent[sm].crafted) * 8000
	check(progress_after > progress_before and _ind().battery_cap(bat) == 2500000, "production continues while unloaded (%d -> %d)" % [progress_before, progress_after])
	await _stand(origin + Vector3(3, 0, 5))
	check(scene.frontier_ctl.resident.size() > 0 and _ind().ent.has(sm), "chunk reloaded around the same factory")

	scene._sync_player_into_state()
	var charge := int(_ind().ent[bat].charge_j)
	var before_json := JSON.stringify(_ind().to_dict())
	check(scene.saver.save(scene.state), "save with the upgrades")
	for pass_no in 2:
		scene.load_game()
		check(JSON.stringify(_ind().to_dict()) == before_json, "load %d restores the factory exactly" % (pass_no + 1))
		check(_ind().battery_cap(bat) == 2500000 and _ind().machine_speed_pct(sm) == 115 and int(_ind().ent[bat].charge_j) == charge,
			"load %d: bonuses active once, charge %d kept" % [pass_no + 1, charge])
		await _step(8)
		before_json = JSON.stringify(_ind().to_dict())
		charge = int(_ind().ent[bat].charge_j)
		check(scene.saver.save(scene.state), "resave after load %d" % (pass_no + 1))
	var s: Dictionary = _ind().stats
	check(int(s.gen_j) + int(s.discharged_j) == int(s.used_j) + int(s.charged_j), "energy ledger balances: %s" % str(s))
	_finish()


func _finish() -> void:
	scene.saver.delete_save()
	print("INDUSTRY EFFECTS 4W-02B QA RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
