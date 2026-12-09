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
static func walk_to(tree: SceneTree, player: Node3D, goal: Vector3, frames: int, tol := 0.4, dash_at := -1) -> Dictionary:
	var start := player.global_position
	var min_y := start.y
	var max_y := start.y
	var max_step := 0.0
	var last := start
	var reached := false
	var path: Array = []
	for t in frames:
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
static func walk_route(tree: SceneTree, player: Node3D, points: Array, frames_each: int, tol := 0.4) -> Dictionary:
	var min_y := player.global_position.y
	var last := {}
	for i in points.size():
		last = await walk_to(tree, player, points[i], frames_each, tol)
		min_y = minf(min_y, float(last.min_y))
		if not bool(last.reached):
			return {"reached": false, "failed_at": i, "end": last.end, "min_y": min_y}
	return {"reached": true, "failed_at": -1, "end": player.global_position, "min_y": min_y}


static func _hold(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)
