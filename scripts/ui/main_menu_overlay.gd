class_name MainMenuOverlay
extends CanvasLayer
## Phase 4Q Main Menu, New Game Setup, Save Export/Import, Settings, Controls,
## Credits, Opening Sequence Banner, Contextual Tip Toast & Planet Completion Summary.
##
## Never blocks game boot by default (preserving 100% compatibility with existing
## automated tests); opens via [Esc] when no other modal is open, the top-right
## "Menu" button, or ?menu=1 on Web.

var host
var settings: SettingsState
var is_open := false
var screen := "main"            # main | sandbox_4s | guardians | new_game | save | settings | story | controls | credits
var _s4s_tab := "weapons"       # weapons | loadouts | companions | base | crafting
var _confirm_overwrite := false
var _status_msg := ""
var _status_bad := false

var _backdrop: ColorRect
var _card: PanelContainer
var _content: VBoxContainer
var _banner_panel: PanelContainer
var _banner_title: Label
var _banner_body: Label
var _banner_skip: Button
var _tip_panel: PanelContainer
var _tip_label: Label
var _menu_btn: Button
var _qb_panel: PanelContainer
var _qb_row: HBoxContainer
var _qb_rev := -1

# New Game Setup fields
var _ng_player := "Explorer"
var _ng_world := "Verdant Moon"
var _ng_seed := "4201"
var _ng_diff := "standard"
var _save_json_box: TextEdit


func setup(p_host) -> void:
	host = p_host
	layer = 60
	settings = SettingsState.new()
	var loaded := settings.load_saved()
	if not loaded and OS.has_feature("web") and host.space_survival_at_start():
		settings.set_graphics_preset("low")
		settings.pixel_filter = false
	settings.apply_to_engine()
	settings.apply_graphics.call_deferred(host)
	_build_ui()
	CanopyUi.install(self)
	# Check ?menu=1 on Web for optional direct title-screen launch
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("window.location.search || ''", true)
		if q is String and String(q).contains("menu=1"):
			open("main")


func _build_ui() -> void:
	var root := Control.new()
	root.name = "MenuRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Compact top-right Menu button (always reachable with mouse)
	_menu_btn = _styled_btn("Menu [Esc]", Color(0.08, 0.14, 0.24, 0.90), Color(0.55, 0.96, 0.88), 12)
	_menu_btn.name = "Btn_menu_open"
	_menu_btn.focus_mode = Control.FOCUS_NONE   # 4W-05D: a mouse-only HUD button never owns the keyboard focus (Space = dash, Enter)
	_menu_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_menu_btn.offset_left = -114
	_menu_btn.offset_right = -12
	_menu_btn.offset_top = 10
	_menu_btn.offset_bottom = 36
	_menu_btn.pressed.connect(func() -> void: toggle())
	root.add_child(_menu_btn)

	# Non-blocking Opening Sequence banner (top-center, below objective)
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "OpeningBanner"
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_panel.offset_left = -290
	_banner_panel.offset_right = 290
	_banner_panel.offset_top = 42
	_banner_panel.offset_bottom = 102
	_banner_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.06, 0.12, 0.88), Color(0.42, 0.92, 0.86, 0.85)))
	_banner_panel.visible = false
	root.add_child(_banner_panel)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	_banner_panel.add_child(bh)
	var bv := VBoxContainer.new()
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(bv)
	_banner_title = _mk_label("", 13, Color(0.55, 1.0, 0.88))
	_banner_body = _mk_label("", 12, Color(0.90, 0.95, 1.0))
	_banner_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(_banner_title)
	bv.add_child(_banner_body)
	_banner_skip = _styled_btn("Skip", Color(0.14, 0.18, 0.28), Color(0.85, 0.92, 1.0), 11)
	_banner_skip.name = "Btn_opening_skip"
	_banner_skip.focus_mode = Control.FOCUS_NONE
	_banner_skip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_banner_skip.pressed.connect(func() -> void:
		if host and host.state and host.state.exp4q:
			host.state.exp4q.skip_opening()
			_banner_panel.visible = false
	)
	bh.add_child(_banner_skip)

	# Non-blocking Contextual Tip pill (bottom-center above control strip)
	_tip_panel = PanelContainer.new()
	_tip_panel.name = "ContextualTip"
	_tip_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_tip_panel.offset_left = -310
	_tip_panel.offset_right = 310
	_tip_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tip_panel.offset_top = -124
	_tip_panel.offset_bottom = -85
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.08, 0.14, 0.90), Color(1.0, 0.78, 0.36, 0.85)))
	_tip_panel.visible = false
	root.add_child(_tip_panel)
	_tip_label = _mk_label("", 12, Color(1.0, 0.92, 0.72))
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_panel.add_child(_tip_label)

	# Phase 4S S7: Compact bottom-center 6-slot Quickbar strip (clear of control hint & HUD)
	_qb_panel = PanelContainer.new()
	_qb_panel.name = "QuickbarPanel"
	_qb_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_qb_panel.offset_left = -265
	_qb_panel.offset_right = 265
	_qb_panel.offset_top = -79
	_qb_panel.offset_bottom = -32
	_qb_panel.add_theme_stylebox_override("panel", _frame_style(Color(0.03, 0.06, 0.12, 0.86), Color(0.36, 0.86, 0.92, 0.75), 6))
	_qb_panel.visible = false
	root.add_child(_qb_panel)
	_qb_row = HBoxContainer.new()
	_qb_row.add_theme_constant_override("separation", 4)
	_qb_panel.add_child(_qb_row)

	# Modal Backdrop + Centered Menu Card
	_backdrop = ColorRect.new()
	_backdrop.name = "MenuBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.015, 0.025, 0.055, 0.76) if not CanopyUi.active() else Color(CanopyUi.WOOD_DARK.darkened(0.4), 0.72)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	root.add_child(_backdrop)

	_card = PanelContainer.new()
	_card.name = "MenuCard"
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = -350
	_card.offset_right = 350
	_card.offset_top = -255
	_card.offset_bottom = 255
	_card.add_theme_stylebox_override("panel", _frame_style(Color(0.03, 0.05, 0.10, 0.96), Color(0.40, 0.94, 0.86, 0.92), 8))
	_card.visible = false
	root.add_child(_card)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_card.add_child(sc)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	sc.add_child(_content)


## 4W-05D D3: the control tree whose focusables belong to the open menu (ForestLanding.focus_active_modal).
func focus_root() -> Control:
	return _card


## 4Y layered Esc: one press goes back exactly one layer (overwrite confirm -> sub-screen -> main menu -> closed).
## Returns true when this press closed the menu itself.
func escape_layer() -> bool:
	if not is_open:
		return false
	if _confirm_overwrite:
		_confirm_overwrite = false
		_status_msg = ""
		_render()
		return false
	if screen != "main":
		screen = "main"
		_status_msg = ""
		_render()
		return false
	close()
	return true


func toggle() -> void:
	if is_open:
		close()
	else:
		open("main")


func open(p_screen := "main") -> void:
	is_open = true
	screen = p_screen
	_confirm_overwrite = false
	_status_msg = ""
	_backdrop.visible = true
	_card.visible = true
	if host != null and host.has_method("acquire_pause"):
		host.acquire_pause(&"esc_menu")
	elif host and host.player:
		host.player.movement_locked = true
	SfxSynth.play_tone(self, &"ui_open", -10.0)
	_render()


func close() -> void:
	if is_open:
		SfxSynth.play_tone(self, &"ui_close", -10.0)
	is_open = false
	_backdrop.visible = false
	_card.visible = false
	if host != null and host.has_method("release_pause"):
		host.release_pause(&"esc_menu")
	elif host and host.player and not host.dying:
		host.player.movement_locked = false


