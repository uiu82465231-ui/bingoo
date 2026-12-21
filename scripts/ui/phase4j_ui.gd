class_name Phase4JUI
extends CanvasLayer
## Phase 4J Responsive Modal UI Overlay owned by ForestLanding:
##   - [I] Inventory Panel (icons, descriptions, categories, Bag + Locker + Tools, filter & sort)
##   - [O] Crafting Workbench Panel (6 categories, live have/need across Bag+Locker, atomic craft)
##   - [J] Resource Codex Panel (discovered vs undiscovered, biome, required tool, crafting uses)
## Scales cleanly across 960x540, 1280x720, and 1920x1080 and blocks world shots while open.

const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")

const RARITY_COLORS := {
	"common": Color(0.76, 0.88, 0.96),
	"uncommon": Color(0.42, 0.98, 0.78),
	"rare": Color(0.54, 0.76, 1.00),
	"epic": Color(0.92, 0.62, 1.00),
}

const INV_FILTERS := [
	{"id": "all", "label": "All"},
	{"id": "raw_mineral", "label": "Minerals"},
	{"id": "botanical", "label": "Botanical"},
	{"id": "xenobiology", "label": "Xenobiology"},
	{"id": "processed", "label": "Processed"},
	{"id": "tools", "label": "Tools"},
]

const CRAFT_CATS := [
	{"id": "tools", "label": "Tools"},
	{"id": "equipment", "label": "Equipment"},
	{"id": "survival", "label": "Survival"},
	{"id": "construction", "label": "Construction"},
	{"id": "components", "label": "Components"},
	{"id": "pet_gear", "label": "Pet Gear"},
	{"id": "companions", "label": "Companions"},
]

const SORT_MODES := ["name", "rarity", "count"]

var host          # ForestLanding
var active_tab := ""   # "" (closed) | "inventory" | "crafting" | "codex" | "ug_map"
var inv_filter := "all"
var inv_sort_idx := 0
var inv_selected_id := ""
var craft_cat := "tools"
var codex_selected_id := "alien_wood"
var map_selected_layer := "surface"
## Phase 4T World Map status line (waypoint placed / refused).
var map_msg := ""
var comp_selected := ""       # Phase 4L Companion tab selection
var comp_tab := "overview"    # Phase 4L-II Companion sub-tab
var comp_structure := ""      # Phase 4L-II habitat opened with [E] (outpost id)
var comp_msg := ""
var comp_msg_bad := false
var ind_tab := "overview"     # Phase 4M Industry sub-tab
var ind_msg := ""
var ind_msg_bad := false
var ind_route: Dictionary = {}  # drone id -> planned {src, dst, item} (Drones tab)

var _backdrop: ColorRect
var _frame: PanelContainer
var _tab_buttons: Dictionary = {}
var _header_sub: Label
var _body_host: Control
var _icon_cache: Dictionary = {}


func setup(p_host) -> void:
	host = p_host
	layer = 18
	_build_shell()
	CanopyUi.install(self)
	visible = false


func is_open() -> bool:
	return active_tab != "" and visible


func open_panel(tab: String) -> void:
	if tab == active_tab and visible:
		close()
		return
	active_tab = tab
	visible = true
	if host and host.get("civ_ui") != null and host.civ_ui.is_open():
		host.civ_ui.close()
	if host and host.has_method("acquire_modal"):
		host.acquire_modal(&"phase4j_ui")
	elif host and host.player:
		host.player.ui_modal_open = true
		host.player.clear_orders()
	if host and host.outpost_ctl and host.outpost_ctl.build_mode:
		host.outpost_ctl.exit_build_mode()
	refresh()


func close() -> void:
	if not visible and active_tab == "":
		return
	active_tab = ""
	_launch_confirm = false
	visible = false
	if host and host.has_method("release_modal"):
		host.release_modal(&"phase4j_ui")
	elif host and host.player:
		host.player.ui_modal_open = false
		host.player._shoot_needs_release = true


func set_inv_filter(fid: String) -> void:
	inv_filter = fid
	if is_open() and active_tab == "inventory":
		refresh()


func cycle_inv_sort() -> void:
	inv_sort_idx = (inv_sort_idx + 1) % SORT_MODES.size()
	if is_open() and active_tab == "inventory":
		refresh()


func select_craft_category(cat: String) -> void:
	craft_cat = cat
	if is_open() and active_tab == "crafting":
		refresh()


func select_codex_item(item_id: String) -> void:
	codex_selected_id = item_id
	if is_open() and active_tab == "codex":
		refresh()


func select_map_layer(lid: String) -> void:
	map_selected_layer = lid
	if is_open() and active_tab == "ug_map":
		refresh()


func handle_input(pressed: Callable) -> bool:
	if pressed.call(&"toggle_inventory"):
		open_panel("inventory")
		return true
	if pressed.call(&"toggle_crafting"):
		open_panel("crafting")
		return true
	if pressed.call(&"toggle_codex"):
		open_panel("codex")
		return true
	if pressed.call(&"toggle_companions"):
		comp_msg = ""
		open_panel("companions")
		return true
	if pressed.call(&"toggle_industry"):
		ind_msg = ""
		open_panel("industry")
		return true
	if pressed.call(&"toggle_map"):
		if host and host.state and host.state.ug and host.state.ug.is_underground():
			map_selected_layer = host.state.ug.current_layer
		else:
			map_selected_layer = "surface"
		open_panel("ug_map")
		return true
	if is_open():
		if pressed.call(&"star_map_close"):
			close()
		return true
	return false


const ASSEMBLY_ICONS := {
	"thruster_core": preload("res://assets/sprites/guardians_4r/item_abyssal_shard.png"),
	"life_support_regulator": preload("res://assets/sprites/guardians_4r/item_resonant_bio_tissue.png"),
	"quantum_nav_core": preload("res://assets/sprites/guardians_4r/item_resonant_crystal.png"),
}


func _icon_for(item_id: String) -> Texture2D:
	if ASSEMBLY_ICONS.has(item_id):
		return ASSEMBLY_ICONS[item_id]
	if _icon_cache.has(item_id):
		return _icon_cache[item_id]
	var tex: Texture2D = null
	if host and host.hud and host.hud._icons.has(item_id):
		tex = host.hud._icons[item_id]
	elif host and host._db and host._db.registry:
		var ip: String = host._db.registry.icon_path_for(item_id)
		if ip != "" and ResourceLoader.exists(ip):
			tex = load(ip) as Texture2D
	if tex == null:
		var fallback := "res://assets/sprites/resources_4j/icon_%s.png" % item_id
		if ResourceLoader.exists(fallback):
			tex = load(fallback) as Texture2D
		elif item_id == "mining_tool" and ResourceLoader.exists("res://assets/sprites/resources_4j/icon_reinforced_mining_tool.png"):
			tex = load("res://assets/sprites/resources_4j/icon_reinforced_mining_tool.png") as Texture2D
	_icon_cache[item_id] = tex
	return tex


# --- Shell Construction ----------------------------------------------------

