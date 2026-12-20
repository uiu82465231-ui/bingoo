extends SceneTree
## Builds scenes/world/forest_landing.tscn (Phase 1B M1) from the authored
## layout below. Run after changing the layout:
##   godot --headless --path . --script res://tools/build_forest_landing.gd
## The .tscn it writes is a normal scene: open and tweak it in the editor.
## Re-running this tool overwrites those tweaks, so move lasting edits here.
##
## Coordinates: X right, Z toward the camera (south), Y up, 1 unit = 1 m.
## Zone 42 x 34 m (x -21..21, z -15.5..18.5). Ship ramp mouth (0, 11.5),
## fork (0, 5), dark shortcut x -8..-5 with the vine gate at z -1, detour
## around the pond x 16..19.5, violet clearing around (0, -10).
## Phase 2B adds the Star Map console in the ship and the Spore moon: a
## temporary landing zone (root node SporeMoon, hidden and disabled) that the
## controller swaps in around the same ship when you travel.

const OUT := "res://scenes/world/forest_landing.tscn"
## Phase 3 forest route: river glade west of the landing (x -20..-8, z 4.5..12.5).
const GLADE := Rect2(-20.0, 4.5, 12.0, 8.0)
const RIVER := Rect2(-13.5, 4.5, 2.5, 8.0)          # x -13.5..-11, z 4.5..12.5
const RIVER_BED_TOP := -1.2
const WATER_Y := -0.19
const CLIFF := Rect2(-20.0, 4.5, 3.5, 3.5)           # x -20..-16.5, z 4.5..8
const CLIFF_TOP := 2.4
const LADDER_Z := 6.3
## Lookout survey route: cliff ridge north of the deck (deck height), the
## return ramp east through a corridor cut in WestForestSouth.
const RIDGE := Rect2(-20.0, -10.0, 3.5, 14.5)       # x -20..-16.5, z -10..4.5
const CORRIDOR_Z := Vector2(1.0, 3.0)
const RAMP_BOTTOM_X := -9.6
const SURVEY_SOUTH := Rect2(-20.0, -2.5, 3.5, 7.0)   # chunk bounds (seam at z -2.5)
const SURVEY_NORTH := Rect2(-20.0, -10.0, 3.5, 7.5)
# Phase 4A rover: bay by the landing (visible from the return ramp), a gap in
# the east forest wall and a quarry road/pit east of it. The floor is static
# (checkpoint support); walls, rocks and the ore point stream as two chunks
# with their seam at x = QUARRY_SEAM_X on the straight road.
const ROVER_BAY := Vector3(-3.0, 0.0, 7.2)
const EAST_GAP_Z := Vector2(3.4, 6.6)
const QUARRY_FLOOR := Rect2(20.5, -1.0, 15.5, 12.0)   # x 20.5..36, z -1..11
const QUARRY_ROAD := Rect2(19.5, 3.4, 8.5, 3.2)       # chunk bounds, x 19.5..28
const QUARRY_PIT := Rect2(28.0, -1.0, 8.0, 12.0)      # chunk bounds, x 28..36
const QUARRY_SEAM_X := 28.0
const QUARRY_ORE := Vector3(33.0, 0.0, 6.6)
# Phase 4B: the hollow north of the pit (gap in the pit north wall at
# x 32.5..35.5, east of boulder A), streamed as its own chunk; the hidden cyan vein the drone scans.
const HOLLOW := Rect2(28.0, -19.0, 8.0, 17.0)            # x 28..36, z -11..-2
const PIT_GAP_X := Vector2(32.5, 35.5)
const FRONTIER_GATE_GAP_Z := Vector2(2.6, 7.4)    # east wall opening of the pit onto the Frontier Gate (FrontierState.GATE_POS z 5)
const HOLLOW_VEIN := Vector3(32.0, 0.0, -7.0)
const DRONE_CRADLE := Vector3(1.6, 0.0, 7.6)
const ShipVisual := preload("res://scripts/forest/ship_visual_builder.gd")
const SpriteMotionScript := preload("res://scripts/forest/sprite_motion.gd")
const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")

## Night-world art pass: scale for every authored point light.
const GLOW_SCALE := 1.0
## Night props painted by tools/art/paint_kit.py (+ *_glow.png overlays).
const PAINTED := "res://assets/sprites/starlit_night/"
## Layout keys used by the glade list / repaint table -> night prop.
const NIGHT_KEY := {
	"pine_tall": "tree_crescent_a", "oak_amber": "tree_crescent_b", "pine_small": "tree_crescent_c",
	"bush_round": "plant_fins", "fern_clump": "plant_cups", "grass_tuft": "plant_fibers",
	"grass_tall": "plant_fibers", "clover_patch": "plant_fibers", "boulder_mossy": "rock_basalt_tall",
	"boulder_pair": "rock_basalt_low", "lantern_plant": "plant_cups",
}
## Draw order of the flat transparent layers (sprites and the explorer are 0):
## trails/banks, then water, then decals (ripples, stepping stones) on top.
const FLOOR_PRIORITY := -3
const WATER_PRIORITY := -2
const DECAL_PRIORITY := -1
const GROUND_SINK := 0.04

var scene_root: Node3D
var mats := {}
var _pivots := {}


func _initialize() -> void:
	scene_root = Node3D.new()
	scene_root.name = "ForestLanding"
	scene_root.set_script(load("res://scripts/world/forest_landing.gd"))
	_materials()
	_environment()
	var level := _node(scene_root, "Level")
	_ground(level)
	_blockers(level)
	_pond(level)
	_ship(level)
	_shortcut(level)
	_detour(level)
	_ores(level)
	_decor(level)
	_phase2a(level)
	_phase2b(level)
	_forest_route(level)
	_lookout_survey(level)
	_rover_quarry(level)
	_paint_zone(level)
	_camp_art(level)
	_ground_all_props(level)
	_markers()
	_actors()
	_own(scene_root, scene_root)
	var packed := PackedScene.new()
	var err := packed.pack(scene_root)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute("res://scenes/world")
	err = ResourceSaver.save(packed, OUT)
	print("saved %s: %s" % [OUT, error_string(err)])
	scene_root.free()
	quit(0 if err == OK else 1)


# --- helpers ---------------------------------------------------------------

func _own(n: Node, owner_node: Node) -> void:
	for c in n.get_children():
		c.owner = owner_node
		if c.scene_file_path.is_empty():
			_own(c, owner_node)


func _node(parent: Node, n: String, pos := Vector3.ZERO, type: Variant = Node3D) -> Node3D:
	var x: Node3D = type.new()
	x.name = n
	x.position = pos
	parent.add_child(x)
	return x


