class_name OcclusionFadeController
extends Node
## Universal Camera-to-Player Occlusion Fade Controller.
## Casts multi-point checks from the active Camera3D to 3 heights on the Explorer
## (feet, torso, head) and smoothly fades ANY tall ForestProp, Sprite3D, or MeshInstance3D (Sprint 5: the 3D tree
## trunks / canopies, rocks, hills and arches of WorldMeshBuilderS5 too; their fade material is made on the first fade)
## between the camera and the Explorer to ~0.28 alpha (~0.12s lerp with hysteresis).
## Visual-only: never modifies Layer-1/2/3 colliders or ShipInterior P1-B hull fade.

const TARGET_ALPHA := 0.28
const FADE_SPEED := 22.0
const HYSTERESIS_HOLD_S := 0.09
const PAD_ENTER := 0.14
const PAD_EXIT := 0.30
const PLAYER_HEIGHTS := [0.18, 0.85, 1.50]
const MIN_OCCLUDER_HEIGHT := 1.05
const MAX_QUERY_RADIUS := 18.0
const ORTHO_RAY_LEN := 45.0

const SKIP_OWNER_NAMES := [
	"Player", "Pet", "Enemy", "Rover", "Drone",
]
const SKIP_SHIP_PREFIXES := [
	"Walls", "Roof", "ExteriorVisualRoot", "Deck", "Ramp", "Interior",
]
const SKIP_MESH_PREFIXES := [
	"Ground", "Floor", "OuterSkirt", "Tile_", "Paths", "Water", "RiverBed",
	"ContactShadow", "Mist", "CanopyRay", "StepStone", "RoadTop", "PitTop",
	"HollowTop", "CurvedPond", "WetlandWater", "CaveFloor", "UGFloor", "Stream",
	"FallPool", "Caustics", "Plaza", "Pad", "Beam", "NestFloor", "DeckTop",
	"Ghost", "Skirt", "Trail", "Top", "Ramp", "Roof", "Edge",
]

var host
var _fp_list: Array = []
var _spr_list: Array[Dictionary] = []
var _mesh_list: Array[Dictionary] = []
var _dirty := true
var _scan_cooldown := 0.0
var _active_faded: Dictionary = {}   # instance_id -> true


func setup(p_host) -> void:
	host = p_host
	refresh_candidates()
	if is_inside_tree() and get_tree() != null:
		if not get_tree().node_added.is_connected(_on_node_added):
			get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	if is_inside_tree() and get_tree() != null and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	_restore_all()


func _on_node_added(n: Node) -> void:
	# Only the node types _collect_recursive can register mark the list dirty: hit bursts, particles, popups and timers
	# (added on every shot / swing) used to schedule a full scene rescan each time.
	if not (n is ForestProp or n is Sprite3D or n is MeshInstance3D) or host == null or not host.is_ancestor_of(n):
		return
	# A mesh that arrives already built and too small to ever occlude (bait, shards, pickups) cannot change the candidate list.
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and _skip_mesh(n as MeshInstance3D):
		return
	_dirty = true


func refresh_candidates() -> void:
	_dirty = false
	_scan_cooldown = 0.25
	var old_spr := {}
	for rec: Dictionary in _spr_list:
		if is_instance_valid(rec.node):
			old_spr[(rec.node as Node).get_instance_id()] = rec
	var old_mesh := {}
	for rec: Dictionary in _mesh_list:
		if is_instance_valid(rec.node):
			old_mesh[(rec.node as Node).get_instance_id()] = rec

	_fp_list.clear()
	_spr_list.clear()
	_mesh_list.clear()
	if host == null or not is_instance_valid(host):
		return

	var seen_spr := {}
	_collect_recursive(host, false, old_spr, old_mesh, seen_spr)


func _is_excluded_branch(n: Node) -> bool:
	var nm := String(n.name)
	if nm in SKIP_OWNER_NAMES:
		return true
	if n is WildlifeBody or n is GuardianBoss or n is AethronBoss or n is PlayerController or n is PetController:
		return true
	if n.get_parent() != null and String(n.get_parent().name) == "Ship" and nm in SKIP_SHIP_PREFIXES:
		return true
	return false


