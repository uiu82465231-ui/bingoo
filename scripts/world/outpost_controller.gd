class_name OutpostController
extends Node3D
## Phase 4H Outpost World Controller owned by ForestLanding.
## Manages interactive Build Mode ([B]), rotated footprint ghost preview,
## power-link radius indicator, placed structure visuals (decoupled from state),
## interaction prompts ([E]/[C]/[U]), and Cargo Locker recipe selector ([Tab]).

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")

const SPRITE_DIR := "res://assets/sprites/outpost/"

var host        # ForestLanding
var build_mode := false
var selected_module_idx := 0
var build_elevation := 0
var ghost_pos := Vector3(4.5, 0.0, 3.8)
var ghost_rot_deg := 0.0
var _use_mouse_aim := true
var _last_valid := {"ok": false, "reason": ""}

var _ghost_root: Node3D
var _ghost_box: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _ghost_ring: MeshInstance3D
var _ghost_sprite: Sprite3D
var _build_panel: PanelContainer
var _build_title: Label
var _build_mats: Label
var _build_status: Label
var _build_hint: Label

var _nodes: Dictionary = {}   # sid -> {root, prop, label, light, anim_t}
var _tex_cache: Dictionary = {}
var _t := 0.0

## Phase 4M Build Mode categories ([9] next category) and search ([0] type a name, Enter / Esc).
var category_idx := 0
var search_text := ""
var search_active := false
var _search_edit: LineEdit
var _build_cats: Label
const LEGACY_CATEGORY := {
	"field_storage": "storage", "power_unit": "power", "water_condenser": "basic", "grow_bed": "basic",
	"material_processor": "production", "alloy_furnace": "production", "bio_reactor": "production",
	"portable_light_beacon": "underground", "underground_shelter": "underground", "air_purifier": "underground",
	"reinforced_support": "underground", "mining_elevator": "underground", "emergency_supply_locker": "underground",
	"underground_power_relay": "power",
}
var locker_recipe_idx := 0
var elevator_dest_idx := 0


func setup(p_host) -> void:
	host = p_host
	_build_ghost()
	_build_hud()


func on_home() -> bool:
	return host != null and host.state.planet_id == Phase2BState.HOME


func active_layer() -> String:
	if host != null and host.state != null and host.state.ug != null:
		return host.state.ug.current_layer
	return "surface"


## Every module Build Mode can show on this layer: the outpost order first (unchanged), then the
## Phase 4M industrial buildings (locked ones too; their ghost says which research unlocks them).
func full_module_order() -> Array:
	var ug := active_layer() != "surface"
	var out: Array = OutpostState.build_order(ug).duplicate()
	if host != null and host.state != null and host.state.ind != null:
		out.append_array(host.state.ind.buildings_in("", ug))
	if not ug:
		out.append_array(OutpostState.DEFENSE_ORDER)   # Phase 4O defense buildings (surface)
	out.append_array(OutpostState.CONSTRUCTION_ORDER)  # Phase 4P multi-level construction
	return out


func categories() -> Array:
	var out: Array = ["all"]
	if host != null and host.state != null and host.state.ind != null:
		out.append_array(host.state.ind.categories())
	out.append("defense")
	out.append("construction")
	return out


func current_category() -> String:
	var cats := categories()
	return String(cats[category_idx % cats.size()])


func module_category(mid: String) -> String:
	if OutpostState.is_construction_module(mid):
		return "construction"
	if host.state.outpost.is_defense_module(mid):
		return "defense"
	if OutpostState.is_habitat_module(mid):
		return "companion"
	if LEGACY_CATEGORY.has(mid):
		return String(LEGACY_CATEGORY[mid])
	if host.state.ind.is_industrial(mid):
		return String(host.state.ind.bdef(mid).get("category", "basic"))
	return "basic"


func active_module_order() -> Array:
	var cat := current_category()
	var q := search_text.strip_edges().to_lower()
	var out: Array = []
	for mid in full_module_order():
		# A search looks through every category (the category only narrows browsing).
		if q == "" and cat != "all" and module_category(String(mid)) != cat:
			continue
		if q != "" and not String(host.state.outpost.module_def(String(mid)).get("name", mid)).to_lower().contains(q) and not String(mid).contains(q):
			continue
		out.append(mid)
	return out


func selected_module_id() -> String:
	var order := active_module_order()
	if order.is_empty():
		return ""
	return String(order[selected_module_idx % order.size()])


func is_industrial_selected() -> bool:
	var mid := selected_module_id()
	return mid != "" and host.state.ind.is_industrial(mid)


func _tex(fname: String) -> Texture2D:
	if not _tex_cache.has(fname):
		var p := SPRITE_DIR + fname
		var id := fname.get_basename()
		var key := "dock_" + id.trim_suffix("_glow")
		var art := SpriteManifest.study_texture(key)
		if art:
			# The enamel and luminous segments are painted in one pass.
			_tex_cache[fname] = null if id.ends_with("_glow") else art
		else:
			_tex_cache[fname] = load(p) if ResourceLoader.exists(p) else null
	return _tex_cache[fname]


func _build_ghost() -> void:
	_ghost_root = Node3D.new()
	_ghost_root.name = "BuildGhost"
	_ghost_root.visible = false
	add_child(_ghost_root)

	_ghost_box = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.3, 0.14, 1.0)
	_ghost_box.mesh = bm
	_ghost_box.position.y = 0.08
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.albedo_color = Color(0.28, 0.96, 0.72, 0.48)
	_ghost_box.material_override = _ghost_mat
	_ghost_root.add_child(_ghost_box)

	_ghost_sprite = Sprite3D.new()
	_ghost_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_ghost_sprite.pixel_size = 0.018
	_ghost_sprite.position = Vector3(0.0, 0.85, 0.0)
	_ghost_sprite.modulate = Color(0.75, 1.0, 0.92, 0.78)
	_ghost_sprite.no_depth_test = false
	_ghost_root.add_child(_ghost_sprite)

	_ghost_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 7.38
	tm.outer_radius = 7.52
	tm.rings = 32
	tm.ring_segments = 8
	_ghost_ring.mesh = tm
	_ghost_ring.position.y = 0.06
	var rmat := StandardMaterial3D.new()
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(0.32, 0.88, 1.0, 0.55)
	_ghost_ring.material_override = rmat
	_ghost_ring.visible = false
	_ghost_root.add_child(_ghost_ring)


func _build_hud() -> void:
	var root: Control = host.hud.get_node("Root")
	_build_panel = PanelContainer.new()
	_build_panel.name = "BuildModePanel"
	_build_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_panel.offset_left = -280
	_build_panel.offset_right = 280
	# Keep the lower edge above Quickbar (-79), including when search adds a row.
	_build_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_build_panel.offset_top = -208
	_build_panel.offset_bottom = -86
	_build_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.025, 0.04, 0.08, 0.90)
	sb.border_color = Color(0.36, 0.92, 0.82, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	_build_panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	_build_panel.add_child(vb)
	_build_title = _mk_label(vb, "BUILD MODE", 14, Color(0.55, 0.98, 0.88))
	_build_mats = _mk_label(vb, "Materials", 12, Color(0.92, 0.95, 1.0))
	_build_status = _mk_label(vb, "Ready", 12, Color(0.45, 0.96, 0.72))
	_build_cats = _mk_label(vb, "", 11, Color(0.62, 0.86, 1.0))
	_search_edit = LineEdit.new()
	_search_edit.name = "BuildSearch"
	_search_edit.placeholder_text = "Search buildings ([0]) - type, Enter to keep, Esc to clear"
	_search_edit.visible = false
	_search_edit.add_theme_font_size_override("font_size", 12)
	_search_edit.text_changed.connect(_on_search_changed)
	_search_edit.text_submitted.connect(func(_t: String) -> void: end_search(false))
	vb.add_child(_search_edit)
	_build_hint = _mk_label(vb, "[1-7 / Tab] Module · [9] Category · [0] Search · [Z] Rotate · [LMB / E] Place · [RMB / B / Esc] Cancel", 11, Color(0.75, 0.84, 0.95))
	_build_panel.visible = false
	root.add_child(_build_panel)


func _mk_label(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06))
	l.add_theme_constant_override("outline_size", 4)
	parent.add_child(l)
	return l


