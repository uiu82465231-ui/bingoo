class_name ExplorationController4T
extends Node3D
## Phase 4T scene side of ExplorationState4T:
##  - world discovery markers (wd_* core / underwater points) and the Phase 4Q caches
##    (ExperienceState.DISCOVERY_DEFS, which had no marker in the world before 4T);
##  - "discovery_4t" / "discovery_4q" / "shortcut_4t" interactions (E): claim with partial pickup,
##    open shortcuts (cut root, mine rubble, open ancient door);
##  - seen registration when the explorer comes within 6 m (map + field journal) with a toast;
##  - companion / tool reveals (reveal_near) and active-waypoint guidance for the HUD.
## Frontier feature discoveries are built per chunk by FeatureBuilder4T (FrontierController).

const SEEN_RADIUS := 6.0
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")

var host                          # ForestLanding
var world_root: Node3D
var world_markers: Dictionary = {}   # id -> Node3D
var cave_markers: Dictionary = {}    # cdsc id -> Node3D
var _cave_seed := -1
var q_markers: Dictionary = {}       # 4Q discovery id -> Node3D
var last_claim: Dictionary = {}
var _seen_t := 0.0
var toasts: Array = []
var _pip_key := ""
var last_ability: Dictionary = {}


func setup(p_host) -> void:
	host = p_host
	world_root = Node3D.new()
	world_root.name = "WorldDiscoveries"
	add_child(world_root)
	_build_world_markers()


func st() -> ExplorationState4T:
	return host.state.exp4t


func _build_world_markers() -> void:
	for id in ExplorationState4T.WORLD_DISCOVERIES:
		var def := st().discovery_def(String(id))
		world_markers[id] = FeatureBuilder4T.discovery_marker(world_root, def, st())
		if String(id) in UW_DRESSING:
			_dress_underwater(String(id), world_markers[id])
	_build_cave_markers()
	for qid in ExperienceState.DISCOVERY_DEFS:
		var q: Dictionary = ExperienceState.DISCOVERY_DEFS[qid]
		var p: Array = q.pos
		var d := {"id": String(qid), "position": Vector3(float(p[0]), float(p[1]), float(p[2]))}
		var m := FeatureBuilder4T.discovery_marker(world_root, d, null)
		var it := m.get_node("Use") as Interactable
		it.kind = "discovery_4q"
		q_markers[qid] = m
	refresh_markers()


## Phase 4U visual clues around the three underwater discoveries (decor only, no colliders, so swim
## paths stay open): oxygen vent bubbles, sunken machinery + inscription, Leviathan scale marks.
const UW_DRESSING := ["wd_reef_vent", "wd_sunken_ruin", "wd_abyss_trace"]


