class_name FrontierController
extends Node3D
## Phase 4I Seeded Frontier World Controller owned by ForestLanding.
## Manages the Frontier Gate landmark at (36, 0, 5), bounded 3x3 chunk streaming
## (pre-loading floor & colliders ahead of Explorer/Rover/Drone), 3 visually
## distinct biomes using existing Semi-Pixel HD-2D sprites, SWIM pools, and
## deterministic resource nodes backed by FrontierState delta persistence.

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const FrontierGroundShader := preload("res://shaders/frontier_ground.gdshader")
const FrontierPondShader := preload("res://shaders/frontier_pond.gdshader")

const NIGHT_DIR := "res://assets/sprites/starlit_night/"
const LOAD_RADIUS_CHUNKS := 1        # 3x3 neighborhood (strictly <= 9 active chunks)
const UNLOAD_RADIUS_CHUNKS := 1      # Unload immediately outside 3x3 window
const SEPARATION_M := 1.2
## Sprint 11: chunk ring streamed around the explorer (1 = 3 x 3, the shipped window; CameraControlS11 sets 2 = 5 x 5 only while
## the player zooms far out, so the edge of the view never shows unloaded ground).
var view_radius_chunks := 1
const MAX_WILDLIFE_TOTAL := 3        # Strict global cap across all resident chunks (Sprint 11 Calm Planet: was 10; x life_density)
const GROUND_SINK := 0.04

const BIOME_COLORS := {
	"giant_root_forest": Color(0.11, 0.16, 0.21),
	"biolum_wetlands": Color(0.08, 0.19, 0.22),
	"crystal_highlands": Color(0.14, 0.13, 0.24),
	"crater_plains": Color(0.24, 0.245, 0.285),   # Sprint 12A pale slate regolith
}

var host        # ForestLanding
var gate_root: Node3D
var chunks_root: Node3D
var resident: Dictionary = {}        # canonical "cx,cz" -> {root, spec, node_vis, creatures, offset}
## Sprint 2 toroidal overworld: one ground material per image offset (Vector3i lattice index),
## so a chunk drawn across a seam samples its canonical ground pattern.
var _ground_mats: Dictionary = {}
var rebases := 0                     # chunks moved to another image offset (seam crossings)
var loads := 0
var unloads := 0
var _tex_cache: Dictionary = {}
var _ground_mat: ShaderMaterial
var _pond_mat: ShaderMaterial
var _road_mat: StandardMaterial3D
var _elapsed := 0.0
var _entered_toast_shown := false
var _bal_loads := -1
var _bal_unloads := -1
## Sprint 3: hostile / neutral alien fauna (own spawn list and cap, see FaunaControllerS3).
var fauna_s3: FaunaControllerS3
## Sprint 7: colossal megafauna (own group "megafauna_s7", own cap of 3; MegafaunaControllerS7).
var megafauna_s7: MegafaunaControllerS7
## Sprint 5: 3D destructible props / scenery built per chunk (counts for diagnostics) and the dest5 revision last synced.
var s5_props_built := 0
var s5_decor_built := 0
var _s5_rev := -1


func setup(p_host) -> void:
	host = p_host
	_road_mat = StandardMaterial3D.new()
	_road_mat.albedo_color = Color(0.19, 0.17, 0.19)
	_road_mat.roughness = 0.94
	chunks_root = Node3D.new()
	chunks_root.name = "FrontierChunks"
	add_child(chunks_root)
	fauna_s3 = FaunaControllerS3.new(host, self)
	megafauna_s7 = MegafaunaControllerS7.new()
	add_child(megafauna_s7)
	megafauna_s7.setup(host)
	_build_frontier_gate()


func _ensure_materials() -> void:
	if _ground_mat == null:
		_ground_mat = _ground_mat_for(Vector3.ZERO)
	if _pond_mat == null:
		_pond_mat = ShaderMaterial.new()
		_pond_mat.shader = FrontierPondShader


## Ground material for chunks drawn at image `offset` (a whole lattice vector, ZERO = canonical).
func _ground_mat_for(offset: Vector3) -> ShaderMaterial:
	# Sprint 12B: one material per stream image; the biome palette rides in the floor mesh vertex colours (biome_weights)
	var key := Vector3i(roundi(offset.x / WorldWrap.WIDTH), 0, roundi(offset.z / WorldWrap.HEIGHT))
	if _ground_mats.has(key):
		return _ground_mats[key]
	var m := ShaderMaterial.new()
	m.shader = FrontierGroundShader
	m.set_shader_parameter("wrap_offset", Vector2(offset.x, offset.z))
	m.set_shader_parameter("wrap_min", Vector2(WorldWrap.MIN_X, WorldWrap.MIN_Z))
	m.set_shader_parameter("wrap_size", Vector2(WorldWrap.WIDTH, WorldWrap.HEIGHT))
	m.set_shader_parameter("biome_weights", true)
	_ground_mats[key] = m
	return m


## Sprint 2: the chunks to show around raw chunk `center` (3x3, wrapped): canonical key -> [Vector2i, offset].
static func window_around(center: Vector2i, radius: int = LOAD_RADIUS_CHUNKS) -> Dictionary:
	var out := {}
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var raw := Vector2i(center.x + dx, center.y + dz)
			var c := WorldWrap.wrap_chunk(raw.x, raw.y)
			if FrontierState.has_frontier_floor(c.x, c.y):
				out[FrontierState.chunk_key(c.x, c.y)] = [c, WorldWrap.chunk_image_offset(raw.x, raw.y)]
	return out


## Sprint 2: load (or move) canonical chunk `c` so it is drawn at image `offset`.
func _show_chunk(c: Vector2i, offset: Vector3) -> void:
	var k := FrontierState.chunk_key(c.x, c.y)
	if resident.has(k):
		_set_chunk_offset(resident[k], offset)
	else:
		_load_chunk(c.x, c.y, offset)


func _set_chunk_offset(rec: Dictionary, offset: Vector3) -> void:
	var cur: Vector3 = rec.get("offset", Vector3.ZERO)
	if cur == offset:
		return
	rec["offset"] = offset
	rebases += 1
	var root: Node3D = rec.root
	if not is_instance_valid(root):
		return
	root.position = offset
	var floor_body := root.get_node_or_null("Floor")
	if floor_body != null:
		var gm := _ground_mat_for(offset)
		for ch in floor_body.get_children():
			if ch is MeshInstance3D:
				(ch as MeshInstance3D).material_override = gm
	# Physics bodies moved by their parent: drop the interpolated previous transform
	# and flush transforms synchronously so same-frame raycasts see the moved floor immediately.
	root.reset_physics_interpolation()
	root.force_update_transform()
	for sb in root.find_children("*", "StaticBody3D", true, false):
		var body := sb as StaticBody3D
		body.force_update_transform()
		PhysicsServer3D.body_set_state(body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, body.global_transform)


## Image offset a resident chunk is drawn at (ZERO when canonical or not resident).
func chunk_offset(k: String) -> Vector3:
	return resident.get(k, {}).get("offset", Vector3.ZERO)


func on_home() -> bool:
	return host != null and host.state.planet_id == Phase2BState.HOME


func _tex(fname: String) -> Texture2D:
	if not _tex_cache.has(fname):
		var p := NIGHT_DIR + fname
		_tex_cache[fname] = load(p) if ResourceLoader.exists(p) else null
	return _tex_cache[fname]


