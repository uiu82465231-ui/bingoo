class_name FieldJournalPanelS10
extends CanvasLayer
## Sprint 10 Cozy Field Journal ([F1]): an oak frame with a parchment board in the Canopy look (CanopyUi). Four tabs: Megafauna,
## Wildlife, Flora & Geology (JournalS10 catalog: locked entries show "???" and a habitat hint; scanned ones their name,
## description, size / habitat / habits, tips, drops and scan count) and Planet Loop (the 8 + 8 circumnavigation bands, the
## Antipodal Waystone and the completion badge).
## A blocking modal (owner `field_journal`): creatures and combat freeze (ModalFreeze), keyboard focus goes to the first tab
## (UiFocus via ForestLanding._active_modal_root), and [Esc] / [F1] / X close it: one layer, never the Esc menu underneath.
## Controls are named for QA: `JournalTab_<tab>`, `JournalClose`, `JournalEntry_<id>`, `JournalLoopX_<n>`, `JournalLoopZ_<n>`.

const OWNER := &"field_journal"
const TAB_LOOP := "loop"
const TABS := ["megafauna", "wildlife", "flora_geology", "loop"]
const TAB_NAMES := {"megafauna": "Megafauna", "wildlife": "Wildlife", "flora_geology": "Flora & Geology", "loop": "Planet Loop"}

var host
var tab := "megafauna"
var buttons: Dictionary = {}       # name -> Button
var opens := 0
var _open := false
var _frame: PanelContainer
var _title: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _footer: Label


func setup(p_host) -> void:
	host = p_host
	name = "FieldJournalPanel"
	layer = 50
	visible = false
	_build()
	CanopyUi.install(self)


func journal() -> JournalS10:
	return host.state.journal10 if host != null and host.state != null else null


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _honey(b: Button, selected := false) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		var box: StyleBoxFlat = CanopyUi.button_box(st)
		if selected and st != "disabled":
			box = CanopyUi.pixel_box(CanopyUi.WOOD_HI, CanopyUi.GLOW, 3, CanopyUi.WOOD_DARK)
		box.set_content_margin_all(6.0)
		b.add_theme_stylebox_override(st, box)
	var fg := CanopyUi.PARCH if selected else CanopyUi.INK_TEXT
	b.add_theme_font_size_override("font_size", 13)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fg)
	CanopyUi.focus(b)


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "JournalBackdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(CanopyUi.WOOD_DARK.darkened(0.4), 0.55)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	_frame = PanelContainer.new()
	_frame.name = "JournalFrame"
	var fbox := CanopyUi.frame_box(1.0)
	fbox.set_content_margin_all(10.0)
	_frame.add_theme_stylebox_override("panel", fbox)
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_frame.add_child(v)
	var banner := PanelContainer.new()
	banner.name = "JournalBanner"
	var bbox := CanopyUi.pixel_box(CanopyUi.WOOD_HI, CanopyUi.WOOD_DARK, 3)
	bbox.set_content_margin_all(6.0)
	banner.add_theme_stylebox_override("panel", bbox)
	v.add_child(banner)
	var hb := HBoxContainer.new()
	banner.add_child(hb)
	_title = _label("FIELD JOURNAL", 18, CanopyUi.PARCH)
	_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title.add_theme_color_override("font_outline_color", CanopyUi.WOOD_DARK)
	_title.add_theme_constant_override("outline_size", 5)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hb.add_child(_title)
	var close_btn := Button.new()
	close_btn.name = "JournalClose"
	close_btn.text = "X"
	close_btn.tooltip_text = "Close [Esc]"
	close_btn.custom_minimum_size = Vector2(32, 28)
	_honey(close_btn)
	close_btn.pressed.connect(func() -> void: close("close_button"))
	hb.add_child(close_btn)
	buttons["JournalClose"] = close_btn
	var tabs := HBoxContainer.new()
	tabs.name = "JournalTabs"
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)
	for t: String in TABS:
		var b := Button.new()
		b.name = "JournalTab_%s" % t
		b.text = String(TAB_NAMES[t])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: set_tab(t))
		tabs.add_child(b)
		buttons[b.name] = b
	var board := PanelContainer.new()
	board.name = "JournalBoard"
	var cbox := CanopyUi.card_box()
	cbox.set_content_margin_all(8.0)
	board.add_theme_stylebox_override("panel", cbox)
	v.add_child(board)
	_scroll = ScrollContainer.new()
	_scroll.name = "JournalScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(0, 300)
	board.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	_footer = _label("", 12, CanopyUi.PARCH)
	v.add_child(_footer)


