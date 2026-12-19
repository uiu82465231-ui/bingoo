class_name MegafaunaControllerS7
extends Node3D
## Sprint 7 megafauna spawner (`FrontierController.megafauna_s7`). At most one body per species (Sprint 11: MAX_ACTIVE = 1 in all,
## the explorer's biome first; see rescan()): every RESCAN_S the
## nearest territory of each species within MegafaunaS7.TERRITORY_RADIUS_CHUNKS of the explorer's chunk is chosen
## (MegafaunaS7.nearest_territory: Frontier biome, >= 35 m from the landing / ship / SafeSpawn core, gates, settlements and cave
## entrances); a body whose territory falls out of range is freed, a defeated one waits for its respawn (HarvestState capture).
## Bodies are children of this node in the group "megafauna_s7" (never "enemy" / "wildlife"), only on the home surface, frozen under
## modals. Footsteps / shockwaves add a small camera micro-shake (Settings: Screen Shake). Canopy Titans shed glowing pods (E).

const RESCAN_S := 1.5
const POD_KIND := "megafauna_pod_s7"
const MAX_PODS := 3

var host                                  # ForestLanding
var bodies: Dictionary = {}               # sid -> MegafaunaBodyS7
var pods: Array[Interactable] = []
var spawns := 0
var shake := 0.0
var pods_collected := 0
var _rescan_left := 0.0
var _scan_chunk := Vector2i(1 << 30, 1 << 30)   # the explorer's (wrapped) chunk at the last rescan
var _cam_off := Vector2.ZERO


func setup(p_host) -> void:
	host = p_host
	name = "MegafaunaS7"


func on_surface() -> bool:
	return host != null and host.state != null and host.state.planet_id == Phase2BState.HOME and not host.state.cave.in_cave \
		and not host.state.ug.is_underground() and not host.state.in_dungeon()


func active_count() -> int:
	var n := 0
	for k in bodies:
		var b: MegafaunaBodyS7 = bodies[k]
		if is_instance_valid(b) and b.is_alive():
			n += 1
	return n


## Called every physics frame by FrontierController.tick.
func tick(delta: float) -> void:
	if host == null or host.state == null:
		return
	var surf := on_surface()
	visible = surf
	if not surf:
		if not bodies.is_empty():
			clear_all()
		_settle_camera(delta)
		return
	if ModalFreeze.frozen_host(host):
		return
	_rescan_left -= delta
	# Rescan at once when the explorer enters another chunk (walk, dash, teleport, beacon), so which giants exist follows where
	# the explorer is, not the phase of the RESCAN_S timer; the timer still catches respawns and defeats in place.
	if _rescan_left <= 0.0 or _explorer_chunk() != _scan_chunk:
		_rescan_left = RESCAN_S
		rescan()
	_settle_camera(delta)


func _explorer_chunk() -> Vector2i:
	if host.player == null:
		return _scan_chunk
	var pc := FrontierState.world_to_chunk(WorldWrap.wrap_pos(host.player.global_position))
	return WorldWrap.wrap_chunk(pc.x, pc.y)


## Sprint 11: how many giants may live at once (MegafaunaS7.MAX_ACTIVE x the global life_density).
func max_active() -> int:
	return LifeDensityS11.scale_count(MegafaunaS7.MAX_ACTIVE)


## The home-planet biome under the explorer ("" off the Frontier grid).
func explorer_biome() -> String:
	if host.player == null or host.state.frontier == null:
		return ""
	# the biome of the explorer's chunk (its centre), so standing on a biome edge never flips the choice back and forth
	var c := _explorer_chunk()
	var mid := FrontierState.chunk_rect(c.x, c.y).get_center()
	return String(host.state.frontier.biome_at(mid.x, mid.y))


## Chooses / frees the bodies around the explorer. A living body stays while its territory is within one chunk of the scan radius
## (no pop when a nearer territory appears); otherwise it is freed. Sprint 11 Calm Planet: at most max_active() giants (1), the
## species of the biome the explorer stands in first (so the Basalt Behemoth of the S8 bait / monolith loop is the one met in
## the Crystal Highlands), then the nearest territory; a giant from another biome makes way when the explorer's biome has its own.
func rescan() -> void:
	var fs: FrontierState = host.state.frontier
	if fs.world_seed <= 0:
		return
	var center := _explorer_chunk()
	_scan_chunk = center
	var here := explorer_biome()
	for sid in MegafaunaS7.ids():
		if bodies.has(sid):
			var cur: MegafaunaBodyS7 = bodies[sid]
			var keep := cur.is_alive() and not cur.is_queued_for_deletion()
			if keep:
				var tk := cur.territory_key.split(",")
				var tc := Vector2i(int(tk[0]), int(tk[1]))
				keep = WorldWrap.chunk_dist2(tc, center) <= (MegafaunaS7.TERRITORY_RADIUS_CHUNKS + 1) * (MegafaunaS7.TERRITORY_RADIUS_CHUNKS + 1) * 2
			if not keep:
				bodies.erase(sid)
				cur.queue_free()
	var cand: Array = []
	for sid in MegafaunaS7.ids():
		var want := MegafaunaS7.nearest_territory(fs, sid, center)
		if want.is_empty() or host.state.res4j.is_creature_defeated(String(want.loot_id)):
			continue
		var d2 := WorldWrap.chunk_dist2(center, Vector2i(int(want.cx), int(want.cz)))
		cand.append([0 if MegafaunaS7.home_biome(sid) == here else 1, d2, sid, want])
	cand.sort_custom(func(a, b): return (a[0] < b[0]) if a[0] != b[0] else ((a[1] < b[1]) if a[1] != b[1] else String(a[2]) < String(b[2])))
	# a giant of another biome makes way for the giant of the biome the explorer stands in, when that one is nearer
	if not cand.is_empty() and int(cand[0][0]) == 0 and not bodies.has(String(cand[0][2])) and active_count() >= max_active():
		for sid in bodies.keys():
			var other: MegafaunaBodyS7 = bodies[sid]
			if MegafaunaS7.home_biome(String(sid)) == here:
				continue
			var ok := other.territory_key.split(",")
			var od2 := WorldWrap.chunk_dist2(center, Vector2i(int(ok[0]), int(ok[1])))
			if od2 > int(cand[0][1]):
				bodies.erase(sid)
				other.queue_free()
				break
	for c in cand:
		var sid := String(c[2])
		var want: Dictionary = c[3]
		if bodies.has(sid) or active_count() >= max_active():
			continue
		var b := MegafaunaBodyS7.new()
		b.setup(host, sid, want)
		add_child(b)
		b.step_ms(0)
		b.defeated.connect(_on_defeated)
		bodies[sid] = b
		spawns += 1


