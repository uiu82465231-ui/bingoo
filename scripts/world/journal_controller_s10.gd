class_name JournalControllerS10
extends Node3D
## Sprint 10 Field Journal, Scan Pulse and Planet Loop, scene side (`ForestLanding.journal_ctl`). Rules: `state.journal10`
## (JournalS10).
##   - Scan Pulse ([`], sim action `scan_pulse`; never [E]): on the home planet's surface it records the best target in range:
##     a Sprint 7 giant (group megafauna_s7, canonical position), a Sprint 3 animal (group fauna_s3), a Sprint 5 prop / Sprint 6
##     Cave Hill of a resident Frontier chunk, or a Sprint 8 Sealed Basalt Monolith. Distances use WorldWrap.wrapped_delta, so a
##     target across the seam counts. A flat ring (built once at setup, only shown and scaled) and a soft chime play; a toast tells
##     what was recorded (never while a modal or menu is open). No light node, no node added per pulse (no occlusion rescans).
##   - Planet Loop: the band the explorer stands in is updated only when its Frontier chunk changes (no per-frame work otherwise).
##   - Antipodal Waystone: FrontierController._load_chunk builds it in its chunk (JournalS10.waystone_site, before the S5 scatter,
##     which keeps clear of it). Non-blocking (no collider). Walking within 6 m or [E] records `antipode_reached`.
##   - The Field Journal window ([F1]): FieldJournalPanelS10.

const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")

const RING_S := 0.7
const RING_MAX_R := 10.0
const WAYSTONE_NODE := "WaystoneS10"

static var _waystone_mesh: ArrayMesh

var host                                  # ForestLanding
var panel: FieldJournalPanelS10
var ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _ring_t := 0.0
var _last_chunk := Vector2i(999999, 999999)
var _near_site := false
var waystone_nodes: Array[Node3D] = []
var pulses := 0
var last_scan := {}
var last_toast := ""
var sector_updates := 0                   # journal.visit calls (QA: only on chunk changes)


func setup(p_host) -> void:
	host = p_host
	name = "JournalCtlS10"
	ring = MeshInstance3D.new()
	ring.name = "ScanRingS10"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 4
	ring.mesh = tm
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(0.55, 1.0, 0.88, 0.8)
	_ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_ring_mat.disable_fog = true
	_ring_mat.render_priority = -1
	ring.material_override = _ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	add_child(ring)
	panel = FieldJournalPanelS10.new()
	host.add_child(panel)
	panel.setup(host)


func journal() -> JournalS10:
	return host.state.journal10 if host != null and host.state != null else null


func surface_ok() -> bool:
	var st = host.state
	if st == null or st.planet_id != Phase2BState.HOME or st.location != "planet":
		return false
	if st.ug != null and st.ug.is_underground():
		return false
	return not st.cave.in_cave and not st.in_dungeon()


func site() -> Dictionary:
	if host == null or host.state == null or host.state.frontier == null:
		return {}
	return JournalS10.waystone_site(host.state.frontier)


# --- per frame -------------------------------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	if _ring_t > 0.0:
		_tick_ring(delta)
	var j := journal()
	if j == null or not surface_ok():
		return
	var ppos: Vector3 = host.player.global_position
	var c := FrontierState.world_to_chunk(ppos)
	if c != _last_chunk:
		_last_chunk = c
		_on_chunk_changed(j, ppos, c)
	if _near_site and not j.antipode_reached:
		var sp: Dictionary = site()
		if not sp.is_empty() and WorldWrap.wrapped_distance_xz(ppos, sp.pos) <= JournalS10.WAYSTONE_REACH_M:
			_reach_antipode()


func _on_chunk_changed(j: JournalS10, ppos: Vector3, c: Vector2i) -> void:
	sector_updates += 1
	for ev: String in j.visit(ppos):
		if ev == "circumnav_complete":
			_toast("Planet Loop complete! You walked all the way around the planet and came home · Field Journal [F1]", 4.5)
			SfxSynthScript.play_tone(self, &"discovery")
			if host.has_method("_autosave"):
				host._autosave("circumnavigation")
	var sp: Dictionary = site()
	_near_site = false
	if not sp.is_empty():
		var wc := WorldWrap.wrap_chunk(c.x, c.y)
		_near_site = WorldWrap.chunk_dist2(wc, Vector2i(int(sp.cx), int(sp.cz))) <= 2


func _tick_ring(delta: float) -> void:
	_ring_t = maxf(0.0, _ring_t - delta)
	var k := 1.0 - _ring_t / RING_S
	var r := lerpf(0.6, RING_MAX_R, k)
	ring.scale = Vector3(r, 1.0, r)
	_ring_mat.albedo_color.a = 0.8 * (1.0 - k)
	if _ring_t <= 0.0:
		ring.visible = false


func _toast(text: String, secs := 3.0) -> void:
	last_toast = text
	if host.hud == null or host.combat_paused():
		return
	host.hud.show_toast(text, secs)


# --- Scan Pulse ------------------------------------------------------------------------------------------------------------

