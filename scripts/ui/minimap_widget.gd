class_name MinimapWidget
extends Control
## Tactical Minimap for STARLiT (Player-Centered Continuous Scrolling).
## Smoothly tracks Explorer XZ within and across chunks at uniform X/Z scale,
## clips all terrain to the drawable viewport frame, leaves dedicated footer
## space, and computes the Home/Gate guide arrow from the un-clamped world vector.

const PX_PER_METER := 2.4
const FOOTER_H := 18.0
const FRAME_PAD := 2.0
const HOME_GATE_XZ := Vector2(36.0, 5.0)
const SHIP_XZ := Vector2(0.0, 15.0)

var on_forest := true
var player_pos := Vector3.ZERO
var aim_dir := Vector3.FORWARD
var lumen_pos: Variant = null
var ember_pos: Variant = null
var rover_pos: Variant = null
var drone_pos: Variant = null
var beacon_pos: Variant = null
var pod_pos: Variant = null
var outpost_positions: Array[Vector3] = []
var discovered_frontier: Array = []
var layer_name := ""
var cave_entrance_xz: Variant = null
var cave_exit_xz: Variant = null
var zone_name := "Landing Clearing"
var ug_spec: Dictionary = {}
var ug_explored: Dictionary = {}
var ug_broken_walls: Dictionary = {}
var ug_outposts: Array[Vector3] = []
var ug_depth_m := 0
## Phase 4O: settlement / dungeon markers [{pos: Vector2, color: Color, kind: "settlement"|"dungeon", found: bool}].
var civ_markers: Array = []
## Phase 4O dungeon zone: {layer_id, name, rooms [{id, rect, kind, solved}], corridors, exit}.
var dungeon_spec: Dictionary = {}
var dungeon_visited: Dictionary = {}
## Phase 4P P5: active cargo drones on current layer [{pos: Vector2, flying: bool}].
var cargo_drones: Array = []
## Phase 4T: active waypoint {name, x, z, color, layer} and seen discoveries (surface xz, claimed).
var waypoint: Dictionary = {}
var discovery_pips: Array = []


func _ready() -> void:
	custom_minimum_size = Vector2(176, 126)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func update_radar(p_pos: Vector3, p_aim: Vector3, p_lumen: Variant, p_ember: Variant,
		p_rover: Variant, p_drone: Variant, p_beacon: Variant, p_pod: Variant, p_forest: bool) -> void:
	player_pos = p_pos
	aim_dir = p_aim
	lumen_pos = p_lumen
	ember_pos = p_ember
	rover_pos = p_rover
	drone_pos = p_drone
	beacon_pos = p_beacon
	pod_pos = p_pod
	on_forest = p_forest
	zone_name = _resolve_zone(Vector2(p_pos.x, p_pos.z)) if p_forest else "Off-World"
	queue_redraw()


## Sprint 12A: `p_seed` colours the discovered chunks by macro biome (BiomeMapS12) and names the biome in the footer.
var world_seed := 0


func update_frontier(p_outposts: Array[Vector3], p_discovered: Array, p_seed := 0) -> void:
	outpost_positions = p_outposts
	discovered_frontier = p_discovered
	world_seed = p_seed


func update_layer(p_layer: String, p_entrance: Variant = null, p_exit: Variant = null) -> void:
	layer_name = p_layer
	cave_entrance_xz = p_entrance
	cave_exit_xz = p_exit
	if p_layer == "":
		ug_spec = {}
		ug_explored = {}
		ug_broken_walls = {}
		ug_outposts = []
		ug_depth_m = 0
	zone_name = _resolve_zone(Vector2(player_pos.x, player_pos.z)) if on_forest else "Off-World"
	queue_redraw()


func update_dungeon(p_spec: Dictionary, p_visited: Dictionary) -> void:
	dungeon_spec = p_spec
	dungeon_visited = p_visited
	if not p_spec.is_empty():
		zone_name = String(p_spec.get("name", "Dungeon"))
	queue_redraw()


func update_underground(p_layer: String, p_depth_m: int, p_spec: Dictionary, p_explored: Dictionary, p_broken_walls: Dictionary, p_outposts: Array[Vector3]) -> void:
	layer_name = p_layer
	ug_depth_m = p_depth_m
	ug_spec = p_spec
	ug_explored = p_explored
	ug_broken_walls = p_broken_walls
	ug_outposts = p_outposts
	if not p_spec.is_empty() and p_spec.get("exit_pos") is Vector3:
		var ep3: Vector3 = p_spec.exit_pos
		cave_exit_xz = Vector2(ep3.x, ep3.z)
	zone_name = _resolve_zone(Vector2(player_pos.x, player_pos.z)) if on_forest else "Off-World"
	queue_redraw()


