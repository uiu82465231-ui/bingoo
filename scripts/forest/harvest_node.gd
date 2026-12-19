class_name HarvestNode
extends Interactable
## Unified Phase 4J harvestable world resource node (cuttable alien tree,
## mineable basalt outcrop, glowing flora/mushroom cluster, or crystal/prism vein).
## Charges & respawn timers live in HarvestState (SaveV3 "resources_4j");
## this node renders intact vs depleted (stump / rubble / dimmed) visuals and
## updates its solid base collider dynamically on deplete/respawn.

const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")
const RES_SPRITE_DIR := "res://assets/sprites/resources_4j/"

@export var node_type := "tree"       # "tree" | "rock" | "flora" | "vein"
@export var item_id := "alien_wood"
@export var max_charges := 3
@export var display_name := "Alien Wood"
@export var required_tool := "cutting"
@export var required_tier := 1

var _sprite: Sprite3D
var _light: OmniLight3D
var _body: StaticBody3D
var _col: CollisionShape3D
var _pulse_t := 0.0
var _shake_t := 0.0
var _base_spr_pos := Vector3.ZERO
var _intact_tex: Texture2D
var _depleted_tex: Texture2D
var _last_charges := -1
var _solid_radius := 0.0
var _depleted_radius := 0.0
var _solid_height := 1.6
var _glow_color := Color(0.36, 0.96, 0.86)
var _base_energy := 0.75
## Sprint 5: trees, rocks and veins are 3D stylized models (WorldMeshBuilderS5); the sprite stays only for flora.
var _model: Node3D
var _leftover: MeshInstance3D


func _ready() -> void:
	super()
	kind = "harvest_node"
	needs_facing = false
	range_m = 2.35 if node_type in ["tree", "rock"] else 2.05
	add_to_group("harvest_nodes")
	_build_visuals()
	_pulse_t = fmod(absf(global_position.x * 1.1 + global_position.z * 0.9), 6.28)


func configure_node(p_id: String, p_type: String, p_item_id: String, p_name: String, p_charges: int, p_tool: String, p_tier: int) -> void:
	target_id = p_id
	node_type = p_type
	item_id = p_item_id
	display_name = p_name
	max_charges = maxi(1, p_charges)
	required_tool = p_tool
	required_tier = maxi(0, p_tier)
	range_m = 2.35 if node_type in ["tree", "rock"] else 2.05
	if is_inside_tree() and _sprite != null:
		_refresh_textures()