## Scan targets around `from` (every candidate; JournalS10.pick_target applies range / priority): [{entry, pos, node}].
func candidates(from: Vector3) -> Array:
	var out: Array = []
	var tree := get_tree()
	if tree == null:
		return out
	for n in tree.get_nodes_in_group(MegafaunaS7.GROUP):
		var mb := n as MegafaunaBodyS7
		if mb != null and mb.is_alive() and mb.is_visible_in_tree():
			out.append({"entry": mb.sid, "pos": mb.canon_pos, "node": mb})
	for n in tree.get_nodes_in_group("fauna_s3"):
		var fb := n as FaunaBodyS3
		if fb != null and fb.is_alive() and fb.is_visible_in_tree():
			out.append({"entry": fb.fauna_id, "pos": fb.global_position, "node": fb})
	var fc = host.get("frontier_ctl")
	if fc != null:
		var reach := float(JournalS10.SCAN_RANGE[JournalS10.CAT_FLORA]) + WorldWrap.CHUNK_SIZE
		for k in fc.resident:
			var rec: Dictionary = fc.resident[k]
			var rv: Variant = rec.get("root")
			if not is_instance_valid(rv) or not (rv is Node3D):
				continue
			var root := rv as Node3D
			var spec: Dictionary = rec.get("spec", {})
			var crect: Variant = spec.get("rect")
			if crect is Rect2:
				var cc := (crect as Rect2).get_center()
				var rd := WorldWrap.wrapped_delta(from, Vector3(cc.x, 0.0, cc.y))
				if Vector2(rd.x, rd.z).length() > reach:
					continue   # the whole chunk (canonical rect, 16 m) is out of reach
			var props: Dictionary = rec.get("s5_props", {})
			for key in props:
				var pv: Variant = props[key]
				if not is_instance_valid(pv) or not (pv is DestructiblePropS5):
					continue
				var dp := pv as DestructiblePropS5
				if dp.felled:
					continue
				var eid := JournalS10.entry_for_kind(dp.s5_kind)
				if eid != "":
					out.append({"entry": eid, "pos": dp.global_position, "node": dp})
			for ch in root.get_children():
				if String(ch.name).begins_with("DecorS5_") and String((ch as Node).get_meta("s5_kind", "")) == "cave_hill":
					out.append({"entry": "cave_hill", "pos": (ch as Node3D).global_position, "node": ch})
			var mono: Dictionary = rec.get("s8_monolith", {})
			var mn: Variant = mono.get("node")
			if mn is Node3D and is_instance_valid(mn):
				out.append({"entry": "sealed_monolith", "pos": (mn as Node3D).global_position, "node": mn})
	return out


## [`] Scan Pulse. Returns the JournalS10.record_scan result ({ok: false, reason} when nothing was recorded).
func scan_pulse() -> Dictionary:
	var j := journal()
	if j == null:
		return {"ok": false, "reason": "No journal"}
	if not surface_ok():
		_toast("The Scan Pulse works out on the planet surface", 2.0)
		return {"ok": false, "reason": "Not on the surface"}
	if not j.can_scan():
		_toast("Scanner recharging...", 1.2)
		return {"ok": false, "reason": "Scanner recharging"}
	pulses += 1
	var from: Vector3 = host.player.global_position
	ring.global_position = Vector3(from.x, from.y + 0.12, from.z)
	ring.scale = Vector3(0.6, 1.0, 0.6)
	ring.visible = true
	_ring_t = RING_S
	SfxSynthScript.play_tone(self, &"lumen_chime", -14.0)
	var tgt := j.pick_target(from, candidates(from))
	if tgt.is_empty():
		_toast("Scan Pulse: nothing in range to record", 1.8)
		last_scan = {"ok": false, "reason": "Nothing in range"}
		return last_scan
	var gs: GameState1B = host.state
	var r := j.record_scan(String(tgt.entry), gs.bag, gs.locker)
	r["target"] = tgt.get("node")
	last_scan = r
	if not bool(r.ok):
		_toast(String(r.get("reason", "")), 1.6)
		return r
	var e := JournalS10.entry(String(r.id))
	var cat := String(e.cat)
	var pr := j.category_progress(cat)
	if bool(r.first):
		var bits := PackedStringArray()
		for it in r.bonus:
			bits.append("+%d %s" % [int((it as Array)[1]), String(gs.db.item(String((it as Array)[0])).get("name", (it as Array)[0]))])
		for it in r.to_locker:
			bits.append("%d %s -> ship locker" % [int((it as Array)[1]), String(gs.db.item(String((it as Array)[0])).get("name", (it as Array)[0]))])
		_toast("New journal entry: %s (%s %d/%d)%s" % [String(e.name), String(JournalS10.CATEGORY_NAMES[cat]), pr[0], pr[1],
			(" · " + ", ".join(bits)) if not bits.is_empty() else ""], 3.0)
		SfxSynthScript.play_tone(self, &"discovery")
	else:
		_toast("Scanned %s again (x%d)" % [String(e.name), int(r.count)], 1.6)
	return r


