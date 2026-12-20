@tool
class_name ForestProp
extends Node3D
## Upright 2.5D prop from the 1B manifest (Y-billboard like the characters).
## Visual only: collision is authored separately as Godot shapes, never derived
## from the PNG size. Runs in the editor so the layout is visible there.

@export var asset_key := "forest/fern":
	set(v):
		asset_key = v
		_rebuild()
@export var pixel_size := 0.01:
	set(v):
		pixel_size = v
		_rebuild()
@export var tint := Color(1, 1, 1, 1):
	set(v):
		tint = v
		_rebuild()
@export var flip := false:
	set(v):
		flip = v
		_rebuild()
@export var custom_texture: Texture2D:
	set(v):
		custom_texture = v
		_rebuild()
@export var smooth_alpha := false:
	set(v):
		smooth_alpha = v
		_rebuild()
## Lying-flat props (none in 1B yet) would use false.
@export var upright := true
@export var shaded := true
@export var cast_shadow := true
@export var custom_pivot_px := Vector2(-1.0, -1.0)
## Night art: bright parts of the prop (same size/pivot as the texture),
## drawn unshaded on top, so glows stay lit while the body takes scene and
## flashlight light.
@export var glow_texture: Texture2D:
	set(v):
		glow_texture = v
		_rebuild()
@export var glow_strength := 1.0
@export var occlude_fade := false
## Wall-corner / lane-edge art that keeps its visual but must never get a ground footprint (it sits on a trail or the rover lane).
@export var walk_through := false
@export var occlude_min_alpha := 0.30
@export var occlude_half_width := 1.85
@export var occlude_depth := 3.6

var glow: Sprite3D
var sprite: Sprite3D
var _occlude_alpha := 1.0
var _external_occluded := false
var _external_min_alpha := 0.28
var _cached_player: Node3D
## Sprint 6: painted trees and basalt rocks are shown as WorldMeshBuilderS5 3D models at runtime (the sprite stays, hidden, so the
## size, fade and footprint rules keep using it). The model follows this prop's occlusion alpha.
var model3d: Node3D
var model_variant := ""
var _model_fade_mat: StandardMaterial3D
var _model_alpha := 1.0


func _ready() -> void:
	_rebuild()
	if not Engine.is_editor_hint():
		_auto_occlude()
	set_process(occlude_fade and not Engine.is_editor_hint())
	if not Engine.is_editor_hint() and not (get_parent() is CollisionObject3D):
		var fn := custom_texture.resource_path.get_file() if custom_texture else ""
		var col_r := 0.0
		var col_h := 1.8
		if fn.begins_with("tree_") or asset_key.contains("tree"):
			col_r = 0.32
		elif fn.begins_with("crystal_spire_giant"):
			col_r = 0.42
			col_h = 2.1
		if col_r > 0.0:
			var trunk := StaticBody3D.new()
			trunk.name = "SolidTrunk"
			trunk.collision_layer = 1
			var collider := CollisionShape3D.new()
			var cylinder := CylinderShape3D.new()
			cylinder.radius = col_r
			cylinder.height = col_h
			collider.shape = cylinder
			collider.position.y = col_h * 0.5
			trunk.add_child(collider)
			add_child(trunk)
		else:
			_apply_footprint(fn)
		call_deferred("_ground_snap_runtime")
	if not Engine.is_editor_hint():
		_build_model3d()


## Tall painted props (SolidFootprint.OCCLUDERS, >= 1.2 m on screen) switch on the existing occlude_fade. The default zone (3.6 m deep,
## 1.85 m wide) is sized for giant trees; a smaller prop gets a zone that matches its own sprite, so a cabin station does not stay faded.
func _auto_occlude() -> void:
	if occlude_fade:
		return
	var fn := custom_texture.resource_path.get_file() if custom_texture else asset_key.get_file()
	if not SolidFootprint.is_occluder(fn):
		return
	var h := _visual_height()
	if h < SolidFootprint.TALL_VISUAL_M:
		return
	occlude_fade = true
	occlude_half_width = clampf(_visual_width() * 0.5 + 0.3, 0.7, 1.85)
	occlude_depth = clampf(h * 1.2, 1.4, 3.6)


