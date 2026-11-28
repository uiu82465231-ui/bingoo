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

const OUT := "res://scenes/world/forest_landing.tscn"
const ShipVisual := preload("res://scripts/forest/ship_visual_builder.gd")
const SpriteMotionScript := preload("res://scripts/forest/sprite_motion.gd")

var scene_root: Node3D
var mats := {}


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
	var g := ShaderMaterial.new()
	g.shader = load("res://shaders/forest_ground.gdshader")
	mats.ground = g
	var path := ShaderMaterial.new()
	path.shader = load("res://assets/materials/forest_ground.gdshader")
	path.set_shader_parameter("color_a", Color(0.27, 0.21, 0.15))
	path.set_shader_parameter("color_b", Color(0.36, 0.28, 0.19))
	path.set_shader_parameter("moss", Color(0.22, 0.27, 0.17))
	path.set_shader_parameter("scale", 0.9)
	mats.path = path
	mats.rock = path.duplicate()
	mats.rock.set_shader_parameter("color_a", Color(0.16, 0.11, 0.2))
	mats.rock.set_shader_parameter("color_b", Color(0.46, 0.37, 0.52))
	mats.moss = path.duplicate()
	mats.moss.set_shader_parameter("color_a", Color(0.08, 0.16, 0.14))
	mats.moss.set_shader_parameter("color_b", Color(0.27, 0.42, 0.26))
	mats.hull = ShipVisual.make_hull_material(true)
	mats.deck = ShipVisual.make_deck_material()
	mats.amber = _std(Color(1.0, 0.6, 0.15), Color(1.0, 0.55, 0.12), 2.0)
	mats.ramp = ShipVisual.make_ramp_material()
	mats.mint = _std(Color(0.4, 1.0, 0.8), Color(0.35, 1.0, 0.75), 2.5)
	mats.lever = _std(Color(0.3, 0.22, 0.14))
	var w := ShaderMaterial.new()
	w.shader = load("res://shaders/pond_water.gdshader")
	mats.water = w


func _environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.06, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.48, 0.68)
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	scene_root.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation = Vector3(deg_to_rad(-58), deg_to_rad(28), 0)
	moon.light_color = Color(0.6, 0.7, 1.0)
	moon.light_energy = 0.32
	moon.shadow_enabled = true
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


func _sprite_prop(parent: Node, n: String, tex_path: String, pos: Vector3, ps: float, flip := false, shaded := true) -> ForestProp:
	var p := ForestProp.new()
	p.name = n
	p.custom_texture = load(tex_path)
	p.smooth_alpha = true
	p.pixel_size = ps
	p.flip = flip
	p.shaded = shaded
	p.position = pos
	parent.add_child(p)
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
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = shadow
	parent.add_child(l)
	return l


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

func _ground(level: Node) -> void:
	var ground := _box(level, "Ground", Vector3(0, -0.5, 1.5), Vector3(42, 1, 34), null)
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
			var mi := MeshInstance3D.new()
			mi.name = "Tile_%d_%d" % [ix, iz]
			var pm := PlaneMesh.new()
			pm.size = Vector2(7, 6.8)
			pm.material = mats.ground
			mi.mesh = pm
			mi.position = Vector3(-21 + 3.5 + ix * 7, -0.5, -15.5 + 3.4 + iz * 6.8)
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
	# Forest walls and the central ridge (raised ground, not climbable).
	_box(b, "WestForest", Vector3(-14.5, 0.7, 1.5), Vector3(13, 1.4, 34), mats.moss)
	_box(b, "EastForest", Vector3(20.25, 0.7, 1.5), Vector3(1.5, 1.4, 34), mats.moss)
	_box(b, "NorthForest", Vector3(5.75, 0.7, -14.0), Vector3(27.5, 1.4, 3.0), mats.moss)
	_box(b, "NorthEastRocks", Vector3(13.75, 0.7, -11.0), Vector3(11.5, 1.4, 3.0), mats.rock)
	_box(b, "SouthEastForest", Vector3(14.25, 0.7, 12.25), Vector3(10.5, 1.4, 12.5), mats.moss)
	_box(b, "SouthEdge", Vector3(0.5, 0.7, 18.75), Vector3(17, 1.4, 0.5), mats.moss)
	_box(b, "Ridge", Vector3(3.0, 0.8, -1.0), Vector3(16, 1.6, 9), mats.rock)
	var top := _box(b, "RidgeMoss", Vector3(3.0, 1.62, -1.0), Vector3(15.6, 0.04, 8.6), mats.moss, false)
	top.name = "RidgeMoss"