func _collect_recursive(n: Node, in_fp: bool, old_spr: Dictionary, old_mesh: Dictionary, seen_spr: Dictionary) -> void:
	if _is_excluded_branch(n):
		return
	if n is ForestProp:
		var fp := n as ForestProp
		_fp_list.append(fp)
		# ForestProp manages its own Sprite + Glow via set_external_occlude; don't double-register its children.
		for ch in fp.get_children():
			if String(ch.name) == "Model3D":
				continue   # Sprint 6: a ForestProp's 3D model follows the prop's own fade (ForestProp._sync_model_alpha)
			_collect_recursive(ch, true, old_spr, old_mesh, seen_spr)
		return
	if not in_fp and n is Sprite3D:
		var spr := n as Sprite3D
		if spr.texture != null and not _skip_sprite(spr):
			var iid := spr.get_instance_id()
			if old_spr.has(iid):
				_spr_list.append(old_spr[iid])
			else:
				var glow := _find_glow_twin(spr)
				_spr_list.append({
					"node": spr,
					"glow": glow,
					"alpha": 1.0,
					"hold": 0.0,
					"occluded": false,
					"orig_mod": spr.modulate,
					"orig_cut": spr.alpha_cut,
					"glow_mod": glow.modulate if glow != null else Color.WHITE,
				})
			seen_spr[iid] = true
	elif n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null and not _skip_mesh(mi):
			var iid_m := mi.get_instance_id()
			if old_mesh.has(iid_m):
				_mesh_list.append(old_mesh[iid_m])
			else:
				_mesh_list.append({
					"node": mi,
					"alpha": 1.0,
					"hold": 0.0,
					"occluded": false,
					"orig_override": mi.material_override,
					"fade_mat": null,   # Sprint 5: built on the first fade (dense 3D chunks register hundreds of meshes)
				})
	for ch in n.get_children():
		_collect_recursive(ch, false, old_spr, old_mesh, seen_spr)


func _skip_sprite(spr: Sprite3D) -> bool:
	var nm := String(spr.name)
	if nm == "Glow" or nm == "VeinGlint" or nm == "Sprite" and spr.get_parent() is ForestProp:
		return true
	if spr.texture == null:
		return true
	var tex_file := spr.texture.resource_path.get_file().to_lower()
	if tex_file.ends_with("_glow.png") or tex_file.contains("pond_lily") or tex_file.contains("glint"):
		return true
	var fh := float(spr.texture.get_height()) / float(maxi(1, spr.vframes))
	var h := fh * spr.pixel_size * absf(spr.scale.y)
	return h < MIN_OCCLUDER_HEIGHT


func _find_glow_twin(spr: Sprite3D) -> Sprite3D:
	var par := spr.get_parent()
	if par == null:
		return null
	for ch in par.get_children():
		if ch == spr or not (ch is Sprite3D):
			continue
		var g := ch as Sprite3D
		if g.texture != null and (String(g.name) == "Glow" or g.texture.resource_path.get_file().to_lower().ends_with("_glow.png")):
			if Vector2(g.position.x - spr.position.x, g.position.z - spr.position.z).length() < 0.15:
				return g
	return null


func _skip_mesh(mi: MeshInstance3D) -> bool:
	var nm := String(mi.name)
	for pre: String in SKIP_MESH_PREFIXES:
		if nm.begins_with(pre):
			return true
	var aabb := mi.get_aabb()
	if aabb.size.y < MIN_OCCLUDER_HEIGHT:
		return true
	var mat := mi.material_override if mi.material_override != null else (mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() > 0 else null)
	if mat != null and mat.render_priority < 0:
		return true
	return false


func _make_fade_material(mi: MeshInstance3D) -> StandardMaterial3D:
	var src: Material = mi.material_override if mi.material_override != null else (mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() > 0 else null)
	var fm: StandardMaterial3D
	if src is StandardMaterial3D:
		fm = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		fm = StandardMaterial3D.new()
		var col := Color(0.18, 0.22, 0.34, 1.0)
		if src is ShaderMaterial:
			var sm := src as ShaderMaterial
			for pname: String in ["sand", "top_color", "stone", "hull_base", "albedo_color"]:
				var v: Variant = sm.get_shader_parameter(pname)
				if v is Color:
					col = v as Color
					break
		fm.albedo_color = col
		fm.roughness = 0.9
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return fm


func _process(delta: float) -> void:
	if _dirty:
		_scan_cooldown -= delta
		if _scan_cooldown <= 0.0:
			refresh_candidates()
	force_step(delta)