func _build_frontier_gate() -> void:
	gate_root = Node3D.new()
	gate_root.name = "FrontierGate"
	add_child(gate_root)

	# Seamless static bridge floor joining QuarryPit (x=36) and Chunk (0,0) in both directions
	var bridge := StaticBody3D.new()
	bridge.name = "GateBridge"
	bridge.collision_layer = 1
	bridge.add_to_group("frontier_floor")
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.4, 0.4, 7.2)
	cs.shape = bx
	cs.position = Vector3(36.0, -0.2, 5.0)
	bridge.add_child(cs)
	var mesh := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(3.4, 0.06, 5.2)
	mesh.mesh = pm
	mesh.position = Vector3(36.0, -0.02, 5.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.22, 0.20)
	mesh.material_override = mat
	bridge.add_child(mesh)
	gate_root.add_child(bridge)

	# Twin amber night-visible landmark pylons flanking the Frontier Gate (visible returning at night)
	for gz in [2.3, 7.7]:
		var pylon := Node3D.new()
		pylon.position = Vector3(36.0, 0.0, gz)
		gate_root.add_child(pylon)
		var spr := Sprite3D.new()
		spr.texture = _tex("marker_lamp.png")
		spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr.pixel_size = 0.018
		spr.position = Vector3(0.0, 0.9, 0.0)
		pylon.add_child(spr)
		var gl := Sprite3D.new()
		gl.texture = _tex("marker_lamp_glow.png")
		gl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		gl.pixel_size = 0.018
		gl.position = Vector3(0.0, 0.9, 0.02)
		gl.shaded = false
		pylon.add_child(gl)
		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 1.4, 0.0)
		light.light_color = Color(1.0, 0.72, 0.28)
		light.omni_range = 6.5
		light.light_energy = 1.4
		pylon.add_child(light)

	var lbl := Label3D.new()
	lbl.text = "FRONTIER GATE  →  SEEDED EXPANSE\n← RIDGE & SHIP"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.011
	lbl.font_size = 24
	lbl.outline_size = 8
	lbl.modulate = Color(1.0, 0.86, 0.52)
	lbl.position = Vector3(36.0, 2.35, 5.0)
	lbl.no_depth_test = true
	gate_root.add_child(lbl)


# --- Streaming & Floor Preparation -----------------------------------------

func ensure_floor_for(pos: Vector3) -> void:
	if not on_home():
		return
	if not FrontierState.is_in_frontier(WorldWrap.wrap_pos(pos)):
		return
	host.state.frontier.ensure_seed()
	# Sprint 2: neighbours across a seam load as images of the canonical chunks beyond it.
	var win := window_around(FrontierState.world_to_chunk(pos))
	for k in win:
		_show_chunk(win[k][0], win[k][1])


func clear_all_chunks() -> void:
	for k in resident.keys():
		var rec: Dictionary = resident[k]
		if is_instance_valid(rec.root):
			rec.root.queue_free()
		unloads += 1
	resident.clear()


func apply_world() -> void:
	clear_all_chunks()
	_s5_rev = -1
	if megafauna_s7 != null:
		megafauna_s7.apply_world()
	_entered_toast_shown = host.state.frontier.world_seed > 0
	var surface_vis: bool = on_home() and not host.state.cave.in_cave and not host.state.in_dungeon()
	if gate_root:
		gate_root.visible = surface_vis
	if chunks_root:
		chunks_root.visible = surface_vis
	if surface_vis and host.player:
		ensure_floor_for(host.player.global_position)


func _in_safe_ship_core(pt: Vector3) -> bool:
	return not FrontierState.is_in_frontier(pt) and pt.x < 18.0 and pt.x > -18.0 and pt.z > -14.0 and pt.z < 17.5


func _near_frontier_perimeter(pt: Vector3) -> bool:
	return FrontierState.is_in_frontier(WorldWrap.wrap_pos(pt)) or pt.x >= 22.0 or pt.z >= 17.5 or pt.z <= -22.0 or pt.x <= -18.0


func tick(delta: float) -> void:
	if megafauna_s7 != null:
		megafauna_s7.tick(delta)   # Sprint 7: hides / frees itself off the home surface
	# 4Y Issue M: wildlife clock and movement stand still under any blocking modal.
	var frozen := ModalFreeze.frozen_host(host)
	if not frozen:
		_elapsed += delta
	var home := on_home()
	var in_cave: bool = home and (host.state.cave.in_cave or host.state.in_dungeon())
	if gate_root:
		gate_root.visible = home and not in_cave
	if chunks_root:
		chunks_root.visible = home and not in_cave
	if not home:
		if not resident.is_empty():
			clear_all_chunks()
		return
	if in_cave:
		return
	if host.state.dest5 != null and host.state.dest5.rev != _s5_rev:
		sync_all_s5()

	var p: Vector3 = host.player.global_position
	var sp := p
	var drone_active := false
	if host.drone_ctl and host.drone_ctl.flying() and host.drone_ctl.body:
		drone_active = true
		var dp: Vector3 = host.drone_ctl.body.global_position
		if FrontierState.is_in_frontier(WorldWrap.wrap_pos(dp)) or dp.x > sp.x:
			sp = dp

	# Pre-load Frontier gateway & border chunks whenever approaching Frontier or outside core
	# Sprint 2: `want` maps canonical chunk keys to [Vector2i canonical chunk, image offset];
	# chunks beyond a seam are images of the canonical ones on the far side of the planet.
	var want := {}
	if _near_frontier_perimeter(sp):
		var center_c := FrontierState.world_to_chunk(sp)
		# Clamp initial anchor to (0,0) when approaching gate from west inside QuarryPit
		if not FrontierState.is_in_frontier(sp) and sp.x < FrontierState.ORIGIN.x and sp.z >= -3.0 and sp.z <= 13.0 \
				and WorldWrap.is_canonical(sp):
			center_c = Vector2i(0, 0)
		want = window_around(center_c, view_radius_chunks)

	# CRITICAL: While Drone flies away, keep Explorer's standing chunk pinned so Explorer NEVER loses floor!
	if drone_active and FrontierState.is_in_frontier(p):
		var pc := FrontierState.world_to_chunk(p)
		if FrontierState.has_frontier_floor(pc.x, pc.y):
			want[FrontierState.chunk_key(pc.x, pc.y)] = [pc, Vector3.ZERO]

	# First entry into Frontier: assign seed once & autosave!
	if FrontierState.is_in_frontier(p):
		var fs: FrontierState = host.state.frontier
		var first_seed: bool = fs.world_seed == 0
		var seed_val: int = fs.ensure_seed()
		var cur_c := FrontierState.world_to_chunk(p)
		var newly_disc: bool = fs.mark_discovered(cur_c.x, cur_c.y)
		if first_seed or not _entered_toast_shown:
			_entered_toast_shown = true
			host.hud.show_toast("Entered Seeded Frontier (Seed #%d · v%d)" % [seed_val, fs.generator_version], 3.2)
			if first_seed:
				host._autosave("frontier_seed")
		elif newly_disc:
			var k := FrontierState.chunk_key(cur_c.x, cur_c.y)
			var bname := BiomeMapS12.display_name(String(resident.get(k, {}).get("spec", {}).get("biome", "frontier")))
			host.hud.show_toast("Discovered Frontier (%d, %d) · %s" % [cur_c.x, cur_c.y, bname], 2.2)

	# Load desired chunks (only when seed exists or approaching gate / already in Frontier)
	if not want.is_empty():
		var fs2: FrontierState = host.state.frontier
		var load_seed: bool = fs2.world_seed > 0 or p.x >= 26.0 or FrontierState.is_in_frontier(sp)
		if load_seed:
			for k in want:
				_show_chunk(want[k][0], want[k][1])

	# Unload chunks not in `want` (or all chunks when safely back at Ship/Landing Clearing)
	var to_unload := []
	var ship_core := _in_safe_ship_core(p) and (not drone_active or _in_safe_ship_core(sp))
	for k in resident:
		if ship_core or not want.has(k):
			to_unload.append(k)
	for k in to_unload:
		var rec: Dictionary = resident[k]
		if is_instance_valid(rec.root):
			rec.root.queue_free()
		resident.erase(k)
		unloads += 1

	if loads != _bal_loads or unloads != _bal_unloads:
		_bal_loads = loads
		_bal_unloads = unloads
		var sc := FrontierState.world_to_chunk(sp)
		_rebalance_wildlife(WorldWrap.wrap_chunk(sc.x, sc.y))
		if fauna_s3 != null:
			fauna_s3.rebalance(WorldWrap.wrap_chunk(sc.x, sc.y))

	# Sync depleted/regenerated node visuals & tick chunk-owned wildlife in resident chunks
	for k in resident:
		_sync_chunk_nodes(resident[k])
		if not frozen:
			# Wildlife runs in its chunk's canonical (local) frame: the explorer is moved into it.
			_tick_chunk_wildlife(resident[k], delta, p - chunk_offset(k))
	if fauna_s3 != null:
		fauna_s3.tick(delta)


