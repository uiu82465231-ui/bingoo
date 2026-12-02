class_name FrontierController
extends Node3D
## Phase 4I Seeded Frontier World Controller owned by ForestLanding.
## Manages the Frontier Gate landmark at (36, 0, 5), bounded 3x3 chunk streaming
## (pre-loading floor & colliders ahead of Explorer/Rover/Drone), 3 visually
## distinct biomes using existing Semi-Pixel HD-2D sprites, SWIM pools, and
## deterministic resource nodes backed by FrontierState delta persistence.

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")

const NIGHT_DIR := "res://assets/sprites/starlit_night/"
const LOAD_RADIUS_CHUNKS := 1        # 3x3 neighborhood (strictly <= 9 active chunks)
const UNLOAD_RADIUS_CHUNKS := 1      # Unload immediately outside 3x3 window

const BIOME_COLORS := {
	"giant_root_forest": Color(0.11, 0.16, 0.21),
	"biolum_wetlands": Color(0.08, 0.19, 0.22),
	"crystal_highlands": Color(0.14, 0.13, 0.24),
}

var host        # ForestLanding
var gate_root: Node3D
var chunks_root: Node3D
var resident: Dictionary = {}        # "cx,cz" -> {root, spec, node_visuals}
var loads := 0
var unloads := 0
var _tex_cache: Dictionary = {}
var _entered_toast_shown := false


func setup(p_host) -> void:
	host = p_host
	chunks_root = Node3D.new()
	chunks_root.name = "FrontierChunks"
	add_child(chunks_root)
	_build_frontier_gate()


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
	if not FrontierState.is_in_frontier(pos):
		return
	host.state.frontier.ensure_seed()
	var c := FrontierState.world_to_chunk(pos)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var nx := c.x + dx
			var nz := c.y + dz
			if FrontierState.has_frontier_floor(nx, nz):
				_load_chunk(nx, nz)


func clear_all_chunks() -> void:
	for k in resident.keys():
		var rec: Dictionary = resident[k]
		if is_instance_valid(rec.root):
			rec.root.queue_free()
		unloads += 1
	resident.clear()


func apply_world() -> void:
	clear_all_chunks()
	_entered_toast_shown = host.state.frontier.world_seed > 0
	if gate_root:
		gate_root.visible = on_home()
	if on_home() and host.player:
		ensure_floor_for(host.player.global_position)


func _in_safe_ship_core(pt: Vector3) -> bool:
	return not FrontierState.is_in_frontier(pt) and pt.x < 18.0 and pt.x > -18.0 and pt.z > -14.0 and pt.z < 17.5


func _near_frontier_perimeter(pt: Vector3) -> bool:
	return FrontierState.is_in_frontier(pt) or pt.x >= 22.0 or pt.z >= 17.5 or pt.z <= -22.0 or pt.x <= -18.0


