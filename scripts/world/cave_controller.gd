class_name CaveController
extends Node3D
## Playable STARLiT Underground Layer — Luminous Cavern.
## Owns:
##   1. Surface Cave Mouth landmark at (46.0, 0.0, -0.5) inside Frontier (0,0) (seed 40291)
##   2. Vertically separated Underground Cavern chamber at y = -40.0
##   3. Underground fauna (Lantern Stalkers + Cavern Moth) with observable proximity behavior
##   4. Persistent mineable veins (ore_violet, ore_cyan, ancient_alloy) integrated with Inventory/SaveV3
##   5. Return exit shaft back to exact surface cave mouth with floor pre-loaded.

const CanopyCave := preload("res://scripts/art/canopy_cave.gd")
const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const FrontierPondShader := preload("res://shaders/frontier_pond.gdshader")
const NIGHT_DIR := "res://assets/sprites/starlit_night/"

var host              # ForestLanding
var mouth_root: Node3D
var cavern_root: Node3D
var _tex_cache: Dictionary = {}
var _vein_vis: Dictionary = {}   # vein_id -> {spr, glow, it, light}
var _creatures: Array[Dictionary] = []
var _elapsed := 0.0


func setup(p_host) -> void:
	host = p_host


func _ensure_mouth_built() -> void:
	if mouth_root == null:
		_build_surface_mouth()
		_upgrade_mouth_3d()
		_sync_mouth_hill()


## Sprint 6: the cave mouth as a true 3D landmark (WorldMeshBuilderS5 "cave_mouth": stone jambs and lintel cut into a terraced rock
## hill, a deep recessed dark tunnel, bioluminescent moss and two warm lanterns). The old box arch and flat flanking sprites are hidden;
## the jamb colliders, the dark void, the light, the label and the EnterCave point stay exactly as they were.
func _upgrade_mouth_3d() -> void:
	if mouth_root == null or mouth_root.get_node_or_null("Mouth3D") != null:
		return
	for ch in mouth_root.get_children():
		if ch is Sprite3D:
			(ch as Sprite3D).visible = false
		elif ch is MeshInstance3D and String(ch.name) != "Mouth3D" and (ch as MeshInstance3D).mesh is BoxMesh and (ch as MeshInstance3D).position.y > 2.0:
			(ch as MeshInstance3D).visible = false   # the old box lintel
	var pillars := mouth_root.get_node_or_null("MouthPillars")
	if pillars != null:
		for pb in pillars.get_children():
			pb.add_to_group("climbable")
			for m in pb.get_children():
				if m is MeshInstance3D:
					(m as MeshInstance3D).visible = false
	var mi := MeshInstance3D.new()
	mi.name = "Mouth3D"
	mi.mesh = WorldMeshBuilderS5.mesh("cave_mouth")
	mouth_root.add_child(mi)
	for sx in [-2.35, 2.35]:
		var lamp := OmniLight3D.new()
		lamp.name = "MouthLantern"
		lamp.position = Vector3(float(sx), 1.15, 0.6)
		lamp.light_color = Color(1.0, 0.7, 0.34)
		lamp.omni_range = 3.2
		lamp.light_energy = 0.9
		mouth_root.add_child(lamp)


## Collision for the rock hill around the 3D mouth (climbable). A box is left out when a Frontier node, prop, wildlife anchor or 4T
## feature of this world seed stands in it, so nothing reachable is ever walled in.
const MOUTH_HILL_BOXES := [[Vector3(0.0, 1.5, -3.9), Vector3(4.4, 3.0, 2.0)], [Vector3(-2.05, 1.5, -1.9), Vector3(1.9, 3.0, 2.0)],
	[Vector3(2.05, 1.5, -1.9), Vector3(1.9, 3.0, 2.0)]]


