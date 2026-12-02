class_name MinimapWidget
extends Control
## Phase 4D Tactical Minimap for STARLiT.
## Draws proportional world zones (Ship, Pond, Camp/Nest, River, Quarry/Ridge,
## Giant Root Forest, Bioluminescent Wetlands, Crystal Highlands) and live
## actor blips (Explorer, Lumen, Emberling, Rover, Drone, Beacon/Pod).

const WORLD_MIN := Vector2(-24.0, -84.0)
const WORLD_MAX := Vector2(106.0, 32.0)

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
var zone_name := "Landing Clearing"


func _ready() -> void:
	custom_minimum_size = Vector2(168, 118)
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


func update_frontier(p_outposts: Array[Vector3], p_discovered: Array) -> void:
	outpost_positions = p_outposts
	discovered_frontier = p_discovered


func _resolve_zone(p: Vector2) -> String:
	if FrontierState.is_in_frontier(Vector3(p.x, 0.0, p.y)):
		var fc := FrontierState.world_to_chunk(Vector3(p.x, 0.0, p.y))
		return "Frontier (%d,%d) ←Home" % [fc.x, fc.y]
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


func _to_px(world_xz: Vector2) -> Vector2:
	var span := WORLD_MAX - WORLD_MIN
	var nx := clampf((world_xz.x - WORLD_MIN.x) / span.x, 0.03, 0.97)
	var ny := clampf((world_xz.y - WORLD_MIN.y) / span.y, 0.05, 0.84)
	return Vector2(nx * size.x, ny * size.y)


func _rect_px(r: Rect2) -> Rect2:
	var a := _to_px(r.position)
	var b := _to_px(r.end)
	return Rect2(a, b - a)