## Solid props with no body (tent, campfire, giant roots, basalt rocks) get a ground-footprint body from the SolidFootprint table. A prop under
## a collider, one with `walk_through`, or one beside a builder-made Layer-1 body that already covers it is left alone (no doubled bodies).
func _apply_footprint(fn: String) -> void:
	var info := SolidFootprint.classify(fn, asset_key)
	if String(info.kind) != "solid" or walk_through or get_parent() is CollisionObject3D:
		return
	if get_node_or_null("SolidFootprint") != null or SolidFootprint.covered_by_sibling(get_parent(), global_position, float(info.r), self):
		return
	var body := SolidFootprint.make_body("SolidFootprint", float(info.r), float(info.h))
	add_child(body)
	# Anti-trap: a footprint that would sit on an E point's approach (closer than r + 0.55 m to an Interactable) is dropped once the scene is up.
	call_deferred("_prune_footprint", body, float(info.r))


func _prune_footprint(body: StaticBody3D, r: float) -> void:
	if body == null or not is_instance_valid(body) or not is_inside_tree():
		return
	var here := Vector2(global_position.x, global_position.z)
	for n in get_tree().get_nodes_in_group("interactables"):
		var ia := n as Node3D
		if ia == null or not ia.is_visible_in_tree() or absf(ia.global_position.y - global_position.y) > 1.2:
			continue
		if here.distance_to(Vector2(ia.global_position.x, ia.global_position.z)) < r + SolidFootprint.E_POINT_CLEARANCE_M:
			set_meta("footprint_pruned", true)
			body.queue_free()
			return


## On-screen height / width in metres of the painted sprite (texture size x pixel size x node scale).
func _visual_height() -> float:
	var tex := _tex_for_size()
	return float(tex.get_height()) * pixel_size * scale.y if tex != null else 0.0


func _visual_width() -> float:
	var tex := _tex_for_size()
	return float(tex.get_width()) * pixel_size * scale.x if tex != null else 0.0


func _tex_for_size() -> Texture2D:
	if custom_texture != null:
		return custom_texture
	var m := SpriteManifest.load_phase_1b()
	if m.is_valid() and m.has_asset(asset_key):
		return m.texture(asset_key)
	return null


func set_external_occlude(active: bool, min_alpha := 0.28) -> void:
	_external_occluded = active
	_external_min_alpha = min_alpha
	if not Engine.is_editor_hint() and (active or occlude_fade or _occlude_alpha < 0.999):
		set_process(true)


func _ground_snap_runtime() -> void:
	if Engine.is_editor_hint() or not is_inside_tree() or not upright or not is_visible_in_tree():
		return
	var ppath := String(get_path())
	if ppath.contains("/Ship/") or ppath.contains("/SporeMoon/"):
		return
	var fn := custom_texture.resource_path.get_file().to_lower() if custom_texture else asset_key.get_file().to_lower()
	var grounded_kind := false
	for pre: String in ["tree_", "rock_basalt", "giant_root", "camp_", "crystal_spire", "ore_", "plant_", "canopy_tree", "gnarled_tree"]:
		if fn.begins_with(pre) or asset_key.to_lower().contains(pre):
			grounded_kind = true
			break
	if not grounded_kind:
		return
	var w3d := get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return
	var excl: Array[RID] = []
	for ch in get_children():
		if ch is CollisionObject3D:
			excl.append((ch as CollisionObject3D).get_rid())
	var gp := global_position
	var q := PhysicsRayQueryParameters3D.create(gp + Vector3(0.0, 0.35, 0.0), gp + Vector3(0.0, -4.0, 0.0), 1, excl)
	q.collide_with_areas = false
	var hit := w3d.direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
		return
	var hy := float((hit.position as Vector3).y)
	if gp.y > hy + 0.05:
		var par := get_parent()
		if par is SpriteMotion:
			(par as Node3D).global_position.y = hy - 0.04
			(par as SpriteMotion)._base_pos.y = (par as Node3D).position.y
		else:
			global_position.y = hy - 0.04