# --- Build Mode Lifecycle & Input ------------------------------------------

func toggle_build_mode() -> void:
	if build_mode:
		exit_build_mode()
		return
	if not on_home():
		host.hud.show_toast("Outpost building is available on Verdant moon", 2.2)
		return
	if host.rover_ctl.driving or host.drone_ctl.flying() or host.state.uw.diving:
		host.hud.show_toast("Exit vehicle / dive / drone to enter Build Mode", 2.0)
		return
	if host.state.location == "ship":
		host.hud.show_toast("Step outside the ship to build your outpost", 2.0)
		return
	if host.state.in_dungeon():
		host.hud.show_toast("No building inside ancient sites", 2.0)
		return
	build_mode = true
	host.player.build_mode_active = true
	host.player.click_orders.cancel()
	var aim: Vector3 = host.player.aim_dir
	if aim.length() < 0.1:
		aim = Vector3(1.0, 0.0, 0.0)
	ghost_pos = host.player.global_position + aim.normalized() * 2.4
	ghost_pos.y = CaveGenerator.layer_y(active_layer())
	_ghost_root.visible = true
	_build_panel.visible = true
	_refresh_ghost()


func exit_build_mode() -> void:
	if not build_mode:
		return
	build_mode = false
	if host and host.player:
		host.player.build_mode_active = false
	_ghost_root.visible = false
	_build_panel.visible = false


func set_ghost_for_test(module_id: String, pos: Vector3, rot_deg: float) -> void:
	var order := active_module_order()
	var idx := order.find(module_id)
	if idx < 0 and full_module_order().has(module_id):
		# Not in the current category / search: show everything again.
		category_idx = 0
		search_text = ""
		order = active_module_order()
		idx = order.find(module_id)
	if idx >= 0:
		selected_module_idx = idx
	ghost_pos = Vector3(pos.x, CaveGenerator.layer_y(active_layer()), pos.z)
	ghost_rot_deg = rot_deg
	_use_mouse_aim = false
	_refresh_ghost()


func _on_search_changed(t: String) -> void:
	search_text = t
	selected_module_idx = 0
	_refresh_ghost()


func begin_search() -> void:
	search_active = true
	_search_edit.visible = true
	_search_edit.text = search_text
	_search_edit.grab_focus()
	host.player.use_sim_input = true
	host.player.sim_move = Vector2.ZERO


func end_search(clear: bool) -> void:
	if clear:
		search_text = ""
		_search_edit.text = ""
	search_active = false
	_search_edit.release_focus()
	_search_edit.visible = search_text != ""
	host.player.use_sim_input = false
	selected_module_idx = 0
	_refresh_ghost()


## Test/automation hook: same as typing into the search box.
func set_search(t: String) -> void:
	search_text = t
	if _search_edit:
		_search_edit.text = t
		_search_edit.visible = t != ""
	selected_module_idx = 0
	_refresh_ghost()


func next_category() -> void:
	category_idx = (category_idx + 1) % categories().size()
	selected_module_idx = 0
	_refresh_ghost()


func handle_build_input(pressed: Callable) -> bool:
	if not build_mode:
		if pressed.call(&"build_mode"):
			toggle_build_mode()
			return true
		return false
	if search_active:
		if pressed.call(&"star_map_close"):
			end_search(true)
		return true
	if pressed.call(&"build_category"):
		next_category()
		return true
	if pressed.call(&"build_search"):
		begin_search()
		return true
	if pressed.call(&"build_mode") or pressed.call(&"star_map_close") or pressed.call(&"click_order"):
		exit_build_mode()
		return true
	if pressed.call(&"cycle_recipe"):
		selected_module_idx = (selected_module_idx + 1) % maxi(1, active_module_order().size())
		_refresh_ghost()
	elif pressed.call(&"fixture_1"):
		selected_module_idx = 0
		_refresh_ghost()
	elif pressed.call(&"fixture_2"):
		selected_module_idx = 1
		_refresh_ghost()
	elif pressed.call(&"fixture_3"):
		selected_module_idx = 2
		_refresh_ghost()
	elif pressed.call(&"fixture_4"):
		selected_module_idx = 3
		_refresh_ghost()
	elif pressed.call(&"fixture_5"):
		selected_module_idx = 4
		_refresh_ghost()
	elif pressed.call(&"fixture_6"):
		selected_module_idx = 5
		_refresh_ghost()
	elif pressed.call(&"fixture_7"):
		selected_module_idx = 6
		_refresh_ghost()
	if pressed.call(&"build_level_up"):
		build_elevation = mini(ConstructionState.MAX_ELEVATION, build_elevation + 1)
		_refresh_ghost()
	elif pressed.call(&"build_level_down"):
		build_elevation = maxi(0, build_elevation - 1)
		_refresh_ghost()
	if pressed.call(&"build_rotate"):
		# Industrial and construction parts face 90 deg grid directions; legacy outpost modules keep 45 deg steps.
		var grid_rot := is_industrial_selected() or OutpostState.is_construction_module(selected_module_id())
		ghost_rot_deg = fmod((IndustryState.snap_rot(ghost_rot_deg) if grid_rot else ghost_rot_deg) + (90.0 if grid_rot else 45.0), 360.0)
		_refresh_ghost()
	if pressed.call(&"shoot") or pressed.call(&"interact"):
		confirm_placement()
		return true
	return true


func confirm_placement() -> Dictionary:
	var mid := selected_module_id()
	if mid == "":
		host.hud.show_toast("No building matches the search", 2.0)
		return {"ok": false, "reason": "No building selected"}
	var lid := active_layer()
	if host.state.ind.is_industrial(mid):
		ghost_pos = host.state.ind.snap(mid, ghost_pos)
		ghost_rot_deg = IndustryState.snap_rot(ghost_rot_deg)
	elif OutpostState.is_construction_module(mid):
		ghost_pos = Vector3(roundf(ghost_pos.x), ConstructionState.elevation_y(lid, build_elevation), roundf(ghost_pos.z))
		ghost_rot_deg = IndustryState.snap_rot(ghost_rot_deg)
	ghost_pos.y = ConstructionState.elevation_y(lid, build_elevation)
	var op: OutpostState = host.state.outpost
	var res: Dictionary = op.place_module(mid, ghost_pos, ghost_rot_deg, host.state.bag, host.state.locker, lid, build_elevation)
	if not res.ok:
		host.hud.show_toast("Cannot place: %s" % String(res.reason), 2.5)
		_refresh_ghost()
		return res
	SfxSynthScript.play_tone(self, &"deposit")
	ActionJuiceScript.spawn_burst(self, ghost_pos + Vector3(0.0, 0.4, 0.0), Color(0.38, 0.98, 0.82, 0.9), 12, 2.2, 0.12, 0.45)
	var mname := String(op.module_def(mid).get("name", mid))
	if mid == "mining_elevator":
		host.hud.show_toast("Built %s! Fast travel unlocked across discovered layers ([E] Travel · [Tab] Target)" % mname, 3.2)
	else:
		host.hud.show_toast("Built %s (%s · Lv%d)" % [mname, String(res.id), build_elevation], 2.5)
	sync_all()
	if host.industry_ctl:
		host.industry_ctl.sync_all()
	if host.construction_ctl:
		host.construction_ctl.sync_all()
	if host.defense_ctl:
		host.defense_ctl.sync_all()
	var fc: Variant = host.get("frontier_ctl")
	if fc != null:
		fc.s5_yield_to_structures()   # Sprint 5: scatter scenery gives way to the new building
	host._autosave("outpost_build")
	_refresh_ghost()
	return res


