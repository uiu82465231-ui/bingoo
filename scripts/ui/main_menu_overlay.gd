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
var screen := "main"            # main | new_game | save | settings | story | controls | credits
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

# New Game Setup fields
var _ng_player := "Explorer"
var _ng_world := "Verdant Moon"
var _ng_seed := "4201"
var _ng_diff := "standard"
var _save_json_box: TextEdit


func setup(p_host) -> void:
	host = p_host
	layer = 40
	settings = SettingsState.new()
	settings.load_saved()
	settings.apply_to_engine()
	_build_ui()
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
	_tip_panel.offset_top = -106
	_tip_panel.offset_bottom = -68
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.08, 0.14, 0.90), Color(1.0, 0.78, 0.36, 0.85)))
	_tip_panel.visible = false
	root.add_child(_tip_panel)
	_tip_label = _mk_label("", 12, Color(1.0, 0.92, 0.72))
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_panel.add_child(_tip_label)

	# Modal Backdrop + Centered Menu Card
	_backdrop = ColorRect.new()
	_backdrop.name = "MenuBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.015, 0.025, 0.055, 0.76)
	_backdrop.visible = false
	root.add_child(_backdrop)

	_card = PanelContainer.new()
	_card.name = "MenuCard"
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = -350
	_card.offset_right = 350
	_card.offset_top = -255
	_card.offset_bottom = 255
	_card.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.05, 0.10, 0.96), Color(0.40, 0.94, 0.86, 0.92)))
	_card.visible = false
	root.add_child(_card)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_card.add_child(sc)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	sc.add_child(_content)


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
	if host and host.player:
		host.player.movement_locked = true
	_render()


func close() -> void:
	is_open = false
	_backdrop.visible = false
	_card.visible = false
	if host and host.player and not host.dying:
		host.player.movement_locked = false


func tick(_delta: float) -> void:
	if host == null or host.state == null or host.state.exp4q == null:
		return
	var eq: ExperienceState = host.state.exp4q
	var op := eq.current_opening_prompt()
	var show_banner: bool = not is_open and not op.is_empty() and (host.phase4j_ui == null or not host.phase4j_ui.is_open()) and (host.phase2b == null or not host.phase2b.map_open)
	_banner_panel.visible = show_banner
	if show_banner:
		_banner_title.text = "STARLiT · %s (%d/%d)" % [String(op.title), eq.opening_step + 1, ExperienceState.OPENING_STEPS.size()]
		_banner_body.text = String(op.hint)
	var tip := eq.active_tip()
	_tip_panel.visible = not is_open and tip != ""
	if _tip_panel.visible:
		_tip_label.text = tip


func _clear() -> void:
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()


func _render() -> void:
	_clear()
	_content.add_child(_mk_label("STARLiT · VERDANT MOON", 20, Color(0.55, 1.0, 0.90)))
	var sub := "Phase 4Q · First Planet Completion · Difficulty: %s" % (String(host.state.p2.difficulty).capitalize() if host and host.state and host.state.p2 else "Standard")
	_content.add_child(_mk_label(sub, 12, Color(0.68, 0.84, 0.96)))
	if _status_msg != "":
		_content.add_child(_mk_label(_status_msg, 12, Color(1.0, 0.55, 0.50) if _status_bad else Color(0.50, 1.0, 0.74)))
	_content.add_child(HSeparator.new())
	match screen:
		"main":
			_render_main()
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


func _render_main() -> void:
	var has_save: bool = host != null and host.saver != null and host.saver.has_save()
	var b_cont := _styled_btn("Continue Adventure" if has_save else "Resume Exploration", Color(0.10, 0.30, 0.34), Color(0.55, 1.0, 0.88), 14)
	b_cont.name = "Menu_continue"
	b_cont.pressed.connect(func() -> void: close())
	_content.add_child(b_cont)

	_add_nav("New Game Setup", "Menu_new_game", "new_game")
	_add_nav("Load / Export / Import Save", "Menu_save", "save")
	_add_nav("First Planet Story & Completion (7 Chapters)", "Menu_story", "story")
	_add_nav("Settings (Graphics, Audio & Accessibility)", "Menu_settings", "settings")
	_add_nav("Controls Reference", "Menu_controls", "controls")
	_add_nav("Credits", "Menu_credits", "credits")

	if not OS.has_feature("web"):
		var bq := _styled_btn("Quit to Desktop", Color(0.26, 0.10, 0.14), Color(1.0, 0.72, 0.72), 13)
		bq.name = "Menu_quit"
		bq.pressed.connect(func() -> void: get_tree().quit(0))
		_content.add_child(bq)