func _load_tex(fname: String) -> Texture2D:
	if fname == "":
		return null
	var slot := String({"harvest_alien_tree.png":"crown0", "harvest_lumina_tree.png":"crown1",
		"harvest_crystal_cluster.png":"vein_cyan", "harvest_cavern_prism.png":"vein_violet"}.get(fname, ""))
	if slot != "" and SpriteManifest.study_id() == "B":
		var canopy := SpriteManifest.study_texture(slot)
		if canopy: return canopy
	var p := RES_SPRITE_DIR + fname
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _refresh_textures() -> void:
	var px_size := 0.0155
	var spr_y := 1.05
	var shadow_rx := 0.65
	var shadow_rz := 0.45
	_solid_radius = 0.0
	_depleted_radius = 0.0
	_solid_height = 1.6
	_glow_color = Color(0.38, 0.96, 0.86)
	_base_energy = 0.65

	match item_id:
		"alien_wood":
			_intact_tex = _load_tex("harvest_alien_tree.png")
			_depleted_tex = _load_tex("harvest_tree_stump.png")
			px_size = 0.022
			spr_y = 1.38
			_solid_radius = 0.40
			_depleted_radius = 0.24
			_solid_height = 1.9
			shadow_rx = 0.85
			shadow_rz = 0.58
			_glow_color = Color(0.32, 0.95, 0.82)
			_base_energy = 0.55
		"lumina_sap":
			_intact_tex = _load_tex("harvest_lumina_tree.png")
			_depleted_tex = _load_tex("harvest_tree_stump.png")
			px_size = 0.0225
			spr_y = 1.40
			_solid_radius = 0.40
			_depleted_radius = 0.24
			_solid_height = 1.9
			shadow_rx = 0.88
			shadow_rz = 0.60
			_glow_color = Color(1.0, 0.78, 0.30)
			_base_energy = 0.95
		"basalt_core":
			_intact_tex = _load_tex("harvest_basalt_outcrop.png")
			_depleted_tex = _load_tex("harvest_rock_rubble.png")
			px_size = 0.0185
			spr_y = 0.88
			_solid_radius = 0.44
			_depleted_radius = 0.16
			_solid_height = 1.35
			shadow_rx = 0.78
			shadow_rz = 0.54
			_glow_color = Color(1.0, 0.58, 0.22)
			_base_energy = 0.72
		"bio_filament":
			_intact_tex = _load_tex("harvest_bio_flora.png")
			_depleted_tex = null
			px_size = 0.0145
			spr_y = 0.58
			shadow_rx = 0.55
			shadow_rz = 0.38
			_glow_color = Color(0.34, 0.98, 0.88)
			_base_energy = 0.85
		"spore_dust":
			_intact_tex = _load_tex("harvest_spore_cluster.png")
			_depleted_tex = null
			px_size = 0.0145
			spr_y = 0.56
			shadow_rx = 0.56
			shadow_rz = 0.40
			_glow_color = Color(0.72, 0.46, 1.0)
			_base_energy = 0.85
		"crystal_fragment":
			_intact_tex = _load_tex("harvest_crystal_cluster.png")
			_depleted_tex = _load_tex("harvest_rock_rubble.png")
			px_size = 0.0175
			spr_y = 0.84
			_solid_radius = 0.36
			_depleted_radius = 0.14
			_solid_height = 1.35
			shadow_rx = 0.70
			shadow_rz = 0.48
			_glow_color = Color(0.42, 0.90, 1.0)
			_base_energy = 1.05
		"cavern_prism":
			_intact_tex = _load_tex("harvest_cavern_prism.png")
			_depleted_tex = _load_tex("harvest_rock_rubble.png")
			px_size = 0.0190
			spr_y = 0.94
			_solid_radius = 0.40
			_depleted_radius = 0.16
			_solid_height = 1.50
			shadow_rx = 0.74
			shadow_rz = 0.50
			_glow_color = Color(0.82, 0.48, 1.0)
			_base_energy = 1.25
		"abyssal_resin":
			_intact_tex = _load_tex("harvest_spore_cluster.png")
			_depleted_tex = null
			px_size = 0.0155
			spr_y = 0.60
			shadow_rx = 0.58
			shadow_rz = 0.40
			_glow_color = Color(0.28, 0.86, 1.0)
			_base_energy = 0.95
		"chitin_plate", "shed_shell":
			_intact_tex = _load_tex("harvest_rock_rubble.png")
			_depleted_tex = null
			px_size = 0.0155
			spr_y = 0.52
			shadow_rx = 0.56
			shadow_rz = 0.38
			_glow_color = Color(0.78, 0.62, 0.98)
			_base_energy = 0.72
		_:
			_intact_tex = _load_tex("harvest_bio_flora.png")
			_depleted_tex = null
			px_size = 0.015
			spr_y = 0.62

	if _solid_radius <= 0.0 and node_type in ["tree", "rock", "vein"]:
		if node_type == "tree":
			_solid_radius = 0.40
			_depleted_radius = 0.24
			_solid_height = 1.9
		else:
			_solid_radius = 0.38
			_depleted_radius = 0.16
			_solid_height = 1.4

	_base_spr_pos = Vector3(0.0, spr_y, 0.0)
	if _sprite != null:
		_sprite.pixel_size = px_size
		_sprite.position = _base_spr_pos
		_sprite.texture = _intact_tex
	if _light != null:
		_light.light_color = _glow_color
		_light.light_energy = _base_energy


func _build_visuals() -> void:
	_sprite = Sprite3D.new()
	_sprite.name = "Sprite"
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	_light = OmniLight3D.new()
	_light.name = "Glow"
	_light.position = Vector3(0.0, 0.95, 0.22)
	_light.omni_range = 3.8
	add_child(_light)

	_refresh_textures()
	_build_model()

	var shadow_r := 0.80 if node_type == "tree" else (0.72 if node_type == "rock" else 0.54)
	add_child(ClickFeedbackScript.make_contact_shadow(shadow_r, shadow_r * 0.68))

	if _solid_radius > 0.0:
		_body = StaticBody3D.new()
		_body.name = "HarvestSolid"
		_body.collision_layer = 1
		_body.collision_mask = 0
		_col = CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = _solid_radius
		cyl.height = _solid_height
		_col.shape = cyl
		_col.position = Vector3(0.0, _solid_height * 0.5, 0.0)
		_body.add_child(_col)
		add_child(_body)


## Sprint 5: the 3D model variant for this node (empty = keep the flora sprite).
func model_variant() -> String:
	if node_type == "tree":
		return "tree_wetland" if item_id == "lumina_sap" else "tree_root"
	if node_type == "rock":
		return "boulder"
	if node_type == "vein":
		match item_id:
			"crystal_fragment":
				return "crystal"
			"cavern_prism", "ore_violet", "deep_cavern_prism":
				return "ore_violet"
			_:
				return "ore_cyan"
	return ""


func _build_model() -> void:
	var v := model_variant()
	if v == "" or _model != null:
		return
	_model = Node3D.new()
	_model.name = "Model"
	_model.rotation.y = fposmod(float(target_id.hash() % 6283) / 1000.0, TAU)
	_model.scale = Vector3.ONE * (0.92 if node_type == "tree" else 1.0)
	add_child(_model)
	if node_type == "tree":
		var parts := WorldMeshBuilderS5.tree_parts(v)
		var tmi := MeshInstance3D.new()
		tmi.name = "Trunk"
		tmi.mesh = parts.trunk
		_model.add_child(tmi)
		var cmi := MeshInstance3D.new()
		cmi.name = "Canopy"
		cmi.mesh = parts.canopy
		_model.add_child(cmi)
	else:
		var rmi := MeshInstance3D.new()
		rmi.name = "Rock"
		rmi.mesh = WorldMeshBuilderS5.mesh(v)
		_model.add_child(rmi)
	_leftover = MeshInstance3D.new()
	_leftover.name = "Stump" if node_type == "tree" else "Rubble"
	_leftover.mesh = WorldMeshBuilderS5.mesh("stump" if node_type == "tree" else "rubble")
	_leftover.rotation.y = _model.rotation.y
	_leftover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_leftover.visible = false
	add_child(_leftover)
	if _sprite != null:
		_sprite.visible = false


