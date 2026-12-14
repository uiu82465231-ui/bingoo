class_name DestructibleWall
extends Interactable
## Phase 4K Destructible Underground Terrain Wall (5 types: soft_sediment, basalt_wall,
## crystalline_barrier, ancient_root_barrier, reinforced_alien_wall).
## Blocks passage with a real StaticBody3D collider until excavated with the required
## tool tier; updates cracks visually and removes collider cleanly on destruction.

const UG_DIR := "res://assets/sprites/underground_4k/"

@export var wall_type := "soft_sediment"
@export var display_name := "Soft Sediment Wall"
@export var max_hp := 2
@export var required_tool := "mining"
@export var required_tier := 1
@export var wall_size := Vector3(1.8, 2.8, 3.8)

var _body: StaticBody3D
var _col: CollisionShape3D
var _mesh: MeshInstance3D
var _sprite: Sprite3D
var _light: OmniLight3D
var _intact_tex: Texture2D
var _cracked_tex: Texture2D
var _shake_t := 0.0
var _base_pos := Vector3.ZERO
var _last_hp := -1


func _ready() -> void:
	super()
	kind = "destructible_wall"
	needs_facing = false
	range_m = 2.85
	add_to_group("destructible_walls")
	_build_visuals()


func configure_wall(p_id: String, p_type: String, p_def: Dictionary, p_size: Vector3) -> void:
	target_id = p_id
	wall_type = p_type
	display_name = String(p_def.get("name", p_type.replace("_", " ").capitalize()))
	max_hp = maxi(1, int(p_def.get("hardness", 2)))
	required_tool = String(p_def.get("required_tool", "mining"))
	required_tier = maxi(1, int(p_def.get("required_tier", 1)))
	wall_size = p_size


func _load_tex(fname: String) -> Texture2D:
	var art := SpriteManifest.study_texture("wild_" + fname.get_basename())
	if art:
		return art
	var p := UG_DIR + fname
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _wall_color() -> Color:
	match wall_type:
		"soft_sediment": return Color(0.42, 0.34, 0.28)
		"basalt_wall": return Color(0.22, 0.24, 0.32)
		"crystalline_barrier": return Color(0.42, 0.26, 0.68)
		"ancient_root_barrier": return Color(0.18, 0.36, 0.24)
		"reinforced_alien_wall": return Color(0.24, 0.28, 0.40)
		_: return Color(0.3, 0.3, 0.36)


func _accent_color() -> Color:
	match wall_type:
		"crystalline_barrier": return Color(0.45, 0.94, 1.0)
		"ancient_root_barrier": return Color(0.45, 0.98, 0.72)
		"reinforced_alien_wall": return Color(0.96, 0.78, 0.34)
		"basalt_wall": return Color(1.0, 0.60, 0.26)
		_: return Color(0.76, 0.64, 0.48)


func _build_visuals() -> void:
	_intact_tex = _load_tex("wall_%s.png" % wall_type)
	_cracked_tex = _load_tex("wall_%s_cracked.png" % wall_type)

	_body = StaticBody3D.new()
	_body.name = "WallSolid"
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.add_to_group("world")
	_col = CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = wall_size
	_col.shape = bx
	_col.position = Vector3(0.0, wall_size.y * 0.5, 0.0)
	_body.add_child(_col)
	add_child(_body)

	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(wall_size.x * 0.92, wall_size.y * 0.88, wall_size.z * 0.92)
	_mesh.mesh = bm
	_mesh.position = Vector3(0.0, wall_size.y * 0.44, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _wall_color()
	mat.roughness = 0.88
	mat.emission_enabled = wall_type in ["crystalline_barrier", "ancient_root_barrier", "reinforced_alien_wall"]
	mat.emission = _accent_color()
	mat.emission_energy_multiplier = 0.35
	_mesh.material_override = mat
	add_child(_mesh)

	_sprite = Sprite3D.new()
	_sprite.name = "WallSprite"
	_sprite.texture = _intact_tex
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.pixel_size = 0.025
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_base_pos = Vector3(0.0, 1.32, 0.0)
	_sprite.position = _base_pos
	add_child(_sprite)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 1.4, 0.35)
	_light.light_color = _accent_color()
	_light.omni_range = 4.2
	_light.light_energy = 0.85
	add_child(_light)


func _process(delta: float) -> void:
	if _shake_t > 0.0 and _sprite != null:
		_shake_t = maxf(0.0, _shake_t - delta)
		var amp := 0.10 * (_shake_t / 0.22)
		_sprite.position = _base_pos + Vector3(sin(_shake_t * 62.0) * amp, 0.0, 0.0)
		if _shake_t <= 0.0:
			_sprite.position = _base_pos


func aim_center() -> Vector3:
	return global_position + Vector3.UP * 1.15


func action_verb() -> String:
	return "Cut" if required_tool == "cutting" else "Excavate"


func lock_label(ug: UndergroundState, res4j: HarvestState) -> Dictionary:
	var rem := ug.wall_remaining_hp(target_id, wall_type) if ug != null else max_hp
	var chk := ug.check_wall_tool(wall_type, res4j) if ug != null else {"ok": true}
	var verb := action_verb().to_upper()
	if not chk.ok:
		return {
			"text": "[ %s · %s · Needs T%d %s ]" % [verb, display_name, required_tier, required_tool.capitalize()],
			"color": Color(1.0, 0.50, 0.28),
		}
	return {
		"text": "[ %s · %s (%d/%d) ]" % [verb, display_name, rem, max_hp],
		"color": _accent_color(),
	}


func play_hit_shake() -> void:
	_shake_t = 0.22


func play_popup(text: String, col: Color) -> void:
	if not is_inside_tree():
		return
	var host_parent := get_tree().current_scene if get_tree().current_scene else get_parent()
	if host_parent == null:
		return
	var pop := Label3D.new()
	pop.text = text
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.font_size = 34
	pop.outline_size = 10
	pop.pixel_size = 0.0054
	pop.no_depth_test = true
	pop.render_priority = 15
	pop.modulate = col
	host_parent.add_child(pop)
	pop.global_position = global_position + Vector3(0.0, 1.45, 0.0)
	var tw := pop.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pop, "global_position:y", pop.global_position.y + 0.9, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(pop, "modulate:a", 0.0, 0.75).set_delay(0.15)
	tw.chain().tween_callback(pop.queue_free)


func sync_state(rem_hp: int, tool_ok: bool, req_reason: String) -> void:
	var alive := rem_hp > 0
	enabled = alive
	visible = alive
	if _body != null:
		_body.collision_layer = 1 if alive else 0
	if _col != null:
		_col.disabled = not alive
	if _light != null:
		_light.visible = alive
	if alive and _last_hp != rem_hp:
		_last_hp = rem_hp
		if _sprite != null:
			_sprite.texture = _cracked_tex if (rem_hp < max_hp and _cracked_tex != null) else _intact_tex
	if not alive:
		prompt = ""
	elif not tool_ok:
		prompt = "%s — %s" % [display_name, req_reason]
	else:
		prompt = "[E / LMB] %s %s (%d/%d)" % [action_verb(), display_name, rem_hp, max_hp]