func _update_ghost_from_mouse() -> void:
	if not _use_mouse_aim or host.camera_rig == null or host.camera_rig.camera == null:
		return
	var vp: Viewport = host.get_viewport()
	if vp == null:
		return
	var mp: Vector2 = vp.get_mouse_position()
	var cam: Camera3D = host.camera_rig.camera
	var from := cam.project_ray_origin(mp)
	var dir := cam.project_ray_normal(mp)
	var ly := ConstructionState.elevation_y(active_layer(), build_elevation)
	if absf(dir.y) > 0.001:
		var hit_t := (ly - from.y) / dir.y
		if hit_t > 0.1 and hit_t < 120.0:
			var p := from + dir * hit_t
			# Clamp build placement within reasonable reach of explorer (7.5m)
			var delta_xz := Vector2(p.x - host.player.global_position.x, p.z - host.player.global_position.z)
			if delta_xz.length() > 7.5:
				delta_xz = delta_xz.normalized() * 7.5
			ghost_pos = Vector3(host.player.global_position.x + delta_xz.x, ly, host.player.global_position.z + delta_xz.y)


func _refresh_ghost() -> void:
	if not build_mode:
		return
	var mid := selected_module_id()
	var lid := active_layer()
	var cats := categories()
	var cparts := PackedStringArray()
	for i in cats.size():
		var cn := String(cats[i]).capitalize()
		cparts.append("[%s]" % cn if i == category_idx % cats.size() else cn)
	_build_cats.text = "Category [9]: " + " ".join(cparts) + ("   Search: \"%s\"" % search_text if search_text != "" else "")
	if mid == "":
		_build_title.text = "BUILD: no building matches \"%s\" in %s" % [search_text, current_category().capitalize()]
		_build_mats.text = ""
		_build_status.text = "Press [0] to change the search, [9] for another category"
		_build_status.add_theme_color_override("font_color", Color(1.0, 0.72, 0.36))
		_ghost_root.visible = false
		return
	_ghost_root.visible = true
	if host.state.ind.is_industrial(mid):
		ghost_pos = host.state.ind.snap(mid, ghost_pos)
		ghost_rot_deg = IndustryState.snap_rot(ghost_rot_deg)
	elif OutpostState.is_construction_module(mid):
		ghost_pos = Vector3(roundf(ghost_pos.x), ConstructionState.elevation_y(lid, build_elevation), roundf(ghost_pos.z))
		ghost_rot_deg = IndustryState.snap_rot(ghost_rot_deg)
	var ly := ConstructionState.elevation_y(lid, build_elevation)
	var op: OutpostState = host.state.outpost
	var mdef: Dictionary = op.module_def(mid)
	var fp_arr: Array = mdef.get("footprint", [1.3, 1.0])
	var bm := _ghost_box.mesh as BoxMesh
	bm.size = Vector3(float(fp_arr[0]), 0.14, float(fp_arr[1]))
	ghost_pos.y = ly
	_ghost_root.global_position = Vector3(ghost_pos.x, ly, ghost_pos.z)
	_ghost_box.rotation_degrees.y = -ghost_rot_deg
	_ghost_ring.visible = mid in ["power_unit", "water_condenser", "material_processor", "alloy_furnace", "bio_reactor", "underground_power_relay", "air_purifier", "portable_light_beacon",
		"feeding_station", "companion_rest_pad", "creature_habitat", "creature_medical_station"]

	var sprite_name: String = String({
		"field_storage": "outpost_storage_idle.png",
		"power_unit": "outpost_power_active.png",
		"water_condenser": "outpost_condenser_active.png",
		"grow_bed": "outpost_grow_empty.png",
		"material_processor": "material_processor.png",
		"alloy_furnace": "alloy_furnace.png",
		"bio_reactor": "bio_reactor.png",
		"portable_light_beacon": "portable_light_beacon.png",
		"underground_shelter": "underground_shelter.png",
		"air_purifier": "air_purifier.png",
		"reinforced_support": "reinforced_support.png",
		"mining_elevator": "mining_elevator.png",
		"emergency_supply_locker": "emergency_supply_locker.png",
		"underground_power_relay": "underground_power_relay.png",
	}.get(mid, "habitat_%s.png" % mid if OutpostState.is_habitat_module(mid) else "outpost_storage_idle.png"))
	_ghost_sprite.texture = _tex(sprite_name) if not host.state.ind.is_industrial(mid) and not op.is_defense_module(mid) and not OutpostState.is_construction_module(mid) else null

	var v: Dictionary = op.validate_placement(mid, ghost_pos, ghost_rot_deg, "", lid, build_elevation)
	var mb: Dictionary = op.material_breakdown(mid, host.state.bag, host.state.locker)
	_last_valid = v if not v.ok else ({"ok": true, "reason": "", "zone": v.zone} if mb.ok else {"ok": false, "reason": "Need: %s" % mb.missing_text})
	var good: bool = _last_valid.ok == true
	_ghost_mat.albedo_color = Color(0.28, 0.96, 0.72, 0.50) if good else Color(1.0, 0.28, 0.34, 0.55)
	_ghost_sprite.modulate = Color(0.78, 1.0, 0.92, 0.80) if good else Color(1.0, 0.45, 0.48, 0.72)

	var order := active_module_order()
	var mode_tag := "UG BUILD" if lid != "surface" else "BUILD"
	var facing := ""
	if host.state.ind.is_industrial(mid):
		facing = "  ·  Faces %s" % ["East", "South", "West", "North"][IndustryState.rot_index(ghost_rot_deg)]
		if not host.state.ind.is_unlocked(mid):
			mode_tag += " (LOCKED)"
	var elev_tag := "  ·  Lv%d (+%.1fm) [[/]]" % [build_elevation, float(build_elevation) * ConstructionState.ELEVATION_STEP_M]
	_build_title.text = "%s [%d/%d]: %s  ·  Rot %d°%s%s" % [mode_tag, (selected_module_idx % order.size()) + 1, order.size(), String(mdef.get("name", mid)), int(ghost_rot_deg), facing, elev_tag]
	var mparts := PackedStringArray()
	for e in mb.entries:
		var iname := String(host._db.item(e.item_id).get("name", e.item_id)).split(" ")[0]
		var src := "Bag %d+Locker %d" % [e.bag, e.locker] if e.locker > 0 else "Bag %d" % e.bag
		mparts.append("%s %d/%d (%s)" % [iname, e.total, e.need, src])
	_build_mats.text = "Cost: " + "  ·  ".join(mparts)
	if good:
		_build_status.text = "VALID (%s) — Ready to place" % String(v.get("zone", "Outpost"))
		_build_status.add_theme_color_override("font_color", Color(0.45, 0.96, 0.72))
	else:
		_build_status.text = "BLOCKED: %s" % String(_last_valid.reason)
		_build_status.add_theme_color_override("font_color", Color(1.0, 0.42, 0.46))


# --- Placed Structures Rendering & Sync ------------------------------------

func sync_all() -> void:
	var show := on_home()
	var structs: Dictionary = host.state.outpost.structures
	# Remove deleted nodes
	var to_del := []
	for sid in _nodes:
		if not structs.has(sid):
			to_del.append(sid)
	for sid in to_del:
		var rec: Dictionary = _nodes[sid]
		if is_instance_valid(rec.root):
			rec.root.queue_free()
		_nodes.erase(sid)
	# Spawn or update existing structures (strictly isolated by active layer!)
	var cur_layer := active_layer()
	for sid in structs:
		var s: Dictionary = structs[sid]
		if host.state.outpost.is_industrial_module(String(s.module_id)) or host.state.outpost.is_defense_module(String(s.module_id)) or OutpostState.is_construction_module(String(s.module_id)):
			continue      # drawn by IndustryController / DefenseController / ConstructionController
		if not _nodes.has(sid):
			_nodes[sid] = _spawn_structure_node(s)
		var rec: Dictionary = _nodes[sid]
		var same_layer := String(s.get("layer_id", "surface")) == cur_layer
		var vis := show and same_layer
		rec.root.visible = vis
		rec.root.process_mode = Node.PROCESS_MODE_INHERIT if vis else Node.PROCESS_MODE_DISABLED
		rec.root.global_position = s.position
		if vis:
			_update_structure_visual(s, rec)