func _render_new_game() -> void:
	_content.add_child(_mk_label("NEW GAME SETUP", 15, Color(1.0, 0.82, 0.44)))
	_add_field("Explorer Name:", _ng_player, func(t: String) -> void: _ng_player = t)
	_add_field("World Name:", _ng_world, func(t: String) -> void: _ng_world = t)
	_add_field("World Seed (integer):", _ng_seed, func(t: String) -> void: _ng_seed = t)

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
	host.new_game(true, _ng_diff)
	if host.state and host.state.exp4q:
		host.state.exp4q.player_name = _ng_player.strip_edges() if _ng_player.strip_edges() != "" else "Explorer"
		host.state.exp4q.world_name = _ng_world.strip_edges() if _ng_world.strip_edges() != "" else "Verdant Moon"
		var seed_val := int(_ng_seed) if _ng_seed.is_valid_int() else 4201
		host.state.exp4q.world_seed = seed_val
		if host.state.frontier:
			host.state.frontier.world_seed = seed_val
		if host.state.planet:
			host.state.planet.world_seed = seed_val
		host.saver.save(host.state, false, true)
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
	_save_json_box.placeholder_text = "Click 'Export Save JSON' to inspect/copy, or paste a valid SaveV1-V3 JSON here and click 'Import Save JSON'."
	_content.add_child(_save_json_box)

	var bi := _styled_btn("Import & Validate Save JSON", Color(0.16, 0.30, 0.20), Color(0.60, 1.0, 0.80), 12)
	bi.name = "Menu_import_json"
	bi.pressed.connect(func() -> void:
		if host and host.saver and _save_json_box:
			var fresh := GameState1B.new(host._db)
			var st: SaveService.Status = host.saver.import_json(_save_json_box.text, fresh)
			if st == SaveService.Status.OK:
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
	_add_toggle("VSync", settings.vsync, "Menu_set_vsync", func(v: bool) -> void: settings.vsync = v)
	_add_toggle("Pixel Crisp Filter", settings.pixel_filter, "Menu_set_pixel", func(v: bool) -> void: settings.pixel_filter = v)
	_add_toggle("Screen Shake", settings.screen_shake, "Menu_set_shake", func(v: bool) -> void: settings.screen_shake = v)
	_add_toggle("Reduced Flash", settings.reduced_flash, "Menu_set_flash", func(v: bool) -> void: settings.reduced_flash = v)
	_add_toggle("Damage Numbers", settings.damage_numbers, "Menu_set_dmgnum", func(v: bool) -> void: settings.damage_numbers = v)
	_add_toggle("Shape + Color Target Indicators", settings.shape_indicators, "Menu_set_shapes", func(v: bool) -> void: settings.shape_indicators = v)

	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 6)
	_content.add_child(arow)
	arow.add_child(_mk_label("Master Vol: %d%%" % settings.master_vol, 13, Color(0.88, 0.94, 1.0)))
	var bm := _styled_btn("-10%", Color(0.10, 0.16, 0.26), Color(0.8, 0.9, 1.0), 12)
	bm.name = "Menu_vol_down"
	bm.pressed.connect(func() -> void:
		settings.master_vol = maxi(0, settings.master_vol - 10)
		settings.apply_to_engine()
		settings.save()
		_render()
	)
	arow.add_child(bm)
	var bp := _styled_btn("+10%", Color(0.10, 0.16, 0.26), Color(0.8, 0.9, 1.0), 12)
	bp.name = "Menu_vol_up"
	bp.pressed.connect(func() -> void:
		settings.master_vol = mini(100, settings.master_vol + 10)
		settings.apply_to_engine()
		settings.save()
		_render()
	)
	arow.add_child(bp)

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


func _render_credits() -> void:
	_content.add_child(_mk_label("CREDITS", 15, Color(0.55, 0.96, 1.0)))
	_content.add_child(_mk_label("STARLiT — Open-World Sci-Fi Survival, Factory Automation & Modular Spaceship Adventure", 13, Color(0.92, 0.96, 1.0)))
	_content.add_child(_mk_label("Engine: Godot 4.7.2-stable (GL Compatibility / Jolt Physics) · Semi-Pixel HD-2D Art Pipeline", 12, Color(0.75, 0.86, 0.96)))
	_content.add_child(_mk_label("Phases 1A–4Q: Verdant Moon First Planet Complete Edition", 12, Color(0.60, 0.96, 0.86)))
	_add_back()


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
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_stylebox_override("normal", _panel_style(bg, fg.darkened(0.35)))
	b.add_theme_stylebox_override("hover", _panel_style(bg.lightened(0.12), fg))
	return b


func _mk_label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(8)
	return sb


func debug() -> Dictionary:
	var btns := {}
	if is_open:
		_collect_btns(_content, btns)
	elif _menu_btn != null and _menu_btn.visible:
		var r := _menu_btn.get_global_rect()
		btns[_menu_btn.name] = [r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5, _menu_btn.disabled]
	var eq: ExperienceState = host.state.exp4q if host and host.state else null
	var sum := eq.completion_summary() if eq != null else {}
	return {
		"menu_open": is_open,
		"screen": screen,
		"opening_step": eq.opening_step if eq != null else 0,
		"opening_done": eq.opening_done if eq != null else false,
		"active_tip": eq.active_tip() if eq != null else "",
		"chapters_done": int(sum.get("chapters_done", 0)),
		"planet_complete": bool(sum.get("planet_complete", false)),
		"difficulty": String(host.state.p2.difficulty) if host and host.state and host.state.p2 else "standard",
		"settings": settings.to_dict() if settings != null else {},
		"buttons": btns,
	}


func _collect_btns(n: Node, out: Dictionary) -> void:
	if n is Button and n.visible:
		var b := n as Button
		var r := b.get_global_rect()
		out[b.name] = [r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5, b.disabled]
	for ch in n.get_children():
		_collect_btns(ch, out)