func _build_shell() -> void:
	var root := Control.new()
	root.name = "Phase4JUIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.color = Color(0.015, 0.025, 0.055, 0.72)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_backdrop)

	_frame = PanelContainer.new()
	_frame.name = "ModalFrame"
	_frame.anchor_left = 0.06
	_frame.anchor_right = 0.94
	_frame.anchor_top = 0.07
	_frame.anchor_bottom = 0.91
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.032, 0.048, 0.092, 0.96)
	sb.border_color = Color(0.34, 0.88, 0.96, 0.78)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(14)
	_frame.add_theme_stylebox_override("panel", CanopyUi.apply(sb))
	root.add_child(_frame)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_frame.add_child(outer)

	# Top bar: tabs + subtitle + Close button
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	outer.add_child(top)

	for tinfo in [
		{"id": "inventory", "label": "[I] Inventory"},
		{"id": "crafting",  "label": "[O] Crafting Workbench"},
		{"id": "codex",     "label": "[J] Resource Codex"},
		{"id": "ug_map",    "label": "[M] World Map"},
		{"id": "companions", "label": "[H] Companions"},
		{"id": "industry", "label": "[8] Industry"},
	]:
		var btn := _styled_button(String(tinfo.label), Color(0.10, 0.17, 0.28), Color(0.38, 0.90, 0.98))
		btn.pressed.connect(func() -> void: open_panel(String(tinfo.id)))
		top.add_child(btn)
		_tab_buttons[String(tinfo.id)] = btn

	_header_sub = _mk_label("", 13, Color(0.75, 0.88, 0.96))
	# Long subtitles shorten instead of widening the modal (960x540 too).
	_header_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_header_sub.custom_minimum_size.x = 60
	top.add_child(_header_sub)

	var close_btn := _styled_button("Close [Esc]", Color(0.24, 0.10, 0.14), Color(1.0, 0.52, 0.52))
	close_btn.pressed.connect(close)
	top.add_child(close_btn)

	var sep := HSeparator.new()
	outer.add_child(sep)

	_body_host = VBoxContainer.new()
	_body_host.name = "BodyHost"
	_body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(_body_host)


func _styled_button(text: String, bg: Color, border: Color, font_sz := 13) -> Button:
	var b := Button.new()
	CanopyUi.focus(b)
	b.text = text
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	b.add_theme_stylebox_override("normal", CanopyUi.apply(sb))
	var hb := sb.duplicate() as StyleBoxFlat
	hb.bg_color = sb.bg_color.lightened(0.16)
	b.add_theme_stylebox_override("hover", hb)
	var pb := sb.duplicate() as StyleBoxFlat
	pb.bg_color = sb.bg_color.darkened(0.15)
	b.add_theme_stylebox_override("pressed", pb)
	return b


