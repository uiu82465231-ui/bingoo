class_name CookingPanel
extends CanvasLayer
## Sprint 3: the cooking window (E at a built Field Stove or the ship galley). One button per cooking recipe: output, what it needs
## (have / need, bag + ship locker) and what it restores; a recipe you cannot afford is disabled and says what is missing.
## A blocking modal (`cooking_panel` owner), styled through CanopyUi like the Beacon panel; [Esc] / Close leaves it.
## Buttons are named for QA: `CookBtn_<recipe_id>`, `CookClose`.

const OWNER := &"cooking_panel"

var host
var ctl                          # FarmingController
var source := "stove"            # "stove" | "galley"
var buttons: Dictionary = {}     # name -> Button
var cook_calls := 0
var last_result := {}
var _frame: PanelContainer
var _title: Label
var _list: VBoxContainer
var _msg: Label
var _open := false


func setup(p_host, p_ctl) -> void:
	host = p_host
	ctl = p_ctl
	name = "CookingPanel"
	layer = 50
	visible = false
	_build()
	CanopyUi.install(self)


func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return CanopyUi.apply(sb)


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "CookBackdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.01, 0.02, 0.05, 0.35)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	_frame = PanelContainer.new()
	_frame.name = "CookFrame"
	_frame.add_theme_stylebox_override("panel", _style(Color(0.06, 0.08, 0.15, 0.96), Color("ffb54d")))
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_frame.add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 18)
	_title.add_theme_color_override("font_color", Color("ffd07b"))
	v.add_child(_title)
	var sub := Label.new()
	sub.text = "Cook meals and boil water. Ingredients come from your bag and the ship locker · [Esc] close"
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sub)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 280)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 5)
	sc.add_child(_list)
	_msg = Label.new()
	_msg.add_theme_font_size_override("font_size", 12)
	_msg.add_theme_color_override("font_color", Color("9cffe8"))
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_msg)
	var close_btn := Button.new()
	close_btn.name = "CookClose"
	close_btn.text = "Close"
	close_btn.pressed.connect(func() -> void: close("close_button"))
	v.add_child(close_btn)
	buttons["CookClose"] = close_btn


func _layout() -> void:
	var vp: Vector2 = host.get_viewport().get_visible_rect().size if host != null else Vector2(1280, 720)
	var w := clampf(vp.x * 0.5, 380.0, 640.0)
	_frame.size = Vector2(w, 0)
	_frame.position = Vector2((vp.x - w) * 0.5, maxf(16.0, vp.y * 0.12))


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


func refresh() -> void:
	if host != null and host.has_method("sync_ui_focus"):
		host.call_deferred("sync_ui_focus")
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for k in buttons.keys():
		if String(k).begins_with("CookBtn_"):
			buttons.erase(k)
	_title.text = "Ship Galley" if source == "galley" else "Field Stove"
	var gs = host.state
	for row: Dictionary in gs.surv3.cook_rows(gs):
		var b := Button.new()
		b.name = "CookBtn_%s" % String(row.id)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var need: PackedStringArray = []
		for i in row.inputs:
			var iname := String(gs.db.item(String(i[0])).get("name", String(i[0])))
			need.append("%s %d/%d" % [iname, mini(int(i[2]), int(i[1])), int(i[1])])
		var eff: String = ctl.effect_text(String(row.output))
		b.text = "%s  →  %s ×%d\n%s%s" % [String(row.name), String(row.output_name), int(row.count), "  ·  ".join(need),
			("\n" + eff) if eff != "" else ""]
		b.disabled = not bool(row.can)
		b.custom_minimum_size = Vector2(0, 48)
		var rid := String(row.id)
		b.pressed.connect(func() -> void: _cook(rid))
		_list.add_child(b)
		buttons["CookBtn_%s" % rid] = b


func _cook(recipe_id: String) -> void:
	cook_calls += 1
	var r: Dictionary = ctl.cook(recipe_id)
	last_result = r
	_msg.text = String(r.get("text", ""))
	_msg.add_theme_color_override("font_color", Color("9cffe8") if bool(r.get("ok", false)) else Color("ffd07b"))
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
