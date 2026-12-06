class_name ConstructionController
extends Node3D
## Phase 4P Advanced Construction scene controller (owned by ForestLanding).
## Renders the 12 multi-level structural modules with walkable top-flush 3D colliders
## (`"construction_floor"` group on LAYER_WORLD so Explorer, Companions and Rover walk/drive
## cleanly on levels 0..3 and walk freely underneath elevated platforms & bridges).
## Handles [E] toggling Platform Hatches and [U] dismantling with structural dependency checks.

const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const ROLE_PALETTE := {
	"foundation": Color(0.24, 0.27, 0.34),
	"floor": Color(0.32, 0.37, 0.44),
	"pillar": Color(0.28, 0.33, 0.42),
	"beam": Color(0.36, 0.40, 0.48),
	"platform": Color(0.30, 0.38, 0.46),
	"stair": Color(0.40, 0.44, 0.48),
	"ramp": Color(0.38, 0.42, 0.46),
	"walkway": Color(0.34, 0.42, 0.48),
	"bridge": Color(0.34, 0.39, 0.47),
	"railing": Color(0.85, 0.62, 0.24),
	"hatch": Color(0.28, 0.56, 0.52),
}

var host                               # ForestLanding
var root: Node3D
var nodes: Dictionary = {}             # sid -> {root, mid, hatch_leaf, hatch_shape, label}
var _mat_cache: Dictionary = {}


func setup(p_host) -> void:
	host = p_host
	root = Node3D.new()
	root.name = "Construction4P"
	host.get_node("Level").add_child(root)


func cs() -> ConstructionState:
	return host.state.construction