func _load_chunk(cx: int, cz: int, offset: Vector3 = Vector3.ZERO) -> void:
	var k := FrontierState.chunk_key(cx, cz)
	if resident.has(k):
		_set_chunk_offset(resident[k], offset)
		return
	_ensure_materials()
	var spec: Dictionary = host.state.frontier.generate_chunk_spec(cx, cz)
	var floor_rects: Array = spec.get("floor_rects", [])
	if floor_rects.is_empty():
		return
	# Sprint 5: stable prop indices for the DestructibleWorldS5 keys ("cx:cz:idx"), taken before any filtering below.
	var gen_spec: Dictionary = spec
	var src_props: Array = spec.get("props", [])
	for pi in src_props.size():
		var pdict: Dictionary = src_props[pi]
		pdict["s5_idx"] = pi
	# Phase 4T: the chunk's terrain feature (seeded; suppressed over old bases). Its extra resource
	# nodes join the chunk's node list (same harvest rules, own ids); decorative props inside its
	# footprint are hidden (landmarks never are).
	var feature: Dictionary = host.state.exp4t.feature_at(cx, cz) if host.state.exp4t != null else {}
	if not feature.is_empty():
		spec = spec.duplicate()
		var fr4: Rect2 = (feature.rect as Rect2).grow(0.4)
		spec.props = (spec.props as Array).filter(func(pr: Dictionary) -> bool:
			return String(pr.kind) in FrontierFeatures.LANDMARK_PROPS or not fr4.has_point(Vector2((pr.position as Vector3).x, (pr.position as Vector3).z)))
		var merged: Array = (spec.nodes as Array).duplicate()
		merged.append_array(feature.nodes)
		spec.nodes = merged
	var root := Node3D.new()
	root.name = "Frontier_" + k.replace(",", "_").replace("-", "m")
	# Sprint 2: children keep canonical local coordinates; the root carries the seam image offset.
	root.position = offset
	chunks_root.add_child(root)

	var rect: Rect2 = spec.rect
	var center := rect.get_center()
	var biome := String(spec.biome)

	# 1. Seamless world-XZ ground mesh + collider for every walkable sub-rect (zero seam cracks & seamless material!)
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.collision_layer = 1
	floor_body.add_to_group("frontier_floor")
	var pal := BiomeMeshS12.weights_around(cx, cz, host.state.frontier.world_seed)   # Sprint 12B biome palettes (3 m edge blend)
	for r_idx in range(floor_rects.size()):
		var fr: Rect2 = floor_rects[r_idx]
		var fcenter := fr.get_center()
		var cs := CollisionShape3D.new()
		cs.name = "Col_%d" % r_idx
		var bx := BoxShape3D.new()
		bx.size = Vector3(fr.size.x + 0.16, 0.4, fr.size.y + 0.16)
		cs.shape = bx
		cs.position = Vector3(fcenter.x, -0.2, fcenter.y)
		floor_body.add_child(cs)

		var fm := MeshInstance3D.new()
		fm.name = "Mesh_%d" % r_idx
		fm.mesh = BiomeMeshS12.floor_mesh(fr, rect, pal)
		fm.material_override = _ground_mat_for(offset)
		floor_body.add_child(fm)
	root.add_child(floor_body)

	# 1b. Sprint 2: no outer world boundary. The grid wraps (WorldWrap): beyond chunk +-MAX_COORD the
	# chunks of the opposite edge are streamed as images, so there is never a wall or a void edge.

	# 2. Main amber trail strip (continuous across chunks, clear Rover & Explorer corridor)
	if spec.has_road:
		var road := MeshInstance3D.new()
		var rm := PlaneMesh.new()
		rm.size = Vector2(FrontierState.CHUNK_SIZE + 0.08, 3.6)
		road.mesh = rm
		road.position = Vector3(center.x, 0.012, 5.0)
		road.material_override = _road_mat
		root.add_child(road)

	# 3. Organic curved-shoreline Bioluminescent Wetlands pond (EXACT shader match to FrontierState.pond_radial!)
	var wr: Rect2 = spec.water_rect
	if wr.size.x > 0.0:
		var pool := MeshInstance3D.new()
		pool.name = "CurvedPond"
		var pm := PlaneMesh.new()
		pm.size = Vector2(wr.size.x, wr.size.y)
		pool.mesh = pm
		pool.position = Vector3(wr.get_center().x, 0.025, wr.get_center().y)
		pool.material_override = _pond_mat
		root.add_child(pool)
		var plight := OmniLight3D.new()
		plight.name = "PondGlow"
		plight.position = Vector3(wr.get_center().x, 1.1, wr.get_center().y)
		plight.light_color = Color(0.26, 0.90, 0.84)
		plight.omni_range = 6.0
		plight.light_energy = 0.85
		root.add_child(plight)

	# 3b. Sprint 12B: the Shallow Sea (sea sheet, islands, crags, sandbars, beaches) and the Crater Plains impact craters.
	# Shared cached meshes / materials / shapes (BiomeMeshS12), no light, no script.
	if bool(spec.get("sea", false)):
		BiomeMeshS12.build_sea(root, spec.sea_layout)
	for cr in spec.get("craters", []):
		BiomeMeshS12.build_crater(root, cr)

	# 4. Rich biome-distinct props, shoreline rocks, reeds, floating lilies & landmarks.
	# Sprint 5: trees, rocks, outcrops and crystal spires are 3D choppable / minable models (DestructiblePropS5), not sprites.
	var s5_props := {}
	for pr in spec.props:
		var pkind := String(pr.kind)
		var ppos: Vector3 = pr.position
		var s5k := DestructibleWorldS5.legacy_kind(pkind)
		if s5k != "":
			var s5_key := DestructibleWorldS5.make_key(cx, cz, int(pr.get("s5_idx", 0)))
			var road_c := bool(spec.has_road) and absf(ppos.z - 5.0) < 2.2
			_add_s5_prop(root, s5_props, s5_key, s5k, ppos, _s5_yaw(s5_key), 0.92 + 0.16 * _s5_unit(s5_key, 7), not road_c)
			continue
		var fname := "tree_crescent_a.png"
		var gname := "tree_crescent_a_glow.png"
		var psize := 0.021
		var py := 1.35
		match pkind:
			"trail_lamp":
				fname = "marker_lamp.png"; gname = "marker_lamp_glow.png"; psize = 0.016; py = 0.75
			"giant_tree":
				fname = "tree_giant_a.png"; gname = "tree_giant_a_glow.png"; psize = 0.024; py = 1.65
			"root_arch":
				fname = "tree_crescent_b.png"; gname = "tree_crescent_b_glow.png"; psize = 0.024; py = 1.55
			"flora_cups":
				fname = "plant_cups.png"; gname = "plant_cups_glow.png"; psize = 0.013; py = 0.45
			"flora_fibers":
				fname = "plant_fibers.png"; gname = "plant_fibers_glow.png"; psize = 0.014; py = 0.48
			"flora_fins":
				fname = "plant_fins.png"; gname = "plant_fins_glow.png"; psize = 0.014; py = 0.50
			"reed":
				fname = "wetland_reed_glow.png"; gname = "wetland_reed_glow_glow.png"; psize = 0.016; py = 0.68
			"pond_lily":
				fname = "pond_lily_glow.png"; gname = "pond_lily_glow_glow.png"; psize = 0.012; py = 0.09
			"shore_rock":
				fname = "rock_basalt_low.png"; gname = ""; psize = 0.013; py = 0.36
			"rock_low":
				fname = "rock_basalt_low.png"; gname = ""; psize = 0.014; py = 0.40
			"spring_landmark":
				fname = "spring_stones.png"; gname = "spring_stones_glow.png"; psize = 0.017; py = 0.60
			"crystal_spire":
				fname = "crystal_spire_giant.png"; gname = "crystal_spire_giant_glow.png"; psize = 0.020; py = 1.20
			"spore_crystal":
				fname = "spore_crystal.png"; gname = "spore_crystal_glow.png"; psize = 0.015; py = 0.62
			"rock_outcrop":
				fname = "rock_basalt_tall.png"; gname = ""; psize = 0.018; py = 0.85
		var col_r := 0.0
		var col_h := 1.8
		if pkind == "giant_tree":
			col_r = 0.42
		elif pkind == "root_arch" or fname.begins_with("tree_"):
			col_r = 0.36
		elif pkind == "crystal_spire":
			col_r = 0.44
			col_h = 2.0
		elif pkind == "rock_outcrop":
			col_r = 0.38
			col_h = 1.6
		elif pkind == "spore_crystal":
			col_r = 0.42
			col_h = 1.3
		elif pkind in ["rock_low", "shore_rock"]:
			col_r = 0.34
			col_h = 1.0
		var on_road_corridor := bool(spec.has_road) and absf(ppos.z - 5.0) < 2.2
		if col_r > 0.0 and not on_road_corridor:
			var trunk := StaticBody3D.new()
			trunk.name = "PropSolid"
			trunk.collision_layer = 1
			trunk.collision_mask = 0
			trunk.position = ppos + Vector3.UP * (col_h * 0.5)
			var collider := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = col_r
			shape.height = col_h
			collider.shape = shape
			trunk.add_child(collider)
			root.add_child(trunk)
		var tex := _tex(fname)
		var gtex := _tex(gname) if gname != "" else null
		var spr := Sprite3D.new()
		spr.texture = tex
		spr.pixel_size = psize
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		if pkind == "pond_lily":
			spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			spr.position = ppos + Vector3(0.0, py, 0.0)
		else:
			spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			if tex != null:
				spr.offset = Vector2(0.0, float(tex.get_height()) * 0.46)
			spr.position = ppos + Vector3(0.0, -GROUND_SINK, 0.0)
			spr.set_meta("ground_y", ppos.y)
		root.add_child(spr)
		if gname != "":
			var gl := Sprite3D.new()
			gl.texture = gtex
			gl.billboard = spr.billboard
			gl.pixel_size = psize
			gl.offset = spr.offset
			gl.position = spr.position + Vector3(0.0, 0.0, 0.02)
			if pkind != "pond_lily":
				gl.set_meta("ground_y", ppos.y)
			gl.shaded = false
			root.add_child(gl)

	# 5. Deterministic Resource Nodes (permanent IDs, never inside colliders!)
	var node_vis := {}
	for nd in spec.nodes:
		var nid := String(nd.id)
		var iid := String(nd.item_id)
		var npos: Vector3 = nd.position
		var nroot := Node3D.new()
		nroot.name = nid
		nroot.position = npos
		root.add_child(nroot)
		var nfname := "ore_cyan_crystal.png"
		var ngname := "ore_cyan_crystal_glow.png"
		if iid == "ore_violet":
			nfname = "ore_violet_spikes.png"; ngname = "ore_violet_spikes_glow.png"
		elif iid == "fruit_forest" or iid == "wetland_pollen":
			nfname = "plant_cups.png"; ngname = "plant_cups_glow.png"
		var ntex := _tex(nfname)
		var ngtex := _tex(ngname)
		var noff := Vector2(0.0, float(ntex.get_height()) * 0.46) if ntex != null else Vector2.ZERO
		var nspr := Sprite3D.new()
		nspr.texture = ntex
		nspr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		nspr.pixel_size = 0.017
		nspr.offset = noff
		nspr.position = Vector3(0.0, -GROUND_SINK, 0.0)
		nspr.set_meta("ground_y", 0.0)
		nspr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		nroot.add_child(nspr)
		var ngl := Sprite3D.new()
		ngl.texture = ngtex
		ngl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		ngl.pixel_size = 0.017
		ngl.offset = noff
		ngl.position = Vector3(0.0, -GROUND_SINK, 0.02)
		ngl.set_meta("ground_y", 0.0)
		ngl.shaded = false
		nroot.add_child(ngl)

		if String(nd.kind) == "frontier_ore":
			var obody := StaticBody3D.new()
			obody.name = "OreSolid"
			obody.collision_layer = 1
			obody.collision_mask = 0
			obody.add_to_group("world")
			var ocs := CollisionShape3D.new()
			var ocyl := CylinderShape3D.new()
			ocyl.radius = 0.45
			ocyl.height = 1.3
			ocs.shape = ocyl
			ocs.position = Vector3(0.0, 0.65, 0.0)
			obody.add_child(ocs)
			nroot.add_child(obody)

		var it := Interactable.new()
		it.name = "Use"
		it.kind = String(nd.kind)
		it.target_id = nid
		it.range_m = 2.1
		it.prompt = "Harvest %s" % String(host._db.item(iid).get("name", iid))
		it.set_meta("item_id", iid)
		it.set_meta("max_charges", int(nd.max_charges))
		nroot.add_child(it)
		node_vis[nid] = {"spr": nspr, "glow": ngl, "it": it, "max_charges": int(nd.max_charges)}

	# 5b. Deterministic Phase 4J Biome HarvestNodes (owned by chunk root -> freed cleanly on unload!)
	var reg: ResourceRegistry = host._db.registry if (host and host._db) else null
	for hnd in spec.get("harvest_nodes", []):
		var hnid := String(hnd.id)
		var hiid := String(hnd.item_id)
		var rdef := reg.resource(hiid) if reg != null else {}
		var hn := HarvestNode.new()
		hn.name = hnid
		hn.position = hnd.position as Vector3
		hn.configure_node(
			hnid,
			String(hnd.type),
			hiid,
			String(rdef.get("display_name", hiid.replace("_", " ").capitalize())),
			int(hnd.max_charges),
			String(rdef.get("required_tool", "mining")),
			int(rdef.get("required_tool_tier", 1))
		)
		root.add_child(hn)
		if host != null and host.state != null and host.state.res4j != null:
			var left: int = host.state.res4j.node_charges_left(hnid, int(hnd.max_charges))
			var chk: Dictionary = host.state.res4j.check_tool_requirement(hiid)
			hn.show_state(left, bool(chk.ok), String(chk.get("reason", "")))

	# 5c. Sprint 5 density: extra 3D groves, undergrowth, boulders, ore outcrops, mushroom rings, terraced hills and stone
	# arches (deterministic per chunk; DestructibleWorldS5.scatter keeps trails, ponds, the cave mouth, clearings and bases clear).
	var s5_avoid := _s5_avoid(feature, cx, cz)
	# Sprint 8: a Sealed Basalt Monolith on some Crystal Highlands chunks claims its ground before the scatter.
	var s8_m := {}
	if host.get("symb_ctl") != null:
		s8_m = host.symb_ctl.monolith_spot(gen_spec, s5_avoid)
		if not s8_m.is_empty():
			s5_avoid.append(SymbiosisS8.avoid_shape(s8_m))
	# Sprint 10: the Antipodal Waystone (one chunk on the far side of the planet) also claims its ground before the scatter.
	var s10_w := {}
	if host.get("journal_ctl") != null:
		s10_w = host.journal_ctl.waystone_spot(gen_spec)
		if not s10_w.is_empty():
			s5_avoid.append(JournalS10.waystone_avoid(s10_w))
	for sc in DestructibleWorldS5.scatter(gen_spec, host.state.frontier.world_seed, s5_avoid):
		var sk := String(sc.kind)
		var spos: Vector3 = sc.position
		if DestructibleWorldS5.is_destructible(sk):
			_add_s5_prop(root, s5_props, DestructibleWorldS5.make_key(cx, cz, int(sc.idx)), sk, spos, float(sc.yaw), float(sc.scale), true)
		else:
			var deco := DestructiblePropS5.build_decor(sk, float(sc.yaw), float(sc.scale))
			deco.name = "DecorS5_%d" % int(sc.idx)
			deco.position = spos
			deco.set_meta("s5_kind", sk)
			root.add_child(deco)
			var cave_it := deco.get_node_or_null("EnterCave") as Interactable
			if cave_it != null:   # Sprint 6: a natural cave; its mouth (canonical) is the way back up from L-1
				cave_it.target_id = DestructibleWorldS5.make_key(cx, cz, int(sc.idx))
				cave_it.set_meta("front", spos + Basis(Vector3.UP, float(sc.yaw)) * Vector3(0.0, 0.0, 1.5 * float(sc.scale)))
			s5_decor_built += 1

	# 6. Chunk-owned bounded Frontier Wildlife (strictly capped, freed on chunk unload -> zero duplication!)
	# Phase 4N: which animals fill the global cap is decided by _rebalance_wildlife() from the
	# resident set and the stream centre only (not the order chunks loaded in), so walking back
	# to the same spot always shows the same animals.
	var creatures: Array[Dictionary] = []
	var feat_nodes := {}
	if not feature.is_empty():
		feat_nodes = FeatureBuilder4T.build(self, root, feature, host.state.exp4t)
	# Sprint 8: a Sealed Basalt Monolith on some Crystal Highlands chunks (or its breached hidden shaft).
	var s8_mono := {}
	if not s8_m.is_empty():
		s8_mono = host.symb_ctl.build_monolith(root, s8_m)
	if not s10_w.is_empty():
		host.journal_ctl.build_waystone(root, s10_w)
	var rec := {"root": root, "spec": spec, "node_vis": node_vis, "creatures": creatures, "feature": feature, "feature_nodes": feat_nodes,
		"offset": offset, "s5_props": s5_props, "s8_monolith": s8_mono}
	resident[k] = rec
	loads += 1
	_sync_chunk_nodes(rec)
	_sync_s5(rec, true)