func _spawn_structure_node(s: Dictionary) -> Dictionary:
	var mid := String(s.module_id)
	var sid := String(s.id)
	var root := Node3D.new()
	root.name = "Outpost_" + sid
	add_child(root)
	root.global_position = s.position

	# Visual billboard sprite + additive glow child
	var spr := Sprite3D.new()
	spr.name = "Sprite"
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.pixel_size = 0.0185
	spr.position = Vector3(0.0, 0.85, 0.0)
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	root.add_child(spr)

	var glow := Sprite3D.new()
	glow.name = "Glow"
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.pixel_size = 0.0185
	glow.position = Vector3(0.0, 0.85, 0.02)
	glow.shaded = false
	glow.render_priority = 2
	root.add_child(glow)

	# Compact ground contact plate rotated to match module rotation
	var fp_arr: Array = host.state.outpost.module_def(mid).get("footprint", [1.3, 1.0])
	var pad := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(float(fp_arr[0]), 0.06, float(fp_arr[1]))
	pad.mesh = pm
	pad.position.y = 0.03
	pad.rotation_degrees.y = -float(s.rotation_deg)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.14, 0.18, 0.25)
	pmat.roughness = 0.85
	pad.material_override = pmat
	root.add_child(pad)

	# Inner collider (slightly inset so explorer walks comfortably around walkways)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.rotation_degrees.y = -float(s.rotation_deg)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(0.55, float(fp_arr[0]) * 0.62), 0.9, maxf(0.55, float(fp_arr[1]) * 0.62))
	cs.shape = box
	cs.position.y = 0.45
	body.add_child(cs)
	root.add_child(body)

	# Interactable
	var it := Interactable.new()
	it.name = "Use"
	it.kind = "outpost_" + mid
	it.target_id = sid
	it.range_m = 2.15
	it.prompt = String(host.state.outpost.module_def(mid).get("name", mid))
	root.add_child(it)

	# Status Label3D (always readable even with flashlight off)
	var lbl := Label3D.new()
	lbl.name = "StatusLabel"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.009
	lbl.font_size = 24
	lbl.outline_size = 8
	lbl.position = Vector3(0.0, 1.72, 0.0)
	lbl.no_depth_test = true
	root.add_child(lbl)

	# Soft omni status light (amber working / mint ready)
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 0.9, 0.3)
	light.omni_range = 3.2
	light.light_energy = 0.0
	root.add_child(light)

	return {"root": root, "spr": spr, "glow": glow, "lbl": lbl, "light": light, "pose": ""}


func _update_structure_visual(s: Dictionary, rec: Dictionary) -> void:
	var mid := String(s.module_id)
	var pose := ""
	var text := ""
	var col := Color(0.84, 0.90, 0.98)
	var lcol := Color(1.0, 0.70, 0.22)
	var lenergy := 0.0

	match mid:
		"field_storage":
			var box: Inventory = s.storage
			var has_items := not box.is_empty()
			pose = "outpost_storage_ready" if has_items else "outpost_storage_idle"
			text = "STORAGE %d/%d (%d items)" % [box.stacks.size(), box.slots, box.total()]
			col = Color(0.48, 0.98, 0.84) if has_items else Color(0.76, 0.84, 0.94)
			lcol = Color(0.32, 0.96, 0.80)
			lenergy = 0.55 if has_items else 0.15
		"power_unit":
			var pms := int(s.power_ms)
			var op_p: OutpostState = host.state.outpost
			var linked: int = op_p.connected_machines(String(s.id)).size()
			pose = "outpost_power_active" if pms > 0 else "outpost_power_idle"
			text = "POWER %ds · %d linked" % [int(ceil(float(pms) / 1000.0)), linked] if pms > 0 else "POWER EMPTY · %d linked" % linked
			col = Color(1.0, 0.78, 0.32) if pms > 0 else Color(0.72, 0.78, 0.88)
			lcol = Color(1.0, 0.68, 0.22)
			lenergy = (0.85 + 0.20 * sin(_t * 5.0)) if pms > 0 else 0.0
		"water_condenser":
			var wu := int(s.water_units)
			var wcap := int(host.state.outpost.module_def(mid).get("water_capacity", 4))
			var pwr: bool = s.get("powered", false) == true
			if wu >= wcap:
				pose = "outpost_condenser_ready"
				text = "WATER %d/%d · FULL" % [wu, wcap]
				col = Color(0.45, 0.98, 0.86)
				lcol = Color(0.35, 0.96, 0.84)
				lenergy = 0.85
			elif pwr:
				pose = "outpost_condenser_active"
				var pct := int(round(100.0 * float(s.progress_ms) / float(host.state.outpost.module_def(mid).get("cycle_ms", 20000))))
				text = "WATER %d/%d · WORKING %d%%" % [wu, wcap, pct]
				col = Color(1.0, 0.80, 0.34)
				lcol = Color(1.0, 0.68, 0.22)
				lenergy = 0.72 + 0.18 * sin(_t * 4.5)
			elif wu > 0:
				pose = "outpost_condenser_ready"
				text = "WATER %d/%d · READY (NO PWR)" % [wu, wcap]
				col = Color(0.48, 0.95, 0.86)
				lcol = Color(0.35, 0.96, 0.84)
				lenergy = 0.55
			else:
				pose = "outpost_condenser_idle"
				text = "WATER 0/%d · NEEDS POWER" % wcap
				col = Color(0.72, 0.78, 0.88)
				lenergy = 0.0
		"grow_bed":
			var st := int(s.grow_stage)
			var stages := ["empty", "seeded", "sprout", "growing", "ready"]
			pose = "outpost_grow_" + stages[clampi(st, 0, 4)]
			if st == 0:
				text = "GROW BED · EMPTY"
				col = Color(0.74, 0.82, 0.92)
			elif st == 1:
				text = "GROW BED · NEEDS WATER"
				col = Color(1.0, 0.78, 0.36)
				lcol = Color(1.0, 0.68, 0.22)
				lenergy = 0.35
			elif st < 4:
				var pct := int(round(100.0 * float(s.grow_ms) / float(host.state.outpost.module_def(mid).get("grow_ms", 30000))))
				text = "GROW BED · GROWING %d%%" % pct
				col = Color(0.52, 0.94, 0.78)
				lcol = Color(1.0, 0.72, 0.28)
				lenergy = 0.50
			else:
				text = "GROW BED · READY (x%d)" % int(s.produce_pending)
				col = Color(0.48, 0.98, 0.84)
				lcol = Color(0.40, 0.98, 0.82)
				lenergy = 0.90 + 0.20 * sin(_t * 4.0)
		"material_processor", "alloy_furnace", "bio_reactor":
			pose = mid
			var op_m: OutpostState = host.state.outpost
			var mdef := op_m.module_def(mid)
			var mshort := String(mdef.get("short", mid)).to_upper()
			var rec_d := op_m.machine_recipe(s)
			var cyc := maxi(1000, int(rec_d.get("cycle_ms", 12000)))
			var ou := int(s.get("output_units", 0))
			var ib := int(s.get("input_batches", 0))
			var st_m := String(s.get("status", "idle"))
			lcol = Color(1.0, 0.54, 0.18) if mid == "alloy_furnace" else (Color(0.32, 0.98, 0.84) if mid == "bio_reactor" else Color(0.38, 0.88, 1.0))
			var mode := "working" if st_m == "working" else ("ready" if ou > 0 else st_m)
			if mode in ["working","ready","no_power"] and SpriteManifest.study_texture("dock_" + mid + "_" + mode):
				pose += "_" + mode
			if st_m == "working":
				var pct := int(round(100.0 * float(s.get("progress_ms", 0)) / float(cyc)))
				text = "%s · %s %d%% (Q:%d · Out:%d)" % [mshort, String(rec_d.get("label", "Work")), pct, ib, ou]
				col = Color(1.0, 0.84, 0.36) if mid == "alloy_furnace" else Color(0.45, 0.98, 0.88)
				lenergy = 1.05 + 0.28 * sin(_t * 6.5)
				if fmod(_t + float(String(s.id).hash() % 11) * 0.17, 0.55) < 0.03 and is_inside_tree():
					ActionJuiceScript.spawn_burst(self, (s.position as Vector3) + Vector3(0.0, 1.05, 0.15), lcol, 3, 1.2, 0.08, 0.35)
			elif ou > 0:
				text = "%s · READY x%d (%s)" % [mshort, ou, String(rec_d.get("label", ""))]
				col = Color(0.48, 1.0, 0.84)
				lenergy = 0.88
			elif st_m == "no_power":
				text = "%s · NEEDS POWER (Q:%d)" % [mshort, ib]
				col = Color(1.0, 0.45, 0.42)
				lenergy = 0.15
			else:
				text = "%s · IDLE (%s)" % [mshort, String(rec_d.get("label", ""))]
				col = Color(0.74, 0.82, 0.92)
				lenergy = 0.22

		"portable_light_beacon":
			pose = "portable_light_beacon"
			text = "LIGHT BEACON · ILLUMINATING"
			col = Color(1.0, 0.88, 0.48)
			lcol = Color(1.0, 0.86, 0.48)
			lenergy = 2.3 + 0.18 * sin(_t * 3.5)
			(rec.light as OmniLight3D).omni_range = 13.0
		"underground_shelter":
			var sbox: Inventory = s.storage
			pose = "underground_shelter"
			text = "SHELTER · SAFE ZONE (%d/%d slots)" % [sbox.stacks.size(), sbox.slots]
			col = Color(0.45, 0.98, 0.84)
			lcol = Color(0.42, 0.96, 0.84)
			lenergy = 1.45
			(rec.light as OmniLight3D).omni_range = 10.5
		"air_purifier":
			var ap_pwr: bool = s.get("powered", false) == true
			pose = "air_purifier"
			text = "AIR PURIFIER · %s" % ("BOOSTED 15m" if ap_pwr else "ACTIVE 10m")
			col = Color(0.42, 0.98, 1.0)
			lcol = Color(0.36, 0.96, 1.0)
			lenergy = 1.35 if ap_pwr else 0.85
			(rec.light as OmniLight3D).omni_range = 9.0
		"reinforced_support":
			pose = "reinforced_support"
			text = "REINFORCED SUPPORT · STABLE"
			col = Color(0.84, 0.88, 0.96)
			lcol = Color(0.68, 0.82, 0.96)
			lenergy = 0.45
		"mining_elevator":
			pose = "mining_elevator"
			var dest := selected_elevator_target()
			var dlabel := String(host.state.ug.layer_def(dest).get("short", dest.to_upper())) if dest != "surface" else "SURFACE"
			text = "MINING ELEVATOR -> %s" % dlabel
			col = Color(0.50, 0.96, 1.0)
			lcol = Color(0.45, 0.92, 1.0)
			lenergy = 1.6 + 0.25 * sin(_t * 4.0)
			(rec.light as OmniLight3D).omni_range = 8.0
		"emergency_supply_locker":
			var ebox: Inventory = s.storage
			pose = "emergency_supply_locker"
			text = "SUPPLY LOCKER %d/%d (%d items)" % [ebox.stacks.size(), ebox.slots, ebox.total()]
			col = Color(0.55, 0.98, 0.82)
			lcol = Color(0.42, 0.96, 0.78)
			lenergy = 0.75
		"underground_power_relay":
			var rpms := int(s.power_ms)
			var op_r: OutpostState = host.state.outpost
			var rlinked: int = op_r.connected_machines(String(s.id)).size()
			pose = "underground_power_relay"
			text = "POWER RELAY %ds · %d linked" % [int(ceil(float(rpms) / 1000.0)), rlinked] if rpms > 0 else "POWER RELAY EMPTY · %d linked" % rlinked
			col = Color(1.0, 0.80, 0.34) if rpms > 0 else Color(0.74, 0.80, 0.90)
			lcol = Color(1.0, 0.72, 0.26)
			lenergy = (1.15 + 0.22 * sin(_t * 5.0)) if rpms > 0 else 0.18
			(rec.light as OmniLight3D).omni_range = 9.0
		"feeding_station", "companion_rest_pad", "creature_habitat", "breeding_habitat", "advanced_incubator", "creature_medical_station":
			var hv := habitat_view(s)
			pose = "habitat_" + mid
			text = String(hv.label)
			col = hv.col
			lcol = hv.col
			lenergy = float(hv.energy) + 0.12 * sin(_t * 2.2)
			(rec.light as OmniLight3D).omni_range = 6.0

	if rec.pose != pose:
		rec.pose = pose
		(rec.spr as Sprite3D).texture = _tex(pose + ".png")
		(rec.glow as Sprite3D).texture = _tex(pose + "_glow.png")
	(rec.lbl as Label3D).text = text
	(rec.lbl as Label3D).modulate = col
	(rec.light as OmniLight3D).light_color = lcol
	(rec.light as OmniLight3D).light_energy = lenergy


