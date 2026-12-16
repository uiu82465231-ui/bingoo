class_name CookingPanel
extends CanvasLayer
## Sprint 3 / 4: the cooking window (E at a built Field Stove or the ship galley), in the cozy Campfire Cooking look:
## an oak banner header with a close "X", a parchment RECIPES board (one card per recipe: output icon, input icons with "xN" counts,
## what it restores and a chunky amber COOK button) and a parchment INVENTORY board (recessed square slots + an item-detail card).
## A recipe you cannot afford is disabled and says what is missing. A blocking modal (`cooking_panel` owner); [Esc] / X leaves it.
## Buttons are named for QA: `CookBtn_<recipe_id>`, `CookClose`, and `CookSlot_<n>` for the bag slots.

const OWNER := &"cooking_panel"
const ICON_DIRS: Array[String] = [
	"res://assets/sprites/survival_s3/", "res://assets/sprites/icons_4v/", "res://assets/sprites/resources_4j/",
	"res://assets/sprites/starlit_night/", "res://assets/sprites/guardians_4r/", "res://assets/sprites/sandbox_4s/",
]

var host
var ctl                          # FarmingController
var source := "stove"            # "stove" | "galley"
var buttons: Dictionary = {}     # name -> Button
var cook_calls := 0
var last_result := {}
var selected_item := ""          # bag item shown in the detail card
var _frame: PanelContainer
var _title: Label
var _list: VBoxContainer
var _msg: Label
var _scroll: ScrollContainer
var _inv_title: Label
var _grid: GridContainer
var _detail: Label
var _open := false
var _icon_cache: Dictionary = {}


func setup(p_host, p_ctl) -> void:
	host = p_host
	ctl = p_ctl
	name = "CookingPanel"
	layer = 50
	visible = false
	_build()
	CanopyUi.install(self)


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Honey action button (always the cozy look, whatever the art study).
func _honey(b: Button, size := 13) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		var box := CanopyUi.button_box(st)
		box.set_content_margin_all(6.0)
		b.add_theme_stylebox_override(st, box)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", CanopyUi.INK_TEXT)
	b.add_theme_color_override("font_hover_color", CanopyUi.INK_TEXT)
	b.add_theme_color_override("font_pressed_color", CanopyUi.INK_TEXT)
	b.add_theme_color_override("font_disabled_color", CanopyUi.CREAM_DIM)
	CanopyUi.focus(b)


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "CookBackdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(CanopyUi.WOOD_DARK.darkened(0.4), 0.55)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	_frame = PanelContainer.new()
	_frame.name = "CookFrame"
	var fbox := CanopyUi.frame_box(1.0)
	fbox.set_content_margin_all(10.0)
	_frame.add_theme_stylebox_override("panel", fbox)
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_frame.add_child(v)

	# oak banner header with the close X
	var banner := PanelContainer.new()
	banner.name = "CookBanner"
	var bbox := CanopyUi.pixel_box(CanopyUi.WOOD_HI, CanopyUi.WOOD_DARK, 3)
	bbox.set_content_margin_all(6.0)
	banner.add_theme_stylebox_override("panel", bbox)
	v.add_child(banner)
	var hb := HBoxContainer.new()
	banner.add_child(hb)
	_title = _label("", 18, CanopyUi.PARCH)
	_title.add_theme_color_override("font_outline_color", CanopyUi.WOOD_DARK)
	_title.add_theme_constant_override("outline_size", 5)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hb.add_child(_title)
	var close_btn := Button.new()
	close_btn.name = "CookClose"
	close_btn.text = "X"
	close_btn.tooltip_text = "Close [Esc]"
	close_btn.custom_minimum_size = Vector2(32, 28)
	_honey(close_btn, 14)
	close_btn.pressed.connect(func() -> void: close("close_button"))
	hb.add_child(close_btn)
	buttons["CookClose"] = close_btn

	var sub := _label("Cook meals and boil water. Ingredients come from your bag and the ship locker · [Esc] close", 12, CanopyUi.PARCH)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sub)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 8)
	v.add_child(cols)

	# left: RECIPES parchment board
	var left := PanelContainer.new()
	left.name = "CookRecipesBoard"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	var lbox := CanopyUi.card_box()
	lbox.set_content_margin_all(8.0)
	left.add_theme_stylebox_override("panel", lbox)
	cols.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	left.add_child(lv)
	lv.add_child(_label("RECIPES", 14, CanopyUi.HONEY_DARK))
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, 280)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)

	# right: INVENTORY parchment board + item detail
	var right := PanelContainer.new()
	right.name = "CookInventoryBoard"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rbox := CanopyUi.card_box()
	rbox.set_content_margin_all(8.0)
	right.add_theme_stylebox_override("panel", rbox)
	cols.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	right.add_child(rv)
	_inv_title = _label("INVENTORY", 14, CanopyUi.HONEY_DARK)
	rv.add_child(_inv_title)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	rv.add_child(_grid)
	var dcard := PanelContainer.new()
	dcard.name = "CookDetailCard"
	var dbox := CanopyUi.card_box(true)
	dbox.set_content_margin_all(6.0)
	dcard.add_theme_stylebox_override("panel", dbox)
	dcard.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(dcard)
	_detail = _label("Select an item to see what it does.", 12, CanopyUi.INK_TEXT)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dcard.add_child(_detail)

	_msg = _label("", 12, CanopyUi.PARCH)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_msg)


