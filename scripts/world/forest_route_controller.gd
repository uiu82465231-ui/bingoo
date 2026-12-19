class_name ForestRouteController
extends Node3D
## Phase 3 forest route in the forest scene (river glade west of the landing).
## Rules live in ForestRoute (state.route); the explorer's swim/climb states
## live in PlayerController. This node wires them to the level:
##   water area -> player.water_areas (forest only), E at fruit / spring /
##   ladder foot / ladder top, C at the lookout camp, R eats a ration,
##   needs HUD line, walk-speed factor, safe reload points.
## Called from ForestLanding: setup, apply_world, tick, handle_input,
## prompt_for, interact, craft_at_camp, safe_point_for, debug.

const RIVER_CHUNKS := {"RiverWest": preload("res://scenes/world/river_west.tscn"),
	"RiverEast": preload("res://scenes/world/river_east.tscn")}
const LOOKOUT_FOOT := preload("res://scenes/world/lookout_foot.tscn")
const LOOKOUT_DECK := preload("res://scenes/world/lookout_deck.tscn")
# The cliff face at x = -16.5 divides the bank from the deck.
const FOOT_BOUNDS := Rect2(-16.5, 4.5, 3.0, 3.5)
const DECK_BOUNDS := Rect2(-20.0, 4.5, 3.5, 3.5)
const LOAD_DISTANCE := 15.0
const UNLOAD_DISTANCE := 17.0
var resident := {}

var host   # ForestLanding
var root_node: Node3D
var hud_line: Label
var water_rect: Rect2
var glade: Rect2 = Rect2(-20.0, 4.5, 12.0, 8.0)


func setup(p_host) -> void:
	host = p_host
	root_node = host.get_node("Level/ForestRoute")
	water_rect = root_node.get_node("WaterZone").get_meta("rect")
	host.player.swim_speed = float(host._db.tune("route.swim_speed", 2.35))
	host.player.climb_s = float(host._db.tune("route.climb_s", 1.45))
	var root: Control = host.hud.get_node("Root")
	hud_line = Label.new()
	hud_line.name = "RouteLine"
	hud_line.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud_line.offset_left = 14
	hud_line.offset_top = 192
	hud_line.offset_right = 560
	hud_line.offset_bottom = 216
	hud_line.add_theme_font_size_override("font_size", 14)
	hud_line.add_theme_color_override("font_color", Color(0.75, 1.0, 0.7))
	hud_line.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08))
	hud_line.add_theme_constant_override("outline_size", 5)
	# Needs bars are integrated cleanly into Hud1B StatusPanel; keep label hidden to avoid duplicate HUD clutter.
	hud_line.visible = false
	root.add_child(hud_line)


func route() -> ForestRoute:
	return host.state.route


func on_forest() -> bool:
	return host.state.planet_id == Phase2BState.HOME


## Make the scene match state (boot, load, new game, death, travel).
func apply_world() -> void:
	_stream_glade(true)


## Keep a margin around the visible banks and hysteresis at the outer edge.
## Rectangles meet exactly at the center line; use their union for swimming.
func _stream_glade(refresh_sources := false) -> void:
	var p: Vector3 = host.player.global_position
	var point := Vector2(p.x, p.z)
	var bounds := Rect2()
	var changed := false
	for side: String in RIVER_CHUNKS:
		var half := Rect2(water_rect.position, Vector2(water_rect.size.x * 0.5, water_rect.size.y))
		if side == "RiverEast":
			half.position.x += half.size.x
		if _stream_chunk(side, RIVER_CHUNKS[side], half, point):
			changed = true
		if resident.has(side):
			bounds = bounds.merge(half) if bounds.has_area() else half
	# Both ends own geometry used by the same movement. Its lifetime is tied
	# to traverse so a load, death or completed climb also releases the pin.
	var pin: bool = host.player.is_climbing()
	_stream_chunk("LookoutFoot", LOOKOUT_FOOT, FOOT_BOUNDS, point, pin)
	_stream_chunk("LookoutDeck", LOOKOUT_DECK, DECK_BOUNDS, point, pin)
	if changed or refresh_sources:
		var areas: Array = []
		var fy := float(host._db.tune("route.swim_float_y", 0.035))
		if bounds.has_area():
			areas.append({"rect": bounds, "float_y": fy})
		if on_forest() and host.rover_ctl != null and host.rover_ctl.resident.has("BiolumWetlands"):
			areas.append({"rect": Rect2(47.5, -26.5, 8.5, 6.5), "float_y": fy})
		host.player.water_areas = areas
		_refresh_sources()


