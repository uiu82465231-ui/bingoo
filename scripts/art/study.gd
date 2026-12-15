extends Control
## Live field presentation. F5 uses B. --art=A and --art=B use review profiles.
## Draw from live status controls. F7 reveals the detailed readouts and signs.
var host: ForestLanding
var rich: bool
var accent: Color
var ink: Color
var panel: Color
var detail := false
var _bar_box: StyleBoxFlat
var _pet_box: StyleBoxFlat
var _pad_box: StyleBoxFlat
var _last_weather := ""
var _forecast := PackedStringArray()
var small := false
var signs: Array[Label3D] = []
var hud: Hud1B
var font: Font
var plates := {}
var berths: Array[Interactable] = []
var battery_sprite: Sprite3D
var cargo_sprite: Sprite3D
var battery_mode := ""
var cargo_mode := ""
var nest_ring: MeshInstance3D
var route_line: Label
const BERTHS := {
	"battery_station": ["Battery Station", Color("80e4ff"), -1],
	"cargo_locker": ["Cargo", Color("ffc570"), 1],
	"pet_pad": ["Pet Pad", Color("87ffce"), 1]
}
const PAPER := Color("fff8df")
const STATIONS := {"ship_battery_station":"power","ship_pet_pad":"pad","ship_cargo_locker":"cargo","ship_clone_bay":"clone"}
const OCCLUDERS := ["Sign","WetlandsArrow","ZoneSign","DiveSign","HighlandsArrow","GladeSign"]

func setup(world: ForestLanding, variant: String, grade: ShaderMaterial) -> void:
	name = "FieldStudy"
	host = world
	hud = host.hud
	rich = variant == "B"
	ink = Color("23192f") if rich else Color("081c24")
	panel = Color("281c36f5") if rich else Color("0a222af2")
	accent = Color("ffbe68") if rich else Color("79eed4")
	_bar_box = _box(panel,accent.darkened(.48),0)
	_pet_box = _box(panel,ink,0)
	_pad_box = _box(panel,accent.darkened(.3),0)
	font = ThemeDB.fallback_font
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grade.shader = preload("res://shaders/study_grade.gdshader")
	grade.set_shader_parameter("rich",rich)
	_style_part(world)
	if rich:
		preload("res://scripts/art/canopy_hull.gd").fit(world)
		nest_ring = world.get_node("Level/Nest/Visual/NestRing")
		route_line = world.forest_route.hud_line
		route_line.add_theme_stylebox_override("normal", _box(panel, ink, 4))
		route_line.add_theme_font_size_override("font_size", 14)
		route_line.add_theme_constant_override("outline_size", 1)
	world.rover_ctl.quarry_node.child_entered_tree.connect(_queue_chunk)
	world.get_node("Level/ForestRoute").child_entered_tree.connect(_queue_chunk)
	world.frontier_ctl.chunks_root.child_entered_tree.connect(_queue_chunk)
	for path in ["Level/Ship/BatteryStation","Level/Ship/CargoLocker","Level/Ship/PetPad","Level/Ship/CloneBay"]:
		var device := world.get_node(path)
		var point := device.get_node_or_null("Use") as Interactable
		if rich and point and BERTHS.has(point.target_id):
			berths.append(point)
			var label := device.get_node("Sign") as Label3D
			signs.erase(label)
			label.layers = 0
		for glow in device.find_children("Glow","Sprite3D",true,false):
			glow.visible = false
	# No decoration collides, participates in targeting or alters navigation.
	var shadow := world.get_node("Player/Visual/ContactShadow") as MeshInstance3D
	shadow.scale = Vector3(1.24,1,1.18)
	var shade := shadow.get_active_material(0).duplicate() as StandardMaterial3D
	if shade:
		shade.albedo_color = Color("0a1122dd")
		shadow.material_override = shade
	var menu = world.menu_ui
	for p in [menu._qb_panel, menu._banner_panel, menu._tip_panel,hud._boss_panel]:
		p.add_theme_stylebox_override("panel",_box(panel,accent.darkened(.5),8))
	menu._banner_title.add_theme_color_override("font_color",accent)
	menu._banner_title.add_theme_font_size_override("font_size",14)
	menu._banner_body.add_theme_font_size_override("font_size",14)
	menu._banner_panel.offset_top = 16
	menu._banner_panel.offset_bottom = 83
	hud._boss_panel.offset_top = 16
	var help := hud.get_node("Root/Help") as Label
	help.add_theme_stylebox_override("normal",_box(panel,ink,0))
	hud._prompt.add_theme_color_override("font_color",PAPER)
	hud._objective.add_theme_color_override("font_color",accent)
	hud.get_node("Root/RightStack/MinimapPanel").add_theme_stylebox_override("panel",_box(panel,accent.darkened(.56),6))
	hud.get_node("Root/Help").add_theme_font_size_override("font_size",14)
	_refresh()
	get_viewport().size_changed.connect(_responsive)
	_responsive()