func _spawn_wildlife(parent: Node3D, wspec: Dictionary) -> Dictionary:
	var species := String(wspec.species)
	var home_pos: Vector3 = wspec.home
	var cnode := WildlifeBody.new()
	cnode.name = String(wspec.id)
	cnode.stable_loot_id = "loot_fw_" + String(wspec.id)
	cnode.position = home_pos
	match species:
		"moss_shellback":
			cnode.configure(species, "Moss Shellback", 3, 0.70, 1.15, 0.55, Color(0.55, 0.96, 0.78, 0.9))
		"shard_strider":
			cnode.configure(species, "Shard Strider", 4, 0.82, 1.60, 0.80, Color(0.68, 0.72, 1.0, 0.92))
		_:
			cnode.configure(species, "Wetland Moth", 2, 0.58, 1.05, 0.55, Color(0.55, 1.0, 0.86, 0.9))
	parent.add_child(cnode)

	var calm_tex := _tex("wetland_moth.png")
	var calm_glow := _tex("wetland_moth_glow.png")
	var alert_tex := calm_tex
	var alert_glow := calm_glow
	var px_size := 0.011
	var py := 0.55
	match species:
		"moss_shellback":
			calm_tex = _tex("uw_shellback.png")
			calm_glow = _tex("uw_shellback_glow.png")
			alert_tex = _tex("uw_shellback_tuck.png")
			alert_glow = _tex("uw_shellback_tuck_glow.png")
			px_size = 0.013
			py = 0.42
		"shard_strider":
			calm_tex = _tex("crystal_guardian_calm.png")
			calm_glow = _tex("crystal_guardian_calm_glow.png")
			alert_tex = _tex("crystal_guardian_warn.png")
			alert_glow = _tex("crystal_guardian_warn_glow.png")
			px_size = 0.014
			py = 0.72

	var atlas := SpriteManifest.study_texture("fauna_" + species)
	var spr := Sprite3D.new()
	if atlas and atlas.get_size() == Vector2(320, 1280):
		px_size *= float(calm_tex.get_width()) / 80.0
		calm_tex = atlas
		alert_tex = atlas
		calm_glow = null
		alert_glow = null
		spr.hframes = 4
		spr.vframes = 16
		spr.frame_coords = Vector2i(0, 4)
	spr.texture = calm_tex
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.pixel_size = px_size
	spr.position = Vector3(0.0, py, 0.0)
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	cnode.add_child(spr)
	var gl := Sprite3D.new()
	gl.texture = calm_glow
	gl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	gl.pixel_size = px_size
	gl.position = Vector3(0.0, py, 0.02)
	gl.shaded = false
	cnode.add_child(gl)

	return {
		"id": String(wspec.id),
		"species": species,
		"node": cnode,
		"spr": spr,
		"glow": gl,
		"calm_tex": calm_tex,
		"calm_glow": calm_glow,
		"alert_tex": alert_tex,
		"alert_glow": alert_glow,
		"home": home_pos,
		"anchor": Vector3(wspec.anchor),
		"phase": float(String(wspec.id).hash() % 31) * 0.2,
		"state": "foraging",
	}