func _layout() -> void:
	var vp: Vector2 = host.get_viewport().get_visible_rect().size if host != null else Vector2(1280, 720)
	var w := clampf(vp.x - 40.0, 520.0, 820.0)
	_scroll.custom_minimum_size = Vector2(0, clampf(vp.y * 0.5, 180.0, 380.0))
	_frame.size = Vector2(w, 0)
	_frame.position = Vector2((vp.x - w) * 0.5, maxf(12.0, vp.y * 0.07))


func is_open() -> bool:
	return _open and visible


func open(p_tab := "") -> void:
	if p_tab != "" and p_tab in TABS:
		tab = p_tab
	visible = true
	_open = true
	opens += 1
	if host and host.has_method("acquire_modal"):
		host.acquire_modal(OWNER)
	refresh()
	_layout()


func close(_why := "api") -> void:
	if not visible:
		return
	visible = false
	_open = false
	if host and host.has_method("release_modal"):
		host.release_modal(OWNER)


func toggle() -> void:
	if is_open():
		close("toggle")
	else:
		open()


func set_tab(t: String) -> void:
	if not (t in TABS):
		return
	tab = t
	refresh()
	var b: Button = buttons.get("JournalTab_%s" % t)
	if b != null and is_open() and b.is_visible_in_tree():
		b.grab_focus()


## [Esc] / [F1] close the journal (one layer); every other key is the journal's while it is open.
func handle_input(pressed: Callable) -> bool:
	if not is_open():
		return false
	if pressed.call(&"star_map_close") or pressed.call(&"toggle_field_journal"):
		close("esc")
	return true


func _item_name(iid: String) -> String:
	if host != null and host.get("_db") != null:
		return String(host._db.item(iid).get("name", iid.replace("_", " ").capitalize()))
	return iid


func refresh() -> void:
	var j := journal()
	for t: String in TABS:
		var b: Button = buttons.get("JournalTab_%s" % t)
		if b != null:
			var label := String(TAB_NAMES[t])
			if j != null and t != TAB_LOOP:
				var pr := j.category_progress(t)
				label = "%s %d/%d" % [label, pr[0], pr[1]]
			b.text = label
			_honey(b, t == tab)
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if j == null:
		return
	if tab == TAB_LOOP:
		_render_loop(j)
	else:
		for e: Dictionary in JournalS10.entries_in(tab):
			_render_entry(j, e)
	_footer.text = "[F1] / [Esc] close · [`] Scan Pulse · Survey points %d · %d of %d entries" % [j.survey_points(), j.scanned.size(), JournalS10.catalog().size()]


func _card(nm: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.name = nm
	var box := CanopyUi.card_box(true)
	box.set_content_margin_all(6.0)
	card.add_theme_stylebox_override("panel", box)
	_list.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 2)
	card.add_child(cv)
	return cv


