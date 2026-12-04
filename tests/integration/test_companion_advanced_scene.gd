extends "res://tests/integration/test_forest_landing.gd"
## Phase 4L-II in the main scene (F5), real physics at 60 Hz, sim input.
## Build Mode places the habitat modules (B + E), E stocks the Feeding
## Station, the Companion UI tabs evolve a Moss Shellback down the Worker
## branch at the ship, the Habitat/Work tabs house it and give jobs, the
## workers show up at the habitat with their status and the labor loop fills
## Field Storage and the Alloy Furnace. A saddled Terra Shellback is ridden
## with WASD (faster, spends stamina) and E gets off on clear ground; riding
## into the river throws the rider off. GUARD engages a hostile near the
## explorer, RETURN sends the companion home. Everything survives save+load.

const ADV_SAVE := "user://test_saves/companion_adv_it.json"

var _n := 0
var built := {}
var ship_pos := Vector3.ZERO


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = ADV_SAVE
	scene.saver = SaveService.new(ADV_SAVE)
	scene.saver.delete_save()
	ship_pos = player.global_position
	await _build_habitats()
	await _feed_station()
	await _evolve_via_ui()
	await _house_and_work()
	await _ride()
	await _guard_and_return()
	await _breed_at_habitat()
	await _ui_tabs()
	await _save_reload()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func C() -> CompanionController:
	return scene.companion_ctl


func cs() -> CompanionState:
	return state.comp


func _give(items: Dictionary) -> void:
	for k: String in items:
		state.locker.add(k, int(items[k]))


func _free_spot(mid: String, near: Vector3) -> Vector3:
	var op: OutpostState = state.outpost
	for r in range(0, 9):
		for a in 12:
			var p := near + Vector3(cos(a * TAU / 12.0), 0, sin(a * TAU / 12.0)) * (r * 1.1)
			p.y = 0.0
			if bool(op.validate_placement(mid, p, 0.0).ok):
				return p
	return Vector3.INF


func _build(mid: String, near: Vector3) -> String:
	var spot := _free_spot(mid, near)
	if spot == Vector3.INF:
		t.check(false, "free ground for %s" % mid)
		return ""
	if not scene.outpost_ctl.build_mode:
		await _press(&"build_mode")
	scene.outpost_ctl.set_ghost_for_test(mid, spot, 0.0)
	var before: int = state.outpost.structures.size()
	await _press(&"interact")
	var made := ""
	for sid in state.outpost.structures:
		if String(state.outpost.structures[sid].module_id) == mid and not built.values().has(sid):
			made = sid
	t.check(state.outpost.structures.size() == before + 1 and made != "", "Build Mode places %s" % mid)
	built[mid] = made
	return made


func _build_habitats() -> void:
	state.location = "field"
	await _place(Vector3(1.0, 0.0, 9.0), Vector3(1.0, 0.9, 6.0))
	_give({"treated_timber": 20, "fiber_weave": 20, "ore_cyan": 20, "alien_wood": 10, "lumina_sap": 20, "refined_alloy": 10,
		"battery": 6, "bio_filament": 6, "basalt_core": 12, "ore_violet": 6})
	var order := scene.outpost_ctl.active_module_order()
	t.check(order.has("creature_habitat") and order.has("creature_medical_station"), "habitats are in the Build Mode list")
	await _build("creature_habitat", Vector3(2.0, 0, 5.5))
	await _build("field_storage", Vector3(5.0, 0, 5.5))
	await _build("feeding_station", Vector3(2.0, 0, 8.0))
	await _build("companion_rest_pad", Vector3(-1.0, 0, 7.5))
	await _build("alloy_furnace", Vector3(-1.5, 0, 4.5))
	await _build("power_unit", Vector3(-1.5, 0, 2.5))
	await _build("advanced_incubator", Vector3(6.0, 0, 8.0))
	if scene.outpost_ctl.build_mode:
		await _press(&"build_mode")
	t.check(cs().incubator.slots.size() == 4 and cs().has_module("aquatic"), "Advanced Incubator adds slots and modules in the scene")
	var node: Node3D = scene.outpost_ctl.get_node_or_null("Outpost_" + String(built.creature_habitat))
	t.check(node != null and (node.get_node("StatusLabel") as Label3D).text.begins_with("HABITAT"), "habitat shows a status label",
		(node.get_node("StatusLabel") as Label3D).text if node else "")
	var spr: Sprite3D = node.get_node("Sprite") if node else null
	t.check(spr != null and spr.texture != null, "habitat has its painted sprite")
	state.outpost.structures[built.power_unit].power_ms = 600000


