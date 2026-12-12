extends SceneTree
## STARLiT 4X-fix P1-B · the landed ship must not hide the explorer from the shipped camera (pitch -36, yaw -18, ortho): the hull walls and
## side pods fade with the roof where the hull is between the camera and the explorer. Collision, interaction line of sight and the camera
## stay as they were; where the view is clear nothing fades. Triangle-exact ray tests along the camera's forward vector.
##   godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_ship_occlusion_4x_qa.gd
const MIN_CHECKS := 22
const HEIGHTS := [0.15, 0.8, 1.5]
var passed := 0
var failed := 0
var scene: ForestLanding


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: " + msg)
	else:
		failed += 1
		print("  FAIL: " + msg)


func opaque_meshes(scene: ForestLanding) -> Array:
	var out: Array = []
	var roof := scene.get_node("Level/Ship/Roof")
	var walls := scene.get_node("Level/Ship/Walls")
	var wall_alpha = scene.interior.get("wall_alpha")
	if wall_alpha == null:
		wall_alpha = 1.0
	for n in scene.get_node("Level/Ship").find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		if roof.is_ancestor_of(mi) and scene.interior.roof_alpha < 0.5:
			continue
		if (walls.is_ancestor_of(mi) or mi.name.begins_with("SideArmorPod") or mi.name.begins_with("SideVent")) and wall_alpha < 0.5:
			continue
		var tm := mi.mesh.generate_triangle_mesh()
		if tm != null:
			out.append([mi, tm])
	return out


func hidden_points(meshes: Array, fwd: Vector3, p: Vector3) -> int:
	var n := 0
	for h in HEIGHTS:
		var q: Vector3 = p + Vector3(0, h, 0)
		var o: Vector3 = q - fwd * 80.0
		for e in meshes:
			var mi: MeshInstance3D = e[0]
			var inv := mi.global_transform.affine_inverse()
			var hit: Dictionary = (e[1] as TriangleMesh).intersect_ray(inv * o, (inv.basis * fwd).normalized())
			if not hit.is_empty() and ((mi.global_transform * (hit.position as Vector3)) - o).length() < 79.9:
				n += 1
				break
	return n


func scan(scene: ForestLanding) -> Dictionary:
	var fwd: Vector3 = -scene.camera_rig.camera.global_transform.basis.z
	var full: Array = []
	var most: Array = []
	var cells := 0
	var z := 8.0
	while z <= 19.0:
		var x := -9.0
		while x <= 9.0:
			# walkable ground only: not on the hull footprint (deck / walls)
			var on_hull := absf(x) <= 3.6 and z >= 12.9 and z <= 18.0
			if not on_hull:
				var p := Vector3(x, 0.0, z)
				scene.interior.update_roof(p, true)
				var n := hidden_points(opaque_meshes(scene), fwd, p)
				cells += 1
				if n == 3:
					full.append(p)
				elif n == 2:
					most.append(p)
			x += 0.5
		z += 0.5
	return {"cells": cells, "full": full, "two": most}