func _process(delta: float) -> void:
	if _light != null and _light.visible:
		_pulse_t += delta
		_light.light_energy = _base_energy * (0.86 + 0.22 * sin(_pulse_t * 2.4))
	if _shake_t > 0.0 and _sprite != null:
		_shake_t = maxf(0.0, _shake_t - delta)
		var amp := 0.09 * (_shake_t / 0.22)
		_sprite.position = _base_spr_pos + Vector3(sin(_shake_t * 58.0) * amp, 0.0, 0.0)
		if _model != null:
			_model.position = Vector3(sin(_shake_t * 58.0) * amp, 0.0, cos(_shake_t * 41.0) * amp * 0.5)
		if _shake_t <= 0.0:
			_sprite.position = _base_spr_pos
			if _model != null:
				_model.position = Vector3.ZERO


func aim_center() -> Vector3:
	return global_position + Vector3.UP * (1.05 if node_type == "tree" else 0.62)


func action_verb() -> String:
	match required_tool:
		"cutting":
			return "Cut"
		"mining":
			return "Mine"
		"harvester":
			return "Harvest"
		_:
			return "Gather"


func lock_label(res4j: HarvestState) -> Dictionary:
	var left := res4j.node_charges_left(target_id, max_charges) if res4j != null else max_charges
	var chk := res4j.check_tool_requirement(item_id) if res4j != null else {"ok": true}
	var verb := action_verb().to_upper()
	if not chk.ok:
		var tname := "T%d %s" % [required_tier, required_tool.capitalize()]
		return {
			"text": "[ %s · %s · Needs %s ]" % [verb, display_name, tname],
			"color": Color(1.0, 0.56, 0.30),
		}
	return {
		"text": "[ %s · %s (%d/%d) ]" % [verb, display_name, left, max_charges],
		"color": Color(0.42, 0.98, 0.88) if node_type in ["tree", "flora"] else Color(0.38, 0.92, 1.0),
	}


func play_hit_shake() -> void:
	_shake_t = 0.22


func play_pickup_pop(text: String) -> void:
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
	pop.render_priority = 14
	pop.modulate = _glow_color.lightened(0.25)
	host_parent.add_child(pop)
	pop.global_position = global_position + Vector3(0.0, 1.05 if node_type == "tree" else 0.82, 0.0)
	var tw := pop.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pop, "global_position:y", pop.global_position.y + 0.95, 0.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(pop, "modulate:a", 0.0, 0.78).set_delay(0.16)
	tw.chain().tween_callback(pop.queue_free)


func show_state(charges: int, tool_ok := true, req_reason := "") -> void:
	var intact := charges > 0
	enabled = intact
	if _last_charges != charges:
		_last_charges = charges
		if _sprite != null:
			if intact:
				_sprite.texture = _intact_tex
				_sprite.position = _base_spr_pos
				_sprite.scale = Vector3.ONE
				_sprite.modulate = Color(0.75, 0.96, 1.0) if item_id == "abyssal_resin" else Color.WHITE
			else:
				if _depleted_tex != null:
					_sprite.texture = _depleted_tex
					_sprite.position = Vector3(0.0, 0.42 if node_type == "tree" else 0.30, 0.0)
					_sprite.scale = Vector3(0.85, 0.85, 0.85)
					_sprite.modulate = Color(0.82, 0.84, 0.88, 0.95)
				else:
					_sprite.scale = Vector3(0.55, 0.45, 0.55)
					_sprite.modulate = Color(0.36, 0.38, 0.44, 0.55)
		if _model != null:
			_model.visible = intact
			_leftover.visible = not intact
			if _sprite != null:
				_sprite.visible = false
		if _light != null:
			_light.visible = intact
		if _body != null and _col != null:
			var r := _solid_radius if intact else _depleted_radius
			var h := _solid_height if intact else 0.55
			if r <= 0.05:
				_body.collision_layer = 0
			else:
				_body.collision_layer = 1
				var cyl := _col.shape as CylinderShape3D
				if cyl != null:
					cyl.radius = r
					cyl.height = h
				_col.position = Vector3(0.0, h * 0.5, 0.0)
	if not intact:
		prompt = "%s (Depleted · regenerating)" % display_name
	elif not tool_ok:
		prompt = "%s — %s" % [display_name, req_reason]
	else:
		prompt = "%s %s (%d/%d)" % [action_verb(), display_name, charges, max_charges]