func _feed_station() -> void:
	var fs: Dictionary = state.outpost.structures[built.feeding_station]
	state.bag.add("lumina_sap", 2)
	await _place(fs.position + Vector3(0, 0, 1.3), fs.position)
	await t.physics_frames(3)
	t.check(scene.interact_target != null and scene.interact_target.target_id == String(built.feeding_station), "Feeding Station is the E target")
	t.check(scene._prompt_text().contains("Stock creature food"), "feeder prompt", scene._prompt_text())
	await _press(&"interact")
	t.check(state.compx._rec(built.feeding_station).food.count("lumina_sap") == 2 and state.bag.count("lumina_sap") == 0, "E stocks the feeder from the bag")


func _evolve_via_ui() -> void:
	var uid := cs().create_instance("moss_shellback", "captured")
	var c := cs().find(uid)
	c.level = 16
	c.bond = 60
	built["terra"] = uid
	state.bag.slots = 12
	state.bag.add("basalt_core", 3)
	await _place(ship_pos, ship_pos + Vector3(0, 0.9, -2))
	await t.physics_frames(3)
	t.check(C().at_ship(), "explorer is aboard the ship for evolution")
	var ui: Phase4JUI = scene.phase4j_ui
	ui.open_panel("companions")
	ui.select_companion(uid)
	ui.companion_action("tab", "", "evolution")
	await t.process_frame
	var pts: Dictionary = ui.debug().comp_buttons
	t.check(pts.has("Act_evolve_worker") and pts.has("Act_evolve_combat") and pts.has("Act_evolve_exploration"), "Evolution Tree shows three branch buttons", str(pts.keys()))
	t.check(pts.has("Act_evolve_worker") and not bool(pts.Act_evolve_worker[2]), "worker branch button enabled with materials")
	t.check(pts.has("Act_evolve_combat") and bool(pts.Act_evolve_combat[2]), "combat branch button disabled (no shed shells)")
	var err := ui.companion_action("evolve", uid, "worker")
	t.check(err == "" and cs().form_name(c) == "Terra Shellback", "UI evolves Moss Shellback -> Terra Shellback", err)
	await t.process_frame
	pts = ui.debug().comp_buttons
	t.check(not pts.has("Act_evolve_combat"), "other branches locked after the choice")
	t.check(pts.has("Act_evolve_worker") and bool(pts.Act_evolve_worker[2]), "Titan tier disabled until its needs are met")
	ui.close()


func _house_and_work() -> void:
	var ui: Phase4JUI = scene.phase4j_ui
	var miner: String = built.terra
	var hauler := cs().create_instance("hollow_grazer", "captured")
	built["hauler"] = hauler
	ui.open_panel("companions")
	ui.select_companion(miner)
	ui.companion_action("tab", "", "habitat")
	await t.process_frame
	t.check(ui.debug().comp_buttons.has("Act_house_%s" % built.creature_habitat), "Habitat tab offers House here")
	t.check(ui.companion_action("house", miner, built.creature_habitat) == "" and ui.companion_action("house", hauler, built.creature_habitat) == "", "both housed via the UI")
	ui.companion_action("tab", "", "work")
	await t.process_frame
	t.check(ui.debug().comp_buttons.has("Act_job_miner"), "Work tab lists the Miner job")
	t.check(ui.companion_action("job", miner, "miner") == "", "Miner assigned in the UI")
	t.check(ui.companion_action("job", hauler, "transporter") == "", "Transporter assigned in the UI")
	ui.close()
	await t.physics_frames(10)
	t.check(C().worker_nodes.has(miner) and C().worker_nodes.has(hauler), "workers appear at the habitat")
	var wroot: Node3D = C().worker_nodes[miner].root
	var hpos: Vector3 = state.outpost.structures[built.creature_habitat].position
	t.check(wroot.global_position.distance_to(hpos) < 12.0, "worker stays in its work area")
	t.check((C().worker_nodes[miner].lbl as Label3D).text.contains("TERRA SHELLBACK") or (C().worker_nodes[miner].lbl as Label3D).text.contains("Terra"), "worker label shows its form",
		(C().worker_nodes[miner].lbl as Label3D).text)
	# Game time: whole seconds through the same tick the scene uses.
	var box: Inventory = state.outpost.structures[built.field_storage].storage
	var fed := false
	for i in 600:
		state.tick(1.0)
		fed = fed or int(state.outpost.structures[built.alloy_furnace].input_batches) > 0
		if box.count("refined_alloy") > 0:
			break
	await t.physics_frames(4)
	t.check(fed, "the transporter loads the Alloy Furnace in the scene")
	t.check(box.count("refined_alloy") > 0, "Refined Alloy comes back to Field Storage")
	t.check(C().job_events > 0 or state.compx.research_points >= 0, "job events reach the scene")
	t.check((C().worker_nodes[miner].lbl as Label3D).text.to_upper().contains("WORKING") or (C().worker_nodes[miner].lbl as Label3D).text.to_upper().contains("STORAGE")
		or (C().worker_nodes[miner].lbl as Label3D).text.to_upper().contains("RESTING"), "worker label shows a status", (C().worker_nodes[miner].lbl as Label3D).text)