func _sync_mouth_hill() -> void:
	if mouth_root == null or host == null or host.state == null:
		return
	var old := mouth_root.get_node_or_null("MouthHill")
	if old != null:
		mouth_root.remove_child(old)
		old.queue_free()
	var blockers: Array[Vector2] = []
	var feature_rects: Array[Rect2] = []
	for c in [Vector2i(0, 0), Vector2i(0, -1)]:
		var spec: Dictionary = host.state.frontier.generate_chunk_spec(c.x, c.y)
		for group in ["nodes", "harvest_nodes", "props"]:
			for n in spec.get(group, []):
				var np: Vector3 = n.position
				blockers.append(Vector2(np.x, np.z))
		for w in spec.get("wildlife", []):
			for fld in ["home", "anchor"]:
				var wp: Variant = (w as Dictionary).get(fld)
				if wp is Vector3:
					blockers.append(Vector2((wp as Vector3).x, (wp as Vector3).z))
		if host.state.exp4t != null:
			var f: Dictionary = host.state.exp4t.feature_at(c.x, c.y)
			if not f.is_empty():
				feature_rects.append((f.rect as Rect2).grow(0.6))
	var body := StaticBody3D.new()
	body.name = "MouthHill"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group("world")
	body.add_to_group("climbable")
	var base := mouth_root.global_position if mouth_root.is_inside_tree() else mouth_root.position
	var n_shapes := 0
	for b in MOUTH_HILL_BOXES:
		var center: Vector3 = b[0]
		var size: Vector3 = b[1]
		var rect := Rect2(Vector2(base.x + center.x - size.x * 0.5, base.z + center.z - size.z * 0.5), Vector2(size.x, size.z)).grow(0.9)
		var clear := true
		for bp in blockers:
			if rect.has_point(bp):
				clear = false
				break
		for fr in feature_rects:
			if fr.intersects(rect):
				clear = false
		if not clear:
			continue
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = size
		cs.shape = bx
		cs.position = center
		body.add_child(cs)
		n_shapes += 1
	if n_shapes == 0:
		body.free()
		return
	mouth_root.add_child(body)


func _ensure_cavern_built() -> void:
	if cavern_root == null:
		_build_underground_cavern()


func _tex(fname: String) -> Texture2D:
	if not _tex_cache.has(fname):
		var art := SpriteManifest.study_texture("wild_" + fname.get_basename().trim_suffix("_glow"))
		if art:
			_tex_cache[fname] = null if fname.ends_with("_glow.png") else art
			return _tex_cache[fname]
		var p := NIGHT_DIR + fname
		_tex_cache[fname] = load(p) if ResourceLoader.exists(p) else null
	return _tex_cache[fname]


func on_home() -> bool:
	return host != null and host.state.planet_id == Phase2BState.HOME


func in_cave() -> bool:
	return on_home() and (host.state.cave.in_cave or host.state.ug.is_underground())


func in_l1() -> bool:
	return on_home() and (host.state.ug.current_layer == "underground_l1" or (host.state.cave.in_cave and host.state.ug.current_layer == "surface"))


func _build_surface_mouth() -> void:
	mouth_root = Node3D.new()
	mouth_root.name = "CaveMouthSurface"
	mouth_root.position = CaveState.SURFACE_ENTRANCE
	add_child(mouth_root)

	# Dark basalt rock arch framing the cavern entrance
	var arch_mat := StandardMaterial3D.new()
	arch_mat.albedo_color = Color(0.11, 0.12, 0.19)
	arch_mat.roughness = 0.92
	var mouth_pillars := Node3D.new()
	mouth_pillars.name = "MouthPillars"
	mouth_root.add_child(mouth_pillars)
	for side in [-1.55, 1.55]:
		var pbody := StaticBody3D.new()
		pbody.name = "PillarSolid_%s" % ("W" if side < 0.0 else "E")
		pbody.collision_layer = 1
		pbody.collision_mask = 0
		pbody.position = Vector3(side, 1.15, -0.35)
		pbody.add_to_group("world")
		var pcs := CollisionShape3D.new()
		var pbx := BoxShape3D.new()
		pbx.size = Vector3(1.1, 2.3, 1.3)
		pcs.shape = pbx
		pbody.add_child(pcs)
		var pillar := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(1.1, 2.3, 1.3)
		pillar.mesh = pm
		pillar.material_override = arch_mat
		pbody.add_child(pillar)
		mouth_pillars.add_child(pbody)
	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(4.2, 0.9, 1.45)
	lintel.mesh = lm
	lintel.position = Vector3(0.0, 2.45, -0.35)
	lintel.material_override = arch_mat
	mouth_root.add_child(lintel)

	# Recessed dark cave opening + bioluminescent violet-cyan threshold glow
	var void_mesh := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(2.1, 2.0, 0.6)
	void_mesh.mesh = vm
	void_mesh.position = Vector3(0.0, 1.0, -0.55)
	var vmat := StandardMaterial3D.new()
	vmat.albedo_color = Color(0.02, 0.015, 0.05)
	vmat.emission_enabled = true
	vmat.emission = Color(0.28, 0.18, 0.56)
	vmat.emission_energy_multiplier = 0.45
	void_mesh.material_override = vmat
	mouth_root.add_child(void_mesh)

	# Semi-Pixel HD-2D flanking rocks, crystal spire, vines & warm amber entrance lamp
	_add_sprite(mouth_root, "rock_basalt_tall.png", "", Vector3(-1.95, 0.95, 0.25), 0.019)
	_add_sprite(mouth_root, "rock_basalt_tall.png", "", Vector3(1.95, 0.95, 0.25), 0.019)
	_add_sprite(mouth_root, "crystal_spire_giant.png", "crystal_spire_giant_glow.png", Vector3(-1.45, 1.05, 0.65), 0.016)
	_add_sprite(mouth_root, "marker_lamp.png", "marker_lamp_glow.png", Vector3(1.55, 0.78, 0.72), 0.016)
	_add_sprite(mouth_root, "nest_vines.png", "nest_vines_glow.png", Vector3(0.0, 2.15, 0.42), 0.014)

	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, 1.35, 0.75)
	glow.light_color = Color(0.66, 0.48, 1.0)
	glow.omni_range = 6.5
	glow.light_energy = 1.45
	mouth_root.add_child(glow)

	var lbl := Label3D.new()
	lbl.text = "LUMINOUS CAVERN\n[E] ENTER CAVE"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.010
	lbl.font_size = 24
	lbl.outline_size = 8
	lbl.modulate = Color(0.84, 0.72, 1.0)
	lbl.position = Vector3(0.0, 3.15, 0.2)
	lbl.no_depth_test = true
	mouth_root.add_child(lbl)

	var it := Interactable.new()
	it.name = "EnterCave"
	it.kind = "cave_enter"
	it.target_id = CaveState.CAVE_ID
	it.range_m = 2.8
	it.needs_facing = false
	it.prompt = "[E] Enter Luminous Cavern"
	it.position = Vector3(0.0, 0.0, 0.65)
	mouth_root.add_child(it)