func _mk_label(text: String, size := 13, color := Color(0.92, 0.95, 1.0)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _card_style(bg := Color(0.055, 0.082, 0.145, 0.92), border := Color(0.28, 0.54, 0.72, 0.65)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(8)
	return CanopyUi.apply(sb)


# --- Refresh Dispatcher ----------------------------------------------------

func refresh() -> void:
	if not is_open() or host == null or host.state == null:
		return
	if host != null and host.has_method("sync_ui_focus"):
		host.call_deferred("sync_ui_focus")   # 4W-05D D3: rebuilt buttons freed the focused one
	for tid: String in _tab_buttons:
		var b: Button = _tab_buttons[tid]
		var active := tid == active_tab
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.14, 0.32, 0.44) if active else Color(0.08, 0.12, 0.21)
		sb.border_color = Color(0.42, 0.98, 0.90) if active else Color(0.26, 0.48, 0.65)
		sb.set_border_width_all(2 if active else 1)
		sb.set_corner_radius_all(5)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		b.add_theme_stylebox_override("normal", CanopyUi.apply(sb))
	for c in _body_host.get_children():
		_body_host.remove_child(c)
		c.queue_free()
	match active_tab:
		"inventory":
			_render_inventory()
		"crafting":
			_render_crafting()
		"codex":
			_render_codex()
		"ug_map":
			_render_underground_map()
		"companions":
			CompanionPanel.render(self)
		"industry":
			IndustryPanel.render(self)
		"habitat_fabricator":
			_render_habitat_fabricator()
		"habitat_ship_console":
			_render_ship_repair()


func _render_habitat_fabricator() -> void:
	var st: GameState1B = host.state
	var db: ContentDB = st.db
	var can_craft: bool = host.habitat_ctl.can_fabricate() and st.habitat.energy_kj >= 1.0
	_header_sub.text = "Habitat Fabricator  /  %.1f kJ stored" % st.habitat.energy_kj
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_host.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	if not st.habitat.planters_online:
		var start := _styled_button("Commission three hydroponic planters · 2 kJ", Color("193f45"), Color("89e6dc"), 14)
		start.name = "Act_commission_hydroponics"
		start.disabled = not can_craft or st.habitat.energy_kj < 2.0
		start.pressed.connect(commission_hydroponics)
		list.add_child(start)
	for id: String in HabitatControllerS14.RECIPES:
		var recipe := db.recipe(id)
		var output_id := String(recipe.output.item_id)
		var name_text := String(db.item(output_id).get("name", output_id))
		name_text = String(HabitatStateS14.SEEDS.get(output_id, name_text))
		if id == "craft_crystal_cell":
			name_text = "Power Cell"
		var cost := CraftInfo.inputs_of(recipe)
		var details: PackedStringArray = []
		for item: String in cost:
			var item_name := String(HabitatStateS14.CROPS.get(item, db.item(item).get("name", item)))
			details.append("%d/%d %s" % [CraftInfo.have(st, item), int(cost[item]), item_name])
		var row := HBoxContainer.new()
		list.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(_mk_label(name_text, 15, Color.WHITE))
		info.add_child(_mk_label(" · ".join(details), 13, Color("a5c5d9")))
		var already := st.tools.has(output_id)
		var btn := _styled_button("Installed" if already else "Craft", Color("193f45"), Color("89e6dc"), 14)
		btn.name = "Act_" + id
		btn.disabled = already or not can_craft or not CraftInfo.can_afford(st, cost)
		btn.pressed.connect(craft_habitat_recipe.bind(id))
		row.add_child(btn)


func commission_hydroponics() -> void:
	var h: HabitatStateS14 = host.state.habitat
	if h.planters_online or not host.habitat_ctl.can_fabricate() or not h.draw_energy(2.0):
		return
	h.planters_online = true
	host.farm_ctl.sync_visuals()
	host._autosave("habitat_planters")
	refresh()


func craft_habitat_recipe(id: String) -> String:
	if not host.habitat_ctl.can_fabricate() or id not in HabitatControllerS14.RECIPES:
		return "Requires a powered Habitat Fabricator"
	var error: String = host.state.craft(id, HabitatControllerS14.FABRICATOR)
	host.hud.show_toast("Fabrication complete" if error.is_empty() else error, 2.5)
	if error.is_empty():
		host._autosave("habitat_fabrication")
	refresh()
	return error


var _launch_confirm := false


func _render_ship_repair() -> void:
	var installed: Array = host.state.habitat.installed
	_header_sub.text = "Ship Repair Console"
	var progress := _mk_label("Installed %d/3" % installed.size(), 18, Color("9de4f3"))
	progress.name = "RepairProgress"
	_body_host.add_child(progress)
	var assembly := HBoxContainer.new()
	assembly.add_theme_constant_override("separation", 10)
	_body_host.add_child(assembly)
	for id: String in HabitatControllerS14.PART_NAMES:
		var fitted := id in installed
		var bay := PanelContainer.new()
		bay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bay.add_theme_stylebox_override("panel", _card_style(Color("192e3a"), Color("5a879b")))
		assembly.add_child(bay)
		var labels := VBoxContainer.new()
		labels.add_theme_constant_override("separation", 6)
		bay.add_child(labels)
		var part := _mk_label(HabitatControllerS14.PART_NAMES[id], 15, Color("dbeaf2"))
		part.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		labels.add_child(part)
		var acquired: bool = host.state.locker.count(id) == 1
		var status := "INSTALLED" if fitted else ("ACQUIRED" if acquired else "MISSING")
		labels.add_child(_mk_label(status, 13, Color("a2e7c0") if fitted or acquired else Color("ffd387")))
		if acquired and not fitted:
			var install := _styled_button("Install", Color("183b4a"), Color("5498ae"))
			install.name = "Act_install_" + id
			install.pressed.connect(_install_ship_part.bind(id))
			labels.add_child(install)
	for gid: String in ExpeditionS15.ENCOUNTERS:
		var encounter: Dictionary = ExpeditionS15.ENCOUNTERS[gid]
		if encounter.part not in host.state.habitat.claimed_parts:
			_body_host.add_child(_wrapped("%s · %s\nPrep: %s" % [
				encounter.name, encounter.region, encounter.prep], 12, Color("b4cbd9")))
	if host.state.habitat.expedition_complete:
		_body_host.add_child(_mk_label("Expedition Complete", 17, Color("a2e7c0")))
	elif installed.size() == HabitatStateS14.PARTS.size():
		if not host.state.habitat.repaired:
			_body_host.add_child(_wrapped("Repair the Habitat O2 Generator before running launch checks.", 13, Color("f0b868")))
			return
		var line := "Ready for Launch · confirm departure" if _launch_confirm else "Repair Complete"
		_body_host.add_child(_mk_label(line, 17, Color("a2e7c0")))
		if _launch_confirm:
			_body_host.add_child(_wrapped("Thrusters ready · Life support stable · Navigation locked\nYour world will be saved before liftoff.",
				13, Color("b4cbd9")))
		var launch := _styled_button("Confirm Launch" if _launch_confirm else "Run Launch Checks",
			Color("183b4a"), Color("5498ae"), 15)
		launch.name = "Act_confirm_launch" if _launch_confirm else "Act_launch_checks"
		launch.pressed.connect(_advance_launch.bind(_launch_confirm))
		_body_host.add_child(launch)


func _install_ship_part(part: String) -> void:
	if host.habitat_ctl.install_assembly(part):
		refresh()


func _advance_launch(confirm: bool) -> void:
	if confirm != _launch_confirm or not host.habitat_ctl.console_in_use() \
			or not host.state.habitat.repaired \
			or host.state.habitat.installed.size() != HabitatStateS14.PARTS.size():
		return
	if _launch_confirm:
		host._request_save("expedition_launch")
	else:
		_launch_confirm = true
		SfxSynth.play_tone(self, &"lumen_chime", -13.0)
		refresh()


# --- 1. Inventory Panel ([I]) ----------------------------------------------

func _render_inventory() -> void:
	var st: GameState1B = host.state
	var reg: ResourceRegistry = host._db.registry
	_header_sub.text = "Bag %d/%d slots · Locker %d items · Tools %d" % [
		st.bag.stacks.size(), st.bag.slots, st.locker.total(), st.res4j.owned_tools.size()]

	# Filter & Sort bar
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	_body_host.add_child(bar)
	for f in INV_FILTERS:
		var fid := String(f.id)
		var sel := inv_filter == fid
		var btn := _styled_button(String(f.label),
			Color(0.16, 0.34, 0.42) if sel else Color(0.07, 0.11, 0.19),
			Color(0.45, 0.98, 0.88) if sel else Color(0.24, 0.40, 0.56), 12)
		btn.pressed.connect(func() -> void: set_inv_filter(fid))
		bar.add_child(btn)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	var merge_btn := _styled_button("Merge/Sort", Color(0.10, 0.24, 0.30), Color(0.45, 0.98, 0.88), 12)
	merge_btn.name = "Act_inv_merge"
	merge_btn.pressed.connect(func() -> void:
		st.bag.sort_stacks()
		st.locker.sort_stacks()
		refresh())
	bar.add_child(merge_btn)
	var dep_btn := _styled_button("Deposit All -> Locker", Color(0.12, 0.24, 0.20), Color(0.55, 1.0, 0.78), 12)
	dep_btn.name = "Act_inv_deposit_all"
	dep_btn.disabled = st.bag.is_empty()
	dep_btn.pressed.connect(func() -> void:
		var n := st.bag.deposit_all_to(st.locker)
		if n > 0 and host and host.hud:
			host.hud.show_toast("Deposited %d item(s) into Ship Locker" % n, 2.0)
		refresh())
	bar.add_child(dep_btn)
	var sort_btn := _styled_button("Sort: %s" % SORT_MODES[inv_sort_idx].capitalize(), Color(0.12, 0.16, 0.28), Color(1.0, 0.78, 0.36), 12)
	sort_btn.pressed.connect(cycle_inv_sort)
	bar.add_child(sort_btn)

	# Main split: Left items list + Right detail panel
	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	_body_host.add_child(split)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.65
	split.add_child(scroll)

	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 6)
	scroll.add_child(list_box)

	var entries := _collect_inventory_entries(st, reg)
	if inv_selected_id == "" and not entries.is_empty():
		inv_selected_id = String(entries[0].item_id)

	if entries.is_empty():
		list_box.add_child(_mk_label("No items in this category yet. Explore & harvest resources to fill your Bag!", 13, Color(0.68, 0.76, 0.86)))
	else:
		for e: Dictionary in entries:
			var card := PanelContainer.new()
			var is_sel := String(e.item_id) == inv_selected_id
			card.add_theme_stylebox_override("panel", _card_style(
				Color(0.10, 0.18, 0.28, 0.96) if is_sel else Color(0.055, 0.082, 0.145, 0.90),
				Color(0.45, 0.98, 0.88) if is_sel else Color(0.24, 0.44, 0.62)))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			card.add_child(row)

			var tr := TextureRect.new()
			tr.texture = _icon_for(String(e.item_id))
			tr.custom_minimum_size = Vector2(36, 36)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(tr)

			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(info)
			var rcol: Color = RARITY_COLORS.get(String(e.rarity), Color(0.86, 0.92, 1.0))
			var item_label := HabitatStateS14.farm_item_label(String(e.item_id), String(e.name)) if st.habitat.enabled else String(e.name)
			info.add_child(_mk_label("%s  [%s]" % [item_label, String(e.category).replace("_", " ").capitalize()], 14, rcol))
			info.add_child(_mk_label(String(e.source_line), 11, Color(0.72, 0.82, 0.92)))

			var cnt_lbl := _mk_label(String(e.count_text), 14, Color(1.0, 0.88, 0.48))
			row.add_child(cnt_lbl)

			var pick_btn := _styled_button("Inspect", Color(0.09, 0.16, 0.26), Color(0.38, 0.82, 0.96), 11)
			var cid := String(e.item_id)
			pick_btn.pressed.connect(func() -> void:
				inv_selected_id = cid
				refresh())
			row.add_child(pick_btn)
			list_box.add_child(card)

	# Right detail card
	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.size_flags_stretch_ratio = 1.0
	detail.add_theme_stylebox_override("panel", _card_style(Color(0.045, 0.068, 0.125, 0.95), Color(0.34, 0.78, 0.92)))
	split.add_child(detail)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	detail.add_child(dv)
	_populate_item_detail(dv, inv_selected_id, st, reg)


func _collect_inventory_entries(st: GameState1B, reg: ResourceRegistry) -> Array[Dictionary]:
	var merged := {}
	for s in st.bag.stacks:
		var iid := String(s.item_id)
		if not merged.has(iid):
			merged[iid] = {"bag": 0, "locker": 0, "is_tool": false}
		merged[iid]["bag"] = int(merged[iid]["bag"]) + int(s.count)
	for s in st.locker.stacks:
		var iid := String(s.item_id)
		if not merged.has(iid):
			merged[iid] = {"bag": 0, "locker": 0, "is_tool": false}
		merged[iid]["locker"] = int(merged[iid]["locker"]) + int(s.count)
	for tid: String in st.res4j.owned_tools:
		merged[tid] = {"bag": 0, "locker": 0, "is_tool": true}

	var rarity_rank := {"common": 1, "uncommon": 2, "rare": 3, "epic": 4}
	var out: Array[Dictionary] = []
	for iid: String in merged:
		var m: Dictionary = merged[iid]
		var rdef := reg.resource(iid) if reg != null else {}
		var tdef := reg.tool_info(iid) if reg != null else {}
		var cat := "tools" if bool(m.is_tool) else String(rdef.get("category", "survival"))
		if inv_filter != "all" and cat != inv_filter:
			continue
		var dname := String(tdef.get("name", rdef.get("display_name", host._db.item(iid).get("name", iid))))
		var rarity := String(rdef.get("rarity", "rare" if int(tdef.get("tier", 1)) >= 2 else "common"))
		var total := int(m.bag) + int(m.locker)
		var src_line := ""
		var cnt_text := ""
		if bool(m.is_tool):
			src_line = "Equipped · Tier %d · %.2fx Speed" % [int(tdef.get("tier", 1)), float(tdef.get("speed_mul", 1.0))]
			cnt_text = "T%d" % int(tdef.get("tier", 1))
		else:
			src_line = "Bag: %d   ·   Ship Locker: %d" % [int(m.bag), int(m.locker)]
			cnt_text = "x%d" % total
		out.append({
			"item_id": iid,
			"name": dname,
			"category": cat,
			"rarity": rarity,
			"rarity_rank": int(rarity_rank.get(rarity, 1)),
			"count": total if not bool(m.is_tool) else 999,
			"source_line": src_line,
			"count_text": cnt_text,
		})

	var mode: String = SORT_MODES[inv_sort_idx]
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if mode == "rarity" and int(a.rarity_rank) != int(b.rarity_rank):
			return int(a.rarity_rank) > int(b.rarity_rank)
		if mode == "count" and int(a.count) != int(b.count):
			return int(a.count) > int(b.count)
		return String(a.name).naturalnocasecmp_to(String(b.name)) < 0)
	return out