func _stream_chunk(id: String, packed: PackedScene, area: Rect2, _point: Vector2, pinned := false) -> bool:
	# Nearest of the explorer (or rover) and a flying drone (Phase 4B).
	var distance: float = host.stream_distance(area)
	if resident.has(id):
		if on_forest() and (pinned or distance <= UNLOAD_DISTANCE):
			return false
		var old: Node3D = resident[id]
		root_node.remove_child(old)
		old.queue_free()
		resident.erase(id)
	elif on_forest() and (pinned or distance <= LOAD_DISTANCE):
		var chunk := packed.instantiate()
		root_node.add_child(chunk)
		resident[id] = chunk
	else:
		return false
	return true


func _refresh_sources() -> void:
	for src in route().sources():
		var n := _source_node(src)
		if n:
			var gathered: bool = route().gathered.has(src)
			var v := n.get_node_or_null("Visual")
			if src.begins_with("route_fruit") and v:
				for c in v.get_children():
					if c.name.begins_with("Fruit"):
						(c as Node3D).visible = not gathered
			(n.get_node("Use") as Interactable).enabled = not gathered


func _source_node(id: String) -> Node3D:
	match id:
		"route_fruit_a":
			return root_node.get_node_or_null("RiverEast/RouteFruitA")
		"route_fruit_b":
			return root_node.get_node_or_null("RiverEast/RouteFruitB")
		"route_spring":
			return root_node.get_node_or_null("RiverWest/Spring")
	return null


func in_glade(p: Vector3) -> bool:
	return glade.has_point(Vector2(p.x, p.z))


## Empty outside the route so the main objective can take over.
func objective_hint() -> String:
	var p: Vector3 = host.player.global_position
	var rt := route()
	if rt.progress == ForestRoute.RETURNING:
		if host.player.traverse == "climb":
			return "River Glade: Return to the ship after climbing"
		if p.y >= root_node.get_node("ClimbTop").global_position.y - 0.1 and in_glade(p):
			return "River Glade: Climb down (E) and head back to the ship"
		if p.x < water_rect.end.x and in_glade(p):
			return "River Glade: Swim east, then return to the ship"
		return "River Glade: Return to the ship"
	if not in_glade(p):
		return ""
	if rt.progress == ForestRoute.COMPLETE:
		return "River Glade: Route complete"
	if host.player.traverse == "climb":
		return "River Glade: Finish climbing the ladder"
	var bag: Inventory = host.state.bag
	if bag.count(ForestRoute.RATION) > 0:
		return "River Glade: Eat the trail ration (R) on solid ground"
	if bag.count("fruit_forest") == 0 and (not rt.gathered.has("route_fruit_a") or not rt.gathered.has("route_fruit_b")):
		if p.x < water_rect.end.x:
			return "River Glade: Swim east to pick a forest fruit (E)"
		return "River Glade: Pick a forest fruit (E)"
	if bag.count("water_clean") == 0 and not rt.gathered.has("route_spring"):
		if p.x >= water_rect.position.x:
			return "River Glade: Swim west to the spring"
		return "River Glade: Collect clean water at the spring (E)"
	if bag.count("fruit_forest") == 0 or bag.count("water_clean") == 0:
		return "River Glade: Bring fruit and clean water to the lookout"
	if p.x >= water_rect.position.x:
		return "River Glade: Swim west to the lookout ladder"
	if p.y < root_node.get_node("ClimbTop").global_position.y - 0.1:
		return "River Glade: Climb to the lookout camp (E)"
	return "River Glade: Craft a trail ration at camp (C)"


# --- Per frame --------------------------------------------------------------------

func tick(_delta: float) -> void:
	_stream_glade()
	if on_forest() and host.state.location == "ship":
		route().arrive_at_ship()
	host.player.speed_scale *= route().speed_factor()
	# 4W-04: `started` now means "survival is running" (from the first frame), so the route line follows the route itself
	# (a gathered point, or progress past the outbound leg); the Food / Water bars in the main HUD are always shown.
	var show: bool = not route().gathered.is_empty() or route().progress != ForestRoute.OUTBOUND or in_glade(host.player.global_position) or host.player.traverse != "walk"
	hud_line.visible = show and on_forest() and not host.state.uw.diving
	if hud_line.visible:
		var bag: Inventory = host.state.bag
		hud_line.text = "%s   Food %d   Water %d   Fruit %d   Clean water %d   Rations %d%s" % [
			host.player.traverse.to_upper(), ceili(route().hunger), ceili(route().thirst),
			bag.count("fruit_forest"), bag.count("water_clean"), bag.count(ForestRoute.RATION),
			"   [R] eat" if bag.count(ForestRoute.RATION) > 0 else ""]