func _build_underground_cavern() -> void:
	cavern_root = Node3D.new()
	cavern_root.name = "LuminousCavernLayer"
	add_child(cavern_root)

	var r := CaveState.CHAMBER_RECT
	var center := r.get_center()
	var y := CaveState.LAYER_Y

	# 1. Solid cavern floor collider + textured night stone mesh (group "cave_floor")
	var floor_body := StaticBody3D.new()
	floor_body.name = "CaveFloor"
	floor_body.collision_layer = 1
	floor_body.add_to_group("cave_floor")
	floor_body.add_to_group("world")
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(r.size.x + 2.0, 0.8, r.size.y + 2.0)
	cs.shape = bx
	cs.position = Vector3(center.x, y - 0.4, center.y)
	floor_body.add_child(cs)

	var fm := MeshInstance3D.new()
	var qm := BoxMesh.new()
	qm.size = Vector3(r.size.x + 1.0, 0.08, r.size.y + 1.0)
	fm.mesh = qm
	fm.position = Vector3(center.x, y - 0.04, center.y)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.075, 0.065, 0.135)
	fmat.roughness = 0.93
	fm.material_override = CanopyCave.rock(fmat,1,false)
	floor_body.add_child(fm)
	cavern_root.add_child(floor_body)

	# 2. Enclosed cavern basalt walls (N, S, W, E) with 3 Phase 4K corridor doorways
	# (N: x in [-2..4] -> Descent Hall; E: z in [-6..-2] -> East Alcove; W: z in [-8..-4] -> West Secret)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.09, 0.085, 0.16)
	wall_mat.roughness = 0.94
	var rock := CanopyCave.rock(wall_mat,1,true)
	_add_cave_wall(cavern_root, "WallNorthLeft", Vector3(-6.5, y + 1.6, r.position.y - 0.5), Vector3(9.0, 3.2, 1.2), rock)
	_add_cave_wall(cavern_root, "WallNorthRight", Vector3(9.5, y + 1.6, r.position.y - 0.5), Vector3(11.0, 3.2, 1.2), rock)
	_add_cave_wall(cavern_root, "WallSouth", Vector3(center.x, y + 1.6, r.end.y + 0.5), Vector3(r.size.x + 2.0, 3.2, 1.2), rock)
	_add_cave_wall(cavern_root, "WallWestNorth", Vector3(r.position.x - 0.5, y + 1.6, -11.5), Vector3(1.2, 3.2, 7.0), rock)
	_add_cave_wall(cavern_root, "WallWestSouth", Vector3(r.position.x - 0.5, y + 1.6, 1.5), Vector3(1.2, 3.2, 11.0), rock)
	_add_cave_wall(cavern_root, "WallEastNorth", Vector3(r.end.x + 0.5, y + 1.6, -10.5), Vector3(1.2, 3.2, 9.0), rock)
	_add_cave_wall(cavern_root, "WallEastSouth", Vector3(r.end.x + 0.5, y + 1.6, 2.5), Vector3(1.2, 3.2, 9.0), rock)
	_add_cave_wall(cavern_root, "CavernPillar", Vector3(0.8, y + 1.3, -5.0), Vector3(2.2, 2.6, 1.8), rock)

	# 3. Underground glowing curved mineral pool (matches CaveState.water_at!)
	var pr := CaveState.CAVE_POOL_RECT
	var pool := MeshInstance3D.new()
	pool.name = "CaveMineralPool"
	var pm := PlaneMesh.new()
	pm.size = Vector2(pr.size.x, pr.size.y)
	pool.mesh = pm
	pool.position = Vector3(pr.get_center().x, y + 0.025, pr.get_center().y)
	var pmat := ShaderMaterial.new()
	pmat.shader = FrontierPondShader
	pmat.set_shader_parameter("deep_color", Color(0.08, 0.14, 0.34, 0.96))
	pmat.set_shader_parameter("shallow_color", Color(0.18, 0.42, 0.64, 0.92))
	pmat.set_shader_parameter("glow_rim_color", Color(0.45, 0.88, 1.0, 1.0))
	pool.material_override = pmat
	cavern_root.add_child(pool)

	# 4. Underground crystal spires, spore vents, vines, rocks & atmospheric cave lighting
	var decor := [
		["crystal_spire_giant.png", "crystal_spire_giant_glow.png", Vector3(-7.8, y + 1.25, 1.5), 0.020],
		["crystal_spire_giant.png", "crystal_spire_giant_glow.png", Vector3(10.8, y + 1.30, -8.5), 0.022],
		["crystal_spire_giant.png", "crystal_spire_giant_glow.png", Vector3(-1.5, y + 1.15, -11.8), 0.019],
		["spore_vent.png", "spore_vent_glow.png", Vector3(-2.5, y + 0.72, -8.8), 0.016],
		["spore_vent.png", "spore_vent_glow.png", Vector3(8.5, y + 0.72, -10.4), 0.016],
		["rock_basalt_tall.png", "", Vector3(11.6, y + 0.95, 2.2), 0.020],
		["rock_basalt_low.png", "", Vector3(-5.2, y + 0.40, -7.2), 0.015],
		["rock_basalt_low.png", "", Vector3(4.5, y + 0.40, 0.6), 0.014],
		["nest_vines.png", "nest_vines_glow.png", Vector3(0.8, y + 1.85, -4.0), 0.016],
		["marker_lamp.png", "marker_lamp_glow.png", Vector3(-1.4, y + 0.78, 3.8), 0.016],
		["marker_lamp.png", "marker_lamp_glow.png", Vector3(1.4, y + 0.78, 3.8), 0.016],
	]
	for d in decor:
		var dfname := String(d[0])
		var dpos := d[2] as Vector3
		_add_sprite(cavern_root, dfname, String(d[1]), dpos, float(d[3]))
		if dfname.begins_with("crystal_spire_giant") or dfname.begins_with("rock_basalt_tall"):
			var sb := StaticBody3D.new()
			sb.name = "CavePropSolid"
			sb.collision_layer = 1
			sb.collision_mask = 0
			sb.position = Vector3(dpos.x, y + 0.9, dpos.z)
			var cs2 := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.42
			cyl.height = 1.8
			cs2.shape = cyl
			sb.add_child(cs2)
			cavern_root.add_child(sb)
		elif dfname.begins_with("rock_basalt_low"):
			var sb_low := StaticBody3D.new()
			sb_low.name = "CavePropSolid"
			sb_low.collision_layer = 1
			sb_low.collision_mask = 0
			sb_low.position = Vector3(dpos.x, y + 0.5, dpos.z)
			var cs_low := CollisionShape3D.new()
			var cyl_low := CylinderShape3D.new()
			cyl_low.radius = 0.34
			cyl_low.height = 1.0
			cs_low.shape = cyl_low
			sb_low.add_child(cs_low)
			cavern_root.add_child(sb_low)

	var lights := [
		[Vector3(0.0, y + 2.6, 3.6), Color(0.45, 0.95, 0.85), 9.0, 1.8],
		[Vector3(-4.2, y + 2.2, -3.0), Color(0.70, 0.42, 1.0), 9.5, 1.6],
		[Vector3(6.8, y + 2.2, -3.5), Color(0.32, 0.88, 1.0), 9.5, 1.6],
		[Vector3(2.8, y + 2.5, -9.8), Color(0.95, 0.72, 0.36), 10.0, 1.7],
		[Vector3(-6.0, y + 1.8, -9.6), Color(0.35, 0.78, 1.0), 8.5, 1.3],
	]
	for linfo in lights:
		var lt := OmniLight3D.new()
		lt.position = linfo[0] as Vector3
		lt.light_color = linfo[1] as Color
		lt.omni_range = float(linfo[2])
		lt.light_energy = float(linfo[3])
		cavern_root.add_child(lt)

	# 5. Surface Exit Shaft at (0, -40, 4.2)
	var exit_node := Node3D.new()
	exit_node.name = "CaveExitShaft"
	exit_node.position = CaveState.CAVE_EXIT
	cavern_root.add_child(exit_node)
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.15
	bm.bottom_radius = 1.45
	bm.height = 4.2
	beam.mesh = bm
	beam.position = Vector3(0.0, 2.1, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.35, 0.95, 0.85, 0.24)
	bmat.emission_enabled = true
	bmat.emission = Color(0.45, 0.98, 0.86)
	bmat.emission_energy_multiplier = 1.1
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.material_override = bmat
	exit_node.add_child(beam)

	var ex_lbl := Label3D.new()
	ex_lbl.text = "SURFACE EXIT\n[E] CLIMB OUT"
	ex_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ex_lbl.pixel_size = 0.010
	ex_lbl.font_size = 24
	ex_lbl.outline_size = 8
	ex_lbl.modulate = Color(0.55, 1.0, 0.86)
	ex_lbl.position = Vector3(0.0, 2.65, 0.0)
	ex_lbl.no_depth_test = true
	if SpriteManifest.study_id() == "B":
		ex_lbl.position.y = 3.78
		ex_lbl.text = "SURFACE EXIT"
	exit_node.add_child(ex_lbl)

	var ex_it := Interactable.new()
	ex_it.name = "ExitCave"
	ex_it.kind = "cave_exit"
	ex_it.target_id = CaveState.CAVE_ID
	ex_it.range_m = 2.8
	ex_it.needs_facing = false
	ex_it.prompt = "[E] Climb out to Surface"
	exit_node.add_child(ex_it)

	# 6. Persistent Mineable Underground Veins (ore_violet, ore_cyan, ancient_alloy)
	for vdef: Dictionary in CaveState.VEINS:
		var vid := String(vdef.id)
		var iid := String(vdef.item_id)
		var vpos: Vector3 = vdef.position
		var vroot := Node3D.new()
		vroot.name = vid
		vroot.position = vpos
		cavern_root.add_child(vroot)
		var fname := "ore_cyan_crystal.png"
		var gname := "ore_cyan_crystal_glow.png"
		var lcol := Color(0.32, 0.92, 1.0)
		if iid == "ore_violet":
			fname = "ore_violet_spikes.png"; gname = "ore_violet_spikes_glow.png"; lcol = Color(0.78, 0.45, 1.0)
		elif iid == "ancient_alloy":
			fname = "uw_ancient_alloy.png"; gname = "uw_ancient_alloy_glow.png"; lcol = Color(1.0, 0.80, 0.36)
		var vtex := _tex(fname)
		var vgtex := _tex(gname)
		var voff := Vector2(0.0, float(vtex.get_height()) * 0.46) if vtex != null else Vector2.ZERO
		var spr := Sprite3D.new()
		spr.texture = vtex
		spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.pixel_size = 0.018
		spr.offset = voff
		spr.position = Vector3(0.0, -0.04, 0.0)
		spr.set_meta("ground_y", 0.0)
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		vroot.add_child(spr)
		var gl := Sprite3D.new()
		gl.texture = vgtex
		gl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		gl.pixel_size = 0.018
		gl.offset = voff
		gl.position = Vector3(0.0, -0.04, 0.02)
		gl.set_meta("ground_y", 0.0)
		gl.shaded = false
		vroot.add_child(gl)
		var vbody := StaticBody3D.new()
		vbody.name = "VeinSolid"
		vbody.collision_layer = 1
		vbody.collision_mask = 0
		vbody.add_to_group("world")
		var vcs := CollisionShape3D.new()
		var vcyl := CylinderShape3D.new()
		vcyl.radius = 0.45
		vcyl.height = 1.3
		vcs.shape = vcyl
		vcs.position = Vector3(0.0, 0.65, 0.0)
		vbody.add_child(vcs)
		vroot.add_child(vbody)
		var vl := OmniLight3D.new()
		vl.position = Vector3(0.0, 0.95, 0.0)
		vl.light_color = lcol
		vl.omni_range = 3.8
		vl.light_energy = 1.1
		vroot.add_child(vl)
		var vit := Interactable.new()
		vit.name = "Use"
		vit.kind = "cave_vein"
		vit.target_id = vid
		vit.range_m = 2.2
		vit.prompt = "[E] Mine %s" % String(host._db.item(iid).get("name", iid))
		vroot.add_child(vit)
		_vein_vis[vid] = {"spr": spr, "glow": gl, "it": vit, "light": vl}

	# 7. Underground Cavern Fauna (2 Lantern Stalkers + 1 Bioluminescent Cave Moth)
	_spawn_cave_creature("cave_stalker_a", "lantern_stalker", Vector3(-3.2, y, -6.4), Vector3(1.4, y, -8.4))
	_spawn_cave_creature("cave_stalker_b", "lantern_stalker", Vector3(6.2, y, -7.2), Vector3(3.8, y, -10.8))
	_spawn_cave_creature("cave_moth_a", "cavern_moth", Vector3(-6.0, y + 0.72, -9.6), Vector3(-4.8, y + 0.78, -8.8))