func _responsive() -> void:
	_last_weather = ""
	small = get_window().size.x < 1000
	hud._guardian_title.add_theme_font_size_override("font_size",16 if small else 14)
	if host.civ_ui and host.civ_ui._tracker_label:
		for key in ["normal_font_size", "bold_font_size"]:
			host.civ_ui._tracker_label.add_theme_font_size_override(key,15 if small else 13)
	host.menu_ui._tip_label.add_theme_font_size_override("font_size",16 if small else 14)
	hud._boss_status.add_theme_font_size_override("font_size",16 if small else 14)
	hud._boss_title.add_theme_font_size_override("font_size",16 if small else 14)
	var menu = host.menu_ui
	menu._banner_body.add_theme_font_size_override("font_size",17 if small else 14)
	menu._banner_title.add_theme_font_size_override("font_size",17 if small else 14)
	hud._prompt.add_theme_font_size_override("font_size",21 if small else 18)
	hud._objective.add_theme_font_size_override("font_size",20 if small else 17)
	hud._toast.add_theme_font_size_override("font_size",18 if small else 15)
	hud.get_node("Root/Help").add_theme_font_size_override("font_size",17 if small else 14)
	for b in menu._qb_row.get_children():
		b.add_theme_font_size_override("font_size",15 if small else 12)
	queue_redraw()

func _queue_chunk(n: Node) -> void:
	_style_chunk.call_deferred(weakref(n))

func _style_chunk(ref: WeakRef) -> void:
	var part := ref.get_ref() as Node3D
	if part == null or not part.is_inside_tree(): return
	signs = signs.filter(func(n): return is_instance_valid(n))
	_style_part(part)
	if part.name == &"BiolumWetlands":
		_border(part)

func _style_part(part: Node) -> void:
	for n in part.find_children("*","Node3D",true,false):
		if n is Sprite3D and n.texture:
			_paint(n)
		elif n is MeshInstance3D and n.mesh and n.mesh.get_surface_count():
			_finish(n)
		elif n is Label3D:
			if rich and n.name == &"SurfaceSign" and not n.has_meta("canopy_height"):
				n.set_meta("canopy_height", true)
				n.position.y += 2.0
			if (rich and n.name == &"TrailSign") or String(n.name) in OCCLUDERS or String(n.name) == "RampSign" or String(n.get_path()).contains("HarvestSurfaceNodes"):
				n.set_meta("review_layers",n.layers)
				signs.append(n)
				if not detail: n.layers = 0
		elif n is OmniLight3D and n.name in [&"CabinLight",&"ShipWarmInteriorLight",&"RampLight"]:
			n.light_energy *= .52 if rich else .31
			n.light_color = Color("ffbf85") if rich else Color("a4e2ee")