func _pond(level: Node) -> void:
	var pond := _node(level, "Pond", Vector3(13.5, 0, -1.0))
	# Invisible edge collider: the water is scenery, the bank is the boundary.
	_box(pond, "Bank", Vector3(0, 0.6, 0), Vector3(5, 1.2, 10), null)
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
	var lily_idx := 0
	for lp in [
		[Vector3(-0.9, 0.06, -2.5), false, 0.0],
		[Vector3(0.8, 0.06, -0.4), true, 1.4],
		[Vector3(-0.6, 0.06, 2.2), false, 2.8],
		[Vector3(0.7, 0.06, 3.6), true, 4.1],
	]:
		var lm := _motion_wrap(pond, "PondLilies%d" % lily_idx, lp[0], SpriteMotionScript.MotionMode.BOB_FLOAT, 0.02, 1.6, lp[2])
		var lprop := _sprite_prop(lm, "Prop", "res://assets/sprites/starlit_1b/prop_pond_lilies.png", Vector3.ZERO, 0.0028, lp[1], false)
		lprop.cast_shadow = false
		lily_idx += 1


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
	_omni(ship, "RampLight", Vector3(0, 1.3, 11.8), Color(1.0, 0.65, 0.3), 1.4, 4.5)
	# Stations (2.5D props + Godot colliders + interaction points + signs).
	var st := _node(ship, "BatteryStation", Vector3(-2.3, 0.45, 13.75))
	var st_vis := _motion_wrap(st, "Visual", Vector3.ZERO, SpriteMotionScript.MotionMode.PULSE_BREATHE, 0.025, 2.2)
	_sprite_prop(st_vis, "Prop", "res://assets/sprites/starlit_1b/station_battery.png", Vector3.ZERO, 0.0036)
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
	_sprite_prop(locker, "Prop", "res://assets/sprites/starlit_1b/station_cargo.png", Vector3.ZERO, 0.0030)
	_box(locker, "Body", Vector3(0, 0.45, -0.05), Vector3(1.2, 0.9, 0.7), null)
	_interact(locker, "Use", "locker", "cargo_locker", "Cargo locker", Vector3(-0.1, 0, 0.75), 1.5)
	_label(locker, "Sign", "CARGO", Vector3(0, 2.65, 0))
	var clone := _node(ship, "CloneBay", Vector3(-2.55, 0.45, 17.25))
	var clone_vis := _motion_wrap(clone, "Visual", Vector3.ZERO, SpriteMotionScript.MotionMode.PULSE_BREATHE, 0.025, 2.2, 1.4)
	_sprite_prop(clone_vis, "Prop", "res://assets/sprites/starlit_1b/station_clone_bay.png", Vector3.ZERO, 0.0036)
	_box(clone, "Body", Vector3(0, 1.0, 0), Vector3(0.9, 2.0, 0.7), null)
	_label(clone, "Sign", "CLONE BAY", Vector3(0, 2.7, 0))
	var pad := _node(ship, "PetPad", Vector3(1.9, 0.46, 16.3))
	_sprite_prop(pad, "Prop", "res://assets/sprites/starlit_1b/station_pet_pad.png", Vector3(0, 0.01, 0), 0.0030, false, false)
	_interact(pad, "Use", "pet_pad", "pet_pad", "Pet pad", Vector3.ZERO, 1.4)
	_label(pad, "Sign", "PET PAD", Vector3(0, 1.9, 0), Color(0.55, 1.0, 0.85))
	# Outside: supply crates and amber lanterns at the landing.
	_prop(ship, "CrateW", "forest/drop_crate", Vector3(-5.2, 0, 13.6), 0.0031)
	_prop(ship, "CrateE", "forest/drop_crate", Vector3(5.0, 0, 14.4), 0.0031, true)
	_cylinder_body(ship, "CrateWBody", Vector3(-5.2, 0, 13.6), 0.5, 0.7)
	_cylinder_body(ship, "CrateEBody", Vector3(5.0, 0, 14.4), 0.5, 0.7)