func force_step(delta: float) -> void:
	if host == null or not is_instance_valid(host) or host.player == null or not is_instance_valid(host.player):
		return
	if _dirty:
		refresh_candidates()
	var cam := _active_camera()
	if cam == null or not cam.is_inside_tree():
		return
	var pp: Vector3 = host.player.global_position
	var pts: Array[Vector3] = [
		pp + Vector3(0.0, float(PLAYER_HEIGHTS[0]), 0.0),
		pp + Vector3(0.0, float(PLAYER_HEIGHTS[1]), 0.0),
		pp + Vector3(0.0, float(PLAYER_HEIGHTS[2]), 0.0),
	]
	var cam_fwd := -cam.global_basis.z
	cam_fwd = cam_fwd.normalized() if cam_fwd.length_squared() > 1e-6 else Vector3(0.0, -0.6, -0.8).normalized()
	var cam_right := cam.global_basis.x
	cam_right = cam_right.normalized() if cam_right.length_squared() > 1e-6 else Vector3.RIGHT
	var cam_up := cam.global_basis.y
	cam_up = cam_up.normalized() if cam_up.length_squared() > 1e-6 else Vector3.UP
	var ortho := cam.projection == Camera3D.PROJECTION_ORTHOGONAL
	var segs: Array[Array] = []
	for pt in pts:
		var r_from := (pt - cam_fwd * ORTHO_RAY_LEN) if ortho else cam.global_position
		var r_dir := cam_fwd if ortho else (pt - r_from).normalized()
		var r_to := pt - r_dir * 0.12
		segs.append([r_from, r_to, pt, r_dir])

	_active_faded.clear()

	# 1. ForestProp tall sprites (cooperates via set_external_occlude)
	for fp_v in _fp_list:
		if not is_instance_valid(fp_v):
			continue
		var fp := fp_v as ForestProp
		if fp == null or not fp.is_inside_tree() or not fp.visible or not fp.is_visible_in_tree():
			if fp != null:
				fp.set_external_occlude(false, TARGET_ALPHA)
			continue
		# Sprint 11: a prop shown as a 3D model (S6 Model3D: landing giant trees, basalt rocks) fades when its real model box (canopy
		# included) is between the camera and the explorer, also beyond the painted prop's own short occlude zone.
		if fp.model3d != null and fp.model3d.visible:
			var mhit := false
			if Vector2(fp.global_position.x - pp.x, fp.global_position.z - pp.z).length() <= MAX_QUERY_RADIUS:
				var mbox := model_box(fp)
				if mbox.size.y >= MIN_OCCLUDER_HEIGHT and mbox.end.y >= pp.y + 0.55:
					var mpad := PAD_EXIT if fp._external_occluded else PAD_ENTER
					var gbox := mbox.grow(mpad)
					for seg in segs:
						if gbox.intersects_segment(seg[0], seg[1]) != null:
							mhit = true
							break
			if mhit or fp._external_occluded:
				fp.set_external_occlude(mhit, TARGET_ALPHA)
			if fp.current_occlude_alpha() < 0.98:
				_active_faded[fp.get_instance_id()] = true
			continue
		if fp.occlude_fade:
			fp.set_external_occlude(false, TARGET_ALPHA)
			continue
		if fp.sprite == null:
			continue
		var tex: Texture2D = fp.sprite.texture
		if tex == null:
			continue
		var fw := float(tex.get_width()) / float(maxi(1, fp.sprite.hframes))
		var fh := float(tex.get_height()) / float(maxi(1, fp.sprite.vframes))
		var w := fw * fp.sprite.pixel_size * absf(fp.scale.x) * absf(fp.sprite.scale.x)
		var h := fh * fp.sprite.pixel_size * absf(fp.scale.y) * absf(fp.sprite.scale.y)
		if h < MIN_OCCLUDER_HEIGHT:
			fp.set_external_occlude(false, TARGET_ALPHA)
			continue
		if Vector2(fp.global_position.x - pp.x, fp.global_position.z - pp.z).length() > MAX_QUERY_RADIUS:
			fp.set_external_occlude(false, TARGET_ALPHA)
			continue
		var vis_center := _sprite_world_center(fp.sprite, cam_right, cam_up)
		var screen_h := h * (absf(cam_up.dot(Vector3.UP)) if fp.sprite.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y else 1.0)
		var pad := PAD_EXIT if fp._external_occluded else PAD_ENTER
		var hit := _ray_hits_sprite_plane(segs, vis_center, w * 0.44 + pad, screen_h * 0.48 + pad, cam_right, cam_up)
		fp.set_external_occlude(hit, TARGET_ALPHA)
		if fp.current_occlude_alpha() < 0.98:
			_active_faded[fp.get_instance_id()] = true

	# 2. Standalone tall Sprite3D props (Frontier, HarvestNode, Cave, Outpost, Industry, 4T)
	var lerp_t := 1.0 - exp(-FADE_SPEED * maxf(0.001, delta))
	for rec: Dictionary in _spr_list:
		if not is_instance_valid(rec.node):
			continue
		var spr := rec.node as Sprite3D
		if spr == null or not spr.is_inside_tree():
			continue
		if not spr.is_visible_in_tree() or spr.texture == null:
			_set_sprite_alpha(rec, 1.0)
			continue
		var hit := false
		if Vector2(spr.global_position.x - pp.x, spr.global_position.z - pp.z).length() <= MAX_QUERY_RADIUS:
			var fw := float(spr.texture.get_width()) / float(maxi(1, spr.hframes))
			var fh := float(spr.texture.get_height()) / float(maxi(1, spr.vframes))
			var sx := absf(spr.global_basis.x.length())
			var sy := absf(spr.global_basis.y.length())
			var w := fw * spr.pixel_size * sx
			var h := fh * spr.pixel_size * sy
			if h >= MIN_OCCLUDER_HEIGHT:
				var vis_center := _sprite_world_center(spr, cam_right, cam_up)
				var screen_h := h * (absf(cam_up.dot(Vector3.UP)) if spr.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y else 1.0)
				var pad := PAD_EXIT if bool(rec.occluded) else PAD_ENTER
				hit = _ray_hits_sprite_plane(segs, vis_center, w * 0.44 + pad, screen_h * 0.48 + pad, cam_right, cam_up)
		if hit:
			rec.occluded = true
			rec.hold = HYSTERESIS_HOLD_S
		elif float(rec.hold) > 0.0:
			rec.hold = maxf(0.0, float(rec.hold) - delta)
		else:
			rec.occluded = false
		var target := TARGET_ALPHA if bool(rec.occluded) else 1.0
		var a := float(rec.alpha)
		if absf(a - target) > 0.005:
			a = lerpf(a, target, lerp_t)
			if absf(a - target) < 0.01:
				a = target
			_set_sprite_alpha(rec, a)
		if a < 0.98:
			_active_faded[spr.get_instance_id()] = true

	# 3. Tall MeshInstance3D structures (cliffs, arches, settlement buildings, cave pillars, 4T rocks/ruins)
	for rec: Dictionary in _mesh_list:
		if not is_instance_valid(rec.node):
			continue
		var mi := rec.node as MeshInstance3D
		if mi == null or not mi.is_inside_tree():
			continue
		if not mi.is_visible_in_tree():
			_set_mesh_alpha(rec, 1.0)
			continue
		var hit := false
		if Vector2(mi.global_position.x - pp.x, mi.global_position.z - pp.z).length() <= MAX_QUERY_RADIUS + 8.0:
			var aabb := mi.global_transform * mi.get_aabb()
			if aabb.size.y >= MIN_OCCLUDER_HEIGHT and aabb.end.y >= pp.y + 0.55:
				var pad := PAD_EXIT if bool(rec.occluded) else PAD_ENTER
				var box := aabb.grow(pad)
				for seg in segs:
					if box.intersects_segment(seg[0], seg[1]) != null:
						hit = true
						break
		if hit:
			rec.occluded = true
			rec.hold = HYSTERESIS_HOLD_S
		elif float(rec.hold) > 0.0:
			rec.hold = maxf(0.0, float(rec.hold) - delta)
		else:
			rec.occluded = false
		var target := TARGET_ALPHA if bool(rec.occluded) else 1.0
		var a := float(rec.alpha)
		if absf(a - target) > 0.005:
			a = lerpf(a, target, lerp_t)
			if absf(a - target) < 0.01:
				a = target
			_set_mesh_alpha(rec, a)
		if a < 0.98:
			_active_faded[mi.get_instance_id()] = true