func _border(zone: Node3D) -> void:
	var edges := [Vector2(45,-25.8),Vector2(44.9,-20.8),Vector2(47.5,-26.9),Vector2(48.5,-18.1),Vector2(49.1,-26.4),Vector2(45.6,-17.8)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 403
	for center in edges:
		for i in (6 if rich else 2):
			var spr := Sprite3D.new()
			spr.texture = SpriteManifest.study_texture("fern%d"%(i%2))
			spr.pixel_size = rng.randf_range(.007,.019)
			spr.offset.y = 20
			spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			spr.position = Vector3(center.x+rng.randf_range(-.55,.55),.02,center.y+rng.randf_range(-.41,.41))
			spr.modulate = Color(.77,.76,.88)
			zone.add_child(spr)

const B_PROPS := {"ore_cyan_crystal":"vein_cyan","ore_violet_spikes":"vein_violet",
	"spore_crystal":"vein_spore","marker_lamp":"lantern","wetland_reed_glow":"reed",
	"pond_lily_glow":"lily","wetland_moth":"butterfly"}


func _paint(s: Sprite3D) -> void:
	var key := s.texture.resource_path.get_file().get_basename()
	if rich and key == "crystal_spire_giant" and s.get_parent() is ForestProp:
		# Keep the existing camera-relative ForestProp fade and solid cover.
		# During Quake the old minimum hid the player's outline under the ring.
		var spire := s.get_parent() as ForestProp
		if spire.occlude_fade:
			spire.occlude_min_alpha = .07
	var slot := String(STATIONS.get(key,""))
	if rich and B_PROPS.has(key):
		var replacement := SpriteManifest.study_texture(B_PROPS[key])
		if replacement:
			var original := s.texture.get_size()
			var height := s.pixel_size * original.y
			var anchor := s.offset.y / original.y
			s.texture = replacement
			s.pixel_size = height / replacement.get_height()
			s.offset = Vector2(0, anchor * replacement.get_height())
			s.shaded = false
			if s.get_parent() is ForestProp and s.get_parent().glow:
				s.get_parent().glow.layers = 0
			return
	var width := 1.48
	if key.begins_with("tree_") and not key.ends_with("_glow"):
		slot = "crown%d"%(absi(roundi(s.global_position.x))%2)
		width = clampf(s.pixel_size*s.texture.get_width(),1.86,3.3)
	elif key in ["plant_cups","plant_fibers","plant_fins"]:
		slot = "fern%d"%(absi(roundi(s.global_position.z))%2)
		width = clampf(s.pixel_size*s.texture.get_width(),.55,1.08)
	elif key.begins_with("tree_") or key.begins_with("plant_"):
		if key.ends_with("_glow"):
			s.layers = 0
	elif key.begins_with("ore_") and not key.ends_with("_glow"):
		s.modulate = Color("e9dbff") if rich else Color("bcf6f0")
	if slot == "":
		return
	if rich and slot in ["pad","cargo","power"]:
		if slot == "power":
			battery_sprite = s
		elif slot == "cargo":
			cargo_sprite = s
		width = 1.42 if slot == "pad" else 1.66
		slot = "dock_" + slot
	var tex := SpriteManifest.study_texture(slot)
	if not tex:
		return
	s.texture = tex
	s.layers = 1
	s.pixel_size = width/tex.get_width()
	s.offset = Vector2(0,tex.get_height()*.44)
	s.shaded = false
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

func _finish(n: MeshInstance3D) -> void:
	var mat := n.get_active_material(0) as ShaderMaterial
	if String(n.get_parent().name) == "Bay" and String(n.name).begins_with("Edge"):
		var line_mat := StandardMaterial3D.new()
		line_mat.albedo_color = accent.darkened(.4)
		n.material_override = line_mat
	if n.name == "WetMist":
		n.visible = false
	if not mat or not mat.shader:
		return
	var key := mat.shader.resource_path.get_file().get_basename()
	if key == "ship_hull" and n.get_parent().name == &"Deck":
		key = "deck"
	if rich and key == "sandstone" and n.mesh is BoxMesh:
		# Subdivide a render-only copy so the shared ridge and every collider stay intact.
		var ridge := n.mesh.duplicate() as BoxMesh
		ridge.subdivide_width = clampi(ceili(ridge.size.x * 1.7), 2, 56)
		ridge.subdivide_depth = clampi(ceili(ridge.size.z * 1.7), 2, 56)
		ridge.subdivide_height = 4
		n.mesh = ridge
	if rich and key in ["frontier_ground", "frontier_pond", "river_water"]:
		n.material_override = _watershed(key, mat)
		return
	if key not in ["deck","ship_hull","ship_ramp","painted_ground","pond_water","sandstone"]:
		return
	var cache_key := str(key,mat.get_instance_id()) if key in ["sandstone","ship_hull"] else key
	if not plates.has(cache_key):
		var m := mat.duplicate() as ShaderMaterial
		match key:
			"deck","painted_ground":
				m.shader = preload("res://shaders/study_deck.gdshader") if key=="deck" else preload("res://shaders/study_meadow.gdshader")
				m.set_shader_parameter("rich",rich)
			"ship_hull":
				m.set_shader_parameter("hull_base",Color("97677a") if rich else Color("4f7989"))
				m.set_shader_parameter("hull_seam",ink)
				m.set_shader_parameter("accent_amber",accent.darkened(.18))
			"ship_ramp":
				if rich:
					m.shader = preload("res://shaders/canopy_ramp.gdshader")
				else:
					m.set_shader_parameter("slat_amber",accent.darkened(.18))
					m.set_shader_parameter("glow_strength",.28)
			"sandstone":
				m.set_shader_parameter("canopy", rich)
				m.set_shader_parameter("top_color",Color("8b5568") if rich else Color("427476"))
				m.set_shader_parameter("moss",Color("d47a6b") if rich else Color("559488"))
				m.set_shader_parameter("sand",Color("754e76") if rich else Color("3b5769"))
				m.set_shader_parameter("sand_dark",Color("39253e") if rich else Color("122536"))
			"pond_water":
				m.render_priority = -4
				m.set_shader_parameter("study_ripples",true)
				m.set_shader_parameter("canopy",rich)
				m.set_shader_parameter("deep_color",Color("262451") if rich else Color("123040"))
				m.set_shader_parameter("shallow_color",Color("357188") if rich else Color("206068"))
				m.set_shader_parameter("glow_rim_color",Color("83eada") if rich else Color("5fb9ab"))
				m.set_shader_parameter("moss_bank_color",Color("613956") if rich else Color("265258"))
				m.set_shader_parameter("mud_bank_color",ink)
		plates[cache_key] = m
	n.material_override = plates[cache_key]

# Cache per source material. The river banks and each biome keep their original parameters.
func _watershed(key: String, source: ShaderMaterial) -> ShaderMaterial:
	var cache_key := str(key, source.get_instance_id())
	if not plates.has(cache_key):
		var mat := source.duplicate() as ShaderMaterial
		var colors: Dictionary
		match key:
			"frontier_ground":
				mat.set_shader_parameter("canopy",true)
				colors = {"forest_base":"412c4a","forest_moss":"755061","wetland_base":"282948",
					"wetland_moss":"396269","highland_base":"393253","highland_accent":"825076","shade_col":"281d3b"}
			"frontier_pond":
				colors = {"deep_color":"252655f5","shallow_color":"367893eb","glow_rim_color":"83eada",
					"moss_bank_color":"855165","mud_bank_color":"341f43"}
			"river_water":
				colors = {"deep":"2c3868","shallow":"378490","foam":"9fffe3","pebble":"75446b"}
		for param in colors:
			mat.set_shader_parameter(param, Color(colors[param]))
		plates[cache_key] = mat
	return plates[cache_key]


func _box(fill: Color, border: Color, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(3 if rich else 9)
	box.set_content_margin_all(margin)
	return box

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7:
		detail = not detail
		_refresh()
		get_viewport().set_input_as_handled()

func _refresh() -> void:
	hud.get_node("Root/LeftStack/StatusPanel").visible = detail
	# The O2, depth, heat and gas panels must sit below the compact HUD.
	hud.get_node("Root/LeftStack").position.y = 12 if detail else 162
	hud.get_node("Root/RightStack/InventoryPanel").visible = detail
	hud._guardian_rows.visible = detail
	hud._guardian_goal.visible = detail
	hud.get_node("Root/Phase2BLine").visible = detail
	for sign in signs:
		if is_instance_valid(sign):
			sign.layers = sign.get_meta("review_layers") if detail else 0

func _process(_delta: float) -> void:
	if not host: return
	if rich:
		_sync_instruments()
		var boss := host.guardian_ctl.active_boss
		nest_ring.visible = not (boss and boss.guardian_id == "vespara" and boss.is_engaged())
		if route_line.visible:
			var base_y := 196.0 + 19.0 * maxf(0.0, _forecast.size()-1)
			if detail or hud._ug_panel.visible:
				base_y = hud.get_node("Root/LeftStack").get_rect().end.y + 8
			route_line.position.y = base_y
	hud._objective.self_modulate.a = 0.0 if hud._boss_panel.visible else 1.0
	if not detail:
		hud.get_node("Root/Phase2BLine").hide()
	for b in host.menu_ui._qb_row.get_children():
		if not b is Button or b.has_meta("field_skin"): continue
		b.set_meta("field_skin",true)
		var active: bool = b.text.contains("•")
		b.add_theme_stylebox_override("normal",_box(accent if active else ink.lightened(.07),accent if active else panel.lightened(.13),3))
		b.add_theme_color_override("font_color",ink if active else PAPER)
		b.add_theme_font_size_override("font_size",15 if small else 12)
		if b.text.contains(":") and b.text.contains("Pulse Ri"):
			b.text = b.text.replace("•"," ").replace(":"," ").replace("Pulse Ri","Pulse")
	queue_redraw()

func _text(x: float,y: float,value: String,px: int,color: Color) -> void:
	draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px + (2 if small else 0),color)

func _bar(rect: Rect2, bar: ProgressBar, hue: Color) -> void:
	draw_rect(rect,ink)
	rect.size.x *= bar.ratio
	draw_rect(rect,hue)

func _weather_lines(weather: String) -> PackedStringArray:
	# The full HUD uses a newline before the forecast. Draw short reports on
	# one line and wrap long effects within the width of the status card.
	var lines := PackedStringArray()
	var px := 15 if small else 13
	var compact := weather.replace("\n", " · ")
	if font.get_string_size(compact, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= 243:
		return PackedStringArray([compact])
	for paragraph in weather.split("\n", false):
		var row := ""
		for word in paragraph.split(" ", false):
			var next := word if row.is_empty() else row + " " + word
			if not row.is_empty() and font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 243:
				lines.append(row)
				row = word
			else:
				row = next
		if not row.is_empty(): lines.append(row)
	return lines


func _draw() -> void:
	if not host: return
	if rich and not host.is_ui_input_blocked():
		_draw_berths()
	if detail: return
	draw_style_box(_bar_box,Rect2(16,16,263,98))
	var avatar := SpriteManifest.field_sheet("idle")
	if not avatar.is_empty():
		draw_texture_rect(avatar[4][0],Rect2(14,12,72,72),false)
	_text(86,39,"EXPLORER",14,PAPER)
	_text(210,39,"%d / %d"%[hud._hp.value,hud._hp.max_value],13,accent)
	_bar(Rect2(86,48,172,8),hud._hp,Color("ff8069"))
	_bar(Rect2(86,61,172,4),hud._light,Color("ffcf73"))
	draw_line(Vector2(32,75),Vector2(262,75),accent.darkened(.61))
	_text(30,100,"Food",13,PAPER)
	_bar(Rect2(74,91,60,6),hud._hunger,Color("a4e7a4"))
	_text(147,100,"H₂O",13,PAPER)
	_bar(Rect2(188,91,70,6),hud._thirst,Color("77c7fa"))
	draw_style_box(_pet_box,Rect2(16,120,225,34))
	var pet := SpriteManifest.field_sheet("lumen")
	if not pet.is_empty(): draw_texture_rect(pet[0][0],Rect2(24,117,38,38),false)
	var job := String({"following":"FOLLOW","working":"WORK","in_pod":"RESCUE"}.get(host.state.pet_status,host.state.pet_status.to_upper()))
	_text(66,142,"Lumen   /   "+job,14,accent)
	if host.state.flashlight_charge <= 0.0 and not hud._dive_panel.visible and not hud._ug_panel.visible:
		_text(26,174,"Lamp empty  [Q] Cell",14,accent)
	elif hud._weather.visible and not hud._dive_panel.visible and not hud._ug_panel.visible:
		if _last_weather != hud._weather.text:
			_last_weather = hud._weather.text
			_forecast = _weather_lines(_last_weather)
		draw_style_box(_pet_box, Rect2(16, 158, 263, 8 + 19 * _forecast.size()))
		for i in _forecast.size():
			_text(26, 176 + 19 * i, _forecast[i], 13, PAPER)
	_text(23,size.y-48,"F7   Details",14,PAPER)
	if not rich and host.state.pet_status == "ship" and host.menu_ui._banner_panel.visible and host.player.global_position.distance_to(host.pet_pad.global_position) < 5:
		var cam := host.player.camera
		var pos := cam.unproject_position(host.pet_pad.global_position + Vector3.UP * .22) + Vector2(99,-4)
		draw_style_box(_pad_box,Rect2(pos-Vector2(38,20),Vector2(76,25)))
		_text(pos.x-26,pos.y-3,"Pet Pad",14,accent)
		draw_colored_polygon(PackedVector2Array([pos+Vector2(-40,-13),pos+Vector2(-40,-2),pos+Vector2(-49,-7)]),accent)

func _sync_instruments() -> void:
	var station := host.state.station
	var mode := "FULL" if station.is_full() else ("RUN" if station.running else "IDLE")
	if battery_sprite and mode != battery_mode:
		battery_mode = mode
		var sheet := "power" if mode == "RUN" else ("power_full" if mode == "FULL" else "outpost_power_idle")
		var art := SpriteManifest.study_texture("dock_" + sheet)
		if art:
			battery_sprite.texture = art
	var stored := "cargo" if host.state.locker.is_empty() else "outpost_storage_ready"
	if cargo_sprite and stored != cargo_mode:
		cargo_mode = stored
		var art := SpriteManifest.study_texture("dock_" + stored)
		if art:
			cargo_sprite.texture = art


# Anchor in the same logical viewport as the interaction point. Keep the
# pointer out of the player's silhouette when standing right on a pad.
func _draw_berths() -> void:
	var cam := host.player.camera
	var feet := host.player.global_position
	if not cam or not (host.interior.contains(feet) or host.interior.is_ramp_occluded(feet)):
		return
	var explorer := cam.unproject_position(feet)
	var scale_px := size.x / cam.size if cam.keep_aspect == Camera3D.KEEP_WIDTH else size.y / cam.size
	var avoid := Rect2(explorer-Vector2(.54,1.47)*scale_px,Vector2(1.08,1.63)*scale_px)
	var occupied: Array[Rect2] = [avoid]
	for use in berths:
		if not use.is_visible_in_tree() or not use.can_process():
			continue
		var info: Array = BERTHS[use.target_id]
		var active := use == host.interact_target
		var title := String(info[0])
		if use.target_id == "battery_station":
			title += "  ·  " + battery_mode
		var tint: Color = info[1]
		var target := cam.unproject_position(use.global_position).round()
		var side := int(info[2])
		var pixel := 13 if size.x < 1500 else 16
		var span := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,pixel).ceil()+Vector2(21,8)
		var start := target + Vector2(side * scale_px * .99,scale_px * (.12 if use.target_id=="pet_pad" else -.27))
		var rect := Rect2((start - Vector2(span.x if side < 0 else 0.,span.y*.5)).round(),span)
		var area := Rect2(16,111,size.x-32,size.y-216)
		if size.x >= 1150:
			area.position.x = 285
			area.size.x = size.x - 555
		rect.position = rect.position.clamp(area.position,area.end-span)
		for other in occupied:
			if rect.intersects(other):
				rect.position.y = other.end.y + 5
		if not area.encloses(rect):
			continue
		occupied.append(rect.grow(3))
		var peg := target.clamp(rect.position,rect.end)
		if not avoid.has_point(target) and not rect.has_point(target):
			draw_line(peg,target,ink,3)
			draw_line(peg,target,tint,1)
			draw_circle(target,5,ink)
			draw_circle(target,3,tint)
		draw_rect(rect,tint if active else panel)
		draw_rect(rect,ink if active else tint.darkened(.28),false,1.)
		draw_string(font,rect.position+Vector2(10,4+font.get_ascent(pixel)),title,HORIZONTAL_ALIGNMENT_LEFT,-1,pixel,ink if active else tint)