func tick(delta: float) -> void:
	_t += delta
	if build_mode:
		_update_ghost_from_mouse()
		_refresh_ghost()
	sync_all()


# --- Outpost Interactions ([E], [C], [U]) ----------------------------------

func prompt_for(it: Interactable) -> String:
	if not it.kind.begins_with("outpost_"):
		return ""
	var sid := it.target_id
	if not host.state.outpost.structures.has(sid):
		return ""
	var s: Dictionary = host.state.outpost.structures[sid]
	match String(s.module_id):
		"field_storage":
			var box: Inventory = s.storage
			return "Field Storage (%d/%d slots, %d items) · [E] Deposit  [C] Withdraw  [U] Dismantle" % [box.stacks.size(), box.slots, box.total()]
		"power_unit":
			var sec := int(ceil(float(s.power_ms) / 1000.0))
			var op_l: OutpostState = host.state.outpost
			var linked: int = op_l.connected_machines(sid).size()
			return "Power Unit (%ds · %d linked) · [E] Insert cell (+60s)  [U] Dismantle" % [sec, linked]
		"water_condenser":
			var wu := int(s.water_units)
			var wcap := int(host.state.outpost.module_def("water_condenser").get("water_capacity", 4))
			if wu > 0:
				return "Water Condenser (%d/%d) · [E] Drink (+35 H2O)  [C] Bottle water  [U] Dismantle" % [wu, wcap]
			return "Water Condenser (0/%d · %s) · [U] Dismantle" % [wcap, "Working" if s.get("powered", false) else "Needs Power Unit"]
		"grow_bed":
			var st := int(s.grow_stage)
			if st == 0:
				return "Grow Bed (Empty) · [E] Plant Wetland pollen  [U] Dismantle"
			if st == 1:
				var rain_note := " · rain waters it" if String(s.get("layer_id", "surface")) == "surface" else ""
				return "Grow Bed (Dry) · [E] Water crop (Clean water or nearby Condenser%s)  [U] Dismantle" % rain_note
			if st < 4:
				return "Grow Bed (Growing...) · [U] Dismantle"
			return "Grow Bed (Ready x%d) · [E] Harvest Forest fruit" % int(s.produce_pending)
		"material_processor", "alloy_furnace", "bio_reactor":
			var op_p2: OutpostState = host.state.outpost
			var mname := String(op_p2.module_def(String(s.module_id)).get("name", s.module_id))
			var rec_p := op_p2.machine_recipe(s)
			var in_parts := PackedStringArray()
			for k in rec_p.get("inputs", {}):
				var iname := String(host._db.item(String(k)).get("name", String(k)))
				in_parts.append("%d %s" % [int(rec_p.inputs[k]), iname])
			var ou := int(s.get("output_units", 0))
			var ib := int(s.get("input_batches", 0))
			if ou > 0:
				return "%s (%s · Out %d · Q %d) · [E] Collect  [C] Load (%s)  [U] Dismantle" % [mname, String(rec_p.get("label", "")), ou, ib, "+".join(in_parts)]
			return "%s (%s · Q %d) · [E/C] Load (%s)  [Tab] Recipe  [U] Dismantle" % [mname, String(rec_p.get("label", "")), ib, "+".join(in_parts)]
		"portable_light_beacon":
			return "Portable Light Beacon (Safe Illumination 13m) · [U] Dismantle"
		"underground_shelter":
			var sbox2: Inventory = s.storage
			return "Underground Shelter (%d/%d slots) · [E] Rest (+HP/+O2) & Deposit  [C] Withdraw  [U] Dismantle" % [sbox2.stacks.size(), sbox2.slots]
		"air_purifier":
			return "Air Purifier (Neutralizes Toxic Gas & Heat · %s) · [U] Dismantle" % ("Boosted" if s.get("powered", false) else "Active")
		"reinforced_support":
			return "Reinforced Support Pillar · [U] Dismantle"
		"mining_elevator":
			var dest := selected_elevator_target()
			var dname := String(host.state.ug.layer_def(dest).get("name", "Surface")) if dest != "surface" else "Verdant Moon Surface"
			return "Mining Elevator · [E] Travel to %s  [Tab] Next Layer  [U] Dismantle" % dname
		"emergency_supply_locker":
			var ebox2: Inventory = s.storage
			return "Emergency Supply Locker (%d/%d slots, %d items) · [E] Deposit  [C] Withdraw  [U] Dismantle" % [ebox2.stacks.size(), ebox2.slots, ebox2.total()]
		"underground_power_relay":
			var rsec := int(ceil(float(s.power_ms) / 1000.0))
			var op_rl: OutpostState = host.state.outpost
			var rcnt: int = op_rl.connected_machines(sid).size()
			return "Underground Power Relay (%ds · %d linked) · [E] Insert cell (+60s)  [U] Dismantle" % [rsec, rcnt]
		"feeding_station":
			return "Feeding Station (%s) · [E] Stock creature food from bag  [U] Dismantle" % String(habitat_view(s).detail)
		"companion_rest_pad":
			return "Companion Rest Pad (%s) · [E] Open Habitat  [U] Dismantle" % String(habitat_view(s).detail)
		"creature_habitat":
			return "Creature Habitat (%s) · [E] Open Habitat  [C] House active companion here  [U] Dismantle" % String(habitat_view(s).detail)
		"breeding_habitat":
			return "Breeding Habitat (%s) · [E] Open Breeding  [U] Dismantle" % String(habitat_view(s).detail)
		"advanced_incubator":
			return "Advanced Incubator (%s) · [E] Open Breeding & eggs  [U] Dismantle" % String(habitat_view(s).detail)
		"creature_medical_station":
			return "Creature Medical Station (%s) · [E] Treat all (1 Lumina sap)  [U] Dismantle" % String(habitat_view(s).detail)
	return ""


