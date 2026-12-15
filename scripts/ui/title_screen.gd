class_name TitleScreen
extends CanvasLayer
## Full-screen Minecraft-style Title Screen on boot, styled in the Canopy B
## navy / ink / amber / mint theme (CanopyUi).
## Never blocks headless test suites by default (ForestLanding checks display driver / --no-title).

var host
var settings: SettingsState
var is_open := false
var screen := "main"            # main | new_world | settings
var ng_difficulty := "standard" # explorer | standard | hardcore
var ng_seed_text := ""          # blank = random seed
var ng_world_name := "Verdant Moon"
var quit_requested := false
var quit_handler: Callable

var _confirm_overwrite := false
var _status_msg := ""
var _status_bad := false

var _root: Control
var _backdrop: ColorRect
var _card: PanelContainer
var _content: VBoxContainer
var _seed_edit: LineEdit
var _world_edit: LineEdit


func setup(p_host) -> void:
	host = p_host
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	if host != null and host.menu_ui != null and host.menu_ui.settings != null:
		settings = host.menu_ui.settings
	else:
		settings = SettingsState.new()
		settings.load_saved()
		settings.apply_to_engine()
	_build_ui()
	CanopyUi.install(self)
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_fit_card):
		vp.size_changed.connect(_fit_card)
	_fit_card()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "TitleRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_backdrop = ColorRect.new()
	_backdrop.name = "TitleBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(CanopyUi.INK.r, CanopyUi.INK.g, CanopyUi.INK.b, 0.84)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	_root.add_child(_backdrop)

	_card = PanelContainer.new()
	_card.name = "TitleCard"
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = -310
	_card.offset_right = 310
	_card.offset_top = -245
	_card.offset_bottom = 245
	_card.add_theme_stylebox_override("panel", _panel_style(Color(CanopyUi.NAVY_DEEP, 0.96), Color(CanopyUi.MINT, 0.92), 2, 18))
	_card.visible = false
	_root.add_child(_card)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card.add_child(sc)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 9)
	sc.add_child(_content)


func _fit_card() -> void:
	if _card == null or not is_inside_tree():
		return
	var vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280.0, 720.0)
	var w := clampf(vp.x - 48.0, 320.0, 620.0)
	var h := clampf(vp.y - 40.0, 300.0, 490.0)
	_card.offset_left = -w * 0.5
	_card.offset_right = w * 0.5
	_card.offset_top = -h * 0.5
	_card.offset_bottom = h * 0.5


func focus_root() -> Control:
	return _card


func open(p_screen := "main") -> void:
	is_open = true
	screen = p_screen
	_confirm_overwrite = false
	_status_msg = ""
	_status_bad = false
	_fit_card()
	_backdrop.visible = true
	_card.visible = true
	_set_gameplay_chrome_visible(false)
	if host != null and host.has_method("acquire_pause"):
		host.acquire_pause(&"title_screen")
	elif host != null and host.player != null:
		host.player.movement_locked = true
	_render()


func close() -> void:
	is_open = false
	_backdrop.visible = false
	_card.visible = false
	_set_gameplay_chrome_visible(true)
	if host != null and host.has_method("release_pause"):
		host.release_pause(&"title_screen")
	elif host != null and host.player != null and not host.dying:
		host.player.movement_locked = false


func _set_gameplay_chrome_visible(vis: bool) -> void:
	if host == null:
		return
	if host.hud != null and host.hud.has_node("Root"):
		var hr := host.hud.get_node("Root") as Control
		if hr != null:
			hr.visible = vis
	if host.menu_ui != null:
		if host.menu_ui._menu_btn != null:
			host.menu_ui._menu_btn.visible = vis
		if not vis:
			if host.menu_ui._banner_panel != null:
				host.menu_ui._banner_panel.visible = false
			if host.menu_ui._tip_panel != null:
				host.menu_ui._tip_panel.visible = false
			if host.menu_ui._qb_panel != null:
				host.menu_ui._qb_panel.visible = false


## Returns true if Escape consumed a step (sub-screen -> main); main never closes unstarted.
func escape_layer() -> bool:
	if not is_open:
		return false
	if _confirm_overwrite:
		_confirm_overwrite = false
		_status_msg = ""
		_render()
		return true
	if screen != "main":
		screen = "main"
		_status_msg = ""
		_render()
		return true
	return false


