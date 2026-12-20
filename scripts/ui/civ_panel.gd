class_name CivPanel
extends CanvasLayer
## Phase 4O window with tabs (modal, Esc closes, clicks never reach the world):
##   Journal  [F2] quests by category with status, objectives + progress, rewards;
##            Track / Abandon / Claim (quests without a giver are claimed here).
##   Factions [F4] the four peoples: standing bar, tier, price effect, home, rivals.
##   Atlas    settlements and dungeon gates: discovered or not, where, who.
##   Defense  (filled by the base-defense controller when present).
## Also owns the HUD tracker panel under the minimap: Star Credits, progression stage
## and the tracked quest's next objective.

const TABS := ["journal", "factions", "atlas", "defense"]
const TAB_NAMES := {"journal": "Journal [F2]", "factions": "Factions [F4]", "atlas": "Atlas", "defense": "Defense"}
const STATUS_COL := {"AVAILABLE": Color(0.9, 0.9, 0.6), "ACCEPTED": Color(0.7, 0.85, 1.0), "IN_PROGRESS": Color(0.6, 0.9, 1.0),
	"COMPLETED": Color(0.5, 1.0, 0.6), "CLAIMED": Color(0.55, 0.6, 0.65), "FAILED": Color(1.0, 0.5, 0.45), "LOCKED": Color(0.58, 0.6, 0.68)}

var host   # ForestLanding
var cdb: CivDB
var tab := ""
var selected_qid := ""
var category := "main"
var msg := ""
var buttons: Dictionary = {}
## Extra tab content providers: tab id -> Callable(VBoxContainer) (Defense registers one).
var providers: Dictionary = {}

var _frame: PanelContainer
var _tabs: HBoxContainer
var _title: Label
var _left: VBoxContainer
var _right: VBoxContainer
var _msg: Label
var tracker: PanelContainer
var _tracker_label: RichTextLabel
## Sprint 11: the tracker can collapse to its first line (Star Credits + stage) with its own [-] / [+] button or the Explore HUD.
var tracker_collapsed := false
var tracker_toggle: Button
var emblems_shown := 0


func setup(p_host) -> void:
	host = p_host
	cdb = CivDB.load_default()
	layer = 18
	visible = false
	_build()
	_build_tracker()
	CanopyUi.install(self)


func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return CanopyUi.apply(sb)


