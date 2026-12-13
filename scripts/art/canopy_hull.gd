extends RefCounted
## Geometry stays under the existing roof/cutaway and rover transform.
## No shapes or physics bodies. All instances share two small materials.
const TRIM := Color("eead74")
const INSET := Color("432a4d")

static func rib(parent: Node3D, at: Vector3, size: Vector3, mat: Material, yaw := 0.0) -> MeshInstance3D:
	var panel := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	panel.mesh = shape
	panel.material_override = mat
	panel.position = at
	panel.rotation.y = yaw
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(panel)
	return panel


static func fit(world: ForestLanding) -> void:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = TRIM
	var plum := StandardMaterial3D.new()
	plum.albedo_color = INSET
	var roof := world.get_node("Level/Ship/Roof") as Node3D
	var shell := world.get_node("Level/Ship/ExteriorVisualRoot/ShipHullVisualDetails") as Node3D
	var buggy := world.rover_ctl.body.get_node("Visual") as Node3D
	for side in [-1,1]:
		for i in 4:
			rib(roof,Vector3(1.72 * side,0.37,-1.2 + i * 0.58),Vector3(1.55,0.10,0.34),plum,side * 0.13)
			rib(roof,Vector3(1.72 * side,0.427,-1.2 + i * 0.58),Vector3(1.28,0.02,0.05),brass,side * 0.13)
			rib(shell,Vector3(3.77 * side,1.49,-1.3 + i * 0.68),Vector3(0.72,0.08,0.14),brass)
		for z in [-0.85,0.85]:
			rib(buggy,Vector3(0.82 * side,0.8,z),Vector3(0.32,0.13,0.68),brass)
		rib(buggy,Vector3(0.54 * side,1.32,0.35),Vector3(0.13,0.13,1.08),plum)
		rib(buggy,Vector3(0.43 * side,1.32,0.35),Vector3(0.05,0.06,1.0),brass)
		for j in 3:
			rib(buggy,Vector3(0.44 * side,0.96,-1.12+j*0.28),Vector3(0.3,0.12,0.12),brass)
		var vane := rib(shell,Vector3(side*2.24,1.12,-2.65),Vector3(1.04,0.23,0.31),plum)
		vane.rotation.z = side*0.32
		rib(vane,Vector3(0,0.14,0),Vector3(0.83,0.05,0.18),brass)
	rib(buggy,Vector3(0,1.14,0.86),Vector3(1.26,0.16,0.05),ShipVisualBuilder.make_glow_material(Color("83e1ec"),0.65))