func _map_rect() -> Rect2:
	return Rect2(FRAME_PAD, FRAME_PAD, maxf(16.0, size.x - FRAME_PAD * 2.0), maxf(16.0, size.y - FOOTER_H - FRAME_PAD * 2.0))


func _map_center() -> Vector2:
	return _map_rect().get_center()


## Continuous world-XZ to minimap-pixel mapping centered on Explorer with equal X & Z scale.
func _to_px(world_xz: Vector2) -> Vector2:
	return _map_center() + _rel(world_xz) * PX_PER_METER


## Sprint 2: on the overworld surface the planet wraps, so markers and chunks are drawn at
## their shortest toroidal offset from the explorer (the far side shows beyond the seam).
func wraps_here() -> bool:
	return on_forest and layer_name == "" and dungeon_spec.is_empty()


func _rel(world_xz: Vector2) -> Vector2:
	var cam := Vector2(player_pos.x, player_pos.z)
	if wraps_here():
		return WorldWrap.wrapped_delta_xz(cam, world_xz)
	return world_xz - cam


## Projects a world-XZ rectangle and clips strictly to the drawable map frame.
func _clip_rect_px(world_rect: Rect2, frame: Rect2) -> Rect2:
	var a := _to_px(world_rect.position)
	var r := Rect2(a, world_rect.size * PX_PER_METER)   # one offset for the whole rect (Sprint 2)
	if not r.intersects(frame):
		return Rect2()
	return r.intersection(frame)


func _draw_clipped_rect(world_rect: Rect2, frame: Rect2, color: Color) -> void:
	var clipped := _clip_rect_px(world_rect, frame)
	if clipped.size.x > 0.5 and clipped.size.y > 0.5:
		draw_rect(clipped, color, true)


## Returns world-space unit vector from Explorer toward Frontier Gate (computed BEFORE screen clamping).
func home_world_dir() -> Vector2:
	var v := HOME_GATE_XZ - Vector2(player_pos.x, player_pos.z)
	return v.normalized() if v.length_squared() > 0.0001 else Vector2.ZERO


func _clamp_to_edge(pt: Vector2, frame: Rect2, inset := 5.0) -> Vector2:
	var c := frame.get_center()
	var d := pt - c
	if d.length_squared() < 0.0001:
		return c
	var hx := maxf(4.0, frame.size.x * 0.5 - inset)
	var hy := maxf(4.0, frame.size.y * 0.5 - inset)
	var sx := hx / absf(d.x) if absf(d.x) > 0.0001 else INF
	var sy := hy / absf(d.y) if absf(d.y) > 0.0001 else INF
	var t := minf(sx, sy)
	return c + d * minf(1.0, t)


func _resolve_zone(p: Vector2) -> String:
	if layer_name != "":
		var ex_dist := int(round((cave_exit_xz - p).length())) if cave_exit_xz is Vector2 else 0
		if ug_depth_m > 0:
			return "[%s] -%dm · Exit %dm" % [layer_name, ug_depth_m, ex_dist]
		return "[%s] Cavern · Exit %dm" % [layer_name, ex_dist]
	if FrontierState.is_in_frontier(Vector3(p.x, 0.0, p.y)):
		var fc := FrontierState.world_to_chunk(Vector3(p.x, 0.0, p.y))
		var dist_m := int(round(WorldWrap.wrapped_delta_xz(p, HOME_GATE_XZ).length()))
		var bname := BiomeMapS12.display_name(BiomeMapS12.chunk_biome(fc.x, fc.y, world_seed))
		return "%s (%d,%d) · Gate %dm" % [bname, fc.x, fc.y, dist_m]
	if Rect2(44.0, -81.0, 20.0, 16.0).has_point(p):
		return "Crystal Abyss"
	if Rect2(44.0, -65.0, 20.0, 16.0).has_point(p):
		return "Abyssal Root Caverns"
	if Rect2(44.0, -49.0, 20.0, 16.0).has_point(p):
		return "Shallow Glow Reef"
	if Rect2(44.0, -17.0, 16.0, 12.0).has_point(p):
		return "Crystal Highlands"
	if Rect2(44.0, -29.0, 16.0, 12.0).has_point(p):
		return "Biolum Wetlands"
	if Rect2(28.0, -29.0, 16.0, 10.0).has_point(p):
		return "Giant Root Forest"
	if Rect2(28.0, -19.0, 8.0, 17.0).has_point(p):
		return "Crescent Ridge"
	if Rect2(20.0, -1.0, 16.0, 12.0).has_point(p):
		return "Cyan Quarry"
	if Rect2(-20.0, 4.0, 12.0, 8.5).has_point(p):
		return "River Glade"
	if Rect2(-18.0, -10.0, 10.0, 10.0).has_point(p):
		return "Camp & Nest"
	if Rect2(-4.0, 11.5, 8.0, 7.0).has_point(p):
		return "Ship Hub"
	if Rect2(0.0, -11.0, 11.0, 10.0).has_point(p):
		return "Biolum Pond"
	return "Landing Clearing"


