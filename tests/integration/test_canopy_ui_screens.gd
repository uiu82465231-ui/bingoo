extends "res://tests/integration/test_forest_landing.gd"
## Canopy B UI overhaul (Sprint 4 cozy palette): every non-HUD screen shares the oak / parchment / honey theme (CanopyUi), keeps its
## layout and keyboard flow, fits 800x600 .. 1920x1080, and the Build Mode strip stays readable at small windows (BuildPanelFit).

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
	t.check(CanopyUi.WOOD == Color("6e4b30") and CanopyUi.WOOD_DARK == Color("3e2716") and CanopyUi.WOOD_HI == Color("8f6543"), "cozy palette: oak frame #6E4B30 / border #3E2716 / highlight #8F6543")
	t.check(CanopyUi.PARCH == Color("f4e9d2") and CanopyUi.PARCH_2 == Color("ebdcc0") and CanopyUi.SLOT == Color("d8c39e") and CanopyUi.SLOT_EDGE == Color("7d5a3c") and CanopyUi.GLOW == Color("f5c249"), "cozy palette: parchment #F4E9D2 / #EBDCC0, slot #D8C39E / #7D5A3C, glow #F5C249")
	t.check(CanopyUi.HONEY == Color("e8a849") and CanopyUi.HONEY_HI == Color("f3bc63") and CanopyUi.HONEY_DARK == Color("8c5319") and CanopyUi.INK_TEXT == Color("3a2516") and CanopyUi.INK_MUTED == Color("6b4f37"), "cozy palette: honey button #E8A849 / #F3BC63 / #8C5319, ink text #3A2516 / #6B4F37")
	t.check(CanopyUi.HEART == Color("d94a4a") and CanopyUi.BERRY == Color("d97a36") and CanopyUi.WATER == Color("4ba3d9") and CanopyUi.SAGE == Color("5e9e72"), "cozy palette: status accents heart / berry / water / sage")
	_cozy_theme()
	if not CanopyUi.active():
		return
	var dark := StyleBoxFlat.new()
	dark.bg_color = Color(0.03, 0.05, 0.10, 0.96)
	dark.border_color = Color(0.40, 0.94, 0.86, 0.92)
	dark.set_border_width_all(1)
	CanopyUi.apply(dark)
	t.check(_is_wood(dark.bg_color) and is_equal_approx(dark.bg_color.a, 0.96), "a dark panel becomes warm oak and keeps its alpha")
	t.check(dark.border_color.is_equal_approx(Color(CanopyUi.WOOD_DARK, dark.border_color.a)), "a cyan / mint frame becomes the dark oak border")
	t.check(dark.border_width_left >= 2 and dark.shadow_offset.y > 0.0 and dark.shadow_size == 0, "pixel frame: 2+ px border and one hard bottom-shadow row")
	var cool := StyleBoxFlat.new()
	cool.bg_color = Color(0.08, 0.12, 0.20)
	cool.border_color = Color(0.26, 0.48, 0.65)
	CanopyUi.apply(cool)
	t.check(cool.border_color.is_equal_approx(Color(CanopyUi.WOOD_DARK, cool.border_color.a)), "a dim blue border becomes the dark oak border")
	var warm := StyleBoxFlat.new()
	warm.bg_color = Color(0.04, 0.08, 0.14)
	warm.border_color = Color(1.0, 0.78, 0.36)
	CanopyUi.apply(warm)
	t.check(warm.border_color.r > 0.95 and warm.border_color.g > 0.75 and warm.border_color.b < 0.55, "a warm border becomes the honey glow")
	var active := StyleBoxFlat.new()
	active.bg_color = Color(0.14, 0.36, 0.40)
	active.border_color = Color(0.30, 0.80, 0.80)
	CanopyUi.apply(active)
	t.check(active.border_color.is_equal_approx(Color(CanopyUi.GLOW, active.border_color.a)), "a selected (teal) button gets the honey glow rim")
	var danger := StyleBoxFlat.new()
	danger.bg_color = Color(0.62, 0.12, 0.10)
	danger.border_color = Color(1.0, 0.4, 0.3)
	CanopyUi.apply(danger)
	t.check(is_equal_approx(danger.bg_color.r, 0.62) and is_equal_approx(danger.bg_color.g, 0.12), "a red danger fill keeps its semantic colour")
	var b := Button.new()
	CanopyUi.focus(b)
	var rim := b.get_theme_stylebox("focus") as StyleBoxFlat
	t.check(rim != null and rim.border_color == CanopyUi.GLOW and rim.border_width_left == 2 and not rim.draw_center, "keyboard focus: a 2 px honey rim")
	b.free()


