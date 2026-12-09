extends RefCounted
## Real-input steering for QA (Phase 4V-III, V3-01).
##
## The shipped game moves the explorer only through the move_* actions (Input.get_vector); RMB locks a target and
## never issues a walk order (ClickOrders.place_order has no production caller). Tests that claim to prove walking,
## Dash or traversal must therefore press the same actions. This helper holds WASD toward a goal (or a list of
## waypoints), presses Dash on request, and reports what happened. It never teleports and never edits state.
##
## Usage: var r := await RealWalk.walk_to(tree, player, goal, 240, 0.4, 25)

const ACTIONS := ["move_left", "move_right", "move_up", "move_down", "dash"]


static func release_all() -> void:
	for a in ACTIONS:
		Input.action_release(a)


## Hold the WASD keys that point at `goal` (axis dead zone 0.25 m so it does not jitter), one physics frame at a
## time, until within `tol` metres (xz) or `frames` run out. Dash is pressed for one frame at `dash_at`.
static func walk_to(tree: SceneTree, player: Node3D, goal: Vector3, frames: int, tol := 0.4, dash_at := -1, on_frame := Callable()) -> Dictionary:
	var start := player.global_position
	var min_y := start.y
	var max_y := start.y
	var max_step := 0.0
	var last := start
	var reached := false
	var path: Array = []
	for t in frames:
		if on_frame.is_valid():
			on_frame.call()
		var p := player.global_position
		var dx := goal.x - p.x
		var dz := goal.z - p.z
		if Vector2(dx, dz).length() < tol:
			reached = true
			break
		_hold("move_right", dx > 0.25)
		_hold("move_left", dx < -0.25)
		_hold("move_down", dz > 0.25)
		_hold("move_up", dz < -0.25)
		if t == dash_at:
			Input.action_press("dash")
		await tree.physics_frame
		await tree.process_frame
		if t == dash_at:
			Input.action_release("dash")
		p = player.global_position
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
		max_step = maxf(max_step, Vector2(p.x - last.x, p.z - last.z).length())
		last = p
		path.append(p)
	release_all()
	for _i in 3:
		await tree.physics_frame
		await tree.process_frame
	var e := player.global_position
	return {"start": start, "end": e, "min_y": min_y, "max_y": max_y, "max_step": max_step, "reached": reached or Vector2(goal.x - e.x, goal.z - e.z).length() < tol, "path": path}


## Walk a list of waypoints in order (how a person goes through a narrow gap). Stops at the first one not reached.
static func walk_route(tree: SceneTree, player: Node3D, points: Array, frames_each: int, tol := 0.4, on_frame := Callable()) -> Dictionary:
	var min_y := player.global_position.y
	var last := {}
	for i in points.size():
		last = await walk_to(tree, player, points[i], frames_each, tol, -1, on_frame)
		min_y = minf(min_y, float(last.min_y))
		if not bool(last.reached):
			return {"reached": false, "failed_at": i, "end": last.end, "min_y": min_y}
	return {"reached": true, "failed_at": -1, "end": player.global_position, "min_y": min_y}


static func _hold(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


## A route a person would pick by looking at the map: A* over a grid whose solid cells come from physics queries on the world
## layer (a 0.45 m sphere at 1 m), plus an optional `avoid(Vector3) -> bool` for hazards that are not colliders (thorns). Returns waypoints (world points, y = 0) to feed walk_route(); the walking itself is still
## WASD. Empty array = no way found inside `region`. Water is not solid here (the player swims through it with the same keys).
static func plan(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, margin := 8.0, step := 0.5, radius := 0.55, avoid := Callable()) -> Array:
	var lo := Vector2(minf(from.x, to.x) - margin, minf(from.z, to.z) - margin)
	var hi := Vector2(maxf(from.x, to.x) + margin, maxf(from.z, to.z) + margin)
	var cols := int(ceil((hi.x - lo.x) / step)) + 1
	var rows := int(ceil((hi.y - lo.y) / step)) + 1
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, cols, rows)
	grid.cell_size = Vector2(step, step)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var sh := SphereShape3D.new()
	sh.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1
	for cx in cols:
		for cz in rows:
			q.transform = Transform3D(Basis(), Vector3(lo.x + cx * step, 1.0, lo.y + cz * step))
			if not space.intersect_shape(q, 1).is_empty() or (avoid.is_valid() and bool(avoid.call(Vector3(lo.x + cx * step, 0.0, lo.y + cz * step)))):
				grid.set_point_solid(Vector2i(cx, cz), true)
	var a := Vector2i(int(round((from.x - lo.x) / step)), int(round((from.z - lo.y) / step)))
	var b := Vector2i(int(round((to.x - lo.x) / step)), int(round((to.z - lo.y) / step)))
	grid.set_point_solid(a, false)
	grid.set_point_solid(b, false)
	var ids := grid.get_id_path(a, b)
	var pts: Array = []
	for i in ids.size():
		if i == ids.size() - 1 or i % 2 == 0:
			pts.append(Vector3(lo.x + ids[i].x * step, 0.0, lo.y + ids[i].y * step))
	return pts
