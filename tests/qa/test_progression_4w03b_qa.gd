extends SceneTree
## Phase 4W-03B in the main scene: station selection for [C], recipe information on the real panels.
## FIXTURES: the explorer is placed by coordinates and materials are granted directly. This is not a
## production-input playthrough. Writes only under user://test_saves/.
##   godot --headless --path . --fixed-fps 60 -s res://tests/qa/test_progression_4w03b_qa.gd

const SAVE_PATH := "user://test_saves/progression_4w03b_qa.json"
const CRAFT_KINDS := ["incubator", "route_camp", "pet_pad", "locker", "station"]
const STATION_NAME := {"locker": "(Cargo Locker)", "station": "(Battery Station)"}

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


func _initialize() -> void:
	_run()


func _step(n := 4) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _run() -> void:
	print("=== STARLiT Phase 4W-03B progression scene QA ===")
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
	if scene.menu_ui.is_open:
		scene.menu_ui.close()
	await _step(8)

	await _stations()
	await _recipe_panels()
	await _utilities()
	await _warnings()
	await _layout()

	scene.saver.delete_save()
	print("PROGRESSION 4W-03B QA RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


## Every spot around the ship stations where at least two craft points are reachable: [C] must run the
## one the HUD prompt names.
func _stations() -> void:
	var uses: Array[Interactable] = []
	for n in get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it != null and it.kind in ["pet_pad", "locker", "station", "incubator"] and it.can_process():
			uses.append(it)
	check(uses.size() >= 3, "ship craft points present (%d)" % uses.size())
	scene.state.bag.stacks.clear()
	scene.state.locker.stacks.clear()
	var overlaps := 0
	var targeted := 0
	var wrong: Array[String] = []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for u in uses:
		lo = lo.min(Vector2(u.global_position.x, u.global_position.z))
		hi = hi.max(Vector2(u.global_position.x, u.global_position.z))
	var y: float = scene.player.global_position.y
	var x := lo.x - 1.0
	while x <= hi.x + 1.0:
		var z := lo.y - 1.0
		while z <= hi.y + 1.0:
			for aim in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				scene.player.global_position = Vector3(x, y, z)
				scene.player.aim_dir = aim
				var reach := 0
				for u in uses:
					if u.can_use_from(scene.player.global_position, aim):
						reach += 1
				if reach < 2:
					continue
				scene._update_interaction()
				if scene.interact_target == null or not scene.interact_target.kind in CRAFT_KINDS:
					continue
				overlaps += 1
				var kind := scene.interact_target.kind
				scene.hud.show_toast("-", 1.0)
				scene.craft_at_station()
				var said := scene.hud.toast_text()
				var ok := true
				match kind:
					"locker":
						ok = said.begins_with("Need ") and said.contains(STATION_NAME.locker) or said.begins_with("Crafted")
					"station":
						ok = said.contains(STATION_NAME.station)
					"pet_pad":
						ok = not said.contains(STATION_NAME.locker) and not said.contains(STATION_NAME.station) and not said.contains("Egg")
					"incubator":
						ok = said.contains("shard") or said.contains("Ember") or said.contains("cell")
				targeted += 1
				if not ok:
					wrong.append("%s at (%.1f, %.1f): %s" % [kind, x, z, said])
			z += 0.2
		x += 0.2
	check(overlaps > 0, "found overlapping station spots (%d)" % overlaps)
	check(wrong.is_empty(), "[C] runs the station named by the prompt at %d spots; %s" % [targeted, str(wrong.slice(0, 3))])
	var station := scene.get_node("Level/Ship/BatteryStation/Use") as Interactable
	scene.player.global_position = Vector3(station.global_position.x, y, station.global_position.z)
	scene.state.locker.add("ore_cyan", 2)
	scene._update_interaction()
	scene.craft_at_station()
	check(scene.state.bag.count("battery") == 1 and scene.state.locker.count("ore_cyan") == 0,
		"[C] at the Battery Station crafts one cell and takes 2 cyan once")
	scene.craft_at_station()
	check(scene.state.bag.count("battery") == 1, "a repeated [C] without ore crafts nothing")
	scene.player.global_position = Vector3(0.0, y, 40.0)
	scene._update_interaction()
	scene.craft_at_station()
	check(scene.hud.toast_text().contains("Workbench [O]"), "[C] away from stations says where to craft")
	check(not scene.player.movement_locked, "[C] leaves movement free")


func _labels(node: Node, out: PackedStringArray) -> PackedStringArray:
	if node is Label and (node as Label).visible:
		out.append((node as Label).text)
	for c in node.get_children():
		_labels(c, out)
	return out


func _recipe_panels() -> void:
	scene.state.bag.stacks.clear()
	scene.state.locker.stacks.clear()
	scene.state.locker.add("ore_cyan", 2)
	var ui := scene.phase4j_ui
	ui.craft_cat = "equipment"
	ui.open_panel("crafting")
	await _step(2)
	var text := "\n".join(_labels(ui, PackedStringArray()))
	check(text.contains("Station: Workbench [O]") and text.contains("Missing 1 "), "[O] shows station and what is missing")
	check(text.contains("Optional upgrade"), "[O] marks the bag expansion optional")
	ui.select_craft_category("survival")
	await _step(2)
	text = "\n".join(_labels(ui, PackedStringArray()))
	check(text.contains("Restorative Broth") and text.contains("+3 HP"), "[O] Survival lists the healing broth")
	scene.state.locker.add("lumina_sap", 1)
	scene.state.locker.add("bio_filament", 1)
	ui.refresh()
	await _step(2)
	var craft := ui.find_child("SupplyCraft_restorative_broth", true, false) as Button
	check(craft != null and not craft.disabled, "broth can be crafted from [O]")
	if craft:
		craft.pressed.emit()
		await _step(2)
	check(scene.state.bag.count("restorative_broth") + scene.state.locker.count("restorative_broth") == 1
		and scene.state.locker.count("lumina_sap") == 0, "one broth made, materials taken once")
	var quick := ui.find_child("SupplyQuickbar_restorative_broth", true, false) as Button
	if quick:
		quick.pressed.emit()
	check(scene.state.s4s.quickbar.has("restorative_broth"), "broth goes to a Quickbar slot")
	ui.close()
	await _step(2)
	check(not scene.player.movement_locked, "closing the Workbench restores movement")
	for tab in ["weapons", "base", "crafting"]:
		scene.menu_ui._s4s_tab = tab
		scene.menu_ui.open("sandbox_4s")
		await _step(2)
		text = "\n".join(_labels(scene.menu_ui, PackedStringArray()))
		check(text.contains("Cost: ") and text.contains("Missing "), "Sandbox Armory %s tab shows costs and shortfalls" % tab)
	scene.menu_ui.open("guardians")
	await _step(2)
	text = "\n".join(_labels(scene.menu_ui, PackedStringArray()))
	check(text.contains("Cost: ") and text.contains("Guardian Arsenal"), "Guardian Arsenal shows costs")
	scene.menu_ui.close()
	await _step(2)


## The four stations in the real scene: checked placement, collision, [E] / [C] / [U], save and load.
func _utilities() -> void:
	var s: SandboxState4S = scene.state.s4s
	var ctl := scene.utility_ctl
	var p := scene.player
	scene.state.bag.stacks.clear()
	scene.state.locker.stacks.clear()
	for id in ["alien_wood", "steel_plate", "ore_cyan", "refined_alloy", "battery", "crystal_fragment"]:
		scene.state.locker.add(id, 20)
	var before := scene.state.locker.to_array()

	# Facing a ship station: refused, nothing taken.
	var locker_use := scene.get_node("Level/Ship/CargoLocker/Use") as Interactable
	p.global_position = Vector3(locker_use.global_position.x, p.global_position.y, locker_use.global_position.z + 1.5)
	p.aim_dir = Vector3.FORWARD
	await _step(2)
	p.aim_dir = Vector3.FORWARD
	var bad := ctl.place("expedition_supply_station")
	check(not bool(bad.ok) and scene.state.locker.to_array() == before and s.placed_utilities.is_empty(),
		"invalid spot consumes nothing (%s)" % String(bad.get("reason", "")))

	# An open spot on the landing: search a small area for one the check accepts.
	var spot := Vector3.INF
	for x in range(-8, 9, 2):
		for z in [2, 0, -2, 4, 6, -4]:
			p.global_position = Vector3(x, 0.1, z)
			p.velocity = Vector3.ZERO
			await _step(3)
			p.aim_dir = Vector3.RIGHT
			if bool(ctl.place_spot().ok):
				spot = p.global_position
				break
		if spot != Vector3.INF:
			break
	check(spot != Vector3.INF, "found open ground to build on")
	var wood := scene.state.locker.count("alien_wood")
	p.aim_dir = Vector3.RIGHT
	var r := ctl.place("expedition_supply_station")
	check(bool(r.ok) and scene.state.locker.count("alien_wood") == wood - 3, "station built, cost taken once")
	if not bool(r.ok):
		return
	var uid := String(r.uid)
	await _step(3)
	var node: Node3D = ctl.visuals.get(uid)
	check(node != null and node.get_node_or_null("Solid") != null and node.get_node_or_null("Use") != null,
		"it appears in the world with collision and an [E] point")
	p.aim_dir = Vector3.RIGHT
	var again := ctl.place("expedition_supply_station")
	check(not bool(again.ok) and s.placed_utilities.size() == 1, "a repeated Build Here does not stack a second one")

	scene.state.bag.add("ore_cyan", 2)
	scene._update_interaction()
	check(scene.interact_target != null and scene.interact_target.kind == UtilityController4S.KIND
		and scene._prompt_text().contains("Store materials"), "[E] targets it and the prompt explains it")
	scene.interact()
	check(scene.state.bag.count("ore_cyan") == 0, "[E] stores the bag materials")
	scene.craft_at_station()
	check(scene.state.bag.count("ore_cyan") == 2, "[C] takes them back")
	scene.interact()

	check(scene.save_game() if scene.has_method("save_game") else true, "save")
	var wood_saved := scene.state.locker.count("alien_wood")
	scene.load_game()
	await _step(8)
	node = scene.utility_ctl.visuals.get(uid)
	s = scene.state.s4s   # load_game builds a fresh state
	check(s.placed_utilities.size() == 1 and node != null and scene.utility_ctl.root.get_child_count() == 1
		and scene.state.locker.count("alien_wood") == wood_saved, "load restores one station, no duplicate, no extra cost")

	var use := node.get_node("Use") as Interactable
	check(scene.utility_ctl.dismantle_target(use), "[U] dismantles it")
	await _step(3)
	check(s.placed_utilities.is_empty() and scene.utility_ctl.root.get_child_count() == 0
		and scene.state.locker.count("alien_wood") + scene.state.bag.count("alien_wood") == wood_saved + 3
		and scene.state.bag.count("ore_cyan") + scene.state.locker.count("ore_cyan") == 22,
		"full refund including stored materials, nothing duplicated")

	# The other three open their existing function.
	for id in ["equipment_rack", "repair_terminal", "guardian_trophy_display"]:
		p.global_position = spot
		p.velocity = Vector3.ZERO
		await _step(3)
		p.aim_dir = Vector3.RIGHT
		var built := scene.utility_ctl.place(id)
		check(bool(built.ok), "%s builds (%s)" % [id, String(built.get("reason", ""))])
		if not bool(built.ok):
			continue
		await _step(2)
		var it := (scene.utility_ctl.visuals[String(built.uid)] as Node).get_node("Use") as Interactable
		scene.state.s4s.weapon_energy = 10.0
		check(scene.utility_ctl.interact(it), "%s answers [E]" % id)
		if id == "equipment_rack":
			check(scene.menu_ui.is_open and scene.menu_ui.screen == "sandbox_4s" and scene.menu_ui._s4s_tab == "loadouts",
				"the rack opens Loadout Presets")
			scene.menu_ui.close()
			await _step(2)
			check(not scene.player.movement_locked, "closing it restores movement")
		if id == "repair_terminal":
			check(scene.state.s4s.weapon_energy >= 100.0, "the terminal recharges weapon energy")
		scene.utility_ctl.dismantle_target(it)
		await _step(2)
	check(s.placed_utilities.is_empty(), "all dismantled")


## Low / empty lamp warnings in the running scene, and a thorn hit that does not bury the empty message.
func _warnings() -> void:
	var st := scene.state
	var p := scene.player
	st.bag.stacks.clear()
	p.global_position = Vector3(4.0, 0.1, 4.8)
	p.velocity = Vector3.ZERO
	st.flashlight_on = true
	st.flashlight_charge = 4.05
	scene.hud.show_toast("-", 0.1)
	await _step(20)
	check(scene.hud.toast_text().begins_with("Flashlight low"), "low-lamp warning at 4 s with no spare cell: " + scene.hud.toast_text())
	scene.hud.show_toast("Game saved", 1.5)
	check(scene.hud.toast_text().begins_with("Flashlight low"), "an ordinary toast waits behind the warning")
	check(scene.hud._light_label.text.ends_with("LOW"), "HUD marks the lamp LOW")
	st.flashlight_charge = 0.03
	await _step(8)
	check(scene.hud.toast_text().begins_with("Flashlight empty"), "empty-lamp message: " + scene.hud.toast_text())
	var thorn: ThornPatch = null
	for n in get_nodes_in_group("thorns"):
		if (n as ThornPatch).can_process():
			thorn = n as ThornPatch
			break
	check(thorn != null, "a thorn patch exists")
	if thorn:
		p.global_position = Vector3(thorn.global_position.x, 0.1, thorn.global_position.z)
		p.velocity = Vector3.ZERO
		await _step(30)
		check(scene.hud.toast_text().contains("flashlight is empty"), "thorn hit keeps the empty-lamp fact: " + scene.hud.toast_text())
		check(scene.hud._light_label.text.ends_with("EMPTY"), "HUD marks the lamp EMPTY")
	p.reset_to(Vector3(4.0, 0.1, 4.8))
	await _step(4)


## Every button on the crafting and equipment screens stays inside the window horizontally (the lists
## scroll vertically), with a long name and description, at four sizes.
func _layout() -> void:
	var long_text := "A deliberately very long item name and description used to try to push the buttons off the panel. ".repeat(3)
	var supply: Dictionary = scene.state.s4s.supplies()[0]
	var old_desc := String(supply.desc)
	var old_name := String(supply.name)
	supply["desc"] = long_text
	supply["name"] = "Extraordinarily Long Restorative Broth Of The Verdant Moon Expedition"
	for sz in [Vector2i(800, 600), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		await _step(3)
		var out: Array[String] = []
		for tab in ["weapons", "loadouts", "base", "crafting"]:
			scene.menu_ui._s4s_tab = tab
			scene.menu_ui.open("sandbox_4s")
			await _step(3)
			_outside(scene.menu_ui, tab, out)
			_panel_inside(scene.menu_ui._card, tab, out)
		scene.menu_ui.open("guardians")
		await _step(3)
		_outside(scene.menu_ui, "guardians", out)
		scene.menu_ui.close()
		for cat in ["tools", "equipment", "survival"]:
			scene.phase4j_ui.craft_cat = cat
			scene.phase4j_ui.open_panel("crafting")
			await _step(3)
			_outside(scene.phase4j_ui, cat, out)
			_panel_inside(scene.phase4j_ui._frame, cat, out)
			scene.phase4j_ui.close()
		check(out.is_empty(), "no button leaves the window at %dx%d %s" % [sz.x, sz.y, str(out.slice(0, 4))])
	supply["desc"] = old_desc
	supply["name"] = old_name
	root.size = Vector2i(1280, 720)


func _outside(node: Node, where: String, out: Array[String]) -> void:
	if node is Button and (node as Button).is_visible_in_tree():
		var r := (node as Button).get_global_rect()
		var w := (node as Button).get_viewport_rect().size.x
		if r.position.x < -1.0 or r.end.x > w + 1.0:
			out.append("%s:%s %d..%d/%d" % [where, node.name, int(r.position.x), int(r.end.x), int(w)])
	for c in node.get_children():
		_outside(c, where, out)


## The panel itself fits the window in both directions (content scrolls inside it).
func _panel_inside(panel: Control, where: String, out: Array[String]) -> void:
	var view := panel.get_viewport_rect().grow(1.0)
	if not view.encloses(panel.get_global_rect()):
		out.append("%s: panel %s outside %s" % [where, panel.get_global_rect(), view])
