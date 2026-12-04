extends "res://tests/integration/test_forest_landing.gd"
## Phase 4M in the main scene (F5), real physics at 60 Hz, sim input.
## Build Mode [9] categories and [0] search, a Research Station powered by the
## old Power Unit researches Logistics I, Power Systems I and Logistics II
## through the Industry window ([8]) buttons. Then Build Mode places a crusher
## line: storage -> inserter -> belts -> Ore Crusher -> belt -> storage,
## powered by a pole, a Bio-Fuel Generator (fuel loaded with E) and a battery.
## Ore loaded with E comes out as Crystal Fragments; the window's eight tabs
## render inside the screen at 960x540 / 1280x720 / 1920x1080 and block
## gameplay input while open; everything survives save + reload.

const IND_SAVE := "user://test_saves/industry_it.json"

# Layout relative to an origin with whole-metre coordinates (2-cell buildings
# snap to cell corners, 1-cell parts to cell centres).
const LAYOUT := [
	["research_station", 1.0, 5.0],
	["power_unit", 1.0, 7.2],
	["industrial_storage", 0.0, 0.0],
	["inserter_basic", 1.5, 0.5],
	["conveyor_basic", 2.5, 0.5],
	["conveyor_basic", 3.5, 0.5],
	["conveyor_basic", 4.5, 0.5],
	["ore_crusher", 6.0, 0.0],
	["conveyor_basic", 7.5, 0.5],
	["industrial_storage", 9.0, 0.0],
	["power_pole", 5.5, 2.5],
	["biofuel_generator", 6.0, 4.0],
	["industrial_battery", 8.5, 3.5],
]

var built := {}
var origin := Vector3.INF


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = IND_SAVE
	scene.saver = SaveService.new(IND_SAVE)
	scene.saver.delete_save()
	state.location = "field"
	_find_origin()
	if origin == Vector3.INF:
		t.check(false, "free ground for the industry layout")
		scene.queue_free()
		return
	await _categories_and_search()
	await _research_via_ui()
	await _build_line()
	await _run_line()
	await _panel_tabs()
	await _save_reload()
	scene.saver.delete_save()
	Engine.time_scale = 1.0
	scene.queue_free()
	await t.process_frame


func I() -> IndustryState:
	return state.ind


func _pos(entry: Array) -> Vector3:
	var p := origin + Vector3(float(entry[1]), 0, float(entry[2]))
	return I().snap(String(entry[0]), p) if I().is_industrial(String(entry[0])) else p


## The first origin near the bay where every part of the layout is valid ground.
func _find_origin() -> void:
	var op: OutpostState = state.outpost
	# Ground check only: research locks are tested later, so unlock while searching.
	var saved_done := I().research_done.duplicate()
	for n in I().research_nodes():
		I().research_done[String(n.id)] = true
	_search_origin(op)
	I().research_done = saved_done


func _search_origin(op: OutpostState) -> void:
	for r in range(0, 14):
		for a in maxi(1, r * 6):
			var o := Vector3(roundf(4.0 + cos(a * TAU / maxf(1.0, r * 6.0)) * r), 0, roundf(10.0 + sin(a * TAU / maxf(1.0, r * 6.0)) * r))
			var ok := true
			for e in LAYOUT:
				var mid := String(e[0])
				var p := o + Vector3(float(e[1]), 0, float(e[2]))
				if I().is_industrial(mid):
					p = I().snap(mid, p)
				if not bool(op.validate_placement(mid, p, 0.0).ok):
					ok = false
					break
			if ok:
				origin = o
				print("    industry layout origin %s" % str(o))
				return


func _give(items: Dictionary) -> void:
	for k: String in items:
		state.locker.add(k, int(items[k]))


func _cost_all() -> void:
	var need := {}
	for e in LAYOUT:
		var cost: Dictionary = state.outpost.module_def(String(e[0])).get("cost", {})
		for k in cost:
			need[k] = int(need.get(k, 0)) + int(cost[k]) * 2
	_give(need)


func _build(idx: int) -> String:
	var e: Array = LAYOUT[idx]
	var mid := String(e[0])
	if not scene.outpost_ctl.build_mode:
		await _press(&"build_mode")
	scene.outpost_ctl.set_ghost_for_test(mid, _pos(e), 0.0)
	var before: int = state.outpost.structures.size()
	await _press(&"interact")
	var made := ""
	for sid in state.outpost.structures:
		if String(state.outpost.structures[sid].module_id) == mid and not built.values().has(sid):
			made = sid
	t.check(state.outpost.structures.size() == before + 1 and made != "", "Build Mode places %s" % mid, String(scene.hud.toast_text()) if scene.hud.has_method("toast_text") else "")
	built["%s#%d" % [mid, idx]] = made
	return made