func tick(_delta: float) -> void:
	if host == null or host.state == null or host.state.exp4q == null:
		return
	var eq: ExperienceState = host.state.exp4q
	var op := eq.current_opening_prompt()
	var show_banner: bool = host.hud.toast_text().is_empty()
	show_banner = show_banner and not is_open and not op.is_empty() and (host.phase4j_ui == null or not host.phase4j_ui.is_open()) and (host.phase2b == null or not host.phase2b.map_open)
	_banner_panel.visible = show_banner
	if show_banner:
		_banner_title.text = "STARLiT · %s (%d/%d)" % [String(op.title), eq.opening_step + 1, eq.opening_steps().size()]
		_banner_body.text = String(op.hint)
	var tip := eq.active_tip()
	# Build mode has its own live instructions in the same strip.
	var building: bool = host.outpost_ctl != null and host.outpost_ctl.build_mode
	_tip_panel.visible = (tip != "" and not building and not show_banner
		and not host.is_ui_input_blocked() and host.hud._prompt.text.is_empty()
		and not host.hud._boss_panel.visible)
	if _tip_panel.visible:
		_tip_label.text = tip
	BuildPanelFit.fit(host.outpost_ctl, get_viewport())
	if host.phase2b != null:
		CanopyUi.restyle_panel(host.phase2b.map_panel)   # Star Map is built by the world script; only its look is unified here
	# Refresh Quickbar strip only on state rev change (O(1) steady-state cost)
	var show_qb: bool = not is_open and host.state.s4s != null and (host.phase4j_ui == null or not host.phase4j_ui.is_open()) and (host.phase2b == null or not host.phase2b.map_open)
	if _qb_panel != null:
		_qb_panel.visible = show_qb
		if show_qb and _qb_rev != host.state.s4s.rev:
			_qb_rev = host.state.s4s.rev
			_rebuild_quickbar()


func _clear() -> void:
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()


func _render() -> void:
	_clear()
	if host != null and host.has_method("sync_ui_focus"):
		host.call_deferred("sync_ui_focus")   # 4W-05D D3: rebuilt buttons freed the focused one
	_content.add_child(_mk_label("STARLiT · VERDANT MOON", 20, Color(0.55, 1.0, 0.90)))
	var g4r_tag := ""
	if host and host.state and host.state.guardian4r:
		g4r_tag = " · Guardians %d/3 · Raids: %s" % [host.state.guardian4r.attuned_count(), host.state.guardian4r.raid_mode.capitalize()]
	var sub := "Closed Alpha (4V) · Open-World Survival Sandbox · Difficulty: %s%s" % [
		String(host.state.p2.difficulty).capitalize() if host and host.state and host.state.p2 else "Standard",
		g4r_tag]
	_content.add_child(_mk_label(sub, 12, Color(0.68, 0.84, 0.96)))
	if _status_msg != "":
		_content.add_child(_mk_label(_status_msg, 12, Color(1.0, 0.55, 0.50) if _status_bad else Color(0.50, 1.0, 0.74)))
	_content.add_child(HSeparator.new())
	if screen != "diagnostics":
		diagnostics_text = ""   # rebuilt fresh the next time the player opens Diagnostics
	match screen:
		"main":
			_render_main()
		"sandbox_4s":
			_render_sandbox_4s()
		"guardians":
			_render_guardians()
		"new_game":
			_render_new_game()
		"save":
			_render_save()
		"settings":
			_render_settings()
		"story":
			_render_story()
		"controls":
			_render_controls()
		"credits":
			_render_credits()
		"diagnostics":
			_render_diagnostics()


func _render_main() -> void:
	var has_save: bool = host != null and host.saver != null and host.saver.has_save()
	var b_cont := _styled_btn("Continue Adventure" if has_save else "Resume Exploration", Color(0.10, 0.30, 0.34), Color(0.55, 1.0, 0.88), 14)
	b_cont.name = "Menu_continue"
	b_cont.pressed.connect(func() -> void: close())
	_content.add_child(b_cont)

	_add_nav("Sandbox Armory, Loadouts, Companions & Batch Craft", "Menu_sandbox_4s", "sandbox_4s")
	if host.state.habitat.enabled:
		_add_nav("Alien Guardians & Ship Assemblies", "Menu_guardians", "guardians")
	else:
		_add_nav("Guardian Arsenal, Suit Modules & Ship Energy Capsule", "Menu_guardians", "guardians")
	_add_nav("New Game Setup", "Menu_new_game", "new_game")
	_add_nav("Load / Export / Import Save", "Menu_save", "save")
	_add_nav("First Planet Story & Completion (7 Chapters)", "Menu_story", "story")
	_add_nav("Settings (Graphics, Audio, Raids & Accessibility)", "Menu_settings", "settings")
	_add_nav("Controls Reference", "Menu_controls", "controls")
	_add_nav("Credits", "Menu_credits", "credits")
	_add_nav("Diagnostics (review, then copy or save for a bug report)", "Menu_diagnostics", "diagnostics")

	if not OS.has_feature("web"):
		var bq := _styled_btn("Quit to Desktop", Color(0.26, 0.10, 0.14), Color(1.0, 0.72, 0.72), 13)
		bq.name = "Menu_quit"
		bq.pressed.connect(func() -> void: get_tree().quit(0))
		_content.add_child(bq)


func _render_new_game() -> void:
	_content.add_child(_mk_label("NEW GAME SETUP", 15, Color(1.0, 0.82, 0.44)))
	_add_field("Explorer Name:", _ng_player, func(t: String) -> void: _ng_player = t)
	_add_field("World Name:", _ng_world, func(t: String) -> void: _ng_world = t)
	_add_field("World Seed (blank = random):", _ng_seed, func(t: String) -> void: _ng_seed = t)

	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 6)
	_content.add_child(drow)
	drow.add_child(_mk_label("Difficulty:", 13, Color(0.85, 0.92, 1.0)))
	for diff: String in ["explorer", "standard", "hardcore"]:
		var on: bool = _ng_diff == diff
		var b := _styled_btn(diff.capitalize(), Color(0.14, 0.36, 0.40) if on else Color(0.08, 0.12, 0.20),
			Color(0.55, 1.0, 0.88) if on else Color(0.75, 0.84, 0.94), 12)
		b.name = "Menu_diff_%s" % diff
		var dcap: String = diff
		b.pressed.connect(func() -> void:
			_ng_diff = dcap
			_render()
		)
		drow.add_child(b)
	var ddesc := "Explorer: 0.5x survival drain, relaxed recovery." if _ng_diff == "explorer" else \
		("Hardcore: 1.5x survival drain, pets left down are permanently lost." if _ng_diff == "hardcore" else "Standard: balanced survival and exploration.")
	_content.add_child(_mk_label(ddesc, 12, Color(0.72, 0.86, 0.96)))

	var has_save: bool = host != null and host.saver != null and host.saver.has_save()
	if has_save and not _confirm_overwrite:
		var bstart := _styled_btn("Start New Game (Will Overwrite Existing Save)", Color(0.32, 0.20, 0.10), Color(1.0, 0.86, 0.50), 13)
		bstart.name = "Menu_ng_start"
		bstart.pressed.connect(func() -> void:
			_confirm_overwrite = true
			_status_msg = "Existing save detected. Click 'Confirm Overwrite' to start fresh."
			_status_bad = true
			_render()
		)
		_content.add_child(bstart)
	else:
		var lbl := "Confirm Overwrite & Launch New Game" if _confirm_overwrite else "Launch New Game"
		var bgo := _styled_btn(lbl, Color(0.12, 0.36, 0.24), Color(0.55, 1.0, 0.78), 14)
		bgo.name = "Menu_ng_confirm"
		bgo.pressed.connect(func() -> void: _launch_new_game())
		_content.add_child(bgo)
	_add_back()


func _launch_new_game() -> void:
	if host == null:
		return
	var pname := _ng_player.strip_edges() if _ng_player.strip_edges() != "" else "Explorer"
	if host.has_method("start_new_world"):
		host.start_new_world(_ng_diff, _ng_seed, _ng_world, true)
		if host.state and host.state.exp4q:
			host.state.exp4q.player_name = pname
			host.saver.save(host.state, false, true)
	else:
		host.new_game(true, _ng_diff)
	close()