## Label / prompt data for a Phase 4L-II habitat module.
func habitat_view(s: Dictionary) -> Dictionary:
	var cx: CompanionAdvanced = host.state.compx
	var sid := String(s.id)
	var mid := String(s.module_id)
	match mid:
		"feeding_station":
			var food: Inventory = cx._rec(sid).food
			var n := food.total()
			return {"label": "FEEDER · %d FOOD" % n if n > 0 else "FEEDER · EMPTY", "detail": "%d food" % n,
				"col": Color(0.62, 0.98, 0.56) if n > 0 else Color(1.0, 0.62, 0.42), "energy": 0.6 if n > 0 else 0.2}
		"creature_habitat":
			var a: Array = cx._rec(sid).assigned
			var kind := cx.habitat_kind(sid).to_upper()
			return {"label": "HABITAT %s · %d/%d" % [kind, a.size(), cx.capacity_of(sid)], "detail": "%s · %d/%d" % [kind.to_lower(), a.size(), cx.capacity_of(sid)],
				"col": Color(0.52, 0.96, 0.86), "energy": 0.75}
		"breeding_habitat":
			var busy: bool = not host.state.comp.breeding.is_empty()
			return {"label": "BREEDING · %s" % ("IN USE" if busy else "READY"), "detail": "in use" if busy else "ready",
				"col": Color(1.0, 0.72, 0.86), "energy": 0.9 if busy else 0.45}
		"advanced_incubator":
			var slots: Array = host.state.comp.incubator.slots
			var used := 0
			for e in slots:
				if e != null:
					used += 1
			return {"label": "ADV. INCUBATOR · %d/%d EGGS" % [used, slots.size()], "detail": "%d/%d eggs" % [used, slots.size()],
				"col": Color(1.0, 0.82, 0.46), "energy": 0.9 if used > 0 else 0.35}
		"creature_medical_station":
			var hurt := 0
			for c in host.state.comp.roster:
				if not bool(c.permanent_death_status) and (String(c.active_status) == CompanionState.STATUS_DOWNED or int(c.health) < host.state.comp.max_health(c)):
					hurt += 1
			return {"label": "MEDICAL · %d NEED CARE" % hurt if hurt > 0 else "MEDICAL · ALL WELL", "detail": "%d need care" % hurt,
				"col": Color(1.0, 0.52, 0.56) if hurt > 0 else Color(0.62, 0.96, 0.92), "energy": 0.8}
	return {"label": "REST PAD", "detail": "stamina x2 for resting creatures", "col": Color(0.64, 0.84, 1.0), "energy": 0.5}