func _categories_and_search() -> void:
	_cost_all()
	await _place(origin + Vector3(3, 0, 2.5), origin + Vector3(3, 0.9, 0))
	await _press(&"build_mode")
	var oc = scene.outpost_ctl
	t.check(oc.build_mode, "B opens Build Mode")
	var cats: Array = oc.categories()
	t.check(cats.has("production") and cats.has("logistics") and cats.has("power") and cats.has("research") and cats.has("storage"), "Build Mode has the industrial categories", str(cats))
	var seen := {}
	for i in cats.size():
		await _press(&"build_category")
		seen[oc.current_category()] = oc.active_module_order().size()
	t.check(seen.size() == cats.size(), "[9] cycles through every category", str(seen))
	while oc.current_category() != "production":
		await _press(&"build_category")
	var prod: Array = oc.active_module_order()
	t.check(prod.has("ore_crusher") and not prod.has("conveyor_basic") and not prod.has("power_unit"), "Production lists machines only", str(prod))
	while oc.current_category() != "all":
		await _press(&"build_category")
	await _press(&"build_search")
	t.check(oc.search_active, "[0] opens the search box")
	var n_struct: int = state.outpost.structures.size()
	for a in [&"toggle_companions", &"toggle_inventory", &"interact", &"build_mode"]:
		await _press(a)
	t.check(oc.search_active and oc.build_mode and not scene.phase4j_ui.is_open() and state.outpost.structures.size() == n_struct,
		"while typing a search, H / I / E / B are text, not hotkeys")
	oc.set_search("crush")
	var found: Array = oc.active_module_order()
	t.check(found == ["ore_crusher"], "search 'crush' finds the Ore Crusher only", str(found))
	await _press(&"star_map_close")
	t.check(not oc.search_active and oc.search_text == "", "Esc closes the search and clears it")
	oc.set_search("zzzz")
	t.check(oc.selected_module_id() == "", "a search with no match selects nothing")
	var r: Dictionary = oc.confirm_placement()
	t.check(not bool(r.ok), "nothing is placed when the search matches nothing")
	oc.set_search("")
	# A locked building shows as LOCKED and is refused.
	scene.outpost_ctl.set_ghost_for_test("conveyor_basic", _pos(LAYOUT[4]), 0.0)
	var n0: int = state.outpost.structures.size()
	await _press(&"interact")
	t.check(state.outpost.structures.size() == n0, "a conveyor is refused before Logistics I is researched")


func _research_via_ui() -> void:
	await _build(0)
	await _build(1)
	if scene.outpost_ctl.build_mode:
		await _press(&"build_mode")
	var pu := String(built["power_unit#1"])
	state.outpost.structures[pu].power_ms = 900000
	var rs := String(built["research_station#0"])
	I().refresh()
	t.check(I().kind_of(rs) == "research" and I().network_of(rs) >= 0, "Research Station joins the Power Unit's network")
	# Load the research materials with E from the bag.
	state.bag.slots = 16
	state.bag.add("refined_alloy", 4)
	state.bag.add("alien_wood", 4)
	state.bag.add("battery", 2)
	var rpos: Vector3 = state.outpost.structures[rs].position
	await _place(rpos + Vector3(-1.7, 0, 0), rpos)
	await t.physics_frames(3)
	t.check(scene.interact_target != null and scene.interact_target.target_id == rs, "Research Station is the E target",
		str(scene.interact_target.target_id) if scene.interact_target else "none")
	await _press(&"interact")
	t.check((I().ent[rs].inv as Inventory).count("refined_alloy") == 4 and state.bag.count("refined_alloy") == 0, "E loads research materials into the station")
	var ui: Phase4JUI = scene.phase4j_ui
	await _press(&"toggle_industry")
	t.check(ui.is_open() and ui.active_tab == "industry" and player.ui_modal_open, "[8] opens the Industry window (gameplay input blocked)")
	ui.industry_action("tab", "research")
	await t.process_frame
	for nid in ["logistics_1", "power_1", "logistics_2"]:
		if nid == "logistics_2":
			(I().ent[rs].inv as Inventory).add("steel_plate", 2)
			(I().ent[rs].inv as Inventory).add("mechanical_gear", 2)
			ui.refresh()
			await t.process_frame
		var pts: Dictionary = ui.debug().comp_buttons
		var key := "Act_ind_rstart_%s" % nid.replace("_", "-")
		t.check(pts.has(key) and not bool(pts[key][2]), "Research tab: Start %s is enabled" % nid, str(pts.keys()))
		var err := ui.industry_action("rstart", nid)
		t.check(err == "" and I().research_active == nid, "Start %s through the window" % nid, err)
		Engine.time_scale = 8.0
		var frames := 0
		while I().research_active != "" and frames < 2400:
			await t.physics_frame
			frames += 1
		Engine.time_scale = 1.0
		await t.physics_frames(40)   # the open window redraws on its own (twice a second)
		t.check(I().research_done.has(nid), "%s finishes on game time (%d frames at 8x)" % [nid, frames])
	t.check(I().is_unlocked("conveyor_basic") and I().is_unlocked("industrial_storage") and I().is_unlocked("biofuel_generator"), "research unlocks belts, storage and power")
	await _press(&"toggle_industry")
	t.check(not ui.is_open() and not player.ui_modal_open, "[8] closes the window again")