func _populate_item_detail(dv: VBoxContainer, item_id: String, st: GameState1B, reg: ResourceRegistry) -> void:
	if item_id == "":
		dv.add_child(_mk_label("Select an item to view details.", 13, Color(0.7, 0.78, 0.88)))
		return
	var rdef := reg.resource(item_id) if reg != null else {}
	var tdef := reg.tool_info(item_id) if reg != null else {}
	var db_item: Dictionary = host._db.item(item_id)
	var dname := String(tdef.get("name", rdef.get("display_name", db_item.get("name", item_id))))
	if st.habitat.enabled:
		dname = HabitatStateS14.farm_item_label(item_id, dname)
	var desc := String(tdef.get("description", rdef.get("description", "Explorer field item.")))
	var rarity := String(rdef.get("rarity", "common"))

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	dv.add_child(hdr)
	var tr := TextureRect.new()
	tr.texture = _icon_for(item_id)
	tr.custom_minimum_size = Vector2(56, 56)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr.add_child(tr)
	var hv := VBoxContainer.new()
	hdr.add_child(hv)
	hv.add_child(_mk_label(dname, 16, RARITY_COLORS.get(rarity, Color.WHITE)))
	if not tdef.is_empty():
		hv.add_child(_mk_label("Tool · Tier %d · %.2fx Harvest Speed" % [int(tdef.get("tier", 1)), float(tdef.get("speed_mul", 1.0))], 12, Color(1.0, 0.84, 0.40)))
	else:
		hv.add_child(_mk_label("%s · %s · Max Stack %d" % [
			String(rdef.get("category", "item")).replace("_", " ").capitalize(),
			rarity.capitalize(),
			int(db_item.get("stack", 4)),
		], 12, Color(0.74, 0.86, 0.96)))

	var dlbl := _mk_label(desc, 13, Color(0.90, 0.94, 1.0))
	dlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(dlbl)

	if not rdef.is_empty():
		dv.add_child(HSeparator.new())
		dv.add_child(_mk_label("Source: %s" % String(rdef.get("source", "")), 12, Color(0.62, 0.94, 0.86)))
		var raw_b: Variant = rdef.get("biome", [])
		var biomes: Array = raw_b if raw_b is Array else [String(raw_b)]
		var bnames := PackedStringArray()
		for b in biomes:
			bnames.append(String(b).replace("_", " ").capitalize())
		dv.add_child(_mk_label("Biomes: %s" % ", ".join(bnames), 12, Color(0.76, 0.86, 0.96)))
		var req_t := String(rdef.get("required_tool", "none"))
		if req_t != "none":
			dv.add_child(_mk_label("Required Tool: Tier %d %s" % [int(rdef.get("required_tool_tier", 1)), req_t.capitalize()], 12, Color(1.0, 0.82, 0.44)))
	if tdef.is_empty():
		dv.add_child(_mk_label("Owned: %d in Bag · %d in Ship Locker" % [st.bag.count(item_id), st.locker.count(item_id)], 12, Color(0.55, 0.96, 0.84)))
	var udef: Dictionary = st.s4s.usable_def(item_id) if st.s4s != null else {}
	var use_oxygen := st.habitat.enabled and item_id in ["oxygen_capsule", "emergency_oxygen_canister"]
	if use_oxygen or not udef.is_empty():
		dv.add_child(HSeparator.new())
		var urow := HBoxContainer.new()
		urow.add_theme_constant_override("separation", 8)
		dv.add_child(urow)
		var use_btn := _styled_button("Use", Color(0.14, 0.36, 0.30), Color(0.45, 0.98, 0.84), 13)
		use_btn.name = "Act_use_%s" % item_id
		use_btn.disabled = st.bag.count(item_id) + st.locker.count(item_id) < 1
		use_btn.pressed.connect(func() -> void: use_item(item_id))
		urow.add_child(use_btn)
		if use_oxygen:
			return
		var qb_btn := _styled_button("To Quickbar", Color(0.12, 0.20, 0.30), Color(1.0, 0.86, 0.50), 12)
		qb_btn.name = "Act_quickbar_%s" % item_id
		qb_btn.pressed.connect(func() -> void: _put_on_quickbar(item_id))
		urow.add_child(qb_btn)


# --- 2. Crafting Workbench Panel ([O]) -------------------------------------