func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = "user://test_saves/ship_occlusion_4x.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _frames(20)
	scene.camera_rig.snap_to_target()
	var interior: ShipInterior = scene.interior
	var cam := scene.camera_rig
	check(is_equal_approx(cam.pitch_deg, -36.0) and is_equal_approx(cam.yaw_deg, -18.0) and is_equal_approx(cam.ortho_size, 10.8), "the shipped camera framing is what is tested (pitch -36, yaw -18, ortho 10.8)")
	var fwd: Vector3 = -cam.camera.global_transform.basis.z

	# --- 1. the whole ring around the ship: no cell where the explorer is fully hidden, none where most of them is -----------------
	var r := scan(scene)
	print("  info: scan cells=%d fully_hidden=%d two_of_three=%d" % [r.cells, r.full.size(), r.two.size()])
	check(r.cells > 600, "scanned %d ground cells around the ship (0.5 m grid)" % r.cells)
	check(r.full.size() == 0, "no ground cell leaves the explorer FULLY hidden by the ship (%d)" % r.full.size())
	check(r.two.size() == 0, "no ground cell hides two of three body points (%d)" % r.two.size())

	# --- 2. the two reported-angle stand-ins + the east flank, as the game plays them (walk in, fade runs, then re-check) -----------
	var spots := {"west of the ramp (-2, 12)": Vector3(-2.0, 0.0, 12.0), "east of the ramp (2.5, 12)": Vector3(2.5, 0.0, 12.0), "east flank (4, 15)": Vector3(4.0, 0.0, 15.0)}
	for label in spots:
		var p: Vector3 = spots[label]
		scene.player.reset_to(Vector3(0, 0.05, 7.0))
		await _frames(30)
		scene.player.reset_to(p + Vector3(0, 0.05, 0))   # the game's own physics tick then drives update_roof
		await _frames(40)
		check(interior.roof_alpha < 0.35 and interior.wall_alpha < 0.35, "%s: roof %.2f and walls %.2f are translucent" % [label, interior.roof_alpha, interior.wall_alpha])
		check(hidden_points(opaque_meshes(scene), fwd, p) == 0, "%s: no body point is behind opaque ship geometry" % label)

	# --- 3. clear view: nothing fades, camera untouched -------------------------------------------------------------------------
	var cam_before := cam.camera.global_transform
	for label in ["south of the ship", "far west", "north on the trail", "west of the pods"]:
		var p2: Vector3 = {"south of the ship": Vector3(0, 0, 21.0), "far west": Vector3(-8.0, 0, 15.5), "north on the trail": Vector3(0, 0, 8.0), "west of the pods": Vector3(-5.5, 0, 15.0)}[label]
		interior.update_roof(p2, true)
		check(interior.roof_alpha >= 0.99 and interior.wall_alpha >= 0.99 and hidden_points(opaque_meshes(scene), fwd, p2) == 0, "%s: clear view, roof %.2f walls %.2f stay opaque" % [label, interior.roof_alpha, interior.wall_alpha])
	check(cam.camera.global_transform.is_equal_approx(cam_before) and is_equal_approx(cam.pitch_deg, -36.0), "update_roof never touches the camera")
	# material restore: after leaving the shadow the opaque materials are back on every faded mesh
	interior.update_roof(Vector3(0, 0, 7.0), true)
	var restored := true
	for e in interior._wall_entries:
		if (e.mesh as MeshInstance3D).material_override != e.opaque:
			restored = false
	check(restored and interior._wall_entries.size() >= 6, "walls and pods are back on their opaque materials (%d faded meshes tracked)" % interior._wall_entries.size())

	# --- 4. inside the cabin: roof hidden as before, walls stay solid ------------------------------------------------------------
	interior.update_roof(Vector3(0, 0.45, 15.0), true)
	check(interior.roof_alpha <= 0.01 and interior.wall_alpha >= 0.99, "inside the cabin: roof hidden (%.2f), walls opaque (%.2f)" % [interior.roof_alpha, interior.wall_alpha])

	# --- 5. collision and interaction line of sight are unchanged ------------------------------------------------------------------
	interior.update_roof(Vector3(-2.0, 0.0, 12.0), true)
	var layer_ok := true
	for nm in ["NorthLeft", "NorthRight", "West", "East"]:
		var body := scene.get_node("Level/Ship/Walls/" + nm) as StaticBody3D
		var cs := body.get_node("CollisionShape3D") as CollisionShape3D
		if body.collision_layer != 1 or cs.disabled or cs.shape == null:
			layer_ok = false
	check(layer_ok, "while faded, the four hull walls keep layer-1 colliders (ship collision preserved)")
	var space := scene.get_world_3d().direct_space_state
	var wall_ray := PhysicsRayQueryParameters3D.create(Vector3(-2.0, 0.6, 11.5), Vector3(-2.0, 0.6, 14.5), 1)
	check(not space.intersect_ray(wall_ray).is_empty(), "a ray through the faded north wall is still blocked by its collider")
	var bs := scene.get_node("Level/Ship/BatteryStation/Use") as Interactable
	check(bs != null and not bs.has_line_of_sight_from(Vector3(-2.3, 0.0, 11.4)), "the battery station cannot be used through the faded wall from outside (interaction LOS)")
	check(bs.has_line_of_sight_from(Vector3(-2.3, 0.45, 14.5)), "...but works from inside the cabin")

	# --- 6. the walk from the trail into the shadow and out again fades and restores smoothly ------------------------------------
	scene.player.reset_to(Vector3(-2.0, 0.05, 8.5))
	await _frames(30)
	var went_translucent := false
	for step in 40:
		scene.player.reset_to(Vector3(-2.0, 0.05, 8.5 + step * 0.1))   # 8.5 .. 12.4 along x = -2, one small step per tick
		await physics_frame
		if interior.wall_alpha < 0.6:
			went_translucent = true
	check(went_translucent, "walking in along x = -2 the walls become translucent before the ramp")
	for step in 40:
		scene.player.reset_to(Vector3(-2.0, 0.05, 12.4 - step * 0.1))
		await physics_frame
	await _frames(40)
	check(interior.roof_alpha >= 0.99 and interior.wall_alpha >= 0.99, "walking back out restores an opaque roof (%.2f) and walls (%.2f)" % [interior.roof_alpha, interior.wall_alpha])

	check(passed >= MIN_CHECKS, "all checks ran (%d)" % passed)
	scene.queue_free()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