func _is_wood(c: Color) -> bool:
	return c.r > c.b and c.v > 0.2 and c.v < 0.6


## Sprint 4 Cozy Theme check: the building blocks every screen uses (frame, parchment card, recessed slot, honey button, legacy remap).
func _cozy_theme() -> void:
	var frame := CanopyUi.frame_box()
	t.check(frame.bg_color == CanopyUi.WOOD and frame.border_color == CanopyUi.WOOD_DARK and frame.border_width_left == 3 and frame.corner_radius_top_left <= 4, "cozy frame: oak fill, 3 px dark-brown border, tiny corner radius")
	var card := CanopyUi.card_box()
	t.check(card.bg_color == CanopyUi.PARCH and card.border_color == CanopyUi.SLOT_EDGE, "cozy card: parchment fill, brown border")
	var slot := CanopyUi.slot_box()
	var slot_sel := CanopyUi.slot_box(true)
	t.check(slot.bg_color == CanopyUi.SLOT and slot.border_color == CanopyUi.SLOT_EDGE and slot_sel.border_color == CanopyUi.GLOW and slot_sel.border_width_left > slot.border_width_left, "cozy slot: recessed sand, selected slot glows honey")
	var hb := CanopyUi.button_box("normal")
	t.check(hb.bg_color == CanopyUi.HONEY and hb.border_color == CanopyUi.HONEY_DARK and hb.border_width_bottom > hb.border_width_left, "cozy button: honey amber with a chunky bottom edge")
	t.check(CanopyUi.button_box("hover").bg_color == CanopyUi.HONEY_HI, "cozy button: lighter honey on hover")
	for box: StyleBoxFlat in [frame, card, slot, hb]:
		t.check(box.bg_color.s < 0.75 and not (box.bg_color.b > box.bg_color.r), "cozy box has a warm, non-neon fill (%s)" % box.bg_color)
	if not CanopyUi.active():
		return
	var neon := CanopyUi.cozy_text(Color(0.55, 0.96, 1.0))
	t.check(neon.is_equal_approx(CanopyUi.GLOW), "neon cyan heading text becomes honey")
	t.check(CanopyUi.cozy_text(Color(1.0, 0.55, 0.50)).is_equal_approx(Color(1.0, 0.55, 0.50)), "warm warning text keeps its colour")
	var lb := Button.new()
	t.check(CanopyUi.legacy_button(lb, Color(0.08, 0.12, 0.20), Color(0.8, 0.9, 1.0)), "legacy navy button is restyled")
	var ln := lb.get_theme_stylebox("normal") as StyleBoxFlat
	t.check(ln.bg_color == CanopyUi.HONEY and lb.get_theme_color("font_color") == CanopyUi.INK_TEXT, "legacy button -> honey with ink text")
	lb.free()
	var lon := Button.new()
	CanopyUi.legacy_button(lon, Color(0.12, 0.34, 0.36), Color(0.55, 1.0, 0.90))
	t.check((lon.get_theme_stylebox("normal") as StyleBoxFlat).border_color == CanopyUi.GLOW, "legacy selected (teal) button -> wood with the honey rim")
	lon.free()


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
	t.check(_is_wood(card.bg_color), "Esc menu card: oak frame (%s)" % card.bg_color)
	t.check(card.border_color.is_equal_approx(Color(CanopyUi.WOOD_DARK, card.border_color.a)), "Esc menu card: dark oak border")
	scene.menu_ui.close()
	scene.phase4j_ui.open_panel("inventory")
	await t.process_frame
	var frame := scene.phase4j_ui._frame.get_theme_stylebox("panel") as StyleBoxFlat
	t.check(_is_wood(frame.bg_color), "[I] window: oak panel")
	var themed := 0
	for c in scene.phase4j_ui.get_children():
		if c is Control and (c as Control).theme != null:
			themed += 1
	t.check(themed >= 1, "[I] window: the shared Button / Label theme is installed")
	scene.phase4j_ui.close()
	scene.dialogue_ui.open_npc("mira_sel")
	await t.process_frame
	var dframe := scene.dialogue_ui._frame.get_theme_stylebox("panel") as StyleBoxFlat
	t.check(_is_wood(dframe.bg_color), "dialogue: oak panel")
	scene.dialogue_ui.close()
	scene.phase2b.open_map()
	await t.process_frame
	await t.process_frame
	scene.menu_ui.tick(0.0)
	var smap := scene.phase2b.map_panel.get_theme_stylebox("panel") as StyleBoxFlat
	t.check(_is_wood(smap.bg_color) and smap.border_color.is_equal_approx(Color(CanopyUi.WOOD_DARK, smap.border_color.a)), "Star Map: unified oak look (world script untouched)")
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