func _build_line() -> void:
	await _place(origin + Vector3(3, 0, 2.5), origin + Vector3(3, 0.9, 0))
	for i in range(2, LAYOUT.size()):
		await _build(i)
	if scene.outpost_ctl.build_mode:
		await _press(&"build_mode")
	I().refresh()
	var crusher := String(built["ore_crusher#7"])
	t.check(int(scene.industry_ctl.debug().nodes_shown) >= LAYOUT.size() - 1, "industry visuals spawned", str(scene.industry_ctl.debug()))
	t.check(I().network_of(crusher) >= 0 and I().network_of(crusher) == I().network_of(String(built["biofuel_generator#11"])), "crusher and generator share a network")
	t.check(String(I().ent[crusher].recipe) == "crush_cyan", "crusher starts on its first unlocked recipe", String(I().ent[crusher].recipe))


func _run_line() -> void:
	var src := String(built["industrial_storage#2"])
	var dst := String(built["industrial_storage#9"])
	var gen := String(built["biofuel_generator#11"])
	var crusher := String(built["ore_crusher#7"])
	state.bag.add("ore_cyan", 12)
	var spos: Vector3 = state.outpost.structures[src].position
	await _place(spos + Vector3(-1.6, 0, 0), spos)
	await t.physics_frames(3)
	t.check(scene.interact_target != null and scene.interact_target.target_id == src, "input storage is the E target",
		str(scene.interact_target.target_id) if scene.interact_target else "none")
	await _press(&"interact")
	t.check((I().ent[src].inv as Inventory).count("ore_cyan") == 12, "E stores 12 Cyan Ore")
	state.bag.add("bio_fuel_cell", 3)
	var gpos: Vector3 = state.outpost.structures[gen].position
	await _place(gpos + Vector3(0, 0, 1.6), gpos)
	await t.physics_frames(3)
	t.check(scene.interact_target != null and scene.interact_target.target_id == gen, "generator is the E target",
		str(scene.interact_target.target_id) if scene.interact_target else "none")
	await _press(&"interact")
	# The running crusher may already be burning one cell (taken into burn_j) by the time we look.
	var in_gen := (I().ent[gen].fuel as Inventory).count("bio_fuel_cell") + (1 if int(I().ent[gen].burn_j) > 0 else 0)
	t.check(state.bag.count("bio_fuel_cell") == 0 and in_gen == 3, "E fuels the Bio-Fuel Generator", "in generator %d" % in_gen)
	var before := I().total_items()
	var gen0 := int(I().stats.gen_j)
	var used0 := int(I().stats.used_j)
	Engine.time_scale = 6.0
	var frames := 0
	while (I().ent[dst].inv as Inventory).count("crystal_fragment") < 6 and frames < 1800:
		await t.physics_frame
		frames += 1
	Engine.time_scale = 1.0
	var got := (I().ent[dst].inv as Inventory).count("crystal_fragment")
	t.check(got >= 6, "12 ore become 6 Crystal Fragments in the output storage (%d frames at 6x)" % frames, "got %d, crusher %s" % [got, I().machine_status(crusher)])
	t.check(int(I().stats.crafted) >= 6 and int(I().stats.moved) > 0, "crafted and moved counters advance")
	var dgen := int(I().stats.gen_j) - gen0
	var dused := int(I().stats.used_j) - used0
	t.check(dgen > 0 and dused <= dgen + int(I().stats.discharged_j), "no phantom energy: used %d J <= generated %d J (+battery)" % [dused, dgen])
	var after := I().total_items()
	t.check(int(after.get("ore_cyan", 0)) + 2 * int(after.get("crystal_fragment", 0)) == 12, "ore is conserved (2 ore per fragment)", str(after))
	t.check(int(before.get("bio_fuel_cell", 0)) >= int(after.get("bio_fuel_cell", 0)), "fuel only goes down")
	var st: Dictionary = scene.industry_ctl.debug().status
	t.check(not st.is_empty(), "status lamps counted for the line", str(st))