func _render_save() -> void:
	_content.add_child(_mk_label("SAVE MANAGER & JSON PORTABILITY", 15, Color(0.55, 0.96, 1.0)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_content.add_child(row)
	var bs := _styled_btn("Save Now [K]", Color(0.10, 0.28, 0.30), Color(0.55, 1.0, 0.88), 12)
	bs.name = "Menu_save_now"
	bs.pressed.connect(func() -> void:
		if host:
			host.save_game()
			_status_msg = "SaveV3 written cleanly."
			_status_bad = false
			_render()
	)
	row.add_child(bs)
	var bl := _styled_btn("Load Save [L]", Color(0.10, 0.22, 0.34), Color(0.70, 0.92, 1.0), 12)
	bl.name = "Menu_load_now"
	bl.pressed.connect(func() -> void:
		if host:
			var st: SaveService.Status = host.load_game(false)
			_status_msg = "Loaded save (%s)" % SaveService.status_name(st)
			_status_bad = st != SaveService.Status.OK
			_render()
	)
	row.add_child(bl)
	var be := _styled_btn("Export Save JSON", Color(0.12, 0.24, 0.36), Color(0.72, 0.94, 1.0), 12)
	be.name = "Menu_export_json"
	be.pressed.connect(func() -> void:
		if host and host.saver and host.state and _save_json_box:
			_save_json_box.text = host.saver.export_json(host.state)
			_status_msg = "Exported current SaveV3 snapshot below (%d chars)." % _save_json_box.text.length()
			_status_bad = false
			_render()
	)
	row.add_child(be)

	_save_json_box = TextEdit.new()
	_save_json_box.custom_minimum_size = Vector2(0, 140)
	_save_json_box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY   # the hint wrapped instead of running past the card edge
	_save_json_box.placeholder_text = "Click 'Export Save JSON' to inspect/copy, or paste a valid SaveV1-V3 JSON here and click 'Import Save JSON'."
	_content.add_child(_save_json_box)

	var bi := _styled_btn("Import & Validate Save JSON", Color(0.16, 0.30, 0.20), Color(0.60, 1.0, 0.80), 12)
	bi.name = "Menu_import_json"
	bi.pressed.connect(func() -> void:
		if host and host.saver and _save_json_box:
			var fresh := GameState1B.new(host._db)
			var st: SaveService.Status = host.saver.import_json(_save_json_box.text, fresh)
			if st == SaveService.Status.OK:
				if host.has_method("apply_loaded_state"):
					host.apply_loaded_state(fresh)
				else:
					host.state = fresh
					host._apply_world()
				host.saver.save(host.state, false, true)
				_status_msg = "Imported and validated SaveV3 cleanly!"
				_status_bad = false
			else:
				_status_msg = "Import rejected (%s): %s" % [SaveService.status_name(st), host.saver.last_error]
				_status_bad = true
			_render()
	)
	_content.add_child(bi)
	_add_back()


func _render_settings() -> void:
	_content.add_child(_mk_label("SETTINGS (GRAPHICS · AUDIO · ACCESSIBILITY)", 15, Color(0.55, 0.96, 1.0)))
	# Phase 4U graphics preset (Low / Medium / High): visual only.
	var bgfx := _styled_btn("Graphics: %s (click to cycle)" % settings.graphics_preset.capitalize(), Color(0.12, 0.24, 0.32), Color(0.62, 0.96, 1.0), 12)
	bgfx.name = "Menu_set_gfx"
	bgfx.pressed.connect(func() -> void:
		var order := ["low", "medium", "high"]
		settings.set_graphics_preset(order[(order.find(settings.graphics_preset) + 1) % order.size()])
		var ap := settings.apply_graphics(host)
		settings.save()
		_status_msg = "Graphics preset %s · shadows %s · particles x%.1f" % [settings.graphics_preset.capitalize(), "on" if bool(ap.shadows) else "off", float(ap.particles)]
		_status_bad = false
		_render()
	)
	_content.add_child(bgfx)
	_add_toggle("VSync", settings.vsync, "Menu_set_vsync", func(v: bool) -> void: settings.vsync = v)
	_add_toggle("Pixel Crisp Filter", settings.pixel_filter, "Menu_set_pixel", func(v: bool) -> void: settings.pixel_filter = v)
	_add_toggle("Screen Shake", settings.screen_shake, "Menu_set_shake", func(v: bool) -> void: settings.screen_shake = v)
	_add_toggle("Reduced Flash", settings.reduced_flash, "Menu_set_flash", func(v: bool) -> void: settings.reduced_flash = v)
	_add_toggle("Damage Numbers", settings.damage_numbers, "Menu_set_dmgnum", func(v: bool) -> void: settings.damage_numbers = v)
	_add_toggle("Shape + Color Target Indicators", settings.shape_indicators, "Menu_set_shapes", func(v: bool) -> void: settings.shape_indicators = v)

	# Phase 4R Raid Frequency Mode selector (Peaceful / Relaxed / Standard / High)
	if host and host.state and host.state.guardian4r:
		var cur_rm: String = host.state.guardian4r.raid_mode
		var brm := _styled_btn("Base Raid Frequency: %s (click to cycle)" % cur_rm.capitalize(),
			Color(0.12, 0.24, 0.32), Color(0.62, 0.96, 1.0), 12)
		brm.name = "Menu_set_raid_mode"
		brm.pressed.connect(func() -> void:
			var modes: Array = GuardianProgression4R.RAID_MODES
			var idx := (modes.find(host.state.guardian4r.raid_mode) + 1) % modes.size()
			host.state.guardian4r.set_raid_mode(String(modes[idx]))
			_status_msg = "Raid Frequency set to %s" % host.state.guardian4r.raid_mode.capitalize()
			_status_bad = false
			_render()
		)
		_content.add_child(brm)

	# Phase 4V: one row per audio bus (applied and saved immediately). Master keeps its old button names.
	for bus in AudioBuses4V.BUSES:
		var arow := HBoxContainer.new()
		arow.add_theme_constant_override("separation", 6)
		_content.add_child(arow)
		var lb := _mk_label("%s Vol: %d%%" % [bus, settings.volume_for(bus)], 13, Color(0.88, 0.94, 1.0))
		lb.custom_minimum_size = Vector2(170, 0)
		arow.add_child(lb)
		for step in [-10, 10]:
			var bv := _styled_btn("%+d%%" % step, Color(0.10, 0.16, 0.26), Color(0.8, 0.9, 1.0), 12)
			var dir := "down" if step < 0 else "up"
			bv.name = "Menu_vol_%s" % dir if bus == "Master" else "Menu_vol_%s_%s" % [bus.to_lower(), dir]
			bv.pressed.connect(func() -> void:
				settings.set_volume(bus, settings.volume_for(bus) + step)
				settings.apply_to_engine()
				settings.save()
				SfxSynth.play_tone(self, &"ui_click", -10.0)
				_render()
			)
			arow.add_child(bv)

	var bsave := _styled_btn("Save & Apply Settings", Color(0.10, 0.32, 0.28), Color(0.55, 1.0, 0.88), 13)
	bsave.name = "Menu_set_save"
	bsave.pressed.connect(func() -> void:
		settings.apply_to_engine()
		settings.save()
		_status_msg = "Settings saved and applied."
		_status_bad = false
		_render()
	)
	_content.add_child(bsave)
	_add_back()


func _render_story() -> void:
	_content.add_child(_mk_label("FIRST PLANET STORY & COMPLETION SUMMARY", 15, Color(1.0, 0.84, 0.44)))
	if host == null or host.state == null or host.state.exp4q == null:
		_add_back()
		return
	var sum: Dictionary = host.state.exp4q.completion_summary()
	var mins := int(sum.playtime_ms) / 60000
	var secs := (int(sum.playtime_ms) % 60000) / 1000
	var hdr := "Explorer %s · %s (Seed %d) · Playtime %02d:%02d · Chapters %d/%d · Ship Readiness %d/%d" % [
		String(sum.player_name), String(sum.world_name), int(sum.world_seed), mins, secs,
		int(sum.chapters_done), int(sum.chapters_total), int(sum.ship_passed), int(sum.ship_total)]
	_content.add_child(_mk_label(hdr, 12, Color(0.60, 0.96, 0.90)))
	var stats := "Guardian Cores: %d/3 · AETHRON: %s · Codex: %d · Research: %d/%d · Companions: %d · Discoveries: %d/%d" % [
		int(sum.guardian_cores), "DEFEATED" if bool(sum.aethron_defeated) else "Pending",
		int(sum.codex_count), int(sum.research_done), int(sum.research_total),
		int(sum.companions_count), int(sum.discoveries_done), int(sum.discoveries_total)]
	_content.add_child(_mk_label(stats, 12, Color(0.84, 0.90, 0.98)))
	if bool(sum.planet_complete):
		_content.add_child(_mk_label("VERDANT MOON COMPLETE — INTERPLANETARY DEPARTURE READY (PHASE 5 HOOK ARMED)", 13, Color(0.45, 1.0, 0.72)))
	for ch in (sum.chapters as Array):
		var col := Color(0.48, 1.0, 0.75) if bool(ch.done) else Color(0.68, 0.76, 0.88)
		_content.add_child(_mk_label("%s %s — %s" % ["[DONE]" if bool(ch.done) else "[    ]", String(ch.title), String(ch.desc)], 12, col))
	_add_back()


func _render_controls() -> void:
	_content.add_child(_mk_label("CONTROLS REFERENCE (PHYSICAL KEYS)", 15, Color(0.55, 0.96, 1.0)))
	for line in [
		"WASD / Arrows — Move, Swim, Drive Rover, Fly Drone",
		"RMB — Target Lock (enemy, creature, ore/tree) · Click empty ground to unlock",
		"LMB — Attack / Mine / Fire · Space — Dash · E — Interact / Harvest / Board",
		"F — Flashlight · Q — Use Battery Cell · R — Eat Ration · N — Use O2 Canister",
		"I — Inventory · O — Crafting · J — Codex · M — Underground Map · H — Companions",
		"B — Build Mode ([9] Category, [0] Search, [Z] Rotate, [ / ] Elevation Lv0-Lv3, U Dismantle)",
		"8 — Industry & Shipyard (12 tabs) · F2 — Quest Journal · F4 — Factions",
		"K — Quick Save · L — Quick Load · F3 — Diagnostics Overlay · Esc — Menu / Close",
	]:
		_content.add_child(_mk_label(line, 12, Color(0.88, 0.94, 1.0)))
	_add_back()


## Phase 4V: the player reads the whole summary first; nothing leaves the game unless they press Copy / Save.
var diagnostics_text := ""
var diagnostics_saved_path := ""


func _render_diagnostics() -> void:
	_content.add_child(_mk_label("DIAGNOSTIC SUMMARY (READ IT FIRST · NOTHING IS SENT AUTOMATICALLY)", 15, Color(0.55, 0.96, 1.0)))
	_content.add_child(_mk_label("Build, platform, settings and progress counts only: no save data, names or file paths. Attach it to your feedback form if you like.", 12, Color(0.80, 0.88, 0.98)))
	if diagnostics_text == "":
		diagnostics_text = Diagnostics4V.build(host)   # fixed while on this screen: what is saved = what was read
	var box := TextEdit.new()
	box.name = "Menu_diag_text"
	box.text = diagnostics_text
	box.editable = false
	box.custom_minimum_size = Vector2(0, 230)
	box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_content.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_content.add_child(row)
	var bc := _styled_btn("Copy to Clipboard", Color(0.10, 0.26, 0.32), Color(0.62, 0.96, 1.0), 12)
	bc.name = "Menu_diag_copy"
	bc.pressed.connect(func() -> void:
		if OS.has_feature("web"):
			# Browsers allow clipboard writes only inside the input event itself; Godot handles the press later,
			# so the write would be refused. Select the text instead and let the player copy it.
			box.grab_focus()
			box.select_all()
			diagnostics_copy_mode = "selected"
			_status_msg = "Summary selected: press Ctrl+C to copy it."
			_status_bad = false
			return
		DisplayServer.clipboard_set(diagnostics_text)
		diagnostics_copy_mode = "clipboard"
		_status_msg = "Diagnostic summary copied (%d lines)." % diagnostics_text.split("\n").size()
		_status_bad = false
		_render()
	)
	row.add_child(bc)
	var bs := _styled_btn("Save as Text File", Color(0.10, 0.30, 0.22), Color(0.60, 1.0, 0.80), 12)
	bs.name = "Menu_diag_save"
	bs.pressed.connect(func() -> void:
		var fname := "starlit_diagnostics_%s.txt" % Time.get_datetime_string_from_system(true).replace(":", "-")
		if OS.has_feature("web"):
			JavaScriptBridge.download_buffer(diagnostics_text.to_utf8_buffer(), fname, "text/plain")
			diagnostics_saved_path = fname
			_status_msg = "Downloaded %s" % fname
		else:
			var dir := diagnostics_dir if diagnostics_dir != "" else "user://"
			var f := FileAccess.open(dir.path_join(fname), FileAccess.WRITE)
			if f != null:
				f.store_string(diagnostics_text + "\n")
				f.close()
				diagnostics_saved_path = dir.path_join(fname)
				_status_msg = "Saved %s (in the game's user data folder)" % fname
			else:
				_status_msg = "Could not write the file"
		_status_bad = diagnostics_saved_path == ""
		_render()
	)
	row.add_child(bs)
	var br := _styled_btn("Refresh", Color(0.14, 0.18, 0.28), Color(0.8, 0.9, 1.0), 12)
	br.name = "Menu_diag_refresh"
	br.pressed.connect(func() -> void:
		diagnostics_text = ""
		_render()
	)
	row.add_child(br)
	_add_back()


## "clipboard" (native) or "selected" (Web: text selected for Ctrl+C) after the Copy button (QA).
var diagnostics_copy_mode := ""


## QA sets this to user://test_saves so tests never write next to the player's save.
var diagnostics_dir := ""


func _render_credits() -> void:
	_content.add_child(_mk_label("CREDITS", 15, Color(0.55, 0.96, 1.0)))
	_content.add_child(_mk_label("STARLiT — Open-World Sci-Fi Survival, Factory Automation & Modular Spaceship Adventure", 13, Color(0.92, 0.96, 1.0)))
	_content.add_child(_mk_label("Engine: Godot 4.7.2-stable (GL Compatibility / Jolt Physics) · Semi-Pixel HD-2D Art Pipeline", 12, Color(0.75, 0.86, 0.96)))
	_content.add_child(_mk_label("Phases 1A–4R: Verdant Moon Open-World Survival Sandbox & Guardian Arsenal Edition", 12, Color(0.60, 0.96, 0.86)))
	_add_back()


func _render_guardians() -> void:
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 8)
	_content.add_child(hrow)
	var hlbl := _mk_label("GUARDIAN ARSENAL · SUIT MODULES · SHIP ENERGY CAPSULE", 14, Color(0.96, 0.60, 1.0))
	hlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(hlbl)
	var btop := _styled_btn("< Back", Color(0.10, 0.15, 0.24), Color(0.75, 0.88, 1.0), 12)
	btop.name = "Menu_back"
	btop.pressed.connect(func() -> void:
		screen = "main"
		_confirm_overwrite = false
		_status_msg = ""
		_render()
	)
	hrow.add_child(btop)
	if host == null or host.state == null or host.state.guardian4r == null:
		return
	if host.state.habitat.enabled:
		var habitat: HabitatStateS14 = host.state.habitat
		_content.add_child(_mk_label("Installed %d/3 · Ship Repair Console" % habitat.installed.size(),
			14, Color("a2e7c0")))
		for gid in ExpeditionS15.ENCOUNTERS:
			var encounter: Dictionary = ExpeditionS15.ENCOUNTERS[gid]
			var part: String = encounter.part
			var status := "Installed" if part in habitat.installed else ("Acquired" if part in habitat.claimed_parts else "Missing")
			_content.add_child(_mk_label("%s · %s · %s" % [
				encounter.name, HabitatControllerS14.PART_NAMES[part], status], 13, encounter.tint))
		return
	var g4r: GuardianProgression4R = host.state.guardian4r
	var bag: Inventory = host.state.bag
	var locker: Inventory = host.state.locker
	var sum := g4r.summary()
	var total_rem := 0
	for k in (sum.rematch_clears as Dictionary):
		total_rem += int((sum.rematch_clears as Dictionary)[k])
	_content.add_child(_mk_label(
		"Planet Guardians Attuned: %d/3 · Rematch Clears: %d · Clues: %d/3 · Capsule: %s (+%d kW)" % [
			int(sum.attuned_count), total_rem, int(sum.clues_found),
			String(sum.capsule_state).to_upper(), int(sum.capsule_power_kw)],
		12, Color(0.62, 1.0, 0.90)))

	# Guardian Tracker (3 Planet Guardians + Rematch counts)
	var names := {"vespara": "Vespara (Spore Jungle)", "kryolith": "Kryolith (Crystal Highlands)", "neravoss": "Neravoss (Crystal Abyss)"}
	for gid: String in GuardianState.GUARDIAN_IDS:
		var att: bool = g4r.is_attuned(gid)
		var rem: int = int(g4r.rematch_clears.get(gid, 0))
		var act: bool = g4r.rematch_active.has(gid)
		var st_str := "REMATCH ACTIVE" if act else ("ATTUNED · %d Rematches" % rem if att else "ACTIVE IN BIOME")
		_content.add_child(_mk_label("  • %s — %s" % [String(names.get(gid, gid)), st_str], 12,
			Color(0.55, 1.0, 0.78) if att else Color(0.86, 0.74, 0.96)))

	# Ship Guardian Energy Capsule Panel
	_content.add_child(HSeparator.new())
	_content.add_child(_mk_label("SHIP GUARDIAN ENERGY CAPSULE (3-CHAMBER CORE · +120 kW / +500 kJ)", 13, Color(0.58, 0.94, 1.0)))
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 8)
	_content.add_child(crow)
	if g4r.capsule_state == "locked":
		var chk := g4r.can_build_capsule(bag, locker)
		var bb := _styled_btn("Build Guardian Energy Capsule" if bool(chk.ok) else "Capsule Locked (%s)" % String(chk.reason),
			Color(0.14, 0.34, 0.38) if bool(chk.ok) else Color(0.14, 0.14, 0.20),
			Color(0.55, 1.0, 0.90) if bool(chk.ok) else Color(0.66, 0.70, 0.78), 12)
		bb.name = "GrdCapsule_build"
		bb.disabled = not bool(chk.ok)
		bb.pressed.connect(func() -> void:
			var r := g4r.start_capsule_build(bag, locker)
			_status_msg = "Guardian Energy Capsule assembly started!" if bool(r.ok) else String(r.reason)
			_status_bad = not bool(r.ok)
			_render()
		)
		crow.add_child(bb)
	elif g4r.capsule_state == "building":
		var total_ms := maxf(1.0, float(g4r.capsule_def().get("build_ms", 15000)))
		var pct := int(roundf(clampf(1.0 - float(g4r.capsule_remaining_ms) / total_ms, 0.0, 1.0) * 100.0))
		_content.add_child(_mk_label("Assembly in progress: %d%% (%ds left)" % [pct, int(ceil(float(g4r.capsule_remaining_ms) / 1000.0))], 12, Color(1.0, 0.86, 0.44)))
		var bc := _styled_btn("Cancel Build (100% Refund)", Color(0.32, 0.14, 0.16), Color(1.0, 0.76, 0.74), 12)
		bc.name = "GrdCapsule_cancel"
		bc.pressed.connect(func() -> void:
			var r := g4r.cancel_capsule_build(bag, locker)
			_status_msg = "Capsule assembly cancelled — materials refunded." if bool(r.ok) else String(r.reason)
			_status_bad = not bool(r.ok)
			_render()
		)
		crow.add_child(bc)
	elif g4r.capsule_state == "installed":
		var ba := _styled_btn("Activate Tri-Chamber Energy Capsule (+120 kW)", Color(0.12, 0.40, 0.30), Color(0.55, 1.0, 0.80), 12)
		ba.name = "GrdCapsule_activate"
		ba.pressed.connect(func() -> void:
			var r := g4r.activate_capsule()
			_status_msg = "GUARDIAN ENERGY CAPSULE ONLINE (+120 kW Ship Power)!" if bool(r.ok) else String(r.reason)
			_status_bad = not bool(r.ok)
			_render()
		)
		crow.add_child(ba)
	else:
		_content.add_child(_mk_label("STATUS: ONLINE — Generating +120 kW continuous power & +500 kJ reserve inside Ship Hub.", 12, Color(0.45, 1.0, 0.75)))

	# Swappable Suit Modules (6 modules, 2 slots)
	_content.add_child(HSeparator.new())
	_content.add_child(_mk_label("SWAPPABLE SUIT MODULES (%d/%d SLOTS EQUIPPED)" % [g4r.equipped_modules.size(), GuardianProgression4R.MAX_MODULE_SLOTS], 13, Color(1.0, 0.84, 0.48)))
	for m in (g4r.defs.get("modules", []) as Array):
		var md: Dictionary = m
		var mid := String(md.get("id", ""))
		var owned: int = bag.count(mid) + locker.count(mid)
		var eq := g4r.equipped_modules.has(mid)
		var mrow := HBoxContainer.new()
		mrow.add_theme_constant_override("separation", 6)
		_content.add_child(mrow)
		var lbl := _wrap_label("%s — %s [In Storage: %d%s]" % [
			String(md.get("name", mid)), String(md.get("description", "")),
			owned, " · EQUIPPED" if eq else ""], 11, Color(0.55, 1.0, 0.84) if eq else Color(0.84, 0.90, 0.98))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mrow.add_child(lbl)
		var bmc := _styled_btn("Craft", Color(0.10, 0.22, 0.30), Color(0.75, 0.94, 1.0), 11)
		bmc.name = "ModCraft_%s" % mid
		var mid_cap := mid
		var mcost: Dictionary = md.get("cost", {})
		bmc.pressed.connect(func() -> void:
			var r := g4r.craft_module(mid_cap, bag, locker)
			_status_msg = "Crafted %s" % String(r.get("name", mid_cap)) if bool(r.ok) else _refusal(String(r.reason), mcost)
			_status_bad = not bool(r.ok)
			_render()
		)
		mrow.add_child(bmc)
		_add_cost_info(mcost, "Guardian Arsenal")
		if eq:
			var bmu := _styled_btn("Unequip", Color(0.26, 0.16, 0.16), Color(1.0, 0.80, 0.75), 11)
			bmu.name = "ModUnequip_%s" % mid
			bmu.pressed.connect(func() -> void:
				var r := g4r.unequip_module(mid_cap, bag, locker)
				_status_msg = "Unequipped %s" % mid_cap if bool(r.ok) else String(r.reason)
				_status_bad = not bool(r.ok)
				_render()
			)
			mrow.add_child(bmu)
		elif owned > 0:
			var bme := _styled_btn("Equip", Color(0.12, 0.34, 0.26), Color(0.55, 1.0, 0.80), 11)
			bme.name = "ModEquip_%s" % mid
			bme.pressed.connect(func() -> void:
				var r := g4r.equip_module(mid_cap, bag, locker)
				_status_msg = "Equipped %s" % mid_cap if bool(r.ok) else String(r.reason)
				_status_bad = not bool(r.ok)
				_render()
			)
			mrow.add_child(bme)

	# 15 Real-Effect Guardian Equipment Recipes
	_content.add_child(HSeparator.new())
	_content.add_child(_mk_label("GUARDIAN EQUIPMENT FORGE (%d/15 CRAFTED)" % g4r.crafted_tech.size(), 13, Color(0.86, 0.72, 1.0)))
	var worn := "none" if g4r.active_armor == "" else String(g4r.recipe_def(g4r.active_armor).get("name", g4r.active_armor))
	var wl := _mk_label("WORN ARMOR: %s — %s · Max HP %d" % [worn, g4r.armor_bonus_text(), host.state.effective_max_hp()],
		12, Color(0.55, 1.0, 0.82))
	wl.name = "GrdWornArmor"
	_content.add_child(wl)
	for rec in g4r.guardian_recipes():
		var rd: Dictionary = rec
		var rid := String(rd.get("id", ""))
		var crafted: bool = bool(g4r.crafted_tech.get(rid, false))
		var slot := String(rd.get("slot", ""))
		var is_sel: bool = (slot == "weapon" and g4r.active_weapon == rid) or (slot == "armor" and g4r.active_armor == rid)
		var rrow := HBoxContainer.new()
		rrow.add_theme_constant_override("separation", 6)
		_content.add_child(rrow)
		var rlbl := _wrap_label("%s [%s] — %s%s" % [
			String(rd.get("name", rid)), slot.to_upper(), String(rd.get("desc", "")),
			" · ACTIVE" if is_sel else (" · CRAFTED" if crafted else "")],
			11, Color(0.52, 1.0, 0.82) if is_sel else (Color(0.80, 0.92, 1.0) if crafted else Color(0.76, 0.80, 0.90)))
		rlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rrow.add_child(rlbl)
		var rid_cap := rid
		var rname_cap := String(rd.get("name", rid))
		var rcost: Dictionary = rd.get("cost", {})
		if not crafted:
			_add_cost_info(rcost, "Guardian Arsenal")
			var brc := _styled_btn("Craft", Color(0.18, 0.16, 0.34), Color(0.88, 0.80, 1.0), 11)
			brc.name = "GrdCraft_%s" % rid
			brc.pressed.connect(func() -> void:
				var r := g4r.craft_guardian_item(rid_cap, bag, locker)
				_status_msg = "Forged %s!" % rname_cap if bool(r.ok) else _refusal(String(r.reason), rcost)
				_status_bad = not bool(r.ok)
				_render()
			)
			rrow.add_child(brc)
		elif slot in ["weapon", "armor"] and not is_sel:
			var bre := _styled_btn("Equip", Color(0.12, 0.34, 0.28), Color(0.55, 1.0, 0.84), 11)
			bre.name = "GrdEquip_%s" % rid
			bre.pressed.connect(func() -> void:
				var ok: bool = g4r.select_guardian_equipment(rid_cap)
				host.sync_max_hp()
				_status_msg = "Equipped %s!" % rname_cap if ok else "Cannot equip %s" % rname_cap
				_status_bad = not ok
				_render()
			)
			rrow.add_child(bre)
		elif slot == "armor" and is_sel:
			var bru := _styled_btn("Unequip", Color(0.26, 0.16, 0.16), Color(1.0, 0.80, 0.75), 11)
			bru.name = "GrdUnequip_%s" % rid
			bru.pressed.connect(func() -> void:
				var ok: bool = g4r.unequip_armor()
				host.sync_max_hp()
				_status_msg = "Took off %s." % rname_cap if ok else "No armour to take off"
				_status_bad = not ok
				_render()
			)
			rrow.add_child(bru)