func _render_crafting() -> void:
	var st: GameState1B = host.state
	var reg: ResourceRegistry = host._db.registry
	_header_sub.text = "Bag + ship locker    /    Available materials are combined automatically"

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	_body_host.add_child(bar)
	for c in CRAFT_CATS:
		var cid := String(c.id)
		var sel := craft_cat == cid
		var btn := _styled_button(String(c.label),
			Color(0.16, 0.34, 0.42) if sel else Color(0.07, 0.11, 0.19),
			Color(0.45, 0.98, 0.88) if sel else Color(0.24, 0.40, 0.56), 12)
		btn.pressed.connect(func() -> void: select_craft_category(cid))
		bar.add_child(btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_host.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	if craft_cat == "construction":
		_render_construction_catalog(list, st)
		return

	var rids: Array = host._db.recipe_ids()
	rids.sort()
	var shown := 0
	var locker_ids := {}
	if host.outpost_ctl:
		for lr in host.outpost_ctl.locker_recipes():
			locker_ids[String(lr.id)] = true
	for rid_v in rids:
		var rid := String(rid_v)
		if rid in HabitatControllerS14.RECIPES or reg.recipe_category(rid) != craft_cat:
			continue
		shown += 1
		var rec: Dictionary = host._db.recipe(rid)
		var out_id := String(rec.get("output", {}).get("item_id", ""))
		var out_qty := int(rec.get("output", {}).get("count", 1))
		var out_name := String(reg.tool_info(out_id).get("name", reg.resource(out_id).get("display_name", host._db.item(out_id).get("name", rid))))
		var already_owned := _is_unique_crafted(st, rid, out_id)

		var can_afford := true
		var ing_parts := PackedStringArray()
		var missing := PackedStringArray()
		for ing: Dictionary in rec.get("inputs", []):
			var iid := String(ing.item_id)
			var need := int(ing.count)
			var have := st.bag.count(iid) + st.locker.count(iid)
			if have < need:
				can_afford = false
			var iname := String(reg.resource(iid).get("display_name", host._db.item(iid).get("name", iid)))
			ing_parts.append("%s %d/%d" % [iname, have, need])
			if have < need:
				missing.append("%d × %s" % [need - have, iname])

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_style(
			Color(0.055, 0.11, 0.16, 0.94) if (can_afford and not already_owned) else Color(0.048, 0.068, 0.115, 0.90),
			Color(0.42, 0.96, 0.82) if (can_afford and not already_owned) else Color(0.24, 0.36, 0.50)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var tr := TextureRect.new()
		tr.texture = _icon_for(out_id)
		tr.custom_minimum_size = Vector2(40, 40)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var qty_suffix := " x%d" % out_qty if out_qty > 1 else ""
		col.add_child(_wrapped("%s%s" % [out_name, qty_suffix], 14, Color(0.95, 0.98, 1.0)))
		var about := CraftInfo.effect_text(host._db, out_id)
		if about != "":
			col.add_child(_wrapped(about, 11, Color(0.74, 0.82, 0.92)))
		col.add_child(_wrapped("Requires: " + "  ·  ".join(ing_parts), 12,
			Color(0.55, 0.96, 0.80) if can_afford else Color(0.98, 0.62, 0.54)))
		var where := "Station: Workbench [O], anywhere"
		if rid == "craft_battery":
			where += " · Battery Station [C]"
		elif locker_ids.has(rid):
			where += " · Cargo Locker [Tab] + [C]"
		var status := "Owned" if already_owned else ("Ready to craft" if can_afford else "Materials missing")
		col.add_child(_wrapped("%s · %s" % [where, status], 11, Color(0.66, 0.76, 0.88)))
		if not already_owned and not can_afford:
			col.add_child(_wrapped(CraftInfo.missing_text(host._db, st, CraftInfo.inputs_of(rec)), 11, Color(1.0, 0.84, 0.55)))

		if already_owned:
			row.add_child(_mk_label("OWNED", 13, Color(0.45, 0.98, 0.80)))
		else:
			var cbtn := _styled_button("Craft", Color(0.14, 0.36, 0.30) if can_afford else Color(0.14, 0.15, 0.20),
				Color(0.45, 0.98, 0.84) if can_afford else Color(0.35, 0.38, 0.46), 13)
			cbtn.disabled = not can_afford
			cbtn.tooltip_text = "Craft " + out_name if can_afford else "Still needed   /   " + ", ".join(missing)
			var cap_rid := rid
			cbtn.pressed.connect(func() -> void: craft_recipe(cap_rid))
			row.add_child(cbtn)
		list.add_child(card)

	if craft_cat == "survival" and st.s4s != null:
		shown += _render_supply_cards(list, st)

	if shown == 0:
		list.add_child(_mk_label("No recipes in this category.", 13, Color(0.7, 0.78, 0.88)))


## 4W-03B: the 4S food / healing supplies, craftable here too (same rules as Esc > Sandbox Armory).
func _render_supply_cards(list: VBoxContainer, st: GameState1B) -> int:
	var n := 0
	for sd: Dictionary in st.s4s.supplies():
		var sid := String(sd.id)
		var cost: Dictionary = sd.get("cost", {})
		var ok := CraftInfo.can_afford(st, cost)
		var card := PanelContainer.new()
		card.name = "Supply_%s" % sid
		card.add_theme_stylebox_override("panel", _card_style(
			Color(0.055, 0.11, 0.16, 0.94) if ok else Color(0.048, 0.068, 0.115, 0.90),
			Color(0.42, 0.96, 0.82) if ok else Color(0.24, 0.36, 0.50)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(_wrapped("%s  [Owned %d]" % [String(sd.name), st.bag.count(sid) + st.locker.count(sid)], 14, Color(0.95, 0.98, 1.0)))
		col.add_child(_wrapped(String(sd.get("desc", "")), 11, Color(0.74, 0.82, 0.92)))
		col.add_child(_wrapped("Requires: " + CraftInfo.counts_text(host._db, st, cost), 12,
			Color(0.55, 0.96, 0.80) if ok else Color(0.98, 0.62, 0.54)))
		col.add_child(_wrapped("Use it: put it on the Quickbar and press its slot button", 11, Color(0.66, 0.76, 0.88)))
		if not ok:
			col.add_child(_wrapped(CraftInfo.missing_text(host._db, st, cost), 11, Color(1.0, 0.84, 0.55)))
		var cbtn := _styled_button("Craft", Color(0.14, 0.36, 0.30) if ok else Color(0.14, 0.15, 0.20),
			Color(0.45, 0.98, 0.84) if ok else Color(0.35, 0.38, 0.46), 13)
		cbtn.name = "SupplyCraft_%s" % sid
		cbtn.disabled = not ok
		cbtn.pressed.connect(func() -> void:
			var r: Dictionary = st.s4s.craft_batch_supply(sid, 1, st.bag, st.locker)
			host.hud.show_toast("Crafted %s!" % String(sd.name) if bool(r.ok) else String(r.reason), 2.4)
			if bool(r.ok):
				SfxSynthScript.play_tone(self, &"craft_done")
				host._autosave("craft_supply")
			refresh())
		row.add_child(cbtn)
		var qbtn := _styled_button("To Quickbar", Color(0.12, 0.20, 0.30), Color(1.0, 0.86, 0.50), 12)
		qbtn.name = "SupplyQuickbar_%s" % sid
		qbtn.pressed.connect(func() -> void: _put_on_quickbar(sid))
		row.add_child(qbtn)
		list.add_child(card)
		n += 1
	return n


## 4W-04: the one Use path of the Inventory panel (same call as the Quickbar buttons): atomic, refused without consuming.
func use_item(item_id: String) -> Dictionary:
	var st: GameState1B = host.state
	var r: Dictionary
	if st.habitat.enabled and item_id in ["oxygen_capsule", "emergency_oxygen_canister"]:
		r = st.use_oxygen_capsule(item_id)
	else:
		r = st.s4s.use_item(item_id, st.bag, st.locker)
	host.hud.show_toast(String(r.get("message", r.get("reason", ""))), 2.4)
	if bool(r.ok):
		SfxSynthScript.play_tone(self, &"craft_done")
		host._autosave("use_item")
	refresh()
	return r


## Already there, else the first empty slot, else slot 3.
func _put_on_quickbar(item_id: String) -> void:
	var st: GameState1B = host.state
	var slot := st.s4s.quickbar.find(item_id)
	if slot < 0:
		slot = st.s4s.quickbar.find("")
	if slot < 0:
		slot = 2
	st.s4s.set_quickbar_slot(slot, item_id)
	host.hud.show_toast("%s is on Quickbar slot %d" % [String(st.s4s.usable_def(item_id).get("name", item_id)), slot + 1], 2.0)


func _wrapped(text: String, size: int, color: Color) -> Label:
	var l := _mk_label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _render_construction_catalog(list: VBoxContainer, st: GameState1B) -> void:
	var ug_mode: bool = st.ug != null and st.ug.is_underground()
	var order: Array = OutpostState.build_order(ug_mode)
	for idx in range(order.size()):
		var mid: String = String(order[idx])
		var mdef := st.outpost.module_def(mid)
		var mb := st.outpost.material_breakdown(mid, st.bag, st.locker)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_style(
			Color(0.055, 0.11, 0.16, 0.94) if mb.ok else Color(0.048, 0.068, 0.115, 0.90),
			Color(0.42, 0.96, 0.82) if mb.ok else Color(0.24, 0.36, 0.50)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(_mk_label("[%d] %s" % [idx + 1, String(mdef.get("name", mid))], 14, Color(0.95, 0.98, 1.0)))
		col.add_child(_mk_label(String(mdef.get("description", "")), 12, Color(0.78, 0.86, 0.95)))
		var cparts := PackedStringArray()
		for e in mb.entries:
			var iname := String(host._db.item(e.item_id).get("name", e.item_id))
			cparts.append("%s %d/%d" % [iname, e.total, e.need])
		col.add_child(_mk_label("Cost: " + "  ·  ".join(cparts), 12,
			Color(0.55, 0.96, 0.80) if mb.ok else Color(0.98, 0.62, 0.54)))

		var bbtn := _styled_button("Place [B]", Color(0.14, 0.32, 0.40), Color(0.45, 0.96, 0.88), 12)
		var cap_idx := idx
		bbtn.pressed.connect(func() -> void:
			close()
			if host and host.outpost_ctl:
				host.outpost_ctl.selected_module_idx = cap_idx
				if not host.outpost_ctl.build_mode:
					host.outpost_ctl.toggle_build_mode()
				else:
					host.outpost_ctl._refresh_ghost())
		row.add_child(bbtn)
		list.add_child(card)


func _is_unique_crafted(st: GameState1B, rid: String, out_id: String) -> bool:
	if st.res4j.has_tool(out_id):
		return true
	if rid == "craft_cargo_expansion" and st.outpost.cargo_level >= 1:
		return true
	if UnderwaterState.GEAR_IDS.has(out_id) and st.uw.has_gear(out_id):
		return true
	if UndergroundState.GEAR_IDS.has(out_id) and out_id != "emergency_oxygen_canister" and st.ug.has_gear(out_id):
		return true
	if rid == "craft_weapon_t2" and st.guardians.weapon_tier >= 2:
		return true
	if rid == "craft_weapon_t3" and st.guardians.weapon_tier >= 3:
		return true
	if rid == "craft_armor_t1" and st.guardians.armor_tier >= 1:
		return true
	if rid == "craft_armor_t2" and st.guardians.armor_tier >= 2:
		return true
	if rid == "craft_rebreather" and st.p2b.rebreather_crafted:
		return true
	return false


func craft_recipe(rid: String) -> String:
	if not host.player.is_down and not host.dying:
		host.state.hp = host.player.hp   # 4W-02A: the craft heal (+2) is relative to the live HP, not a stale copy
	var err: String = host.state.craft(rid)
	if err != "":
		host.hud.show_toast(CraftInfo.refusal(host._db, host.state, rid, err), 3.2)
		refresh()
		return err
	SfxSynthScript.play_tone(self, &"craft_done")
	if ["craft_weapon_t2", "craft_weapon_t3", "craft_armor_t1", "craft_armor_t2"].has(rid):
		host.sync_max_hp()   # 4W-02A: the one Max HP rule (4G tier + 4R armour); HP only ever clamps down
		host.player.hp = mini(host.player.max_hp, host.state.hp)
	if host.harvest_ctl:
		host.harvest_ctl.sync_all_nodes()
	var rec: Dictionary = host._db.recipe(rid)
	var out_id := String(rec.get("output", {}).get("item_id", rid))
	var out_name := String(host._db.registry.tool_info(out_id).get("name", host._db.item(out_id).get("name", out_id)))
	host.hud.show_toast("Crafted %s!" % out_name, 2.4)
	host._autosave("craft_4j")
	refresh()
	return ""


# --- 3. Resource Codex Panel ([J]) -----------------------------------------

func _render_codex() -> void:
	var st: GameState1B = host.state
	var reg: ResourceRegistry = host._db.registry
	var ids := reg.all_resource_ids()
	_header_sub.text = "Discovered %d / %d Resources" % [st.res4j.discovered_count(), ids.size()]

	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	_body_host.add_child(split)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.4
	split.add_child(scroll)

	var grid := VBoxContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", 5)
	scroll.add_child(grid)

	for iid: String in ids:
		var rdef := reg.resource(iid)
		var disc := st.res4j.is_discovered(iid)
		var is_sel := iid == codex_selected_id
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_style(
			Color(0.10, 0.18, 0.28, 0.96) if is_sel else Color(0.05, 0.075, 0.13, 0.88),
			Color(0.45, 0.98, 0.88) if is_sel else (Color(0.32, 0.62, 0.78) if disc else Color(0.18, 0.22, 0.30))))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var tr := TextureRect.new()
		tr.texture = _icon_for(iid)
		tr.custom_minimum_size = Vector2(32, 32)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.modulate = Color.WHITE if disc else Color(0.12, 0.16, 0.24, 0.75)
		row.add_child(tr)

		var title := String(rdef.display_name) if disc else "??? (Undiscovered)"
		var rcol: Color = RARITY_COLORS.get(String(rdef.rarity), Color.WHITE) if disc else Color(0.50, 0.56, 0.66)
		var lbl := _mk_label(title, 13, rcol)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var btn := _styled_button("View", Color(0.09, 0.14, 0.24), Color(0.32, 0.74, 0.90), 11)
		var cap_id := iid
		btn.pressed.connect(func() -> void: select_codex_item(cap_id))
		row.add_child(btn)
		grid.add_child(card)

	# Right codex details
	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.size_flags_stretch_ratio = 1.2
	detail.add_theme_stylebox_override("panel", _card_style(Color(0.045, 0.068, 0.125, 0.96), Color(0.38, 0.82, 0.95)))
	split.add_child(detail)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	detail.add_child(dv)

	var r := reg.resource(codex_selected_id)
	var unlocked := st.res4j.is_discovered(codex_selected_id)
	if r.is_empty():
		dv.add_child(_mk_label("Select a resource entry.", 13))
		return

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	dv.add_child(hdr)
	var tr2 := TextureRect.new()
	tr2.texture = _icon_for(codex_selected_id)
	tr2.custom_minimum_size = Vector2(64, 64)
	tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr2.modulate = Color.WHITE if unlocked else Color(0.10, 0.14, 0.22, 0.80)
	hdr.add_child(tr2)
	var hv := VBoxContainer.new()
	hdr.add_child(hv)
	hv.add_child(_mk_label(String(r.display_name) if unlocked else "Undiscovered Resource", 17,
		RARITY_COLORS.get(String(r.rarity), Color.WHITE) if unlocked else Color(0.62, 0.68, 0.78)))
	hv.add_child(_mk_label("%s · %s" % [String(r.category).replace("_", " ").capitalize(), String(r.rarity).capitalize()], 12, Color(0.75, 0.86, 0.96)))

	if not unlocked:
		var bnames := PackedStringArray()
		for b in r.get("biome", []):
			bnames.append(String(b).replace("_", " ").capitalize())
		var hint := _mk_label("Harvest, loot, or process this resource once to record its full analysis in your Codex.\n\nHabitat Hint: %s" % ", ".join(bnames), 13, Color(0.76, 0.84, 0.94))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(hint)
		return

	var dlbl := _mk_label(String(r.description), 13, Color(0.92, 0.95, 1.0))
	dlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(dlbl)
	dv.add_child(HSeparator.new())
	dv.add_child(_mk_label("Source: %s" % String(r.source), 12, Color(0.55, 0.98, 0.86)))
	var bnames2 := PackedStringArray()
	for b in r.get("biome", []):
		bnames2.append(String(b).replace("_", " ").capitalize())
	dv.add_child(_mk_label("Biomes: %s" % ", ".join(bnames2), 12, Color(0.78, 0.88, 0.98)))
	var rtool := String(r.required_tool)
	if rtool != "none":
		dv.add_child(_mk_label("Tool Required: Tier %d %s (%.1fs base)" % [
			int(r.required_tool_tier), rtool.capitalize(), float(r.harvest_time) / 1000.0], 12, Color(1.0, 0.82, 0.42)))
	else:
		dv.add_child(_mk_label("Produced in Base Processing Machine", 12, Color(1.0, 0.82, 0.42)))

	# Crafting & Machine uses
	var uses := PackedStringArray()
	for rid_k in host._db.recipe_ids():
		var rec: Dictionary = host._db.recipe(String(rid_k))
		for ing: Dictionary in rec.get("inputs", []):
			if String(ing.item_id) == codex_selected_id:
				var out_i := String(rec.get("output", {}).get("item_id", String(rid_k)))
				uses.append(String(reg.tool_info(out_i).get("name", host._db.item(out_i).get("name", out_i))))
	for mid: String in OutpostState.MODULE_ORDER:
		var mcost := st.outpost.module_cost(mid)
		if mcost.has(codex_selected_id):
			uses.append("Build " + String(st.outpost.module_def(mid).get("name", mid)))
	for mid: String in OutpostState.UG_MODULE_ORDER + OutpostState.HABITAT_ORDER:
		var mcost := st.outpost.module_cost(mid)
		if mcost.has(codex_selected_id):
			uses.append("Build " + String(st.outpost.module_def(mid).get("name", mid)))
	if not uses.is_empty():
		var ulbl := _mk_label("Used In: " + ", ".join(uses), 12, Color(0.68, 0.90, 1.0))
		ulbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(ulbl)


# --- 4. Multilayer Underground Map Modal ([M]) -----------------------------

class _UGMapCanvas extends Control:
	var spec: Dictionary = {}
	var explored: Dictionary = {}
	var broken_walls: Dictionary = {}
	var outposts: Array[Dictionary] = []
	var player_on_layer := false
	var player_xz := Vector2.ZERO

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.032, 0.068, 0.98), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.32, 0.72, 0.88, 0.55), false, 1.5)
		if spec.is_empty():
			return
		var min_x := INF
		var max_x := -INF
		var min_z := INF
		var max_z := -INF
		for wr: Rect2 in spec.get("walkable_rects", []):
			min_x = minf(min_x, wr.position.x)
			max_x = maxf(max_x, wr.end.x)
			min_z = minf(min_z, wr.position.y)
			max_z = maxf(max_z, wr.end.y)
		if not is_finite(min_x):
			return
		var pad := 22.0
		var span_x := maxf(10.0, max_x - min_x)
		var span_z := maxf(10.0, max_z - min_z)
		var sc := minf((size.x - pad * 2.0) / span_x, (size.y - pad * 2.0) / span_z)
		var ox := (size.x - span_x * sc) * 0.5 - min_x * sc
		var oz := (size.y - span_z * sc) * 0.5 - min_z * sc
		var to_p := func(wx: float, wz: float) -> Vector2:
			return Vector2(ox + wx * sc, oz + wz * sc)
		var to_r := func(r: Rect2) -> Rect2:
			return Rect2(ox + r.position.x * sc, oz + r.position.y * sc, r.size.x * sc, r.size.y * sc)

		# Corridors (dim unless adjacent rooms explored)
		for cr: Rect2 in spec.get("corridors", []):
			draw_rect(to_r.call(cr), Color(0.14, 0.16, 0.28, 0.72), true)
		# Rooms with Fog of War
		var font := ThemeDB.fallback_font
		var lid_k := String(spec.get("layer_id", ""))
		for rm: Dictionary in spec.get("rooms", []):
			var r_px: Rect2 = to_r.call(rm.rect as Rect2)
			var is_exp := explored.has("%s:%s" % [lid_k, String(rm.id)])
			if not is_exp:
				draw_rect(r_px, Color(0.06, 0.07, 0.12, 0.92), true)
				draw_rect(r_px, Color(0.22, 0.26, 0.38, 0.45), false, 1.0)
				if font:
					draw_string(font, r_px.get_center() - Vector2(10, -4), "???", HORIZONTAL_ALIGNMENT_LEFT, 40.0, 10, Color(0.45, 0.50, 0.62))
				continue
			var rcol := Color(0.16, 0.36, 0.32, 0.88) if bool(rm.get("safe_zone", false)) else Color(0.18, 0.16, 0.34, 0.88)
			if String(rm.get("kind", "")) == "boss":
				rcol = Color(0.38, 0.14, 0.28, 0.90)
			draw_rect(r_px, rcol, true)
			draw_rect(r_px, Color(0.45, 0.92, 0.98, 0.65), false, 1.2)
			if font:
				draw_string(font, r_px.position + Vector2(4.0, 13.0), String(rm.name), HORIZONTAL_ALIGNMENT_LEFT, maxf(24.0, r_px.size.x - 6.0), 10, Color(0.88, 0.96, 1.0))
		# Water pools
		for wr in spec.get("water_rects", []):
			draw_rect(to_r.call(wr as Rect2), Color(0.16, 0.56, 0.84, 0.85), true)
		# Destructible walls (amber = sealed, faint mint = broken)
		for w: Dictionary in spec.get("destructible_walls", []):
			var wpos: Vector3 = w.pos
			var p2: Vector2 = to_p.call(wpos.x, wpos.z)
			var broken := broken_walls.has(String(w.id))
			draw_rect(Rect2(p2 - Vector2(5.0, 3.0), Vector2(10.0, 6.0)), Color(0.38, 0.92, 0.72, 0.45) if broken else Color(1.0, 0.72, 0.24, 0.95), true)
		# Shafts (Exit = mint, Next Layer = violet, Shortcut = cyan)
		if spec.get("exit_pos") is Vector3:
			var ep3: Vector3 = spec.exit_pos
			var e2: Vector2 = to_p.call(ep3.x, ep3.z)
			draw_circle(e2, 5.5, Color(0.42, 0.98, 0.82))
			if font:
				draw_string(font, e2 + Vector2(7, 4), "UP", HORIZONTAL_ALIGNMENT_LEFT, 32.0, 10, Color(0.48, 1.0, 0.86))
		if spec.get("next_layer_pos") is Vector3:
			var np3: Vector3 = spec.next_layer_pos
			var n2: Vector2 = to_p.call(np3.x, np3.z)
			draw_circle(n2, 5.5, Color(0.82, 0.48, 1.0))
			if font:
				draw_string(font, n2 + Vector2(7, 4), "DOWN", HORIZONTAL_ALIGNMENT_LEFT, 48.0, 10, Color(0.88, 0.62, 1.0))
		if spec.get("shortcut_up_pos") is Vector3:
			var sp3: Vector3 = spec.shortcut_up_pos
			var s2: Vector2 = to_p.call(sp3.x, sp3.z)
			draw_arc(s2, 6.5, 0.0, TAU, 16, Color(0.36, 0.96, 1.0), 2.0)
			if font:
				draw_string(font, s2 + Vector2(8, 4), "SHORTCUT", HORIZONTAL_ALIGNMENT_LEFT, 68.0, 10, Color(0.45, 0.96, 1.0))
		# Outpost / Elevator markers
		for s in outposts:
			var sp: Vector3 = s.position
			var op2: Vector2 = to_p.call(sp.x, sp.z)
			var is_el := String(s.module_id) == "mining_elevator"
			draw_rect(Rect2(op2 - Vector2(4.5, 4.5), Vector2(9.0, 9.0)), Color(0.42, 0.96, 1.0) if is_el else Color(0.48, 0.98, 0.78), false, 2.0)
		# Player marker
		if player_on_layer:
			var pp: Vector2 = to_p.call(player_xz.x, player_xz.y)
			draw_circle(pp, 5.0, Color(1.0, 1.0, 1.0))
			draw_arc(pp, 8.0, 0.0, TAU, 16, Color(0.36, 0.96, 1.0), 2.0)


func _render_underground_map() -> void:
	var st: GameState1B = host.state
	var ug: UndergroundState = st.ug
	var disc_cnt := 0
	for lid_c: String in CaveGenerator.LAYER_IDS:
		if ug.is_discovered(lid_c):
			disc_cnt += 1
	_header_sub.text = "Depth Map · %d / %d Layers Discovered · Seed %d" % [disc_cnt, CaveGenerator.LAYER_IDS.size(), ug.world_seed]

	# Layer selector bar (Phase 4T: Surface first)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	_body_host.add_child(bar)
	var sbtn := _styled_button("Surface" + (" ★" if not ug.is_underground() else ""),
		Color(0.18, 0.34, 0.46) if map_selected_layer == "surface" else Color(0.08, 0.13, 0.22),
		Color(0.45, 0.98, 0.90) if map_selected_layer == "surface" else Color(0.34, 0.62, 0.78), 12)
	sbtn.name = "Act_map_layer_surface"
	sbtn.pressed.connect(func() -> void: select_map_layer("surface"))
	bar.add_child(sbtn)
	if map_selected_layer == "surface":
		_header_sub.text = "World Map · Surface · %d Frontier chunks found · Seed %d" % [st.frontier.discovered.size(), st.frontier.world_seed]
		for lid2: String in CaveGenerator.LAYER_IDS:
			var b2 := _styled_button("L-%d" % (CaveGenerator.LAYER_IDS.find(lid2) + 1), Color(0.08, 0.13, 0.22), Color(0.34, 0.62, 0.78), 12)
			b2.name = "Act_map_layer_" + lid2
			var cap2 := lid2
			b2.pressed.connect(func() -> void: select_map_layer(cap2))
			bar.add_child(b2)
		WorldMap4T.render(self, _body_host)
		return
	for lid: String in CaveGenerator.LAYER_IDS:
		var ldef := ug.layer_def(lid)
		var disc := ug.is_discovered(lid)
		var is_cur := ug.current_layer == lid
		var is_sel := map_selected_layer == lid
		var lbl := "%s (-%dm)%s" % [String(ldef.get("short", lid)), int(ldef.get("depth_m", 40)), " ★" if is_cur else ("" if disc else " 🔒")]
		var btn := _styled_button(lbl,
			Color(0.18, 0.34, 0.46) if is_sel else (Color(0.08, 0.13, 0.22) if disc else Color(0.05, 0.06, 0.10)),
			Color(0.45, 0.98, 0.90) if is_sel else (Color(0.34, 0.62, 0.78) if disc else Color(0.20, 0.24, 0.32)), 12)
		var cap_lid := lid
		btn.pressed.connect(func() -> void: select_map_layer(cap_lid))
		bar.add_child(btn)

	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	_body_host.add_child(split)

	var spec := ug.spec_for(map_selected_layer)
	var ldef := ug.layer_def(map_selected_layer)
	var disc := ug.is_discovered(map_selected_layer)

	var canvas := _UGMapCanvas.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.size_flags_stretch_ratio = 1.8
	canvas.custom_minimum_size = Vector2(360, 260)
	if disc:
		canvas.spec = spec
		canvas.explored = ug.explored_rooms
		canvas.broken_walls = ug.destroyed_walls
		canvas.outposts = st.outpost.structures_on_layer(map_selected_layer)
		canvas.player_on_layer = ug.current_layer == map_selected_layer
		if host and host.player:
			canvas.player_xz = Vector2(host.player.global_position.x, host.player.global_position.z)
	split.add_child(canvas)

	# Right Layer Info & Progression Sidebar
	var info_card := PanelContainer.new()
	info_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_card.size_flags_stretch_ratio = 1.0
	info_card.add_theme_stylebox_override("panel", _card_style(Color(0.045, 0.068, 0.125, 0.96), Color(0.38, 0.82, 0.95)))
	split.add_child(info_card)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 7)
	info_card.add_child(iv)
	iv.add_child(_mk_label("%s — %s" % [String(ldef.get("short", "")), String(ldef.get("name", map_selected_layer))], 15, Color(0.55, 0.98, 0.90)))
	iv.add_child(_mk_label("Depth: -%dm  ·  Status: %s" % [int(ldef.get("depth_m", 40)), "DISCOVERED" if disc else "UNDISCOVERED"], 12, Color(0.84, 0.90, 0.98)))
	var hz := String(ldef.get("hazard", "none"))
	iv.add_child(_mk_label("Environment Hazard: %s" % hz.replace("_", " ").capitalize(), 12, Color(1.0, 0.78, 0.42) if hz != "none" else Color(0.55, 0.96, 0.80)))
	var total_rooms: int = spec.get("rooms", []).size()
	var exp_rooms := ug.explored_count_in_layer(map_selected_layer)
	iv.add_child(_mk_label("Fog of War Explored: %d / %d Rooms" % [exp_rooms, total_rooms], 12, Color(0.75, 0.90, 1.0)))
	iv.add_child(_mk_label("Outpost Structures Here: %d" % st.outpost.structures_on_layer(map_selected_layer).size(), 12, Color(0.55, 0.98, 0.84)))
	iv.add_child(_mk_label("Elevator Shafts Linked: %d" % ug.unlocked_elevators.size(), 12, Color(0.45, 0.94, 1.0)))
	iv.add_child(HSeparator.new())
	iv.add_child(_mk_label("L-5 Forgotten Civilization:", 13, Color(0.86, 0.68, 1.0)))
	iv.add_child(_mk_label("• Ancient Switches: %d / 2" % ug.ruins_switches.size(), 11, Color(0.82, 0.90, 0.98)))
	iv.add_child(_mk_label("• Energy Conduit: %s" % ("REPAIRED" if ug.ruins_machine_repaired else "Damaged"), 11, Color(0.55, 0.98, 0.84) if ug.ruins_machine_repaired else Color(1.0, 0.76, 0.42)))
	iv.add_child(_mk_label("• Aethron Sentinel: %s" % ("DEFEATED" if ug.aethron_defeated else "Active Guard"), 11, Color(0.45, 0.98, 0.82) if ug.aethron_defeated else Color(1.0, 0.48, 0.56)))
	iv.add_child(_mk_label("• Ancient Tech Core: %s" % ("CLAIMED" if ug.aethron_core_claimed else "Unclaimed"), 11, Color(1.0, 0.88, 0.42)))
	iv.add_child(HSeparator.new())
	iv.add_child(_mk_label("Legend: Mint=Up · Violet=Down · Cyan=Shortcut · Amber=Wall", 11, Color(0.70, 0.80, 0.92)))