func _tick_chunk_wildlife(rec: Dictionary, delta: float, player_pos: Vector3) -> void:
	var rect: Rect2 = rec.spec.rect
	var inner := rect.grow(-1.2)
	# Phase 4N context: weather, light and factory noise (all from saved state).
	var pl: PlanetState = host.state.planet if (host != null and host.state != null) else null
	var raining := pl != null and pl.is_raining()
	var windy := pl != null and pl.spore_wind_blowing()
	var night := pl != null and pl.light_phase() == PlanetState.LIGHT_NIGHT
	var creatures: Array = rec.get("creatures", [])
	var everyone: Array = _all_creatures()
	var img: Vector3 = rec.get("offset", Vector3.ZERO)
	for c: Dictionary in creatures:
		var node: Node3D = c.node
		if not is_instance_valid(node) or not node.visible:
			continue
		var sp := String(c.species)
		var pos := node.position
		var dist_p := Vector2(pos.x - player_pos.x, pos.z - player_pos.z).length()
		var spr: Sprite3D = c.spr
		var gl: Sprite3D = c.glow
		var flee_r := 2.8 if sp == "wetland_moth" else (3.3 if sp == "moss_shellback" else 3.6)
		c["flee_t"] = maxf(0.0, float(c.get("flee_t", 0.0)) - delta)
		c["cool_t"] = maxf(0.0, float(c.get("cool_t", 0.0)) - delta)
		var noise := pl.noise_source_near(node.global_position - img) if pl != null else Vector3.INF
		var alert := false
		var target := pos
		var spd := 1.05
		var away_from := Vector3.INF

		if dist_p < flee_r:
			c.state = "fleeing" if sp == "wetland_moth" else ("retreating" if sp == "moss_shellback" else "alert_retreat")
			alert = true
			away_from = player_pos
			spd = 3.2 if sp == "wetland_moth" else 2.2
		elif noise != Vector3.INF:
			# Working machines nearby: calm animals back off; they return once it is quiet.
			c.state = "avoiding_machines"
			alert = true
			away_from = noise
			spd = 1.6
		elif float(c.flee_t) > 0.0 and c.get("threat") is Vector3:
			c.state = "fleeing_predator"
			alert = true
			away_from = c.threat
			spd = 2.4 if sp == "wetland_moth" else 1.8
		else:
			match sp:
				"wetland_moth":
					if raining:
						c.state = "sheltering"
						target = Vector3(c.home.x + 0.3 * sin(_elapsed * 0.6 + float(c.phase)), 0.28, c.home.z)
						spd = 0.8
					elif windy:
						c.state = "riding_wind"
						# Drift with the spore wind toward the marsh (north-east), inside the chunk.
						var ang := _elapsed * 1.6 + float(c.phase)
						target = Vector3(c.anchor.x + 1.8 + cos(ang) * 1.2, 0.9 + 0.2 * sin(_elapsed * 4.0 + float(c.phase)), c.anchor.z - 1.4 + sin(ang) * 0.8)
						spd = 2.2
					else:
						c.state = "flocking"
						var ang2 := _elapsed * 1.15 + float(c.phase)
						target = Vector3(c.anchor.x + cos(ang2) * 1.4, 0.62 + 0.12 * sin(_elapsed * 3.5 + float(c.phase)), c.anchor.z + sin(ang2) * 0.9)
						spd = 1.8
				"moss_shellback":
					if raining:
						c.state = "sheltering"
						# Phase 4T habitat: under the chunk's root corridor / clearing / grove when there is one.
						var shelter: Vector3 = (rec.get("feature", {}) as Dictionary).get("shelter", Vector3.INF)
						target = shelter if shelter.is_finite() else c.home
						if shelter.is_finite():
							c.state = "sheltering_in_habitat"
						alert = pos.distance_to(target) < 0.3   # tucked in its shell
						spd = 1.2
					else:
						c.state = "foraging"
						var t := 0.5 + 0.5 * sin(_elapsed * 0.45 + float(c.phase))
						target = (c.home as Vector3).lerp(c.anchor as Vector3, t)
				_:
					# Phase 4U habitats: rain sends the Shard Strider to cover, crystal mist out to range.
					var hb := HabitatRules4U.decide(sp, {"raining": raining, "windy": windy, "night": night,
						"mist": pl != null and pl.mist_active()})
					var prey := _find_prey(everyone, c, 9.0) if (hb.is_empty() and (night or windy) and float(c.cool_t) <= 0.0) else {}
					if not hb.is_empty():
						c.state = String(hb.state)
						var shelter2: Vector3 = (rec.get("feature", {}) as Dictionary).get("shelter", Vector3.INF)
						target = HabitatRules4U.goal_point(hb, c.home, c.anchor, shelter2, player_pos, pos, _elapsed, float(c.phase))
						target.y = 0.0
						spd = 1.05 * float(hb.speed)
					elif not prey.is_empty():
						c.state = "hunting"
						var pn: Node3D = prey.node
						target = Vector3(pn.position.x, 0.0, pn.position.z)
						spd = 1.7
						if Vector2(pn.position.x - pos.x, pn.position.z - pos.z).length() < 1.1:
							# Caught up: the prey bolts, the hunter breaks off and goes home.
							prey["flee_t"] = 3.5
							prey["threat"] = pos
							c["cool_t"] = 8.0
							c.state = "returning"
					elif float(c.cool_t) > 0.0:
						c.state = "returning"
						target = c.home
					else:
						c.state = "patrolling"
						var ang3 := _elapsed * 0.55 + float(c.phase)
						target = Vector3(c.home.x + cos(ang3) * 1.8, 0.0, c.home.z + sin(ang3) * 1.4)

		if alert:
			if spr.texture != c.alert_tex and c.alert_tex != null:
				spr.texture = c.alert_tex
			if gl.texture != c.alert_glow and c.alert_glow != null:
				gl.texture = c.alert_glow
		else:
			if spr.texture != c.calm_tex and c.calm_tex != null:
				spr.texture = c.calm_tex
			if gl.texture != c.calm_glow and c.calm_glow != null:
				gl.texture = c.calm_glow

		var step_v := Vector3.ZERO
		if away_from != Vector3.INF:
			var away := Vector2(pos.x - away_from.x, pos.z - away_from.z)
			if away.length_squared() < 0.01:
				away = Vector2(1.0, 0.0)
			away = away.normalized()
			step_v = Vector3(away.x, 0.0, away.y) * spd * delta
			if sp == "wetland_moth":
				pos.y = 0.85 + 0.14 * sin(_elapsed * 7.0 + float(c.phase))
		else:
			# Keep a readable gap to the other animals (flocks never stack, so a
			# click lands on the one it is drawn on).
			target += _separation(everyone, c, pos)
			var d := target - pos
			if d.length() > 0.05:
				step_v = d.normalized() * minf(d.length(), spd * delta)
		if step_v.length_squared() > 0.0:
			var np := pos + step_v
			np.x = clampf(np.x, inner.position.x, inner.end.x)
			np.z = clampf(np.z, inner.position.y, inner.end.y)
			if sp == "wetland_moth" or _walkable(rect, np, img):
				pos = np
			else:
				# Blocked (trunk, rock, pond): try a side step along the obstacle.
				var side := Vector3(-step_v.z, 0.0, step_v.x)
				var np2 := pos + side
				if _walkable(rect, np2, img) and inner.has_point(Vector2(np2.x, np2.z)):
					pos = np2
				c["blocked"] = int(c.get("blocked", 0)) + 1
			if spr.vframes == 1 and absf(step_v.x) > 0.001:
				spr.flip_h = step_v.x < 0.0
				gl.flip_h = spr.flip_h
		if spr.vframes == 16:
			var travel := pos - node.position
			var heading := PlayerVisual.heading(travel, host.player.camera.global_basis, spr.frame_coords.y % 8)
			var phase := fposmod(float(c.get("stride", 0.0)) + travel.length(), 1.0)
			c.stride = phase
			var frame := int(_elapsed * 8.0) % 4 if sp == "wetland_moth" else int(phase * 4)
			spr.frame_coords = Vector2i(frame, heading + (8 if alert else 0))
		node.position = pos