func continue_save() -> bool:
	if host == null or host.saver == null or not host.saver.has_save():
		_status_msg = "No saved world found."
		_status_bad = true
		_render()
		return false
	var st: SaveService.Status = host.load_game(false)
	if st == SaveService.Status.OK:
		SfxSynth.play_tone(self, &"ui_open", -10.0)
		close()
		return true
	_status_msg = "Could not load save (%s): %s" % [SaveService.status_name(st), host.saver.last_error]
	_status_bad = true
	_render()
	return false


func start_new_world() -> Vector3:
	if host == null:
		return Vector3.ZERO
	var spawn_pos: Vector3 = host.start_new_world(ng_difficulty, ng_seed_text, ng_world_name, true)
	SfxSynth.play_tone(self, &"ui_open", -10.0)
	close()
	return spawn_pos


func quit_game() -> void:
	quit_requested = true
	if quit_handler.is_valid():
		quit_handler.call()
		return
	if is_inside_tree() and get_tree() != null:
		get_tree().quit(0)


func _clear() -> void:
	if _content == null:
		return
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()


func _render() -> void:
	_clear()
	if host != null and host.has_method("sync_ui_focus"):
		host.call_deferred("sync_ui_focus")

	var title_lbl := _mk_label("STARLiT", 32, CanopyUi.AMBER_LIGHT)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(title_lbl)

	var sub_lbl := _mk_label("VERDANT MOON · OBLIQUE 2.5D SURVIVAL SANDBOX", 12, CanopyUi.MINT)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(sub_lbl)

	if _status_msg != "":
		var st_lbl := _mk_label(_status_msg, 12, Color(1.0, 0.55, 0.50) if _status_bad else CanopyUi.MINT)
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content.add_child(st_lbl)

	_content.add_child(HSeparator.new())
	match screen:
		"main":
			_render_main()
		"new_world":
			_render_new_world()
		"settings":
			_render_settings()


func _render_main() -> void:
	var has_save: bool = host != null and host.saver != null and host.saver.has_save()

	var b_cont := _styled_btn(
		"Continue / Load Save" if has_save else "Continue (No Save Found)",
		CanopyUi.NAVY_HI if has_save else CanopyUi.NAVY_DEEP,
		CanopyUi.MINT if has_save else CanopyUi.IVORY_DIM,
		15,
		CanopyUi.MINT if has_save else CanopyUi.INK
	)
	b_cont.name = "Btn_title_continue"
	b_cont.disabled = not has_save
	b_cont.pressed.connect(func() -> void: continue_save())
	_content.add_child(b_cont)

	var b_new := _styled_btn("Play / New World", CanopyUi.NAVY, CanopyUi.AMBER_LIGHT, 15, CanopyUi.AMBER)
	b_new.name = "Btn_title_new_world"
	b_new.pressed.connect(func() -> void:
		screen = "new_world"
		_confirm_overwrite = false
		_status_msg = ""
		_render()
	)
	_content.add_child(b_new)

	var b_set := _styled_btn("Settings (Graphics · Audio · Controls)", CanopyUi.NAVY, CanopyUi.IVORY, 14, CanopyUi.INK)
	b_set.name = "Btn_title_settings"
	b_set.pressed.connect(func() -> void:
		screen = "settings"
		_status_msg = ""
		_render()
	)
	_content.add_child(b_set)

	if not OS.has_feature("web"):
		var b_quit := _styled_btn("Quit to Desktop", Color(0.28, 0.11, 0.16), Color(1.0, 0.74, 0.74), 13, CanopyUi.INK)
		b_quit.name = "Btn_title_quit"
		b_quit.pressed.connect(func() -> void: quit_game())
		_content.add_child(b_quit)

	var foot := _mk_label("Choose New World for Difficulty & Seed, or Continue your saved expedition.", 11, CanopyUi.IVORY_DIM)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(foot)