func select_companion(uid: String) -> void:
	comp_selected = uid
	comp_msg = ""
	if is_open() and active_tab == "companions":
		refresh()


## Companion tab button: run the action, show the result line, redraw.
func companion_action(action: String, uid := "", arg: Variant = null) -> String:
	if action == "tab":
		comp_tab = String(arg)
		comp_msg = ""
		if is_open() and active_tab == "companions":
			refresh()
		return ""
	var err: String = host.companion_ctl.ui_action(action, uid, arg)
	comp_msg = err if err != "" else "Done: %s" % action.replace("_", " ")
	comp_msg_bad = err != ""
	if is_open() and active_tab == "companions":
		refresh()
	return err


## Phase 4M: open the Industry window on a sub-tab (C at a Research Station, etc.).
func open_industry(tab := "overview") -> void:
	ind_tab = tab
	ind_msg = ""
	if is_open() and active_tab == "industry":
		refresh()
	else:
		open_panel("industry")


## Industry tab button: run the action through IndustryController, show the result line, redraw.
func industry_action(action: String, a: Variant = "", b: Variant = "") -> String:
	if action == "tab":
		ind_tab = String(a)
		ind_msg = ""
		if is_open() and active_tab == "industry":
			refresh()
		return ""
	var err: String = host.industry_ctl.ui_action(action, a, b)
	ind_msg = err if err != "" else "Done: %s" % action
	ind_msg_bad = err != ""
	if is_open() and active_tab == "industry":
		refresh()
	return err