## Push away from animals closer than SEPARATION_M (XZ), strongest when overlapping.
func _separation(everyone: Array, me: Dictionary, pos: Vector3) -> Vector3:
	var push := Vector3.ZERO
	var my_node: Node3D = me.node
	for o: Dictionary in everyone:
		var on: Node3D = o.get("node")
		if on == null or on == my_node or not is_instance_valid(on):
			continue
		var op := on.global_position - my_node.global_position + pos
		var dv := Vector2(pos.x - op.x, pos.z - op.z)
		var dl := dv.length()
		if dl >= SEPARATION_M:
			continue
		if dl < 0.01:
			# Exactly stacked: split by id order so both move apart.
			dv = Vector2(1.0, 0.0) if String(me.id) < String(o.get("id", "")) else Vector2(-1.0, 0.0)
			dl = 0.01
		var k := (SEPARATION_M - dl) / SEPARATION_M * SEPARATION_M * 1.5
		push += Vector3(dv.x / dl, 0.0, dv.y / dl) * k
	return push


## Real ground under a walker: a down ray must land on low, flat floor (not a
## trunk, rock top or ledge) and the spot must not be pond water.
func _walkable(rect: Rect2, local_pos: Vector3, img: Vector3 = Vector3.ZERO) -> bool:
	var wp := local_pos
	if host != null and host.state != null and host.state.frontier.water_at(wp):
		return false
	wp += img   # Sprint 2: the floor of a seam image chunk is drawn at its offset
	if not is_inside_tree():
		return true
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(wp + Vector3(0, 2.5, 0), wp + Vector3(0, -1.5, 0), 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return false
	return (hit.normal as Vector3).y > 0.7 and float((hit.position as Vector3).y) < 0.45


## Sprint 11: the ambient wildlife cap after the global life_density multiplier (LifeDensityS11).
static func wildlife_cap() -> int:
	return LifeDensityS11.scale_count(MAX_WILDLIFE_TOTAL)


## The animals shown are the MAX_WILDLIFE_TOTAL nearest to the stream centre chunk
## (ties by chunk key, then spawn index): a pure function of where the explorer is.
func _rebalance_wildlife(center: Vector2i) -> void:
	var cand: Array = []
	for k in resident:
		var rec: Dictionary = resident[k]
		var c: Vector2i = Vector2i(rec.spec.get("cx", 0), rec.spec.get("cz", 0)) if rec.spec.has("cx") else _key_to_chunk(String(k))
		var d2 := WorldWrap.chunk_dist2(center, c)   # Sprint 2: nearest across a seam too
		var specs: Array = rec.spec.get("wildlife", [])
		for i in specs.size():
			cand.append([d2, String(k), i, String(specs[i].id)])
	cand.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else (a[1] < b[1] if a[1] != b[1] else a[2] < b[2]))
	var want := {}
	for i in mini(wildlife_cap(), cand.size()):
		want[String(cand[i][3])] = [String(cand[i][1]), int(cand[i][2])]
	# Free the ones that lost their place, then spawn the missing ones.
	for k in resident:
		var rec: Dictionary = resident[k]
		var keep: Array[Dictionary] = []
		for c: Dictionary in rec.creatures:
			if want.has(String(c.id)) and is_instance_valid(c.node):
				keep.append(c)
			elif is_instance_valid(c.node):
				c.node.queue_free()
		rec.creatures = keep
	for wid in want:
		var k: String = want[wid][0]
		var rec: Dictionary = resident[k]
		var have := false
		for c: Dictionary in rec.creatures:
			if String(c.id) == wid:
				have = true
		if not have:
			rec.creatures.append(_spawn_wildlife(rec.root, rec.spec.wildlife[int(want[wid][1])]))