func _draw_world_grid(frame: Rect2) -> void:
	var step := FrontierState.CHUNK_SIZE
	var cam := Vector2(player_pos.x, player_pos.z)
	var half_w := frame.size.x * 0.5 / PX_PER_METER
	var half_h := frame.size.y * 0.5 / PX_PER_METER
	var x0: float = FrontierState.ORIGIN.x + floorf((cam.x - half_w - FrontierState.ORIGIN.x) / step) * step
	var z0: float = FrontierState.ORIGIN.y + floorf((cam.y - half_h - FrontierState.ORIGIN.y) / step) * step
	var grid_col := Color(0.26, 0.48, 0.64, 0.22) if layer_name == "" else Color(0.42, 0.34, 0.68, 0.24)
	var wx: float = x0
	while wx <= cam.x + half_w + step:
		var px := _to_px(Vector2(wx, cam.y)).x
		if px >= frame.position.x and px <= frame.end.x:
			draw_line(Vector2(px, frame.position.y), Vector2(px, frame.end.y), grid_col, 1.0)
		wx += step
	var wz: float = z0
	while wz <= cam.y + half_h + step:
		var py := _to_px(Vector2(cam.x, wz)).y
		if py >= frame.position.y and py <= frame.end.y:
			draw_line(Vector2(frame.position.x, py), Vector2(frame.end.x, py), grid_col, 1.0)
		wz += step


## Dungeon zone: corridors, visited rooms (solved = teal, open = violet, reward = gold),
## the exit portal and an arrow back to it.
func _draw_dungeon(frame: Rect2, ep: Vector2) -> void:
	var lid := String(dungeon_spec.get("layer_id", ""))
	for c: Rect2 in dungeon_spec.get("corridors", []):
		_draw_clipped_rect(c, frame, Color(0.16, 0.16, 0.26, 0.6))
	for rm: Dictionary in dungeon_spec.get("rooms", []):
		if not dungeon_visited.has("%s:%s" % [lid, String(rm.id)]):
			continue
		var col := Color(0.16, 0.36, 0.34, 0.86) if bool(rm.get("solved", false)) else Color(0.24, 0.16, 0.36, 0.86)
		if String(rm.get("kind", "")) == "reward":
			col = Color(0.46, 0.38, 0.14, 0.88)
		_draw_clipped_rect(rm.rect as Rect2, frame, col)
	_draw_world_grid(frame)
	if dungeon_spec.get("exit") is Vector2:
		var ex: Vector2 = dungeon_spec.exit
		var epx := _to_px(ex)
		var edraw := epx if frame.has_point(epx) else _clamp_to_edge(epx, frame, 7.0)
		draw_circle(edraw, 3.6, Color(0.42, 0.98, 0.82))
		var to_ex := ex - Vector2(player_pos.x, player_pos.z)
		if to_ex.length() > 3.0:
			var edir := to_ex.normalized()
			draw_line(ep + edir * 4.5, ep + edir * 13.0, Color(0.42, 0.98, 0.82, 0.92), 1.7)
			_draw_arrow_head(ep + edir * 13.0, edir, Color(0.55, 1.0, 0.88, 0.95), 4.8)


func _draw_arrow_head(tip: Vector2, dir: Vector2, col: Color, head_len := 5.5) -> void:
	var perp := Vector2(-dir.y, dir.x)
	draw_line(tip, tip - dir * head_len + perp * (head_len * 0.55), col, 1.6)
	draw_line(tip, tip - dir * head_len - perp * (head_len * 0.55), col, 1.6)