## Sprint 11: world box of a ForestProp's 3D model (local box cached on the prop: built once from its mesh parts).
static func model_box(fp: ForestProp) -> AABB:
	var lb: Variant = fp.get_meta("s11_model_aabb") if fp.has_meta("s11_model_aabb") else null
	if not (lb is AABB):
		var box := AABB()
		var first := true
		for mi in fp.model3d.get_children():
			if mi is MeshInstance3D and (mi as MeshInstance3D).mesh != null:
				var b: AABB = (mi as MeshInstance3D).transform * (mi as MeshInstance3D).get_aabb()
				box = b if first else box.merge(b)
				first = false
		fp.set_meta("s11_model_aabb", box)
		lb = box
	return fp.model3d.global_transform * (lb as AABB)


func _active_camera() -> Camera3D:
	if host != null and host.camera_rig != null and host.camera_rig.camera != null:
		return host.camera_rig.camera
	return get_viewport().get_camera_3d() if get_viewport() != null else null


func _sprite_world_center(spr: Sprite3D, cam_right: Vector3, cam_up: Vector3) -> Vector3:
	var sx := absf(spr.global_basis.x.length())
	var sy := absf(spr.global_basis.y.length())
	var ox := spr.offset.x * spr.pixel_size * sx
	var oy := spr.offset.y * spr.pixel_size * sy
	if spr.billboard == BaseMaterial3D.BILLBOARD_ENABLED:
		return spr.global_position + cam_right * ox + cam_up * oy
	return spr.global_position + Vector3(0.0, oy, 0.0)