func _layout() -> void:
	var vp: Vector2 = host.get_viewport().get_visible_rect().size if host != null else Vector2(1280, 720)
	var w := clampf(vp.x - 40.0, 520.0, 880.0)
	_scroll.custom_minimum_size = Vector2(0, clampf(vp.y * 0.42, 170.0, 300.0))
	_frame.size = Vector2(w, 0)
	_frame.position = Vector2((vp.x - w) * 0.5, maxf(12.0, vp.y * 0.08))


func is_open() -> bool:
	return _open and visible


func open(p_source := "stove") -> void:
	source = p_source
	_msg.text = ""
	visible = true
	_open = true
	if host and host.has_method("acquire_modal"):
		host.acquire_modal(OWNER)
	elif host and host.player:
		host.player.ui_modal_open = true
		host.player.clear_orders()
	refresh()
	_layout()


func close(_why := "api") -> void:
	if not visible:
		return
	visible = false
	_open = false
	if host and host.has_method("release_modal"):
		host.release_modal(OWNER)
	elif host and host.player:
		host.player.ui_modal_open = false
		host.player._shoot_needs_release = true


## Item icon by id from the shipped icon packs (null when there is none: callers draw a lettered chip).
func icon_for(item_id: String) -> Texture2D:
	if _icon_cache.has(item_id):
		return _icon_cache[item_id]
	var tex: Texture2D = null
	for d in ICON_DIRS:
		for stem in ["icon_", "item_", ""]:
			var path: String = "%s%s%s.png" % [d, stem, item_id]
			if ResourceLoader.exists(path):
				tex = load(path) as Texture2D
				break
		if tex != null:
			break
	_icon_cache[item_id] = tex
	return tex