func _mat(c: Color, emissive := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f" % [c.to_html(), emissive]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.78
	m.metallic = 0.35
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	_mat_cache[key] = m
	return m


func _box_mesh(parent: Node3D, nm: String, sz: Vector3, pos: Vector3, col: Color, emissive := 0.0, rot_x := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.material_override = _mat(col, emissive)
	mi.position = pos
	mi.rotation.x = rot_x
	parent.add_child(mi)
	return mi


func _add_body(parent: Node3D, nm: String, sz: Vector3, pos: Vector3, floor_group := true, rot_x := 0.0) -> Dictionary:
	var body := StaticBody3D.new()
	body.name = nm
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group("world")
	if floor_group:
		body.add_to_group("construction_floor")
	body.position = pos
	body.rotation.x = rot_x
	parent.add_child(body)
	var col := CollisionShape3D.new()
	col.name = "Shape"
	var sh := BoxShape3D.new()
	sh.size = sz
	col.shape = sh
	body.add_child(col)
	return {"body": body, "shape": col}


func _build_node(sid: String) -> Dictionary:
	var s: Dictionary = host.state.outpost.structures[sid]
	var mid := String(s.module_id)
	var d: Dictionary = cs().cdef(mid)
	var role := String(d.get("role", "floor"))
	var fp: Array = d.get("footprint", [2.0, 2.0])
	var w := float(fp[0])
	var depth := float(fp[1])
	var col: Color = ROLE_PALETTE.get(role, Color(0.35, 0.4, 0.48))
	var accent := Color(0.92, 0.68, 0.25)

	var n := Node3D.new()
	n.name = "Const_" + sid
	root.add_child(n)
	n.global_position = s.position
	n.rotation_degrees.y = -float(s.rotation_deg)

	var hatch_leaf: Node3D = null
	var hatch_shape: CollisionShape3D = null

	match role:
		"foundation":
			# Top surface at y = +0.04 (flush with level 0 ground so Explorer walks on/off smoothly)
			_box_mesh(n, "Plinth", Vector3(w, 0.5, depth), Vector3(0, -0.21, 0), col)
			_box_mesh(n, "Trim", Vector3(w - 0.14, 0.04, depth - 0.14), Vector3(0, 0.04, 0), col.lightened(0.14))
			_add_body(n, "FloorBody", Vector3(w, 0.5, depth), Vector3(0, -0.21, 0), true)
		"floor", "platform", "walkway", "bridge":
			# Top surface flush at y = 0.0 (local), thickness 0.22 m extending downward (-0.22..0.0)
			# so at elevation 1 (y = 2.5 m), underside is at 2.28 m -> clear walk-under headroom!
			var th := 0.22
			_box_mesh(n, "Deck", Vector3(w, th, depth), Vector3(0, -th * 0.5, 0), col)
			_box_mesh(n, "EdgeN", Vector3(w, 0.05, 0.08), Vector3(0, -0.02, -depth * 0.5 + 0.04), accent)
			_box_mesh(n, "EdgeS", Vector3(w, 0.05, 0.08), Vector3(0, -0.02, depth * 0.5 - 0.04), accent)
			if role == "bridge":
				_box_mesh(n, "TrussW", Vector3(0.12, 0.35, depth), Vector3(-w * 0.5 + 0.06, 0.12, 0), col.darkened(0.15))
				_box_mesh(n, "TrussE", Vector3(0.12, 0.35, depth), Vector3(w * 0.5 - 0.06, 0.12, 0), col.darkened(0.15))
			_add_body(n, "FloorBody", Vector3(w, th, depth), Vector3(0, -th * 0.5, 0), true)
		"pillar":
			var h := ConstructionState.ELEVATION_STEP_M
			_box_mesh(n, "Shaft", Vector3(0.44, h, 0.44), Vector3(0, h * 0.5, 0), col)
			_box_mesh(n, "Cap", Vector3(0.62, 0.16, 0.62), Vector3(0, h - 0.08, 0), col.lightened(0.12))
			_box_mesh(n, "Foot", Vector3(0.62, 0.16, 0.62), Vector3(0, 0.08, 0), col.darkened(0.15))
			_add_body(n, "PillarBody", Vector3(0.5, h, 0.5), Vector3(0, h * 0.5, 0), false)
		"beam":
			_box_mesh(n, "Girder", Vector3(w, 0.30, depth), Vector3(0, -0.18, 0), col)
			_box_mesh(n, "Flange", Vector3(w, 0.06, depth + 0.12), Vector3(0, -0.03, 0), accent)
			_add_body(n, "BeamBody", Vector3(w, 0.30, depth), Vector3(0, -0.18, 0), true)
		"stair", "ramp":
			# Smooth inclined slab climbing from (z = +depth/2, y = 0) up to (z = -depth/2, y = 2.5)
			var h := ConstructionState.ELEVATION_STEP_M
			var slope_len := sqrt(depth * depth + h * h)
			var pitch := atan2(h, depth)
			_box_mesh(n, "Slope", Vector3(w, 0.20, slope_len), Vector3(0, h * 0.5 - 0.10, 0), col, 0.0, pitch)
			_box_mesh(n, "RailW", Vector3(0.08, 0.45, slope_len), Vector3(-w * 0.5 + 0.05, h * 0.5 + 0.16, 0), accent, 0.0, pitch)
			_box_mesh(n, "RailE", Vector3(0.08, 0.45, slope_len), Vector3(w * 0.5 - 0.05, h * 0.5 + 0.16, 0), accent, 0.0, pitch)
			if role == "stair":
				for step_i in 6:
					var frac := (float(step_i) + 0.5) / 6.0
					_box_mesh(n, "Step%d" % step_i, Vector3(w - 0.16, 0.08, 0.34),
						Vector3(0, frac * h, depth * (0.5 - frac)), col.lightened(0.18))
			_add_body(n, "RampBody", Vector3(w, 0.22, slope_len), Vector3(0, h * 0.5 - 0.11, 0), true, pitch)
		"railing":
			_box_mesh(n, "TopBar", Vector3(w, 0.10, 0.12), Vector3(0, 0.90, 0), col)
			_box_mesh(n, "MidBar", Vector3(w, 0.07, 0.09), Vector3(0, 0.50, 0), col.darkened(0.2))
			_box_mesh(n, "PostW", Vector3(0.10, 0.95, 0.10), Vector3(-w * 0.5 + 0.08, 0.47, 0), col.darkened(0.3))
			_box_mesh(n, "PostE", Vector3(0.10, 0.95, 0.10), Vector3(w * 0.5 - 0.08, 0.47, 0), col.darkened(0.3))
			_add_body(n, "RailBody", Vector3(w, 0.95, 0.16), Vector3(0, 0.47, 0), false)
		"hatch":
			_box_mesh(n, "FrameN", Vector3(w, 0.22, 0.18), Vector3(0, -0.11, -depth * 0.5 + 0.09), col.darkened(0.25))
			_box_mesh(n, "FrameS", Vector3(w, 0.22, 0.18), Vector3(0, -0.11, depth * 0.5 - 0.09), col.darkened(0.25))
			hatch_leaf = _box_mesh(n, "Leaf", Vector3(w - 0.24, 0.14, depth - 0.36), Vector3(0, -0.07, 0), col, 0.2)
			var hb := _add_body(n, "HatchBody", Vector3(w - 0.24, 0.20, depth - 0.36), Vector3(0, -0.10, 0), true)
			hatch_shape = hb.shape

	var it := Interactable.new()
	it.name = "Use"
	it.kind = "outpost_" + mid
	it.target_id = sid
	it.prompt = String(d.get("name", mid))
	it.range_m = 2.2
	n.add_child(it)
	it.position = Vector3(0, 0.2, 0)

	return {"root": n, "mid": mid, "role": role, "hatch_leaf": hatch_leaf, "hatch_shape": hatch_shape}


func _apply_hatch(sid: String) -> void:
	if not nodes.has(sid):
		return
	var rec: Dictionary = nodes[sid]
	if String(rec.role) != "hatch":
		return
	var is_open := cs().hatch_open(sid)
	if rec.hatch_leaf != null:
		(rec.hatch_leaf as Node3D).visible = not is_open
	if rec.hatch_shape != null:
		(rec.hatch_shape as CollisionShape3D).disabled = is_open


func sync_all() -> void:
	if host == null or host.state == null or host.state.construction == null:
		return
	cs().sync_structures()
	var live := {}
	var active_layer: String = host.state.ug.current_layer if host.state.ug != null else "surface"
	var show_home: bool = host.state.planet_id == Phase2BState.HOME and not host.state.in_dungeon()
	for sid in cs().construction_sids():
		live[sid] = true
		if not nodes.has(sid):
			nodes[sid] = _build_node(sid)
		var s: Dictionary = host.state.outpost.structures[sid]
		var rec: Dictionary = nodes[sid]
		var vis: bool = show_home and String(s.get("layer_id", "surface")) == active_layer
		(rec.root as Node3D).visible = vis
		(rec.root as Node3D).process_mode = Node.PROCESS_MODE_INHERIT if vis else Node.PROCESS_MODE_DISABLED
		_apply_hatch(String(sid))
	for sid in nodes.keys():
		if not live.has(sid):
			if is_instance_valid(nodes[sid].root):
				(nodes[sid].root as Node).queue_free()
			nodes.erase(sid)


func apply_world() -> void:
	for sid in nodes.keys():
		if is_instance_valid(nodes[sid].root):
			(nodes[sid].root as Node).queue_free()
	nodes.clear()
	sync_all()


func handles(it: Interactable) -> bool:
	return it != null and it.kind.begins_with("outpost_const_")


func prompt_for(it: Interactable) -> String:
	if not handles(it):
		return ""
	var sid := it.target_id
	var mid := it.kind.trim_prefix("outpost_")
	var nm := String(cs().cdef(mid).get("name", mid))
	var elev := int(host.state.outpost.structures.get(sid, {}).get("elevation", 0))
	if mid == "const_hatch":
		return "[E] %s %s (Lv%d) · [U] Dismantle" % ["Close" if cs().hatch_open(sid) else "Open", nm, elev]
	return "%s (Lv%d) · [U] Dismantle" % [nm, elev]


func interact(it: Interactable) -> bool:
	if not handles(it):
		return false
	var sid := it.target_id
	var mid := it.kind.trim_prefix("outpost_")
	if mid == "const_hatch":
		cs().toggle_hatch(sid)
		_apply_hatch(sid)
		SfxSynthScript.play_tone(self, &"deposit")
		host.hud.show_toast("Platform Hatch %s" % ("opened" if cs().hatch_open(sid) else "closed"), 1.6)
		host._autosave("const_hatch")
		return true
	var nm := String(cs().cdef(mid).get("name", mid))
	host.hud.show_toast("%s · HP %d/%d" % [nm, int(cs().hp.get(sid, 100)), cs().max_hp(sid)], 1.6)
	return true


func debug() -> Dictionary:
	var by_elev := {0: 0, 1: 0, 2: 0, 3: 0}
	for sid in cs().construction_sids():
		var e := int(host.state.outpost.structures[sid].get("elevation", 0))
		by_elev[e] = int(by_elev.get(e, 0)) + 1
	return {"count": nodes.size(), "by_elevation": by_elev}