func _shortcut(level: Node) -> void:
	var sc := _node(level, "Shortcut")
	var gate := _node(sc, "Gate", Vector3(-6.5, 0, -1.0))
	gate.set_script(load("res://scripts/forest/shortcut_gate.gd"))
	var blocker := _box(gate, "Blocker", Vector3(0, 1.25, 0), Vector3(3.2, 2.5, 0.6), null)
	blocker.name = "Blocker"
	_prop(gate, "Closed", "set/shortcut_closed", Vector3.ZERO, 0.0096)
	var open_art := _prop(gate, "Open", "set/shortcut_open", Vector3.ZERO, 0.0096)
	open_art.visible = false
	var veil := MeshInstance3D.new()
	veil.name = "VineArchVeil"
	var veil_quad := QuadMesh.new()
	veil_quad.size = Vector2(3.1, 1.9)
	var veil_mat := ShaderMaterial.new()
	veil_mat.shader = load("res://shaders/vine_arch_glow.gdshader")
	veil_quad.material = veil_mat
	veil.mesh = veil_quad
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.position = Vector3(0.0, 2.05, 0.18)
	gate.add_child(veil)
	for idx in 2:
		var vx := -0.85 if idx == 0 else 0.85
		var vine_m := _motion_wrap(gate, "HangingVines%d" % idx, Vector3(vx, 1.55, 0.2),
			SpriteMotionScript.MotionMode.WIND_SWAY, 0.04, 1.8, float(idx) * 1.3)
		_sprite_prop(vine_m, "Prop", "res://assets/sprites/starlit_1b/prop_hanging_vines.png", Vector3.ZERO, 0.0032, idx == 1)
	var ml := _omni(gate, "MarkerLight", Vector3(0, 2.4, 0.4), Color(0.4, 1.0, 0.8), 1.8, 5.0)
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
	_omni(sc, "MintGlow", Vector3(-4.6, 0.8, 4.2), Color(0.4, 1.0, 0.85), 1.1, 3.5)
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
	_prop(d, "RockMarker", "forest/rock", Vector3(2.6, 0, 4.2), 0.0045)
	_prop(d, "TrailSign", "set/trail_marker", Vector3(3.6, 0, 5.6), 0.0047)
	_prop(d, "LanternEntry", "set/route_lantern", Vector3(15.4, 0, 5.6), 0.005)
	_omni(d, "LanternEntryLight", Vector3(15.4, 1.3, 5.6), Color(1.0, 0.7, 0.35), 1.0, 3.5)
	_prop(d, "LanternNorth", "set/route_lantern", Vector3(19.0, 0, -8.8), 0.005, true)
	_omni(d, "LanternNorthLight", Vector3(19.0, 1.3, -8.8), Color(1.0, 0.7, 0.35), 0.9, 3.5)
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
		_sprite_prop(n, "Prop",
			"res://assets/sprites/starlit_1b/ore_violet.png" if violet else "res://assets/sprites/starlit_1b/ore_cyan.png",
			Vector3(0, 0, -0.1), 0.0026 if violet else 0.0025)
		_omni(n, "Glow", Vector3(0, 0.7, 0.2), Color(0.75, 0.4, 1.0) if violet else Color(0.3, 1.0, 0.9), 1.3 if violet else 0.9, 3.5)
		_cylinder_body(n, "Body", Vector3(0, 0, -0.2), 0.45, 0.9)