## Web QA: centres of the Companion / Industry tab's action buttons (real mouse clicks).
func _comp_button_points() -> Dictionary:
	var out := {}
	if not is_open() or not (active_tab in ["companions", "industry", "ug_map", "habitat_fabricator", "habitat_ship_console"]):
		return out
	for b in _body_host.find_children("Act_*", "Button", true, false):
		var btn := b as Button
		if btn.is_visible_in_tree() and not btn.is_queued_for_deletion() and not _is_dying(btn):
			var c := btn.get_global_rect().get_center()
			out[String(btn.name)] = [snappedf(c.x, 0.1), snappedf(c.y, 0.1), btn.disabled]
	return out


func _is_dying(n: Node) -> bool:
	var p := n
	while p != null and p != _body_host:
		if p.is_queued_for_deletion():
			return true
		p = p.get_parent()
	return false


func debug() -> Dictionary:
	return {
		"comp_buttons": _comp_button_points(),
		"comp_selected": comp_selected,
		"comp_tab": comp_tab,
		"comp_msg": comp_msg,
		"ind_tab": ind_tab,
		"ind_msg": ind_msg,
		"open": is_open(),
		"tab": active_tab,
		"inv_filter": inv_filter,
		"craft_cat": craft_cat,
		"codex_selected": codex_selected_id,
		"map_layer": map_selected_layer,
		"map_msg": map_msg,
		"map_view": WorldMap4T.last_view if (is_open() and active_tab == "ug_map" and map_selected_layer == "surface") else {},
		"codex_discovered": host.state.res4j.discovered_count() if (host and host.state and host.state.res4j) else 0,
	}