static func _key_to_chunk(k: String) -> Vector2i:
	var parts := k.split(",")
	return Vector2i(int(parts[0]), int(parts[1])) if parts.size() == 2 else Vector2i.ZERO


func _all_creatures() -> Array:
	var out: Array = []
	for k in resident:
		out.append_array(resident[k].get("creatures", []))
	return out


func _find_prey(creatures: Array, hunter: Dictionary, radius: float) -> Dictionary:
	var hp: Vector3 = (hunter.node as Node3D).position
	var best := {}
	var bd := radius
	for c: Dictionary in creatures:
		if c == hunter or String(c.species) == String(hunter.species):
			continue
		var n: Node3D = c.node
		if not is_instance_valid(n) or not n.visible or float(c.get("flee_t", 0.0)) > 0.0:
			continue
		var d := Vector2(n.position.x - hp.x, n.position.z - hp.z).length()
		if d < bd:
			bd = d
			best = c
	return best


func active_wildlife_count() -> int:
	var n := 0
	for k in resident:
		for c: Dictionary in resident[k].get("creatures", []):
			var node: Node3D = c.node
			if is_instance_valid(node) and node.visible:
				n += 1
	return n


func wildlife_summary() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in resident:
		for c: Dictionary in resident[k].get("creatures", []):
			var node: Node3D = c.node
			if is_instance_valid(node) and node.visible:
				out.append({
					"id": String(c.id),
					"species": String(c.species),
					"state": String(c.state),
					"pos": [snappedf(node.position.x, 0.05), snappedf(node.position.y, 0.05), snappedf(node.position.z, 0.05)],
				})
	return out


# --- Sprint 5: 3D destructible props ------------------------------------------------------------------------

func _add_s5_prop(root: Node3D, into: Dictionary, key: String, s5k: String, pos: Vector3, yaw: float, scl: float, solid: bool) -> void:
	var dp := DestructiblePropS5.new()
	dp.setup_prop(key, s5k, yaw, scl, solid)
	dp.name = "S5_" + key.replace(":", "_").replace("-", "m")
	dp.position = Vector3(pos.x, 0.0, pos.z)
	root.add_child(dp)
	into[key] = dp
	s5_props_built += 1


static func _s5_unit(key: String, salt: int) -> float:
	return float(absi(("%s#%d" % [key, salt]).hash()) % 10000) / 10000.0


static func _s5_yaw(key: String) -> float:
	return _s5_unit(key, 3) * TAU


## The scatter keeps clear of the explorer's structures and utilities, but a resident chunk was scattered before a new one was
## built: drop the scatter pieces (slot idx >= SCATTER_BASE_IDX, props and scenery) the keep-out now covers, so a fresh building
## never stands in a bush or a grove. Legacy Frontier props stay (they predate the outpost). The next build of the chunk runs the
## scatter with the same keep-out. Returns how many pieces were removed.
func s5_yield_to_structures() -> int:
	var removed := 0
	for k in resident:
		var rec: Dictionary = resident[k]
		if not is_instance_valid(rec.root):
			continue
		var c := _key_to_chunk(String(k))
		if (rec.spec as Dictionary).has("cx"):
			c = Vector2i(int(rec.spec.cx), int(rec.spec.cz))
		var avoid := _s5_avoid(rec.feature, c.x, c.y)
		if avoid.is_empty():
			continue
		var props: Dictionary = rec.get("s5_props", {})
		for key in props.keys():
			var dp: DestructiblePropS5 = props[key]
			var parts := String(key).split(":")
			if parts.size() != 3 or int(parts[2]) < DestructibleWorldS5.SCATTER_BASE_IDX or not is_instance_valid(dp):
				continue
			var clear_r := float(DestructibleWorldS5.CLEARANCE.get(dp.s5_kind, 1.5))
			if DestructibleWorldS5.in_avoid(Vector2(dp.position.x, dp.position.z), clear_r, avoid):
				props.erase(key)
				dp.queue_free()
				removed += 1
		for ch in (rec.root as Node3D).get_children():
			if String(ch.name).begins_with("DecorS5_") and not ch.is_queued_for_deletion():
				var dn := ch as Node3D
				var clear_d := float(DestructibleWorldS5.CLEARANCE.get(String(dn.get_meta("s5_kind", "")), 1.5))
				if DestructibleWorldS5.in_avoid(Vector2(dn.position.x, dn.position.z), clear_d, avoid):
					dn.queue_free()
					removed += 1
	return removed