# --- Antipodal Waystone ------------------------------------------------------------------------------------------------------

## The waystone site when (cx, cz) of `spec` is its chunk, else {}.
func waystone_spot(spec: Dictionary) -> Dictionary:
	var sp := site()
	if sp.is_empty() or spec.is_empty() or int(spec.get("cx", 0)) != int(sp.cx) or int(spec.get("cz", 0)) != int(sp.cz):
		return {}
	return sp


static func waystone_mesh() -> ArrayMesh:
	if _waystone_mesh != null:
		return _waystone_mesh
	var st := WorldMeshBuilderS5._st()
	var g := WorldMeshBuilderS5._st()
	var rng := WorldMeshBuilderS5._rng(1013)
	var stone := Color(0.30, 0.29, 0.36)
	var stone_hi := Color(0.46, 0.44, 0.54)
	WorldMeshBuilderS5._blob(st, Vector3(0.0, 0.05, 0.0), Vector3(1.3, 0.32, 1.3), 3, 9, rng, 0.08, stone.darkened(0.2), stone)   # plinth
	WorldMeshBuilderS5._trunk(st, Vector3(0.0, 0.2, 0.0), 2.6, 0.5, 0.26, 3, 6, Vector3(0.0, 0.0, 0.0), rng, stone, stone_hi, stone_hi)
	WorldMeshBuilderS5._crystal(g, Vector3(0.0, 2.75, 0.0), Vector3.UP, 0.2, 0.7, Color(1.0, 0.82, 0.42))   # honey crystal cap
	for i in 4:   # four small standing stones around it, each with a glowing rune nub
		var a := TAU * float(i) / 4.0 + 0.4
		var p := Vector3(cos(a) * 1.9, 0.0, sin(a) * 1.9)
		WorldMeshBuilderS5._trunk(st, p, 0.8, 0.2, 0.14, 1, 5, Vector3.ZERO, rng, stone.darkened(0.1), stone, stone)
		WorldMeshBuilderS5._blob(g, p + Vector3(0.0, 0.62, 0.0), Vector3(0.07, 0.07, 0.07), 2, 5, rng, 0.0, Color(0.55, 1.0, 0.86), Color(0.8, 1.0, 0.95))
	_waystone_mesh = WorldMeshBuilderS5._commit(st, g, true)
	return _waystone_mesh


## Builds the Antipodal Waystone under a chunk root (canonical local position). No collider: it never blocks a path.
func build_waystone(root: Node3D, sp: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = WAYSTONE_NODE
	n.position = sp.pos
	n.rotation.y = float(sp.get("yaw", 0.0))
	var mi := MeshInstance3D.new()
	mi.name = "Stone"
	mi.mesh = waystone_mesh()
	n.add_child(mi)
	var it := Interactable.new()
	it.name = "Use"
	it.kind = JournalS10.WAYSTONE_KIND
	it.target_id = "antipode"
	it.prompt = "Touch the Antipodal Waystone"
	it.range_m = 2.8
	it.max_height_diff = 1.4
	n.add_child(it)
	root.add_child(n)
	var keep: Array[Node3D] = []
	for w in waystone_nodes:
		if is_instance_valid(w):
			keep.append(w)
	keep.append(n)
	waystone_nodes = keep
	return n


func prompt_for(it: Interactable) -> String:
	if it == null or it.kind != JournalS10.WAYSTONE_KIND:
		return ""
	var j := journal()
	if j != null and j.antipode_reached:
		return "[E] Antipodal Waystone · the far side of the planet (recorded)"
	return "[E] Touch the Antipodal Waystone"


func interact(it: Interactable) -> bool:
	if it == null or it.kind != JournalS10.WAYSTONE_KIND:
		return false
	if not _reach_antipode():
		_toast("Antipodal Waystone · already in your Field Journal [F1] (Planet Loop)", 2.2)
	return true


func _reach_antipode() -> bool:
	var j := journal()
	if j == null or not j.reach_antipode():
		return false
	_toast("Antipodal Waystone reached! You stand on the far side of the planet · Field Journal [F1]", 4.0)
	SfxSynthScript.play_tone(self, &"discovery")
	var p: Vector3 = host.player.global_position
	ActionJuice.spawn_burst(self, p + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.82, 0.42, 0.9), 14, 2.4, 0.12, 0.5)
	if host.has_method("_autosave"):
		host._autosave("antipode")
	return true


# --- Field Journal window ----------------------------------------------------------------------------------------------------

func open_journal(tab := "") -> void:
	panel.open(tab)


func debug() -> Dictionary:
	var d := journal().debug() if journal() != null else {}
	var sp := site()
	d["site"] = [snappedf((sp.pos as Vector3).x, 0.1), snappedf((sp.pos as Vector3).z, 0.1)] if not sp.is_empty() else []
	d["panel_open"] = panel.is_open() if panel != null else false
	d["tab"] = panel.tab if panel != null else ""
	d["pulses"] = pulses
	d["sector_updates"] = sector_updates
	return d
