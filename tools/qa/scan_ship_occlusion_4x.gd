extends SceneTree
## 4X-fix P1-B · how often does the landed ship hide the explorer from the shipped camera? Works on the pre-fix candidate and on the fix.
## For every ground cell around the ship the game's own roof/wall logic is applied (update_roof, snapped), then rays along the camera's
## forward vector are tested against the TRIANGLES of every visible ship mesh that is still opaque (alpha >= 0.5): feet / middle / head
## of the explorer (0.15 / 0.8 / 1.5 m). A cell is FULLY hidden when all three are behind ship geometry.
##   godot --headless --path . --fixed-fps 60 --script res://tools/qa/scan_ship_occlusion_4x.gd
const HEIGHTS := [0.15, 0.8, 1.5]


func _initialize() -> void:
	call_deferred("_run")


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


func _run() -> void:
	InputSetup.ensure_actions()
	var scene: ForestLanding = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	for i in 15:
		await physics_frame
	scene.camera_rig.snap_to_target()
	var r := scan(scene)
	print("SCAN cells=%d fully_hidden=%d two_of_three=%d" % [r.cells, r.full.size(), r.two.size()])
	var xs := {}
	for p in r.full:
		print("  FULL (%.1f, %.1f)" % [p.x, p.z])
	for p in r.two:
		print("  TWO  (%.1f, %.1f)" % [p.x, p.z])
	quit(0)