func _add_nav(label: String, bname: String, target: String) -> void:
	var b := _styled_btn(label, Color(0.08, 0.13, 0.22), Color(0.84, 0.92, 1.0), 13)
	b.name = bname
	b.pressed.connect(func() -> void:
		screen = target
		_confirm_overwrite = false
		_status_msg = ""
		_render()
	)
	_content.add_child(b)


func _add_back() -> void:
	var b := _styled_btn("< Back to Main Menu", Color(0.10, 0.15, 0.24), Color(0.75, 0.88, 1.0), 12)
	b.name = "Menu_back"
	b.pressed.connect(func() -> void:
		screen = "main"
		_confirm_overwrite = false
		_status_msg = ""
		_render()
	)
	_content.add_child(b)


func _add_field(label: String, initial: String, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_content.add_child(row)
	var l := _mk_label(label, 12, Color(0.84, 0.92, 1.0))
	l.custom_minimum_size.x = 150
	row.add_child(l)
	var le := LineEdit.new()
	le.text = initial
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text_changed.connect(on_change)
	row.add_child(le)


func _add_toggle(label: String, val: bool, bname: String, setter: Callable) -> void:
	var b := _styled_btn("%s: %s" % [label, "ON" if val else "OFF"],
		Color(0.10, 0.28, 0.28) if val else Color(0.12, 0.13, 0.19),
		Color(0.55, 1.0, 0.88) if val else Color(0.72, 0.78, 0.88), 12)
	b.name = bname
	b.pressed.connect(func() -> void:
		setter.call(not val)
		settings.apply_to_engine()
		settings.save()
		_render()
	)
	_content.add_child(b)


func _styled_btn(text: String, bg: Color, fg: Color, size: int) -> Button:
	var b := Button.new()
	CanopyUi.focus(b)
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	if CanopyUi.legacy_button(b, bg, fg):   # Sprint 4 cozy look (study B): honey / selected-wood / danger buttons
		return b
	b.add_theme_color_override("font_color", fg)
	b.add_theme_stylebox_override("normal", _panel_style(bg, fg.darkened(0.35)))
	b.add_theme_stylebox_override("hover", _panel_style(bg.lightened(0.12), fg))
	return b


## A row label that wraps instead of pushing the row's buttons off the panel.
func _wrap_label(text: String, size: int, col: Color) -> Label:
	var l := _mk_label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 120.0
	return l


## Requirement line under a recipe row: owned / needed, where it is crafted, and what is still short.
func _add_cost_info(cost: Dictionary, station: String, near_st: Array = []) -> void:
	if cost.is_empty() or host == null or host.state == null:
		return
	var ok := CraftInfo.can_afford(host.state, cost, near_st)
	var text := "    Cost: %s  —  %s" % [CraftInfo.counts_text(host._db, host.state, cost, near_st), station]
	if not ok:
		text += "\n    " + CraftInfo.missing_text(host._db, host.state, cost, near_st).replace("\n", "\n    ")
	_content.add_child(_wrap_label(text, 10, Color(0.55, 0.96, 0.80) if ok else Color(1.0, 0.74, 0.56)))


func _refusal(reason: String, cost: Dictionary) -> String:
	var extra := CraftInfo.missing_text(host._db, host.state, cost)
	return reason if extra == "" else "%s · %s" % [reason, extra]


func _mk_label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", CanopyUi.cozy_text(col))
	return l


## Big frame (menu card, Quickbar strip): oak frame in the cozy look (study B), the old dark panel otherwise.
func _frame_style(bg: Color, border: Color, margin: int) -> StyleBoxFlat:
	if not CanopyUi.active():
		return _panel_style(bg, border)
	var sb := CanopyUi.frame_box(maxf(bg.a, 0.94))
	sb.set_content_margin_all(float(margin) + 2.0)
	return sb


func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(8)
	return CanopyUi.apply(sb)


func debug() -> Dictionary:
	var btns := {}
	if is_open:
		_collect_btns(_content, btns)
	else:
		if _menu_btn != null and _menu_btn.visible:
			var r := _menu_btn.get_global_rect()
			btns[_menu_btn.name] = [r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5, _menu_btn.disabled]
		if _qb_panel != null and _qb_panel.visible:
			_collect_btns(_qb_row, btns)
	var eq: ExperienceState = host.state.exp4q if host and host.state else null
	var sum := eq.completion_summary() if eq != null else {}
	return {
		"menu_open": is_open,
		"screen": screen,
		"s4s_tab": _s4s_tab,
		"opening_step": eq.opening_step if eq != null else 0,
		"opening_done": eq.opening_done if eq != null else false,
		"active_tip": eq.active_tip() if eq != null else "",
		"chapters_done": int(sum.get("chapters_done", 0)),
		"planet_complete": bool(sum.get("planet_complete", false)),
		"difficulty": String(host.state.p2.difficulty) if host and host.state and host.state.p2 else "standard",
		"settings": settings.to_dict() if settings != null else {},
		"buttons": btns,
	}


func _rebuild_quickbar() -> void:
	if _qb_row == null or host == null or host.state == null or host.state.s4s == null:
		return
	for c in _qb_row.get_children():
		_qb_row.remove_child(c)
		c.queue_free()
	var s4s: SandboxState4S = host.state.s4s
	var bag: Inventory = host.state.bag
	var locker: Inventory = host.state.locker
	for i in SandboxState4S.QUICKBAR_SLOTS:
		var iid := s4s.quickbar[i]
		var short_lbl := "%d   ·" % (i + 1)
		if iid != "":
			var w := s4s.weapon_def(iid)
			if String(w.get("weapon_id", "")) == iid:
				var mark := "•" if s4s.primary_weapon == iid else ""
				short_lbl = "%d:%s%s" % [i + 1, mark, String(w.name).left(8)]
			else:
				var cnt := bag.count(iid) + locker.count(iid)
				var uname := String(s4s.usable_def(iid).get("name", iid))
				short_lbl = "%d:%s(%d)" % [i + 1, uname.left(6), cnt]
		var active_slot := iid != "" and iid == s4s.primary_weapon
		var b := _styled_btn(short_lbl, Color(0.12, 0.34, 0.36) if active_slot else Color(0.08, 0.12, 0.20),
			Color(0.55, 1.0, 0.90) if active_slot else Color(0.80, 0.90, 0.98), 10)
		if CanopyUi.active():   # recessed square wooden slot, selected one glows honey
			var slot := CanopyUi.slot_box(active_slot)
			slot.set_content_margin_all(4)
			b.add_theme_stylebox_override("normal", slot)
			var slot_hi := CanopyUi.slot_box(true)
			slot_hi.set_content_margin_all(4)
			b.add_theme_stylebox_override("hover", slot_hi)
			b.add_theme_stylebox_override("pressed", slot_hi)
			for fc in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(fc, CanopyUi.INK_TEXT)
		b.name = "QuickbarSlot_%d" % i
		b.tooltip_text = iid.replace("_", " ").capitalize() if iid != "" else "Assign a weapon or supply in the menu"
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx_cap := i
		b.pressed.connect(func() -> void:
			var r := s4s.use_quickbar_slot(idx_cap, bag, locker)
			if host.hud:
				host.hud.show_toast("Quickbar %d: %s" % [idx_cap + 1, String(r.get("message", r.get("name", r.get("primary", r.get("reason", "OK")))))], 1.8)
			if bool(r.get("ok", false)) and r.has("applied"):
				host._autosave("use_item")
			_qb_rev = -1
		)
		_qb_row.add_child(b)
	var bswap := _styled_btn("Swap", Color(0.16, 0.22, 0.34), Color(1.0, 0.86, 0.50), 10)
	bswap.name = "QuickbarSwap"
	bswap.focus_mode = Control.FOCUS_NONE
	bswap.pressed.connect(func() -> void:
		var r := s4s.swap_weapons()
		if host.hud:
			host.hud.show_toast("Swapped to %s" % String(r.get("primary", r.get("reason", ""))), 1.6)
		_qb_rev = -1
	)
	_qb_row.add_child(bswap)


func _render_sandbox_4s() -> void:
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 8)
	_content.add_child(hrow)
	var hlbl := _mk_label("SANDBOX ARMORY · LOADOUTS · COMPANIONS · BATCH CRAFT", 14, Color(0.55, 0.96, 1.0))
	hlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(hlbl)
	var btop := _styled_btn("< Back", Color(0.10, 0.15, 0.24), Color(0.75, 0.88, 1.0), 12)
	btop.name = "Menu_back"
	btop.pressed.connect(func() -> void:
		screen = "main"
		_confirm_overwrite = false
		_status_msg = ""
		_render()
	)
	hrow.add_child(btop)
	if host == null or host.state == null or host.state.s4s == null:
		return
	var s4s: SandboxState4S = host.state.s4s
	var bag: Inventory = host.state.bag
	var locker: Inventory = host.state.locker

	# 5 sub-tab buttons
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	_content.add_child(trow)
	for td in [["weapons", "Weapons (7)"], ["loadouts", "Loadouts (3)"], ["companions", "Companions"], ["base", "Base & Supplies"], ["crafting", "Batch Craft & Prep"]]:
		var tid := String(td[0])
		var on := _s4s_tab == tid
		var tb := _styled_btn(String(td[1]), Color(0.12, 0.34, 0.38) if on else Color(0.08, 0.12, 0.20),
			Color(0.55, 1.0, 0.90) if on else Color(0.78, 0.86, 0.96), 11)
		tb.name = "S4Tab_%s" % tid
		var tid_cap := tid
		tb.pressed.connect(func() -> void:
			_s4s_tab = tid_cap
			_status_msg = ""
			_render()
		)
		trow.add_child(tb)
	_content.add_child(HSeparator.new())

	if _s4s_tab == "weapons":
		var hdr := "Primary: %s · Secondary: %s · Energy: %d/100" % [
			String(s4s.weapon_def(s4s.primary_weapon).name),
			String(s4s.weapon_def(s4s.secondary_weapon).name) if s4s.secondary_weapon != "" else "None",
			int(roundf(s4s.weapon_energy))]
		_content.add_child(_mk_label(hdr, 12, Color(0.62, 1.0, 0.88)))
		var bsw := _styled_btn("Swap Primary / Secondary Weapon", Color(0.14, 0.24, 0.34), Color(1.0, 0.88, 0.50), 11)
		bsw.name = "S4WepSwap"
		bsw.pressed.connect(func() -> void:
			var r := s4s.swap_weapons()
			_status_msg = "Swapped primary to %s" % String(r.get("primary", "")) if bool(r.ok) else String(r.reason)
			_status_bad = not bool(r.ok)
			_render()
		)
		_content.add_child(bsw)
		for w in s4s.weapons():
			var wd: Dictionary = w
			var wid := String(wd.weapon_id)
			var owned := s4s.is_weapon_owned(wid)
			var is_pri := s4s.primary_weapon == wid
			var is_sec := s4s.secondary_weapon == wid
			var cmp := s4s.compare_weapons(s4s.primary_weapon, wid)
			var wrow := HBoxContainer.new()
			wrow.add_theme_constant_override("separation", 5)
			_content.add_child(wrow)
			var tag := " [PRIMARY]" if is_pri else (" [SECONDARY]" if is_sec else (" [OWNED]" if owned else ""))
			var wlbl := _wrap_label("%s (DMG %d, R %.0fm, DPS %+.0f, %s)%s" % [
				String(wd.name), int(wd.base_damage), float(wd.range), float(cmp.dps_delta),
				String(wd.attack_pattern), tag], 11,
				Color(0.52, 1.0, 0.84) if is_pri else (Color(0.82, 0.92, 1.0) if owned else Color(0.76, 0.80, 0.90)))
			wlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wrow.add_child(wlbl)
			var wid_cap := wid
			var wcost: Dictionary = wd.get("craft_cost", {})
			var wreq := String(wd.get("guardian_req", ""))
			if wreq != "":
				wcost = host.state.guardian4r.recipe_def(wid).get("cost", {})
			if not owned:
				_add_cost_info(wcost, "Sandbox Armory" if wreq == "" else "Sandbox Armory · Guardian technology")
				var bc := _styled_btn("Craft", Color(0.18, 0.16, 0.34), Color(0.88, 0.80, 1.0), 11)
				bc.name = "S4WepCraft_%s" % wid
				bc.pressed.connect(func() -> void:
					var r := s4s.craft_weapon(wid_cap, bag, locker)
					_status_msg = "Crafted %s!" % String(r.get("name", wid_cap)) if bool(r.ok) else _refusal(String(r.reason), wcost)
					_status_bad = not bool(r.ok)
					_render()
				)
				wrow.add_child(bc)
			else:
				if not is_pri:
					var bp := _styled_btn("Primary", Color(0.12, 0.34, 0.28), Color(0.55, 1.0, 0.84), 11)
					bp.name = "S4WepPri_%s" % wid
					bp.pressed.connect(func() -> void:
						s4s.equip_primary(wid_cap)
						_status_msg = "Equipped %s as Primary" % wid_cap
						_status_bad = false
						_render()
					)
					wrow.add_child(bp)
				if not is_sec and not is_pri:
					var bs := _styled_btn("Secondary", Color(0.12, 0.24, 0.34), Color(0.75, 0.94, 1.0), 11)
					bs.name = "S4WepSec_%s" % wid
					bs.pressed.connect(func() -> void:
						s4s.equip_secondary(wid_cap)
						_status_msg = "Equipped %s as Secondary" % wid_cap
						_status_bad = false
						_render()
					)
					wrow.add_child(bs)
				var bq := _styled_btn("Quickbar", Color(0.18, 0.22, 0.30), Color(1.0, 0.86, 0.50), 11)
				bq.name = "S4WepQb_%s" % wid
				bq.pressed.connect(func() -> void:
					s4s.set_quickbar_slot(1, wid_cap)
					_status_msg = "Assigned %s to Quickbar Slot 2" % wid_cap
					_status_bad = false
					_render()
				)
				wrow.add_child(bq)
	elif _s4s_tab == "loadouts":
		_content.add_child(_mk_label("LOADOUT PRESETS (3 CUSTOMIZABLE SETS · STRICT ITEM CONSERVATION)", 12, Color(1.0, 0.86, 0.48)))
		for i in SandboxState4S.LOADOUT_SLOTS:
			var ld: Dictionary = s4s.loadouts[i]
			var lrow := HBoxContainer.new()
			lrow.add_theme_constant_override("separation", 6)
			_content.add_child(lrow)
			var is_act := s4s.active_loadout == i
			var lbl := _wrap_label("#%d %s — Pri: %s · Sec: %s · Mods: %d%s" % [
				i + 1, String(ld.name), String(ld.primary),
				String(ld.secondary) if String(ld.secondary) != "" else "-",
				(ld.modules as Array).size(), " · ACTIVE" if is_act else ""], 11,
				Color(0.55, 1.0, 0.84) if is_act else Color(0.84, 0.90, 0.98))
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lrow.add_child(lbl)
			var icap := i
			var bsv := _styled_btn("Save Current", Color(0.10, 0.22, 0.34), Color(0.76, 0.94, 1.0), 11)
			bsv.name = "S4LdSave_%d" % i
			bsv.pressed.connect(func() -> void:
				var r := s4s.save_loadout(icap)
				_status_msg = "Saved Loadout #%d (%s)" % [icap + 1, String(r.loadout.name)] if bool(r.ok) else String(r.reason)
				_status_bad = not bool(r.ok)
				_render()
			)
			lrow.add_child(bsv)
			var bap := _styled_btn("Apply", Color(0.12, 0.34, 0.26), Color(0.55, 1.0, 0.80), 11)
			bap.name = "S4LdApply_%d" % i
			bap.pressed.connect(func() -> void:
				var r := s4s.apply_loadout(icap, bag, locker, false)
				_status_msg = "Applied Loadout #%d (%s)" % [icap + 1, String(r.get("name", ""))] if bool(r.ok) else String(r.reason)
				_status_bad = not bool(r.ok)
				_render()
			)
			lrow.add_child(bap)
	elif _s4s_tab == "companions":
		_content.add_child(_mk_label("SPECIES ACTIVE UTILITIES & PERSISTENT COMPANION CARGO", 12, Color(0.62, 1.0, 0.88)))
		var act_c: Dictionary = host.state.comp.active() if host.state.comp != null else {}
		var uid := String(act_c.get("unique_creature_id", "lumen_active"))
		var sid := String(act_c.get("species_id", "prism_crawler"))
		var udef := s4s.creature_utility_def(sid)
		_content.add_child(_mk_label("Active Companion: %s (%s) · Cargo %d/%d stacks" % [
			String(act_c.get("nickname", "Explorer Companion")), sid,
			s4s.companion_cargo_stacks(uid).size(), s4s.cargo_capacity(sid)], 12, Color(0.88, 0.94, 1.0)))
		var ab_row := HBoxContainer.new()
		ab_row.add_theme_constant_override("separation", 6)
		_content.add_child(ab_row)
		var bab := _styled_btn("Trigger Active Ability (%s)" % String(udef.get("name", "Sonar")), Color(0.14, 0.34, 0.34), Color(0.55, 1.0, 0.90), 11)
		bab.name = "S4CompAbil"
		bab.pressed.connect(func() -> void:
			var ppos: Vector3 = host.player.global_position if host.player else Vector3.ZERO
			var lyr: String = String(host.state.ug.current_layer) if host.state.ug else "surface"
			var cands: Array = host.exploration_ctl.ability_candidates(ppos, lyr) if host.get("exploration_ctl") else []
			var r := s4s.use_companion_ability(uid, sid, ppos, lyr, cands)
			var extra := ""
			if bool(r.ok) and host.get("exploration_ctl"):
				extra = host.exploration_ctl.on_companion_ability(String(r.effect), ppos, r.get("detected", []))
			_status_msg = ("Activated %s!%s" % [String(r.get("name", "")), extra]) if bool(r.ok) else String(r.reason)
			_status_bad = not bool(r.ok)
			_render()
		)
		ab_row.add_child(bab)
		for sp_id in (s4s.defs.get("creature_utilities", {}) as Dictionary):
			var d: Dictionary = (s4s.defs.get("creature_utilities", {}) as Dictionary)[sp_id]
			_content.add_child(_mk_label("  • %s — %s (Cargo: %d slots)" % [
				String(sp_id).replace("_", " ").capitalize(), String(d.desc), int(d.cargo_slots)], 11, Color(0.76, 0.88, 0.96)))
	elif _s4s_tab == "base":
		var tr := s4s.trophy_display_summary()
		_content.add_child(_mk_label("FUNCTIONAL BASE UTILITIES (%d PLACED) · TROPHIES: %d/3 · THEME: %s" % [
			s4s.placed_utilities.size(), int(tr.count), s4s.base_theme], 12, Color(1.0, 0.86, 0.50)))
		var th_row := HBoxContainer.new()
		th_row.add_theme_constant_override("separation", 4)
		_content.add_child(th_row)
		for th in s4s.base_themes():
			var thd: Dictionary = th
			var thid := String(thd.id)
			var bt := _styled_btn(String(thd.name), Color(0.14, 0.32, 0.36) if s4s.base_theme == thid else Color(0.08, 0.12, 0.20),
				Color(0.55, 1.0, 0.90) if s4s.base_theme == thid else Color(0.78, 0.86, 0.96), 10)
			bt.name = "S4Theme_%s" % thid
			var th_cap := thid
			bt.pressed.connect(func() -> void:
				s4s.set_base_theme(th_cap)
				_status_msg = "Base visual theme set to %s" % th_cap
				_status_bad = false
				_render()
			)
			th_row.add_child(bt)
		for u in s4s.base_utilities():
			var ud: Dictionary = u
			var util_id := String(ud.id)
			var urow := HBoxContainer.new()
			urow.add_theme_constant_override("separation", 6)
			_content.add_child(urow)
			var ulbl := _wrap_label("%s — %s" % [String(ud.name), String(ud.desc)], 11, Color(0.84, 0.92, 0.98))
			ulbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			urow.add_child(ulbl)
			var u_cap := util_id
			var ucost: Dictionary = ud.get("cost", {})
			var bp := _styled_btn("Build Here", Color(0.12, 0.30, 0.28), Color(0.55, 1.0, 0.86), 11)
			bp.name = "S4UtilPlace_%s" % util_id
			bp.pressed.connect(func() -> void:
				var ppos: Vector3 = host.player.global_position if host.player else Vector3.ZERO
				var lyr: String = String(host.state.ug.current_layer) if host.state.ug else "surface"
				# 4W-03B: the four stations get a checked spot in front; beacons keep their own rule.
				var r: Dictionary = host.utility_ctl.place(u_cap) if u_cap in UtilityController4S.PLACEABLE \
					else s4s.place_utility(u_cap, ppos, lyr, bag, locker)
				_status_msg = "Built %s!" % u_cap if bool(r.ok) else _refusal(String(r.reason), ucost)
				_status_bad = not bool(r.ok)
				_render()
			)
			urow.add_child(bp)
			_add_cost_info(ucost, "built in front of you · [U] dismantles with a full refund")
	elif _s4s_tab == "crafting":
		var ppos: Vector3 = host.player.global_position if host.player else Vector3.ZERO
		var lyr: String = String(host.state.ug.current_layer) if host.state.ug else "surface"
		var near_st := s4s.nearby_storages(ppos, lyr)
		_content.add_child(_mk_label("BATCH CRAFTING (1 / 5 / 10 / MAX) · NEARBY STORAGES IN 18m: %d · HISTORY: %d" % [
			near_st.size(), s4s.craft_history.size()], 12, Color(0.62, 1.0, 0.88)))
		for s in s4s.supplies():
			var sd: Dictionary = s
			var sid := String(sd.id)
			var max_q := s4s.max_craftable_supply(sid, bag, locker, near_st)
			var pinned := s4s.pinned_recipes.has(sid)
			var srow := HBoxContainer.new()
			srow.add_theme_constant_override("separation", 4)
			_content.add_child(srow)
			var slbl := _wrap_label("%s [Owned:%d · Max:%d] — %s" % [
				String(sd.name), bag.count(sid) + locker.count(sid), max_q, String(sd.desc)], 11, Color(0.86, 0.94, 1.0))
			slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			srow.add_child(slbl)
			var sid_cap := sid
			for q: int in [1, 5, 10]:
				var bq := _styled_btn("x%d" % q, Color(0.12, 0.28, 0.30), Color(0.62, 1.0, 0.90), 10)
				bq.name = "S4Craft_%s_%d" % [sid, q]
				var q_cap: int = q
				bq.pressed.connect(func() -> void:
					var r := s4s.craft_batch_supply(sid_cap, q_cap, bag, locker, near_st)
					_status_msg = "Crafted %dx %s!" % [q_cap, String(r.get("name", sid_cap))] if bool(r.ok) else String(r.reason)
					_status_bad = not bool(r.ok)
					_render()
				)
				srow.add_child(bq)
			var bpin := _styled_btn("Unpin" if pinned else "Pin", Color(0.24, 0.20, 0.12) if pinned else Color(0.12, 0.16, 0.26), Color(1.0, 0.88, 0.50), 10)
			bpin.name = "S4Pin_%s" % sid
			bpin.pressed.connect(func() -> void:
				if s4s.pinned_recipes.has(sid_cap):
					s4s.unpin_recipe(sid_cap)
				else:
					s4s.pin_recipe(sid_cap)
				_render()
			)
			srow.add_child(bpin)
			_add_cost_info(sd.get("cost", {}), "Sandbox Armory or Workbench [O] > Survival", near_st)
		_content.add_child(HSeparator.new())
		_content.add_child(_mk_label("EXPEDITION PREPARATION PROFILES (ADVISORY CHECKLIST)", 12, Color(1.0, 0.86, 0.50)))
		for pr in s4s.expedition_profiles():
			var pid := String((pr as Dictionary).id)
			var rd := s4s.check_expedition_readiness(pid, bag, locker)
			_content.add_child(_mk_label("  • %s: %d/%d Ready — %s" % [
				String(rd.name), int(rd.passed), int(rd.total), String(rd.hazards)], 11,
				Color(0.55, 1.0, 0.80) if int(rd.passed) == int(rd.total) else Color(0.86, 0.84, 0.72)))


func _collect_btns(n: Node, out: Dictionary) -> void:
	if n is Button and n.visible:
		var b := n as Button
		var r := b.get_global_rect()
		out[b.name] = [r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5, b.disabled]
	for ch in n.get_children():
		_collect_btns(ch, out)
