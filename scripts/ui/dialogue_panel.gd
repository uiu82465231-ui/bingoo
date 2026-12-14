class_name DialoguePanel
extends CanvasLayer
## Phase 4O NPC dialogue + trade window (opened with E on an NPC).
##   Talk view: portrait, name, role, faction + standing, the NPC's line, then options:
##   "Tell me about this place" (lore), "Trade" (if the NPC keeps a shop), one row per
##   quest this NPC gives (Accept / Turn in), "Goodbye".
##   Trade view: wallet, Buy list (stock, price) and Sell list (what you carry that they
##   buy, price); one click = one unit; every trade is atomic (EconomyState).
## Modal: the explorer does not move or shoot while it is open; clicks stay in the UI.
## Esc closes (or goes back from Trade). Fits 800x600 .. 1920x1080.

const ART_DIR := "res://assets/sprites/starlit_4o/"

var host   # ForestLanding
var cdb: CivDB
var npc_id := ""
var view := "talk"          # talk | trade
var line := ""
var msg := ""
var buttons: Dictionary = {}    # name -> Button (QA reads their screen centres)

var _frame: PanelContainer
var _portrait: TextureRect
var _portrait_fallback: Label
var _name: Label
var _sub: Label
var _line: RichTextLabel
var _body: VBoxContainer
var _msg: Label


func setup(p_host) -> void:
	host = p_host
	cdb = CivDB.load_default()
	layer = 19
	visible = false
	_build()
	preload("res://scripts/art/canopy_skin.gd").install(self)


func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return preload("res://scripts/art/canopy_skin.gd").apply(sb)


func _build() -> void:
	var center := Control.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP   # swallow world clicks while open
	add_child(center)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(dim)
	_frame = PanelContainer.new()
	_frame.name = "DialogueFrame"
	_frame.add_theme_stylebox_override("panel", _style(Color(0.06, 0.07, 0.12, 0.96), Color(0.5, 0.78, 0.7)))
	center.add_child(_frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_frame.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	var pbox := PanelContainer.new()
	pbox.custom_minimum_size = Vector2(96, 96)
	pbox.add_theme_stylebox_override("panel", _style(Color(0.12, 0.14, 0.2), Color(0.35, 0.45, 0.55)))
	head.add_child(pbox)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.custom_minimum_size = Vector2(80, 80)
	pbox.add_child(_portrait)
	_portrait_fallback = Label.new()
	_portrait_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_portrait_fallback.add_theme_font_size_override("font_size", 34)
	pbox.add_child(_portrait_fallback)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 22)
	hv.add_child(_name)
	_sub = Label.new()
	_sub.add_theme_color_override("font_color", Color(0.75, 0.82, 0.9))
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(_sub)
	_line = RichTextLabel.new()
	_line.bbcode_enabled = true
	_line.fit_content = true
	_line.scroll_active = false
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(_line)
	var sep := HSeparator.new()
	v.add_child(sep)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 220)
	v.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 4)
	scroll.add_child(_body)
	_msg = Label.new()
	_msg.add_theme_color_override("font_color", Color(1.0, 0.82, 0.5))
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_msg)
	get_viewport().size_changed.connect(_layout)


func _layout() -> void:
	if _frame == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var w := clampf(vs.x * 0.62, 560.0, 860.0)
	w = minf(w, vs.x - 24.0)
	var h := clampf(vs.y * 0.72, 380.0, 640.0)
	h = minf(h, vs.y - 24.0)
	_frame.custom_minimum_size = Vector2(w, h)
	_frame.size = Vector2(w, h)
	_frame.position = Vector2((vs.x - w) * 0.5, (vs.y - h) * 0.5)


func is_open() -> bool:
	return visible and npc_id != ""


func open_npc(nid: String) -> void:
	npc_id = nid
	view = "talk"
	msg = ""
	var d := cdb.npc(nid)
	line = String((d.get("lines", {}) as Dictionary).get("greet", "..."))
	visible = true
	if host and host.has_method("acquire_modal"):
		host.acquire_modal(&"dialogue_ui")
	elif host and host.player:
		host.player.ui_modal_open = true
		host.player.clear_orders()
	_layout()
	refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	npc_id = ""
	if host and host.has_method("release_modal"):
		host.release_modal(&"dialogue_ui")
	elif host and host.player:
		host.player.ui_modal_open = false
		host.player._shoot_needs_release = true
	if host and host.settlement_ctl:
		host.settlement_ctl.close_dialogue()