func _render_new_world() -> void:
	_content.add_child(_mk_label("NEW WORLD SETUP", 15, CanopyUi.AMBER_LIGHT))

	var wrow := HBoxContainer.new()
	wrow.add_theme_constant_override("separation", 8)
	_content.add_child(wrow)
	var wl := _mk_label("World Name:", 13, CanopyUi.IVORY)
	wl.custom_minimum_size = Vector2(130, 0)
	wrow.add_child(wl)
	_world_edit = LineEdit.new()
	_world_edit.name = "Title_world_name"
	_world_edit.text = ng_world_name
	_world_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_world_edit.text_changed.connect(func(t: String) -> void: ng_world_name = t)
	wrow.add_child(_world_edit)

	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 6)
	_content.add_child(drow)
	var dl := _mk_label("Difficulty:", 13, CanopyUi.IVORY)
	dl.custom_minimum_size = Vector2(130, 0)
	drow.add_child(dl)
	for diff: String in ["explorer", "standard", "hardcore"]:
		var active := ng_difficulty == diff
		var b := _styled_btn(
			diff.capitalize(),
			CanopyUi.NAVY_HI if active else CanopyUi.NAVY,
			CanopyUi.AMBER_LIGHT if active else CanopyUi.IVORY_DIM,
			12,
			CanopyUi.AMBER_LIGHT if active else CanopyUi.INK
		)
		b.name = "Title_diff_%s" % diff
		var dcap := diff
		b.pressed.connect(func() -> void:
			ng_difficulty = dcap
			_render()
		)
		drow.add_child(b)

	var ddesc := "Explorer: 0.5x survival drain, relaxed exploration." if ng_difficulty == "explorer" else (
		"Hardcore: 1.5x survival drain, downed pets are permanently lost." if ng_difficulty == "hardcore"
		else "Standard: balanced survival, crafting, and Guardian progression."
	)
	var desc_lbl := _mk_label(ddesc, 11, CanopyUi.IVORY_DIM)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(desc_lbl)

	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	_content.add_child(srow)
	var sl := _mk_label("World Seed:", 13, CanopyUi.IVORY)
	sl.custom_minimum_size = Vector2(130, 0)
	srow.add_child(sl)
	_seed_edit = LineEdit.new()
	_seed_edit.name = "Title_seed_input"
	_seed_edit.text = ng_seed_text
	_seed_edit.placeholder_text = "Blank = random seed"
	_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_edit.text_changed.connect(func(t: String) -> void: ng_seed_text = t)
	srow.add_child(_seed_edit)
	var b_rnd := _styled_btn("Random", CanopyUi.NAVY_HI, CanopyUi.MINT, 12, CanopyUi.MINT)
	b_rnd.name = "Title_seed_random"
	b_rnd.pressed.connect(func() -> void:
		ng_seed_text = str(SafeSpawn.parse_seed(""))
		_render()
	)
	srow.add_child(b_rnd)

	var spawn_note := _mk_label("Spawns Explorer at a seed-derived safe clearing coordinate (>= 2.0 m dry ground clearance).", 11, CanopyUi.MINT)
	spawn_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(spawn_note)

	var has_save: bool = host != null and host.saver != null and host.saver.has_save()
	if has_save and not _confirm_overwrite:
		var b_warn := _styled_btn("Start New World (Overwrite Existing Save)", Color(0.32, 0.20, 0.10), CanopyUi.AMBER_LIGHT, 14, CanopyUi.AMBER)
		b_warn.name = "Title_launch_warn"
		b_warn.pressed.connect(func() -> void:
			_confirm_overwrite = true
			_status_msg = "Existing save detected. Confirm overwrite to start a new expedition."
			_status_bad = true
			_render()
		)
		_content.add_child(b_warn)
	else:
		var lbl := "Confirm Overwrite & Launch World" if _confirm_overwrite else "Launch New World"
		var b_go := _styled_btn(lbl, CanopyUi.NAVY_HI, CanopyUi.MINT, 14, CanopyUi.MINT)
		b_go.name = "Title_launch"
		b_go.pressed.connect(func() -> void: start_new_world())
		_content.add_child(b_go)

	var b_back := _styled_btn("< Back to Title", CanopyUi.NAVY, CanopyUi.IVORY, 12, CanopyUi.INK)
	b_back.name = "Title_back"
	b_back.pressed.connect(func() -> void:
		screen = "main"
		_confirm_overwrite = false
		_status_msg = ""
		_render()
	)
	_content.add_child(b_back)