func tick(_delta: float) -> void:
	var home := on_home()
	if gate_root:
		gate_root.visible = home
	if not home:
		if not resident.is_empty():
			clear_all_chunks()
		return

	var p: Vector3 = host.player.global_position
	var sp := p
	var drone_active := false
	if host.drone_ctl and host.drone_ctl.flying() and host.drone_ctl.body:
		drone_active = true
		var dp: Vector3 = host.drone_ctl.body.global_position
		if FrontierState.is_in_frontier(dp) or dp.x > sp.x:
			sp = dp

	# Pre-load Frontier gateway & border chunks whenever approaching Frontier or outside core
	var want := {}
	if _near_frontier_perimeter(sp):
		var center_c := FrontierState.world_to_chunk(sp)
		# Clamp initial anchor to (0,0) when approaching gate from west inside QuarryPit
		if not FrontierState.is_in_frontier(sp) and sp.x < FrontierState.ORIGIN.x and sp.z >= -3.0 and sp.z <= 13.0:
			center_c = Vector2i(0, 0)
		for dx in range(-LOAD_RADIUS_CHUNKS, LOAD_RADIUS_CHUNKS + 1):
			for dz in range(-LOAD_RADIUS_CHUNKS, LOAD_RADIUS_CHUNKS + 1):
				var cx := center_c.x + dx
				var cz := center_c.y + dz
				if FrontierState.has_frontier_floor(cx, cz):
					want[FrontierState.chunk_key(cx, cz)] = Vector2i(cx, cz)

	# CRITICAL: While Drone flies away, keep Explorer's standing chunk pinned so Explorer NEVER loses floor!
	if drone_active and FrontierState.is_in_frontier(p):
		var pc := FrontierState.world_to_chunk(p)
		if FrontierState.has_frontier_floor(pc.x, pc.y):
			want[FrontierState.chunk_key(pc.x, pc.y)] = pc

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
			var bname := String(resident.get(k, {}).get("spec", {}).get("biome", "frontier")).replace("_", " ").capitalize()
			host.hud.show_toast("Discovered Frontier (%d, %d) · %s" % [cur_c.x, cur_c.y, bname], 2.2)

	# Load desired chunks (only when seed exists or approaching gate / already in Frontier)
	if not want.is_empty():
		var fs2: FrontierState = host.state.frontier
		var load_seed: bool = fs2.world_seed > 0 or p.x >= 26.0 or FrontierState.is_in_frontier(sp)
		if load_seed:
			for k in want:
				if not resident.has(k):
					var c: Vector2i = want[k]
					_load_chunk(c.x, c.y)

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

	# Sync depleted/regenerated node visuals in resident chunks
	for k in resident:
		_sync_chunk_nodes(resident[k])


func _add_edge_cliff(parent: Node3D, cliff_name: String, pos: Vector3, sz: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = cliff_name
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
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.11, 0.18)
	mat.roughness = 0.94
	mesh.material_override = mat
	body.add_child(mesh)
	parent.add_child(body)


