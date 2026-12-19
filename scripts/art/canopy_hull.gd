extends RefCounted
## Geometry stays under the existing roof/cutaway and rover transform.
## No shapes or physics bodies. Shell and deck trims share materials.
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
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color("d88b79")
	var rim := ShipVisualBuilder.make_glow_material(Color("79f6eb"),0.65)
	# Dark glass gives the two planet lights contrast at the west console.
	var console := world.get_node("Level/Ship/Cockpit/Visual")
	(console.get_node("Screen") as MeshInstance3D).material_override = plum
	var shell_trim := Node3D.new()
	shell_trim.name = "CanopyPlating"
	world.get_node("Level/Ship/Walls").add_child(shell_trim)
	shell_trim.global_transform = shell.global_transform
	var roof_trim := Node3D.new()
	roof_trim.name = "CanopyCrest"
	roof.add_child(roof_trim)
	# Four nested discs and twin sight lines surround the skylight.
	for ring in [[.9,.49,plum],[.82,.54,brass],[.72,.59,plum],[.53,.64,rim]]:
		var bezel := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.radial_segments = 12
		disc.top_radius = ring[0] * .94
		disc.bottom_radius = ring[0]
		disc.height = .09
		bezel.mesh = disc
		bezel.position.y = ring[1]
		bezel.material_override = ring[2]
		bezel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		roof_trim.add_child(bezel)
	for side in [-1,1]:
		for i in 4:
			rib(roof_trim,Vector3(1.72 * side,0.37,-1.2 + i * 0.58),Vector3(1.55,0.10,0.34),plum,side * 0.13)
			rib(roof_trim,Vector3(1.72 * side,0.427,-1.2 + i * 0.58),Vector3(1.28,0.02,0.05),brass,side * 0.13)
			rib(shell_trim,Vector3(3.77 * side,1.49,-1.3 + i * 0.68),Vector3(0.72,0.08,0.14),brass)
		rib(roof_trim,Vector3(.0,.51,side*1.28),Vector3(.08,.04,.73),brass)
		rib(roof_trim,Vector3(side*2.94,.39,0),Vector3(.32,.18,4.27),enamel)
		rib(roof_trim,Vector3(side*2.94,.49,0),Vector3(.09,.03,3.7),rim)
		rib(roof_trim,Vector3(side*1.87,.4,1.49),Vector3(1.9,.08,.38),enamel,side*.22)
		# Pod cowls, fluted exhaust skirts, recessed strip lights and hatch.
		rib(shell_trim,Vector3(side*3.75,1.67,-.22),Vector3(.84,.22,3.35),plum)
		rib(shell_trim,Vector3(side*3.75,1.81,-.18),Vector3(.7,.1,3.1),enamel)
		for n in 5:
			rib(shell_trim,Vector3(side*3.75,1.88,-1.22+n*.49),Vector3(.48,.04,.14),plum,.22*side)
		rib(shell_trim,Vector3(side*3.75,.9,-2.),Vector3(.62,.16,.09),rim)
		rib(shell_trim,Vector3(side*1.28,.87,2.53),Vector3(.12,1.65,.21),plum)
		rib(shell_trim,Vector3(side*1.28,1.34,2.65),Vector3(.075,.54,.08),rim)
		for k in 3:
			rib(shell_trim,Vector3(side*(.51+k*.37),.49,-2.53),Vector3(.29,.29,.19),plum)
			rib(shell_trim,Vector3(side*(.51+k*.37),.49,-2.64),Vector3(.19,.055,.04),brass)
		for z in [-0.85,0.85]:
			rib(buggy,Vector3(0.82 * side,0.8,z),Vector3(0.32,0.13,0.68),brass)
		rib(buggy,Vector3(0.54 * side,1.32,0.35),Vector3(0.13,0.13,1.08),plum)
		rib(buggy,Vector3(0.43 * side,1.32,0.35),Vector3(0.05,0.06,1.0),brass)
		for j in 3:
			rib(buggy,Vector3(0.44 * side,0.96,-1.12+j*0.28),Vector3(0.3,0.12,0.12),brass)
		var vane := rib(shell_trim,Vector3(side*2.24,1.12,-2.65),Vector3(1.04,0.23,0.31),plum)
		vane.rotation.z = side*0.32
		rib(vane,Vector3(0,0.14,0),Vector3(0.83,0.05,0.18),brass)
	rib(buggy,Vector3(0,1.14,0.86),Vector3(1.26,0.16,0.05),ShipVisualBuilder.make_glow_material(Color("83e1ec"),0.65))
	for part in roof_trim.find_children("*","MeshInstance3D",true,false):
		world.interior.fit_livery(part,true)
	for part in shell_trim.find_children("*","MeshInstance3D",true,false):
		world.interior.fit_livery(part,false)