func _panel_tabs() -> void:
	var ui: Phase4JUI = scene.phase4j_ui
	var crusher := String(built["ore_crusher#7"])
	for res in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		t.root.size = res
		ui.open_industry("overview")
		for tb in IndustryPanel.TABS:
			ui.industry_action("tab", String(tb[0]))
			await t.process_frame
			await t.process_frame
			var pts: Dictionary = ui.debug().comp_buttons
			var vis: Vector2 = ui.get_viewport().get_visible_rect().size
			var outside := PackedStringArray()
			for k in pts:
				var p: Array = pts[k]
				if float(p[0]) < 0.0 or float(p[0]) > vis.x or float(p[1]) < 0.0:
					outside.append("%s@%d,%d" % [k, int(p[0]), int(p[1])])
			t.check(outside.is_empty() and pts.has("Act_ind_tab_%s" % String(tb[0])), "%dx%d Industry %s tab renders inside the screen" % [res.x, res.y, String(tb[0])], ", ".join(outside))
		ui.close()
	t.root.size = Vector2i(1280, 720)
	await t.process_frame
	# Buttons drive the rules.
	ui.open_industry("production")
	await t.process_frame
	t.check(ui.debug().comp_buttons.has("Act_ind_toggle_%s" % crusher.replace("_", "-")), "Production tab lists the crusher's on/off button")
	ui.industry_action("toggle", crusher)
	t.check(not bool(I().ent[crusher].enabled) and I().machine_status(crusher) == "Disabled", "Turn off disables the crusher", I().machine_status(crusher))
	ui.industry_action("toggle", crusher)
	t.check(bool(I().ent[crusher].enabled), "Turn on enables it again")
	var gen := String(built["biofuel_generator#11"])
	ui.industry_action("tab", "power")
	ui.industry_action("gen", gen)
	t.check(not bool(I().ent[gen].on), "Power tab switches the generator off")
	ui.industry_action("gen", gen)
	var dst := String(built["industrial_storage#9"])
	ui.industry_action("tab", "storage")
	var p0 := int(I().ent[dst].priority)
	ui.industry_action("prio", dst, 1)
	t.check(int(I().ent[dst].priority) == mini(9, p0 + 1), "Storage tab raises priority")
	ui.industry_action("sfilter", dst)
	t.check((I().ent[dst].filter as Array) == ["crystal_fragment"], "Storage tab filters to the first stored item", str(I().ent[dst].filter))
	ui.industry_action("sfilter", dst)
	t.check((I().ent[dst].filter as Array).is_empty(), "and clears the filter")
	var bad := ui.industry_action("rstart", "ancient_tech")
	t.check(bad != "" and I().research_active == "", "locked research is refused with a reason", bad)
	# No click-through: while the window is open the player does not move.
	var p_before := player.global_position
	player.sim_move = Vector2(1, 0)
	await t.physics_frames(20)
	player.sim_move = Vector2.ZERO
	t.check(player.global_position.distance_to(p_before) < 0.05, "movement is blocked while the window is open")
	ui.close()


func _save_reload() -> void:
	var n_ent := I().ent.size()
	var tot := I().total_items()
	var done := I().research_done.keys()
	done.sort()
	await _press(&"save_game")
	await t.physics_frames(4)
	var raw = JSON.parse_string(FileAccess.get_file_as_string(IND_SAVE))
	t.check(raw is Dictionary and raw.has("industry_4m"), "save file carries industry_4m")
	var probe := GameState1B.new(scene._db)
	var perr = probe.load_dict(raw)
	t.check(perr.is_empty(), "saved file validates", str(perr))
	I().research_done.clear()
	scene.load_game()
	await t.physics_frames(6)
	state = scene.state
	I().refresh()
	var done2 := I().research_done.keys()
	done2.sort()
	t.check(done2 == done, "research restored after reload", str(done2))
	t.check(I().ent.size() == n_ent, "every industrial building restored (%d)" % n_ent)
	var tot2 := I().total_items()
	var diff := PackedStringArray()
	for k in tot:
		if int(tot2.get(k, 0)) != int(tot[k]) and k != "bio_fuel_cell":
			diff.append("%s %d->%d" % [k, int(tot[k]), int(tot2.get(k, 0))])
	t.check(diff.is_empty(), "factory contents survive the reload", ", ".join(diff))
	t.check(int(scene.industry_ctl.debug().nodes_shown) >= n_ent - 1, "visuals rebuilt after reload")