func _icon_node(item_id: String, px: float) -> Control:
	var tex := icon_for(item_id)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(px, px)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return tr
	var chip := PanelContainer.new()   # no art yet: two initials on a recessed chip
	chip.custom_minimum_size = Vector2(px, px)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", CanopyUi.slot_box())
	var parts := item_id.split("_", false)
	var ini := ""
	if not parts.is_empty():
		ini = parts[0].substr(0, 1) + (parts[1].substr(0, 1) if parts.size() > 1 else parts[0].substr(1, 1))
	var l := _label(ini.to_upper(), 11, CanopyUi.INK_TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_child(l)
	return chip


func refresh() -> void:
	if host != null and host.has_method("sync_ui_focus"):
		host.call_deferred("sync_ui_focus")
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for k in buttons.keys():
		if String(k).begins_with("CookBtn_") or String(k).begins_with("CookSlot_"):
			buttons.erase(k)
	_title.text = "SHIP GALLEY · COOKING" if source == "galley" else "CAMPFIRE COOKING · FIELD STOVE"
	var gs = host.state
	for row: Dictionary in gs.surv3.cook_rows(gs):
		_add_recipe_card(gs, row)
	_refresh_inventory(gs)


func _add_recipe_card(gs, row: Dictionary) -> void:
	var card := PanelContainer.new()
	card.name = "CookCard_%s" % String(row.id)
	card.add_theme_stylebox_override("panel", CanopyUi.card_box(true))
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	card.add_child(h)
	var out_slot := PanelContainer.new()
	out_slot.add_theme_stylebox_override("panel", CanopyUi.slot_box())
	out_slot.add_child(_icon_node(String(row.output), 34.0))
	out_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(out_slot)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	h.add_child(col)
	var name_lbl := _label("%s ×%d" % [String(row.output_name), int(row.count)], 13, CanopyUi.INK_TEXT)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(name_lbl)
	var ins := HFlowContainer.new()
	ins.add_theme_constant_override("h_separation", 6)
	col.add_child(ins)
	var missing := PackedStringArray()
	for i in row.inputs:
		var iid := String(i[0])
		var need := int(i[1])
		var have := int(i[2])
		var iname := String(gs.db.item(iid).get("name", iid))
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		cell.tooltip_text = "%s %d/%d" % [iname, mini(have, need), need]
		cell.add_child(_icon_node(iid, 20.0))
		var lacking := have < need
		cell.add_child(_label("x%d" % need, 12, CanopyUi.HEART.darkened(0.2) if lacking else CanopyUi.INK_MUTED))
		ins.add_child(cell)
		if lacking:
			missing.append("%s %d/%d" % [iname, have, need])
	var eff: String = ctl.effect_text(String(row.output))
	if eff != "":
		var el := _label(eff, 11, CanopyUi.INK_MUTED)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(el)
	if not missing.is_empty():
		var ml := _label("Missing: " + " · ".join(missing), 11, CanopyUi.HEART.darkened(0.25))
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(ml)
	var b := Button.new()
	b.name = "CookBtn_%s" % String(row.id)
	b.text = "COOK"
	b.custom_minimum_size = Vector2(64, 36)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not bool(row.can)
	_honey(b, 13)
	var rid := String(row.id)
	b.pressed.connect(func() -> void: _cook(rid))
	h.add_child(b)
	buttons["CookBtn_%s" % rid] = b


func _refresh_inventory(gs) -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	var stacks: Array = gs.bag.stacks
	var slots: int = gs.bag.slots
	_inv_title.text = "INVENTORY %d / %d" % [stacks.size(), slots] if slots > 0 else "INVENTORY %d" % stacks.size()
	if selected_item != "" and int(gs.bag.count(selected_item)) <= 0:
		selected_item = ""
	var shown := maxi(slots, stacks.size())
	for n in shown:
		var b := Button.new()
		b.name = "CookSlot_%d" % n
		b.custom_minimum_size = Vector2(46, 50)
		b.focus_mode = Control.FOCUS_NONE
		var sel := false
		if n < stacks.size():
			var iid := String(stacks[n].item_id)
			sel = iid == selected_item
			b.icon = icon_for(iid)
			b.expand_icon = true
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if b.icon != null:
				b.text = "x%d" % int(stacks[n].count)
			else:
				b.text = "%s x%d" % [iid.left(3).to_upper(), int(stacks[n].count)]
			b.tooltip_text = String(gs.db.item(iid).get("name", iid))
			var pick := iid
			b.pressed.connect(func() -> void:
				selected_item = pick
				_refresh_inventory(host.state)
			)
		else:
			b.disabled = true
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			var box := CanopyUi.slot_box(sel or st == "hover")
			box.set_content_margin_all(3.0)
			b.add_theme_stylebox_override(st, box)
		b.add_theme_font_size_override("font_size", 11)
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
			b.add_theme_color_override(fc, CanopyUi.INK_TEXT)
		_grid.add_child(b)
		buttons[String(b.name)] = b
	_refresh_detail(gs)


func _refresh_detail(gs) -> void:
	if selected_item == "":
		_detail.text = "Select an item to see what it does."
		return
	var nm := String(gs.db.item(selected_item).get("name", selected_item))
	var eff: String = ctl.effect_text(selected_item)
	var extra := ""
	if eff != "":
		extra = "\n%s\nEat it from your inventory [I]." % eff
	_detail.text = "%s\nIn bag: %d · in locker: %d%s" % [nm, int(gs.bag.count(selected_item)), int(gs.locker.count(selected_item)), extra]


func _cook(recipe_id: String) -> void:
	cook_calls += 1
	var r: Dictionary = ctl.cook(recipe_id)
	last_result = r
	_msg.text = String(r.get("text", ""))
	_msg.add_theme_color_override("font_color", Color("cfeab8") if bool(r.get("ok", false)) else CanopyUi.GLOW)
	refresh()


## Called by ForestLanding._handle_input while open. Returns true (input consumed).
func handle_input(pressed: Callable) -> bool:
	if not is_open():
		return false
	if pressed.call(&"star_map_close"):
		close("esc")
	return true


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