func interact(it: Interactable) -> bool:
	if not it.kind.begins_with("outpost_"):
		return false
	var sid := it.target_id
	var op: OutpostState = host.state.outpost
	if not op.structures.has(sid):
		return false
	var s: Dictionary = op.structures[sid]
	match String(s.module_id):
		"field_storage":
			var r: Dictionary = op.deposit_to_storage(sid, host.state.bag)
			if r.moved > 0:
				SfxSynthScript.play_tone(self, &"deposit")
				var extra := " (bag keeps %d)" % r.remaining_in_bag if r.remaining_in_bag > 0 else ""
				host.hud.show_toast("Stored %d item(s) in Field Storage (%d/%d slots)%s" % [r.moved, r.slots_used, r.slots_max, extra], 2.2)
				host._autosave("outpost_deposit")
			else:
				host.hud.show_toast("Nothing moved (bag empty or Field Storage full)", 2.0)
		"power_unit":
			var r: Dictionary = op.insert_battery(sid, host.state.bag, host.state.locker)
			if r.ok:
				SfxSynthScript.play_tone(self, &"lumen_chime")
				host.hud.show_toast("Power Unit charged: %ds remaining" % int(r.power_ms / 1000), 2.2)
				host._autosave("outpost_power")
			else:
				host.hud.show_toast(String(r.reason), 2.2)
		"water_condenser":
			var r: Dictionary = op.drink_water(sid, host.state.route)
			if r.ok:
				SfxSynthScript.play_tone(self, &"lumen_chime")
				host.hud.show_toast("Drank Clean water (+35 H2O · %d left in tank)" % int(r.water_left), 2.2)
				host._autosave("outpost_drink")
			else:
				host.hud.show_toast(String(r.reason), 2.0)
		"grow_bed":
			var st := int(s.grow_stage)
			if st == 0:
				var r: Dictionary = op.plant_grow_bed(sid, host.state.bag, host.state.locker)
				if r.ok:
					SfxSynthScript.play_tone(self, &"deposit")
					var tip := " (or let alien rain water it)" if String(s.get("layer_id", "surface")) == "surface" else ""
					host.hud.show_toast("Planted Wetland pollen · Press [E] to water%s" % tip, 2.6)
					host._autosave("outpost_plant")
				else:
					host.hud.show_toast(String(r.reason), 2.2)
			elif st == 1:
				var r: Dictionary = op.water_grow_bed(sid, host.state.bag)
				if r.ok:
					SfxSynthScript.play_tone(self, &"lumen_chime")
					host.hud.show_toast("Watered Grow Bed! Crop will mature in 30s", 2.4)
					host._autosave("outpost_water")
				else:
					host.hud.show_toast(String(r.reason), 2.2)
			elif st == 4:
				var r: Dictionary = op.harvest_grow_bed(sid, host.state.bag)
				if r.ok:
					SfxSynthScript.play_tone(self, &"lumen_chime")
					var rem := " (%d still in bed)" % r.remaining if r.remaining > 0 else ""
					host.hud.show_toast("Harvested %d Forest fruit%s · Use at Locker [C] or Camp" % [r.moved, rem], 2.6)
					host._autosave("outpost_harvest")
				else:
					host.hud.show_toast(String(r.reason), 2.2)
			else:
				host.hud.show_toast("Crop is still growing...", 1.6)
		"material_processor", "alloy_furnace", "bio_reactor":
			if int(s.get("output_units", 0)) > 0:
				var col_r: Dictionary = op.collect_machine_output(sid, host.state.bag, host.state.res4j)
				if col_r.ok:
					SfxSynthScript.play_tone(self, &"lumen_chime")
					var out_name := String(host._db.item(String(col_r.item_id)).get("name", String(col_r.item_id)))
					var rem_s := " (%d still in output)" % int(col_r.remaining) if int(col_r.remaining) > 0 else ""
					host.hud.show_toast("Collected +%d %s%s" % [int(col_r.moved), out_name, rem_s], 2.4)
					host._autosave("outpost_collect")
				else:
					host.hud.show_toast(String(col_r.reason), 2.2)
			else:
				var ld_r: Dictionary = op.load_machine_input(sid, host.state.bag, host.state.locker)
				if ld_r.ok:
					SfxSynthScript.play_tone(self, &"deposit")
					host.hud.show_toast("Loaded batch (%d/4): %s" % [int(ld_r.input_batches), String(ld_r.recipe.get("label", ""))], 2.2)
					host._autosave("outpost_load")
				else:
					host.hud.show_toast(String(ld_r.reason), 2.4)
		"underground_shelter":
			host.state.hp = host.state.max_hp
			host.player.hp = host.player.max_hp
			host.player.health_changed.emit(host.player.hp, host.player.max_hp)
			host.state.ug.ug_oxygen = 100.0
			host.state.ug.gas_exposure = 0.0
			host.state.ug.heat_exposure = 0.0
			var rs: Dictionary = op.deposit_to_storage(sid, host.state.bag)
			SfxSynthScript.play_tone(self, &"lumen_chime")
			var msg := "Rested at Underground Shelter (HP/O2 100%%)"
			if rs.moved > 0:
				msg += " · Stored %d item(s)" % int(rs.moved)
			host.hud.show_toast(msg, 2.5)
			host._autosave("ug_shelter_rest")
		"emergency_supply_locker":
			var re: Dictionary = op.deposit_to_storage(sid, host.state.bag)
			if re.moved > 0:
				SfxSynthScript.play_tone(self, &"deposit")
				host.hud.show_toast("Stored %d item(s) in Supply Locker (%d/%d slots)" % [re.moved, re.slots_used, re.slots_max], 2.2)
				host._autosave("ug_locker_deposit")
			else:
				host.hud.show_toast("Nothing moved (bag empty or Supply Locker full)", 2.0)
		"underground_power_relay":
			var rp: Dictionary = op.insert_battery(sid, host.state.bag, host.state.locker)
			if rp.ok:
				SfxSynthScript.play_tone(self, &"lumen_chime")
				host.hud.show_toast("Underground Power Relay charged: %ds" % int(rp.power_ms / 1000), 2.2)
				host._autosave("ug_power_relay")
			else:
				host.hud.show_toast(String(rp.reason), 2.2)
		"mining_elevator":
			var dest := selected_elevator_target()
			if host.ug_ctl:
				host.ug_ctl.travel_to_layer(dest)
			return true
		"feeding_station":
			var fr: Dictionary = host.state.compx.stock_food(sid, host.state.bag)
			if fr.ok:
				SfxSynthScript.play_tone(self, &"deposit")
				host.hud.show_toast("Stocked %d creature food in the Feeding Station" % int(fr.moved), 2.2)
				host._autosave("habitat_feed")
			else:
				host.hud.show_toast(String(fr.reason), 2.4)
		"creature_medical_station":
			var mr: Dictionary = host.state.compx.treat_all(host.state.bag)
			if mr.ok:
				SfxSynthScript.play_tone(self, &"deposit")
				host.hud.show_toast("Treated %d creature(s), revived %d" % [int(mr.healed), int(mr.revived)], 2.4)
				host._autosave("habitat_medical")
			else:
				host.hud.show_toast(String(mr.reason), 2.4)
		"companion_rest_pad", "creature_habitat", "breeding_habitat", "advanced_incubator":
			var tab := "breeding" if String(s.module_id) in ["breeding_habitat", "advanced_incubator"] else "habitat"
			if host.get("companion_ctl") != null and host.companion_ctl.has_method("open_tab"):
				host.companion_ctl.open_tab(tab, sid)
		"portable_light_beacon", "air_purifier", "reinforced_support":
			host.hud.show_toast("%s operating normally" % String(op.module_def(String(s.module_id)).get("name", s.module_id)), 1.8)
	sync_all()
	return true


func secondary_action(it: Interactable) -> bool:
	if it == null or not it.kind.begins_with("outpost_"):
		return false
	var sid := it.target_id
	var op: OutpostState = host.state.outpost
	if not op.structures.has(sid):
		return false
	var s: Dictionary = op.structures[sid]
	match String(s.module_id):
		"field_storage", "underground_shelter", "emergency_supply_locker":
			var r: Dictionary = op.withdraw_from_storage(sid, host.state.bag)
			if r.moved > 0:
				SfxSynthScript.play_tone(self, &"deposit")
				var extra := " (%d left in crate)" % r.remaining_in_storage if r.remaining_in_storage > 0 else ""
				host.hud.show_toast("Withdrew %d item(s) to bag%s" % [r.moved, extra], 2.2)
				host._autosave("outpost_withdraw")
			else:
				host.hud.show_toast("Nothing withdrawn (crate empty or bag full)", 2.0)
			sync_all()
			return true
		"water_condenser":
			var r: Dictionary = op.bottle_water(sid, host.state.bag)
			if r.ok:
				SfxSynthScript.play_tone(self, &"deposit")
				host.hud.show_toast("Bottled +1 Clean water (%d left in tank)" % int(r.water_left), 2.2)
				host._autosave("outpost_bottle")
			else:
				host.hud.show_toast(String(r.reason), 2.2)
			sync_all()
			return true
		"material_processor", "alloy_furnace", "bio_reactor":
			var ld_r: Dictionary = op.load_machine_input(sid, host.state.bag, host.state.locker)
			if ld_r.ok:
				SfxSynthScript.play_tone(self, &"deposit")
				host.hud.show_toast("Loaded batch (%d/4): %s" % [int(ld_r.input_batches), String(ld_r.recipe.get("label", ""))], 2.2)
				host._autosave("outpost_load")
			else:
				host.hud.show_toast(String(ld_r.reason), 2.4)
			sync_all()
			return true
		"creature_habitat":
			var cc: CompanionState = host.state.comp
			var uid: String = cc.active_uid
			if uid == "":
				host.hud.show_toast("No active companion to house here (assign others in the Habitat tab, [H])", 2.4)
				return true
			var why: String = host.state.compx.assign_habitat(uid, sid)
			if why == "" and host.get("companion_ctl") != null:
				host.companion_ctl.recall_active()
			host.hud.show_toast(why if why != "" else "%s now lives in this habitat" % cc.form_name(cc.find(uid)), 2.4)
			if why == "":
				host._autosave("habitat_assign")
			sync_all()
			return true
	return false


func elevator_targets() -> Array[String]:
	var out: Array[String] = []
	var cur := active_layer()
	if cur != "surface":
		out.append("surface")
	if host != null and host.state != null and host.state.ug != null:
		for lid: String in CaveGenerator.LAYER_IDS:
			if lid != cur and host.state.ug.is_discovered(lid):
				out.append(lid)
	if out.is_empty():
		out.append("surface")
	return out