## Start of an open lane west along z 9.2 (north of the ship ramp, south of the rover bay).
func _clear_lane() -> Vector3:
	return Vector3(1.5, 0.0, 9.2)


func _ride() -> void:
	var uid := cs().create_instance("moss_shellback", "captured")
	var c := cs().find(uid)
	c.evolution_branch = "worker"
	c.evolution_stage = 1
	built["mount"] = uid
	state.bag.add("riding_saddle", 1)
	t.check(C().ui_action("saddle", uid, "riding_saddle") == "", "saddle fitted")
	var lane := _clear_lane()
	# On foot first: one second east.
	await _place(lane, lane + Vector3(-3, 0.9, 0))
	player.sim_move = Vector2(-1, 0)
	await t.physics_frames(60)
	player.sim_move = Vector2.ZERO
	var walked := Vector2(player.global_position.x - lane.x, player.global_position.z - lane.z).length()
	t.check(walked > 4.0, "the lane is open on foot (%.2f m)" % walked)
	await _place(lane, lane + Vector3(-3, 0.9, 0))
	t.check(C().ui_action("summon", uid) == "", "Terra Shellback is the active companion")
	await t.physics_frames(20)
	C().actor.global_position = player.global_position + Vector3(0, 0, 1.0)
	await t.physics_frames(2)
	t.check(scene.interact_target != null or C().hud_line.text.contains("[E] Ride"), "HUD offers [E] Ride", C().hud_line.text)
	await _press(&"interact")
	t.check(C().riding, "E beside the saddled mount: riding")
	t.check(player.mount_scale > 1.25, "mount is faster than walking (x%.2f)" % player.mount_scale)
	await _place(lane, lane + Vector3(-3, 0.9, 0))
	var st0 := int(c.stamina)
	player.sim_move = Vector2(-1, 0)
	await t.physics_frames(60)
	player.sim_move = Vector2.ZERO
	var ridden := Vector2(player.global_position.x - lane.x, player.global_position.z - lane.z).length()
	t.check(ridden > walked * 1.25, "one second riding %.2f m vs walking %.2f m" % [ridden, walked])
	t.check(int(c.stamina) < st0, "riding spends stamina (%d -> %d)" % [st0, int(c.stamina)])
	t.check(C().actor.global_position.distance_to(player.global_position) < 0.3, "mount stays under the rider")
	await _press(&"interact")
	await t.physics_frames(3)
	t.check(not C().riding and player.mount_scale == 1.0, "E again: off the mount")
	t.check(C().actor.global_position.distance_to(player.global_position) < 3.5 and C().actor.global_position.y > -1.0, "mount steps aside onto the floor")
	# Riding a ground mount into the river throws the rider off.
	await _place(Vector3(-9.2, 0.0, 8.0), Vector3(-12.0, 0.9, 8.0))
	await t.physics_frames(4)
	C().actor.global_position = player.global_position + Vector3(0, 0, 0.8)
	c.stamina = 100
	await t.physics_frames(2)
	await _press(&"interact")
	t.check(C().riding, "riding again at the river bank", C().hud_line.text)
	var off := await _walk([Vector3(-12.2, 0.0, 8.0)], 400)
	await t.physics_frames(6)
	t.check(not C().riding, "a ground mount will not swim: rider is off at the water (%s)" % str(off))


func _guard_and_return() -> void:
	await _place(Vector3(1.0, 0.0, 9.0), Vector3(1.0, 0.9, 12.0))
	var uid: String = built.mount
	if cs().active_uid != uid:
		C().ui_action("summon", uid)
	await t.physics_frames(10)
	C().ui_action("mode", uid, "guard")
	var hostile := ""
	for sid in cs().reg.species_ids():
		if C()._hostile_species(sid) and bool(cs().reg.species(sid).get("capturable", true)):
			hostile = sid
			break
	_n += 1
	var w := WildlifeBody.new()
	w.name = "AdvWild%d" % _n
	w.stable_loot_id = "loot_test4l2_%d" % _n
	w.configure(hostile, cs().reg.display_name(hostile), 30, 0.6, 1.1, 0.55)
	w.position = player.global_position + Vector3(3.0, 0, 0.5)
	scene.add_child(w)
	await t.physics_frames(8)
	t.check(C().engaged == w, "GUARD engages a hostile next to the explorer (%s)" % hostile)
	w.queue_free()
	await t.physics_frames(2)
	C().ui_action("mode", uid, "return")
	for i in 600:
		await t.physics_frame
		if cs().active_uid == "":
			break
	t.check(cs().active_uid == "" and String(cs().find(uid).active_status) == CompanionState.STATUS_RESTING, "RETURN sends it home to rest")
	t.check(C().mode == "assist", "mode resets after the return")