## Keep-out shapes for the scatter: the 4T feature footprint and the explorer's own structures / utilities in this chunk.
func _s5_avoid(feature: Dictionary, cx: int, cz: int) -> Array:
	var out: Array = []
	if not feature.is_empty():
		out.append((feature.rect as Rect2).grow(0.6))
	var crect := FrontierState.chunk_rect(cx, cz).grow(4.0)
	if host.state.outpost != null:
		for sid in host.state.outpost.structures:
			var st: Dictionary = host.state.outpost.structures[sid]
			var sp: Variant = st.get("position")
			if sp is Vector3 and crect.has_point(Vector2((sp as Vector3).x, (sp as Vector3).z)):
				out.append({"x": (sp as Vector3).x, "z": (sp as Vector3).z, "r": 2.2})
	if host.state.s4s != null:
		for u in host.state.s4s.placed_utilities:
			var up: Variant = (u as Dictionary).get("pos")
			if up is Array and (up as Array).size() == 3 and crect.has_point(Vector2(float(up[0]), float(up[2]))):
				out.append({"x": float(up[0]), "z": float(up[2]), "r": 1.8})
	return out


## Shows every Sprint 5 prop of a resident chunk as intact / felled (with stump) / mined from DestructibleWorldS5.
func _sync_s5(rec: Dictionary, force := false) -> void:
	var d5: DestructibleWorldS5 = host.state.dest5
	if d5 == null:
		return
	var props: Dictionary = rec.get("s5_props", {})
	for key in props:
		var dp: DestructiblePropS5 = props[key]
		if is_instance_valid(dp):
			var was := dp.felled
			var now := d5.is_cleared(String(key))
			var stump := d5.has_stump(String(key))
			if force or was != now or dp.stump_visible != stump:
				dp.show_state(now, stump)


func sync_all_s5() -> void:
	if host == null or host.state == null or host.state.dest5 == null:
		return
	_s5_rev = host.state.dest5.rev
	for k in resident:
		_sync_s5(resident[k])


## Sprint 5 diagnostics: built counts and the resident 3D props / scenery.
func s5_debug() -> Dictionary:
	var props := 0
	var felled := 0
	var decor := 0
	for k in resident:
		var rec: Dictionary = resident[k]
		for key in rec.get("s5_props", {}):
			props += 1
			var dp: DestructiblePropS5 = rec.s5_props[key]
			if is_instance_valid(dp) and dp.felled:
				felled += 1
		if is_instance_valid(rec.root):
			for ch in (rec.root as Node3D).get_children():
				if String(ch.name).begins_with("DecorS5_"):
					decor += 1
	return {"resident_props": props, "felled": felled, "decor": decor, "built_props": s5_props_built, "built_decor": s5_decor_built}


func _sync_chunk_nodes(rec: Dictionary) -> void:
	var fs: FrontierState = host.state.frontier
	for nid in rec.node_vis:
		var nv: Dictionary = rec.node_vis[nid]
		var left: int = fs.node_charges_left(nid, int(nv.max_charges))
		(nv.spr as Sprite3D).modulate = Color.WHITE if left > 0 else Color(0.35, 0.38, 0.45, 0.55)
		(nv.glow as Sprite3D).visible = left > 0


# --- Interactions & Helpers ------------------------------------------------

func prompt_for(it: Interactable) -> String:
	if megafauna_s7 != null and it != null and it.kind == MegafaunaControllerS7.POD_KIND:
		return megafauna_s7.prompt_for(it)
	if it.kind != "frontier_ore" and it.kind != "frontier_gather":
		return ""
	var nid := it.target_id
	var iid := String(it.get_meta("item_id", "ore_cyan"))
	var mc := int(it.get_meta("max_charges", 2))
	var left: int = host.state.frontier.node_charges_left(nid, mc)
	var iname := String(host._db.item(iid).get("name", iid))
	if left <= 0:
		return "%s (Depleted · regenerating)" % iname
	return "[E] %s %s (%d/%d)" % ["Mine" if it.kind == "frontier_ore" else "Harvest", iname, left, mc]


func interact(it: Interactable) -> bool:
	if megafauna_s7 != null and it != null and it.kind == MegafaunaControllerS7.POD_KIND:
		return megafauna_s7.interact(it)
	if it.kind != "frontier_ore" and it.kind != "frontier_gather":
		return false
	var nid := it.target_id
	var iid := String(it.get_meta("item_id", "ore_cyan"))
	var mc := int(it.get_meta("max_charges", 2))
	var r: Dictionary = host.state.frontier.harvest_node(nid, iid, mc, host.state.bag)
	if not r.ok:
		host.hud.show_toast(String(r.reason), 2.0)
		return true
	SfxSynthScript.play_tone(self, &"deposit")
	ActionJuiceScript.spawn_burst(self, it.global_position + Vector3(0.0, 0.5, 0.0), Color(0.42, 0.96, 0.88, 0.9), 8, 2.0, 0.1, 0.35)
	var iname := String(host._db.item(iid).get("name", iid))
	host.hud.show_toast("+1 %s (%d left)" % [iname, int(r.charges_left)], 2.0)
	if it.kind == "frontier_gather" and host.get("farm_ctl") != null:
		host.farm_ctl.on_foraged(nid, iid, int(r.charges_left))   # Sprint 3 wild seeds
	host._autosave("frontier_harvest")
	return true


func is_supported_floor(collider: Object) -> bool:
	return collider is Node and (collider as Node).is_in_group("frontier_floor")


func debug() -> Dictionary:
	var keys := resident.keys()
	keys.sort()
	return {
		"seed": host.state.frontier.world_seed,
		"version": host.state.frontier.generator_version,
		"active_chunks": keys,
		"active_count": keys.size(),
		"discovered_count": host.state.frontier.discovered.size(),
		"loads": loads,
		"unloads": unloads,
		"wildlife_count": active_wildlife_count(),
		"features": features_debug(),
		"wildlife": wildlife_summary(),
	}


## Phase 4T: resident chunk features (id, variant, rect, discoveries, open shortcuts) for QA.
func features_debug() -> Array:
	var out: Array = []
	for k in resident:
		var f: Dictionary = resident[k].get("feature", {})
		if f.is_empty():
			continue
		var r: Rect2 = f.rect
		out.append({"id": String(f.id), "variant": String(f.variant), "chunk": k,
			"rect": [r.position.x, r.position.y, r.size.x, r.size.y],
			"discoveries": (f.discoveries as Array).map(func(d): return String(d.id)),
			"shortcuts": (f.shortcuts as Array).map(func(sc): return String(sc.id))})
	return out


## Phase 4T: the resident feature record of a chunk key ({} when none).
func feature_rec(k: String) -> Dictionary:
	return resident.get(k, {})

