extends "res://tests/integration/test_forest_landing.gd"
## Canopy B UI overhaul: every non-HUD screen shares the twilight navy / ink / amber / mint theme (CanopyUi), keeps its layout and keyboard
## flow, fits 800x600 .. 1920x1080, and the Build Mode strip stays readable at small windows (BuildPanelFit).

const RES := [Vector2i(800, 600), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	_palette()
	_build_text()
	await _boot()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	scene.state.exp4q.skip_opening()
	await _themed_screens()
	await _screens_fit()
	await _keyboard_and_esc()
	await _build_mode_small()
	scene.get_viewport().size = Vector2i(1280, 720)
	scene.queue_free()
	await t.process_frame


func _palette() -> void:
	t.check(CanopyUi.NAVY_DEEP == Color("141b2d") and CanopyUi.NAVY == Color("1d2742") and CanopyUi.INK == Color("0c1021"), "palette: navy #141B2D / #1D2742 and ink #0C1021")
	t.check(CanopyUi.AMBER == Color("ff9b3d") and CanopyUi.AMBER_LIGHT == Color("ffd07b") and CanopyUi.MINT == Color("5cf2d6") and CanopyUi.IVORY == Color("f4eedc"), "palette: amber #FF9B3D / #FFD07B, mint #5CF2D6, ivory text")
	if not CanopyUi.active():
		return
	var dark := StyleBoxFlat.new()
	dark.bg_color = Color(0.03, 0.05, 0.10, 0.96)
	dark.border_color = Color(0.40, 0.94, 0.86, 0.92)
	CanopyUi.apply(dark)
	t.check(dark.bg_color.v < 0.25 and dark.bg_color.b > dark.bg_color.r and is_equal_approx(dark.bg_color.a, 0.96), "a dark panel becomes deep navy-indigo and keeps its alpha")
	t.check(is_equal_approx(dark.border_color.r, CanopyUi.MINT.r) and is_equal_approx(dark.border_color.g, CanopyUi.MINT.g), "a mint frame stays the mint discovery accent")
	var cool := StyleBoxFlat.new()
	cool.bg_color = Color(0.08, 0.12, 0.20)
	cool.border_color = Color(0.26, 0.48, 0.65)
	CanopyUi.apply(cool)
	t.check(cool.border_color.is_equal_approx(Color(CanopyUi.INK, cool.border_color.a)), "a dim blue border becomes the dark ink border")
	var warm := StyleBoxFlat.new()
	warm.bg_color = Color(0.04, 0.08, 0.14)
	warm.border_color = Color(1.0, 0.78, 0.36)
	CanopyUi.apply(warm)
	t.check(warm.border_color.r > 0.95 and warm.border_color.g > 0.75 and warm.border_color.b < 0.55, "a warm border becomes amber")
	var active := StyleBoxFlat.new()
	active.bg_color = Color(0.14, 0.36, 0.40)
	active.border_color = Color(0.30, 0.80, 0.80)
	CanopyUi.apply(active)
	t.check(active.border_color.is_equal_approx(Color(CanopyUi.AMBER_LIGHT, active.border_color.a)), "a selected (teal) button gets the amber highlight rim")
	var danger := StyleBoxFlat.new()
	danger.bg_color = Color(0.62, 0.12, 0.10)
	danger.border_color = Color(1.0, 0.4, 0.3)
	CanopyUi.apply(danger)
	t.check(is_equal_approx(danger.bg_color.r, 0.62) and is_equal_approx(danger.bg_color.g, 0.12), "a red danger fill keeps its semantic colour")
	var b := Button.new()
	CanopyUi.focus(b)
	var rim := b.get_theme_stylebox("focus") as StyleBoxFlat
	t.check(rim != null and rim.border_color == CanopyUi.MINT and rim.border_width_left == 2 and not rim.draw_center, "keyboard focus: a 2 px mint rim")
	b.free()


func _build_text() -> void:
	var raw := "Category [9]: [All] Basic Storage Power   Search: \"ab\""
	var sep := BuildPanelFit.separate(raw)
	t.check(sep == "Category [9]: [All]  ·  Basic  ·  Storage  ·  Power   Search: \"ab\"", "build categories are separated and the search suffix is kept: %s" % sep)
	t.check(BuildPanelFit.separate(sep) == sep, "separating twice changes nothing")
	t.check(BuildPanelFit.separate("Something else") == "Something else", "other text is left alone")


func _vr() -> Rect2:
	return scene.get_viewport().get_visible_rect()


func _themed_screens() -> void:
	if not CanopyUi.active():
		return
	scene.menu_ui.open("main")
	await t.process_frame
	var card := scene.menu_ui._card.get_theme_stylebox("panel") as StyleBoxFlat
	t.check(card.bg_color.v < 0.25 and card.bg_color.b > card.bg_color.r, "Esc menu card: navy-indigo panel (%s)" % card.bg_color)
	t.check(card.border_color.is_equal_approx(Color(CanopyUi.MINT, card.border_color.a)), "Esc menu card: mint frame")
	scene.menu_ui.close()
	scene.phase4j_ui.open_panel("inventory")
	await t.process_frame
	var frame := scene.phase4j_ui._frame.get_theme_stylebox("panel") as StyleBoxFlat
	t.check(frame.bg_color.v < 0.25 and frame.bg_color.b > frame.bg_color.r, "[I] window: navy-indigo panel")
	var themed := 0
	for c in scene.phase4j_ui.get_children():
		if c is Control and (c as Control).theme != null:
			themed += 1
	t.check(themed >= 1, "[I] window: the shared Button / Label theme is installed")
	scene.phase4j_ui.close()
	scene.dialogue_ui.open_npc("mira_sel")
	await t.process_frame
	var dframe := scene.dialogue_ui._frame.get_theme_stylebox("panel") as StyleBoxFlat
	t.check(dframe.bg_color.v < 0.25 and dframe.bg_color.b > dframe.bg_color.r, "dialogue: navy-indigo panel")
	scene.dialogue_ui.close()
	scene.phase2b.open_map()
	await t.process_frame
	await t.process_frame
	scene.menu_ui.tick(0.0)
	var smap := scene.phase2b.map_panel.get_theme_stylebox("panel") as StyleBoxFlat
	t.check(smap.bg_color.v < 0.25 and smap.border_color.is_equal_approx(Color(CanopyUi.MINT, smap.border_color.a)), "Star Map: unified navy / mint look (world script untouched)")
	scene.phase2b.close_map()
	await t.process_frame


func _screens_fit() -> void:
	for res in RES:
		scene.get_viewport().size = res
		await t.process_frame
		for scr in ["main", "new_game", "save", "story", "settings", "controls", "credits", "diagnostics", "sandbox_4s", "guardians"]:
			scene.menu_ui.open(scr)
			await t.process_frame
			var r := scene.menu_ui._card.get_global_rect()
			t.check(_vr().grow(1.0).encloses(r), "menu '%s' fits %dx%d (%s in %s)" % [scr, res.x, res.y, str(r), str(_vr())])
			var clipped := 0
			for b in scene.menu_ui._card.find_children("*", "Button", true, false):
				var bb := b as Button
				if bb.is_visible_in_tree() and bb.size.x < bb.get_minimum_size().x - 1.0:
					clipped += 1
			t.check(clipped == 0, "menu '%s' %dx%d: no button narrower than its text (%d)" % [scr, res.x, res.y, clipped])
			scene.menu_ui.close()
		for tb in ["inventory", "crafting", "codex", "ug_map", "companions"]:
			scene.phase4j_ui.open_panel(tb)
			await t.process_frame
			await t.process_frame
			var fr := scene.phase4j_ui._frame.get_global_rect()
			t.check(_vr().grow(1.0).encloses(fr), "[%s] window fits %dx%d" % [tb, res.x, res.y])
			if tb == "ug_map":
				var cv := scene.phase4j_ui._frame.find_child("WorldMapCanvas", true, false) as Control
				t.check(cv != null and cv.clip_contents and fr.grow(1.0).encloses(cv.get_global_rect()), "World Map canvas clips its grid inside the window at %dx%d (no drawing over the layer tabs)" % [res.x, res.y])
			scene.phase4j_ui.close()
		scene.phase2b.open_map()
		await t.process_frame
		await t.process_frame
		t.check(_vr().grow(1.0).encloses(scene.phase2b.map_panel.get_global_rect()), "Star Map fits %dx%d" % [res.x, res.y])
		scene.phase2b.close_map()
		scene.civ_ui.open_tab("journal")
		await t.process_frame
		await t.process_frame
		t.check(_vr().grow(1.0).encloses(scene.civ_ui._frame.get_global_rect()), "Journal fits %dx%d" % [res.x, res.y])
		scene.civ_ui.close()
		scene.dialogue_ui.open_npc("mira_sel")
		await t.process_frame
		await t.process_frame
		t.check(_vr().grow(1.0).encloses(scene.dialogue_ui._frame.get_global_rect()), "dialogue fits %dx%d" % [res.x, res.y])
		scene.dialogue_ui.close()
		await t.process_frame


func _keyboard_and_esc() -> void:
	scene.get_viewport().size = Vector2i(1280, 720)
	await t.process_frame
	var no_focus: PackedStringArray = []
	for scr in ["main", "new_game", "save", "story", "settings", "controls", "credits", "diagnostics"]:
		scene.menu_ui.open(scr)
		await t.process_frame
		if UiFocus.count_focusable(scene.menu_ui.focus_root()) < 1:
			no_focus.append(scr)
		# layered Esc: one press back to the main menu (sub-screen) or closed (main)
		var closed := scene.menu_ui.escape_layer()
		if scr != "main":
			t.check(not closed and scene.menu_ui.screen == "main" and scene.menu_ui.is_open, "Esc on '%s' goes back to the main menu" % scr)
			t.check(scene.menu_ui.escape_layer() and not scene.menu_ui.is_open, "second Esc closes the menu")
		else:
			t.check(closed and not scene.menu_ui.is_open, "Esc on the main menu closes it")
	t.check(no_focus.is_empty(), "every menu screen has a keyboard-focusable control (%s)" % str(no_focus))
	t.check(not player.ui_modal_open and not player.movement_locked, "no modal trap after the menu closed")
	scene.phase4j_ui.open_panel("inventory")
	await t.process_frame
	t.check(UiFocus.count_focusable(scene.phase4j_ui._frame) > 3, "[I] window: tabs and buttons are keyboard-focusable")
	scene.phase4j_ui.close()


## Build Mode strip at small windows: wraps instead of clipping, stays inside the window and above the Quickbar, categories are separated.
func _build_mode_small() -> void:
	scene.player.reset_to(Vector3(0, .04, 7))
	await t.physics_frames(8)
	scene.outpost_ctl.toggle_build_mode()
	for res in RES:
		scene.get_viewport().size = res
		await t.physics_frames(3)
		await t.process_frame
		scene.menu_ui.tick(0.0)
		await t.process_frame
		var build: Control = scene.outpost_ctl._build_panel
		var bar: Control = scene.menu_ui._qb_panel
		var br := build.get_global_rect()
		t.check(build.visible and _vr().grow(1.0).encloses(br), "build strip inside the window at %dx%d (%s in %s)" % [res.x, res.y, str(br), str(_vr())])
		t.check(bar.visible and br.end.y < bar.get_global_rect().position.y, "build strip clear above the Quickbar at %dx%d" % [res.x, res.y])
		t.check(scene.outpost_ctl._build_cats.text.contains("·"), "category names are separated at %dx%d" % [res.x, res.y])
		var over := 0
		for n in ["_build_title", "_build_mats", "_build_status", "_build_cats", "_build_hint"]:
			var l: Label = scene.outpost_ctl.get(n)
			if l.text != "" and not br.grow(1.0).encloses(l.get_global_rect()):
				over += 1
		t.check(over == 0, "no build label spills out of the strip at %dx%d (%d)" % [res.x, res.y, over])
		scene.outpost_ctl.begin_search()
		await t.physics_frames(3)
		await t.process_frame
		scene.menu_ui.tick(0.0)
		await t.process_frame
		var sr := build.get_global_rect()
		t.check(scene.outpost_ctl.search_active and _vr().grow(1.0).encloses(sr) and sr.end.y < bar.get_global_rect().position.y, "build search row keeps the strip inside the window and above the Quickbar at %dx%d" % [res.x, res.y])
		t.check(sr.position.y > 60.0, "build strip does not climb into the HUD top row at %dx%d (top %.0f)" % [res.x, res.y, sr.position.y])
		scene.outpost_ctl.end_search(true)
	scene.outpost_ctl.exit_build_mode()
	await t.physics_frames(3)