func _draw() -> void:
	var bg := Rect2(Vector2.ZERO, size)
	var frame := _map_rect()
	var ep := _map_center()
	draw_rect(bg, Color(0.025, 0.04, 0.085, 0.86), true)
	draw_rect(frame, Color(0.03, 0.055, 0.10, 0.92) if layer_name == "" else Color(0.05, 0.03, 0.09, 0.94), true)

	if not dungeon_spec.is_empty():
		_draw_dungeon(frame, ep)
	elif on_forest and layer_name == "":
		# Handcrafted core zones (strictly clipped to frame)
		_draw_clipped_rect(Rect2(-21.0, -15.5, 42.0, 34.0), frame, Color(0.10, 0.16, 0.26, 0.60))     # Landing
		_draw_clipped_rect(Rect2(-14.0, 4.4, 3.0, 8.2), frame, Color(0.12, 0.56, 0.52, 0.80))         # River
		_draw_clipped_rect(Rect2(1.5, -10.5, 8.5, 6.5), frame, Color(0.14, 0.64, 0.56, 0.80))         # Pond
		_draw_clipped_rect(Rect2(-16.0, -8.5, 7.5, 6.5), frame, Color(0.48, 0.18, 0.42, 0.68))        # Camp/Nest
		_draw_clipped_rect(Rect2(-3.5, 13.0, 7.0, 5.0), frame, Color(0.86, 0.58, 0.22, 0.82))         # Ship
		_draw_clipped_rect(Rect2(20.5, 3.4, 7.5, 3.2), frame, Color(0.28, 0.30, 0.38, 0.76))          # Quarry Road
		_draw_clipped_rect(Rect2(28.0, -1.0, 8.0, 12.0), frame, Color(0.22, 0.28, 0.38, 0.78))        # Quarry Pit
		_draw_clipped_rect(Rect2(28.0, -19.0, 8.0, 18.0), frame, Color(0.20, 0.36, 0.44, 0.76))       # Quarry Hollow
		_draw_clipped_rect(Rect2(28.0, -29.0, 16.0, 10.0), frame, Color(0.14, 0.38, 0.34, 0.80))      # Giant Root Forest
		_draw_clipped_rect(Rect2(44.0, -29.0, 16.0, 12.0), frame, Color(0.14, 0.50, 0.48, 0.78))      # Biolum Wetlands
		_draw_clipped_rect(Rect2(47.5, -26.5, 8.5, 6.5), frame, Color(0.20, 0.84, 0.76, 0.88))        # Wetland Pool
		_draw_clipped_rect(Rect2(44.0, -17.0, 16.0, 12.5), frame, Color(0.32, 0.28, 0.62, 0.80))      # Crystal Highlands
		_draw_clipped_rect(Rect2(44.0, -49.0, 20.0, 16.5), frame, Color(0.14, 0.60, 0.78, 0.82))      # Shallow Reef
		_draw_clipped_rect(Rect2(44.0, -65.0, 20.0, 16.5), frame, Color(0.14, 0.36, 0.68, 0.82))      # Abyssal Caverns
		_draw_clipped_rect(Rect2(44.0, -81.0, 20.0, 16.5), frame, Color(0.36, 0.22, 0.72, 0.84))      # Crystal Abyss

		# Discovered Seeded Frontier chunks (draw exact walkable sub-rects, clipped to frame!)
		for k in discovered_frontier:
			var parts := String(k).split(",")
			if parts.size() == 2:
				var fcx := int(parts[0])
				var fcz := int(parts[1])
				var bcol := BiomeMapS12.color_of(BiomeMapS12.chunk_biome(fcx, fcz, world_seed)).darkened(0.45)
				for sub_r: Rect2 in FrontierState.free_rects_for_chunk(fcx, fcz):
					_draw_clipped_rect(sub_r, frame, Color(bcol, 0.66))
				if fcz == 0 and fcx >= 0:
					var rr := FrontierState.chunk_rect(fcx, fcz)
					_draw_clipped_rect(Rect2(rr.position.x, 3.2, rr.size.x, 3.6), frame, Color(0.34, 0.28, 0.22, 0.72))

		# World-anchored 16m scrolling chunk grid (proves sub-chunk movement at a glance)
		_draw_world_grid(frame)

		# Frontier Gate landmark (amber dot at 36, 5)
		var gp := _to_px(HOME_GATE_XZ)
		if frame.has_point(gp):
			draw_circle(gp, 3.4, Color(1.0, 0.78, 0.26))
			draw_arc(gp, 5.0, 0.0, TAU, 12, Color(1.0, 0.86, 0.45, 0.65), 1.0)

		# Surface Cave Entrance marker (violet diamond when configured)
		if cave_entrance_xz is Vector2:
			var cp := _to_px(cave_entrance_xz)
			if frame.has_point(cp):
				draw_circle(cp, 3.4, Color(0.78, 0.48, 1.0))
				draw_arc(cp, 5.2, 0.0, TAU, 12, Color(0.86, 0.64, 1.0, 0.85), 1.2)

		# Phase 4O markers: settlements = diamond (filled once found), dungeons = small triangle.
		for mk: Dictionary in civ_markers:
			var mp := _to_px(mk.pos)
			if not frame.has_point(mp):
				mp = _clamp_to_edge(mp, frame, 6.0) if bool(mk.found) and String(mk.kind) == "settlement" else Vector2(-999, -999)
				if mp.x < -900:
					continue
			var mc: Color = mk.color
			if String(mk.kind) == "settlement":
				var pts := PackedVector2Array([mp + Vector2(0, -5), mp + Vector2(5, 0), mp + Vector2(0, 5), mp + Vector2(-5, 0)])
				if bool(mk.found):
					draw_colored_polygon(pts, mc)
				pts.append(pts[0])
				draw_polyline(pts, mc.lightened(0.3), 1.2)
			else:
				var tri := PackedVector2Array([mp + Vector2(0, -4), mp + Vector2(4, 3), mp + Vector2(-4, 3), mp + Vector2(0, -4)])
				draw_polyline(tri, mc if bool(mk.found) else Color(0.6, 0.6, 0.66, 0.7), 1.4)
		# Outpost markers (mint-amber hollow square)
		for op in outpost_positions:
			var opp := _to_px(Vector2(op.x, op.z))
			if frame.has_point(opp):
				draw_rect(Rect2(opp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.42, 0.98, 0.82), false, 1.5)
	elif on_forest and layer_name != "":
		# Multilayer Underground Minimap with Fog of War (explored rooms bright, unexplored hidden)
		if not ug_spec.is_empty():
			var ug_lid := String(ug_spec.get("layer_id", ""))
			for c: Rect2 in ug_spec.get("corridors", []):
				_draw_clipped_rect(c, frame, Color(0.14, 0.14, 0.24, 0.55))
			for rm: Dictionary in ug_spec.get("rooms", []):
				var explored: bool = ug_explored.has("%s:%s" % [ug_lid, String(rm.id)])
				if not explored:
					continue
				var rcol := Color(0.18, 0.34, 0.30, 0.85) if bool(rm.get("safe_zone", false)) else Color(0.17, 0.14, 0.30, 0.82)
				if String(rm.get("kind", "")) == "boss":
					rcol = Color(0.32, 0.12, 0.28, 0.88)
				_draw_clipped_rect(rm.rect as Rect2, frame, rcol)
			for wr in ug_spec.get("water_rects", []):
				_draw_clipped_rect(wr as Rect2, frame, Color(0.18, 0.56, 0.82, 0.88))
			_draw_world_grid(frame)
			# Intact destructible walls (amber marker)
			for w: Dictionary in ug_spec.get("destructible_walls", []):
				if ug_broken_walls.has(String(w.id)):
					continue
				var wp3: Vector3 = w.pos
				var wpx := _to_px(Vector2(wp3.x, wp3.z))
				if frame.has_point(wpx):
					draw_rect(Rect2(wpx - Vector2(3.0, 2.0), Vector2(6.0, 4.0)), Color(1.0, 0.72, 0.26), true)
			# Next Layer shaft (violet diamond)
			if ug_spec.get("next_layer_pos") is Vector3:
				var np3: Vector3 = ug_spec.next_layer_pos
				var npx := _to_px(Vector2(np3.x, np3.z))
				var ndraw := npx if frame.has_point(npx) else _clamp_to_edge(npx, frame, 7.0)
				draw_circle(ndraw, 3.4, Color(0.78, 0.45, 1.0))
				draw_arc(ndraw, 5.0, 0.0, TAU, 12, Color(0.88, 0.65, 1.0, 0.85), 1.2)
			# Shortcut Up shaft (cyan ring)
			if ug_spec.get("shortcut_up_pos") is Vector3:
				var sp3: Vector3 = ug_spec.shortcut_up_pos
				var spx := _to_px(Vector2(sp3.x, sp3.z))
				if frame.has_point(spx):
					draw_arc(spx, 4.5, 0.0, TAU, 12, Color(0.35, 0.96, 1.0), 1.5)
			# Underground Outpost / Elevator markers
			for uop in ug_outposts:
				var uopp := _to_px(Vector2(uop.x, uop.z))
				if frame.has_point(uopp):
					draw_rect(Rect2(uopp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.42, 0.98, 0.82), false, 1.5)
		else:
			_draw_clipped_rect(CaveState.CHAMBER_RECT, frame, Color(0.16, 0.11, 0.28, 0.78))
			_draw_clipped_rect(CaveState.CAVE_POOL_RECT, frame, Color(0.18, 0.48, 0.76, 0.85))
			_draw_world_grid(frame)
		if cave_exit_xz is Vector2:
			var ex_px := _to_px(cave_exit_xz)
			var ex_draw := ex_px if frame.has_point(ex_px) else _clamp_to_edge(ex_px, frame, 7.0)
			draw_circle(ex_draw, 3.6, Color(0.42, 0.98, 0.82))
			draw_arc(ex_draw, 5.4, 0.0, TAU, 12, Color(1.0, 0.88, 0.45, 0.85), 1.2)
			var to_ex := (cave_exit_xz as Vector2) - Vector2(player_pos.x, player_pos.z)
			if to_ex.length() > 3.0:
				var edir := to_ex.normalized()
				var etip := ep + edir * 13.0
				draw_line(ep + edir * 4.5, etip, Color(0.42, 0.98, 0.82, 0.92), 1.7)
				_draw_arrow_head(etip, edir, Color(0.55, 1.0, 0.88, 0.95), 4.8)
	else:
		_draw_world_grid(frame)

	# Actor blips (strictly clipped to frame; edge indicators for critical off-screen markers)
	if layer_name == "" and dungeon_spec.is_empty():
		if rover_pos is Vector3 and on_forest:
			var rp := _to_px(Vector2(rover_pos.x, rover_pos.z))
			if frame.has_point(rp):
				draw_rect(Rect2(rp - Vector2(2.8, 2.8), Vector2(5.6, 5.6)), Color(1.0, 0.74, 0.32), true)
			else:
				var erp := _clamp_to_edge(rp, frame, 5.0)
				draw_rect(Rect2(erp - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(1.0, 0.74, 0.32, 0.75), false, 1.2)
		if beacon_pos is Vector3:
			var bp := _to_px(Vector2(beacon_pos.x, beacon_pos.z))
			var bdraw := bp if frame.has_point(bp) else _clamp_to_edge(bp, frame, 6.0)
			draw_arc(bdraw, 4.0, 0.0, TAU, 12, Color(1.0, 0.78, 0.30), 1.4)
		if pod_pos is Vector3:
			var pp := _to_px(Vector2(pod_pos.x, pod_pos.z))
			var pdraw := pp if frame.has_point(pp) else _clamp_to_edge(pp, frame, 6.0)
			draw_arc(pdraw, 4.0, 0.0, TAU, 12, Color(0.35, 0.98, 0.88), 1.4)
		if lumen_pos is Vector3:
			var lp := _to_px(Vector2(lumen_pos.x, lumen_pos.z))
			if frame.has_point(lp):
				draw_circle(lp, 2.5, Color(0.45, 1.0, 0.85))
		if ember_pos is Vector3:
			var emp := _to_px(Vector2(ember_pos.x, ember_pos.z))
			if frame.has_point(emp):
				draw_circle(emp, 2.5, Color(1.0, 0.52, 0.24))
		if drone_pos is Vector3:
			var dp := _to_px(Vector2(drone_pos.x, drone_pos.z))
			if frame.has_point(dp):
				draw_circle(dp, 2.8, Color(0.36, 0.94, 1.0))
	# Phase 4P P5: Cargo Drone markers on current layer (mint/cyan diamonds).
	for cd in cargo_drones:
		if cd is Dictionary and cd.get("pos") is Vector2:
			var cp := _to_px(cd.pos as Vector2)
			if frame.has_point(cp):
				var col := Color(0.35, 1.0, 0.82) if bool(cd.get("flying", false)) else Color(0.55, 0.72, 0.88, 0.8)
				draw_colored_polygon(PackedVector2Array([cp + Vector2(0, -3), cp + Vector2(3, 0), cp + Vector2(0, 3), cp + Vector2(-3, 0)]), col)

	# Home / Frontier Gate directional arrow (computed from un-clamped WORLD vector!)
	if on_forest and layer_name == "" and dungeon_spec.is_empty() and FrontierState.is_in_frontier(player_pos):
		var world_to_gate := HOME_GATE_XZ - Vector2(player_pos.x, player_pos.z)
		if world_to_gate.length() > 4.0:
			var wdir := world_to_gate.normalized()
			var tip := ep + wdir * 14.0
			draw_line(ep + wdir * 4.5, tip, Color(1.0, 0.78, 0.28, 0.95), 1.8)
			_draw_arrow_head(tip, wdir, Color(1.0, 0.84, 0.38, 0.95), 5.0)
			# Also show Home pip on frame border when Gate is off-screen
			var gate_px := _to_px(HOME_GATE_XZ)
			if not frame.has_point(gate_px):
				var edge_home := _clamp_to_edge(ep + wdir * 200.0, frame, 6.0)
				draw_circle(edge_home, 3.0, Color(1.0, 0.76, 0.24))

	# Phase 4T: seen discoveries (mint = to inspect, grey = recorded) and the active waypoint.
	if on_forest and layer_name == "" and dungeon_spec.is_empty():
		for dp in discovery_pips:
			var dpx := _to_px(dp.xz)
			if frame.has_point(dpx):
				var dcol := Color(0.45, 0.5, 0.56) if bool(dp.claimed) else Color(0.45, 1.0, 0.86)
				draw_colored_polygon(PackedVector2Array([dpx + Vector2(0, -3.5), dpx + Vector2(3, 0), dpx + Vector2(0, 3.5), dpx + Vector2(-3, 0)]), dcol)
		if not waypoint.is_empty() and String(waypoint.get("layer", "surface")) == "surface":
			var wxz := Vector2(float(waypoint.x), float(waypoint.z))
			var wcol: Color = waypoint.get("color", Color(0.40, 0.95, 1.0))
			var wpx := _to_px(wxz)
			if frame.has_point(wpx):
				draw_circle(wpx, 3.5, wcol)
				draw_arc(wpx, 6.0, 0.0, TAU, 14, wcol, 1.4)
			else:
				var wdir2 := (wxz - Vector2(player_pos.x, player_pos.z)).normalized()
				var wedge := _clamp_to_edge(ep + wdir2 * 200.0, frame, 6.0)
				_draw_arrow_head(wedge, wdir2, wcol, 6.0)
			var fnt := ThemeDB.fallback_font
			if fnt:
				var dist := wxz.distance_to(Vector2(player_pos.x, player_pos.z))
				draw_string(fnt, frame.position + Vector2(4.0, 11.0), "%s %.0fm" % [String(waypoint.get("name", "WP")), dist], HORIZONTAL_ALIGNMENT_LEFT, frame.size.x - 8.0, 10, wcol)

	# Explorer blip (always centered at ep) + facing tick
	var dir2 := Vector2(aim_dir.x, aim_dir.z)
	if dir2.length_squared() > 0.01:
		dir2 = dir2.normalized() * 7.0
		draw_line(ep, ep + dir2, Color(0.45, 0.96, 1.0), 1.6)
	draw_circle(ep, 3.3, Color(0.96, 0.98, 1.0))
	draw_arc(ep, 4.3, 0.0, TAU, 12, Color(0.35, 0.92, 1.0, 0.55), 1.0)

	# Dedicated footer strip (never overlapped by map drawing)
	draw_rect(Rect2(0.0, size.y - FOOTER_H, size.x, FOOTER_H), Color(0.02, 0.03, 0.06, 0.95), true)
	draw_line(Vector2(0.0, size.y - FOOTER_H), Vector2(size.x, size.y - FOOTER_H), Color(0.36, 0.88, 1.0, 0.35), 1.0)
	var font := ThemeDB.fallback_font
	if font:
		draw_string(font, Vector2(6.0, size.y - 5.0), SpaceThemeLabels.display_text(zone_name), HORIZONTAL_ALIGNMENT_LEFT, size.x - 10.0, 10, Color(0.62, 0.94, 0.92))
	draw_rect(bg, Color(0.36, 0.88, 1.0, 0.55), false, 1.2)