func _std(color: Color, emission := Color(0, 0, 0), energy := 0.0, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


func _materials() -> void:
	# Painted-forest pass: olive/mustard meadow, warm dirt trails, sandstone
	# rock and jade water. All patterns are world-space (seamless across tiles
	# and streamed chunks). Shapes and colliders are unchanged.
	var g := ShaderMaterial.new()
	g.shader = load("res://shaders/painted_ground.gdshader")
	# Twilight forest base: deep indigo-navy shadows + damp emerald-teal mossy turf.
	g.set_shader_parameter("olive", Color(0.11, 0.21, 0.22))
	g.set_shader_parameter("mustard", Color(0.16, 0.30, 0.26))
	g.set_shader_parameter("shade", Color(0.08, 0.11, 0.18))
	g.set_shader_parameter("stroke_light", Color(0.20, 0.38, 0.34))
	mats.ground = g
	var path := ShaderMaterial.new()
	path.shader = load("res://shaders/forest_path_blend.gdshader")
	path.set_shader_parameter("color_a", Color(0.29, 0.23, 0.20))
	path.set_shader_parameter("color_b", Color(0.37, 0.35, 0.39))
	path.set_shader_parameter("moss", Color(0.16, 0.34, 0.28))
	path.set_shader_parameter("scale", 0.9)
	path.set_shader_parameter("edge_wobble", 1.9)
	path.set_shader_parameter("bite", 0.06)
	path.set_shader_parameter("edge_tint", Color(0.14, 0.26, 0.24))
	path.set_shader_parameter("edge_tint_amount", 0.55)
	# Flat see-through ground layers draw before every upright sprite: they
	# write no depth, so at priority 0 a trail sorted after the explorer
	# painted over them (the explorer vanished on trails in the night build).
	path.render_priority = FLOOR_PRIORITY
	mats.path = path
	mats.rock = _sandstone(1.4)
	mats.moss = _sandstone(1.4)
	mats.hull = ShipVisual.make_hull_material(true)
	mats.deck = ShipVisual.make_deck_material()
	mats.amber = _std(Color(1.0, 0.6, 0.15), Color(1.0, 0.55, 0.12), 2.0)
	mats.ramp = ShipVisual.make_ramp_material()
	mats.mint = _std(Color(0.4, 1.0, 0.8), Color(0.35, 1.0, 0.75), 2.5)
	mats.lever = _std(Color(0.3, 0.22, 0.14))
	# Survey kit metal (ladder, rails, posts) with amber-lit rungs/caps.
	mats.wood = _std(Color(0.42, 0.44, 0.52), Color(0, 0, 0), 0.0, 0.55)
	mats.wood_light = _std(Color(1.0, 0.66, 0.25), Color(1.0, 0.6, 0.2), 1.2, 0.5)
	mats.river_bed = _std(Color(0.08, 0.16, 0.17), Color(0, 0, 0), 0.0, 1.0)
	var w := ShaderMaterial.new()
	w.shader = load("res://shaders/pond_water.gdshader")
	w.set_shader_parameter("deep_color", Color(0.055, 0.30, 0.27, 0.96))
	w.set_shader_parameter("shallow_color", Color(0.11, 0.49, 0.41, 0.94))
	w.set_shader_parameter("glow_rim_color", Color(0.36, 0.95, 0.84, 1.0))
	w.render_priority = WATER_PRIORITY
	mats.water = w
	var rw := ShaderMaterial.new()
	rw.shader = load("res://shaders/river_water.gdshader")
	rw.set_shader_parameter("bank_x", Vector2(RIVER.position.x, RIVER.end.x))
	rw.set_shader_parameter("bank_z", Vector2(RIVER.position.y, RIVER.end.y))
	rw.set_shader_parameter("deep", Color(0.055, 0.29, 0.27))
	rw.set_shader_parameter("shallow", Color(0.12, 0.48, 0.40))
	rw.set_shader_parameter("foam", Color(0.55, 0.94, 0.84))
	rw.set_shader_parameter("pebble", Color(0.14, 0.28, 0.25))
	rw.render_priority = WATER_PRIORITY
	mats.river = rw


## Sandstone for one top height (cliff 2.4, ridge 1.6, walls 1.4); cached.
## Sandy shore (river and pond banks); shared, world-space.
func _bank_material() -> ShaderMaterial:
	if mats.has("bank"):
		return mats.bank
	var bank := ShaderMaterial.new()
	bank.shader = load("res://shaders/forest_path_blend.gdshader")
	bank.set_shader_parameter("color_a", Color(0.25, 0.27, 0.38))
	bank.set_shader_parameter("color_b", Color(0.33, 0.35, 0.47))
	bank.set_shader_parameter("moss", Color(0.18, 0.33, 0.36))
	bank.set_shader_parameter("scale", 1.3)
	bank.set_shader_parameter("edge_wobble", 1.6)
	bank.set_shader_parameter("bite", 0.05)
	bank.set_shader_parameter("edge_tint", Color(0.17, 0.18, 0.29))
	bank.set_shader_parameter("edge_tint_amount", 0.5)
	bank.render_priority = FLOOR_PRIORITY
	mats.bank = bank
	return bank


## Survey-kit metal grating (return ramp), slats across the ramp with an
## amber edge strip (grating.png from tools/art/paint_kit.py).
func _planks() -> StandardMaterial3D:
	if mats.has("planks"):
		return mats.planks
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(PAINTED + "grating.png")
	m.uv1_scale = Vector3(6.0, 1.0, 1.0)
	m.roughness = 0.9
	mats.planks = m
	return m


func _sandstone(top_y: float) -> ShaderMaterial:
	var key := "sandstone_%.2f" % top_y
	if mats.has(key):
		return mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sandstone.gdshader")
	m.set_shader_parameter("top_y", top_y)
	# Twilight indigo-slate cliff strata with damp emerald moss lip.
	m.set_shader_parameter("sand", Color(0.16, 0.21, 0.31))
	m.set_shader_parameter("sand_dark", Color(0.08, 0.11, 0.18))
	m.set_shader_parameter("moss", Color(0.17, 0.40, 0.32))
	m.set_shader_parameter("top_color", Color(0.12, 0.22, 0.23))
	m.set_shader_parameter("moss_band", clampf(top_y * 0.20, 0.26, 0.48))
	mats[key] = m
	return m


func _environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Night-world pass: deep indigo ambient, violet-blue moonlight. Values are
	# set so the path, water and banks still read with the flashlight off.
	env.ambient_light_color = Color(0.46, 0.47, 0.70)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	scene_root.add_child(we)
	# Node name kept ("Moon"): Phase2BController swaps its colour per planet.
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation = Vector3(deg_to_rad(-55), deg_to_rad(-30), 0)
	moon.light_color = Color(0.66, 0.66, 1.0)
	moon.light_energy = 0.55
	moon.shadow_enabled = true
	moon.shadow_opacity = 0.75
	moon.shadow_blur = 1.4
	moon.directional_shadow_max_distance = 60.0
	moon.position = Vector3(0, 12, 0)
	scene_root.add_child(moon)


func _box(parent: Node, n: String, center: Vector3, size: Vector3, mat: Material, collide := true, mesh := true) -> Node3D:
	var holder: Node3D
	if collide:
		var body := StaticBody3D.new()
		body.name = n
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = center
		body.add_to_group("world", true)
		parent.add_child(body)
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		holder = body
	else:
		holder = _node(parent, n, center)
	if mesh and mat != null:
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		var bm := BoxMesh.new()
		bm.size = size
		if mat is ShaderMaterial and mat.shader == preload("res://shaders/sandstone.gdshader"):
			bm.subdivide_width = ceili(size.x)
			bm.subdivide_depth = ceili(size.z)
		bm.material = mat
		mi.mesh = bm
		holder.add_child(mi)
	return holder


func _prop(parent: Node, n: String, key: String, pos: Vector3, ps: float, flip := false, tint := Color.WHITE) -> ForestProp:
	var p := ForestProp.new()
	p.name = n
	p.asset_key = key
	p.pixel_size = ps
	p.flip = flip
	p.tint = tint
	p.position = pos
	parent.add_child(p)
	return p


func _sprite_prop(parent: Node, n: String, tex_path: String, pos: Vector3, ps: float, flip := false, shaded := true, pivot_px := Vector2(-1.0, -1.0)) -> ForestProp:
	var p := ForestProp.new()
	p.name = n
	p.custom_texture = load(tex_path)
	p.custom_pivot_px = pivot_px
	p.smooth_alpha = true
	p.pixel_size = ps
	p.flip = flip
	p.shaded = shaded
	p.position = pos
	parent.add_child(p)
	return p


## Night-world prop (assets/sprites/starlit_night, painted by
## tools/art/paint_kit.py; old layout keys map through NIGHT_KEY). `height_m` is the on-screen height in
## metres; the pivot is the measured ground contact. Visual only, like every
## ForestProp: colliders stay authored separately.
func _painted(parent: Node, n: String, key: String, pos: Vector3, height_m: float, flip := false, sway := 0.0, phase := 0.0) -> ForestProp:
	key = NIGHT_KEY.get(key, key)
	var info := _pivots_for(key)
	var ps := height_m / (float(info.size[1]) * (1.0 / cos(deg_to_rad(45.0))))
	var holder := parent
	var at := pos
	if sway > 0.0:
		holder = _motion_wrap(parent, n, pos, SpriteMotionScript.MotionMode.WIND_SWAY, sway, 1.5, phase)
		at = Vector3.ZERO
	var p := _sprite_prop(holder, "Prop" if sway > 0.0 else n, PAINTED + key + ".png", at, ps, flip, true,
		Vector2(info.pivot[0], info.pivot[1]))
	_night_glow(p, key)
	return p


func _night_glow(p: ForestProp, key: String) -> void:
	if _pivots_for(key).get("glow", false):
		p.glow_texture = load(PAINTED + key + "_glow.png")


## Cyan ore points use the painted crystal outcrop (same on-screen width as
## the old ore_cyan.png at `old_ps`). The node stays named "Prop" (OreNode tints it).
func _cyan_ore_sprite(ore: Node, old_ps: float) -> ForestProp:
	return _ore_sprite(ore, "ore_cyan_crystal", old_ps * 392.0 * 0.9)


## Ore/crystal sprite of a given on-screen width (m); node stays "Prop".
func _ore_sprite(ore: Node, key: String, width_m: float) -> ForestProp:
	var info := _pivots_for(key)
	var p := _sprite_prop(ore, "Prop", PAINTED + key + ".png", Vector3(0, 0, -0.1), width_m / float(info.size[0]),
		false, true, Vector2(info.pivot[0], info.pivot[1]))
	_night_glow(p, key)
	return p


func _motion_wrap(parent: Node, n: String, pos: Vector3, mode: int, amplitude: float, speed: float, phase := 0.0) -> Node3D:
	var m := _node(parent, n, pos)
	m.set_script(SpriteMotionScript)
	m.set("mode", mode)
	m.set("amplitude", amplitude)
	m.set("speed", speed)
	m.set("phase_offset", phase)
	return m


func _omni(parent: Node, n: String, pos: Vector3, color: Color, energy: float, rng: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = n
	l.position = pos
	l.light_color = color
	# Painted-forest pass: daylight scene, so authored night glows are halved.
	l.light_energy = energy * GLOW_SCALE
	l.omni_range = rng
	l.shadow_enabled = shadow
	parent.add_child(l)
	return l


func _shadow(parent: Node, pos: Vector3, rx := 0.85, rz := 0.65) -> void:
	var s := ClickFeedbackScript.make_contact_shadow(rx, rz)
	s.position = pos + Vector3(0.0, 0.025, 0.0)
	parent.add_child(s)


func _decal(parent: Node, n: String, tex_path: String, pos: Vector3, size: Vector2, rot_y_deg := 0.0, additive := false, alpha := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if additive else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 1.0, 1.0, alpha)
	mat.albedo_texture = load(tex_path)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.roughness = 0.95
	mat.render_priority = DECAL_PRIORITY
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(mi)
	return mi


func _label(parent: Node, n: String, text: String, pos: Vector3, color := Color(1, 0.85, 0.55)) -> Label3D:
	var l := Label3D.new()
	l.name = n
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 44
	l.outline_size = 12
	l.pixel_size = 0.0055
	l.modulate = color
	l.no_depth_test = true
	l.render_priority = 5
	parent.add_child(l)
	return l


func _interact(parent: Node, n: String, kind: String, target: String, prompt: String, pos: Vector3, rng := 1.8) -> Interactable:
	var i := Interactable.new()
	i.name = n
	i.kind = kind
	i.target_id = target
	i.prompt = prompt
	i.range_m = rng
	i.position = pos
	parent.add_child(i)
	return i


func _cylinder_body(parent: Node, n: String, pos: Vector3, radius: float, height: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group("world", true)
	parent.add_child(body)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	cs.shape = c
	cs.position.y = height * 0.5
	body.add_child(cs)
	return body


# --- layout ----------------------------------------------------------------

## `a` minus `b` as up to four rectangles (XZ).
static func _rect_minus(a: Rect2, b: Rect2) -> Array:
	var c := a.intersection(b)
	if c.size.x <= 0.0 or c.size.y <= 0.0:
		return [a]
	var out: Array = []
	if c.position.x > a.position.x:
		out.append(Rect2(a.position.x, a.position.y, c.position.x - a.position.x, a.size.y))
	if c.end.x < a.end.x:
		out.append(Rect2(c.end.x, a.position.y, a.end.x - c.end.x, a.size.y))
	if c.position.y > a.position.y:
		out.append(Rect2(c.position.x, a.position.y, c.size.x, c.position.y - a.position.y))
	if c.end.y < a.end.y:
		out.append(Rect2(c.position.x, c.end.y, c.size.x, a.end.y - c.end.y))
	return out


func _ground(level: Node) -> void:
	var ground := _box(level, "Ground", Vector3(0, -0.5, 1.5), Vector3(42, 1, 34), null)
	# Phase 3: the river trench is cut out of the floor collider (one body,
	# several shapes, so checkpoints still resolve to Level/Ground).
	ground.get_node("CollisionShape3D").free()
	var gi := 0
	for r: Rect2 in _rect_minus(Rect2(-21, -15.5, 42, 34), RIVER):
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D" if gi == 0 else "Shape%d" % gi
		var bs := BoxShape3D.new()
		bs.size = Vector3(r.size.x, 1.0, r.size.y)
		cs.shape = bs
		cs.position = Vector3(r.get_center().x, 0.0, r.get_center().y - 1.5)
		ground.add_child(cs)
		gi += 1
	# Visual tiles keep per-object light counts low in the Compatibility renderer.
	var tiles := _node(ground, "Tiles", Vector3(0, 0.5, -1.5))
	# Dark skirt beyond the playable zone so the camera never sees the void.
	var skirt := MeshInstance3D.new()
	skirt.name = "OuterSkirt"
	var sp := PlaneMesh.new()
	sp.size = Vector2(140, 120)
	sp.material = mats.ground
	skirt.mesh = sp
	skirt.position = Vector3(0, -0.53, 1.5)
	tiles.add_child(skirt)
	for ix in 6:
		for iz in 5:
			var tile := Rect2(-21 + ix * 7, -15.5 + iz * 6.8, 7, 6.8)
			var pieces := _rect_minus(tile, RIVER)
			for pi in pieces.size():
				var r: Rect2 = pieces[pi]
				var mi := MeshInstance3D.new()
				mi.name = "Tile_%d_%d" % [ix, iz] if pieces.size() == 1 else "Tile_%d_%d_%d" % [ix, iz, pi]
				var pm := PlaneMesh.new()
				pm.size = r.size
				pm.material = mats.ground
				mi.mesh = pm
				mi.position = Vector3(r.get_center().x, -0.5, r.get_center().y)
				tiles.add_child(mi)
	var paths := _node(level, "Paths", Vector3(0, 0.006, 0))
	for p in [
		["LandingClearing", Vector3(0.5, 0, 9.25), Vector2(17, 6.5)],
		["ForkBand", Vector3(6.25, 0, 4.75), Vector2(26.5, 2.5)],
		["ShortcutTrail", Vector3(-6.5, 0, -1.0), Vector2(2.2, 9.5)],
		["DetourTrail", Vector3(17.75, 0, -1.0), Vector2(2.4, 10.5)],
		["NorthBand", Vector3(5.75, 0, -7.5), Vector2(27.5, 3.4)],
		["VioletClearing", Vector3(0, 0, -9.5), Vector2(13, 5.5)],
	]:
		var mi := MeshInstance3D.new()
		mi.name = p[0]
		var pm := PlaneMesh.new()
		pm.size = p[2]
		pm.material = mats.path
		mi.mesh = pm
		mi.position = p[1]
		paths.add_child(mi)


func _blockers(level: Node) -> void:
	var b := _node(level, "Blockers")
	# Forest walls and the central ridge (colliders unchanged; tops blend into forest_ground shader).
	# Phase 2A: the west forest is split around the brood nest clearing
	# (x -15..-8, z -13..-5), which opens onto the violet clearing.
	# Phase 3: both west blocks are cut around the river glade (z 4.5..12.5);
	# a 1 m wall keeps the glade's west edge.
	_box(b, "WestForest", Vector3(-18.0, 0.7, -5.5), Vector3(6, 1.4, 20), mats.moss)
	_box(b, "WestForestGladeSouth", Vector3(-18.0, 0.7, 15.5), Vector3(6, 1.4, 6), mats.moss)
	_box(b, "WestForestGladeWall", Vector3(-20.5, 0.7, 8.5), Vector3(1, 1.4, 8), mats.moss)
	# Lookout survey: the return-ramp corridor (z 1..3) cuts this block in two.
	_box(b, "WestForestSouth", Vector3(-11.5, 0.7, -2.0), Vector3(7, 1.4, 6.0), mats.moss)
	_box(b, "WestForestSouthLookout", Vector3(-11.5, 0.7, 3.75), Vector3(7, 1.4, 1.5), mats.moss)
	_box(b, "WestForestSouthGlade", Vector3(-11.5, 0.7, 15.5), Vector3(7, 1.4, 6), mats.moss)
	_box(b, "WestForestNorth", Vector3(-11.5, 0.7, -14.25), Vector3(7, 1.4, 2.5), mats.moss)
	# Phase 4A: the quarry road cuts the east wall at z 3.4..6.6.
	_box(b, "EastForest", Vector3(20.25, 0.7, -6.05), Vector3(1.5, 1.4, 18.9), mats.moss)
	_box(b, "EastForestSouth", Vector3(20.25, 0.7, 12.55), Vector3(1.5, 1.4, 11.9), mats.moss)
	_box(b, "NorthForest", Vector3(5.75, 0.7, -14.0), Vector3(27.5, 1.4, 3.0), mats.moss)
	_box(b, "NorthEastRocks", Vector3(13.75, 0.7, -11.0), Vector3(11.5, 1.4, 3.0), mats.rock)
	_box(b, "SouthEastForest", Vector3(14.25, 0.7, 15.75), Vector3(10.5, 1.4, 5.5), mats.moss)
	_box(b, "SouthEdge", Vector3(0.5, 0.7, 18.75), Vector3(17, 1.4, 0.5), null, true, false)
	_box(b, "Ridge", Vector3(3.0, 0.8, -1.0), Vector3(16, 1.6, 9), _sandstone(1.6))


## Invisible guide wall (0.1 m thick, 1.2 m high) whose outer face runs
## exactly from a to b (world XZ); `free` points to the open side. The body
## sits behind the face, so it meets the faces it chamfers without a notch.
func _guide(parent: Node3D, n: String, a: Vector2, b: Vector2, free: Vector2) -> void:
	var back := -free.normalized() * 0.05
	var mid := (a + b) * 0.5 + back
	var d := b - a
	var body := _box(parent, n, Vector3(mid.x, 0.6, mid.y), Vector3(d.length(), 1.2, 0.1), null, true, false)
	body.rotation.y = atan2(-d.y, d.x)


func _pond(level: Node) -> void:
	var pond := _node(level, "Pond", Vector3(13.5, 0, -1.0))
	# Invisible edge collider: the water is scenery, the bank is the boundary.
	_box(pond, "Bank", Vector3(0, 0.6, 0), Vector3(5, 1.2, 10), null)
	# Rover pond passage (fix after the 4B Web QA): the fork band runs 2.45 m
	# wide between the bank (z <= 4.0, x 11..16) and the camp walls (z >= 6.6).
	# Flat faces at the passage mouths stopped a rover arriving off-centre
	# head-on (westbound from the detour-trail mouth into the bank's east face,
	# eastbound hugging the pond into its west face, eastbound hugging the camp
	# into the camp wall's west face). Invisible angled guides chamfer those
	# corners so the rover slides into the passage; the passage itself is not
	# narrowed (guides stay outside z 4.05..6.55 inside x 11..16).
	var guides := _node(pond, "PassageGuides", -pond.position)
	# Faces: bank z 4.0 (x 11..16), camp walls z 6.6 (west face x 9.0), gate z 6.7.
	_guide(guides, "BankNorthEast", Vector2(16.0, 4.0), Vector2(16.9, 3.05), Vector2(1, 1))
	_guide(guides, "BankNorthWest", Vector2(11.0, 4.0), Vector2(10.1, 3.5), Vector2(-0.5, 1))
	_guide(guides, "CampWallSouthWest", Vector2(9.0, 6.6), Vector2(8.2, 7.3), Vector2(-1, -1))
	# The camp gate face (z 6.70) sits 0.1 m behind the camp walls (z 6.60):
	# a rover scraping along the camp caught on those lips at x 12 and x 16.
	# Short ramps over the lips; the gate opening (x 12..16) stays clear except
	# 0.45 m at each end, in front of the gate face.
	_guide(guides, "CampGateLipWest", Vector2(12.0, 6.6), Vector2(12.5, 6.7), Vector2(0.2, -1))
	_guide(guides, "CampGateLipEast", Vector2(16.0, 6.6), Vector2(15.5, 6.7), Vector2(-0.2, -1))
	var water := MeshInstance3D.new()
	water.name = "Water"
	var pm := PlaneMesh.new()
	pm.size = Vector2(4.8, 9.8)
	pm.material = mats.water
	water.mesh = pm
	water.position.y = 0.05
	pond.add_child(water)
	_omni(pond, "PondGlow", Vector3(0, 0.6, 0), Color(0.3, 0.95, 0.9), 0.9, 5.5)
	for i in 4:
		_prop(pond, "EdgeW%d" % i, "set/pond_edge", Vector3(-2.3, 0, -3.8 + i * 2.5), 0.006, i % 2 == 0)
		_prop(pond, "EdgeE%d" % i, "set/pond_edge", Vector3(2.4, 0, -3.6 + i * 2.5), 0.006, i % 2 == 1)
	# Organic curved pond shoreline comes directly from pond_water.gdshader (no rectangular bank strips).
	var shore_idx := 0
	for wr in [
		[Vector3(-0.7, 0.058, -1.8), 1.4],
		[Vector3(0.6, 0.058, 1.3), 1.6],
	]:
		_decal(pond, "WaterRipple%d" % shore_idx, "res://assets/sprites/polish_1b/ship-fx/water_ripple.png", wr[0], Vector2(wr[1], wr[1]), 0.0, true, 0.2)
		shore_idx += 1
	var lily_idx := 0
	for lp in [
		[Vector3(-0.9, 0.06, -2.5), false, 0.0],
		[Vector3(0.8, 0.06, -0.4), true, 1.4],
		[Vector3(-0.6, 0.06, 2.2), false, 2.8],
		[Vector3(0.7, 0.06, 3.6), true, 4.1],
	]:
		var lm := _motion_wrap(pond, "PondLilies%d" % lily_idx, lp[0], SpriteMotionScript.MotionMode.BOB_FLOAT, 0.02, 1.6, lp[2])
		var lprop := _painted(lm, "Prop", "pond_lily_glow", Vector3.ZERO, 0.62, lp[1])
		lprop.cast_shadow = false
		lily_idx += 1
	# Natural shoreline blending (half-submerged mossy rocks, crystal boulders, swaying cattail reeds).
	var sr_idx := 0
	for sr in [
		[Vector3(-2.15, 0.01, -4.45), 0.0030, false],
		[Vector3(2.15, 0.01, -4.35), 0.0030, true],
		[Vector3(-2.15, 0.01, 4.45), 0.0032, true],
		[Vector3(2.10, 0.01, 4.45), 0.0031, false],
		[Vector3(-2.35, 0.01, 0.1), 0.0028, false],
		[Vector3(2.35, 0.01, 0.7), 0.0028, true],
	]:
		var sp := _sprite_prop(pond, "ShoreRock%d" % sr_idx, "res://assets/sprites/starlit_1b/shore_rock_cluster.png", sr[0], sr[1], sr[2], false)
		sp.cast_shadow = false
		sp.walk_through = sr[0].z > 4.0   # Canopy B fix: south-shore dressing borders the ForkBand rover lane
		sr_idx += 1
	var sb_idx := 0
	for sb in [
		[Vector3(-2.45, 0.0, -2.0), 0.0034, false],
		[Vector3(0.45, 0.0, -4.85), 0.0033, true],
		[Vector3(2.45, 0.0, 2.3), 0.0035, true],
		[Vector3(-0.75, 0.0, 4.85), 0.0031, false],
	]:
		var shore_boulder := _sprite_prop(pond, "ShoreBoulder%d" % sb_idx, "res://assets/sprites/starlit_1b/shore_crystal_boulder.png", sb[0], sb[1], sb[2])
		shore_boulder.walk_through = sb[0].z > 4.0   # Canopy B fix: south-shore dressing borders the ForkBand rover lane
		_shadow(pond, sb[0], 0.85, 0.58)
		sb_idx += 1
	var reed_idx := 0
	for rd in [
		[Vector3(-1.35, 0.0, -4.80), 0.0030, false, 0.0],
		[Vector3(1.45, 0.0, -4.75), 0.0029, true, 0.7],
		[Vector3(-1.65, 0.0, 4.80), 0.0031, true, 1.4],
		[Vector3(1.15, 0.0, 4.82), 0.0030, false, 2.1],
		[Vector3(-2.45, 0.0, -3.20), 0.0028, false, 2.8],
		[Vector3(-2.48, 0.0, 1.40), 0.0030, true, 3.5],
		[Vector3(-2.42, 0.0, 3.10), 0.0028, false, 4.2],
		[Vector3(2.45, 0.0, -2.80), 0.0029, true, 4.9],
		[Vector3(2.48, 0.0, -0.50), 0.0031, false, 5.6],
		[Vector3(2.42, 0.0, 3.30), 0.0028, true, 6.2],
	]:
		var rm := _motion_wrap(pond, "ShoreReeds%d" % reed_idx, rd[0], SpriteMotionScript.MotionMode.WIND_SWAY, 0.035, 1.8, rd[3])
		var rp := _sprite_prop(rm, "Prop", "res://assets/sprites/starlit_1b/shore_reeds.png", Vector3.ZERO, rd[1], rd[2], false)
		rp.cast_shadow = false
		reed_idx += 1


func _ship(level: Node) -> void:
	var ship := _node(level, "Ship")
	_box(ship, "Deck", Vector3(0, 0.225, 15.5), Vector3(7, 0.45, 5), mats.deck)
	# Ramp: convex collider + prism mesh rising toward the deck (south).
	var ramp := StaticBody3D.new()
	ramp.name = "Ramp"
	ramp.position = Vector3(0, 0, 12.25)
	ramp.add_to_group("world", true)
	ship.add_child(ramp)
	var rcs := CollisionShape3D.new()
	rcs.name = "CollisionShape3D"
	var cps := ConvexPolygonShape3D.new()
	cps.points = PackedVector3Array([
		Vector3(-1.25, 0, -0.75), Vector3(1.25, 0, -0.75), Vector3(-1.25, 0, 0.75),
		Vector3(1.25, 0, 0.75), Vector3(-1.25, 0.45, 0.75), Vector3(1.25, 0.45, 0.75)])
	rcs.shape = cps
	ramp.add_child(rcs)
	var rmi := MeshInstance3D.new()
	rmi.name = "Mesh"
	var prism := PrismMesh.new()
	prism.left_to_right = 1.0
	prism.size = Vector3(1.5, 0.45, 2.5)
	prism.material = mats.ramp
	rmi.mesh = prism
	rmi.transform = Transform3D(Basis.from_euler(Vector3(0, -PI * 0.5, 0)), Vector3(0, 0.225, 0))
	ramp.add_child(rmi)
	var walls := _node(ship, "Walls")
	_box(walls, "West", Vector3(-3.35, 1.45, 15.5), Vector3(0.3, 2.0, 5), mats.hull)
	_box(walls, "East", Vector3(3.35, 1.45, 15.5), Vector3(0.3, 2.0, 5), mats.hull)
	_box(walls, "NorthLeft", Vector3(-2.375, 1.45, 13.15), Vector3(2.25, 2.0, 0.3), mats.hull)
	_box(walls, "NorthRight", Vector3(2.375, 1.45, 13.15), Vector3(2.25, 2.0, 0.3), mats.hull)
	_box(walls, "SouthLow", Vector3(0, 0.9, 17.85), Vector3(7, 0.9, 0.3), mats.hull)
	_box(walls, "TrimNorthLeft", Vector3(-2.375, 2.2, 12.98), Vector3(2.25, 0.12, 0.05), mats.amber, false)
	_box(walls, "TrimNorthRight", Vector3(2.375, 2.2, 12.98), Vector3(2.25, 0.12, 0.05), mats.amber, false)
	# Roof: visual only, hidden while the explorer is inside.
	var roof := _node(ship, "Roof", Vector3(0, 2.6, 15.5))
	ShipVisual.build_roof_canopy(roof, 7.4, 5.4, 0.55)
	var hull_anchor := _node(ship, "ExteriorVisualRoot", Vector3(0, 0.45, 15.5))
	hull_anchor.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	ShipVisual.add_exterior_hull_details(hull_anchor, 7.0, 5.0, 2.0)
	# Interior volume (roof rule) + wider "on the ship" zone (deck + ramp).
	var interior := Area3D.new()
	interior.name = "Interior"
	interior.set_script(load("res://scripts/forest/ship_interior.gd"))
	interior.position = Vector3(0, 1.5, 15.5)
	interior.monitoring = false
	interior.monitorable = false
	interior.collision_layer = 0
	interior.collision_mask = 0
	ship.add_child(interior)
	var ics := CollisionShape3D.new()
	ics.name = "CollisionShape3D"
	var ib := BoxShape3D.new()
	ib.size = Vector3(6.4, 3.0, 4.4)
	ics.shape = ib
	interior.add_child(ics)
	var zone := CollisionShape3D.new()
	zone.name = "ShipZone"
	var zb := BoxShape3D.new()
	zb.size = Vector3(7.4, 3.0, 7.2)
	zone.shape = zb
	zone.position = Vector3(0, 0, -0.6)
	interior.add_child(zone)
	interior.set("roof_path", NodePath("../Roof"))
	interior.set("zone_path", NodePath("ShipZone"))
	_omni(ship, "CabinLight", Vector3(0, 2.1, 15.6), Color(1.0, 0.72, 0.4), 1.6, 6.5)
	_omni(ship, "RampLight", Vector3(0, 1.3, 11.8), Color(1.0, 0.659, 0.22), 1.65, 5.2)
	# Stations (2.5D HD-2D props + Godot colliders + interaction points + signs).
	var st := _node(ship, "BatteryStation", Vector3(-2.3, 0.45, 13.75))
	var st_vis := _motion_wrap(st, "Visual", Vector3.ZERO, SpriteMotionScript.MotionMode.PULSE_BREATHE, 0.025, 2.2)
	_painted(st_vis, "Prop", "ship_battery_station", Vector3.ZERO, 1.85)
	_shadow(st, Vector3(0, 0, -0.05), 0.90, 0.65)
	_box(st, "Body", Vector3(0, 0.6, -0.1), Vector3(1.3, 1.2, 0.6), null)
	_interact(st, "Use", "station", "battery_station", "Battery station", Vector3(0.1, 0, 0.75), 1.5)
	_label(st, "Sign", "BATTERY STATION", Vector3(0, 2.25, 0))
	var leds := _node(st, "Leds", Vector3(0, 1.85, 0.35))
	for i in 3:
		var led := MeshInstance3D.new()
		led.name = "Led%d" % i
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		led.mesh = sm
		led.position = Vector3(-0.25 + i * 0.25, 0, 0)
		leds.add_child(led)
	var work := _node(st, "PetWork", Vector3(0.75, 0.85, 0.45), Marker3D)
	work.name = "PetWork"
	var locker := _node(ship, "CargoLocker", Vector3(2.3, 0.45, 13.75))
	_painted(locker, "Prop", "ship_cargo_locker", Vector3.ZERO, 1.72)
	_shadow(locker, Vector3(0, 0, -0.05), 0.85, 0.60)
	_box(locker, "Body", Vector3(0, 0.45, -0.05), Vector3(1.2, 0.9, 0.7), null)
	_interact(locker, "Use", "locker", "cargo_locker", "Cargo locker", Vector3(-0.1, 0, 0.75), 1.5)
	_label(locker, "Sign", "CARGO", Vector3(0, 2.65, 0))
	var clone := _node(ship, "CloneBay", Vector3(-2.55, 0.45, 17.25))
	var clone_vis := _motion_wrap(clone, "Visual", Vector3.ZERO, SpriteMotionScript.MotionMode.PULSE_BREATHE, 0.025, 2.2, 1.4)
	_painted(clone_vis, "Prop", "ship_clone_bay", Vector3.ZERO, 2.05)
	_shadow(clone, Vector3.ZERO, 0.80, 0.60)
	_box(clone, "Body", Vector3(0, 1.0, 0), Vector3(0.9, 2.0, 0.7), null)
	_label(clone, "Sign", "CLONE BAY", Vector3(0, 2.7, 0))
	var pad := _node(ship, "PetPad", Vector3(1.9, 0.46, 16.3))
	_painted(pad, "Prop", "ship_pet_pad", Vector3(0, 0.01, 0), 1.10)
	_interact(pad, "Use", "pet_pad", "pet_pad", "Pet pad", Vector3.ZERO, 1.4)
	_label(pad, "Sign", "PET PAD", Vector3(0, 1.9, 0), Color(0.55, 1.0, 0.85))
	# Outside: stepping-stone approach path, warm amber lanterns, and supply crates.
	var stone_mat := _std(Color(0.26, 0.27, 0.34), Color(0.0, 0.0, 0.0), 0.0, 0.92)
	for st_i in [
		[Vector3(-0.35, 0.015, 11.1), Vector3(0.75, 0.03, 0.55), 8.0],
		[Vector3(0.45, 0.015, 10.45), Vector3(0.68, 0.03, 0.52), -12.0],
		[Vector3(-0.15, 0.015, 9.75), Vector3(0.82, 0.03, 0.58), 5.0],
		[Vector3(0.70, 0.015, 9.10), Vector3(0.72, 0.03, 0.50), -9.0],
		[Vector3(1.55, 0.015, 8.65), Vector3(0.78, 0.03, 0.54), 14.0],
		[Vector3(-1.10, 0.015, 10.2), Vector3(0.62, 0.03, 0.48), -6.0],
	]:
		var slab := _box(ship, "StepStone%d" % ship.get_child_count(), st_i[0], st_i[1], stone_mat, false)
		slab.rotation_degrees.y = float(st_i[2])
	for lp_pos in [Vector3(-1.65, 0.0, 11.65), Vector3(1.65, 0.0, 11.55), Vector3(2.45, 0.0, 9.15)]:
		_painted(ship, "RampLantern%d" % ship.get_child_count(), "marker_lamp", lp_pos, 1.05)
		_shadow(ship, lp_pos, 0.38, 0.28)
		_omni(ship, "RampLanternGlow%d" % ship.get_child_count(), lp_pos + Vector3(0.0, 0.72, 0.0), Color(1.0, 0.66, 0.24), 1.35, 4.4)
	_prop(ship, "CrateW", "forest/drop_crate", Vector3(-5.2, 0, 13.6), 0.0031)
	_shadow(ship, Vector3(-5.2, 0, 13.6), 0.60, 0.45)
	_prop(ship, "CrateE", "forest/drop_crate", Vector3(5.0, 0, 14.4), 0.0031, true)
	_shadow(ship, Vector3(5.0, 0, 14.4), 0.60, 0.45)
	_cylinder_body(ship, "CrateWBody", Vector3(-5.2, 0, 13.6), 0.5, 0.7)
	_cylinder_body(ship, "CrateEBody", Vector3(5.0, 0, 14.4), 0.5, 0.7)


func _shortcut(level: Node) -> void:
	var sc := _node(level, "Shortcut")
	var gate := _node(sc, "Gate", Vector3(-6.5, 0, -1.0))
	gate.set_script(load("res://scripts/forest/shortcut_gate.gd"))
	var blocker := _box(gate, "Blocker", Vector3(0, 1.25, 0), Vector3(3.2, 2.5, 0.6), null)
	blocker.name = "Blocker"
	_painted(gate, "Closed", "plant_fins", Vector3.ZERO, 2.25)
	var open_art := _painted(gate, "Open", "rock_basalt_low", Vector3(-1.25, 0, 0), 0.45)
	open_art.visible = false
	for side in [-1, 1]:
		_painted(gate, "Crescent%d" % side, "tree_crescent_b", Vector3(side * 1.35, 0, 0), 2.6, side < 0)
	var ml := _omni(gate, "MarkerLight", Vector3(0, 2.4, 0.4), Color(0.35, 1.0, 0.78), 2.0, 5.5)
	ml.visible = false
	var marker := MeshInstance3D.new()
	marker.name = "Marker"
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	sm.material = mats.mint
	marker.mesh = sm
	marker.position = Vector3(0, 3.0, 0.3)
	marker.visible = false
	gate.add_child(marker)
	# Exit-side lever: opens the gate from the clearing so the route is never a trap.
	var lever := _interact(sc, "Lever", "gate_lever", "shortcut_gate", "Pull vine lever", Vector3(-7.4, 0, -2.6), 1.5)
	_box(lever, "Post", Vector3(0, 0.45, 0), Vector3(0.18, 0.9, 0.18), mats.lever, false)
	var knob := _box(lever, "Knob", Vector3(0, 0.95, 0), Vector3(0.28, 0.12, 0.28), mats.mint, false)
	knob.name = "Knob"
	# Landmarks: mint glow at the left branch.
	var sc_mush := _motion_wrap(sc, "MintMushrooms", Vector3(-4.6, 0, 4.2),
		SpriteMotionScript.MotionMode.WIND_SWAY, 0.04, 1.8, 0.4)
	_sprite_prop(sc_mush, "Prop", "res://assets/sprites/starlit_1b/prop_glow_mushrooms.png", Vector3.ZERO, 0.0026, false, false)
	_omni(sc, "MintGlow", Vector3(-4.6, 0.8, 4.2), Color(0.35, 1.0, 0.82), 1.35, 4.2)
	# Counts only once you are past the gate (north half of the corridor).
	var zone := _node(sc, "RouteShortcut", Vector3(-6.5, 0, -3.5))
	zone.set_meta("route", "shortcut")
	zone.set_meta("size", Vector3(3.0, 4.0, 4.0))


func _detour(level: Node) -> void:
	var d := _node(level, "Detour")
	for t in [["ThornsSouth", Vector3(17.75, 0, 1.5), Vector3(3.5, 1, 2.4)],
			["ThornsMid", Vector3(17.75, 0, -3.3), Vector3(3.5, 1, 2.4)],
			["ThornsNorth", Vector3(13.2, 0, -7.5), Vector3(2.4, 1, 4.0)]]:
		var tp := _node(d, t[0], t[1])
		tp.set_script(load("res://scripts/forest/thorn_patch.gd"))
		tp.set("size", t[2])
		tp.add_to_group("thorns", true)
	var marker := _prop(d, "RockMarker", "forest/rock", Vector3(2.6, 0, 4.2), 0.0045)
	marker.walk_through = true   # Canopy B fix: sits on the ForkBand lane the rover (1.6 m wide) drives
	_shadow(d, Vector3(2.6, 0, 4.2), 0.65, 0.45)
	_painted(d, "LanternEntry", "marker_lamp", Vector3(15.4, 0, 5.6), 1.25)
	_shadow(d, Vector3(15.4, 0, 5.6), 0.42, 0.32)
	_omni(d, "LanternEntryLight", Vector3(15.4, 1.3, 5.6), Color(1.0, 0.659, 0.22), 1.05, 3.8)
	_painted(d, "LanternNorth", "marker_lamp", Vector3(19.0, 0, -8.8), 1.25, true)
	_shadow(d, Vector3(19.0, 0, -8.8), 0.42, 0.32)
	_omni(d, "LanternNorthLight", Vector3(19.0, 1.3, -8.8), Color(1.0, 0.659, 0.22), 0.95, 3.8)
	var zone := _node(d, "RouteDetour", Vector3(17.75, 0, -1.0))
	zone.set_meta("route", "detour")
	zone.set_meta("size", Vector3(3.5, 4.0, 10.0))


func _ores(level: Node) -> void:
	var ores := _node(level, "Ores")
	for o in [["cyan_landing_a", "ore_cyan", Vector3(-5.6, 0, 8.6)],
			["cyan_landing_b", "ore_cyan", Vector3(6.4, 0, 9.2)],
			["cyan_detour_a", "ore_cyan", Vector3(18.6, 0, -0.9)],
			["violet_field_a", "ore_violet", Vector3(-1.6, 0, -10.2)],
			["violet_field_b", "ore_violet", Vector3(1.8, 0, -10.6)]]:
		var n := OreNode.new()
		n.name = o[0]
		n.target_id = o[0]
		n.item_id = o[1]
		n.kind = "ore"
		n.needs_facing = true
		n.range_m = 1.8
		n.position = o[2]
		n.add_to_group("ore_nodes", true)
		ores.add_child(n)
		var violet: bool = o[1] == "ore_violet"
		if violet:
			_ore_sprite(n, "ore_violet_spikes", 1.05)
		else:
			_cyan_ore_sprite(n, 0.0025)
		_shadow(n, Vector3(0, 0, -0.1), 0.65, 0.45)
		_omni(n, "Glow", Vector3(0, 0.7, 0.2), Color(0.75, 0.4, 1.0) if violet else Color(0.3, 1.0, 0.9), 1.3 if violet else 0.9, 3.5)
		_cylinder_body(n, "Body", Vector3(0, 0, -0.1), 0.48, 1.3)


func _decor(level: Node) -> void:
	var d := _node(level, "Decor")
	# Break up the straight front lip of the ridge and the landing-side walls.
	# The dressing sits on the blocked side of each existing collider.
	var edge := _node(d, "ForestEdge")
	for point in [Vector3(-4.4, 1.6, 3.1), Vector3(-1.5, 1.6, 3.25),
			Vector3(2.3, 1.6, 3.0), Vector3(5.7, 1.6, 3.3), Vector3(9.1, 1.6, 2.8),
			Vector3(-8.4, 1.4, 14.2),
			Vector3(9.7, 1.4, 15.4)]:
		var index := edge.get_child_count()
		_sprite_prop(edge, "Fern%d" % index, "res://assets/sprites/starlit_1b/prop_alien_ferns.png",
			point, 0.005 + (index % 3) * 0.0006, index % 2 == 0)
	for point in [Vector3(-3.3, 0.1, 3.5), Vector3(0.5, 0.1, 3.45),
			Vector3(4.4, 0.1, 3.5), Vector3(8.2, 0.1, 3.4)]:
		# Canopy B fix: rim dressing on the blocked side of the existing ridge collider; a footprint would only crowd the 1.6 m rover lane beside it.
		var rim_rock := _prop(edge, "Rock%d" % edge.get_child_count(), "forest/rock", point, 0.007)
		rim_rock.walk_through = true
	var i := 0
	for z in [-13.4, -9.0, -4.4, -1.0, 3.0, 7.0, 11.0, 15.0]:
		_prop(d, "TreeW%d" % i, "set/canopy_tree", Vector3(-10.0, 1.4, z), 0.012, i % 2 == 0)
		_shadow(d, Vector3(-10.0, 1.4, z), 1.1, 0.75)
		i += 1
	for x in [-6.0, -1.0, 4.0, 9.0, 14.0, 18.5]:
		_prop(d, "TreeN%d" % i, "set/canopy_tree", Vector3(x, 1.4, -14.2), 0.012, i % 2 == 1)
		_shadow(d, Vector3(x, 1.4, -14.2), 1.1, 0.75)
		i += 1
	for p in [Vector3(-1.5, 1.6, -3.0), Vector3(3.0, 1.6, 0.8), Vector3(7.5, 1.6, -3.2)]:
		_prop(d, "TreeRidge%d" % i, "set/canopy_tree", p, 0.011, i % 2 == 0)
		_shadow(d, p, 1.0, 0.7)
		i += 1
	# 2C: keep canopies off the camp yard (z < 13) and its camera view.
	for p in [Vector3(12.5, 1.4, 17.2), Vector3(17.0, 1.4, 16.6), Vector3(11.5, 1.4, 16.0)]:
		_prop(d, "TreeSE%d" % i, "set/canopy_tree", p, 0.011, i % 2 == 1)
		_shadow(d, p, 1.0, 0.7)
		i += 1
	for f in [Vector3(-7.6, 0, 6.5), Vector3(-7.4, 0, 12.2), Vector3(8.4, 0, 7.0), Vector3(-7.7, 0, -6.4),
			Vector3(-4.6, 0, -5.9), Vector3(10.6, 0, -9.0), Vector3(-6.8, 0, -11.6), Vector3(7.5, 0, -11.8)]:
		_prop(d, "Fern%d" % i, "forest/fern", f, 0.0037, i % 2 == 0)
		i += 1
	for r in [Vector3(-7.8, 0, 2.6), Vector3(-4.8, 0, -4.6), Vector3(19.0, 0, 3.6), Vector3(16.3, 0, -5.2)]:
		_prop(d, "Rock%d" % i, "forest/rock", r, 0.004, i % 2 == 1)
		_shadow(d, r, 0.6, 0.42)
		i += 1
	_prop(d, "Stump", "forest/fungal_stump", Vector3(-3.6, 0, -11.8), 0.0041)
	_shadow(d, Vector3(-3.6, 0, -11.8), 0.55, 0.4)
	for mp in [
		[Vector3(4.6, 0, -11.4), false, 0.0],
		[Vector3(10.6, 0, -4.5), true, 0.9],
		[Vector3(10.7, 0, 2.2), false, 1.8],
		[Vector3(16.2, 0, -4.8), true, 2.7],
		[Vector3(16.3, 0, 2.4), false, 3.6],
		[Vector3(-7.8, 0, 9.5), true, 4.5],
	]:
		var mm := _motion_wrap(d, "GlowMushrooms%d" % i, mp[0], SpriteMotionScript.MotionMode.WIND_SWAY, 0.04, 1.8, mp[2])
		_sprite_prop(mm, "Prop", "res://assets/sprites/starlit_1b/prop_glow_mushrooms.png", Vector3.ZERO, 0.0025, mp[1], false)
		i += 1
	_omni(d, "MushroomsFieldGlow", Vector3(4.6, 0.7, -11.4), Color(0.4, 1.0, 0.85), 0.8, 3.0)
	_painted(d, "LanternW", "marker_lamp", Vector3(-6.8, 0, 11.8), 1.25)
	_shadow(d, Vector3(-6.8, 0, 11.8), 0.42, 0.32)
	_painted(d, "LanternE", "marker_lamp", Vector3(7.6, 0, 11.6), 1.25, true)
	_shadow(d, Vector3(7.6, 0, 11.6), 0.42, 0.32)
	_omni(d, "LanternWLight", Vector3(-6.8, 1.3, 11.8), Color(1.0, 0.659, 0.22), 1.15, 4.5)
	_omni(d, "LanternELight", Vector3(7.6, 1.3, 11.6), Color(1.0, 0.659, 0.22), 1.15, 4.5)
	# Lush perimeter & archway gnarled trees (8)
	var tree_idx := 0
	for gt in [
		[Vector3(-8.8, 1.4, 0.2), 0.010, false, 0.0],
		[Vector3(-4.2, 1.6, 0.4), 0.0095, true, 0.8],
		[Vector3(-9.5, 1.4, -7.5), 0.011, false, 1.6],
		[Vector3(-3.5, 1.4, -13.6), 0.0105, true, 2.4],
		[Vector3(6.5, 1.4, -13.6), 0.011, false, 3.2],
		[Vector3(15.5, 1.4, -12.8), 0.010, true, 4.0],
		[Vector3(-6.8, 0.0, 16.8), 0.009, false, 4.8],
		[Vector3(6.8, 0.0, 16.8), 0.009, true, 5.6],
	]:
		var tm := _motion_wrap(d, "GnarledTree%d" % tree_idx, gt[0], SpriteMotionScript.MotionMode.WIND_SWAY, 0.025, 1.4, gt[3])
		_sprite_prop(tm, "Prop", "res://assets/sprites/starlit_1b/prop_gnarled_tree.png", Vector3.ZERO, gt[1], gt[2])
		_shadow(d, gt[0], 1.15, 0.80)
		tree_idx += 1
	# Dense purple & teal alien ferns along border seams & roots (16)
	var fern_idx := 0
	for af in [
		[Vector3(-7.8, 0.0, 14.5), 1.05, false, 0.0],
		[Vector3(-7.8, 0.0, 10.2), 0.90, true, 0.4],
		[Vector3(-7.8, 0.0, 6.2), 1.15, false, 0.8],
		[Vector3(-7.8, 0.0, 2.2), 0.85, true, 1.2],
		[Vector3(-7.8, 0.0, -5.2), 1.10, false, 1.6],
		[Vector3(-7.8, 0.0, -9.8), 1.20, true, 2.0],
		[Vector3(-5.5, 0.0, -12.3), 0.95, false, 2.4],
		[Vector3(-1.2, 0.0, -12.3), 1.15, true, 2.8],
		[Vector3(3.2, 0.0, -12.3), 0.85, false, 3.2],
		[Vector3(7.6, 0.0, -12.3), 1.25, true, 3.6],
		[Vector3(-4.8, 0.0, -5.6), 0.80, false, 4.0],
		[Vector3(-4.7, 0.0, 2.8), 1.00, true, 4.4],
		[Vector3(2.4, 0.0, 4.3), 0.90, false, 4.8],
		[Vector3(8.8, 0.0, 6.8), 1.15, true, 5.2],
		[Vector3(19.1, 0.0, 3.8), 0.80, false, 5.6],
		[Vector3(19.1, 0.0, -6.2), 1.05, true, 6.0],
	]:
		var fm := _motion_wrap(d, "AlienFern%d" % fern_idx, af[0], SpriteMotionScript.MotionMode.WIND_SWAY, 0.045, 1.9, af[3])
		_sprite_prop(fm, "Prop", "res://assets/sprites/starlit_1b/prop_alien_ferns.png", Vector3.ZERO, 0.0024 * af[1], af[2])
		fern_idx += 1
	# Camp lanterns + stepping rocks along trail from ship ramp to shortcut & pond (4)
	var camp_idx := 0
	for cl in [
		[Vector3(-1.6, 0.0, 10.6), false],
		[Vector3(-2.8, 0.0, 5.6), true],
		[Vector3(-5.2, 0.0, 1.6), false],
		[Vector3(11.8, 0.0, 5.0), true],
	]:
		_painted(d, "CampLantern%d" % camp_idx, "marker_lamp", cl[0], 1.15, cl[1])
		_shadow(d, cl[0], 0.38, 0.28)
		_omni(d, "CampLanternLight%d" % camp_idx, cl[0] + Vector3(0.0, 0.85, 0.0), Color(1.0, 0.659, 0.22), 1.15, 4.8)
		camp_idx += 1
	var spores := _node(d, "ForestSpores", Vector3(0.0, 1.2, -2.0))
	spores.set_script(load("res://scripts/forest/forest_spores.gd"))
	_polish_forest_edges(d)
	_phase4d_depth(d)


func _mist_patch(parent: Node, n: String, pos: Vector3, size: Vector2, col := Color(0.18, 0.36, 0.50, 0.22), tint_col := Color(0.32, 0.76, 0.80, 0.16)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/ground_mist.gdshader")
	sm.set_shader_parameter("mist_color", col)
	sm.set_shader_parameter("mist_tint", tint_col)
	sm.render_priority = FLOOR_PRIORITY + 2
	mi.material_override = sm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _light_ray(parent: Node, n: String, pos: Vector3, size: Vector2, rot_y_deg := -18.0, col := Color(0.35, 0.68, 0.96, 0.14)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/canopy_light.gdshader")
	sm.set_shader_parameter("ray_color", col)
	sm.render_priority = FLOOR_PRIORITY + 3
	mi.material_override = sm
	mi.position = pos
	mi.rotation_degrees = Vector3(-16.0, rot_y_deg, -18.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _phase4d_depth(d: Node) -> void:
	# Giant Alien Trees with Occlusion Fade (player can walk behind trunks cleanly)
	var giant_trees := [
		["GiantTreeWestTrail", "tree_giant_a", Vector3(-4.6, 0.0, 6.2), 4.8, false],
		["GiantTreeEastTrail", "tree_giant_b", Vector3(4.8, 0.0, 2.0), 5.0, true],
		["GiantTreePondNorth", "tree_giant_a", Vector3(2.8, 0.0, -11.6), 5.2, false],
		["GiantTreeCampWest", "tree_giant_b", Vector3(-9.2, 0.0, -4.4), 4.9, true],
	]
	for gt in giant_trees:
		var fp := _painted(d, gt[0], gt[1], gt[2], gt[3], gt[4])
		fp.occlude_fade = true
		fp.occlude_min_alpha = 0.30
		_shadow(d, gt[2], 1.55, 1.05)
	# Giant ground roots anchoring forest edges
	for gr in [
		["GiantRootA", Vector3(-7.4, 0.0, 8.2), 2.1, false],
		["GiantRootB", Vector3(8.4, 0.0, 7.6), 2.2, true],
		["GiantRootC", Vector3(-2.6, 0.0, -11.8), 2.3, false],
		["GiantRootD", Vector3(14.8, 0.0, -8.8), 2.0, true],
	]:
		_painted(d, gr[0], "giant_root", gr[1], gr[2], gr[3])
	# Ground-level twilight mist layers
	_mist_patch(d, "MistClearing", Vector3(-0.5, 0.14, 7.2), Vector2(11.0, 6.5))
	_mist_patch(d, "MistPond", Vector3(4.5, 0.16, -6.0), Vector2(12.0, 8.0), Color(0.14, 0.42, 0.48, 0.24), Color(0.32, 0.88, 0.78, 0.18))
	_mist_patch(d, "MistShortcut", Vector3(-6.2, 0.15, -3.5), Vector2(6.5, 8.0), Color(0.22, 0.24, 0.46, 0.22), Color(0.55, 0.35, 0.78, 0.15))
	# Diagonal canopy moonlight rays
	_light_ray(d, "CanopyRayClearing", Vector3(-1.4, 3.6, 8.0), Vector2(3.8, 7.2), -14.0, Color(0.45, 0.72, 1.0, 0.13))
	_light_ray(d, "CanopyRayPond", Vector3(5.2, 3.8, -6.2), Vector2(4.4, 7.5), 16.0, Color(0.32, 0.86, 0.82, 0.12))
	_light_ray(d, "CanopyRayCamp", Vector3(-11.5, 3.6, -2.5), Vector2(3.8, 7.0), -18.0, Color(0.68, 0.48, 0.96, 0.10))


func _polish_forest_edges(d: Node) -> void:
	# Erase rectangular wall seams (Ridge, SouthEastForest, WestForest, NorthForest) using painted root walls, boulders & low flora.
	var roots_tex := "res://assets/sprites/polish_1b/forest/forest_edge_roots.png"
	var tall_tex := "res://assets/sprites/polish_1b/forest/rock_tall.png"
	var flat_tex := "res://assets/sprites/polish_1b/forest/rock_flat.png"
	var fern_tex := "res://assets/sprites/polish_1b/forest/fern.png"
	var grass_tex := "res://assets/sprites/polish_1b/forest/grass.png"
	var tree_hang_tex := "res://assets/sprites/polish_1b/forest/tree_hanging.png"
	var tree_blue_tex := "res://assets/sprites/polish_1b/forest/tree_blue.png"
	var mush_tex := "res://assets/sprites/polish_1b/forest/mushrooms.png"

	var p_roots := Vector2(169.0, 289.0)
	var p_tall := Vector2(175.0, 282.0)
	var p_flat := Vector2(177.0, 252.0)
	var p_fern := Vector2(175.0, 264.0)
	var p_grass := Vector2(168.0, 255.0)
	var p_mush := Vector2(177.0, 270.0)
	var p_tree_b := Vector2(176.0, 308.0)
	var p_tree_h := Vector2(177.0, 304.0)

	var idx := 0
	# Central Ridge south face (z = +3.52, x = -4.2..10.4), East face (x = 10.95), West face (x = -4.95).
	for x in [-4.2, -2.5, -0.8, 0.9, 2.6, 4.3, 6.0, 7.7, 9.4, 10.5]:
		_sprite_prop(d, "RidgeRootS%d" % idx, roots_tex, Vector3(x, 0.0, 3.52), 0.0068, idx % 2 == 1, true, p_roots)
		idx += 1
	for z in [-4.5, -2.4, -0.3, 1.8]:
		_sprite_prop(d, "RidgeRootE%d" % idx, roots_tex, Vector3(10.95, 0.0, z), 0.0068, idx % 2 == 0, true, p_roots)
		_sprite_prop(d, "RidgeTopRootE%d" % idx, roots_tex, Vector3(10.55, 1.48, z), 0.0072, idx % 2 == 1, true, p_roots)
		_sprite_prop(d, "RidgeRootW%d" % idx, roots_tex, Vector3(-4.95, 0.0, z), 0.0066, idx % 2 == 1, true, p_roots)
		_sprite_prop(d, "RidgeTopRootW%d" % idx, roots_tex, Vector3(-4.55, 1.48, z), 0.0070, idx % 2 == 0, true, p_roots)
		idx += 1
	# Break vertical east/west box wall edges on Ridge, SouthEastForest, EastForest & WestForest.
	for z in [-4.8, -3.5, -2.2, -0.9, 0.4, 1.7, 2.9]:
		_sprite_prop(d, "RidgeRimE%d" % idx, tall_tex if idx % 2 == 0 else flat_tex, Vector3(10.55, 1.45, z), 0.0062, idx % 2 == 1, true, p_tall if idx % 2 == 0 else p_flat)
		_sprite_prop(d, "RidgeRimBaseE%d" % idx, fern_tex if idx % 2 == 0 else grass_tex, Vector3(11.02, 0.0, z), 0.0048, idx % 2 == 0, true, p_fern if idx % 2 == 0 else p_grass)
		idx += 1
	# SouthEastForest NW corner (9.0, 13.0) + north face (z = 13.04) + west face (x = 9.02).
	for x in [9.8, 11.4, 13.0, 14.6, 16.4, 18.2]:
		_sprite_prop(d, "SERootN%d" % idx, roots_tex, Vector3(x, 0.0, 13.04), 0.0065, idx % 2 == 1, true, p_roots)
		idx += 1
	for z in [13.1, 13.8, 14.5, 15.2, 15.9, 16.6, 17.3, 18.0]:
		_sprite_prop(d, "SERootW%d" % idx, roots_tex, Vector3(9.04, 0.0, z), 0.0066, idx % 2 == 0, true, p_roots)
		_sprite_prop(d, "SERimW%d" % idx, flat_tex if idx % 2 == 0 else fern_tex, Vector3(9.35, 1.32, z), 0.0052, idx % 2 == 1, true, p_flat if idx % 2 == 0 else p_fern)
		idx += 1
	# WestForest east edge (x = -8.04) & EastForest west edge (x = 19.35) upper + lower stitching.
	for z in [-11.5, -9.5, -7.2, -4.8, 2.2, 4.8, 7.6, 10.4, 13.2, 16.0]:
		_sprite_prop(d, "WRootE%d" % idx, roots_tex, Vector3(-8.04, 0.0, z), 0.0064, idx % 2 == 0, true, p_roots)
		_sprite_prop(d, "WRimE%d" % idx, flat_tex if idx % 2 == 0 else grass_tex, Vector3(-8.35, 1.32, z), 0.0052, idx % 2 == 1, true, p_flat if idx % 2 == 0 else p_grass)
		idx += 1
	for z in [-8.5, -6.2, -3.8, -1.4, 1.0, 3.4, 5.6]:
		_sprite_prop(d, "ERootW%d" % idx, roots_tex, Vector3(19.45, 0.0, z), 0.0064, idx % 2 == 1, true, p_roots)
		_sprite_prop(d, "ERimW%d" % idx, fern_tex if idx % 2 == 0 else tall_tex, Vector3(19.65, 1.32, z), 0.0054, idx % 2 == 0, true, p_fern if idx % 2 == 0 else p_tall)
		idx += 1
	for x in [-7.0, -5.2, -3.4, -1.6, 0.2, 2.0, 3.8, 5.6, 7.4]:
		_sprite_prop(d, "NRootS%d" % idx, roots_tex, Vector3(x, 0.0, -12.48), 0.0064, idx % 2 == 1, true, p_roots)
		idx += 1
	for x in [8.8, 10.6, 12.4, 14.2, 16.0, 17.8]:
		_sprite_prop(d, "NERootS%d" % idx, roots_tex, Vector3(x, 0.0, -9.48), 0.0064, idx % 2 == 0, true, p_roots)
		idx += 1
	# Corner anchor boulders (tall + flat) rounding every 90-degree blocker corner.
	for rc in [
		[tall_tex, Vector3(-4.95, 0.0, 3.55), 0.0072, false, p_tall],
		[tall_tex, Vector3(10.85, 0.0, 3.55), 0.0072, true, p_tall],
		[tall_tex, Vector3(10.85, 0.0, -5.35), 0.0068, false, p_tall],
		[tall_tex, Vector3(-4.95, 0.0, -5.35), 0.0068, true, p_tall],
		[tall_tex, Vector3(9.12, 0.0, 6.12), 0.0070, false, p_tall],
		[flat_tex, Vector3(8.55, 0.0, 6.15), 0.0052, true, p_flat],
		[flat_tex, Vector3(10.15, 0.0, 3.75), 0.0050, false, p_flat],
		[flat_tex, Vector3(-5.10, 0.0, 3.75), 0.0050, true, p_flat],
		[tall_tex, Vector3(8.2, 0.0, -9.45), 0.0068, false, p_tall],
		[flat_tex, Vector3(-7.95, 0.0, 18.2), 0.0052, true, p_flat],
		[flat_tex, Vector3(8.4, 0.0, 18.2), 0.0052, false, p_flat],
	]:
		var corner := _sprite_prop(d, "CornerRock%d" % idx, rc[0], rc[1], rc[2], rc[3], true, rc[4])
		corner.walk_through = true   # Canopy B fix: visual rounding of wall corners; the walls block, these sit on trail lanes
		_shadow(d, rc[1], 0.85, 0.58)
		idx += 1
	# Extra painterly trees & hanging boughs along Ridge crest and forest edges.
	for tr in [
		[tree_hang_tex, Vector3(-2.6, 1.6, 2.1), 0.011, false, p_tree_h],
		[tree_blue_tex, Vector3(1.5, 1.6, 2.3), 0.0105, true, p_tree_b],
		[tree_hang_tex, Vector3(6.2, 1.6, 2.2), 0.011, false, p_tree_h],
		[tree_blue_tex, Vector3(9.4, 1.6, 1.8), 0.010, true, p_tree_b],
		[tree_hang_tex, Vector3(10.0, 1.55, -2.8), 0.0105, false, p_tree_h],
		[tree_blue_tex, Vector3(10.1, 1.55, -0.4), 0.010, true, p_tree_b],
		[tree_hang_tex, Vector3(-4.1, 1.55, -1.6), 0.0105, true, p_tree_h],
		[tree_hang_tex, Vector3(10.4, 1.4, 17.4), 0.0105, false, p_tree_h],
		[tree_blue_tex, Vector3(14.5, 1.4, 17.4), 0.0105, true, p_tree_b],
		[tree_hang_tex, Vector3(9.8, 1.38, 17.8), 0.0105, true, p_tree_h],
		[tree_blue_tex, Vector3(9.8, 1.38, 15.2), 0.010, false, p_tree_b],
		[tree_blue_tex, Vector3(19.9, 1.38, 2.2), 0.0105, false, p_tree_b],
		[tree_hang_tex, Vector3(19.9, 1.38, -4.2), 0.0105, true, p_tree_h],
	]:
		var tm := _motion_wrap(d, "EdgeTree%d" % idx, tr[1], SpriteMotionScript.MotionMode.WIND_SWAY, 0.022, 1.35, float(idx) * 0.7)
		_sprite_prop(tm, "Prop", tr[0], Vector3.ZERO, tr[2], tr[3], true, tr[4])
		_shadow(d, tr[1], 1.15, 0.78)
		idx += 1
	# Soft low flora (grass, fern, mushrooms) stitching floors to cliffs and SouthEdge behind the ship.
	for fl in [
		[grass_tex, Vector3(-4.0, 0.0, 3.68), 0.0044, false, p_grass],
		[fern_tex, Vector3(-1.4, 0.0, 3.68), 0.0046, true, p_fern],
		[grass_tex, Vector3(1.4, 0.0, 3.68), 0.0042, false, p_grass],
		[mush_tex, Vector3(4.0, 0.0, 3.68), 0.0042, false, p_mush],
		[fern_tex, Vector3(7.0, 0.0, 3.68), 0.0046, true, p_fern],
		[grass_tex, Vector3(9.6, 0.0, 3.68), 0.0044, false, p_grass],
		[grass_tex, Vector3(9.2, 0.0, 6.22), 0.0045, true, p_grass],
		[fern_tex, Vector3(11.6, 0.0, 6.20), 0.0045, false, p_fern],
		[grass_tex, Vector3(14.2, 0.0, 6.20), 0.0045, true, p_grass],
		[mush_tex, Vector3(10.6, 0.0, 1.2), 0.0040, false, p_mush],
		[grass_tex, Vector3(10.6, 0.0, -2.5), 0.0042, true, p_grass],
		[grass_tex, Vector3(-5.2, 0.0, 18.2), 0.0044, false, p_grass],
		[fern_tex, Vector3(-2.6, 0.0, 18.2), 0.0044, true, p_fern],
		[fern_tex, Vector3(2.8, 0.0, 18.2), 0.0044, false, p_fern],
		[grass_tex, Vector3(5.6, 0.0, 18.2), 0.0044, true, p_grass],
	]:
		var fm := _motion_wrap(d, "EdgeFlora%d" % idx, fl[1], SpriteMotionScript.MotionMode.WIND_SWAY, 0.035, 1.7, float(idx) * 0.5)
		_sprite_prop(fm, "Prop", fl[0], Vector3.ZERO, fl[2], fl[3], true, fl[4])
		idx += 1
	# Subtle painted stepping stones guiding the paths without touching navigation colliders.
	for st in [
		[Vector3(0.0, 0.015, 10.3), Vector2(1.45, 1.25), 0.0],
		[Vector3(-0.3, 0.015, 6.8), Vector2(1.5, 1.3), 18.0],
		[Vector3(6.2, 0.015, 4.8), Vector2(1.5, 1.3), -12.0],
		[Vector3(11.2, 0.015, 4.8), Vector2(1.5, 1.3), 8.0],
		[Vector3(-6.4, 0.015, -5.2), Vector2(1.4, 1.2), 5.0],
	]:
		_decal(d, "StepStone%d" % idx, "res://assets/sprites/polish_1b/forest/stepping_stones.png", st[0], st[1], st[2], false, 0.92)
		idx += 1


## Phase 2A layout: brood nest clearing west of the violet clearing and the
## incubator on the ship. New things are simple shapes under "Visual" nodes,
## separate from colliders, interaction points and markers.
const NEST_RECT := Rect2(-15.0, -13.0, 7.0, 8.0)   # x, z, width, depth


func _phase2a(level: Node) -> void:
	# Drop decor that stood on top of the removed wall section (y > 0.5).
	var decor := level.get_node_or_null("Decor")
	var removed := 0
	if decor:
		for n in decor.get_children():
			if n is Node3D:
				var gp := (n as Node3D).position
				if NEST_RECT.has_point(Vector2(gp.x, gp.z)) and gp.y > 0.5:
					decor.remove_child(n)
					n.free()
					removed += 1
	print("phase2a: removed %d decor nodes from the nest clearing" % removed)
	var nest := _node(level, "Nest", Vector3(-11.5, 0, -9.0))
	var path := MeshInstance3D.new()
	path.name = "NestFloor"
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.6, 7.6)
	pm.material = mats.path
	path.mesh = pm
	path.position = Vector3(0, 0.006, 0)
	nest.add_child(path)
	var vis := _node(nest, "Visual")
	var ring := MeshInstance3D.new()
	ring.name = "NestRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 1.0
	tm.outer_radius = 1.6
	# Night pass: chitin rim (violet-black) and spines instead of twigs.
	tm.material = _std(Color(0.2, 0.13, 0.26), Color(0.55, 0.15, 0.3), 0.25)
	ring.mesh = tm
	ring.scale = Vector3(1, 0.45, 1)
	ring.position = Vector3(0, 0.12, 0)
	vis.add_child(ring)
	for i in 10:
		var twig := MeshInstance3D.new()
		twig.name = "Twig%d" % i
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.07
		cm.height = 0.9
		cm.material = _std(Color(0.33, 0.22, 0.42))
		twig.mesh = cm
		var a := TAU * i / 10.0
		twig.position = Vector3(cos(a) * 1.35, 0.35, sin(a) * 1.35)
		twig.rotation = Vector3(sin(a) * 0.6, 0, -cos(a) * 0.6)
		vis.add_child(twig)
	# Tangled magenta-violet bioluminescent vines & glowing crystal eggs bordering the Brood Nest.
	for nv in [
		[Vector3(-2.3, 0, -1.6), 2.1, false],
		[Vector3(2.2, 0, -1.5), 2.0, true],
		[Vector3(-2.6, 0, 0.4), 1.9, true],
		[Vector3(2.5, 0, 0.5), 2.0, false],
		[Vector3(0.0, 0, -2.4), 2.2, false],
	]:
		_painted(vis, "NestVines%d" % vis.get_child_count(), "nest_vines", nv[0], nv[1], nv[2])
	for ne in [
		["nest_egg", Vector3(-1.7, 0, -0.9), 1.05, false],
		["nest_egg", Vector3(1.8, 0, -0.8), 1.15, true],
		["nest_egg_cyan", Vector3(1.5, 0, 1.1), 0.95, false],
		["nest_egg", Vector3(-1.6, 0, 1.0), 0.92, true],
	]:
		_painted(vis, "NestEgg%d" % vis.get_child_count(), ne[0], ne[1], ne[2], ne[3])
	_omni(vis, "NestGlow", Vector3(0, 0.9, 0), Color(0.84, 0.25, 0.90), 1.6, 6.5)
	_label(nest, "Sign", "BROOD NEST", Vector3(0, 2.6, 0), Color(0.95, 0.55, 0.92))
	_node(nest, "BossSpawn", Vector3(0, 0, -0.6), Marker3D)
	_node(nest, "DropPoint", Vector3(0.4, 0, 0.9), Marker3D)
	var zone := _node(nest, "RouteNest", Vector3.ZERO)
	zone.set_meta("route", "nest")
	zone.set_meta("size", Vector3(7.0, 4.0, 8.0))
	# Incubator on the ship, between the clone bay and the pet pad (semi-pixel cyan glass capsule + floor cables).
	var ship := level.get_node("Ship")
	var inc := _node(ship, "Incubator", Vector3(0.3, 0.45, 17.25))
	var iv := _node(inc, "Visual")
	_painted(iv, "IncubatorArt", "ship_incubator", Vector3.ZERO, 1.48)
	_shadow(iv, Vector3.ZERO, 0.65, 0.48)
	_omni(iv, "Glow", Vector3(0, 0.95, 0.25), Color(0.36, 0.95, 0.84), 1.15, 3.2)
	# Cutaway ship workbench & floor power cables connecting stations.
	var bench := _node(ship, "Workbench", Vector3(-1.25, 0.45, 13.78))
	_painted(bench, "Prop", "ship_workbench", Vector3.ZERO, 1.15)
	_omni(bench, "WarmLamp", Vector3(0, 1.1, 0.3), Color(1.0, 0.65, 0.25), 0.85, 3.2)
	var cable_mat := _std(Color(0.14, 0.14, 0.19), Color(0.22, 0.42, 0.48), 0.18, 0.7)
	for cb in [
		[Vector3(-0.9, 0.46, 15.45), Vector3(0.08, 0.02, 3.4)],
		[Vector3(-0.3, 0.46, 17.05), Vector3(1.3, 0.02, 0.08)],
		[Vector3(1.1, 0.46, 16.75), Vector3(1.5, 0.02, 0.08)],
	]:
		_box(ship, "FloorCable%d" % ship.get_child_count(), cb[0], cb[1], cable_mat, false)
	_box(inc, "Body", Vector3(0, 0.55, 0), Vector3(0.9, 1.1, 0.8), null)
	_interact(inc, "Use", "incubator", "incubator", "Incubator", Vector3(0, 0, -0.5), 1.2)
	_label(inc, "Sign", "INCUBATOR", Vector3(0, 1.75, 0), Color(0.55, 0.98, 0.92))
	_node(inc, "EmberBed", Vector3(0.75, 0.55, -0.35), Marker3D)


# --- Phase 2B: Star Map console + temporary Spore moon zone -----------------------

func _phase2b(level: Node) -> void:
	# Cockpit console against the west hull, between the battery station and the
	# clone bay (clear of the walkways the 1B/2A routes use).
	var ship := level.get_node("Ship")
	var cp := _node(ship, "Cockpit", Vector3(-2.95, 0.45, 15.6))
	var cv := _node(cp, "Visual")
	var base := MeshInstance3D.new()
	base.name = "Base"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.9, 0.8)
	bm.material = mats.hull
	base.mesh = bm
	base.position.y = 0.45
	cv.add_child(base)
	var screen := MeshInstance3D.new()
	screen.name = "Screen"
	var sm := BoxMesh.new()
	sm.size = Vector3(0.06, 0.5, 0.7)
	sm.material = _std(Color(0.15, 0.5, 0.8), Color(0.3, 0.8, 1.0), 1.6)
	screen.mesh = sm
	screen.position = Vector3(0.12, 1.1, 0)
	screen.rotation_degrees = Vector3(0, 0, -20)
	cv.add_child(screen)
	for i in 2:
		var dot := MeshInstance3D.new()
		dot.name = "Planet%d" % i
		var dm := SphereMesh.new()
		dm.radius = 0.07
		dm.height = 0.14
		dm.material = _std(Color(0.4, 1.0, 0.8) if i == 0 else Color(0.9, 0.95, 0.4),
			Color(0.4, 1.0, 0.8) if i == 0 else Color(0.9, 0.95, 0.4), 2.0)
		dot.mesh = dm
		dot.position = Vector3(0.2, 1.15, -0.15 + i * 0.3)
		cv.add_child(dot)
	_omni(cv, "Glow", Vector3(0.5, 1.2, 0), Color(0.4, 0.8, 1.0), 0.6, 2.0)
	_box(cp, "Body", Vector3(0, 0.5, 0), Vector3(0.5, 1.0, 0.8), null)
	_interact(cp, "Use", "star_map", "star_map", "Star Map", Vector3(0.6, 0, 0), 1.1)
	_label(cp, "Sign", "STAR MAP", Vector3(0, 1.85, 0), Color(0.55, 0.85, 1.0))
	_spore_moon()


func _spore_moon() -> void:
	# Root-level so the forest navmesh (parsed from Level) never includes it.
	var moon := _node(scene_root, "SporeMoon")
	moon.visible = false
	moon.process_mode = Node.PROCESS_MODE_DISABLED
	var g := ShaderMaterial.new()
	g.shader = load("res://shaders/forest_ground.gdshader")
	# Night pass: grey-violet dust, faint spore-green veins.
	g.set_shader_parameter("soil_color", Color(0.3, 0.27, 0.33))
	g.set_shader_parameter("moss_color", Color(0.22, 0.2, 0.26))
	g.set_shader_parameter("accent_glow", Color(0.35, 0.45, 0.12))
	var vis := _node(moon, "Visual")
	for p in [["Skirt", Vector3(0, -0.52, 1.5), Vector2(140, 120)], ["Floor", Vector3(0, 0.004, 2.0), Vector2(28, 33)]]:
		var mi := MeshInstance3D.new()
		mi.name = p[0]
		var pm := PlaneMesh.new()
		pm.size = p[2]
		pm.material = g
		mi.mesh = pm
		mi.position = p[1]
		vis.add_child(mi)
	var trail := MeshInstance3D.new()
	trail.name = "Trail"
	var tm := PlaneMesh.new()
	tm.size = Vector2(3.0, 18.0)
	tm.material = mats.path
	trail.mesh = tm
	trail.position = Vector3(0, 0.008, 2.5)
	vis.add_child(trail)
	var spores := Node3D.new()
	spores.name = "Haze"
	spores.set_script(load("res://scripts/forest/forest_spores.gd"))
	spores.set("emission_box_extents", Vector3(12.0, 1.8, 11.0))
	spores.set("particle_amount", 60)
	spores.set("spore_color_a", Color(0.95, 0.9, 0.35, 0.8))
	spores.set("spore_color_b", Color(0.75, 1.0, 0.45, 0.7))
	spores.position = Vector3(0, 1.0, 1.0)
	vis.add_child(spores)
	# Spore vents and spore veils: visual only (no colliders), off the trail.
	var fi := 0
	for fp in [Vector3(-9.5, 0, 8.5), Vector3(9.0, 0, 9.5), Vector3(-10.0, 0, -5.5), Vector3(10.2, 0, -6.0),
			Vector3(-4.5, 0, -7.2), Vector3(4.8, 0, 6.8), Vector3(-7.5, 0, 2.5), Vector3(9.5, 0, 2.0)]:
		var f := _node(vis, "Fungus%d" % fi, fp)
		if fi % 2 == 0:
			_painted(f, "Vent", "spore_vent", Vector3.ZERO, 2.0 + 0.4 * (fi % 3))
		else:
			_painted(f, "Veil", "spore_veil", Vector3.ZERO, 2.4, fi % 3 == 0, 0.03, float(fi))
		fi += 1
	_omni(vis, "HazeGlowN", Vector3(0, 2.5, -4.0), Color(0.95, 0.85, 0.35), 0.45, 10.0)
	_omni(vis, "HazeGlowS", Vector3(0, 2.5, 7.0), Color(0.75, 0.95, 0.45), 0.35, 9.0)
	_label(moon, "Sign", "SPORE MOON · SPORE HAZE", Vector3(3.2, 2.2, 9.5), Color(0.95, 0.9, 0.45))
	# Zone edges (x -12..12, z -8.5..18.75) and a few rocks to walk around.
	var b := _node(moon, "Blockers")
	var rock := _std(Color(0.34, 0.31, 0.38), Color(0, 0, 0), 0.0, 1.0)
	_box(b, "West", Vector3(-13.5, 0.7, 5.0), Vector3(3, 1.4, 28), rock)
	_box(b, "East", Vector3(13.5, 0.7, 5.0), Vector3(3, 1.4, 28), rock)
	_box(b, "North", Vector3(0, 0.7, -10.0), Vector3(30, 1.4, 3), rock)
	_box(b, "SouthEdge", Vector3(0, 0.7, 18.75), Vector3(24, 1.4, 0.5), null, true, false)
	# The forest river trench is cut out of the shared ground; cover it here.
	_box(b, "RiverCover", Vector3(RIVER.get_center().x, -0.5, RIVER.get_center().y), Vector3(RIVER.size.x, 1.0, RIVER.size.y), null, true, false)
	_box(b, "RockW", Vector3(-6.0, 0.6, 4.5), Vector3(2.0, 1.2, 1.6), rock)
	_box(b, "RockE", Vector3(6.5, 0.7, 1.0), Vector3(2.4, 1.4, 2.0), rock)
	_box(b, "RockN", Vector3(-2.8, 0.5, -3.5), Vector3(1.6, 1.0, 1.4), rock)
	# Local resource: spore crystals (cyan ore sprite, tinted; placeholder art).
	var ores := _node(moon, "Ores")
	for o in [["spore_a", Vector3(-7.5, 0, -2.0)], ["spore_b", Vector3(6.5, 0, -4.5)], ["spore_c", Vector3(1.5, 0, -6.5)]]:
		var n := OreNode.new()
		n.name = o[0]
		n.target_id = o[0]
		n.item_id = "ore_spore"
		n.ore_label = "spore crystal"
		n.tint = Color.WHITE
		n.kind = "ore"
		n.needs_facing = true
		n.range_m = 1.8
		n.position = o[1]
		n.add_to_group("ore_nodes", true)
		ores.add_child(n)
		_ore_sprite(n, "spore_crystal", 1.0)
		_shadow(n, Vector3(0, 0, -0.1), 0.65, 0.45)
		_omni(n, "Glow", Vector3(0, 0.7, 0.2), Color(0.85, 1.0, 0.45), 1.0, 3.5)
		_cylinder_body(n, "Body", Vector3(0, 0, -0.1), 0.48, 1.3)


# --- Phase 3: forest route (river glade) ---------------------------------------

func _forest_route(level: Node) -> void:
	# Decor that stood in the carved glade (inside the old west blocks or on
	# their east face) goes; the glade gets its own.
	var decor := level.get_node_or_null("Decor")
	var removed := 0
	if decor:
		for n in decor.get_children():
			if n is Node3D:
				var p := (n as Node3D).position
				if Rect2(-20.6, 4.2, 13.2, 8.6).has_point(Vector2(p.x, p.z)):
					decor.remove_child(n)
					n.free()
					removed += 1
	print("forest_route: removed %d decor nodes from the glade" % removed)
	var route := _node(level, "ForestRoute")
	var vis := _node(route, "Visual")
	# Trail from the landing into the glade.
	for t in [["TrailEast", Vector3(-9.5, 0.007, 8.5), Vector2(3.0, 7.6)], ["TrailWest", Vector3(-15.0, 0.007, 10.2), Vector2(3.0, 4.4)]]:
		var tr := MeshInstance3D.new()
		tr.name = t[0]
		var tm := PlaneMesh.new()
		tm.size = t[2]
		tm.material = mats.path
		tr.mesh = tm
		tr.position = t[1]
		vis.add_child(tr)
	# River: bed collider below the surface, water visual (pond shader).
	var c := RIVER.get_center()
	_box(route, "RiverBed", Vector3(c.x, RIVER_BED_TOP - 0.25, c.y), Vector3(RIVER.size.x, 0.5, RIVER.size.y), mats.river_bed)
	# Straight-banked river surface. Drawn before other transparents so the
	# swimming explorer's sprite stays on top (the pond shader writes no depth).
	# Painted pass: jade river shader in world space (seamless over the
	# West/East chunk split), same priority -1 as before.
	var wmat: Material = mats.river
	var water := MeshInstance3D.new()
	water.name = "Water"
	var wm := PlaneMesh.new()
	wm.size = RIVER.size
	wm.material = wmat
	water.mesh = wm
	water.position = Vector3(c.x, WATER_Y, c.y)
	vis.add_child(water)
	var ri := 0
	for z in [5.6, 7.4, 9.3, 11.2]:
		_decal(vis, "Ripple%d" % ri, "res://assets/sprites/polish_1b/ship-fx/water_ripple.png", Vector3(c.x + (0.4 if ri % 2 == 0 else -0.4), WATER_Y + 0.02, z), Vector2(1.6, 1.6), 0.0, true, 0.18)
		ri += 1
	# Painted glade dressing. Camera pitch is 45 deg, so anything h metres
	# tall at depth z covers the view of the ground up to z - h behind it.
	# Tall trees stand only where that shadow lands on blockers: north of the
	# ramp corridor (behind the route) and deep on the south block (z - base
	# - h >= 11.1, the line the 1.4 m wall already hides). Banks, ladder,
	# deck, spring, fruit and signs keep a clear view.
	_painted_glade(vis, c)
	_omni(vis, "FruitGlow", Vector3(-9.4, 1.4, 8.5), Color(1.0, 0.7, 0.4), 1.2, 6.0)
	_omni(vis, "SpringGlow", Vector3(-14.9, 1.2, 10.8), Color(0.45, 0.9, 1.0), 1.1, 5.5)
	var zone := _node(route, "WaterZone", Vector3(c.x, 0, c.y))
	zone.set_meta("rect", RIVER)
	_label(route, "RiverSign", "RIVER · swim across", Vector3(c.x, 1.2, RIVER.end.y - 0.6), Color(0.6, 0.9, 1.0))
	# Lookout cliff with a ladder on its east face and the craft camp on top.
	var cc := CLIFF.get_center()
	var cliff := _box(route, "Cliff", Vector3(cc.x, CLIFF_TOP * 0.5, cc.y), Vector3(CLIFF.size.x, CLIFF_TOP, CLIFF.size.y), _sandstone(CLIFF_TOP))
	var top := MeshInstance3D.new()
	top.name = "DeckTop"
	var tpm := PlaneMesh.new()
	tpm.size = CLIFF.size
	tpm.material = mats.path
	top.mesh = tpm
	top.position = Vector3(0, CLIFF_TOP * 0.5 + 0.006, 0)
	cliff.add_child(top)
	# Invisible rails keep the explorer on the deck (the ladder is used with E).
	var rails := _node(route, "DeckRails")
	var ry := CLIFF_TOP + 0.5
	# No north rail: the survey ridge continues north at deck height.
	_box(rails, "South", Vector3(cc.x, ry, CLIFF.end.y - 0.1), Vector3(CLIFF.size.x, 1.0, 0.2), null, true, false)
	_box(rails, "West", Vector3(CLIFF.position.x + 0.1, ry, cc.y), Vector3(0.2, 1.0, CLIFF.size.y), null, true, false)
	# The east rail is closed too: the climb moves the explorer along a fixed
	# path (no collision), so the ladder needs no opening to walk off through.
	_box(rails, "East", Vector3(CLIFF.end.x - 0.1, ry, cc.y), Vector3(0.2, 1.0, CLIFF.size.y), null, true, false)
	_box(vis, "RailBar", Vector3(cc.x, CLIFF_TOP + 0.45, CLIFF.end.y - 0.1), Vector3(CLIFF.size.x, 0.07, 0.07), mats.wood, false)
	# Wooden fence posts on the deck (visual; the invisible rails collide).
	var fence := _node(route, "DeckFence")
	var fi := 0
	for fp in [Vector3(-19.85, 0, 7.9), Vector3(-18.95, 0, 7.9), Vector3(-18.05, 0, 7.9), Vector3(-17.15, 0, 7.9),
			Vector3(-16.62, 0, 7.9), Vector3(-19.88, 0, 6.9), Vector3(-19.88, 0, 5.8), Vector3(-16.62, 0, 5.75), Vector3(-16.62, 0, 6.85)]:
		_box(fence, "Post%d" % fi, Vector3(fp.x, CLIFF_TOP + 0.3, fp.z), Vector3(0.12, 0.6, 0.12), mats.wood, false)
		fi += 1
	_box(fence, "RailWest", Vector3(-19.88, CLIFF_TOP + 0.45, 6.4), Vector3(0.07, 0.07, 3.0), mats.wood, false)
	_box(fence, "RailEastSouth", Vector3(-16.62, CLIFF_TOP + 0.45, 7.38), Vector3(0.07, 0.07, 1.05), mats.wood, false)
	_painted(fence, "GrassBackL", "grass_tuft", Vector3(-19.6, CLIFF_TOP, 4.75), 0.35)
	# Survey checkpoint antenna at the back corner of the deck (behind the camp).
	_painted(fence, "Antenna", "survey_antenna", Vector3(-19.7, CLIFF_TOP, 5.0), 1.9)
	for cap_at in [Vector3(-16.62, 0, 5.75), Vector3(-16.62, 0, 6.85)]:
		_box(fence, "LadderCap", Vector3(cap_at.x, CLIFF_TOP + 0.64, cap_at.z), Vector3(0.16, 0.08, 0.16), mats.wood_light, false)
	var ladder := _node(route, "Ladder", Vector3(CLIFF.end.x + 0.07, 0, LADDER_Z))
	var lv := _node(ladder, "Visual")
	for side in [-0.34, 0.34]:
		_box(lv, "Rail", Vector3(0, CLIFF_TOP * 0.5 + 0.1, side), Vector3(0.12, CLIFF_TOP + 0.2, 0.09), mats.wood, false)
	for rung in range(1, 8):
		_box(lv, "Rung%d" % rung, Vector3(0, rung * 0.3, 0), Vector3(0.09, 0.075, 0.7), mats.wood_light, false)
	# Metal cleats where the rails hook over the lip (reads as the climb point).
	for side in [-0.34, 0.34]:
		_box(lv, "Cleat", Vector3(-0.12, CLIFF_TOP + 0.05, side), Vector3(0.3, 0.1, 0.13), mats.hull, false)
	var foot := Vector3(CLIFF.end.x + 0.55, 0.0, LADDER_Z)
	var top_pt := Vector3(CLIFF.end.x - 0.75, CLIFF_TOP, LADDER_Z)
	_interact(route, "LadderFoot", "route_ladder", "route_ladder_foot", "Climb up", foot, 1.0)
	_interact(route, "LadderTop", "route_ladder", "route_ladder_top", "Climb down", top_pt, 1.0)
	_node(route, "ClimbFoot", foot, Marker3D)
	_node(route, "ClimbLip", Vector3(foot.x, CLIFF_TOP + 0.02, LADDER_Z), Marker3D)
	_node(route, "ClimbTop", top_pt, Marker3D)
	_label(route, "LadderSign", "LADDER", Vector3(foot.x + 0.3, 3.0, LADDER_Z), Color(1.0, 0.85, 0.55))
	var camp := _node(route, "Camp", Vector3(-18.7, CLIFF_TOP, 5.7))
	_prop(camp, "Crate", "forest/drop_crate", Vector3.ZERO, 0.0026)
	_painted(camp, "Lantern", "marker_lamp", Vector3(-0.9, 0, 1.4), 1.1)
	_omni(camp, "Glow", Vector3(0.2, 1.0, 0.6), Color(1.0, 0.7, 0.35), 0.9, 4.0)
	_interact(camp, "Use", "route_camp", "route_camp", "Lookout camp", Vector3(0.5, 0, 0.75), 1.5)
	_label(camp, "Sign", "LOOKOUT CAMP", Vector3(0, 1.6, 0), Color(1.0, 0.75, 0.45))
	# Resource points: stable IDs match tuning route.sources.
	for f in [["route_fruit_a", Vector3(-9.6, 0, 10.7)], ["route_fruit_b", Vector3(-9.6, 0, 6.3)]]:
		var bush := _node(route, f[0].capitalize().replace(" ", ""), f[1])
		var bv := _node(bush, "Visual")
		_painted(bv, "Fern", "food_stalk", Vector3(0, 0, -0.05), 0.75, f[0].ends_with("b"))
		for k in 3:
			var fruit := MeshInstance3D.new()
			fruit.name = "Fruit%d" % k
			var sm := SphereMesh.new()
			sm.radius = 0.12
			sm.height = 0.26
			# Membrane spore sac: translucent amber, lit from inside.
			var sac := _std(Color(1.0, 0.62, 0.35, 0.82), Color(1.0, 0.55, 0.22), 0.9, 0.35)
			sac.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.material = sac
			fruit.mesh = sm
			fruit.position = Vector3(-0.2 + k * 0.2, 0.45 + 0.08 * (k % 2), 0.15)
			bv.add_child(fruit)
		_interact(bush, "Use", "route_fruit", f[0], "Pick forest fruit", Vector3.ZERO, 1.5)
	var spring := _node(route, "Spring", Vector3(-14.9, 0, 11.3))
	var sv := _node(spring, "Visual")
	var pool := MeshInstance3D.new()
	pool.name = "Pool"
	var pcm := CylinderMesh.new()
	pcm.top_radius = 0.55
	pcm.bottom_radius = 0.55
	pcm.height = 0.04
	pcm.material = mats.water
	pool.mesh = pcm
	pool.position.y = 0.03
	sv.add_child(pool)
	_painted(sv, "Rocks", "spring_stones", Vector3(0, 0, -0.5), 0.5)
	_interact(spring, "Use", "route_water", "route_spring", "Fill a flask", Vector3.ZERO, 1.5)
	_label(spring, "Sign", "SPRING", Vector3(0, 1.1, 0), Color(0.55, 0.95, 1.0))
	# Safe reload points (nearest one is used for an unsafe checkpoint).
	var safe := _node(route, "SafePoints")
	for sp in [["EastBank", Vector3(-10.2, 0, 8.5)], ["WestBank", Vector3(-14.9, 0, 9.4)],
			["LadderBase", Vector3(-15.4, 0, LADDER_Z)], ["Deck", Vector3(-18.0, CLIFF_TOP, 6.8)]]:
		_node(safe, sp[0], sp[1], Marker3D)
	_label(route, "GladeSign", "RIVER GLADE · fruit · spring · lookout", Vector3(-8.6, 2.0, 12.0), Color(0.8, 1.0, 0.75))

	_store_river_chunks(route)
	_store_lookout_chunk(route, "LookoutFoot", ["Ladder", "LadderFoot", "LadderSign"])
	_store_lookout_chunk(route, "LookoutDeck", ["DeckRails", "LadderTop", "Camp", "DeckFence"])


## River Glade + Lookout painted dressing (visual only, no colliders).
## Every entry is [key, position, height m, flip]. See the 45 deg rule in
## _forest_route: tall things only where what they hide is already hidden.
func _painted_glade(vis: Node3D, river_c: Vector2) -> void:
	var dress := _node(vis, "Dressing")
	# Sandy banks along both shores (world-space path shader: no seams).
	var bank := _bank_material()
	for b in [["BankWest", RIVER.position.x - 0.5], ["BankEast", RIVER.end.x + 0.5]]:
		var bm := MeshInstance3D.new()
		bm.name = b[0]
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.3, RIVER.size.y - 0.2)
		pm.material = bank
		bm.mesh = pm
		bm.position = Vector3(b[1], 0.004, river_c.y)
		dress.add_child(bm)
	var di := 0
	for e in [
		# North backdrop on WestForestSouth (behind the ramp corridor).
		# Capped at z + 3.6: the nest clearing starts at z -5 behind this block.
		["pine_tall", Vector3(-14.4, 1.4, -0.7), 2.9, false],
		["oak_amber", Vector3(-11.6, 1.4, -1.0), 2.6, false],
		["pine_small", Vector3(-9.2, 1.4, -0.3), 3.0, true],
		["bush_round", Vector3(-13.0, 1.4, -3.4), 0.7, true],
		["bush_round", Vector3(-9.9, 1.4, -3.6), 0.7, false],
		["bush_round", Vector3(-12.6, 1.4, 0.55), 0.85, false],
		["bush_round", Vector3(-10.3, 1.4, 0.6), 0.75, true],
		# Low strip between the corridor and the glade (no height to hide the ramp).
		["grass_tuft", Vector3(-14.3, 1.4, 4.25), 0.35, false],
		["fern_clump", Vector3(-12.2, 1.4, 4.2), 0.5, true],
		["grass_tall", Vector3(-9.0, 1.4, 4.2), 0.42, false],
		# Glade north edge (ground level, behind the route from the camera).
		["lantern_plant", Vector3(-14.7, 0, 4.85), 1.0, false],
		["fern_clump", Vector3(-9.0, 0, 4.95), 0.6, false],
		["boulder_mossy", Vector3(-12.65, -0.05, 4.9), 0.75, true],
		["grass_tall", Vector3(-10.7, 0, 5.0), 0.4, true],
		# Cliff foot and the west floor (off the trail, clear of the ladder).
		["boulder_pair", Vector3(-19.3, 0, 8.55), 0.9, false],
		["fern_clump", Vector3(-17.5, 0, 8.45), 0.55, true],
		["bush_round", Vector3(-19.4, 0, 10.9), 0.85, true],
		["lantern_plant", Vector3(-18.1, 0, 11.7), 0.95, true],
		["grass_tall", Vector3(-17.1, 0, 10.2), 0.42, false],
		["clover_patch", Vector3(-19.5, 0, 9.7), 0.3, false],
		# East bank floor (low cover only: fruit bushes stay readable).
		["clover_patch", Vector3(-8.5, 0, 7.7), 0.3, true],
		["grass_tuft", Vector3(-10.6, 0, 12.0), 0.32, false],
		["grass_tuft", Vector3(-8.4, 0, 9.6), 0.3, true],
		# Crisp shoreline rocks, glowing reeds & floating lilies clarifying walk-bank vs swim-water!
		["boulder_mossy", Vector3(-9.15, 0.0, 6.2), 0.58, false],
		["boulder_mossy", Vector3(-9.15, 0.0, 10.7), 0.55, true],
		["boulder_mossy", Vector3(-13.85, 0.0, 6.4), 0.60, true],
		["boulder_mossy", Vector3(-13.85, 0.0, 10.6), 0.58, false],
		["wetland_reed_glow", Vector3(-9.2, 0.0, 7.2), 0.92, false],
		["wetland_reed_glow", Vector3(-9.25, 0.0, 9.9), 0.88, true],
		["wetland_reed_glow", Vector3(-13.75, 0.0, 7.5), 0.90, true],
		["wetland_reed_glow", Vector3(-13.75, 0.0, 9.7), 0.86, false],
		["pond_lily_glow", Vector3(-10.6, 0.06, 7.1), 0.58, false],
		["pond_lily_glow", Vector3(-12.2, 0.06, 9.4), 0.62, true],
		["pond_lily_glow", Vector3(-11.1, 0.06, 10.9), 0.56, false],
		# West glade wall top: bushes only (a tree here would hide the camp).
		["bush_round", Vector3(-20.6, 1.4, 11.6), 0.8, false],
		# South block: tall trees deep enough to hide nothing new.
		["pine_tall", Vector3(-19.0, 1.4, 17.7), 4.4, false],
		["pine_small", Vector3(-16.3, 1.4, 16.6), 3.0, true],
		["oak_amber", Vector3(-13.0, 1.4, 17.6), 4.0, false],
		["pine_small", Vector3(-10.1, 1.4, 16.4), 2.9, false],
		["bush_round", Vector3(-14.8, 1.4, 14.3), 0.85, true],
		["bush_round", Vector3(-19.8, 1.4, 14.2), 0.8, false],
		["fern_clump", Vector3(-17.2, 1.4, 13.8), 0.55, false],
		["grass_tall", Vector3(-11.5, 1.4, 13.5), 0.42, true],
		["lantern_plant", Vector3(-8.9, 1.4, 14.0), 0.9, false],
	]:
		var key: String = e[0]
		var tall: bool = key.begins_with("pine") or key.begins_with("oak")
		var sway := 0.02 if tall else (0.035 if key.begins_with("grass") or key.begins_with("fern") else 0.0)
		_painted(dress, "%s%d" % [key.to_pascal_case(), di], key, e[1], e[2], e[3], sway, float(di) * 0.6)
		if tall or key.begins_with("boulder") or key == "bush_round":
			_shadow(dress, e[1], 0.5 * e[2] if not tall else 1.0, 0.35 * e[2] if not tall else 0.7)
		di += 1


## Alien relay camp (scenes/world/forest_camp.tscn at (14, 0, 9) is kept as
## the gameplay scene: colliders, Use points, signs). Painted shell art goes
## in Decor so it hides with the forest on travel; positions follow the
## camp scene's nodes (Generator -3,0,1 / Trader 0,0,2 / Cache 3,0,1 / walls
## and gate at z -2).
func _camp_art(level: Node) -> void:
	var camp := _node(level.get_node("Decor"), "CampArt", Vector3(14.0, 0.0, 9.0))
	# Nomad Micro-Camp: patchwork glowing dome tent, crackling campfire, hooded trader + trade bubble, generator & crates.
	_painted(camp, "DomeTent", "camp_dome_tent", Vector3(1.65, 0, 0.1), 2.35)
	_shadow(camp, Vector3(1.65, 0, 0.1), 1.6, 1.05)
	_painted(camp, "Campfire", "camp_campfire", Vector3(-0.35, 0, 0.75), 0.92)
	_shadow(camp, Vector3(-0.35, 0, 0.75), 0.65, 0.45)
	_omni(camp, "CampfireGlow", Vector3(-0.35, 0.85, 0.75), Color(1.0, 0.62, 0.22), 2.1, 6.8)
	_painted(camp, "Generator", "alien_generator", Vector3(-3.0, 0, 1.0), 1.65)
	_shadow(camp, Vector3(-3.0, 0, 1.0), 0.85, 0.58)
	_painted(camp, "Trader", "alien_trader", Vector3(0.0, 0, 2.0), 2.15)
	_shadow(camp, Vector3(0.0, 0, 2.0), 0.65, 0.45)
	_painted(camp, "Cache", "alien_cache", Vector3(3.0, 0, 1.0), 1.15)
	_shadow(camp, Vector3(3.0, 0, 1.0), 0.85, 0.55)
	_painted(camp, "WallWest", "alien_wall", Vector3(-3.5, 0, -1.75), 0.95)
	_painted(camp, "WallEast", "alien_wall", Vector3(3.5, 0, -1.75), 0.95, true)
	_omni(camp, "GeneratorGlow", Vector3(-3.0, 1.2, 1.4), Color(0.35, 0.95, 1.0), 1.1, 4.0)
	_omni(camp, "CacheGlow", Vector3(3.0, 0.6, 1.5), Color(1.0, 0.65, 0.25), 0.85, 3.5)
	# Separated purple thorny brood-egg cluster on the east rock border (distinct from camp hearth/tent).
	for nv in [
		[Vector3(4.5, -GROUND_SINK, -0.8), 2.15, false],
		[Vector3(5.3, -GROUND_SINK, 0.8), 2.35, true],
		[Vector3(4.7, -GROUND_SINK, 2.4), 2.05, false],
	]:
		_painted(camp, "CampNestVines%d" % camp.get_child_count(), "nest_vines", nv[0], nv[1], nv[2])
	for ne in [
		["nest_egg", Vector3(4.4, -GROUND_SINK, 0.1), 1.08, false],
		["nest_egg", Vector3(5.1, -GROUND_SINK, 1.5), 1.02, true],
		["nest_egg_cyan", Vector3(4.6, -GROUND_SINK, 2.7), 0.94, false],
	]:
		_painted(camp, "CampNestEgg%d" % camp.get_child_count(), ne[0], ne[1], ne[2], ne[3])
	_omni(camp, "CampNestGlow", Vector3(4.8, 1.0, 1.1), Color(0.86, 0.26, 0.94), 1.75, 5.8)


## Landing, Rover Bay and the glade edges: the night-forest decor sprites
## (alien trees, ferns, roots, mushrooms, rocks) inside PAINT_ZONE are
## repainted in place with the painted-forest set. Node names, motion
## wrappers and contact shadows stay; only the sprite changes. Trees that
## stand on open ground are capped so they hide at most MAX_OPEN_TREE_M of
## the floor behind them (45 deg camera).
const PAINT_ZONE := Rect2(-22.0, -17.0, 44.0, 37.0)   # whole forest map
const MAX_OPEN_TREE_M := 3.0
## Trees on blockers hide the floor behind the block too; keep them short
## enough not to cover the clearings north of the walls.
const MAX_BLOCK_TREE_M := 3.2
const REPAINT := {
	"set/canopy_tree": ["tree_crescent_a", 4.6],
	"forest/fern": ["plant_cups", 0.6],
	"forest/rock": ["rock_basalt_tall", 0.75],
	"forest/fungal_stump": ["plant_fins", 0.8],
	"prop_gnarled_tree.png": ["tree_crescent_b", 4.2],
	"prop_alien_ferns.png": ["plant_fins", 0.8],
	"prop_glow_mushrooms.png": ["plant_cups", 0.7],
	"tree_blue.png": ["tree_crescent_a", 4.4],
	"tree_hanging.png": ["tree_crescent_b", 4.0],
	"forest_edge_roots.png": ["plant_fins", 0.9],
	"rock_tall.png": ["rock_basalt_tall", 0.95],
	"rock_flat.png": ["rock_basalt_low", 0.6],
	"fern.png": ["plant_cups", 0.6],
	"grass.png": ["plant_fibers", 0.45],
	"mushrooms.png": ["plant_cups", 0.6],
	"set/pond_edge": ["plant_fibers", 0.4],
	"shore_rock_cluster.png": ["rock_basalt_low", 0.5],
	"shore_crystal_boulder.png": ["rock_basalt_tall", 0.8],
	"shore_reeds.png": ["plant_cups", 0.7],
	"prop_hanging_vines.png": ["plant_fibers", 0.6],
	# Amber guide lights (ship, ladder, camps, ramps).
	"set/route_lantern": ["marker_lamp", 1.3],
	"prop_camp_lantern.png": ["marker_lamp", 1.2],
}


func _paint_zone(level: Node) -> void:
	var count := 0
	for spec in [["Decor", true], ["Pond", false], ["Detour", false], ["ForestRoute", false]]:
		count += _repaint(level.get_node(spec[0]), spec[1])
	print("paint_zone: repainted %d decor sprites" % count)


## Repaints REPAINT sources under `decor` (inside PAINT_ZONE when `zoned`).
func _repaint(decor: Node3D, zoned: bool) -> int:
	var count := 0
	var i := 0
	for prop: ForestProp in decor.find_children("*", "ForestProp", true, false):
		var src := prop.asset_key if prop.custom_texture == null else prop.custom_texture.resource_path.get_file()
		if not REPAINT.has(src):
			continue
		var at := decor.position
		var n: Node = prop
		while n != decor:
			at += (n as Node3D).position
			n = n.get_parent()
		if zoned and not PAINT_ZONE.has_point(Vector2(at.x, at.z)):
			continue
		var key: String = REPAINT[src][0]
		var h: float = REPAINT[src][1]
		if key.begins_with("tree_"):
			# Rotate the three crescent silhouettes so rows do not repeat.
			key = ["tree_crescent_a", "tree_crescent_b", "tree_crescent_c"][i % 3]
			h = minf(h, MAX_OPEN_TREE_M if at.y < 0.5 else MAX_BLOCK_TREE_M)
		elif key == "plant_fins" and i % 3 == 1:
			key = "plant_fibers"
			h *= 0.6
		var info: Dictionary = _pivots_for(key)
		prop.custom_texture = load(PAINTED + key + ".png")
		prop.custom_pivot_px = Vector2(info.pivot[0], info.pivot[1])
		prop.smooth_alpha = true
		prop.pixel_size = h / (float(info.size[1]) / cos(deg_to_rad(45.0)))
		prop.tint = Color.WHITE
		_night_glow(prop, key)
		i += 1
		count += 1
	return count


func _pivots_for(key: String) -> Dictionary:
	if _pivots.is_empty():
		var f := FileAccess.open(PAINTED + "pivots.json", FileAccess.READ)
		_pivots = JSON.parse_string(f.get_as_text())
	return _pivots[key]


# --- Lookout survey route --------------------------------------------------------

func _lookout_survey(level: Node) -> void:
	var decor := level.get_node_or_null("Decor")
	var removed := 0
	if decor:
		for n in decor.get_children():
			if n is Node3D:
				var p := (n as Node3D).position
				var q := Vector2(p.x, p.z)
				if RIDGE.grow(0.6).has_point(q) or Rect2(-16.6, CORRIDOR_Z.x - 0.4, 9.2, CORRIDOR_Z.y - CORRIDOR_Z.x + 0.8).has_point(q):
					decor.remove_child(n)
					n.free()
					removed += 1
	print("lookout_survey: removed %d decor nodes from the ridge and corridor" % removed)
	var route := level.get_node("ForestRoute")
	var survey := _node(route, "Survey")
	# The ridge floor stays in the level (checkpoint support on a cold boot);
	# rails, parts, rest point, station and ramp stream as chunks.
	var rc := RIDGE.get_center()
	var ridge := _box(survey, "Ridge", Vector3(rc.x, CLIFF_TOP * 0.5, rc.y), Vector3(RIDGE.size.x, CLIFF_TOP, RIDGE.size.y), _sandstone(CLIFF_TOP))
	var top := MeshInstance3D.new()
	top.name = "Top"
	var tpm := PlaneMesh.new()
	tpm.size = RIDGE.size
	tpm.material = mats.path
	top.mesh = tpm
	top.position = Vector3(0, CLIFF_TOP * 0.5 + 0.006, 0)
	ridge.add_child(top)
	var safe := _node(survey, "SafePoints")
	for sp in [["RidgeSouth", Vector3(-18.2, CLIFF_TOP, 3.6)], ["RidgeMid", Vector3(-18.2, CLIFF_TOP, -2.0)],
			["RidgeNorth", Vector3(-18.6, CLIFF_TOP, -7.0)], ["RampTop", Vector3(-17.3, CLIFF_TOP, 2.0)],
			["RampBottom", Vector3(-8.9, 0.0, 2.0)]]:
		_node(safe, sp[0], sp[1], Marker3D)
	var zone := _node(survey, "ShortcutZone", Vector3(-9.0, 0, 2.0))
	zone.set_meta("rect", Rect2(-10.4, CORRIDOR_Z.x, 2.4, CORRIDOR_Z.y - CORRIDOR_Z.x))
	_survey_south()
	_survey_north()
	_survey_ramp()


func _rover_quarry(level: Node) -> void:
	var decor := level.get_node_or_null("Decor")
	var removed := 0
	var bay_rect := Rect2(ROVER_BAY.x - 2.2, ROVER_BAY.z - 2.2, 4.4, 4.4)
	var gap_rect := Rect2(18.0, EAST_GAP_Z.x - 0.6, 4.0, EAST_GAP_Z.y - EAST_GAP_Z.x + 1.2)
	if decor:
		for n in decor.get_children():
			if n is Node3D:
				var p := (n as Node3D).position
				var q := Vector2(p.x, p.z)
				if bay_rect.has_point(q) or gap_rect.has_point(q) or p.x > 21.0:
					decor.remove_child(n)
					n.free()
					removed += 1
	print("rover_quarry: removed %d decor nodes from the bay and the east gap" % removed)
	var quarry := _node(level.get_node("ForestRoute"), "Quarry")
	# One floor body for road and pit: the chunk seam has no physics edge.
	var fc := QUARRY_FLOOR.get_center()
	var floor_body := _box(quarry, "Floor", Vector3(fc.x, -0.5, fc.y), Vector3(QUARRY_FLOOR.size.x, 1.0, QUARRY_FLOOR.size.y), null, true, false)
	# Phase 4B: second shape under the hollow (overlaps the pit floor by 0.5 m).
	var hcs := CollisionShape3D.new()
	hcs.name = "HollowShape"
	var hbs := BoxShape3D.new()
	hbs.size = Vector3(HOLLOW.size.x, 1.0, HOLLOW.size.y + 1.5)
	hcs.shape = hbs
	hcs.position = Vector3(HOLLOW.get_center().x - fc.x, 0.0, HOLLOW.get_center().y + 0.75 - fc.y)
	floor_body.add_child(hcs)
	var hollow_top := MeshInstance3D.new()
	hollow_top.name = "HollowTop"
	var hpm := PlaneMesh.new()
	hpm.size = Vector2(HOLLOW.size.x, HOLLOW.size.y + 1.0)
	hpm.material = mats.ground
	hollow_top.mesh = hpm
	hollow_top.position = Vector3(HOLLOW.get_center().x - fc.x, 0.5, HOLLOW.get_center().y + 0.5 - fc.y)
	floor_body.add_child(hollow_top)
	var pit_top := MeshInstance3D.new()
	pit_top.name = "PitTop"
	var ppm := PlaneMesh.new()
	ppm.size = QUARRY_PIT.size
	ppm.material = mats.ground
	pit_top.mesh = ppm
	pit_top.position = Vector3(QUARRY_PIT.get_center().x - fc.x, 0.5, QUARRY_PIT.get_center().y - fc.y)
	floor_body.add_child(pit_top)
	var road := MeshInstance3D.new()
	road.name = "RoadTop"
	var rpm := PlaneMesh.new()
	rpm.size = Vector2(QUARRY_SEAM_X + 4.0 - 8.0, EAST_GAP_Z.y - EAST_GAP_Z.x)
	rpm.material = mats.path
	road.mesh = rpm
	road.position = Vector3((8.0 + QUARRY_SEAM_X + 4.0) * 0.5 - fc.x, 0.507, (EAST_GAP_Z.x + EAST_GAP_Z.y) * 0.5 - fc.y)
	floor_body.add_child(road)
	# Bay: pad outline, sign and lamp (the rover itself is spawned by RoverController).
	var bay := _node(quarry, "Bay", ROVER_BAY)
	for e in [["EdgeW", Vector3(-1.3, 0.01, 0), Vector3(0.12, 0.02, 3.6)], ["EdgeE", Vector3(1.3, 0.01, 0), Vector3(0.12, 0.02, 3.6)],
			["EdgeN", Vector3(0, 0.01, -1.8), Vector3(2.72, 0.02, 0.12)], ["EdgeS", Vector3(0, 0.01, 1.8), Vector3(2.72, 0.02, 0.12)]]:
		_box(bay, e[0], e[1], e[2], mats.amber, false)
	_label(bay, "Sign", "ROVER BAY", Vector3(-2.0, 2.0, 0.6), Color(1.0, 0.8, 0.4))
	_omni(bay, "Lamp", Vector3(-1.8, 1.6, 0.8), Color(1.0, 0.7, 0.35), 0.8, 4.5)
	_label(quarry, "GapSign", "QUARRY ->", Vector3(18.6, 1.9, 5.0), Color(1.0, 0.8, 0.4))
	var safe := _node(quarry, "SafePoints")
	for sp in [["Bay", ROVER_BAY + Vector3(-2.2, 0, 0)], ["Gap", Vector3(18.0, 0, 5.0)], ["Road", Vector3(24.0, 0, 5.0)],
			["Pit", Vector3(30.0, 0, 8.5)], ["Hollow", Vector3(30.0, 0, -4.0)],
			["GiantRootForest", Vector3(34.0, 0, -23.5)], ["BiolumWetlands", Vector3(46.0, 0, -21.0)],
			["CrystalHighlands", Vector3(49.2, 0, -14.8)],
			["ShallowGlowReef", Vector3(52.0, 0, -35.5)], ["AbyssalRootCaverns", Vector3(52.0, 0, -50.8)],
			["CrystalAbyss", Vector3(52.0, 0, -66.8)]]:
		_node(safe, sp[0], sp[1], Marker3D)
	# Phase 4D static floor extensions for the 3 connected streamed zones (zero physics seam drop-offs)
	for ext in [
		["GiantRootFloor", Rect2(28.0, -29.0, 16.0, 10.5)],
		["WetlandsFloor", Rect2(44.0, -29.0, 16.0, 12.5)],
		["CrystalFloor", Rect2(44.0, -17.0, 16.0, 12.5)],
		["ShallowReefFloor", Rect2(44.0, -49.0, 20.0, 16.5)],
		["AbyssalCavernFloor", Rect2(44.0, -65.0, 20.0, 16.5)],
		["CrystalAbyssFloor", Rect2(44.0, -81.0, 20.0, 16.5)],
	]:
		var er: Rect2 = ext[1]
		var ecs := CollisionShape3D.new()
		ecs.name = ext[0] + "Shape"
		var ebs := BoxShape3D.new()
		ebs.size = Vector3(er.size.x, 1.0, er.size.y)
		ecs.shape = ebs
		ecs.position = Vector3(er.get_center().x - fc.x, 0.0, er.get_center().y - fc.y)
		floor_body.add_child(ecs)
		var emi := MeshInstance3D.new()
		emi.name = ext[0] + "Top"
		var epm := PlaneMesh.new()
		epm.size = er.size
		epm.material = mats.ground
		emi.mesh = epm
		emi.position = Vector3(er.get_center().x - fc.x, 0.5, er.get_center().y - fc.y)
		floor_body.add_child(emi)
	_quarry_road()
	_quarry_pit()
	_quarry_hollow()
	_giant_root_forest()
	_biolum_wetlands()
	_crystal_highlands()
	_shallow_glow_reef()
	_abyssal_root_caverns()
	_crystal_abyss()
	# Drone cradle by the bay (Phase 4B): shown once the rover runs.
	var cradle := _node(quarry, "DroneCradle", DRONE_CRADLE)
	var cv := _node(cradle, "Visual")
	_box(cv, "Pad", Vector3(0, 0.05, 0), Vector3(1.0, 0.1, 1.0), _std(Color(0.2, 0.24, 0.3)), false)
	_box(cv, "Ring", Vector3(0, 0.11, 0), Vector3(0.8, 0.02, 0.8), _std(Color(0.3, 0.9, 1.0), Color(0.3, 0.85, 1.0), 1.2), false)
	_box(cv, "Post", Vector3(0.55, 0.45, 0), Vector3(0.1, 0.9, 0.1), mats.lever, false)
	_omni(cv, "Glow", Vector3(0, 0.8, 0), Color(0.35, 0.85, 1.0), 0.6, 3.0)
	_interact(cradle, "Use", "drone_cradle", "drone_cradle", "Drone cradle", Vector3.ZERO, 1.6)
	_label(cradle, "Sign", "DRONE CRADLE", Vector3(0, 1.5, 0), Color(0.55, 0.9, 1.0))


func _quarry_road() -> void:
	var chunk := Node3D.new()
	chunk.name = "QuarryRoad"
	var x0 := 21.0
	var x1 := QUARRY_SEAM_X
	_box(chunk, "WallNorth", Vector3((x0 + x1) * 0.5, 0.7, EAST_GAP_Z.x - 0.5), Vector3(x1 - x0, 1.4, 1.0), mats.moss)
	_box(chunk, "WallSouth", Vector3((x0 + x1) * 0.5, 0.7, EAST_GAP_Z.y + 0.5), Vector3(x1 - x0, 1.4, 1.0), mats.moss)
	for c in [["CapNorth", EAST_GAP_Z.x - 0.5], ["CapSouth", EAST_GAP_Z.y + 0.5]]:
		_box(chunk, c[0], Vector3((x0 + x1) * 0.5, 1.41, c[1]), Vector3(x1 - x0, 0.02, 1.0), mats.ground, false)
	_painted(chunk, "LanternRoad", "marker_lamp", Vector3(24.5, 0, EAST_GAP_Z.y - 0.3), 1.25)
	_omni(chunk, "LanternRoadLight", Vector3(24.5, 1.3, EAST_GAP_Z.y - 0.3), Color(1.0, 0.659, 0.22), 0.9, 4.0)
	_label(chunk, "RoadSign", "QUARRY ROAD", Vector3(22.5, 1.9, EAST_GAP_Z.x + 0.4), Color(1.0, 0.8, 0.4))
	_save_chunk(chunk, "quarry_road")


func _quarry_pit() -> void:
	var chunk := Node3D.new()
	chunk.name = "QuarryPit"
	var r := QUARRY_PIT
	var cx := r.get_center().x
	var cz := r.get_center().y
	# Phase 4B: gap at x 30..33 into the hollow.
	var wa := PIT_GAP_X.x - (r.position.x - 0.5)
	var wb := (r.end.x + 0.5) - PIT_GAP_X.y
	_box(chunk, "WallNorthWest", Vector3(r.position.x - 0.5 + wa * 0.5, 0.7, r.position.y - 0.5), Vector3(wa, 1.4, 1.0), mats.rock)
	_box(chunk, "WallNorthEast", Vector3(PIT_GAP_X.y + wb * 0.5, 0.7, r.position.y - 0.5), Vector3(wb, 1.4, 1.0), mats.rock)
	_label(chunk, "HollowSign", "HOLLOW ^", Vector3((PIT_GAP_X.x + PIT_GAP_X.y) * 0.5, 1.9, r.position.y + 0.3), Color(1.0, 0.8, 0.4))
	_box(chunk, "WallSouth", Vector3(cx, 0.7, r.end.y + 0.5), Vector3(r.size.x + 1.0, 1.4, 1.0), mats.rock)
	# East wall split around the Frontier Gate opening: the walk / drive east into Frontier chunk (0, 0) passes here.
	var gn := FRONTIER_GATE_GAP_Z.x - r.position.y
	var gs := r.end.y - FRONTIER_GATE_GAP_Z.y
	_box(chunk, "WallEastNorth", Vector3(r.end.x + 0.5, 0.7, r.position.y + gn * 0.5), Vector3(1.0, 1.4, gn), mats.rock)
	_box(chunk, "WallEastSouth", Vector3(r.end.x + 0.5, 0.7, FRONTIER_GATE_GAP_Z.y + gs * 0.5), Vector3(1.0, 1.4, gs), mats.rock)
	var wn := EAST_GAP_Z.x - r.position.y
	var ws := r.end.y - EAST_GAP_Z.y
	_box(chunk, "WallWestNorth", Vector3(r.position.x + 0.5, 0.7, r.position.y + wn * 0.5), Vector3(1.0, 1.4, wn), mats.rock)
	_box(chunk, "WallWestSouth", Vector3(r.position.x + 0.5, 0.7, EAST_GAP_Z.y + ws * 0.5), Vector3(1.0, 1.4, ws), mats.rock)
	# Boulders: obstacles for the rover inside the pit.
	_box(chunk, "BoulderA", Vector3(31.5, 0.6, 2.0), Vector3(1.6, 1.2, 1.4), mats.rock)
	_box(chunk, "BoulderB", Vector3(34.6, 0.5, 9.2), Vector3(1.4, 1.0, 1.4), mats.rock)
	var ore := OreNode.new()
	ore.name = "QuarryCyanA"
	ore.target_id = "quarry_cyan_a"
	ore.item_id = "ore_cyan"
	ore.kind = "ore"
	ore.needs_facing = true
	ore.range_m = 1.8
	ore.position = QUARRY_ORE
	ore.add_to_group("ore_nodes", true)
	chunk.add_child(ore)
	_cyan_ore_sprite(ore, 0.0034)
	_shadow(ore, Vector3(0, 0, -0.1), 0.85, 0.6)
	_omni(ore, "Glow", Vector3(0, 0.8, 0.2), Color(0.3, 1.0, 0.9), 1.1, 4.0)
	_cylinder_body(ore, "Body", Vector3(0, 0, -0.1), 0.55, 1.3)
	_label(chunk, "Sign", "CYAN QUARRY", Vector3(QUARRY_ORE.x, 2.2, QUARRY_ORE.z - 0.4), Color(0.5, 1.0, 0.95))
	_omni(chunk, "PitLight", Vector3(cx, 3.0, cz), Color(0.75, 0.85, 1.0), 0.7, 9.0)
	_save_chunk(chunk, "quarry_pit")


func _quarry_hollow() -> void:
	var chunk := Node3D.new()
	chunk.name = "QuarryHollow"
	var r := HOLLOW
	var cx := r.get_center().x
	var cz := r.get_center().y
	# Phase 4D: open a 3.6m north passage (x 30.2..33.8) into Giant Root Forest
	_box(chunk, "WallNorthWest", Vector3(28.6, 0.7, r.position.y - 0.5), Vector3(3.2, 1.4, 1.0), mats.rock)
	_box(chunk, "WallNorthEast", Vector3(35.4, 0.7, r.position.y - 0.5), Vector3(3.2, 1.4, 1.0), mats.rock)
	_label(chunk, "RootForestSign", "GIANT ROOT FOREST ^", Vector3(32.0, 2.0, r.position.y + 0.35), Color(0.55, 0.96, 0.84))
	_box(chunk, "WallWest", Vector3(r.position.x - 0.5, 0.7, cz), Vector3(1.0, 1.4, r.size.y), mats.rock)
	_box(chunk, "WallEast", Vector3(r.end.x + 0.5, 0.7, cz), Vector3(1.0, 1.4, r.size.y), mats.rock)
	_box(chunk, "BoulderA", Vector3(29.6, 0.5, -9.4), Vector3(1.2, 1.0, 1.2), mats.rock)
	_box(chunk, "BoulderB", Vector3(35.0, 0.6, -9.6), Vector3(1.2, 1.2, 1.4), mats.rock)
	# The vein: buried rubble until a drone scan reveals it (DroneController).
	var ore := OreNode.new()
	ore.name = "HollowCyanVein"
	ore.target_id = "hollow_cyan_vein"
	ore.item_id = "ore_cyan"
	ore.kind = "ore"
	ore.needs_facing = true
	ore.range_m = 1.8
	ore.position = HOLLOW_VEIN
	ore.set_meta("scan_site", "hollow_cyan_vein")
	ore.add_to_group("ore_nodes", true)
	chunk.add_child(ore)
	_cyan_ore_sprite(ore, 0.0032)
	_shadow(ore, Vector3(0, 0, -0.1), 0.85, 0.6)
	_omni(ore, "Glow", Vector3(0, 0.8, 0.2), Color(0.3, 1.0, 0.9), 1.1, 4.0)
	_cylinder_body(ore, "Body", Vector3(0, 0, -0.1), 0.55, 1.3)
	var rubble := _node(ore, "Rubble")
	for i in 4:
		_box(rubble, "Stone%d" % i, Vector3(-0.5 + i * 0.35, 0.12 + (i % 2) * 0.08, 0.2 - (i % 3) * 0.2), Vector3(0.45, 0.3, 0.4), mats.rock, false)
	_label(ore, "Sign", "??", Vector3(0, 2.0, -0.4), Color(0.6, 0.7, 0.8))
	_omni(chunk, "HollowLight", Vector3(cx, 3.0, cz), Color(0.62, 0.78, 0.96), 0.65, 9.0)
	# Crescent Ridge (north of Quarry Hollow): reused semi-pixel trees, mossy rocks, glowing flora & leading lanterns.
	_painted(chunk, "RidgeCrownE", "tree_crescent_c", Vector3(35.0, 0, -17.6), 2.9)
	_painted(chunk, "RidgeCrownW", "tree_crescent_b", Vector3(29.0, 0, -17.4), 2.7, true)
	_painted(chunk, "RidgeTreeMidW", "tree_crescent_a", Vector3(28.8, 0, -13.2), 2.5)
	_painted(chunk, "RidgeTreeMidE", "tree_crescent_b", Vector3(35.2, 0, -13.5), 2.6, true)
	for rb in [
		["rock_basalt_tall", Vector3(29.1, 0, -11.4), 1.05, false],
		["rock_basalt_tall", Vector3(34.9, 0, -11.5), 1.0, true],
		["rock_basalt_low", Vector3(29.3, 0, -15.6), 0.65, false],
		["rock_basalt_low", Vector3(34.6, 0, -16.1), 0.70, true],
		["plant_cups", Vector3(29.6, 0, -14.8), 0.78, false],
		["plant_fins", Vector3(34.3, 0, -14.4), 0.85, true],
		["plant_cups", Vector3(32.0, 0, -17.8), 0.82, false],
		["plant_fibers", Vector3(30.4, 0, -16.8), 0.55, false],
		["plant_fibers", Vector3(33.5, 0, -16.9), 0.55, true],
	]:
		_painted(chunk, "RidgeProp%d" % chunk.get_child_count(), rb[0], rb[1], rb[2], rb[3])
	_painted(chunk, "RidgeLampEntry", "marker_lamp", Vector3(30.3, 0, -11.3), 1.2)
	_omni(chunk, "RidgeLampEntryGlow", Vector3(30.3, 1.2, -11.3), Color(1.0, 0.65, 0.24), 1.35, 5.2)
	_painted(chunk, "RidgeLampNorth", "marker_lamp", Vector3(33.5, 0, -15.8), 1.2, true)
	_omni(chunk, "RidgeLampNorthGlow", Vector3(33.5, 1.2, -15.8), Color(1.0, 0.65, 0.24), 1.35, 5.2)
	_omni(chunk, "RidgeCupsGlow", Vector3(32.0, 0.9, -17.4), Color(0.36, 0.95, 0.84), 0.95, 4.5)
	for stz in [-9.6, -11.8, -14.0, -16.0]:
		_decal(chunk, "RidgeStep%d" % chunk.get_child_count(), "res://assets/sprites/polish_1b/forest/stepping_stones.png",
			Vector3(32.0 + (0.25 if int(absf(stz)) % 2 == 0 else -0.25), 0.015, stz), Vector2(1.4, 1.2), 6.0, false, 0.9)
	_label(chunk, "RidgeSign", "CRESCENT RIDGE", Vector3(32, 1.6, -17), Color(0.65, 0.92, 0.88))
	_save_chunk(chunk, "quarry_hollow")


func _giant_root_forest() -> void:
	var chunk := Node3D.new()
	chunk.name = "GiantRootForest"
	chunk.set_script(preload("res://scripts/world/root_forest_wind.gd"))
	# Bounds: x 28..44, z -29..-19. South passage at x 30.2..33.8 (from Crescent Ridge), East passage at z -25.8..-22.2 (to Wetlands).
	_box(chunk, "WallNorth", Vector3(36.0, 0.7, -29.5), Vector3(17.0, 1.4, 1.0), mats.rock)
	_box(chunk, "WallWest", Vector3(27.5, 0.7, -24.0), Vector3(1.0, 1.4, 10.5), mats.rock)
	_box(chunk, "WallSouthEast", Vector3(38.2, 0.7, -18.8), Vector3(6.8, 1.4, 0.8), mats.rock)  # 4O: ends at x 41.6 (marsh gap)
	_box(chunk, "WallEastNorth", Vector3(44.2, 0.7, -27.4), Vector3(0.8, 1.4, 3.2), mats.rock)
	_box(chunk, "WallEastSouth", Vector3(44.2, 0.7, -21.1), Vector3(0.8, 1.4, 2.0), mats.rock)  # 4O: starts at z -20.1 (marsh gap)
	# Giant alien trees with occlusion fade
	for gt in [
		["RootGiantA", "tree_giant_a", Vector3(30.2, 0.0, -25.8), 5.2, false],
		["RootGiantB", "tree_giant_b", Vector3(36.2, 0.0, -24.2), 5.4, true],
		["RootGiantC", "tree_giant_a", Vector3(41.2, 0.0, -27.2), 5.1, false],
		["RootGiantD", "tree_giant_b", Vector3(39.8, 0.0, -20.4), 4.8, true],
	]:
		var fp := _painted(chunk, gt[0], gt[1], gt[2], gt[3], gt[4])
		fp.occlude_fade = true
		fp.occlude_min_alpha = 0.30
		_shadow(chunk, gt[2], 1.55, 1.05)
	# Giant tangled roots & moss boulders
	for gr in [
		["RootArchA", Vector3(32.5, 0.0, -21.2), 2.4, false],
		["RootArchB", Vector3(38.2, 0.0, -26.8), 2.5, true],
		["RootArchC", Vector3(34.6, 0.0, -27.6), 2.2, false],
		["RootArchD", Vector3(42.2, 0.0, -21.4), 2.1, true],
	]:
		_painted(chunk, gr[0], "giant_root", gr[1], gr[2], gr[3])
	for fl in [
		["plant_cups", Vector3(31.2, 0.0, -23.0), 0.9, false],
		["plant_fins", Vector3(35.0, 0.0, -21.8), 0.95, true],
		["plant_fibers", Vector3(40.2, 0.0, -25.0), 0.7, false],
		["rock_basalt_tall", Vector3(29.0, 0.0, -21.8), 1.15, false],
		["rock_basalt_low", Vector3(37.4, 0.0, -20.6), 0.75, true],
	]:
		_painted(chunk, "RootFlora%d" % chunk.get_child_count(), fl[0], fl[1], fl[2], fl[3])
	_painted(chunk, "RootLampW", "marker_lamp", Vector3(32.4, 0.0, -22.8), 1.25)
	_omni(chunk, "RootLampWGlow", Vector3(32.4, 1.3, -22.8), Color(1.0, 0.65, 0.24), 1.35, 5.5)
	_painted(chunk, "RootLampE", "marker_lamp", Vector3(42.5, 0.0, -24.0), 1.25, true)
	_omni(chunk, "RootLampEGlow", Vector3(42.5, 1.3, -24.0), Color(1.0, 0.65, 0.24), 1.35, 5.5)
	_mist_patch(chunk, "RootMist", Vector3(36.0, 0.15, -24.0), Vector2(14.0, 8.5))
	_light_ray(chunk, "RootRay", Vector3(35.5, 3.8, -24.2), Vector2(4.4, 7.6), -14.0, Color(0.40, 0.78, 0.92, 0.14))
	_omni(chunk, "RootZoneLight", Vector3(36.0, 3.0, -24.0), Color(0.45, 0.72, 0.95), 0.65, 10.0)
	_label(chunk, "ZoneSign", "GIANT ROOT FOREST", Vector3(35.5, 2.0, -26.5), Color(0.55, 0.95, 0.85))
	_label(chunk, "WetlandsArrow", "BIOLUM WETLANDS ->", Vector3(43.0, 1.8, -24.0), Color(0.35, 0.96, 0.88))
	_save_chunk(chunk, "giant_root_forest")


func _biolum_wetlands() -> void:
	var chunk := Node3D.new()
	chunk.name = "BiolumWetlands"
	chunk.set_script(preload("res://scripts/world/wetland_ecology.gd"))
	# Bounds: x 44..60, z -29..-17. West passage from Giant Root Forest (z -25.8..-22.2), South passage to Crystal Highlands (x 49.5..54.0).
	_box(chunk, "WallNorth", Vector3(52.0, 0.7, -29.5), Vector3(17.0, 1.4, 1.0), mats.rock)
	_box(chunk, "WallEast", Vector3(60.5, 0.7, -23.0), Vector3(1.0, 1.4, 13.0), mats.rock)
	_box(chunk, "WallSouthWest", Vector3(46.8, 0.7, -16.8), Vector3(5.4, 1.4, 0.8), mats.rock)
	_box(chunk, "WallSouthEast", Vector3(57.2, 0.7, -16.8), Vector3(6.2, 1.4, 0.8), mats.rock)
	# Swimmable bioluminescent wetland pool: Rect2(47.5, -26.5, 8.5, 6.5) -> center (51.75, -23.25)
	var pool := MeshInstance3D.new()
	pool.name = "WetlandWater"
	var pm := PlaneMesh.new()
	pm.size = Vector2(8.5, 6.5)
	pool.mesh = pm
	pool.material_override = mats.water
	pool.position = Vector3(51.75, 0.04, -23.25)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(pool)
	# Glowing reeds & lilies framing the wetland pool
	for lp in [
		[Vector3(49.2, 0.06, -24.8), 1.05, false],
		[Vector3(53.8, 0.06, -21.8), 1.15, true],
		[Vector3(51.2, 0.06, -22.2), 0.95, false],
		[Vector3(54.2, 0.06, -25.0), 1.0, true],
	]:
		_painted(chunk, "WetLily%d" % chunk.get_child_count(), "pond_lily_glow", lp[0], lp[1], lp[2], 0.015, lp[0].x)
	for rd in [
		[Vector3(47.3, 0.0, -25.4), 1.55, false],
		[Vector3(47.2, 0.0, -21.2), 1.45, true],
		[Vector3(56.1, 0.0, -25.2), 1.65, false],
		[Vector3(56.0, 0.0, -21.0), 1.50, true],
		[Vector3(51.8, 0.0, -26.8), 1.60, false],
		[Vector3(50.0, 0.0, -19.8), 1.40, true],
	]:
		_painted(chunk, "WetReed%d" % chunk.get_child_count(), "wetland_reed_glow", rd[0], rd[1], rd[2], 0.035, rd[0].z)
	for wt in [
		["WetTreeNW", "tree_giant_a", Vector3(45.8, 0.0, -27.4), 4.8, false],
		["WetTreeNE", "tree_giant_b", Vector3(58.2, 0.0, -27.0), 5.0, true],
		["WetTreeSE", "tree_crescent_c", Vector3(58.0, 0.0, -19.0), 3.2, false],
	]:
		var fp := _painted(chunk, wt[0], wt[1], wt[2], wt[3], wt[4])
		fp.occlude_fade = true
		_shadow(chunk, wt[2], 1.4, 0.95)
	_painted(chunk, "WetLamp", "marker_lamp", Vector3(46.2, 0.0, -22.5), 1.2)
	_omni(chunk, "WetLampGlow", Vector3(46.2, 1.3, -22.5), Color(1.0, 0.65, 0.24), 1.2, 4.8)
	_omni(chunk, "WetPoolGlow", Vector3(51.75, 1.1, -23.25), Color(0.24, 0.94, 0.80), 1.35, 8.5)
	_mist_patch(chunk, "WetMist", Vector3(51.75, 0.16, -23.25), Vector2(13.0, 9.5), Color(0.12, 0.44, 0.48, 0.26), Color(0.28, 0.92, 0.78, 0.20))
	_label(chunk, "ZoneSign", "BIOLUMINESCENT WETLANDS", Vector3(51.8, 2.1, -27.2), Color(0.32, 0.98, 0.88))
	_painted(chunk, "DiveVortex", "uw_dive_vortex", Vector3(51.8, 0.08, -23.2), 1.45)
	_label(chunk, "DiveSign", "DIVE TRENCH [V]", Vector3(51.8, 1.55, -23.2), Color(0.45, 0.96, 1.0))
	_label(chunk, "HighlandsArrow", "CRYSTAL HIGHLANDS v", Vector3(51.8, 1.8, -17.6), Color(0.68, 0.64, 1.0))
	_save_chunk(chunk, "biolum_wetlands")


func _crystal_highlands() -> void:
	var chunk := Node3D.new()
	chunk.name = "CrystalHighlands"
	chunk.set_script(preload("res://scripts/world/crystal_guardian.gd"))
	# Bounds: x 44..60, z -17..-5. North passage from Bioluminescent Wetlands (x 49.5..54.0).
	_box(chunk, "WallEast", Vector3(60.5, 1.1, -11.0), Vector3(1.0, 2.2, 13.0), _sandstone(2.2))
	_box(chunk, "WallSouth", Vector3(52.0, 1.1, -4.5), Vector3(17.0, 2.2, 1.0), _sandstone(2.2))
	_box(chunk, "WallWest", Vector3(43.5, 1.1, -10.55), Vector3(1.0, 2.2, 12.1), _sandstone(2.2))  # 4O: ends at z -16.6 (marsh gap)
	# Giant pulsing crystal spires + twilight cliff rim
	for sp in [
		["CrystalSpireNW", Vector3(46.6, 0.0, -14.2), 4.4, false],
		["CrystalSpireNE", Vector3(57.2, 0.0, -13.8), 4.7, true],
		["CrystalSpireCenter", Vector3(51.8, 0.0, -9.2), 5.0, false],
		["CrystalSpireSW", Vector3(46.8, 0.0, -7.2), 4.1, true],
		["CrystalSpireSE", Vector3(57.0, 0.0, -7.4), 4.3, false],
	]:
		var fp := _painted(chunk, sp[0], "crystal_spire_giant", sp[1], sp[2], sp[3])
		fp.occlude_fade = true
		fp.occlude_min_alpha = 0.35
		_shadow(chunk, sp[1], 1.25, 0.90)
	for cr in [
		["ore_cyan_crystal", Vector3(49.2, 0.0, -12.6), 1.15, false],
		["ore_cyan_crystal", Vector3(54.8, 0.0, -11.8), 1.20, true],
		["rock_basalt_tall", Vector3(45.4, 0.0, -10.8), 1.25, false],
		["rock_basalt_low", Vector3(55.4, 0.0, -8.2), 0.85, true],
		["plant_cups", Vector3(50.2, 0.0, -7.2), 0.85, false],
	]:
		var hp := _painted(chunk, "HighlandProp%d" % chunk.get_child_count(), cr[0], cr[1], cr[2], cr[3])
		hp.walk_through = String(cr[0]) == "rock_basalt_low"   # Canopy B fix: it sits on the Guardian's firing line from the south entrance
	_painted(chunk, "HighlandLamp", "marker_lamp", Vector3(51.8, 0.0, -14.8), 1.25)
	_omni(chunk, "HighlandLampGlow", Vector3(51.8, 1.3, -14.8), Color(1.0, 0.65, 0.24), 1.25, 5.2)
	_omni(chunk, "CrystalCoreGlow", Vector3(51.8, 2.2, -9.2), Color(0.55, 0.58, 1.0), 1.55, 10.0)
	_omni(chunk, "CrystalCyanGlow", Vector3(49.2, 1.2, -12.6), Color(0.32, 0.95, 1.0), 1.1, 6.0)
	_light_ray(chunk, "CrystalRay", Vector3(51.8, 4.2, -9.8), Vector2(4.6, 8.0), 18.0, Color(0.52, 0.62, 1.0, 0.16))
	_mist_patch(chunk, "CrystalMist", Vector3(51.8, 0.15, -11.0), Vector2(13.5, 9.0), Color(0.22, 0.20, 0.48, 0.22), Color(0.45, 0.68, 1.0, 0.16))
	_label(chunk, "ZoneSign", "CRYSTAL HIGHLANDS · OVERLOOK", Vector3(51.8, 2.4, -7.0), Color(0.70, 0.78, 1.0))
	_save_chunk(chunk, "crystal_highlands")


func _caustics_layer(parent: Node, n: String, pos: Vector3, size: Vector2, depth_factor: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/underwater_caustics.gdshader")
	sm.set_shader_parameter("depth_factor", depth_factor)
	sm.render_priority = FLOOR_PRIORITY + 2
	mi.material_override = sm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _shallow_glow_reef() -> void:
	var chunk := Node3D.new()
	chunk.name = "ShallowGlowReef"
	chunk.set_script(preload("res://scripts/world/underwater_zone.gd"))
	# Bounds: x 44..64, z -49..-33. Depth 4m..10m. Open north passage x 50..56 to AbyssalRootCaverns.
	_box(chunk, "WallSouth", Vector3(54.0, 0.8, -32.6), Vector3(21.0, 1.6, 0.8), mats.rock)
	_box(chunk, "WallWest", Vector3(43.6, 0.8, -41.0), Vector3(0.8, 1.6, 17.0), mats.rock)
	_box(chunk, "WallEast", Vector3(64.4, 0.8, -41.0), Vector3(0.8, 1.6, 17.0), mats.rock)
	_box(chunk, "WallNorthW", Vector3(46.8, 0.8, -49.2), Vector3(6.4, 1.6, 0.8), mats.rock)
	_box(chunk, "WallNorthE", Vector3(60.2, 0.8, -49.2), Vector3(8.4, 1.6, 0.8), mats.rock)
	_caustics_layer(chunk, "ReefCaustics", Vector3(54.0, 0.08, -41.0), Vector2(19.5, 15.5), 0.0)
	for kp in [
		[Vector3(46.2, 0.0, -35.8), 2.1, false],
		[Vector3(60.8, 0.0, -36.5), 2.3, true],
		[Vector3(46.5, 0.0, -46.2), 2.4, false],
		[Vector3(61.0, 0.0, -45.8), 2.2, true],
		[Vector3(53.0, 0.0, -42.0), 1.9, false],
	]:
		_painted(chunk, "ReefKelp%d" % chunk.get_child_count(), "uw_kelp_glow", kp[0], kp[1], kp[2], 0.05, kp[0].x)
	_painted(chunk, "SurfaceVortex", "uw_dive_vortex", Vector3(52.0, 0.08, -35.5), 1.45)
	_omni(chunk, "ReefLightA", Vector3(52.0, 2.2, -37.5), Color(0.24, 0.86, 0.96), 1.5, 11.0)
	_omni(chunk, "ReefLightB", Vector3(54.0, 2.2, -45.0), Color(0.22, 0.90, 0.84), 1.3, 10.0)
	_label(chunk, "SurfaceSign", "SURFACE TO WETLANDS [V]", Vector3(52.0, 1.8, -34.2), Color(0.45, 0.98, 1.0))
	_label(chunk, "ZoneSign", "SHALLOW GLOW REEF · 4-10m", Vector3(54.0, 2.0, -41.0), Color(0.38, 0.96, 0.92))
	_label(chunk, "NorthSign", "ABYSSAL ROOT CAVERNS ^", Vector3(53.0, 1.8, -48.2), Color(0.55, 0.86, 1.0))
	_save_chunk(chunk, "shallow_glow_reef")


func _abyssal_root_caverns() -> void:
	var chunk := Node3D.new()
	chunk.name = "AbyssalRootCaverns"
	chunk.set_script(preload("res://scripts/world/underwater_zone.gd"))
	# Bounds: x 44..64, z -65..-49. Depth 12m..24m. Open north passage x 50..56 to CrystalAbyss.
	_box(chunk, "WallWest", Vector3(43.6, 1.0, -57.0), Vector3(0.8, 2.0, 17.0), _sandstone(2.0))
	_box(chunk, "WallEast", Vector3(64.4, 1.0, -57.0), Vector3(0.8, 2.0, 17.0), _sandstone(2.0))
	_box(chunk, "WallNorthW", Vector3(46.8, 1.0, -65.2), Vector3(6.4, 2.0, 0.8), _sandstone(2.0))
	_box(chunk, "WallNorthE", Vector3(60.2, 1.0, -65.2), Vector3(8.4, 2.0, 0.8), _sandstone(2.0))
	_caustics_layer(chunk, "CavernCaustics", Vector3(54.0, 0.08, -57.0), Vector2(19.5, 15.5), 0.52)
	for rt in [
		["AbyssRootA", Vector3(46.8, 0.0, -52.5), 2.8, false],
		["AbyssRootB", Vector3(60.6, 0.0, -55.8), 3.0, true],
		["AbyssRootC", Vector3(47.2, 0.0, -62.4), 2.7, false],
		["AbyssRootD", Vector3(59.8, 0.0, -62.0), 2.9, true],
	]:
		_painted(chunk, rt[0], "giant_root", rt[1], rt[2], rt[3])
	for kp in [[Vector3(50.2, 0.0, -55.2), 2.1, false], [Vector3(56.4, 0.0, -52.2), 2.2, true]]:
		_painted(chunk, "CavernKelp%d" % chunk.get_child_count(), "uw_kelp_glow", kp[0], kp[1], kp[2], 0.04, kp[0].z)
	_omni(chunk, "CavernLight", Vector3(53.0, 2.4, -57.0), Color(0.26, 0.62, 0.96), 1.15, 11.0)
	_mist_patch(chunk, "CavernFog", Vector3(54.0, 0.22, -57.0), Vector2(18.0, 14.0), Color(0.08, 0.20, 0.38, 0.28), Color(0.18, 0.56, 0.78, 0.18))
	_label(chunk, "ZoneSign", "ABYSSAL ROOT CAVERNS · 12-24m", Vector3(53.5, 2.0, -56.5), Color(0.55, 0.82, 1.0))
	_label(chunk, "NorthSign", "CRYSTAL ABYSS (HIGH PRESSURE) ^", Vector3(53.0, 1.8, -64.2), Color(0.84, 0.58, 1.0))
	_save_chunk(chunk, "abyssal_root_caverns")


func _crystal_abyss() -> void:
	var chunk := Node3D.new()
	chunk.name = "CrystalAbyss"
	chunk.set_script(preload("res://scripts/world/underwater_zone.gd"))
	# Bounds: x 44..64, z -81..-65. Depth 26m..38m. High pressure + Boss Arena clearing for Phase 4G.
	_box(chunk, "WallNorth", Vector3(54.0, 1.2, -81.4), Vector3(21.0, 2.4, 0.8), _sandstone(2.4))
	_box(chunk, "WallWest", Vector3(43.6, 1.2, -73.0), Vector3(0.8, 2.4, 17.0), _sandstone(2.4))
	_box(chunk, "WallEast", Vector3(64.4, 1.2, -73.0), Vector3(0.8, 2.4, 17.0), _sandstone(2.4))
	_caustics_layer(chunk, "AbyssCaustics", Vector3(54.0, 0.08, -73.0), Vector2(19.5, 15.5), 1.0)
	for sp in [
		["AbyssSpireNW", Vector3(46.2, 0.0, -78.2), 5.0, false],
		["AbyssSpireNE", Vector3(61.5, 0.0, -78.0), 5.2, true],
		["AbyssSpireSW", Vector3(46.4, 0.0, -68.2), 4.4, true],
		["AbyssSpireSE", Vector3(61.4, 0.0, -68.5), 4.6, false],
	]:
		var fp := _painted(chunk, sp[0], "crystal_spire_giant", sp[1], sp[2], sp[3])
		fp.occlude_fade = true
	_omni(chunk, "AbyssCoreLight", Vector3(54.0, 2.6, -74.5), Color(0.46, 0.36, 0.96), 1.35, 12.0)
	_mist_patch(chunk, "AbyssFog", Vector3(54.0, 0.24, -73.0), Vector2(18.5, 14.5), Color(0.10, 0.12, 0.32, 0.34), Color(0.42, 0.34, 0.88, 0.20))
	_label(chunk, "ZoneSign", "CRYSTAL ABYSS · 26-38m", Vector3(54.0, 2.2, -70.0), Color(0.76, 0.64, 1.0))
	_save_chunk(chunk, "crystal_abyss")


func _rail(parent: Node, n: String, from: Vector3, to: Vector3) -> void:
	# Invisible collider 1 m above the ridge plus a thin visible bar.
	var c := (from + to) * 0.5
	var size := Vector3(maxf(absf(to.x - from.x), 0.2), 1.0, maxf(absf(to.z - from.z), 0.2))
	_box(parent, n, Vector3(c.x, CLIFF_TOP + 0.5, c.z), size, null, true, false)
	_box(parent, n + "Bar", Vector3(c.x, CLIFF_TOP + 0.35, c.z), Vector3(maxf(size.x, 0.06), 0.06, maxf(size.z, 0.06)), mats.lever, false)


func _part(parent: Node, id: String, pos: Vector3) -> void:
	var node := _node(parent, id.capitalize().replace(" ", ""), pos)
	node.set_meta("part_id", id)
	var v := _node(node, "Visual")
	var crate := MeshInstance3D.new()
	crate.name = "Crate"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.35, 0.4)
	bm.material = mats.hull
	crate.mesh = bm
	crate.position.y = 0.18
	v.add_child(crate)
	var core := MeshInstance3D.new()
	core.name = "Core"
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.material = _std(Color(0.4, 0.9, 1.0), Color(0.3, 0.85, 1.0), 1.8)
	core.mesh = sm
	core.position.y = 0.45
	v.add_child(core)
	_omni(v, "Glow", Vector3(0, 0.7, 0.2), Color(0.35, 0.85, 1.0), 0.8, 3.0)
	_interact(node, "Use", "survey_part", id, "Pick up survey part", Vector3.ZERO, 1.5)
	_label(node, "Sign", "SURVEY PART", Vector3(0, 1.0, 0), Color(0.55, 0.9, 1.0))


func _save_chunk(chunk: Node3D, file: String) -> void:
	_own(chunk, chunk)
	var packed := PackedScene.new()
	var err := packed.pack(chunk)
	if err == OK:
		err = ResourceSaver.save(packed, "res://scenes/world/%s.tscn" % file)
	chunk.free()
	if err != OK:
		push_error("Could not build %s: %s" % [file, error_string(err)])
		quit(1)


func _survey_south() -> void:
	var chunk := Node3D.new()
	chunk.name = "SurveySouth"
	var z0 := SURVEY_SOUTH.position.y
	var z1 := SURVEY_SOUTH.end.y
	_rail(chunk, "RailWest", Vector3(RIDGE.position.x + 0.1, 0, z0), Vector3(RIDGE.position.x + 0.1, 0, z1))
	_rail(chunk, "RailEastNorth", Vector3(RIDGE.end.x - 0.1, 0, z0), Vector3(RIDGE.end.x - 0.1, 0, CORRIDOR_Z.x))
	_rail(chunk, "RailEastSouth", Vector3(RIDGE.end.x - 0.1, 0, CORRIDOR_Z.y), Vector3(RIDGE.end.x - 0.1, 0, z1))
	_part(chunk, "survey_part_a", Vector3(-19.3, CLIFF_TOP, 2.8))
	var rest := _node(chunk, "RestPoint", Vector3(-19.2, CLIFF_TOP, -1.4))
	_painted(rest, "Lantern", "marker_lamp", Vector3(-0.2, 0, -0.4), 1.1)
	_omni(rest, "Glow", Vector3(0.3, 1.0, 0.3), Color(1.0, 0.75, 0.4), 0.9, 4.0)
	var bench := MeshInstance3D.new()
	bench.name = "Bench"
	var bb := BoxMesh.new()
	bb.size = Vector3(0.5, 0.3, 1.1)
	bb.material = mats.lever
	bench.mesh = bb
	bench.position = Vector3(0.3, 0.15, 0.3)
	rest.add_child(bench)
	_interact(rest, "Use", "survey_rest", "survey_rest", "Rest point", Vector3(0.6, 0, 0.3), 1.4)
	_label(rest, "Sign", "REST POINT", Vector3(0, 1.4, 0), Color(1.0, 0.85, 0.55))
	_label(chunk, "TrailSign", "SURVEY TRAIL · parts · station", Vector3(-18.2, 3.6, 4.0), Color(0.55, 0.9, 1.0))
	_omni(chunk, "TrailGlow", Vector3(-18.2, 3.4, 1.5), Color(0.45, 0.8, 1.0), 0.7, 6.0)
	_save_chunk(chunk, "survey_south")


func _survey_north() -> void:
	var chunk := Node3D.new()
	chunk.name = "SurveyNorth"
	var z0 := SURVEY_NORTH.position.y
	var z1 := SURVEY_NORTH.end.y
	_rail(chunk, "RailWest", Vector3(RIDGE.position.x + 0.1, 0, z0), Vector3(RIDGE.position.x + 0.1, 0, z1))
	_rail(chunk, "RailEast", Vector3(RIDGE.end.x - 0.1, 0, z0), Vector3(RIDGE.end.x - 0.1, 0, z1))
	_rail(chunk, "RailNorth", Vector3(RIDGE.position.x, 0, z0 + 0.1), Vector3(RIDGE.end.x, 0, z0 + 0.1))
	_part(chunk, "survey_part_b", Vector3(-17.5, CLIFF_TOP, -4.0))
	_part(chunk, "survey_part_c", Vector3(-19.3, CLIFF_TOP, -8.4))
	var st := _node(chunk, "Station", Vector3(-17.6, CLIFF_TOP, -9.0))
	var sv := _node(st, "Visual")
	var base := MeshInstance3D.new()
	base.name = "Base"
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 0.9, 0.7)
	bm.material = mats.hull
	base.mesh = bm
	base.position.y = 0.45
	sv.add_child(base)
	var mast := MeshInstance3D.new()
	mast.name = "Mast"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.07
	cm.height = 1.2
	cm.material = mats.lever
	mast.mesh = cm
	mast.position = Vector3(0.3, 1.5, 0)
	sv.add_child(mast)
	var dish := MeshInstance3D.new()
	dish.name = "Dish"
	var dm := CylinderMesh.new()
	dm.top_radius = 0.28
	dm.bottom_radius = 0.08
	dm.height = 0.12
	dm.material = mats.hull
	dish.mesh = dm
	dish.position = Vector3(0.3, 1.95, -0.1)
	dish.rotation_degrees = Vector3(35, 0, 0)
	sv.add_child(dish)
	var lamp := MeshInstance3D.new()
	lamp.name = "StatusLamp"
	var lm := SphereMesh.new()
	lm.radius = 0.1
	lm.height = 0.2
	lamp.mesh = lm
	lamp.material_override = _std(Color(1.0, 0.25, 0.2), Color(1.0, 0.2, 0.15), 2.0)
	lamp.position = Vector3(-0.3, 1.0, 0.36)
	sv.add_child(lamp)
	var sl := _omni(sv, "StatusLight", Vector3(0, 1.3, 0.6), Color(1.0, 0.3, 0.2), 1.0, 4.0)
	sl.name = "StatusLight"
	_box(st, "Body", Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 0.7), null)
	_interact(st, "Use", "survey_station", "survey_station", "Survey station", Vector3(0, 0, 0.95), 1.5)
	_label(st, "Sign", "SURVEY STATION · OFFLINE", Vector3(0, 2.7, 0), Color(1.0, 0.55, 0.45))
	_save_chunk(chunk, "survey_north")


func _survey_ramp() -> void:
	var chunk := Node3D.new()
	chunk.name = "SurveyRamp"
	var x0 := RIDGE.end.x
	var x1 := RAMP_BOTTOM_X
	var za := CORRIDOR_Z.x
	var zb := CORRIDOR_Z.y
	var ramp := StaticBody3D.new()
	ramp.name = "Ramp"
	ramp.collision_layer = 1
	ramp.collision_mask = 0
	ramp.add_to_group("world", true)
	chunk.add_child(ramp)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cps := ConvexPolygonShape3D.new()
	cps.points = PackedVector3Array([Vector3(x0, CLIFF_TOP, za), Vector3(x0, CLIFF_TOP, zb), Vector3(x0, 0, za), Vector3(x0, 0, zb),
		Vector3(x1, 0, za), Vector3(x1, 0, zb)])
	cs.shape = cps
	ramp.add_child(cs)
	var length := Vector2(x1 - x0, CLIFF_TOP).length()
	var deck := MeshInstance3D.new()
	deck.name = "Surface"
	var dm := BoxMesh.new()
	dm.size = Vector3(length, 0.08, zb - za)
	dm.material = _planks()
	deck.mesh = dm
	deck.position = Vector3((x0 + x1) * 0.5, CLIFF_TOP * 0.5 + 0.02, (za + zb) * 0.5)
	deck.rotation = Vector3(0, 0, -atan2(CLIFF_TOP, x1 - x0))
	ramp.add_child(deck)
	for side in [["WallNorth", za - 0.1], ["WallSouth", zb + 0.1]]:
		_box(chunk, side[0], Vector3((x0 + x1) * 0.5, 1.8, side[1]), Vector3(x1 - x0, 3.6, 0.2), null, true, false)
		var bar := MeshInstance3D.new()
		bar.name = side[0] + "Bar"
		var bbm := BoxMesh.new()
		bbm.size = Vector3(length, 0.07, 0.07)
		bbm.material = mats.wood
		bar.mesh = bbm
		bar.position = Vector3((x0 + x1) * 0.5, CLIFF_TOP * 0.5 + 0.75, side[1])
		bar.rotation = deck.rotation
		chunk.add_child(bar)
	# Rubble blocks the top of the ramp until the station is repaired.
	var barrier := _box(chunk, "Barrier", Vector3(x0 + 0.3, CLIFF_TOP + 0.5, (za + zb) * 0.5), Vector3(0.5, 1.4, zb - za), _std(Color(0.55, 0.3, 0.2)))
	_label(barrier, "Sign", "BLOCKED · repair the survey station", Vector3(-0.5, 1.2, 0), Color(1.0, 0.6, 0.45))
	_label(chunk, "RampSign", "RETURN RAMP", Vector3(x1 + 0.2, 1.4, (za + zb) * 0.5), Color(0.7, 1.0, 0.7))
	_omni(chunk, "RampGlow", Vector3(x1 + 0.4, 1.2, (za + zb) * 0.5), Color(0.6, 1.0, 0.6), 0.8, 5.0)
	_save_chunk(chunk, "survey_ramp")


func _store_lookout_chunk(route: Node3D, id: String, children: Array) -> void:
	var chunk := Node3D.new()
	chunk.name = id
	for child in children:
		route.get_node(child).reparent(chunk, false)
	_own(chunk, chunk)
	var packed := PackedScene.new()
	var err := packed.pack(chunk)
	if err == OK:
		err = ResourceSaver.save(packed, "res://scenes/world/%s.tscn" % id.to_snake_case())
	chunk.free()
	if err != OK:
		push_error("Could not build %s: %s" % [id, error_string(err)])
		quit(1)


## Bake the same authored water, bed and sources into two independently
## instanced scenes. The ladder, cliff and safe markers stay in the level.
func _store_river_chunks(route: Node3D) -> void:
	var bed := route.get_node("RiverBed") as StaticBody3D
	var water := route.get_node("Visual/Water") as MeshInstance3D
	for side in ["West", "East"]:
		var chunk := Node3D.new()
		chunk.name = "River" + side
		var offset := -RIVER.size.x / 4.0 if side == "West" else RIVER.size.x / 4.0
		var half_bed := bed.duplicate() as StaticBody3D
		half_bed.position.x += offset
		var solid := half_bed.get_node("CollisionShape3D") as CollisionShape3D
		var shape := solid.shape.duplicate() as BoxShape3D
		shape.size.x *= 0.5
		solid.shape = shape
		var mesh_node := half_bed.get_node("Mesh") as MeshInstance3D
		var rock := mesh_node.mesh.duplicate() as BoxMesh
		rock.size.x *= 0.5
		mesh_node.mesh = rock
		chunk.add_child(half_bed)
		var surface := water.duplicate() as MeshInstance3D
		surface.position.x += offset
		var plane := surface.mesh.duplicate() as PlaneMesh
		plane.size.x *= 0.5
		surface.mesh = plane
		chunk.add_child(surface)
		var paths := ["Spring", "Visual/TrailWest"] if side == "West" else ["RouteFruitA", "RouteFruitB", "Visual/TrailEast"]
		for path in paths:
			route.get_node(path).reparent(chunk, false)
		_own(chunk, chunk)
		var packed := PackedScene.new()
		var err := packed.pack(chunk)
		if err == OK:
			err = ResourceSaver.save(packed, "res://scenes/world/river_%s.tscn" % side.to_lower())
		chunk.free()
		if err != OK:
			push_error("Could not build river chunk: " + error_string(err))
			quit(1)
			return
	water.free()
	bed.free()


func _ground_surfaces(level: Node) -> Array[Dictionary]:
	var surfs: Array[Dictionary] = []
	for b in level.find_children("*", "StaticBody3D", true, false):
		var sb := b as StaticBody3D
		if sb == null or (sb.collision_layer & 1) == 0:
			continue
		var ppath := String(sb.name)
		if ppath in ["Bank", "SouthEdge", "DeckRails"] or String(sb.get_parent().name) in ["PassageGuides", "DeckRails", "Gate"]:
			continue
		var bx := sb.position
		var cur: Node = sb.get_parent()
		while cur != null and cur != level:
			if cur is Node3D:
				bx += (cur as Node3D).position
			cur = cur.get_parent()
		for ch in sb.get_children():
			if not (ch is CollisionShape3D):
				continue
			var cs := ch as CollisionShape3D
			if not (cs.shape is BoxShape3D):
				continue
			var sz: Vector3 = (cs.shape as BoxShape3D).size
			var c: Vector3 = bx + cs.position
			var top_y: float = c.y + sz.y * 0.5
			surfs.append({"x0": c.x - sz.x * 0.5, "x1": c.x + sz.x * 0.5, "z0": c.z - sz.z * 0.5, "z1": c.z + sz.z * 0.5, "y": top_y})
	return surfs


func _ground_height_at(surfs: Array[Dictionary], wx: float, wz: float) -> float:
	var best := 0.0
	for s in surfs:
		if wx >= float(s.x0) - 0.02 and wx <= float(s.x1) + 0.02 and wz >= float(s.z0) - 0.02 and wz <= float(s.z1) + 0.02:
			if float(s.y) > best:
				best = float(s.y)
	return best


func _ground_all_props(level: Node) -> void:
	var surfs := _ground_surfaces(level)
	var shadows: Array[Node3D] = []
	for n in level.find_children("ContactShadow*", "MeshInstance3D", true, false):
		shadows.append(n as Node3D)
	var grounded := 0
	for holder_path in ["Decor", "ForestRoute/Visual/Dressing", "Pond"]:
		var root_n := level.get_node_or_null(holder_path)
		if root_n == null:
			continue
		for p in root_n.find_children("*", "ForestProp", true, false):
			var fp := p as ForestProp
			if fp == null or not fp.upright:
				continue
			var target: Node3D = (fp.get_parent() as Node3D) if (fp.get_parent() != null and fp.get_parent().get_script() == SpriteMotionScript) else fp
			var fn := (fp.custom_texture.resource_path.get_file() if fp.custom_texture else fp.asset_key).to_lower()
			if fn.contains("pond_lily") or fn.contains("lily"):
				continue
			var world_p := target.position
			var cur: Node = target.get_parent()
			while cur != null and cur != level:
				if cur is Node3D:
					world_p += (cur as Node3D).position
				cur = cur.get_parent()
			var surf_y := _ground_height_at(surfs, world_p.x, world_p.z)
			var is_tree := fn.contains("tree_") or fn.contains("canopy_tree") or fn.contains("gnarled_tree") or fn.begins_with("pine") or fn.begins_with("oak")
			var sink := 0.10 if (is_tree and surf_y >= 1.0) else GROUND_SINK
			var want_y := surf_y - sink
			var needs_snap := false
			if is_tree:
				needs_snap = absf(world_p.y - want_y) > 0.02
			elif world_p.y > surf_y + 0.05:
				needs_snap = true
			elif surf_y < 0.5 and world_p.y >= 0.0 and (fn.contains("rock_basalt") or fn.contains("giant_root") or fn.contains("camp_")):
				needs_snap = true
			if needs_snap:
				var dy := want_y - world_p.y
				target.position.y += dy
				grounded += 1
				for sh in shadows:
					if is_instance_valid(sh) and absf(sh.position.x - target.position.x) < 0.08 and absf(sh.position.z - target.position.z) < 0.08 and absf(sh.position.y - world_p.y) < 0.12:
						sh.position.y = want_y + 0.025
	print("ground_all_props: snapped %d props to exact terrain surface" % grounded)


func _markers() -> void:
	var m := _node(scene_root, "Markers")
	_node(m, "Spawn", Vector3(0, 0.45, 15.3), Marker3D)
	_node(m, "CloneBay", Vector3(-2.0, 0.45, 16.3), Marker3D)
	_node(m, "PetPad", Vector3(1.9, 1.05, 16.3), Marker3D)
	var patrol := _node(m, "EnemyPatrol")
	_node(patrol, "A", Vector3(6.0, 0, -8.0), Marker3D)
	_node(patrol, "B", Vector3(10.5, 0, -7.6), Marker3D)


func _actors() -> void:
	var player: Node3D = load("res://scenes/actors/player.tscn").instantiate()
	player.name = "Player"
	player.position = Vector3(0, 0.45, 15.3)
	player.set("camera_path", NodePath("../CameraRig/Camera3D"))
	scene_root.add_child(player)
	var pet := _node(scene_root, "Pet", Vector3(1.9, 1.05, 16.3))
	pet.set_script(load("res://scripts/forest/pet_controller.gd"))
	var pet_vis := _motion_wrap(pet, "Visual", Vector3.ZERO, SpriteMotionScript.MotionMode.BOB_FLOAT, 0.09, 3.2)
	var spr := Sprite3D.new()
	spr.name = "Sprite"
	pet_vis.add_child(spr)
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color(0.45, 1.0, 0.8)
	glow.light_energy = 0.4
	glow.omni_range = 2.0
	pet.add_child(glow)
	var enemy: Node3D = load("res://scenes/actors/prototype_enemy.tscn").instantiate()
	enemy.name = "Enemy"
	enemy.position = Vector3(6.0, 0, -8.0)
	scene_root.add_child(enemy)
	var rig := _node(scene_root, "CameraRig")
	rig.set_script(load("res://scripts/world/camera_rig.gd"))
	rig.set("target_path", NodePath("../Player"))
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 10.8
	cam.current = true
	rig.add_child(cam)
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://scripts/ui/hud_1b.gd"))
	scene_root.add_child(hud)
	var fx := _node(scene_root, "FieldMarkers")
	fx.name = "FieldMarkers"
