class_name WorldMap4T
extends RefCounted
## Phase 4T World Map, Surface layer of the [M] map window (Phase4JUI):
##  - equal X/Z scale; core world, discovered Frontier chunks (fog of war on the rest), terrain
##    features, seen / recorded discoveries, settlements, waypoints, player, home (ship);
##  - click the map to drop a waypoint there; side list: set active, cycle icon / colour, rename,
##    delete; field journal of discovered places (codex lines);
##  - debug: the canvas rect and the world -> screen mapping for real-click Web QA.

const COLORS := {"cyan": Color(0.40, 0.95, 1.0), "mint": Color(0.45, 1.0, 0.75), "amber": Color(1.0, 0.72, 0.30),
	"magenta": Color(1.0, 0.38, 0.72), "violet": Color(0.70, 0.52, 1.0), "white": Color(0.95, 0.97, 1.0)}
const CORE := Rect2(-22.0, -82.0, 86.0, 102.0)
const SHIP := Vector2(0.0, 15.3)

static var last_view: Dictionary = {}


class Canvas extends Control:
	var host
	var bounds := Rect2()
	var scale_px := 1.0
	var origin := Vector2.ZERO
	signal picked(world_xz: Vector2)

	func world_to_px(p: Vector2) -> Vector2:
		return origin + (p - bounds.position) * scale_px

	func px_to_world(px: Vector2) -> Vector2:
		return bounds.position + (px - origin) / scale_px

	func _fit() -> void:
		var st: GameState1B = host.state
		var b := CORE
		for k in st.frontier.discovered:
			var parts := String(k).split(",")
			if parts.size() == 2:
				b = b.merge(FrontierState.chunk_rect(int(parts[0]), int(parts[1])))
		for w in st.exp4t.waypoints:
			if String(w.layer) == "surface":
				b = b.expand(Vector2(float(w.x), float(w.z)))
		if st.beacons4u != null:
			for bc in st.beacons4u.beacons():
				if String(bc.layer) == "surface":
					b = b.expand(Vector2((bc.pos as Vector3).x, (bc.pos as Vector3).z))
		if st.habitat.enabled and st.beacon != null and st.beacon.planet_id == Phase2BState.HOME:
			var marker := WorldWrap.wrap_pos(st.beacon.position)
			b = b.expand(Vector2(marker.x, marker.z))
		var ws := WorldMap4T.waystone_marker(host)
		if ws.is_finite():
			b = b.expand(ws)
		var pp := Vector2(host.player.global_position.x, host.player.global_position.z)
		b = b.expand(pp).grow(6.0)
		bounds = b
		var s := minf(size.x / b.size.x, size.y / b.size.y)
		scale_px = maxf(0.05, s)
		origin = (size - b.size * scale_px) * 0.5

	## Sprint 12A: a small legend of the four biome colours in the map's top-left corner.
	func _draw_biome_legend() -> void:
		var font := ThemeDB.fallback_font
		var y := 8.0
		draw_rect(Rect2(4.0, 3.0, 150.0, 4.0 + 14.0 * float(BiomeMapS12.IDS.size())), Color(0.02, 0.025, 0.06, 0.85), true)
		for id: String in BiomeMapS12.IDS:
			draw_rect(Rect2(8.0, y, 10.0, 10.0), BiomeMapS12.color_of(id), true)
			draw_string(font, Vector2(22.0, y + 9.0), BiomeMapS12.display_name(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.9, 0.93, 0.96))
			y += 14.0

	func _draw_seams() -> void:
		var col := Color(0.55, 0.85, 1.0, 0.45)
		for x: float in [WorldWrap.MIN_X, WorldWrap.MAX_X]:
			if x >= bounds.position.x and x <= bounds.end.x:
				var a := world_to_px(Vector2(x, maxf(bounds.position.y, WorldWrap.MIN_Z)))
				var b := world_to_px(Vector2(x, minf(bounds.end.y, WorldWrap.MAX_Z)))
				draw_dashed_line(a, b, col, 1.5, 6.0)
		for z: float in [WorldWrap.MIN_Z, WorldWrap.MAX_Z]:
			if z >= bounds.position.y and z <= bounds.end.y:
				var a := world_to_px(Vector2(maxf(bounds.position.x, WorldWrap.MIN_X), z))
				var b := world_to_px(Vector2(minf(bounds.end.x, WorldWrap.MAX_X), z))
				draw_dashed_line(a, b, col, 1.5, 6.0)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			picked.emit(px_to_world(ev.position))
			accept_event()

	func _release_marker(at: Vector3, title: String, tint: Color) -> void:
		var pos := WorldWrap.wrap_pos(at)
		var point := world_to_px(Vector2(pos.x, pos.z))
		draw_circle(point, 4.5, tint)
		draw_string(ThemeDB.fallback_font, point + Vector2(7, 4), title,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tint)

	func _draw() -> void:
		_fit()
		var st: GameState1B = host.state
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.06, 0.98), true)
		# Fog of war: Frontier chunks inside the view that are not discovered stay dark.
		var c0 := FrontierState.world_to_chunk(Vector3(bounds.position.x, 0, bounds.position.y))
		var c1 := FrontierState.world_to_chunk(Vector3(bounds.end.x, 0, bounds.end.y))
		for cx in range(c0.x, c1.x + 1):
			for cz in range(c0.y, c1.y + 1):
				if not FrontierState.has_frontier_floor(cx, cz):
					continue
				var r := FrontierState.chunk_rect(cx, cz)
				var disc: bool = st.frontier.discovered.has(FrontierState.chunk_key(cx, cz))
				var a := world_to_px(r.position)
				# Sprint 12A: discovered chunks show their macro biome (Crater Plains / Glow Forest / Shallow Sea / Crystal Highlands)
				var col := BiomeMapS12.color_of(String(st.frontier.biome_at(r.get_center().x, r.get_center().y))).darkened(0.5) if disc else Color(0.035, 0.04, 0.07)
				draw_rect(Rect2(a, r.size * scale_px), col, true)
				draw_rect(Rect2(a, r.size * scale_px), Color(0.12, 0.2, 0.26, 0.6), false, 1.0)
				if disc:
					var f := st.exp4t.feature_at(cx, cz)
					if not f.is_empty():
						var fr: Rect2 = f.rect
						draw_rect(Rect2(world_to_px(fr.position), fr.size * scale_px), Color(0.62, 0.46, 0.95, 0.55), true)
		# Sprint 2: the overworld wraps; seams inside the view are drawn as faint dashed lines
		# (walking across one continues on the opposite edge of the map).
		_draw_seams()
		# Core world (handcrafted areas) always known.
		draw_rect(Rect2(world_to_px(CORE.position), CORE.size * scale_px), Color(0.25, 0.75, 0.65, 0.5), false, 1.5)
		var hp := world_to_px(SHIP)
		draw_rect(Rect2(hp - Vector2(5, 5), Vector2(10, 10)), Color(1.0, 0.72, 0.30), true)
		if st.habitat.enabled:
			_release_marker(HomeControllerS11.CENTER, "Habitat", Color("8de8d9"))
			_release_marker(SpaceArtControllerS13.WRECK_POS, "Crashed Starship", Color("ffd083"))
			for gid in ExpeditionS15.ENCOUNTERS:
				if st.guardians.is_discovered(gid):
					var encounter: Dictionary = ExpeditionS15.ENCOUNTERS[gid]
					_release_marker(host.guardian_ctl.arena_for(gid).home, encounter.name, encounter.tint)
			if st.beacon != null and st.beacon.planet_id == Phase2BState.HOME:
				_release_marker(st.beacon.position, "Recovery Marker", Color("ff95a7"))
		# Settlements / dungeon gates from the minimap markers.
		if host.hud and host.hud.minimap:
			for m in host.hud.minimap.civ_markers:
				if bool(m.get("found", false)):
					draw_circle(world_to_px(m.pos), 4.0, m.color)
		# Discoveries: seen = mint, recorded = grey.
		for id in st.exp4t.seen:
			var d := st.exp4t.discovery_def(String(id))
			if d.is_empty() or String(d.get("layer", "surface")) != "surface":
				continue
			var q: Vector3 = d.position
			var col2 := Color(0.45, 0.5, 0.56) if st.exp4t.is_claimed(String(id)) else Color(0.45, 1.0, 0.86)
			var qp := world_to_px(Vector2(q.x, q.z))
			draw_colored_polygon(PackedVector2Array([qp + Vector2(0, -5), qp + Vector2(4, 0), qp + Vector2(0, 5), qp + Vector2(-4, 0)]), col2)
		# Waypoints.
		for w in st.exp4t.waypoints:
			if String(w.layer) != "surface":
				continue
			var wp := world_to_px(Vector2(float(w.x), float(w.z)))
			var wc: Color = COLORS.get(String(w.color), Color.WHITE)
			draw_circle(wp, 5.0, wc)
			if String(w.id) == st.exp4t.active_waypoint:
				draw_arc(wp, 9.0, 0.0, TAU, 20, wc, 2.0)
			draw_string(ThemeDB.fallback_font, wp + Vector2(8, 4), String(w.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, wc)
		# Phase 4U Exploration Beacons: mint diamond with a mast tick when active, amber when not.
		if st.beacons4u != null:
			for bc in st.beacons4u.beacons():
				if String(bc.layer) != "surface":
					continue
				var bp := world_to_px(Vector2((bc.pos as Vector3).x, (bc.pos as Vector3).z))
				var bcol := Color("5cf2d6") if bool(bc.active) else Color("ffb54d")
				draw_colored_polygon(PackedVector2Array([bp + Vector2(0, -7), bp + Vector2(5, 0), bp + Vector2(0, 7), bp + Vector2(-5, 0)]), bcol)
				draw_line(bp + Vector2(0, -7), bp + Vector2(0, -12), bcol, 2.0)
				draw_string(ThemeDB.fallback_font, bp + Vector2(8, -2), String(bc.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, bcol)
		# Sprint 10: the Antipodal Waystone, once reached (honey star).
		var wsp := WorldMap4T.waystone_marker(host)
		if wsp.is_finite():
			var sp := world_to_px(wsp)
			var star := PackedVector2Array()
			for i in 10:
				var rr := 8.0 if i % 2 == 0 else 3.5
				var ang := -PI * 0.5 + TAU * float(i) / 10.0
				star.append(sp + Vector2(cos(ang), sin(ang)) * rr)
			draw_colored_polygon(star, Color("f5c249"))
			draw_string(ThemeDB.fallback_font, sp + Vector2(10, 4), "Antipodal Waystone", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("f5c249"))
		_draw_biome_legend()
		# Player.
		var pp := world_to_px(Vector2(host.player.global_position.x, host.player.global_position.z))
		draw_circle(pp, 5.0, Color.WHITE)
		draw_arc(pp, 8.0, 0.0, TAU, 16, Color(0.36, 0.96, 1.0), 2.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.32, 0.72, 0.88, 0.55), false, 1.5)
		var gr := get_global_rect()
		WorldMap4T.last_view = {"rect": [gr.position.x, gr.position.y, gr.size.x, gr.size.y],
			"bounds": [bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y],
			"scale": scale_px, "origin": [origin.x, origin.y]}


## Sprint 10: the Antipodal Waystone's map position (x, z) once the explorer reached it; Vector2.INF before.
static func waystone_marker(host) -> Vector2:
	if host == null or host.get("journal_ctl") == null or host.state == null or host.state.get("journal10") == null:
		return Vector2.INF
	if not host.state.journal10.antipode_reached:
		return Vector2.INF
	var site: Dictionary = host.journal_ctl.site()
	if site.is_empty():
		return Vector2.INF
	var p: Vector3 = site.pos
	return Vector2(p.x, p.z)


## Builds the Surface view into `body` (Phase4JUI._body_host). `ui` is the Phase4JUI.
static func render(ui, body: Control) -> void:
	var host = ui.host
	var st: GameState1B = host.state
	var e := st.exp4t
	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	body.add_child(split)
	var canvas := Canvas.new()
	canvas.name = "WorldMapCanvas"
	canvas.host = host
	canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.clip_contents = true   # the grid / zones are drawn in world scale: never over the layer tabs or outside the window
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.size_flags_stretch_ratio = 1.8
	canvas.custom_minimum_size = Vector2(320, 240)
	canvas.picked.connect(func(xz: Vector2) -> void:
		var r := e.add_waypoint("", Vector3(xz.x, 0.0, xz.y), "surface")
		ui.map_msg = ("Waypoint placed at (%.0f, %.0f)" % [xz.x, xz.y]) if bool(r.ok) else String(r.reason)
		ui.refresh())
	split.add_child(canvas)
	# The side list scrolls, so the map always fits the window (800x600 .. 1920x1080).
	var side_scroll := ScrollContainer.new()
	side_scroll.name = "WorldMapSide"
	side_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.size_flags_stretch_ratio = 1.0
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.custom_minimum_size = Vector2(220, 200)
	split.add_child(side_scroll)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 5)
	side_scroll.add_child(side)
	var g := e.active_guidance(host.player.global_position)
	if st.beacons4u != null:
		var bl := st.beacons4u.beacons()
		if not bl.is_empty():
			side.add_child(ui._mk_label("Exploration Beacons %d · E at an active beacon to fast travel" % bl.size(), 13, Color("9cffe8")))
			for bc in bl:
				var bpos: Vector3 = bc.pos
				side.add_child(ui._mk_label("%s %s · %s · %d m" % ["◆" if bool(bc.active) else "◇", String(bc.name),
					"active" if bool(bc.active) else "not activated", int(round(WorldWrap.wrapped_distance_xz(bpos, host.player.global_position)))],
					11, Color("5cf2d6") if bool(bc.active) else Color("ffb54d")))
	side.add_child(ui._mk_label("Waypoints %d / %d · click the map to add" % [e.waypoints.size(), ExplorationState4T.MAX_WAYPOINTS], 13, Color(0.55, 0.98, 0.90)))
	if not g.is_empty():
		side.add_child(ui._mk_label("Active: %s · %.0f m · bearing %03.0f°" % [String(g.name), float(g.distance), float(g.bearing)], 12, Color(1.0, 0.86, 0.52)))
	if String(ui.map_msg) != "":
		side.add_child(ui._mk_label(String(ui.map_msg), 11, Color(0.84, 0.92, 1.0)))
	var name_edit := LineEdit.new()
	name_edit.name = "WaypointName"
	name_edit.placeholder_text = "Name for the active waypoint"
	name_edit.max_length = ExplorationState4T.MAX_NAME
	name_edit.text_submitted.connect(func(txt: String) -> void:
		var w := e.waypoint(e.active_waypoint)
		if not w.is_empty():
			e.edit_waypoint(String(w.id), txt, String(w.icon), String(w.color))
		ui.refresh())
	side.add_child(name_edit)
	for w in e.waypoints:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		side.add_child(row)
		var wid := String(w.id)
		var wc: Color = COLORS.get(String(w.color), Color.WHITE)
		var act: Button = ui._styled_button(("● " if wid == e.active_waypoint else "○ ") + String(w.name), Color(0.08, 0.13, 0.22), wc, 11)
		act.name = "Act_map_active_" + wid
		act.pressed.connect(func() -> void:
			e.set_active(wid)
			ui.refresh())
		row.add_child(act)
		var sty: Button = ui._styled_button("%s/%s" % [String(w.icon), String(w.color)], Color(0.06, 0.09, 0.16), wc, 10)
		sty.name = "Act_map_style_" + wid
		sty.pressed.connect(func() -> void:
			var ww := e.waypoint(wid)
			var ii := (ExplorationState4T.WAYPOINT_ICONS.find(String(ww.icon)) + 1) % ExplorationState4T.WAYPOINT_ICONS.size()
			var cc := (ExplorationState4T.WAYPOINT_COLORS.find(String(ww.color)) + 1) % ExplorationState4T.WAYPOINT_COLORS.size()
			e.edit_waypoint(wid, "", ExplorationState4T.WAYPOINT_ICONS[ii], ExplorationState4T.WAYPOINT_COLORS[cc])
			ui.refresh())
		row.add_child(sty)
		var del: Button = ui._styled_button("✕", Color(0.18, 0.06, 0.09), Color(1.0, 0.4, 0.5), 10)
		del.name = "Act_map_delete_" + wid
		del.pressed.connect(func() -> void:
			e.remove_waypoint(wid)
			ui.refresh())
		row.add_child(del)
	side.add_child(HSeparator.new())
	side.add_child(ui._mk_label("Field Journal · %d places found · %d recorded" % [e.seen.size(), e.claimed.size()], 13, Color(0.55, 0.98, 0.90)))
	var shown := 0
	var ids: Array = e.seen.keys()
	ids.sort()
	for id in ids:
		if shown >= 8:
			break
		var d := e.discovery_def(String(id))
		if d.is_empty():
			continue
		var mark := "✓ " if e.is_claimed(String(id)) else "◆ "
		side.add_child(ui._mk_label(mark + String(d.name) + " — " + String(d.get("info", "")), 10, Color(0.80, 0.88, 0.98)))
		shown += 1