func _uw_mat(c: Color, glow := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.roughness = 0.9
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


func _uw_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _uw_plants(parent: Node3D, n: int, radius: float, col: Color) -> void:
	for i in n:
		var a := TAU * float(i) / float(n) + 0.4
		var stalk := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.06
		cm.height = 0.7 + 0.25 * float(i % 3)
		stalk.mesh = cm
		stalk.position = Vector3(cos(a) * radius, cm.height * 0.5, sin(a) * radius)
		stalk.rotation = Vector3(0.15 * sin(a), 0.0, 0.18 * cos(a))
		stalk.material_override = _uw_mat(Color("234e46"))
		parent.add_child(stalk)
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.09
		sm.height = 0.18
		bulb.mesh = sm
		bulb.position = stalk.position + Vector3(0, cm.height * 0.5, 0)
		bulb.material_override = _uw_mat(col, 1.6)
		parent.add_child(bulb)


func _uw_bubbles(parent: Node3D, amount: int, at: Vector3) -> void:
	var b := CPUParticles3D.new()
	b.name = "Bubbles"
	b.amount = amount
	b.lifetime = 2.4
	b.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	b.emission_sphere_radius = 0.25
	b.direction = Vector3(0, 1, 0)
	b.spread = 12.0
	b.initial_velocity_min = 0.5
	b.initial_velocity_max = 0.9
	b.gravity = Vector3(0, 0.25, 0)
	b.scale_amount_min = 0.4
	b.scale_amount_max = 0.9
	var q := SphereMesh.new()
	q.radius = 0.05
	q.height = 0.1
	q.material = _uw_mat(Color(0.75, 1.0, 1.0), 0.6, 0.55)
	b.mesh = q
	b.position = at
	parent.add_child(b)


func _dress_underwater(id: String, marker: Node3D) -> void:
	var d := Node3D.new()
	d.name = "Dressing"
	marker.add_child(d)
	var rock := _uw_mat(Color("5f5a64").lerp(Color("234e46"), 0.3))
	var dark := _uw_mat(Color("1d2742"))
	var light := OmniLight3D.new()
	light.name = "ClueLight"
	light.omni_range = 5.0
	light.light_energy = 1.2
	light.position = Vector3(0, 1.4, 0)
	d.add_child(light)
	match id:
		"wd_reef_vent":
			# Organic rock ring around a bubbling oxygen vent, glowing reef plants.
			for i in 6:
				var a := TAU * float(i) / 6.0
				_uw_box(d, Vector3(0.55, 0.35 + 0.1 * float(i % 2), 0.4), Vector3(cos(a) * 0.95, 0.18, sin(a) * 0.95), rock, Vector3(0, a, 0.2))
			_uw_bubbles(d, 20, Vector3(0.6, 0.2, -0.4))
			_uw_plants(d, 5, 1.6, Color("5cf2d6"))
			light.light_color = Color("37d6f5")
		"wd_sunken_ruin":
			# Tilted machinery, a plinth with violet glyphs, crystal deposits.
			_uw_box(d, Vector3(1.4, 0.5, 0.9), Vector3(-1.4, 0.25, -0.6), dark, Vector3(0, 0.4, 0.22))
			_uw_box(d, Vector3(0.3, 1.4, 0.3), Vector3(-1.9, 0.7, 0.4), _uw_mat(Color("5f5a64")), Vector3(0.25, 0, 0.35))
			var gear := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.28
			tm.outer_radius = 0.45
			gear.mesh = tm
			gear.position = Vector3(1.3, 0.3, -0.7)
			gear.rotation = Vector3(1.1, 0.3, 0)
			gear.material_override = dark
			d.add_child(gear)
			_uw_box(d, Vector3(0.9, 0.9, 0.5), Vector3(0, 0.45, -1.1), _uw_mat(Color("5f5a64")))
			var glyph := Label3D.new()
			glyph.name = "Inscription"
			glyph.text = "◇ ⟁ ◈ ⟐"
			glyph.font_size = 30
			glyph.pixel_size = 0.006
			glyph.modulate = Color("b83bf0")
			glyph.position = Vector3(0, 0.55, -0.84)
			glyph.outline_size = 4
			d.add_child(glyph)
			for i in 3:
				var cr := MeshInstance3D.new()
				var pm := PrismMesh.new()
				pm.size = Vector3(0.22, 0.6 + 0.15 * float(i), 0.22)
				cr.mesh = pm
				cr.position = Vector3(0.9 + 0.3 * float(i), 0.3, 0.8)
				cr.material_override = _uw_mat(Color("9cffe8"), 1.4)
				d.add_child(cr)
			_uw_bubbles(d, 8, Vector3(-1.4, 0.6, -0.6))
			light.light_color = Color("b83bf0")
		"wd_abyss_trace":
			# Huge scale-marked slabs with cyan gouges; deep glowing plants.
			for i in 3:
				var slab := _uw_box(d, Vector3(1.6, 0.25, 1.0), Vector3(-1.2 + 1.2 * float(i), 0.14 + 0.1 * float(i), -0.9), rock, Vector3(0.2, 0.3 * float(i), 0.1))
				for j in 3:
					_uw_box(slab, Vector3(1.1, 0.03, 0.05), Vector3(0, 0.14, -0.3 + 0.3 * float(j)), _uw_mat(Color("37d6f5"), 2.0), Vector3(0, 0.35, 0))
			_uw_plants(d, 4, 1.8, Color("37d6f5"))
			_uw_bubbles(d, 6, Vector3(0, 0.3, 1.0))
			light.light_color = Color("37d6f5")
			light.light_energy = 1.6


## Cave discovery markers for the current underground seed (rebuilt if the seed changes).
func _build_cave_markers() -> void:
	var seed_now: int = host.state.ug.world_seed if host.state.ug != null else 0
	if seed_now == _cave_seed:
		return
	_cave_seed = seed_now
	for id in cave_markers:
		if is_instance_valid(cave_markers[id]):
			(cave_markers[id] as Node).queue_free()
	cave_markers.clear()
	for id in ExplorationState4T.CAVE_DISCOVERIES:
		var def := st().discovery_def(String(id))
		if not def.is_empty():
			cave_markers[id] = FeatureBuilder4T.discovery_marker(world_root, def, st())


## Recolours claimed markers (after a load or a claim).
func refresh_markers() -> void:
	for id in cave_markers:
		_dim(cave_markers[id], st().is_claimed(String(id)))
	for id in world_markers:
		_dim(world_markers[id], st().is_claimed(String(id)))
	for qid in q_markers:
		_dim(q_markers[qid], host.state.exp4q != null and host.state.exp4q.discoveries.has(qid))
	if host.frontier_ctl:
		for k in host.frontier_ctl.resident:
			var fn: Dictionary = host.frontier_ctl.resident[k].get("feature_nodes", {})
			for did in fn.get("discoveries", {}):
				_dim(fn.discoveries[did], st().is_claimed(String(did)))


static func _dim(n: Node3D, claimed: bool) -> void:
	if n == null or not is_instance_valid(n):
		return
	var mi := n.get_node_or_null("Shard") as MeshInstance3D
	if mi:
		var m := mi.material_override as StandardMaterial3D
		if m:
			m.albedo_color = Color(0.25, 0.30, 0.36) if claimed else FeatureBuilder4T.DISCOVERY_COLOR
			m.emission_enabled = not claimed
	n.set_meta("claimed", claimed)


func apply_world() -> void:
	_pip_key = ""
	_build_cave_markers()
	world_root.visible = host.state.planet_id == Phase2BState.HOME
	refresh_markers()


## All discovery points currently in the world (world + resident feature ones): id -> position.
func discovery_points() -> Dictionary:
	var out := {}
	for id in ExplorationState4T.WORLD_DISCOVERIES:
		out[id] = st().discovery_def(String(id)).position
	for id in cave_markers:
		if is_instance_valid(cave_markers[id]):
			out[id] = (cave_markers[id] as Node3D).position
	if host.frontier_ctl:
		for k in host.frontier_ctl.resident:
			var f: Dictionary = host.frontier_ctl.resident[k].get("feature", {})
			# Sprint 2: a chunk shown across a seam is drawn at its image offset.
			var img: Vector3 = host.frontier_ctl.chunk_offset(String(k))
			for d in f.get("discoveries", []):
				out[String(d.id)] = (d.position as Vector3) + img
	return out


func tick(delta: float) -> void:
	if host.state.planet_id != Phase2BState.HOME:
		return
	_update_minimap()
	if host.state.ug != null and host.state.ug.world_seed != _cave_seed:
		_build_cave_markers()
	_seen_t += delta
	if _seen_t < 0.4:
		return
	_seen_t = 0.0
	var p: Vector3 = host.player.global_position
	var pts := discovery_points()
	for id in pts:
		var q: Vector3 = pts[id]
		if absf(q.y - p.y) < 4.0 and Vector2(q.x - p.x, q.z - p.z).length() < SEEN_RADIUS:
			if st().mark_seen(String(id)):
				var def := st().discovery_def(String(id))
				var msg := "Discovered: %s" % String(def.get("name", id))
				host.hud.show_toast(msg + "  [E] to inspect", 2.6)
				toasts.append(msg)
				SfxSynthScript.play_tone(self, &"discovery")


## Reveal (mark seen) every discovery of `types` within `radius` of `pos`; returns the ids.
## Used by the Survey Drone scan, Crystal Ore Sonar and Lantern Cave Flare.
func reveal_near(pos: Vector3, radius: float, types: Array = []) -> Array:
	var out: Array = []
	var pts := discovery_points()
	for id in pts:
		var q: Vector3 = pts[id]
		if Vector2(q.x - pos.x, q.z - pos.z).length() > radius:
			continue
		if not types.is_empty():
			var def := st().discovery_def(String(id))
			if not types.has(String(def.get("type", ""))):
				continue
		if st().mark_seen(String(id)):
			out.append(String(id))
	return out


func handles(it: Interactable) -> bool:
	return it != null and it.kind in ["discovery_4t", "discovery_4q", "shortcut_4t"]


func prompt_for(it: Interactable) -> String:
	if not handles(it):
		return ""
	match it.kind:
		"discovery_4q":
			var q: Dictionary = ExperienceState.DISCOVERY_DEFS.get(it.target_id, {})
			if host.state.exp4q != null and host.state.exp4q.discoveries.has(it.target_id):
				return "%s (already searched)" % String(q.get("name", "Cache"))
			return "[E] Search %s" % String(q.get("name", "Cache"))
		"discovery_4t":
			var def := st().discovery_def(it.target_id)
			if def.is_empty():
				return ""
			if st().is_claimed(it.target_id):
				return "%s (recorded)" % String(def.name)
			var block := st().claim_block(def)
			if block != "":
				return "%s — %s" % [String(def.name), block]
			if st().pending.has(it.target_id):
				return "[E] Collect the rest of %s" % String(def.name)
			return "[E] Inspect %s" % String(def.name)
		"shortcut_4t":
			var need := String(it.get_meta("need", ""))
			var typ := String(it.get_meta("type", ""))
			var label: String = {"cut_root": "Cut the ancient root", "mine_wall": "Mine the rubble", "ancient_door": "Open the ancient door",
				"repair_bridge": "Repair the root bridge"}.get(typ, "Open the way")
			var tool: String = {"cutting": " (Cutting Tool)", "mining": " (Mining Tool)", "repair": " (2 Alien wood)"}.get(need, "")
			return "[E] %s%s" % [label, tool]
	return ""


func interact(it: Interactable) -> bool:
	if not handles(it):
		return false
	match it.kind:
		"discovery_4q":
			var r4q: Dictionary = host.state.exp4q.claim_discovery(it.target_id)
			if bool(r4q.ok):
				_reward_toast(String(r4q.name), r4q.reward, {}, "")
				host._autosave("discovery")
			else:
				host.hud.show_toast(String(r4q.reason), 2.0)
			refresh_markers()
		"discovery_4t":
			var r: Dictionary = st().claim(it.target_id)
			last_claim = r
			if not bool(r.ok):
				host.hud.show_toast(String(r.reason), 2.4)
				return true
			_reward_toast(String(r.name), r.granted, r.left, String(r.info))
			SfxSynthScript.play_tone(self, &"deposit")
			ActionJuiceScript.spawn_burst(self, it.global_position + Vector3(0.0, 0.6, 0.0), FeatureBuilder4T.DISCOVERY_COLOR, 10, 2.2, 0.1, 0.4)
			refresh_markers()
			host._autosave("discovery")
		"shortcut_4t":
			var res: Dictionary = st().open_shortcut(it.target_id, String(it.get_meta("need", "")))
			if not bool(res.ok):
				host.hud.show_toast(String(res.reason), 2.2)
				return true
			var body := it.get_parent()
			ActionJuiceScript.spawn_burst(self, it.global_position + Vector3(0.0, 0.8, 0.0), Color(0.9, 0.75, 0.45), 12, 2.4, 0.1, 0.45)
			if body:
				body.queue_free()
			host.hud.show_toast("The way is open (shortcut saved)", 2.2)
			host._autosave("shortcut")
	return true


func _reward_toast(nm: String, granted: Dictionary, left: Dictionary, info: String) -> void:
	var parts: Array = []
	for iid in granted:
		parts.append("+%d %s" % [int(granted[iid]), String(host._db.item(String(iid)).get("name", iid))])
	var msg := nm
	if not parts.is_empty():
		msg += " · " + " ".join(parts)
	if not left.is_empty():
		msg += " · bag full: the rest waits here"
	if info != "" and parts.is_empty():
		msg += " · " + info
	host.hud.show_toast(msg, 3.2)
	toasts.append(msg)


func debug() -> Dictionary:
	var d := st().to_dict()
	var g := st().active_guidance(host.player.global_position)
	d["guidance"] = g
	d["last_claim"] = last_claim
	d["points"] = {}
	var pts := discovery_points()
	var cam: Camera3D = host.get_viewport().get_camera_3d()
	for id in pts:
		var q: Vector3 = pts[id]
		var row := [snappedf(q.x, 0.01), snappedf(q.y, 0.01), snappedf(q.z, 0.01)]
		if cam:
			var sp := cam.unproject_position(q + Vector3.UP * 0.4)
			row.append(roundi(sp.x))
			row.append(roundi(sp.y))
		d.points[id] = row
	d["toasts"] = toasts.slice(-6)
	d["last_ability"] = last_ability
	return d


## Feeds the HUD minimap: active waypoint and seen surface discoveries.
func _update_minimap() -> void:
	if host.hud == null or host.hud.minimap == null:
		return
	var mm = host.hud.minimap
	var w := st().waypoint(st().active_waypoint)
	if w.is_empty():
		mm.waypoint = {}
	else:
		mm.waypoint = {"name": String(w.name), "x": float(w.x), "z": float(w.z), "layer": String(w.layer),
			"color": WorldMap4T.COLORS.get(String(w.color), Color.WHITE)}
	var pkey := "%d|%d|%d" % [st().seen.size(), st().claimed.size(), host.state.frontier.world_seed]
	if pkey == _pip_key:
		return
	_pip_key = pkey
	var pips: Array = []
	for id in st().seen:
		var d := st().discovery_def(String(id))
		if d.is_empty() or String(d.get("layer", "surface")) != "surface":
			continue
		var q: Vector3 = d.position
		pips.append({"xz": Vector2(q.x, q.z), "claimed": st().is_claimed(String(id))})
	mm.discovery_pips = pips


## World candidates for the 4S companion abilities (resident Frontier nodes and harvest nodes,
## wildlife), in the format SandboxState4S.use_companion_ability expects.
func ability_candidates(pos: Vector3, layer: String) -> Array:
	var out: Array = []
	if layer != "surface" or host.frontier_ctl == null:
		return out
	for k in host.frontier_ctl.resident:
		var spec: Dictionary = host.frontier_ctl.resident[k].spec
		var img: Vector3 = host.frontier_ctl.chunk_offset(String(k))   # Sprint 2 seam image offset
		for n in spec.get("nodes", []):
			var left: int = host.state.frontier.node_charges_left(String(n.id), int(n.max_charges))
			out.append({"id": String(n.id), "pos": (n.position as Vector3) + img, "kind": "ore" if String(n.kind) == "frontier_ore" else "plant", "charges": left, "layer": "surface"})
		for h in spec.get("harvest_nodes", []):
			out.append({"id": String(h.id), "pos": (h.position as Vector3) + img, "kind": String(h.type), "charges": 1, "layer": "surface"})
	return out


## Phase 4T world effect of a 4S companion ability: reveal discoveries of the matching kind.
const ABILITY_REVEALS := {
	"detect_ore_nodes": ["rare_mineral", "hidden_cave", "ancient_tech"],
	"detect_flora_nodes": ["research_specimen", "weather_resource", "creature_habitat"],
	"illuminate_and_reveal_hazards": ["ancient_inscription", "hidden_cave", "lost_equipment"],
	"detect_enemies_and_boost_crit": ["guardian_trace", "creature_habitat"],
	"mount_speed_and_cargo": ["expedition_cache", "scenic_landmark"],
	"shield_reduce_25pct_8s": [],
}


func on_companion_ability(effect: String, pos: Vector3, detected: Array) -> String:
	var types: Array = ABILITY_REVEALS.get(effect, [])
	var found: Array = []
	if not types.is_empty():
		found = reveal_near(pos, 24.0, types)
	last_ability = {"effect": effect, "detected": detected.size(), "revealed": found}
	var msg := ""
	if detected.size() > 0:
		msg += " %d node%s pinged" % [detected.size(), "" if detected.size() == 1 else "s"]
	if not found.is_empty():
		msg += " · %d discover%s marked on the map" % [found.size(), "y" if found.size() == 1 else "ies"]
		host.hud.show_toast("Companion ability:" + msg, 2.6)
	return msg