func _process(delta: float) -> void:
	if (not occlude_fade and not _external_occluded and _occlude_alpha >= 0.999) or sprite == null or Engine.is_editor_hint():
		if not occlude_fade and not _external_occluded and _occlude_alpha >= 0.999:
			set_process(false)
		return
	var behind := _external_occluded
	if occlude_fade and not behind:
		if _cached_player == null or not is_instance_valid(_cached_player):
			var sc := get_tree().current_scene
			if sc:
				_cached_player = sc.get_node_or_null("Player") as Node3D
		if _cached_player != null:
			var pp := _cached_player.global_position
			var tp := global_position
			var cam := get_viewport().get_camera_3d() if get_viewport() else null
			if cam != null:
				var fwd := -cam.global_basis.z
				fwd.y = 0.0
				fwd = fwd.normalized() if fwd.length_squared() > 1e-4 else Vector3(0.0, 0.0, -1.0)
				var right := cam.global_basis.x
				right.y = 0.0
				right = right.normalized() if right.length_squared() > 1e-4 else Vector3(1.0, 0.0, 0.0)
				var rel := pp - tp
				var depth_along := rel.dot(fwd)
				var lateral := absf(rel.dot(right))
				behind = depth_along > 0.25 and depth_along < occlude_depth and lateral < occlude_half_width
			else:
				behind = pp.z < tp.z - 0.25 and pp.z > tp.z - occlude_depth and absf(pp.x - tp.x) < occlude_half_width
	var min_a := occlude_min_alpha if occlude_fade else _external_min_alpha
	var target := min_a if behind else 1.0
	if absf(_occlude_alpha - target) > 0.005:
		_occlude_alpha = lerpf(_occlude_alpha, target, 1.0 - exp(-10.0 * delta))
		if absf(_occlude_alpha - target) < 0.01:
			_occlude_alpha = target   # settle exactly, so a restored prop is back to alpha 1.0 and its built cut-out mode
		sprite.modulate = Color(tint.r, tint.g, tint.b, tint.a * _occlude_alpha)
		_sync_cut_mode()
		_sync_model_alpha()
		if glow and glow.visible:
			glow.modulate = Color(glow_strength, glow_strength, glow_strength, _occlude_alpha)
	elif not occlude_fade and not _external_occluded and target >= 0.999:
		_occlude_alpha = 1.0
		_sync_model_alpha()
		set_process(false)


## A cut-out (DISCARD) sprite drops every pixel under alpha 0.5, so it would vanish instead of fading: while faded it blends with a depth
## pre-pass (opaque pixels still sort), and it returns to the mode it was built with at full alpha.
func _sync_cut_mode() -> void:
	if sprite == null or smooth_alpha:
		return
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS if _occlude_alpha < 0.999 else SpriteBase3D.ALPHA_CUT_DISCARD


func current_occlude_alpha() -> float:
	return _occlude_alpha


## Sprint 6: which 3D model replaces this painted prop ("" = keep the sprite).
static func model_variant_for(fname: String) -> String:
	var f := fname.to_lower()
	if f.begins_with("tree_giant") or f.begins_with("gnarled_tree"):
		return "tree_giant"
	if f.begins_with("tree_crescent_c"):
		return "tree_wetland"
	if f.begins_with("tree_") or f.begins_with("canopy_tree"):
		return "tree_root"
	if f.begins_with("rock_basalt_tall"):
		return "rock_outcrop"
	if f.begins_with("rock_basalt"):
		return "boulder"
	return ""


func _build_model3d() -> void:
	if model3d != null or sprite == null or not upright:
		return
	var ppath := String(get_path())
	if ppath.contains("/Ship/") or ppath.contains("/SporeMoon/"):
		return
	var fn := custom_texture.resource_path.get_file() if custom_texture else asset_key.get_file()
	model_variant = model_variant_for(fn)
	if model_variant == "":
		return
	model3d = Node3D.new()
	model3d.name = "Model3D"
	model3d.rotation.y = float(absi(String(name).hash()) % 628) / 100.0
	var is_tree := model_variant.begins_with("tree_")
	# Size the model to the painted silhouette: trees ~3.4 m and rocks ~1 m tall at scale 1.
	var target_h := _visual_height() / maxf(absf(scale.y), 0.01) * (0.82 if is_tree else 0.9)
	var base_h := 3.4 if model_variant == "tree_root" else (4.3 if model_variant == "tree_giant" else (3.0 if is_tree else (1.75 if model_variant == "rock_outcrop" else 1.1)))
	var k := clampf(target_h / base_h, 0.45, 1.9)
	model3d.scale = Vector3.ONE * k
	add_child(model3d)
	if is_tree:
		var parts := WorldMeshBuilderS5.tree_parts(model_variant)
		var tmi := MeshInstance3D.new()
		tmi.name = "Trunk"
		tmi.mesh = parts.trunk
		model3d.add_child(tmi)
		var cmi := MeshInstance3D.new()
		cmi.name = "Canopy"
		cmi.mesh = parts.canopy
		model3d.add_child(cmi)
	else:
		var rmi := MeshInstance3D.new()
		rmi.name = "Rock"
		rmi.mesh = WorldMeshBuilderS5.mesh(model_variant)
		model3d.add_child(rmi)
		var fpb := get_node_or_null("SolidFootprint")
		if fpb != null:
			fpb.add_to_group("climbable")   # Sprint 6: basalt rocks can be climbed (Shift + walk into them)
	sprite.visible = false
	if glow != null:
		glow.visible = false