func selected_elevator_target() -> String:
	var targets := elevator_targets()
	return targets[elevator_dest_idx % targets.size()]


func cycle_machine_target(it: Interactable) -> bool:
	if it == null or not it.kind.begins_with("outpost_"):
		return false
	var sid := it.target_id
	var op: OutpostState = host.state.outpost
	if not op.structures.has(sid):
		return false
	if String(op.structures[sid].module_id) == "mining_elevator":
		var targets := elevator_targets()
		elevator_dest_idx = (elevator_dest_idx + 1) % targets.size()
		var dest := targets[elevator_dest_idx]
		var dname := String(host.state.ug.layer_def(dest).get("name", "Surface")) if dest != "surface" else "Verdant Moon Surface"
		host.hud.show_toast("Mining Elevator destination: %s" % dname, 2.0)
		sync_all()
		return true
	if not OutpostState.is_processor(String(op.structures[sid].module_id)):
		return false
	var r: Dictionary = op.cycle_machine_recipe(sid)
	if r.ok:
		host.hud.show_toast("Machine recipe: %s" % String(r.recipe.get("label", "")), 2.0)
		sync_all()
		host._autosave("outpost_recipe")
	else:
		host.hud.show_toast(String(r.reason), 2.2)
	return true


func dismantle_target(it: Interactable) -> bool:
	if it == null or not it.kind.begins_with("outpost_"):
		return false
	var sid := it.target_id
	var op: OutpostState = host.state.outpost
	var r: Dictionary = op.dismantle(sid, host.state.bag, host.state.locker)
	if not r.ok:
		host.hud.show_toast(String(r.reason), 2.8)
		return true
	SfxSynthScript.play_tone(self, &"deposit")
	host.hud.show_toast("Dismantled %s (materials refunded)" % String(host.state.outpost.module_def(String(r.module_id)).get("name", r.module_id)), 2.4)
	sync_all()
	if host.construction_ctl:
		host.construction_ctl.sync_all()
	if host.industry_ctl:
		host.industry_ctl.sync_all()
	host._autosave("outpost_dismantle")
	return true


# --- Cargo Locker Explicit Recipe Selector ([Tab] + [C]) -------------------

func locker_recipes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var st: GameState1B = host.state
	# 1. Pollen ration first when player has pollen (preserves Phase 4E default [C] behavior!)
	if st.bag.count(st.eco.pollen_item()) + st.locker.count(st.eco.pollen_item()) > 0:
		out.append({"id": st.eco.pollen_recipe(), "label": "Craft ration (1 pollen)"})
	# 2. Outpost ration (Forest fruit + Clean water)
	out.append({"id": "craft_outpost_ration", "label": "Craft Trail ration (1 fruit + 1 water)"})
	# 3. Explorer Bag Expansion (shows before->after bag capacity + cost!)
	if st.outpost.cargo_level < 1:
		out.append({"id": "craft_cargo_expansion", "label": "Explorer Bag Expansion (Bag %d->%d slots · 3 cyan, 2 violet, 1 cell)" % [
			st.outpost.bag_slots_for_level(0), st.outpost.bag_slots_for_level(1)]})
	# 4. Uncrafted Diving Gear (Phase 4F)
	for gid in UnderwaterState.GEAR_IDS:
		if not st.uw.has_gear(gid):
			var gname := String(host._db.item(gid).get("name", gid))
			out.append({"id": UnderwaterState.GEAR_RECIPES[gid], "label": "Craft %s" % gname})
	# 5. Uncrafted Guardian Upgrades (Phase 4G)
	for up_id in ["craft_weapon_t2", "craft_weapon_t3", "craft_armor_t1", "craft_armor_t2"]:
		var ok_tier: bool = (up_id == "craft_weapon_t2" and st.guardians.weapon_tier < 2) \
			or (up_id == "craft_weapon_t3" and st.guardians.weapon_tier < 3) \
			or (up_id == "craft_armor_t1" and st.guardians.armor_tier < 1) \
			or (up_id == "craft_armor_t2" and st.guardians.armor_tier < 2)
		if ok_tier:
			out.append({"id": up_id, "label": "Craft %s" % up_id.replace("craft_", "").replace("_", " ").capitalize()})
	return out


func selected_locker_recipe() -> Dictionary:
	var list := locker_recipes()
	if list.is_empty():
		return {}
	locker_recipe_idx = locker_recipe_idx % list.size()
	return list[locker_recipe_idx]


func cycle_locker_recipe() -> void:
	var list := locker_recipes()
	if list.is_empty():
		return
	locker_recipe_idx = (locker_recipe_idx + 1) % list.size()
	var sel := list[locker_recipe_idx]
	host.hud.show_toast("Locker recipe (%d/%d): %s" % [locker_recipe_idx + 1, list.size(), sel.label], 2.0)


func locker_prompt() -> String:
	var list := locker_recipes()
	if list.is_empty():
		return "[E] Deposit ore in cargo"
	locker_recipe_idx = locker_recipe_idx % list.size()
	var sel := list[locker_recipe_idx]
	return "[E] Deposit ore in cargo   [C] %s   [Tab] Next recipe (%d/%d)" % [sel.label, locker_recipe_idx + 1, list.size()]


func craft_selected_at_locker() -> void:
	var sel := selected_locker_recipe()
	if sel.is_empty():
		host.hud.show_toast("No locker recipes available", 1.8)
		return
	var rid := String(sel.id)
	var st: GameState1B = host.state
	if not host.player.is_down and not host.dying:
		st.hp = host.player.hp   # 4W-02A: the craft heal (+2) is relative to the live HP, not a stale copy
	var err: String = st.craft(rid)
	if err != "":
		host.hud.show_toast(CraftInfo.refusal(host._db, st, rid, err, "Cargo Locker"), 3.2)
		return
	if rid == "craft_cargo_expansion":
		SfxSynthScript.play_tone(self, &"lumen_chime")
		host.hud.show_toast("Explorer Bag Expanded! Carrying capacity is now %d slots (%d -> %d)" % [host.state.bag.slots, host.state.outpost.bag_slots_for_level(0), host.state.outpost.bag_slots_for_level(1)], 3.2)
		host._autosave("craft_cargo_expansion")
	elif ["craft_weapon_t2", "craft_weapon_t3", "craft_armor_t1", "craft_armor_t2"].has(rid):
		host.sync_max_hp()   # 4W-02A: the one Max HP rule (4G tier + 4R armour); HP only ever clamps down
		host.player.hp = mini(host.player.max_hp, host.state.hp)
		host.hud.show_toast("Crafted & equipped %s!" % rid.replace("craft_", "").replace("_", " ").capitalize(), 2.8)
		host._autosave("craft_guardian_gear")
	elif rid == host.state.eco.pollen_recipe():
		host.hud.show_toast("Crafted 1 Trail ration from 1 Wetland pollen · Press [R] to eat", 2.5)
		host._autosave("craft_pollen")
	elif rid == "craft_outpost_ration":
		host.hud.show_toast("Crafted 1 Trail ration from Outpost fruit & water · Press [R] to eat", 2.5)
		host._autosave("craft_outpost_ration")
	else:
		host.hud.show_toast("Crafted: %s!" % sel.label, 2.6)
		host._autosave("craft_locker")
	locker_recipe_idx = 0


func debug() -> Dictionary:
	return {
		"build_mode": build_mode,
		"selected_module": selected_module_id(),
		"ghost_pos": [snappedf(ghost_pos.x, 0.01), 0.0, snappedf(ghost_pos.z, 0.01)],
		"ghost_rot": int(ghost_rot_deg),
		"ghost_valid": _last_valid.get("ok", false),
		"ghost_reason": String(_last_valid.get("reason", "")),
		"cargo_level": host.state.outpost.cargo_level,
		"bag_slots": host.state.bag.slots,
		"structure_count": host.state.outpost.structures.size(),
		"locker_recipe": String(selected_locker_recipe().get("id", "")),
		"category": current_category(),
		"search": search_text,
		"search_active": search_active,
		"list_size": active_module_order().size(),
	}