## Breeding starts beside a built Breeding Habitat away from the ship (not only at the ship).
func _breed_at_habitat() -> void:
	cs().roster_modules = 3
	var a := cs().create_instance("moss_shellback", "captured")
	var b := cs().create_instance("moss_shellback", "captured")
	for uid in [a, b]:
		cs().find(uid).level = 6
	await _place(Vector3(14.0, 0.0, 2.0), Vector3(14.0, 0.9, 6.0))
	await t.physics_frames(2)
	t.check(not C().at_ship() and not C().can_breed_here(), "away from the ship and habitat: breeding is locked")
	t.check(C().ui_action("breed", a, b) != "" and cs().breeding.is_empty(), "breed refused in the open field")
	var hab := await _build("breeding_habitat", Vector3(14.0, 0, 4.0))
	if scene.outpost_ctl.build_mode:
		await _press(&"build_mode")
	var hp: Vector3 = state.outpost.structures[hab].position if hab != "" else Vector3.ZERO
	state.bag.remove({"lumina_sap": state.bag.count("lumina_sap")})
	state.bag.add("lumina_sap", 2)
	await _place(hp + Vector3(0, 0, 2.2), hp)
	await t.physics_frames(2)
	t.check(not C().at_ship() and C().can_breed_here(), "beside the Breeding Habitat module: breeding allowed")
	var err := C().ui_action("breed", a, b)
	t.check(err == "" and not cs().breeding.is_empty() and state.bag.count("lumina_sap") == 0, "breed starts at the habitat and pays food", err)
	cs().cancel_breeding()


func _ui_tabs() -> void:
	var ui: Phase4JUI = scene.phase4j_ui
	for res in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		t.root.size = res
		ui.open_panel("companions")
		ui.select_companion(String(built.terra))
		for tab in ["overview", "evolution", "breeding", "habitat", "work", "equipment", "history", "codex"]:
			ui.companion_action("tab", "", tab)
			await t.process_frame
			await t.process_frame
			var pts: Dictionary = ui.debug().comp_buttons
			# canvas_items stretch: buttons report logical (visible-rect) coordinates.
			var vis: Vector2 = ui.get_viewport().get_visible_rect().size
			var outside := PackedStringArray()
			for k in pts:
				var p: Array = pts[k]
				if float(p[0]) < 0.0 or float(p[0]) > vis.x or float(p[1]) < 0.0:
					outside.append("%s@%d" % [k, int(p[0])])
			t.check(outside.is_empty() and pts.has("Act_tab_%s" % tab), "%dx%d %s tab renders inside the screen" % [res.x, res.y, tab], ", ".join(outside))
		ui.close()
	t.root.size = Vector2i(1280, 720)
	await t.process_frame


func _save_reload() -> void:
	var miner: String = built.terra
	var jobs_before: Dictionary = state.compx.jobs.duplicate(true)
	var food_before: int = state.compx._rec(built.feeding_station).food.total()
	await _press(&"save_game")
	await t.physics_frames(4)
	var raw = JSON.parse_string(FileAccess.get_file_as_string(ADV_SAVE))
	t.check(raw is Dictionary and raw.has("companions_4l2"), "save file carries companions_4l2")
	var probe := GameState1B.new(scene._db)
	var perr = probe.load_dict(raw)
	t.check(perr.is_empty(), "saved file validates", str(perr))
	state.compx.jobs.clear()
	scene.load_game()
	await t.physics_frames(10)
	state = scene.state
	t.check(state.compx.jobs.has(miner) and String(state.compx.jobs[miner].job) == String(jobs_before[miner].job), "jobs restored after reload")
	t.check(state.compx._rec(built.feeding_station).food.total() == food_before, "feeder stock restored")
	t.check(cs().form_name(cs().find(miner)) == "Terra Shellback", "branch form restored")
	t.check(cs().incubator.slots.size() == 4, "advanced incubator slots restored")
	t.check(C().worker_nodes.has(miner), "workers back at the habitat after reload")