func _decor(level: Node) -> void:
	var d := _node(level, "Decor")
	# Break up the straight front lip of the ridge and the landing-side walls.
	# The dressing sits on the blocked side of each existing collider.
	var edge := _node(d, "ForestEdge")
	for point in [Vector3(-4.4, 1.6, 3.1), Vector3(-1.5, 1.6, 3.25),
			Vector3(2.3, 1.6, 3.0), Vector3(5.7, 1.6, 3.3), Vector3(9.1, 1.6, 2.8),
			Vector3(-8.6, 1.4, 9.7), Vector3(-8.4, 1.4, 14.2),
			Vector3(9.5, 1.4, 7.0), Vector3(9.4, 1.4, 11.5), Vector3(9.7, 1.4, 15.4)]:
		var index := edge.get_child_count()
		_sprite_prop(edge, "Fern%d" % index, "res://assets/sprites/starlit_1b/prop_alien_ferns.png",
			point, 0.005 + (index % 3) * 0.0006, index % 2 == 0)
	for point in [Vector3(-3.3, 0.1, 3.5), Vector3(0.5, 0.1, 3.45),
			Vector3(4.4, 0.1, 3.5), Vector3(8.2, 0.1, 3.4)]:
		_prop(edge, "Rock%d" % edge.get_child_count(), "forest/rock", point, 0.007)
	var i := 0
	for z in [-13.0, -9.0, -5.0, -1.0, 3.0, 7.0, 11.0, 15.0]:
		_prop(d, "TreeW%d" % i, "set/canopy_tree", Vector3(-10.0, 1.4, z), 0.012, i % 2 == 0)
		i += 1
	for x in [-6.0, -1.0, 4.0, 9.0, 14.0, 18.5]:
		_prop(d, "TreeN%d" % i, "set/canopy_tree", Vector3(x, 1.4, -14.2), 0.012, i % 2 == 1)
		i += 1
	for p in [Vector3(-1.5, 1.6, -3.0), Vector3(3.0, 1.6, 0.8), Vector3(7.5, 1.6, -3.2)]:
		_prop(d, "TreeRidge%d" % i, "set/canopy_tree", p, 0.011, i % 2 == 0)
		i += 1
	for p in [Vector3(12.5, 1.4, 9.0), Vector3(17.0, 1.4, 13.0), Vector3(11.5, 1.4, 16.0)]:
		_prop(d, "TreeSE%d" % i, "set/canopy_tree", p, 0.011, i % 2 == 1)
		i += 1
	for f in [Vector3(-7.6, 0, 6.5), Vector3(-7.4, 0, 12.2), Vector3(8.4, 0, 7.0), Vector3(-7.7, 0, -6.4),
			Vector3(-4.6, 0, -5.9), Vector3(10.6, 0, -9.0), Vector3(-6.8, 0, -11.6), Vector3(7.5, 0, -11.8)]:
		_prop(d, "Fern%d" % i, "forest/fern", f, 0.0037, i % 2 == 0)
		i += 1
	for r in [Vector3(-7.8, 0, 2.6), Vector3(-4.8, 0, -4.6), Vector3(19.0, 0, 3.6), Vector3(16.3, 0, -5.2)]:
		_prop(d, "Rock%d" % i, "forest/rock", r, 0.004, i % 2 == 1)
		i += 1
	_prop(d, "Stump", "forest/fungal_stump", Vector3(-3.6, 0, -11.8), 0.0041)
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
	_prop(d, "LanternW", "set/route_lantern", Vector3(-6.8, 0, 11.8), 0.005)
	_prop(d, "LanternE", "set/route_lantern", Vector3(7.6, 0, 11.6), 0.005, true)
	_omni(d, "LanternWLight", Vector3(-6.8, 1.3, 11.8), Color(1.0, 0.7, 0.35), 1.1, 4.5)
	_omni(d, "LanternELight", Vector3(7.6, 1.3, 11.6), Color(1.0, 0.7, 0.35), 1.1, 4.5)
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
		_sprite_prop(d, "CampLantern%d" % camp_idx, "res://assets/sprites/starlit_1b/prop_camp_lantern.png", cl[0], 0.0028, cl[1], false)
		_omni(d, "CampLanternLight%d" % camp_idx, cl[0] + Vector3(0.0, 0.85, 0.0), Color(1.0, 0.72, 0.34), 1.0, 4.5)
		camp_idx += 1
	var spores := _node(d, "ForestSpores", Vector3(0.0, 1.2, -2.0))
	spores.set_script(load("res://scripts/forest/forest_spores.gd"))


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
	cam.size = 16.0
	cam.current = true
	rig.add_child(cam)
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://scripts/ui/hud_1b.gd"))
	scene_root.add_child(hud)
	var fx := _node(scene_root, "FieldMarkers")
	fx.name = "FieldMarkers"