func handle_input(pressed: Callable) -> void:
	if pressed.call(&"eat_ration"):
		eat()


func eat() -> bool:
	if host.player.traverse != "walk":
		host.hud.show_toast("Eat on solid ground", 1.5)
		return false
	var err := route().eat(host.state.bag)
	if err != "":
		host.hud.show_toast(err, 2.0)
		return false
	host.hud.show_toast("Trail ration: food %d, water %d" % [ceili(route().hunger), ceili(route().thirst)], 2.5)
	host._autosave("route_eat")
	return true


# --- Interaction ------------------------------------------------------------------

func prompt_for(it: Interactable) -> String:
	match it.kind:
		"route_fruit":
			return "[E] Pick forest fruit"
		"route_water":
			return "[E] Fill a flask with clean water"
		"route_ladder":
			return "[E] %s the ladder" % ("Climb up" if it.target_id == "route_ladder_foot" else "Climb down")
		"route_camp":
			return "[C] Craft trail ration (1 fruit + 1 water)%s" % ("   [R] eat" if host.state.bag.count(ForestRoute.RATION) > 0 else "")
	return ""


## Returns true when the interactable was a route one.
func interact(it: Interactable) -> bool:
	match it.kind:
		"route_fruit", "route_water":
			var err := route().gather(it.target_id, host.state.bag)
			if err != "":
				host.hud.show_toast(err, 2.0)
				return true
			apply_world()
			host._play_recover_pose()
			host.hud.show_toast("+1 %s" % ("Forest fruit" if it.kind == "route_fruit" else "Clean water"), 1.5)
			host._autosave("route_gather")
		"route_ladder":
			climb(it.target_id == "route_ladder_foot")
		"route_camp":
			host.hud.show_toast("C crafts a trail ration here", 1.5)
		_:
			return false
	return true


func climb(up: bool) -> bool:
	var foot: Vector3 = root_node.get_node("ClimbFoot").global_position
	var lip: Vector3 = root_node.get_node("ClimbLip").global_position
	var top: Vector3 = root_node.get_node("ClimbTop").global_position
	var path: Array = [foot, lip, top] if up else [top, lip, foot]
	if not host.player.start_climb(path):
		return false
	host.hud.show_toast("Climbing up to the lookout" if up else "Climbing down", 1.2)
	return true


## C at the lookout camp. Returns true when the camp was the target.
func craft_at_camp() -> bool:
	var use := root_node.get_node_or_null("LookoutDeck/Camp/Use") as Interactable
	if use == null or not use.can_use_from(host.player.global_position, host.player.aim_dir) or host.player.traverse != "walk":
		return false
	var err := route().craft(host.state.bag)
	if err != "":
		host.hud.show_toast(err, 2.5)
	else:
		host.hud.show_toast("Crafted a trail ration. R eats it.", 2.5)
		host._autosave("route_craft")
	return true


# --- Save safety ---------------------------------------------------------------------

## A checkpoint in the water or on the ladder is not a place to stand: return
## the nearest safe point of the route (banks, ladder base, deck), or null
## when `p` is not on the route.
func safe_point_for(p: Vector3) -> Variant:
	if not glade.grow(1.0).has_point(Vector2(p.x, p.z)):
		return null
	var best = null
	var best_d := INF
	for m in root_node.get_node("SafePoints").get_children():
		var q: Vector3 = (m as Node3D).global_position
		var d := q.distance_to(p)
		if d < best_d:
			best_d = d
			best = q
	return best


func unsafe_checkpoint(p: Vector3) -> bool:
	return water_rect.grow(0.4).has_point(Vector2(p.x, p.z))


func debug() -> Dictionary:
	return {
		"traverse": host.player.traverse,
		"started": route().started,
		"hunger": snappedf(route().hunger, 0.1),
		"thirst": snappedf(route().thirst, 0.1),
		"gathered": route().gathered.keys(),
		"in_glade": in_glade(host.player.global_position),
		"hud": hud_line.text if hud_line.visible else "",
		"water_on": not host.player.water_areas.is_empty(),
	}