## The 3D model carries the prop's occlusion alpha (one fade material per prop, made on the first fade).
func _sync_model_alpha() -> void:
	if model3d == null or absf(_model_alpha - _occlude_alpha) < 0.002:
		return
	_model_alpha = _occlude_alpha
	var faded := _occlude_alpha < 0.995
	if faded and _model_fade_mat == null:
		_model_fade_mat = WorldMeshBuilderS5.body_material().duplicate() as StandardMaterial3D
		_model_fade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_model_fade_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if faded:
		_model_fade_mat.albedo_color = Color(1.0, 1.0, 1.0, _occlude_alpha)
	for mi in model3d.get_children():
		if mi is MeshInstance3D:
			(mi as MeshInstance3D).material_override = _model_fade_mat if faded else null


func model_alpha() -> float:
	return _model_alpha


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var tex: Texture2D = custom_texture
	var off := Vector2.ZERO
	if tex != null:
		if custom_pivot_px.x >= 0.0:
			off = Vector2(float(tex.get_width()) * 0.5 - custom_pivot_px.x, custom_pivot_px.y - float(tex.get_height()) * 0.5)
		else:
			off = Vector2(0.0, float(tex.get_height()) * 0.5)
	else:
		var m := SpriteManifest.load_phase_1b()
		if not m.is_valid() or not m.has_asset(asset_key):
			return
		tex = m.texture(asset_key)
		off = m.sprite_offset(asset_key)
	if sprite == null:
		sprite = get_node_or_null("Sprite") as Sprite3D
	if sprite == null:
		sprite = Sprite3D.new()
		sprite.name = "Sprite"
		add_child(sprite)   # not owned: rebuilt at runtime, never saved
	sprite.texture = tex
	sprite.offset = off
	sprite.pixel_size = pixel_size
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if upright else BaseMaterial3D.BILLBOARD_DISABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if smooth_alpha else SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = shaded
	sprite.double_sided = true
	sprite.modulate = tint
	sprite.flip_h = flip
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Dynamic camera-pitch compensation so upright 2.5D sprites match 3/4 oblique pitch cleanly.
	var pitch_rad := deg_to_rad(36.0)
	if not Engine.is_editor_hint() and get_viewport() and get_viewport().get_camera_3d():
		pitch_rad = absf(get_viewport().get_camera_3d().global_basis.get_euler().x)
	sprite.scale = Vector3(1.0, 1.0 / maxf(cos(pitch_rad), 0.2), 1.0) if upright else Vector3.ONE
	_rebuild_glow()


func _rebuild_glow() -> void:
	if glow == null:
		glow = get_node_or_null("Glow") as Sprite3D
	if glow_texture == null:
		if glow:
			glow.visible = false
		return
	if glow == null:
		glow = Sprite3D.new()
		glow.name = "Glow"
		add_child(glow)   # not owned: rebuilt at runtime, never saved
	glow.visible = true
	glow.texture = glow_texture
	glow.offset = sprite.offset
	glow.pixel_size = sprite.pixel_size
	glow.billboard = sprite.billboard
	glow.texture_filter = sprite.texture_filter
	glow.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	glow.shaded = false
	glow.double_sided = true
	glow.flip_h = flip
	glow.modulate = Color(glow_strength, glow_strength, glow_strength, 1.0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.render_priority = 1
	glow.scale = sprite.scale
	glow.position = Vector3(0, 0, 0.002)
	if model3d != null:
		glow.visible = false