func _ray_hits_sprite_plane(segs: Array[Array], center: Vector3, half_w: float, half_h: float, cam_right: Vector3, cam_up: Vector3) -> bool:
	for seg in segs:
		var pt: Vector3 = seg[2]
		var r_dir: Vector3 = seg[3]
		var rel := pt - center
		var depth := rel.dot(r_dir)
		if depth <= 0.15 or depth > 14.0:
			continue
		if absf(rel.dot(cam_right)) <= half_w and absf(rel.dot(cam_up)) <= half_h:
			return true
	return false


func _set_sprite_alpha(rec: Dictionary, a: float) -> void:
	rec.alpha = a
	if not is_instance_valid(rec.node):
		return
	var spr := rec.node as Sprite3D
	if spr == null:
		return
	var orig_mod: Color = rec.orig_mod
	spr.modulate = Color(orig_mod.r, orig_mod.g, orig_mod.b, orig_mod.a * a)
	var orig_cut: int = int(rec.orig_cut)
	if orig_cut == SpriteBase3D.ALPHA_CUT_DISCARD:
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS if a < 0.995 else SpriteBase3D.ALPHA_CUT_DISCARD
	if is_instance_valid(rec.glow):
		var gl := rec.glow as Sprite3D
		if gl != null:
			var gmod: Color = rec.glow_mod
			gl.modulate = Color(gmod.r, gmod.g, gmod.b, gmod.a * a)


func _set_mesh_alpha(rec: Dictionary, a: float) -> void:
	rec.alpha = a
	if not is_instance_valid(rec.node):
		return
	var mi := rec.node as MeshInstance3D
	if mi == null:
		return
	if a >= 0.995:
		mi.material_override = rec.orig_override
	else:
		if rec.fade_mat == null:
			rec.fade_mat = _make_fade_material(mi)
		var fm := rec.fade_mat as StandardMaterial3D
		fm.albedo_color.a = a
		mi.material_override = fm


func _restore_all() -> void:
	for fp_v in _fp_list:
		if is_instance_valid(fp_v):
			(fp_v as ForestProp).set_external_occlude(false, TARGET_ALPHA)
	for rec: Dictionary in _spr_list:
		_set_sprite_alpha(rec, 1.0)
	for rec: Dictionary in _mesh_list:
		_set_mesh_alpha(rec, 1.0)


func current_alpha_for(node: Node3D) -> float:
	if node is ForestProp:
		return (node as ForestProp).current_occlude_alpha()
	for rec: Dictionary in _spr_list:
		if rec.node == node:
			return float(rec.alpha)
	for rec: Dictionary in _mesh_list:
		if rec.node == node:
			return float(rec.alpha)
	return 1.0


func active_fade_count() -> int:
	return _active_faded.size()