func _build() -> void:
	var full := Control.new()
	full.set_anchors_preset(Control.PRESET_FULL_RECT)
	full.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(full)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.4)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	full.add_child(dim)
	_frame = PanelContainer.new()
	_frame.name = "CivFrame"
	_frame.add_theme_stylebox_override("panel", _style(Color(0.05, 0.06, 0.1, 0.97), Color(0.45, 0.7, 0.85)))
	full.add_child(_frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_frame.add_child(v)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	v.add_child(_tabs)
	for tid in TABS:
		var b := Button.new()
		b.name = "Tab_%s" % tid
		b.text = TAB_NAMES[tid]
		b.toggle_mode = true
		b.pressed.connect(func() -> void: tab = tid; msg = ""; refresh())
		_tabs.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.add_child(sp)
	var close_b := Button.new()
	close_b.name = "Close"
	close_b.text = "Close [Esc]"
	close_b.pressed.connect(close)
	_tabs.add_child(close_b)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	v.add_child(_title)
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	var ls := ScrollContainer.new()
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ls.size_flags_stretch_ratio = 0.9
	h.add_child(ls)
	_left = VBoxContainer.new()
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ls.add_child(_left)
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.size_flags_stretch_ratio = 1.1
	h.add_child(rs)
	_right = VBoxContainer.new()
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.add_child(_right)
	_msg = Label.new()
	_msg.add_theme_color_override("font_color", Color(1.0, 0.82, 0.5))
	v.add_child(_msg)
	get_viewport().size_changed.connect(_layout)


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var w := minf(clampf(vs.x * 0.8, 600.0, 1180.0), vs.x - 16.0)
	var h := minf(clampf(vs.y * 0.82, 420.0, 760.0), vs.y - 16.0)
	_frame.custom_minimum_size = Vector2(w, h)
	_frame.size = Vector2(w, h)
	_frame.position = Vector2((vs.x - w) * 0.5, (vs.y - h) * 0.5)


func _build_tracker() -> void:
	tracker = PanelContainer.new()
	tracker.name = "QuestTracker"
	tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tracker.size_flags_horizontal = Control.SIZE_SHRINK_END
	tracker.custom_minimum_size = Vector2(230, 0)
	var mp: Control = host.hud.find_child("MinimapPanel", true, false) if host.hud else null
	if mp != null:
		var sb = mp.get_theme_stylebox("panel")
		if sb:
			tracker.add_theme_stylebox_override("panel", sb)
		mp.get_parent().add_child(tracker)
	else:
		add_child(tracker)
	_tracker_label = RichTextLabel.new()
	_tracker_label.bbcode_enabled = true
	_tracker_label.fit_content = true
	_tracker_label.scroll_active = false
	_tracker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker_label.custom_minimum_size = Vector2(230, 0)
	_tracker_label.add_theme_font_size_override("normal_font_size", 12)
	_tracker_label.add_theme_font_size_override("bold_font_size", 12)
	var tv := HBoxContainer.new()
	tv.name = "TrackerRow"
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tracker.add_child(tv)
	_tracker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(_tracker_label)
	tracker_toggle = Button.new()
	tracker_toggle.name = "QuestTrackerToggle"
	tracker_toggle.text = "-"
	tracker_toggle.tooltip_text = "Collapse / expand the quest tracker"
	tracker_toggle.focus_mode = Control.FOCUS_NONE   # never takes Space / Enter from gameplay
	tracker_toggle.flat = true
	tracker_toggle.custom_minimum_size = Vector2(18, 18)
	tracker_toggle.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tracker_toggle.add_theme_font_size_override("font_size", 12)
	tracker_toggle.pressed.connect(func() -> void:
		set_tracker_collapsed(not tracker_collapsed)
		if host != null and host.get("menu_ui") != null and host.menu_ui.settings != null:
			host.menu_ui.settings.quest_tracker_collapsed = tracker_collapsed
			host.menu_ui.settings.save())
	tv.add_child(tracker_toggle)


func set_tracker_collapsed(on: bool) -> void:
	tracker_collapsed = on
	if tracker_toggle != null:
		tracker_toggle.text = "+" if on else "-"
	if _tracker_label != null and tracker != null and tracker.visible:
		_tracker_label.text = shown_tracker_text()


## What the tracker shows: the full text, or only its first line while collapsed.
func shown_tracker_text() -> String:
	var txt := tracker_text()
	if tracker_collapsed:
		return txt.get_slice("\n", 0)
	return txt


func tracker_text() -> String:
	var q: QuestState = host.state.quests
	var lines: Array = ["[b][color=#ffd76a]%d Star Credits[/color][/b]  ·  %s" % [host.state.market.credits, String(q.progression_stage().get("name", ""))]]
	var qid := q.tracked
	if qid != "" and q.is_active(qid):
		var qd := cdb.quest(qid)
		var prog := q.progress(qid)
		lines.append("[color=#8fe0ff]%s[/color]" % String(qd.name))
		for i in qd.objectives.size():
			var o: Dictionary = qd.objectives[i]
			var done := int(prog[i]) >= int(o.count)
			lines.append("%s %s%s" % ["[color=#7fe6a0]✓[/color]" if done else "•", String(o.text),
				"" if int(o.count) <= 1 else " (%d/%d)" % [int(prog[i]), int(o.count)]])
		if q.status(qid) == QuestState.COMPLETED and String(qd.giver) != "":
			lines.append("[color=#7fe6a0]Turn in: %s[/color]" % String(cdb.npc(String(qd.giver)).name))
	return "\n".join(lines)


func tick(_delta: float) -> void:
	if tracker == null:
		return
	var show: bool = host.state.planet_id == Phase2BState.HOME and not host.state.habitat.enabled and not visible
	tracker.visible = show
	if show:
		var txt := shown_tracker_text()
		if _tracker_label.text != txt:
			_tracker_label.text = txt
	if visible:
		_title_refresh()


func is_open() -> bool:
	return visible and tab != ""


func open_tab(t: String) -> void:
	if visible and tab == t:
		close()
		return
	if host.phase4j_ui and host.phase4j_ui.is_open():
		host.phase4j_ui.close()
	if host.outpost_ctl and host.outpost_ctl.build_mode:
		host.outpost_ctl.exit_build_mode()
	tab = t
	visible = true
	msg = ""
	if selected_qid == "":
		selected_qid = host.state.quests.tracked
	if host and host.has_method("acquire_modal"):
		host.acquire_modal(&"civ_ui")
	else:
		host.player.ui_modal_open = true
		host.player.clear_orders()
	_layout()
	refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	tab = ""
	if host and host.has_method("release_modal"):
		host.release_modal(&"civ_ui")
	else:
		host.player.ui_modal_open = false
		host.player._shoot_needs_release = true


func handle_input(pressed: Callable) -> bool:
	if pressed.call(&"toggle_journal"):
		open_tab("journal")
		return true
	if pressed.call(&"toggle_factions"):
		open_tab("factions")
		return true
	if is_open():
		# The other window keys switch windows (one modal at a time).
		for k in [&"toggle_inventory", &"toggle_crafting", &"toggle_codex", &"toggle_companions", &"toggle_industry", &"toggle_map"]:
			if pressed.call(k):
				close()
				return false
		if pressed.call(&"star_map_close"):
			close()
		return true
	return false


func _clear(box: VBoxContainer) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _label(box: Control, text: String, col := Color(0.86, 0.9, 0.95), size := 14) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	return l


func _btn(box: Control, name: String, text: String, cb: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.name = name
	b.text = text
	b.disabled = not enabled
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = false
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	box.add_child(b)
	buttons[name] = b
	return b


func _title_refresh() -> void:
	for c in _tabs.get_children():
		if c is Button and String(c.name).begins_with("Tab_"):
			(c as Button).button_pressed = String(c.name) == "Tab_%s" % tab


func refresh() -> void:
	if not visible:
		return
	if host != null and host.has_method("sync_ui_focus"):
		host.call_deferred("sync_ui_focus")   # 4W-05D D3: rebuilt buttons freed the focused one
	_clear(_left)
	_clear(_right)
	buttons.clear()
	_title_refresh()
	_msg.text = msg
	match tab:
		"journal":
			_journal()
		"factions":
			_factions()
		"atlas":
			_atlas()
		"defense":
			_title.text = "Base Defense"
			if providers.has("defense"):
				(providers.defense as Callable).call(_left, _right)
			else:
				_label(_left, "Build defenses in Build Mode [B]. Raids begin after the Silent Archive.")


# --- Journal ------------------------------------------------------------------------

func _journal() -> void:
	var q: QuestState = host.state.quests
	var c := q.counts()
	_title.text = "Quest Journal — step %d of 12 · %s · %d active, %d done" % [q.main_step(), String(q.progression_stage().get("name", "")),
		int(c.get("ACCEPTED", 0)) + int(c.get("IN_PROGRESS", 0)) + int(c.get("COMPLETED", 0)), int(c.get("CLAIMED", 0))]
	var cats := HBoxContainer.new()
	_left.add_child(cats)
	for cat in ["main", "faction", "repeatable", "exploration"]:
		var b := Button.new()
		b.name = "Cat_%s" % cat
		b.text = cat.capitalize()
		b.toggle_mode = true
		b.button_pressed = cat == category
		b.pressed.connect(func() -> void: category = cat; refresh())
		cats.add_child(b)
		buttons["Cat_%s" % cat] = b
	var ids := q.ids_in(category)
	if category == "main":
		ids.sort_custom(func(a, b) -> bool: return int(cdb.quest(a).step) < int(cdb.quest(b).step))
	for qid in ids:
		var st := q.status(qid)
		if st == QuestState.LOCKED and category != "main":
			continue
		var label := "%s  [%s]" % [String(cdb.quest(qid).name), "AVAILABLE AGAIN" if q.can_repeat(qid) else st.replace("_", " ")]
		if st == QuestState.LOCKED:
			label = "%d. ???  [LOCKED]" % int(cdb.quest(qid).step)
		elif category == "main":
			label = "%d. %s" % [int(cdb.quest(qid).step), label]
		var b := _btn(_left, "Q_%s" % qid, label, func() -> void: selected_qid = qid; refresh())
		b.add_theme_color_override("font_color", STATUS_COL.get(st, Color.WHITE))
	if selected_qid != "" and not cdb.quest(selected_qid).is_empty():
		_quest_detail(selected_qid)
	else:
		_label(_right, "Select a quest.")


func _quest_detail(qid: String) -> void:
	var q: QuestState = host.state.quests
	var qd := cdb.quest(qid)
	var st := q.status(qid)
	if st == QuestState.LOCKED:
		_label(_right, "Locked: finish the earlier steps first.", STATUS_COL.LOCKED)
		return
	_label(_right, String(qd.name), Color(0.6, 0.9, 1.0), 18)
	var giver := String(qd.giver)
	var who := "Given by %s (%s)" % [String(cdb.npc(giver).name), String(cdb.settlement(String(cdb.npc(giver).settlement)).name)] if giver != "" else "Personal log"
	_label(_right, "%s · %s · %s" % [String(qd.category).capitalize(), who, st.replace("_", " ")], STATUS_COL.get(st, Color.WHITE), 13)
	_label(_right, String(qd.desc), Color(0.8, 0.84, 0.9), 13)
	var prog := q.progress(qid)
	for i in qd.objectives.size():
		var o: Dictionary = qd.objectives[i]
		var done := int(prog[i]) >= int(o.count)
		_label(_right, "%s %s  (%d/%d)" % ["✓" if done else "•", String(o.text), int(prog[i]), int(o.count)],
			Color(0.5, 1.0, 0.6) if done else Color(0.9, 0.92, 0.96), 13)
	var rw: Dictionary = qd.reward
	var parts: Array = ["%d Star Credits" % int(rw.credits)]
	for it in rw.items:
		parts.append("%s ×%d" % [String(host.state.db.item(String(it.item_id)).get("name", it.item_id)), int(it.count)])
	for fid in rw.rep:
		parts.append("%s %+d" % [String(cdb.faction(String(fid)).name), int(rw.rep[fid])])
	_label(_right, "Reward: " + ", ".join(parts), Color(1.0, 0.85, 0.5), 13)
	if q.is_active(qid):
		_btn(_right, "Track", "Track on HUD" if q.tracked != qid else "Tracked ✓", func() -> void: q.tracked = qid; refresh(), q.tracked != qid)
		if String(qd.category) != "main":
			_btn(_right, "Abandon", "Abandon (can be taken again)", func() -> void: q.fail(qid); msg = "Abandoned: %s" % String(qd.name); refresh())
	if st == QuestState.COMPLETED:
		if giver == "":
			_btn(_right, "Claim", "Claim reward", func() -> void:
				var r: Dictionary = q.claim(qid)
				msg = ("Claimed: +%d Star Credits" % int(r.credits)) if r.ok else String(r.reason)
				if r.ok:
					host._autosave("quest")
				refresh())
		else:
			_label(_right, "Return to %s to turn this in." % String(cdb.npc(giver).name), Color(0.5, 1.0, 0.6), 13)
	elif (st == QuestState.AVAILABLE or st == QuestState.FAILED) and giver != "":
		_label(_right, "Talk to %s to accept." % String(cdb.npc(giver).name), Color(0.9, 0.9, 0.6), 13)


# --- Factions / Atlas -------------------------------------------------------------------

func _factions() -> void:
	_title.text = "Faction Directory"
	emblems_shown = 0
	var civ: CivilizationState = host.state.civ
	for fid in cdb.factions():
		var f := cdb.faction(fid)
		var col := SettlementController.faction_color(cdb, fid)
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", _style(Color(0.08, 0.09, 0.14), col.darkened(0.3)))
		(_left if fid in ["verdari", "kharuun"] else _right).add_child(box)
		var v := VBoxContainer.new()
		box.add_child(v)
		var head := HBoxContainer.new()
		head.name = "Head_%s" % fid
		v.add_child(head)
		var em_path := SettlementController.ART_DIR + "emblem_%s.png" % fid
		if ResourceLoader.exists(em_path):
			var em := TextureRect.new()
			em.name = "Emblem"
			em.texture = load(em_path)
			em.custom_minimum_size = Vector2(28, 28)
			em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			head.add_child(em)
			emblems_shown += 1
		_label(head, "%s — %s" % [String(f.name), String(f.title)], col, 16)
		var r := civ.reputation(fid)
		var bar := ProgressBar.new()
		bar.min_value = -100
		bar.max_value = 100
		bar.value = r
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		v.add_child(bar)
		var pf := civ.price_factors(fid)
		var price := "no trade" if pf.x <= 0.0 else "buy ×%.2f · sell ×%.2f" % [pf.x, pf.y]
		_label(v, "Standing %+d · %s · %s" % [r, civ.tier_name(fid), price], Color(0.9, 0.92, 0.96), 13)
		var home := cdb.settlement(String(f.home))
		_label(v, "Home: %s%s" % [String(home.name), "" if civ.is_discovered(String(f.home)) else " (not found yet)"], Color(0.75, 0.8, 0.88), 13)
		var rv: Array = []
		for x in f.rivals:
			rv.append(String(cdb.faction(String(x)).name))
		_label(v, "Likes: %s%s" % [", ".join((f.likes as Array).map(func(i): return String(host.state.db.item(String(i)).get("name", i)))),
			("  ·  Rivals: " + ", ".join(rv)) if not rv.is_empty() else ""], Color(0.7, 0.75, 0.82), 12)
		_label(v, String(f.blurb), Color(0.65, 0.7, 0.78), 12)


func _atlas() -> void:
	_title.text = "Atlas — settlements and ancient sites"
	var civ: CivilizationState = host.state.civ
	_label(_left, "Settlements", Color(0.6, 0.9, 1.0), 16)
	for sid in cdb.settlements():
		var s := cdb.settlement(sid)
		var c: Array = s.center
		var found := civ.is_discovered(sid)
		_label(_left, "%s %s — %s · (%d, %d)%s" % ["◆" if found else "◇", String(s.name), String(cdb.faction(String(s.faction)).name),
			int(c[0]), int(c[1]), "" if found else " · rumoured"], SettlementController.faction_color(cdb, String(s.faction)) if found else Color(0.6, 0.62, 0.68), 13)
	_label(_right, "Ancient sites", Color(0.6, 0.9, 1.0), 16)
	for did in cdb.dungeons():
		var d := cdb.dungeon(did)
		var g: Array = d.gate
		var dg = host.state.get("dungeons")
		var found: bool = dg != null and dg.is_discovered(did)
		var cleared: bool = dg != null and dg.is_cleared(did)
		_label(_right, "%s %s · (%d, %d)%s" % ["✓" if cleared else ("◆" if found else "◇"), String(d.name), int(g[0]), int(g[1]),
			" · cleared" if cleared else ("" if found else " · rumoured")], Color(0.5, 1.0, 0.6) if cleared else Color(0.8, 0.84, 0.9), 13)


func button_points() -> Dictionary:
	var out := {}
	for k in buttons:
		var b: Button = buttons[k]
		if is_instance_valid(b) and b.is_visible_in_tree():
			var r := b.get_global_rect()
			out[k] = [roundi(r.get_center().x), roundi(r.get_center().y), not b.disabled]
	for c in _tabs.get_children():
		if c is Button and c.is_visible_in_tree():
			var r2 := (c as Button).get_global_rect()
			out[String(c.name)] = [roundi(r2.get_center().x), roundi(r2.get_center().y), true]
	return out


func debug() -> Dictionary:
	return {"open": is_open(), "tab": tab, "selected": selected_qid, "category": category, "msg": msg,
		"tracker": tracker_text() if tracker else "", "tracker_visible": tracker.visible if tracker else false,
		"frame": [_frame.position.x, _frame.position.y, _frame.size.x, _frame.size.y], "buttons": button_points(), "emblems": emblems_shown}