func _render_entry(j: JournalS10, e: Dictionary) -> void:
	var id := String(e.id)
	var cv := _card("JournalEntry_%s" % id)
	if not j.is_scanned(id):
		cv.add_child(_label("???", 15, CanopyUi.INK_MUTED))
		cv.add_child(_label("Unknown %s · seen around: %s" % [String(JournalS10.CATEGORY_NAMES.get(String(e.cat), "")).to_lower(), String(e.habitat)], 12, CanopyUi.INK_MUTED))
		cv.add_child(_label("Get close and use the Scan Pulse [`] to record it.", 11, CanopyUi.INK_MUTED))
		return
	cv.add_child(_label("%s   · scanned x%d" % [String(e.name), j.scan_count(id)], 15, CanopyUi.HONEY_DARK))
	cv.add_child(_label(String(e.desc), 12, CanopyUi.INK_TEXT))
	var facts := PackedStringArray()
	if String(e.size) != "":
		facts.append("Size: %s" % String(e.size))
	facts.append("Habitat: %s" % String(e.habitat))
	if String(e.temper) != "":
		facts.append("Temperament: %s" % String(e.temper))
	cv.add_child(_label(" · ".join(facts), 12, CanopyUi.INK_TEXT))
	if String(e.tips) != "":
		cv.add_child(_label(String(e.tips), 12, CanopyUi.INK_MUTED))
	var drops := PackedStringArray()
	for d in e.drops:
		drops.append("%s x%d" % [_item_name(String((d as Array)[0])), int((d as Array)[1])])
	cv.add_child(_label("Drops: %s" % (", ".join(drops) if not drops.is_empty() else "none (watch only)"), 12, CanopyUi.SAGE.darkened(0.25)))


func _band_row(nm: String, mask: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = nm
	row.add_theme_constant_override("separation", 4)
	for i in JournalS10.SECTORS:
		var cell := ColorRect.new()
		cell.name = "%s_%d" % [nm, i]
		cell.custom_minimum_size = Vector2(34, 18)
		var on := (mask & (1 << i)) != 0
		cell.color = CanopyUi.GLOW if on else Color(CanopyUi.SLOT_EDGE, 0.45)
		if i == 0:
			cell.color = cell.color.lerp(CanopyUi.SAGE, 0.45)
		elif i == JournalS10.ANTIPODE_SECTOR:
			cell.color = cell.color.lerp(CanopyUi.BERRY, 0.35)
		cell.tooltip_text = "Band %d%s" % [i, " (landing)" if i == 0 else (" (far side)" if i == JournalS10.ANTIPODE_SECTOR else "")]
		row.add_child(cell)
	return row


func _render_loop(j: JournalS10) -> void:
	var cv := _card("JournalLoopCard")
	cv.add_child(_label("PLANET LOOP", 15, CanopyUi.HONEY_DARK))
	cv.add_child(_label("The planet wraps around: walk far enough east, west, north or south and you come back to the landing. Each axis is split into %d bands of %d m; band 0 is the landing, band %d the far side." % [JournalS10.SECTORS, int(JournalS10.SECTOR_M), JournalS10.ANTIPODE_SECTOR], 12, CanopyUi.INK_TEXT))
	cv.add_child(_label("East-west loop: %d / %d bands" % [JournalS10.bit_count(j.sectors_x), JournalS10.SECTORS], 12, CanopyUi.INK_TEXT))
	cv.add_child(_band_row("JournalLoopX", j.sectors_x))
	cv.add_child(_label("North-south loop: %d / %d bands" % [JournalS10.bit_count(j.sectors_z), JournalS10.SECTORS], 12, CanopyUi.INK_TEXT))
	cv.add_child(_band_row("JournalLoopZ", j.sectors_z))
	var ant := "Antipodal Waystone: reached" if j.antipode_reached else "Antipodal Waystone: not yet found (far side of the planet, band %d / %d)" % [JournalS10.ANTIPODE_SECTOR, JournalS10.ANTIPODE_SECTOR]
	cv.add_child(_label(ant, 13, CanopyUi.HONEY_DARK if j.antipode_reached else CanopyUi.INK_MUTED))
	var badge := _card("JournalLoopBadge")
	if j.circumnav_complete:
		badge.add_child(_label("CIRCUMNAVIGATOR · You walked all the way around the planet and came home.", 14, CanopyUi.HONEY_DARK))
	else:
		badge.add_child(_label("Visit every band along one axis, then return to the landing band to earn the Circumnavigator badge.", 12, CanopyUi.INK_MUTED))


## Screen centres of the buttons (QA clicks them).
func button_points() -> Dictionary:
	var out := {}
	if not is_open():
		return out
	for k in buttons:
		var b: Button = buttons[k]
		if is_instance_valid(b) and b.is_visible_in_tree():
			var r := b.get_global_rect()
			out[k] = [r.get_center().x, r.get_center().y, not b.disabled]
	return out