func _render_settings() -> void:
	_content.add_child(_mk_label("SETTINGS · GRAPHICS, 8-BUS AUDIO & CONTROLS", 14, CanopyUi.MINT))

	var bgfx := _styled_btn("Graphics Preset: %s (click to cycle)" % settings.graphics_preset.capitalize(), CanopyUi.NAVY_HI, CanopyUi.AMBER_LIGHT, 12, CanopyUi.AMBER)
	bgfx.name = "Title_set_gfx"
	bgfx.pressed.connect(func() -> void:
		var order := ["low", "medium", "high"]
		settings.set_graphics_preset(order[(order.find(settings.graphics_preset) + 1) % order.size()])
		settings.apply_graphics(host)
		settings.save()
		_status_msg = "Graphics preset: %s" % settings.graphics_preset.capitalize()
		_status_bad = false
		_render()
	)
	_content.add_child(bgfx)

	_add_toggle("VSync", settings.vsync, "Title_set_vsync", func(v: bool) -> void: settings.vsync = v)
	if not OS.has_feature("web"):
		_add_toggle("Fullscreen", settings.fullscreen, "Title_set_fullscreen", func(v: bool) -> void: settings.fullscreen = v)
	_add_toggle("Pixel Crisp Filter", settings.pixel_filter, "Title_set_pixel", func(v: bool) -> void: settings.pixel_filter = v)
	_add_toggle("Screen Shake", settings.screen_shake, "Title_set_shake", func(v: bool) -> void: settings.screen_shake = v)
	_add_toggle("Reduced Flash", settings.reduced_flash, "Title_set_flash", func(v: bool) -> void: settings.reduced_flash = v)

	var bdiff := _styled_btn("Default Difficulty: %s (click to cycle)" % ng_difficulty.capitalize(), CanopyUi.NAVY, CanopyUi.IVORY, 12, CanopyUi.INK)
	bdiff.name = "Title_set_default_diff"
	bdiff.pressed.connect(func() -> void:
		var diffs := ["explorer", "standard", "hardcore"]
		ng_difficulty = diffs[(diffs.find(ng_difficulty) + 1) % diffs.size()]
		_status_msg = "Default difficulty: %s" % ng_difficulty.capitalize()
		_status_bad = false
		_render()
	)
	_content.add_child(bdiff)

	_content.add_child(_mk_label("Audio Buses (8 Channels)", 12, CanopyUi.AMBER_LIGHT))
	for bus in AudioBuses4V.BUSES:
		var arow := HBoxContainer.new()
		arow.add_theme_constant_override("separation", 6)
		_content.add_child(arow)
		var lb := _mk_label("%s: %d%%" % [bus, settings.volume_for(bus)], 12, CanopyUi.IVORY)
		lb.custom_minimum_size = Vector2(150, 0)
		arow.add_child(lb)
		for step in [-10, 10]:
			var dir := "down" if step < 0 else "up"
			var bv := _styled_btn("%+d%%" % step, CanopyUi.NAVY, CanopyUi.IVORY, 11, CanopyUi.INK)
			bv.name = "Title_vol_%s_%s" % [bus.to_lower(), dir]
			bv.pressed.connect(func() -> void:
				settings.set_volume(bus, settings.volume_for(bus) + step)
				settings.apply_to_engine()
				settings.save()
				SfxSynth.play_tone(self, &"ui_click", -10.0)
				_render()
			)
			arow.add_child(bv)

	_content.add_child(_mk_label("Controls: WASD Move · RMB Lock · LMB Attack/Mine · E Interact · Space Dash · F Lamp · Esc Menu", 11, CanopyUi.IVORY_DIM))

	var bsave := _styled_btn("Save & Back", CanopyUi.NAVY_HI, CanopyUi.MINT, 13, CanopyUi.MINT)
	bsave.name = "Title_set_back"
	bsave.pressed.connect(func() -> void:
		settings.apply_to_engine()
		settings.apply_graphics(host)
		settings.save()
		screen = "main"
		_status_msg = ""
		_render()
	)
	_content.add_child(bsave)


func _add_toggle(label: String, val: bool, btn_name: String, setter: Callable) -> void:
	var b := _styled_btn("%s: %s" % [label, "ON" if val else "OFF"], CanopyUi.NAVY_HI if val else CanopyUi.NAVY,
		CanopyUi.MINT if val else CanopyUi.IVORY_DIM, 12, CanopyUi.AMBER if val else CanopyUi.INK)
	b.name = btn_name
	b.pressed.connect(func() -> void:
		setter.call(not val)
		settings.apply_to_engine()
		settings.save()
		_render()
	)
	_content.add_child(b)


func _panel_style(bg: Color, border: Color, bw := 2, pad := 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(pad)
	return sb


func _mk_label(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _styled_btn(txt: String, bg: Color, fg: Color, sz: int, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 32)
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", CanopyUi.AMBER_LIGHT)
	b.add_theme_color_override("font_pressed_color", CanopyUi.MINT)
	b.add_theme_color_override("font_disabled_color", CanopyUi.IVORY_DIM.darkened(0.2))
	var n := _panel_style(bg, border, 1, 7)
	var h := _panel_style(bg.lightened(0.16), CanopyUi.AMBER_LIGHT, 1, 7)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("disabled", _panel_style(CanopyUi.NAVY_DEEP, CanopyUi.INK, 1, 7))
	CanopyUi.focus(b)
	return b