func _on_defeated(b: MegafaunaBodyS7) -> void:
	if bodies.has(b.sid) and bodies[b.sid] == b:
		bodies.erase(b.sid)
	b.queue_free()


func clear_all() -> void:
	for k in bodies:
		var b: MegafaunaBodyS7 = bodies[k]
		if is_instance_valid(b):
			b.queue_free()
	bodies.clear()
	for p in pods:
		if is_instance_valid(p):
			p.queue_free()
	pods.clear()


func apply_world() -> void:
	clear_all()
	_rescan_left = 0.0
	_scan_chunk = Vector2i(1 << 30, 1 << 30)


# --- camera micro-shake ----------------------------------------------------------------------------------------------

func add_shake(amount: float) -> void:
	shake = clampf(shake + amount, 0.0, 0.35)


func _settle_camera(delta: float) -> void:
	var cam: Camera3D = null
	if host != null and host.get("camera_rig") != null and host.camera_rig.camera != null:
		cam = host.camera_rig.camera
	if cam == null:
		return
	var allowed := true
	if host.get("menu_ui") != null and host.menu_ui != null and host.menu_ui.settings != null:
		allowed = bool(host.menu_ui.settings.screen_shake)
	shake = maxf(0.0, shake - delta * 0.9)
	var off := Vector2.ZERO
	if allowed and shake > 0.001:
		var t := float(Time.get_ticks_msec()) / 1000.0
		off = Vector2(sin(t * 47.0), cos(t * 53.0)) * shake
	cam.h_offset += off.x - _cam_off.x
	cam.v_offset += off.y - _cam_off.y
	_cam_off = off


# --- Canopy Titan pods -----------------------------------------------------------------------------------------------

func spawn_pod(b: MegafaunaBodyS7) -> void:
	pods = pods.filter(func(p: Interactable) -> bool: return is_instance_valid(p))
	if pods.size() >= MAX_PODS:
		return
	var it := Interactable.new()
	it.name = "TitanPod_%d" % pods.size()
	it.kind = POD_KIND
	it.target_id = b.loot_id
	it.prompt = "Gather a glowing Titan pod"
	it.range_m = 1.8
	it.needs_facing = false
	var spot := b.global_position + Vector3(cos(float(b.pods_shed)) * 3.5, 0.0, sin(float(b.pods_shed)) * 3.5)
	add_child(it)
	it.global_position = Vector3(spot.x, 0.0, spot.z)
	var mi := MeshInstance3D.new()
	mi.name = "Pod"
	mi.mesh = WorldMeshBuilderS5.mesh("mushroom_ring")
	mi.scale = Vector3.ONE * 0.35
	it.add_child(mi)
	var lt := OmniLight3D.new()
	lt.position = Vector3(0.0, 0.4, 0.0)
	lt.light_color = Color(0.45, 1.0, 0.85)
	lt.omni_range = 2.5
	lt.light_energy = 0.8
	it.add_child(lt)
	pods.append(it)


func prompt_for(it: Interactable) -> String:
	if it != null and it.kind == POD_KIND:
		return "[E] Gather a glowing Titan pod"
	return ""


func interact(it: Interactable) -> bool:
	if it == null or it.kind != POD_KIND:
		return false
	var gs = host.state
	var bits: PackedStringArray = []
	for e in MegafaunaS7.POD_ITEMS:
		var iid := String((e as Array)[0])
		var n := int((e as Array)[1])
		var left: int = gs.bag.add(iid, n)
		if left > 0:
			gs.locker.add(iid, left)
		gs.res4j.discover_resource(iid)
		bits.append("+%d %s" % [n, String(gs.db.item(iid).get("name", iid))])
	pods_collected += 1
	host.hud.show_toast("Titan pod: %s" % ", ".join(bits), 2.2)
	pods.erase(it)
	it.queue_free()
	host._autosave("titan_pod")
	return true


func debug() -> Dictionary:
	var rows: Array = []
	for k in bodies:
		var b: MegafaunaBodyS7 = bodies[k]
		if is_instance_valid(b):
			rows.append({"sid": b.sid, "territory": b.territory_key, "hp": b.hp, "state": b.brain.state_name(),
				"pos": [b.canon_pos.x, b.canon_pos.z]})
	return {"active": active_count(), "spawns": spawns, "bodies": rows, "pods": pods.size(), "pods_collected": pods_collected}
