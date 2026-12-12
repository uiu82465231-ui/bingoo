class_name BeaconTravelPanel
extends CanvasLayer
## Phase 4U: Exploration Beacon destination picker (opened with E at an active beacon).
## One row per other beacon: name, distance, layer, and why it is not reachable; [Esc] / Cancel closes.
## Buttons are named for QA: `BeaconGo_<uid>`, `BeaconCancel`.

var host
var ctl   # BeaconController4U
var uid := ""
var buttons: Dictionary = {}     # name -> Button
var go_calls := 0                # QA: destination clicks handled
var last_go := {}
var _frame: PanelContainer
var _title: Label
var _list: VBoxContainer
var _msg: Label


func setup(p_host, p_ctl) -> void:
	host = p_host
	ctl = p_ctl
	name = "BeaconTravelPanel"
	layer = 50
	visible = false
	_build()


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
	return sb


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "BeaconBackdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.01, 0.02, 0.05, 0.35)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	_frame = PanelContainer.new()
	_frame.name = "BeaconFrame"
	_frame.add_theme_stylebox_override("panel", _style(Color(0.06, 0.08, 0.15, 0.96), Color("37d6f5")))
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_frame.add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 18)
	_title.add_theme_color_override("font_color", Color("9cffe8"))
	v.add_child(_title)
	var sub := Label.new()
	sub.text = "Choose a destination beacon · [Esc] cancel"
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92))
	v.add_child(sub)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 220)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	sc.add_child(_list)
	_msg = Label.new()
	_msg.add_theme_font_size_override("font_size", 12)
	_msg.add_theme_color_override("font_color", Color("ffd07b"))
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_msg)
	var cancel := Button.new()
	cancel.name = "BeaconCancel"
	cancel.text = "Cancel"
	cancel.pressed.connect(close)
	v.add_child(cancel)
	buttons["BeaconCancel"] = cancel


func _layout() -> void:
	var vp: Vector2 = host.get_viewport().get_visible_rect().size if host != null else Vector2(1280, 720)
	var w := clampf(vp.x * 0.42, 340.0, 560.0)
	_frame.size = Vector2(w, 0)
	_frame.position = Vector2((vp.x - w) * 0.5, maxf(24.0, vp.y * 0.18))


func is_open() -> bool:
	return visible and uid != ""


func open(p_uid: String) -> void:
	uid = p_uid
	_msg.text = ""
	visible = true
	if host and host.has_method("acquire_modal"):
		host.acquire_modal(&"beacon_panel")
	elif host and host.player:
		host.player.ui_modal_open = true
		host.player.clear_orders()
	refresh()
	_layout()


func close() -> void:
	if not visible:
		return
	visible = false
	uid = ""
	if host and host.has_method("release_modal"):
		host.release_modal(&"beacon_panel")
	elif host and host.player:
		host.player.ui_modal_open = false
		host.player._shoot_needs_release = true


func refresh() -> void:
	if host != null and host.has_method("sync_ui_focus"):
		host.call_deferred("sync_ui_focus")   # 4W-05D D3: rebuilt buttons freed the focused one
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for k in buttons.keys():
		if String(k).begins_with("BeaconGo_"):
			buttons.erase(k)
	var st: BeaconState4U = host.state.beacons4u
	var here := st.beacon(uid)
	_title.text = "%s · Fast Travel" % String(here.get("name", "Beacon"))
	var dests := st.destinations(uid)
	if dests.is_empty():
		var l := Label.new()
		l.text = "No other beacons yet. Build another Exploration Waypoint Beacon (Menu › Sandbox › Base) and activate it."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 12)
		_list.add_child(l)
	for d in dests:
		var b := Button.new()
		b.name = "BeaconGo_%s" % String(d.uid)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var layer_txt := "Surface" if String(d.layer) == "surface" else String(d.layer).replace("underground_l", "L-")
		b.text = "%s   ·   %d m   ·   %s%s" % [String(d.name), int(round(float(d.distance))), layer_txt,
			"" if bool(d.ok) else "   ·   " + String(d.reason)]
		b.disabled = not bool(d.ok)
		var to := String(d.uid)
		b.pressed.connect(func() -> void: _go(to))
		_list.add_child(b)
		buttons["BeaconGo_%s" % to] = b


func _go(to_uid: String) -> void:
	go_calls += 1
	last_go = {"to": to_uid, "pending": true}
	var r: Dictionary = await ctl.travel(to_uid)
	last_go = {"to": to_uid, "ok": bool(r.get("ok", false)), "reason": String(r.get("reason", ""))}
	if bool(r.get("ok", false)):
		close()
	else:
		_msg.text = String(r.get("reason", "Cannot travel"))


## Called by ForestLanding._handle_input while open. Returns true (input consumed).
func handle_input(pressed: Callable) -> bool:
	if not is_open():
		return false
	if pressed.call(&"star_map_close"):
		close()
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