func _load_chunk(cx: int, cz: int) -> void:
	var k := FrontierState.chunk_key(cx, cz)
	if resident.has(k):
		return
	var spec: Dictionary = host.state.frontier.generate_chunk_spec(cx, cz)
	var floor_rects: Array = spec.get("floor_rects", [])
	if floor_rects.is_empty():
		return
	var root := Node3D.new()
	root.name = "Frontier_" + k.replace(",", "_").replace("-", "m")
	chunks_root.add_child(root)

	var rect: Rect2 = spec.rect
	var center := rect.get_center()
	var biome := String(spec.biome)

	# 1. Seamless floor mesh + collider for every walkable sub-rect (0.08m overlap eliminates all seam & 4-chunk corner cracks!)
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.collision_layer = 1
	floor_body.add_to_group("frontier_floor")
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = BIOME_COLORS.get(biome, Color(0.11, 0.16, 0.21))
	fmat.roughness = 0.92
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
		var qm := BoxMesh.new()
		qm.size = Vector3(fr.size.x + 0.08, 0.04, fr.size.y + 0.08)
		fm.mesh = qm
		fm.position = Vector3(fcenter.x, -0.02, fcenter.y)
		fm.material_override = fmat
		floor_body.add_child(fm)
	root.add_child(floor_body)

	# 1b. Outer world boundary cliffs at ±MAX_COORD so Explorer & Rover can never fall off the world edge!
	if cx == FrontierState.MAX_COORD:
		_add_edge_cliff(root, "WorldEdgeEast", Vector3(rect.end.x - 0.6, 1.2, center.y), Vector3(1.4, 2.4, FrontierState.CHUNK_SIZE + 0.4))
	if cx == -FrontierState.MAX_COORD:
		_add_edge_cliff(root, "WorldEdgeWest", Vector3(rect.position.x + 0.6, 1.2, center.y), Vector3(1.4, 2.4, FrontierState.CHUNK_SIZE + 0.4))
	if cz == FrontierState.MAX_COORD:
		_add_edge_cliff(root, "WorldEdgeSouth", Vector3(center.x, 1.2, rect.end.y - 0.6), Vector3(FrontierState.CHUNK_SIZE + 0.4, 2.4, 1.4))
	if cz == -FrontierState.MAX_COORD:
		_add_edge_cliff(root, "WorldEdgeNorth", Vector3(center.x, 1.2, rect.position.y + 0.6), Vector3(FrontierState.CHUNK_SIZE + 0.4, 2.4, 1.4))

	# 2. Main amber trail strip (safe Rover & Explorer path back to Ridge)
	if spec.has_road:
		var road := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(FrontierState.CHUNK_SIZE + 0.06, 0.03, 3.6)
		road.mesh = rm
		road.position = Vector3(center.x, 0.01, 5.0)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.22, 0.19, 0.18)
		rmat.roughness = 0.9
		road.material_override = rmat
		root.add_child(road)

	# 3. Bioluminescent Wetlands water pool (visual shoreline matches exact water_rect SWIM trigger!)
	var wr: Rect2 = spec.water_rect
	if wr.size.x > 0.0:
		var pool := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(wr.size.x, 0.05, wr.size.y)
		pool.mesh = pm
		pool.position = Vector3(wr.get_center().x, 0.02, wr.get_center().y)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.12, 0.62, 0.66, 0.85)
		pmat.emission_enabled = true
		pmat.emission = Color(0.14, 0.72, 0.74)
		pmat.emission_energy_multiplier = 0.55
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pool.material_override = pmat
		root.add_child(pool)

	# 4. Scenic biome props (existing Semi-Pixel HD-2D sprites)
	for pr in spec.props:
		var pkind := String(pr.kind)
		var ppos: Vector3 = pr.position
		var fname := "tree_crescent_a.png"
		var gname := "tree_crescent_a_glow.png"
		var psize := 0.022
		var py := 1.4
		match pkind:
			"trail_lamp":
				fname = "marker_lamp.png"; gname = "marker_lamp_glow.png"; psize = 0.016; py = 0.75
			"root_arch":
				fname = "tree_crescent_b.png"; gname = "tree_crescent_b_glow.png"; psize = 0.026; py = 1.65
			"reed":
				fname = "wetland_reed_glow.png"; gname = "wetland_reed_glow_glow.png"; psize = 0.017; py = 0.75
			"crystal_spire":
				fname = "crystal_spire_giant.png"; gname = "crystal_spire_giant_glow.png"; psize = 0.021; py = 1.25
			"rock_outcrop":
				fname = "rock_basalt_tall.png"; gname = ""; psize = 0.018; py = 0.85
		var spr := Sprite3D.new()
		spr.texture = _tex(fname)
		spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr.pixel_size = psize
		spr.position = ppos + Vector3(0.0, py, 0.0)
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		root.add_child(spr)
		if gname != "":
			var gl := Sprite3D.new()
			gl.texture = _tex(gname)
			gl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			gl.pixel_size = psize
			gl.position = ppos + Vector3(0.0, py, 0.02)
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
		var nspr := Sprite3D.new()
		nspr.texture = _tex(nfname)
		nspr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		nspr.pixel_size = 0.017
		nspr.position = Vector3(0.0, 0.65, 0.0)
		nspr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		nroot.add_child(nspr)
		var ngl := Sprite3D.new()
		ngl.texture = _tex(ngname)
		ngl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		ngl.pixel_size = 0.017
		ngl.position = Vector3(0.0, 0.65, 0.02)
		ngl.shaded = false
		nroot.add_child(ngl)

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

	var rec := {"root": root, "spec": spec, "node_vis": node_vis}
	resident[k] = rec
	loads += 1
	_sync_chunk_nodes(rec)


func _sync_chunk_nodes(rec: Dictionary) -> void:
	var fs: FrontierState = host.state.frontier
	for nid in rec.node_vis:
		var nv: Dictionary = rec.node_vis[nid]
		var left: int = fs.node_charges_left(nid, int(nv.max_charges))
		(nv.spr as Sprite3D).modulate = Color.WHITE if left > 0 else Color(0.35, 0.38, 0.45, 0.55)
		(nv.glow as Sprite3D).visible = left > 0


# --- Interactions & Helpers ------------------------------------------------

func prompt_for(it: Interactable) -> String:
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
	}