func _spawn_cave_creature(cid: String, species: String, home: Vector3, anchor: Vector3) -> void:
	var n := WildlifeBody.new()
	n.name = cid
	n.stable_loot_id = "loot_cave_" + cid
	n.position = home
	var is_moth := species == "cavern_moth"
	if is_moth:
		n.configure(species, "Cavern Moth", 2, 0.58, 1.05, 0.55, Color(0.84, 0.72, 1.0, 0.92))
	else:
		n.configure("cave_stalker", "Lantern Stalker", 4, 0.82, 1.65, 0.80, Color(1.0, 0.48, 0.58, 0.92))
	cavern_root.add_child(n)
	var calm_tex := _tex("wetland_moth.png" if is_moth else "uw_lantern_stalker_calm.png")
	var calm_glow := _tex("wetland_moth_glow.png" if is_moth else "uw_lantern_stalker_calm_glow.png")
	var alert_tex := _tex("wetland_moth.png" if is_moth else "uw_lantern_stalker_warn.png")
	var alert_glow := _tex("wetland_moth_glow.png" if is_moth else "uw_lantern_stalker_warn_glow.png")
	var px := 0.011 if is_moth else 0.015
	var py := 0.55 if is_moth else 0.68
	var spr := Sprite3D.new()
	spr.texture = calm_tex
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.pixel_size = px
	spr.position = Vector3(0.0, py, 0.0)
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	if is_moth:
		spr.modulate = Color(0.86, 0.74, 1.0)
	n.add_child(spr)
	var gl := Sprite3D.new()
	gl.texture = calm_glow
	gl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	gl.pixel_size = px
	gl.position = Vector3(0.0, py, 0.02)
	gl.shaded = false
	n.add_child(gl)
	_creatures.append({
		"id": cid, "species": species, "node": n, "spr": spr, "glow": gl,
		"calm_tex": calm_tex, "calm_glow": calm_glow, "alert_tex": alert_tex, "alert_glow": alert_glow,
		"home": home, "anchor": anchor, "phase": float(_creatures.size()) * 1.7, "state": "patrolling",
	})