## Called by ForestLanding._handle_input while open. Returns true (input consumed).
func handle_input(pressed: Callable) -> bool:
	if not is_open():
		return false
	if pressed.call(&"star_map_close"):
		if view == "trade":
			view = "talk"
			refresh()
		else:
			close()
	return true


func _faction() -> String:
	return String(cdb.npc(npc_id).get("faction", ""))


func _shop() -> String:
	var s = cdb.npc(npc_id).get("shop")
	return String(s) if s != null else ""


func _btn(name: String, text: String, cb: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.name = name
	b.text = text
	b.disabled = not enabled
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(cb)
	_body.add_child(b)
	buttons[name] = b
	return b


func _header(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color(0.55, 0.9, 0.78))
	_body.add_child(l)


func refresh() -> void:
	if npc_id == "":
		return
	if host != null and host.has_method("sync_ui_focus"):
		host.call_deferred("sync_ui_focus")   # 4W-05D D3: rebuilt buttons freed the focused one
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	buttons.clear()
	var d := cdb.npc(npc_id)
	var fid := _faction()
	var civ: CivilizationState = host.state.civ
	_name.text = String(d.name)
	_sub.text = "%s · %s · %s %+d (%s)   ·   %d Star Credits" % [String(d.role).capitalize(), String(cdb.settlement(String(d.settlement)).name),
		String(cdb.faction(fid).name), civ.reputation(fid), civ.tier_name(fid), host.state.market.credits]
	var tex_path := ART_DIR + "%s.png" % String(d.portrait)
	var sheet := SpriteManifest.study_texture(String(d.sprite))
	if sheet and sheet.get_size()==Vector2(320,960):
		var portrait := AtlasTexture.new()
		portrait.atlas = sheet
		portrait.region = Rect2(0,480,80,80)
		_portrait.texture = portrait
		_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_portrait_fallback.text = ""
	elif ResourceLoader.exists(tex_path):
		_portrait.texture = load(tex_path)
		_portrait_fallback.text = ""
	else:
		_portrait.texture = null
		var parts := String(d.name).split(" ")
		_portrait_fallback.text = (parts[0].substr(0, 1) + (parts[parts.size() - 1].substr(0, 1) if parts.size() > 1 else "")).to_upper()
		_portrait_fallback.add_theme_color_override("font_color", SettlementController.faction_color(cdb, fid))
	_line.text = "[i]\"%s\"[/i]" % line
	_msg.text = msg
	if view == "trade":
		_build_trade()
	else:
		_build_talk()


func _build_talk() -> void:
	var d := cdb.npc(npc_id)
	var lines: Dictionary = d.get("lines", {})
	if lines.has("lore"):
		_btn("Opt_lore", "Tell me about this place.", func() -> void: line = String(lines.lore); msg = ""; refresh())
	var shop := _shop()
	if shop != "":
		var ok: bool = host.state.civ.can_trade(_faction()) and host.state.civ.tier_at_least(_faction(), cdb.shop(shop).get("min_tier"))
		_btn("Opt_trade", "Trade (%s)%s" % [String(cdb.shop(shop).name), "" if ok else " — they will not trade with you"],
			func() -> void: view = "trade"; msg = ""; refresh(), ok)
	var q: QuestState = host.state.quests
	var any := false
	for qid in host.settlement_ctl.quests_of(npc_id):
		var qd := cdb.quest(qid)
		var st := q.status(qid)
		if st == QuestState.LOCKED or (st == QuestState.CLAIMED and not q.can_repeat(qid)):
			continue
		if not any:
			_header("Quests")
			any = true
		var rw: Dictionary = qd.reward
		var reward := "%d cr" % int(rw.credits)
		if st == QuestState.COMPLETED:
			_btn("Quest_claim_%s" % qid, "Turn in: %s  (+%s)" % [String(qd.name), reward], _claim.bind(qid))
		elif st == QuestState.AVAILABLE or st == QuestState.FAILED or q.can_repeat(qid):
			_btn("Quest_accept_%s" % qid, "Accept: %s  (%s) — %s" % [String(qd.name), reward, _objective_text(qd)], _accept.bind(qid))
		else:
			_btn("Quest_info_%s" % qid, "In progress: %s — %s" % [String(qd.name), _progress_text(qid)], func() -> void: pass, false)
	_btn("Opt_bye", "Goodbye.", close)


func _objective_text(qd: Dictionary) -> String:
	var parts: Array = []
	for o in qd.objectives:
		parts.append(String(o.text) if String(o.text) != "" else "%s %s" % [String(o.type), String(o.target)])
	return "; ".join(parts)


func _progress_text(qid: String) -> String:
	var qd := cdb.quest(qid)
	var prog: Array = host.state.quests.progress(qid)
	var parts: Array = []
	for i in qd.objectives.size():
		var o: Dictionary = qd.objectives[i]
		parts.append("%s %d/%d" % [String(o.text) if String(o.text) != "" else String(o.target), int(prog[i]), int(o.count)])
	return "; ".join(parts)


func _accept(qid: String) -> void:
	var r: Dictionary = host.state.quests.accept_any(qid)
	msg = "Quest accepted: %s" % String(cdb.quest(qid).name) if r.ok else String(r.reason)
	if r.ok:
		host.hud.show_toast(msg, 2.4)
		host._autosave("quest")
	refresh()


func _claim(qid: String) -> void:
	var r: Dictionary = host.state.quests.claim(qid)
	if r.ok:
		msg = "Quest complete: %s  +%d Star Credits" % [String(cdb.quest(qid).name), int(r.credits)]
		host.hud.show_toast(msg, 3.0)
		line = "Well done. The %s will remember this." % String(cdb.faction(_faction()).name)
		host._autosave("quest")
	else:
		msg = String(r.reason)
	refresh()


func _build_trade() -> void:
	var shop := _shop()
	var m: EconomyState = host.state.market
	var rf: Vector2 = host.state.civ.price_factors(_faction())
	_header("Buy  (you have %d Star Credits)" % m.credits)
	for st in cdb.shop(shop).sells:
		var iid := String(st.item_id)
		var nm := String(host.state.db.item(iid).get("name", iid))
		var stock := m.stock(shop, iid)
		var pr := m.buy_price(shop, iid, rf)
		_btn("Buy_%s" % iid, "%s  —  %d cr   (stock %d)" % [nm, pr, stock], _buy.bind(iid), stock > 0 and pr <= m.credits)
	_header("Sell  (from your bag)")
	var any := false
	for iid in cdb.shop(shop).buys:
		var have: int = host.state.bag.count(String(iid))
		if have <= 0:
			continue
		any = true
		var nm := String(host.state.db.item(String(iid)).get("name", iid))
		_btn("Sell_%s" % iid, "%s ×%d  —  %d cr each" % [nm, have, m.sell_price(shop, String(iid), rf)], _sell.bind(String(iid)))
	if not any:
		var l := Label.new()
		l.text = "Nothing in your bag that %s buys." % String(cdb.shop(shop).name)
		l.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
		_body.add_child(l)
	_btn("Opt_back", "Back", func() -> void: view = "talk"; msg = ""; refresh())


func _buy(iid: String) -> void:
	var r: Dictionary = host.state.market.buy(_shop(), iid, 1, host.state.bag, host.state.civ.price_factors(_faction()))
	msg = ("Bought %s for %d cr" % [String(host.state.db.item(iid).get("name", iid)), int(r.paid)]) if r.ok else String(r.reason)
	if r.ok:
		host.state.quests.poll()
	refresh()


func _sell(iid: String) -> void:
	var r: Dictionary = host.state.market.sell(_shop(), iid, 1, host.state.bag, host.state.civ.price_factors(_faction()))
	msg = ("Sold %s for %d cr" % [String(host.state.db.item(iid).get("name", iid)), int(r.got)]) if r.ok else String(r.reason)
	if r.ok:
		host.state.quests.poll()
	refresh()


## Screen centres of the visible buttons (Web QA clicks them with the real mouse).
func button_points() -> Dictionary:
	var out := {}
	for k in buttons:
		var b: Button = buttons[k]
		if is_instance_valid(b) and b.is_visible_in_tree():
			var r := b.get_global_rect()
			out[k] = [roundi(r.get_center().x), roundi(r.get_center().y), not b.disabled]
	return out


func debug() -> Dictionary:
	return {"open": is_open(), "npc": npc_id, "view": view, "msg": msg, "line": line, "buttons": button_points(),
		"frame": [_frame.position.x, _frame.position.y, _frame.size.x, _frame.size.y] if _frame else []}