func _draw() -> void:
	var bg := Rect2(Vector2.ZERO, size)
	draw_rect(bg, Color(0.025, 0.04, 0.085, 0.82), true)
	# Subtle radar grid
	for gx in [0.25, 0.5, 0.75]:
		draw_line(Vector2(size.x * gx, 0.0), Vector2(size.x * gx, size.y - 16.0), Color(0.24, 0.42, 0.58, 0.16), 1.0)
	for gy in [0.28, 0.56]:
		draw_line(Vector2(0.0, size.y * gy), Vector2(size.x, size.y * gy), Color(0.24, 0.42, 0.58, 0.16), 1.0)
	if on_forest:
		# World zones
		draw_rect(_rect_px(Rect2(-20.0, -14.0, 40.0, 32.0)), Color(0.10, 0.16, 0.26, 0.55), true)
		draw_rect(_rect_px(Rect2(-14.0, 4.4, 3.0, 8.2)), Color(0.12, 0.56, 0.52, 0.75), true)      # River
		draw_rect(_rect_px(Rect2(1.5, -10.5, 8.5, 6.5)), Color(0.14, 0.64, 0.56, 0.75), true)      # Pond
		draw_rect(_rect_px(Rect2(-16.0, -8.5, 7.5, 6.5)), Color(0.48, 0.18, 0.42, 0.65), true)     # Nest/Camp
		draw_rect(_rect_px(Rect2(-3.5, 13.0, 7.0, 5.0)), Color(0.86, 0.58, 0.22, 0.78), true)      # Ship
		draw_rect(_rect_px(Rect2(20.0, 3.4, 8.0, 3.2)), Color(0.28, 0.30, 0.38, 0.70), true)       # Quarry Road
		draw_rect(_rect_px(Rect2(28.0, -1.0, 8.0, 12.0)), Color(0.22, 0.28, 0.38, 0.72), true)     # Quarry Pit
		draw_rect(_rect_px(Rect2(28.0, -19.0, 8.0, 17.0)), Color(0.20, 0.36, 0.44, 0.72), true)    # Crescent Ridge
		draw_rect(_rect_px(Rect2(28.0, -29.0, 16.0, 10.0)), Color(0.14, 0.38, 0.34, 0.78), true)   # Giant Root Forest
		draw_rect(_rect_px(Rect2(44.0, -29.0, 16.0, 12.0)), Color(0.14, 0.50, 0.48, 0.76), true)   # Biolum Wetlands
		draw_rect(_rect_px(Rect2(47.5, -26.5, 8.5, 6.5)), Color(0.20, 0.84, 0.76, 0.85), true)     # Wetland Pool
		draw_rect(_rect_px(Rect2(44.0, -17.0, 16.0, 12.0)), Color(0.32, 0.28, 0.62, 0.78), true)   # Crystal Highlands
		draw_rect(_rect_px(Rect2(44.0, -49.0, 20.0, 16.0)), Color(0.14, 0.60, 0.78, 0.80), true)   # Shallow Glow Reef
		draw_rect(_rect_px(Rect2(44.0, -65.0, 20.0, 16.0)), Color(0.14, 0.36, 0.68, 0.80), true)   # Abyssal Root Caverns
		draw_rect(_rect_px(Rect2(44.0, -81.0, 20.0, 16.0)), Color(0.36, 0.22, 0.72, 0.84), true)   # Crystal Abyss
		# Discovered Seeded Frontier chunks
		for k in discovered_frontier:
			var parts := String(k).split(",")
			if parts.size() == 2:
				var fr := FrontierState.chunk_rect(int(parts[0]), int(parts[1]))
				draw_rect(_rect_px(fr), Color(0.18, 0.44, 0.42, 0.65), true)
		# Frontier Gate landmark (amber triangle at 36, 5)
		var gp := _to_px(Vector2(36.0, 5.0))
		draw_circle(gp, 3.0, Color(1.0, 0.78, 0.26))
	# Outpost markers (distinct mint-amber hollow square so never confused with Rover or Beacon)
	if on_forest:
		for op in outpost_positions:
			var opp := _to_px(Vector2(op.x, op.z))
			draw_rect(Rect2(opp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.42, 0.98, 0.82), false, 1.5)
	# Blips
	if rover_pos is Vector3 and on_forest:
		var rp := _to_px(Vector2(rover_pos.x, rover_pos.z))
		draw_rect(Rect2(rp - Vector2(2.5, 2.5), Vector2(5, 5)), Color(1.0, 0.74, 0.32), true)
	if beacon_pos is Vector3:
		var bp := _to_px(Vector2(beacon_pos.x, beacon_pos.z))
		draw_arc(bp, 4.0, 0.0, TAU, 12, Color(1.0, 0.78, 0.30), 1.4)
	if pod_pos is Vector3:
		var pp := _to_px(Vector2(pod_pos.x, pod_pos.z))
		draw_arc(pp, 4.0, 0.0, TAU, 12, Color(0.35, 0.98, 0.88), 1.4)
	if lumen_pos is Vector3:
		draw_circle(_to_px(Vector2(lumen_pos.x, lumen_pos.z)), 2.5, Color(0.45, 1.0, 0.85))
	if ember_pos is Vector3:
		draw_circle(_to_px(Vector2(ember_pos.x, ember_pos.z)), 2.5, Color(1.0, 0.52, 0.24))
	if drone_pos is Vector3:
		draw_circle(_to_px(Vector2(drone_pos.x, drone_pos.z)), 2.8, Color(0.36, 0.94, 1.0))
	# Explorer blip + facing tick
	var ep := _to_px(Vector2(player_pos.x, player_pos.z))
	var dir2 := Vector2(aim_dir.x, aim_dir.z)
	if dir2.length_squared() > 0.01:
		dir2 = dir2.normalized() * 6.0
		draw_line(ep, ep + dir2, Color(0.45, 0.96, 1.0), 1.5)
	draw_circle(ep, 3.2, Color(0.96, 0.98, 1.0))
	# When deep in Frontier, draw amber directional guide back toward Frontier Gate / Ship
	if on_forest and FrontierState.is_in_frontier(player_pos):
		var home_px := _to_px(Vector2(36.0, 5.0))
		var to_home := (home_px - ep)
		if to_home.length() > 8.0:
			var tip := ep + to_home.normalized() * 11.0
			draw_line(ep, tip, Color(1.0, 0.78, 0.28, 0.9), 1.6)
	# Footer zone strip
	draw_rect(Rect2(0.0, size.y - 16.0, size.x, 16.0), Color(0.02, 0.03, 0.06, 0.92), true)
	var font := ThemeDB.fallback_font
	if font:
		draw_string(font, Vector2(6.0, size.y - 4.0), zone_name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 10.0, 10, Color(0.62, 0.94, 0.92))
	draw_rect(bg, Color(0.36, 0.88, 1.0, 0.55), false, 1.2)