func _add_cave_wall(parent: Node3D, wname: String, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.name = wname
	body.collision_layer = 1
	body.add_to_group("world")
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	cs.position = pos
	body.add_child(cs)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mesh.mesh = bm
	mesh.position = pos
	mesh.material_override = mat
	if wname == "WallSouth":
		CanopyCave.lower_lip(mesh, sz)
	body.add_child(mesh)
	parent.add_child(body)


func _add_sprite(parent: Node3D, fname: String, gname: String, pos: Vector3, psize: float) -> void:
	var spr := Sprite3D.new()
	spr.texture = _tex(fname)
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.pixel_size = psize
	spr.position = pos
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	parent.add_child(spr)
	if gname != "":
		var gl := Sprite3D.new()
		gl.texture = _tex(gname)
		gl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		gl.pixel_size = psize
		gl.position = pos + Vector3(0.0, 0.0, 0.02)
		gl.shaded = false
		parent.add_child(gl)


func apply_world() -> void:
	var home := on_home()
	var underground := in_cave()
	var on_l1 := in_l1()
	if host and host.player:
		host.player.layer_base_y = host.state.ug.layer_y() if underground else (host.state.dungeons.origin(host.state.dungeons.inside).y if host.state.in_dungeon() else 0.0)
	if on_l1:
		_ensure_cavern_built()
	elif home and not underground and host != null and (host.state.frontier.world_seed > 0 or (host.player != null and host.player.global_position.x >= 26.0)):
		_ensure_mouth_built()
	if mouth_root:
		mouth_root.visible = home and not underground
		_sync_mouth_hill()   # Sprint 6: re-checked for the loaded world seed
	if cavern_root:
		cavern_root.visible = on_l1
		cavern_root.process_mode = Node.PROCESS_MODE_INHERIT if on_l1 else Node.PROCESS_MODE_DISABLED
	_sync_veins()
	_sync_minimap_layer()


func _sync_veins() -> void:
	for vid in _vein_vis:
		var v: Dictionary = _vein_vis[vid]
		var left: int = host.state.cave.vein_charges_left(vid)
		(v.spr as Sprite3D).modulate = Color.WHITE if left > 0 else Color(0.32, 0.34, 0.42, 0.50)
		(v.glow as Sprite3D).visible = left > 0
		(v.light as OmniLight3D).light_energy = 1.1 if left > 0 else 0.0


func _sync_minimap_layer() -> void:
	if host == null or host.hud == null or host.hud.minimap == null:
		return
	if in_cave():
		host.hud.minimap.update_layer("Cave L-1", null, Vector2(CaveState.CAVE_EXIT.x, CaveState.CAVE_EXIT.z))
	else:
		host.hud.minimap.update_layer("", Vector2(CaveState.SURFACE_ENTRANCE.x, CaveState.SURFACE_ENTRANCE.z), null)


func tick(delta: float) -> void:
	var frozen := ModalFreeze.frozen_host(host)
	if not frozen:
		_elapsed += delta
	var home := on_home()
	var underground := in_cave()
	var on_l1 := in_l1()
	if on_l1:
		_ensure_cavern_built()
	elif home and not underground and mouth_root == null and (host.state.frontier.world_seed > 0 or host.player.global_position.x >= 26.0):
		_ensure_mouth_built()
	if mouth_root:
		mouth_root.visible = home and not underground
	if cavern_root:
		cavern_root.visible = on_l1
		cavern_root.process_mode = Node.PROCESS_MODE_INHERIT if on_l1 else Node.PROCESS_MODE_DISABLED
	if not on_l1 or frozen:
		return
	var p: Vector3 = host.player.global_position
	var inner := CaveState.CHAMBER_RECT.grow(-1.6)
	for c: Dictionary in _creatures:
		var node: Node3D = c.node
		if not is_instance_valid(node) or not node.visible:
			continue
		var pos := node.position
		var dist := Vector2(pos.x - p.x, pos.z - p.z).length()
		var spr: Sprite3D = c.spr
		var gl: Sprite3D = c.glow
		var is_moth := String(c.species) == "cavern_moth"
		if dist < 3.4:
			c.state = "fleeing" if is_moth else "alert_retreat"
			spr.texture = c.alert_tex
			gl.texture = c.alert_glow
			var away := Vector2(pos.x - p.x, pos.z - p.z)
			if away.length_squared() < 0.01:
				away = Vector2(1.0, 0.0)
			away = away.normalized()
			var spd := 2.9 if is_moth else 2.1
			pos.x = clampf(pos.x + away.x * spd * delta, inner.position.x, inner.end.x)
			pos.z = clampf(pos.z + away.y * spd * delta, inner.position.y, inner.end.y)
			spr.flip_h = away.x < 0.0
			gl.flip_h = spr.flip_h
		else:
			c.state = "flocking" if is_moth else "patrolling"
			spr.texture = c.calm_tex
			gl.texture = c.calm_glow
			var t := 0.5 + 0.5 * sin(_elapsed * (1.2 if is_moth else 0.55) + float(c.phase))
			var target: Vector3 = (c.home as Vector3).lerp(c.anchor as Vector3, t)
			# Phase 4U habitats: Lantern Stalkers back away from a lamp and lurk by their den at night.
			if not is_moth:
				var hb := HabitatRules4U.decide(String(c.species), HabitatRules4U.context(host.state.planet, host.state.flashlight_on, dist))
				if not hb.is_empty():
					c.state = String(hb.state)
					target = HabitatRules4U.goal_point(hb, c.home, c.anchor, Vector3.INF, p, pos, _elapsed, float(c.phase))
					target.x = clampf(target.x, inner.position.x, inner.end.x)
					target.z = clampf(target.z, inner.position.y, inner.end.y)
					target.y = pos.y
					if String(hb.state) == "recoiling_from_light":
						spr.texture = c.alert_tex
						gl.texture = c.alert_glow
			if is_moth:
				target.y = CaveState.LAYER_Y + 0.72 + 0.14 * sin(_elapsed * 3.8)
			var step_v := target - pos
			if step_v.length() > 0.05:
				var mv := step_v.normalized() * minf(step_v.length(), (1.9 if is_moth else 1.2) * delta)
				pos += mv
				spr.flip_h = mv.x < 0.0
				gl.flip_h = spr.flip_h
		if SpriteManifest.study_id() == "B":
			var row := CanopyFacing.heading(spr, pos - node.position)
			var alert: bool = spr.texture == c.alert_tex
			var cell := CanopyFacing.frame("fauna_wetland_moth", int(_elapsed*8)%4, row+8*int(dist<3.4), 4, Vector2i(80,80), 16) if is_moth else CanopyFacing.frame("turn_lantern", int(alert), row, 2, Vector2i(160,136))
			if cell:
				spr.texture = cell
				gl.visible = false
				spr.flip_h = false
		node.position = pos


func enter_cave() -> bool:
	if not on_home():
		return false
	if host.rover_ctl and host.rover_ctl.driving:
		host.hud.show_toast("Exit the Rover before entering the cavern", 2.4)
		return false
	host.state.frontier.ensure_seed()
	host.state.ug.ensure_seed(host.state.frontier.world_seed)
	host.state.cave.enter(CaveState.SURFACE_RETURN)
	host.state.ug.enter_layer("underground_l1")
	host.state.location = "planet"
	host.player.clear_orders()
	apply_world()
	if host.ug_ctl:
		host.ug_ctl.apply_world()
	if host.harvest_ctl:
		host.harvest_ctl.apply_world()
	if host.outpost_ctl:
		host.outpost_ctl.sync_all()
	host.player.teleport_to(CaveState.CAVE_SPAWN)
	host.last_safe_position = CaveState.CAVE_SPAWN
	host.camera_rig.snap_to_target()
	SfxSynthScript.play_tone(self, &"deposit")
	host.hud.show_toast("Entered Luminous Cavern (Underground Layer L-1)", 3.0)
	host._autosave("cave_enter")
	return true


func exit_cave() -> bool:
	if not in_cave():
		return false
	var surface_pos: Vector3 = host.state.cave.exit()
	host.state.ug.exit_to_surface()
	host.state.location = "planet"
	host.player.clear_orders()
	if host.frontier_ctl:
		host.frontier_ctl.ensure_floor_for(surface_pos)
	apply_world()
	if host.ug_ctl:
		host.ug_ctl.apply_world()
	if host.harvest_ctl:
		host.harvest_ctl.apply_world()
	if host.outpost_ctl:
		host.outpost_ctl.sync_all()
	host.player.teleport_to(surface_pos)
	host.last_safe_position = surface_pos
	host.camera_rig.snap_to_target()
	SfxSynthScript.play_tone(self, &"deposit")
	host.hud.show_toast("Returned to Surface at Luminous Cavern Mouth (46, 0)", 2.8)
	host._autosave("cave_exit")
	return true


func prompt_for(it: Interactable) -> String:
	if it.kind == "cave_enter":
		return "[E] Enter Luminous Cavern (Underground Layer)"
	if it.kind == "cave_exit":
		return "[E] Climb Out to Surface"
	if it.kind == "cave_vein":
		var def := CaveState.vein_def(it.target_id)
		var iid := String(def.get("item_id", "ore_cyan"))
		var iname := String(host._db.item(iid).get("name", iid))
		var left: int = host.state.cave.vein_charges_left(it.target_id)
		if left <= 0:
			return "%s Vein (Depleted)" % iname
		return "[E] Mine %s (%d/%d)" % [iname, left, int(def.get("max_charges", 2))]
	return ""


func interact(it: Interactable) -> bool:
	if it.kind == "cave_enter":
		enter_cave()
		return true
	if it.kind == "cave_exit":
		exit_cave()
		return true
	if it.kind == "cave_vein":
		var r: Dictionary = host.state.cave.harvest_vein(it.target_id, host.state.bag)
		if not r.ok:
			host.hud.show_toast(String(r.reason), 2.5)
			return true
		_sync_veins()
		SfxSynthScript.play_tone(self, &"ore_hit")
		ActionJuiceScript.spawn_burst(self, it.global_position + Vector3(0.0, 0.55, 0.0), Color(0.75, 0.52, 1.0, 0.92), 10, 2.2, 0.11, 0.36)
		var iid := String(r.item_id)
		var iname := String(host._db.item(iid).get("name", iid))
		host.hud.show_toast("+1 %s (%d left)" % [iname, int(r.charges_left)], 2.2)
		host._autosave("cave_harvest")
		return true
	return false


func is_supported_floor(collider: Object) -> bool:
	return collider is Node and (collider as Node).is_in_group("cave_floor")


func debug() -> Dictionary:
	var cr_out := []
	for c: Dictionary in _creatures:
		var n: Node3D = c.node
		if is_instance_valid(n):
			cr_out.append({"id": c.id, "species": c.species, "state": c.state})
	return {
		"in_cave": host.state.cave.in_cave,
		"cave_id": host.state.cave.cave_id,
		"discovered": host.state.cave.discovered,
		"vein_deltas": host.state.cave.vein_deltas.duplicate(),
		"creatures": cr_out,
	}
