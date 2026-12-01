extends RefCounted
class_name ShipVisualBuilder

## Builds pure-visual Sci-Fi explorer ship meshes (no colliders)
## using ship_hull.gdshader and ship_ramp.gdshader.


static func make_hull_material(show_stripe: bool = true, tint: Color = Color(0.43, 0.44, 0.49, 1.0)) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ship_hull.gdshader")
	mat.set_shader_parameter("hull_base", tint)
	mat.set_shader_parameter("show_amber_stripe", show_stripe)
	return mat


static func make_ramp_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ship_ramp.gdshader")
	return mat


static func make_deck_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ship_hull.gdshader")
	mat.set_shader_parameter("hull_base", Color(0.24, 0.26, 0.30, 1.0))
	mat.set_shader_parameter("hull_seam", Color(0.13, 0.14, 0.17, 1.0))
	mat.set_shader_parameter("panel_grid", Vector2(6.0, 5.0))
	mat.set_shader_parameter("show_amber_stripe", false)
	mat.set_shader_parameter("metallic_val", 0.22)
	mat.set_shader_parameter("roughness_val", 0.68)
	return mat


static func make_glow_material(col: Color, energy: float = 1.6) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.25
	return mat


static func build_roof_canopy(roof_parent: Node3D, width: float, depth: float, height: float = 0.55) -> void:
	## Populates the cutaway roof node with a sleek sloped Sci-Fi canopy + glowing amber strip.
	var hull_mat := make_hull_material(true, Color(0.46, 0.47, 0.52, 1.0))
	var dark_mat := make_hull_material(false, Color(0.28, 0.31, 0.37, 1.0))
	var amber_mat := make_glow_material(Color(1.0, 0.70, 0.20, 1.0), 1.4)

	# Main upper armored hatch
	var top_mesh := MeshInstance3D.new()
	top_mesh.name = "CanopyTop"
	var top_box := BoxMesh.new()
	top_box.size = Vector3(width * 0.88, height * 0.55, depth * 0.86)
	top_mesh.mesh = top_box
	top_mesh.material_override = hull_mat
	top_mesh.position = Vector3(0.0, height * 0.35, 0.0)
	roof_parent.add_child(top_mesh)

	# Beveled lower rim collar
	var rim_mesh := MeshInstance3D.new()
	rim_mesh.name = "CanopyRim"
	var rim_box := BoxMesh.new()
	rim_box.size = Vector3(width, height * 0.38, depth)
	rim_mesh.mesh = rim_box
	rim_mesh.material_override = dark_mat
	rim_mesh.position = Vector3(0.0, 0.0, 0.0)
	roof_parent.add_child(rim_mesh)

	# Center spine ridge & communication fin
	var spine := MeshInstance3D.new()
	spine.name = "CanopySpine"
	var spine_box := BoxMesh.new()
	spine_box.size = Vector3(width * 0.24, height * 0.42, depth * 0.74)
	spine.mesh = spine_box
	spine.material_override = dark_mat
	spine.position = Vector3(0.0, height * 0.65, -depth * 0.04)
	roof_parent.add_child(spine)

	# Warm amber front cockpit light strip
	var strip := MeshInstance3D.new()
	strip.name = "AmberLightStrip"
	var strip_box := BoxMesh.new()
	strip_box.size = Vector3(width * 0.72, 0.12, 0.14)
	strip.mesh = strip_box
	strip.material_override = amber_mat
	strip.position = Vector3(0.0, 0.08, depth * 0.48)
	roof_parent.add_child(strip)


static func add_exterior_hull_details(ship_root: Node3D, width: float, depth: float, wall_height: float) -> void:
	## Adds purely visual side armor pods, rear thrusters, landing legs, and warm interior lamp.
	var details := Node3D.new()
	details.name = "ShipHullVisualDetails"
	ship_root.add_child(details)

	var hull_mat := make_hull_material(true, Color(0.41, 0.42, 0.47, 1.0))
	var dark_mat := make_hull_material(false, Color(0.22, 0.25, 0.30, 1.0))
	var thruster_glow := make_glow_material(Color(0.28, 0.88, 1.0, 1.0), 1.8)
	var amber_glow := make_glow_material(Color(1.0, 0.66, 0.18, 1.0), 1.5)

	# Side armored engine nacelles (left & right)
	for side in [-1.0, 1.0]:
		var pod := MeshInstance3D.new()
		pod.name = "SideArmorPod_%s" % ("L" if side < 0.0 else "R")
		var pod_box := BoxMesh.new()
		pod_box.size = Vector3(0.65, wall_height * 0.75, depth * 0.68)
		pod.mesh = pod_box
		pod.material_override = hull_mat
		pod.position = Vector3(side * (width * 0.5 + 0.25), wall_height * 0.42, -depth * 0.05)
		details.add_child(pod)

		# Side amber vent grill
		var vent := MeshInstance3D.new()
		vent.name = "SideVent_%s" % ("L" if side < 0.0 else "R")
		var vent_box := BoxMesh.new()
		vent_box.size = Vector3(0.08, 0.32, 0.75)
		vent.mesh = vent_box
		vent.material_override = amber_glow
		vent.position = Vector3(side * (width * 0.5 + 0.58), wall_height * 0.42, depth * 0.05)
		details.add_child(vent)

		# Rear thruster nozzle
		var nozzle := MeshInstance3D.new()
		nozzle.name = "Thruster_%s" % ("L" if side < 0.0 else "R")
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.28
		cyl.bottom_radius = 0.36
		cyl.height = 0.55
		nozzle.mesh = cyl
		nozzle.material_override = dark_mat
		nozzle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		nozzle.position = Vector3(side * (width * 0.32), wall_height * 0.48, -depth * 0.5 - 0.22)
		details.add_child(nozzle)

		# Glowing cyan thruster core
		var core := MeshInstance3D.new()
		core.name = "ThrusterGlow_%s" % ("L" if side < 0.0 else "R")
		var core_cyl := CylinderMesh.new()
		core_cyl.top_radius = 0.20
		core_cyl.bottom_radius = 0.20
		core_cyl.height = 0.08
		core.mesh = core_cyl
		core.material_override = thruster_glow
		core.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		core.position = Vector3(side * (width * 0.32), wall_height * 0.48, -depth * 0.5 - 0.49)
		details.add_child(core)

	# Warm interior overhead light (illuminates stations & floor when cutaway opens)
	var warm_light := OmniLight3D.new()
	warm_light.name = "ShipWarmInteriorLight"
	warm_light.light_color = Color(1.0, 0.74, 0.38, 1.0)
	warm_light.light_energy = 1.65
	warm_light.omni_range = maxf(width, depth) * 1.15
	warm_light.shadow_enabled = false
	warm_light.position = Vector3(0.0, wall_height * 0.85, 0.0)
	details.add_child(warm_light)
