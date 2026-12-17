class_name BeaconController4U
extends Node
## Phase 4U Exploration Beacon fast travel (scene side). Rules: `BeaconState4U` (`state.beacons4u`).
##
## - Every placed `exploration_beacon` (4S utility) gets a world visual on its layer: navy plinth,
##   mast, glowing prism (amber = not activated, mint = active), a small light and a name label,
##   plus an Interactable `exploration_beacon` (outranks discovery markers, see 4U-01).
## - E on an inactive beacon activates it; E on an active one opens `BeaconTravelPanel` (destinations
##   with distance, layer and why a beacon cannot be reached).
## - Travel: eligibility (`BeaconState4U.check_travel` with the scene context), destination chunk loaded
##   first, a safe floor found by ray + capsule test; when none is found the explorer stays where they were
##   (nothing changed). Inventory / equipment / companions are never copied: the same explorer moves, the
##   follower companion and Lumen snap beside them.

const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const KIND := "exploration_beacon"
const BODY_R := 0.32          # solid mast / plinth cylinder
const PASS_W := 0.70          # an explorer's width (capsule 0.64 m) plus a margin: the gap the body must leave open
const SYNC_S := 0.5
const COMBAT_HOLD_MS := 6000
const HOSTILE_RADIUS := 12.0
const ARRIVE_OFFSETS := [Vector3(0, 0, 1.5), Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0), Vector3(0, 0, -1.5),
	Vector3(1.2, 0, 1.2), Vector3(-1.2, 0, 1.2), Vector3(2.4, 0, 0), Vector3(0, 0, 2.6)]

var host   # ForestLanding
var root: Node3D
var visuals: Dictionary = {}       # uid -> Node3D
var panel: BeaconTravelPanel
var from_uid := ""
var busy := false
var last_result: Dictionary = {}
var _sync_left := 0.0
var _last_hp := -1
## Phase 4W-05A: game-time post-damage combat lockout (never expires during true pause).
var _hurt_left_ms := 0.0
var _hurt_at_ms := -100000:
	set(v):
		_hurt_at_ms = v
		_hurt_left_ms = float(COMBAT_HOLD_MS) if v > 0 else 0.0


func setup(p_host) -> void:
	host = p_host
	name = "BeaconCtl4U"
	root = Node3D.new()
	root.name = "ExplorationBeacons"
	host.add_child(root)
	panel = BeaconTravelPanel.new()
	panel.setup(host, self)
	host.add_child(panel)


func st() -> BeaconState4U:
	return host.state.beacons4u


func _layer() -> String:
	if host.state.ug != null:
		return String(host.state.ug.current_layer)
	return "surface"


func apply_world() -> void:
	_sync_left = 0.0
	sync_visuals()


func tick(delta: float) -> void:
	_hurt_left_ms = maxf(0.0, _hurt_left_ms - delta * 1000.0)
	if host == null:
		return
	if host.player != null:
		if _last_hp >= 0 and host.player.hp < _last_hp:
			_hurt_left_ms = float(COMBAT_HOLD_MS)
		_last_hp = host.player.hp
	_sync_left -= delta
	if _sync_left <= 0.0:
		_sync_left = SYNC_S
		sync_visuals()


## Builds / frees beacon visuals so they match the placed utilities on the current layer.
func sync_visuals() -> void:
	var want := {}
	var layer := _layer()
	var home: bool = host.state.planet_id == Phase2BState.HOME
	for b in st().beacons():
		if home and String(b.layer) == layer:
			want[String(b.uid)] = b
	for uid in visuals.keys():
		if not want.has(uid):
			if is_instance_valid(visuals[uid]):
				(visuals[uid] as Node).queue_free()
			visuals.erase(uid)
	for uid in want:
		var b: Dictionary = want[uid]
		if not visuals.has(uid) or not is_instance_valid(visuals[uid]):
			visuals[uid] = _build(b)
		_style(visuals[uid], b)


func _mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


func _build(b: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "Beacon_" + String(b.uid)
	root.add_child(n)
	n.global_position = b.pos
	var plinth := MeshInstance3D.new()
	plinth.name = "Plinth"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.38
	cm.bottom_radius = 0.48
	cm.height = 0.22
	plinth.mesh = cm
	plinth.position = Vector3(0, 0.11, 0)
	plinth.material_override = _mat(Color("1d2742"))
	n.add_child(plinth)
	var rim := MeshInstance3D.new()
	rim.name = "Rim"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.40
	tm.outer_radius = 0.48
	rim.mesh = tm
	rim.position = Vector3(0, 0.23, 0)
	rim.material_override = _mat(Color("0c1021"))
	n.add_child(rim)
	var mast := MeshInstance3D.new()
	mast.name = "Mast"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 1.25, 0.12)
	mast.mesh = bm
	mast.position = Vector3(0, 0.85, 0)
	mast.material_override = _mat(Color("5f5a64"))
	n.add_child(mast)
	var prism := MeshInstance3D.new()
	prism.name = "Prism"
	var pm := PrismMesh.new()
	pm.size = Vector3(0.34, 0.5, 0.34)
	prism.mesh = pm
	prism.position = Vector3(0, 1.72, 0)
	n.add_child(prism)
	var light := OmniLight3D.new()
	light.name = "Glow"
	light.position = Vector3(0, 1.7, 0)
	light.omni_range = 4.0
	light.light_energy = 0.8
	n.add_child(light)
	var shadow := MeshInstance3D.new()
	shadow.name = "ContactShadow"
	var sp := PlaneMesh.new()
	sp.size = Vector2(1.2, 1.2)
	shadow.mesh = sp
	var smat := _mat(Color(0.02, 0.03, 0.08, 0.45))
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.material_override = smat
	shadow.position = Vector3(0, 0.01, 0)
	n.add_child(shadow)
	var lbl := Label3D.new()
	lbl.name = "Name"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.0075
	lbl.font_size = 22
	lbl.outline_size = 7
	lbl.position = Vector3(0, 2.35, 0)
	lbl.no_depth_test = true
	n.add_child(lbl)
	# A beacon built (or saved) right beside another solid (a landing tree trunk, a rock, a wall) would close the gap
	# between them into a notch the explorer wedges into: like a crowded 4S utility it then stays usable but not solid.
	if not _closes_a_gap(n.global_position):
		var col := StaticBody3D.new()
		col.name = "Body"
		col.collision_layer = 1
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = BODY_R
		cyl.height = 1.6
		cs.shape = cyl
		cs.position = Vector3(0, 0.8, 0)
		col.add_child(cs)
		n.add_child(col)
	var it := Interactable.new()
	it.name = "Use"
	it.kind = KIND
	it.target_id = String(b.uid)
	it.range_m = 2.2
	it.max_height_diff = 1.4
	it.position = Vector3(0, 0.6, 0)
	n.add_child(it)
	return n


## True when another Layer-1 solid stands closer to the beacon body than an explorer can pass (body radius + explorer
## width): the body would turn the two into one wall with a dead-end notch. Floors are left out (the probe starts 0.25 m up).
func _closes_a_gap(at: Vector3) -> bool:
	if root == null or not root.is_inside_tree():
		return false
	var probe := CylinderShape3D.new()
	probe.radius = BODY_R + PASS_W
	probe.height = 1.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = probe
	q.transform = Transform3D(Basis(), at + Vector3(0, 0.25 + probe.height * 0.5, 0))
	q.collision_mask = 1
	if host != null and host.player != null:
		q.exclude = [host.player.get_rid()]
	return not root.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _style(n: Node3D, b: Dictionary) -> void:
	var active := bool(b.active)
	var c := Color("5cf2d6") if active else Color("ffb54d")
	var prism := n.get_node("Prism") as MeshInstance3D
	if not n.has_meta("active") or bool(n.get_meta("active")) != active:
		prism.material_override = _mat(c, 1.6 if active else 0.7)
		(n.get_node("Glow") as OmniLight3D).light_color = c
		n.set_meta("active", active)
	var lbl := n.get_node("Name") as Label3D
	lbl.text = "%s%s" % [String(b.name), "" if active else "\n[E] Activate"]
	lbl.modulate = Color(0.62, 1.0, 0.9) if active else Color(1.0, 0.85, 0.55)


func owns(it: Interactable) -> bool:
	return it != null and it.kind == KIND


func prompt_for(it: Interactable) -> String:
	if not owns(it):
		return ""
	var b := st().beacon(it.target_id)
	if b.is_empty():
		return ""
	if not bool(b.active):
		return "[E] Activate %s · [U] Dismantle" % String(b.name)
	var n := 0
	for d in st().destinations(it.target_id):
		if bool(d.ok):
			n += 1
	return "[E] %s · Fast travel (%d destination%s) · [U] Dismantle" % [String(b.name), n, "" if n == 1 else "s"]


func interact(it: Interactable) -> bool:
	if not owns(it):
		return false
	var b := st().beacon(it.target_id)
	if b.is_empty():
		return true
	if not bool(b.active):
		var r := st().activate(it.target_id)
		host.hud.show_toast("%s activated · it can now be a fast-travel destination" % String(r.get("name", b.name)) if bool(r.ok) else String(r.reason), 2.6)
		sync_visuals()
		SfxSynthScript.play_tone(self, &"deposit")
		host._autosave("beacon_activate")
		return true
	open_panel(it.target_id, "interact_key")
	return true


## 4W-05C [U]: take a player-built beacon down. One atomic step on the 4S placed-utility list (the single beacon
## registry): the entry, its activation / custom name, world visual, prompt, map marker and fast-travel
## destination all disappear together; the 4S refund (100% of the build cost, nothing extra) goes to the bag, with the
## unlimited ship locker as overflow. Refused while a travel is in progress. Never moves the explorer.
func dismantle_target(it: Interactable) -> bool:
	if not owns(it):
		return false
	if busy:
		host.hud.show_toast("Wait for the fast travel to finish", 2.2)
		return true
	var uid := it.target_id
	var b := st().beacon(uid)
	if b.is_empty():
		return true
	var r: Dictionary = host.state.s4s.dismantle_utility(uid, host.state.bag, host.state.locker)
	if not bool(r.ok):
		host.hud.show_toast(String(r.reason), 2.2)
		return true
	st().prune()
	if from_uid == uid:
		from_uid = ""
	if panel.is_open():
		panel.close("dismantle")
	sync_visuals()
	SfxSynthScript.play_tone(self, &"deposit")
	host.hud.show_toast("Dismantled %s (materials refunded)" % String(b.name), 2.4)
	host._autosave("beacon_dismantle")
	return true


func open_panel(uid: String, source := "api") -> void:
	from_uid = uid
	panel.open(uid, source)


## Scene facts for `BeaconState4U.check_travel`.
func travel_context() -> Dictionary:
	var p = host.player
	var boss := false
	if host.guardian_ctl != null and host.guardian_ctl.active_boss != null and is_instance_valid(host.guardian_ctl.active_boss):
		boss = float(host.guardian_ctl.active_boss.hp) > 0.0
	var raid := false
	if host.state.defense != null:
		raid = bool(host.state.defense.raid_active())
	var building := false
	if host.get("outpost_ctl") != null and host.outpost_ctl != null:
		building = bool(host.outpost_ctl.build_mode)
	return {"in_combat": in_combat(), "combat_reason": combat_reason(), "boss": boss, "raid": raid, "dungeon": host.state.in_dungeon(),
		"vehicle": bool(p.in_vehicle), "remote": bool(p.remote_control), "traverse": String(p.traverse),
		"downed": bool(host.dying), "layer": _layer(), "building": building,
		"planet": "home" if host.state.planet_id == Phase2BState.HOME else "away"}


## Hurt in the last few seconds, or a hostile closing in nearby.
func in_combat() -> bool:
	return combat_reason() != ""


## "" when not in combat; otherwise what keeps the explorer in combat (shown in the refusal).
func combat_reason() -> String:
	if _hurt_left_ms > 0.0:
		return "you were just hurt"
	var pp: Vector3 = host.player.global_position
	for n in host.get_tree().get_nodes_in_group("enemy"):
		var e := n as Node3D
		if e == null or not e.is_visible_in_tree() or not e.can_process():
			continue
		if e.global_position.distance_to(pp) > HOSTILE_RADIUS:
			continue
		var hpv = e.get("hp")
		if hpv == null or float(hpv) <= 0.0:
			continue
		var path := String(e.get_script().resource_path) if e.get_script() != null else ""
		# Bosses count only while an encounter is under way (damaged and alive); a dormant Guardian in its
		# arena does not block travel. The active Guardian fight is also checked through `boss`.
		if e is GuardianBoss or path.ends_with("aethron_boss.gd"):
			var mx = e.get("max_hp")
			if mx != null and float(hpv) < float(mx):
				return "a Guardian fight is under way"
			continue
		var s = e.get("state")
		if path.ends_with("enemy_4o.gd") and s is int and int(s) != 0:
			return "%s is hunting you" % String(e.get("display_name") if e.get("display_name") != null else "a hostile")
		if path.ends_with("prototype_enemy.gd") and s is int and int(s) in [1, 2, 3, 4]:
			return "a hostile is attacking"
	return ""


## Fast travel from the panel's beacon to `to_uid`. Returns {ok, reason}. On failure nothing moves.
func travel(to_uid: String) -> Dictionary:
	if busy:
		return {"ok": false, "reason": "Travel already in progress"}
	var chk := st().check_travel(from_uid, to_uid, travel_context())
	if not bool(chk.ok):
		last_result = chk
		host.hud.show_toast(String(chk.reason), 2.6)
		return chk
	busy = true
	var to: Dictionary = chk.to
	var origin: Vector3 = host.player.global_position
	host.player.clear_orders()
	if host.player.click_orders:
		host.player.click_orders.cancel()
	if host.harvest_ctl:
		host.harvest_ctl.cancel_harvest(false)
	var dest: Vector3 = to.pos
	# Load the destination chunks and test / move in the same frame: the Frontier streamer unloads
	# chunks far from the explorer on its next tick (4U-05). Retry once after two frames if the floor
	# is not in the physics space yet.
	if host.frontier_ctl:
		host.frontier_ctl.ensure_floor_for(dest)
	var spot := safe_spot(dest)
	if spot == Vector3.INF:
		await host.get_tree().physics_frame
		await host.get_tree().physics_frame
		if host.frontier_ctl:
			host.frontier_ctl.ensure_floor_for(dest)
		spot = safe_spot(dest)
	if spot == Vector3.INF:
		busy = false
		last_result = {"ok": false, "reason": "%s: no safe ground beside it" % String(to.name), "origin": origin}
		host.hud.show_toast(String(last_result.reason) + " · you stay here", 2.8)
		return last_result
	host.player.teleport_to(spot)
	host.last_safe_position = spot
	host.camera_rig.snap_to_target()
	if host.pet != null:
		host.pet.set_status(host.state.pet_status, true)
	if host.companion_ctl != null and host.companion_ctl.actor != null:
		host.companion_ctl._teleport_near_player()
	st().record_travel()
	SfxSynthScript.play_tone(self, &"beacon_travel")
	host.hud.show_toast("Arrived at %s" % String(to.name), 2.4)
	busy = false
	last_result = {"ok": true, "to": String(to.uid), "origin": origin, "arrived": spot}
	host._autosave("beacon_travel")
	return last_result


## A floor spot beside `center` where the explorer's capsule fits; Vector3.INF when there is none.
## A spot outside every Guardian arena wins over one inside: arriving must never wake a dormant Guardian (its encounter
## would then block the next trip). A beacon built inside an arena still gets a spot there when nothing else fits.
func safe_spot(center: Vector3) -> Vector3:
	var inside_arena := Vector3.INF
	for off: Vector3 in ARRIVE_OFFSETS:
		var p := _free_spot(center, off)
		if p == Vector3.INF:
			continue
		if not in_guardian_arena(p):
			return p
		if inside_arena == Vector3.INF:
			inside_arena = p
	return inside_arena


static func in_guardian_arena(p: Vector3) -> bool:
	for gid in GuardianController.ARENAS:
		if (GuardianController.ARENAS[gid].rect as Rect2).has_point(Vector2(p.x, p.z)):
			return true
	return false


## `center + off` as a standing spot (floor below, capsule clear of world and enemy bodies), or Vector3.INF.
func _free_spot(center: Vector3, off: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = host.player.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.7
	var q := center + off
	var rq := PhysicsRayQueryParameters3D.create(q + Vector3.UP * 2.5, q + Vector3.DOWN * 3.0, 1)
	rq.exclude = [host.player.get_rid()]
	var hit := space.intersect_ray(rq)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.75:
		return Vector3.INF
	var p: Vector3 = hit.position
	if absf(p.y - center.y) > 1.2:
		return Vector3.INF
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = shape
	sq.transform = Transform3D(Basis(), p + Vector3(0, 0.05 + shape.height * 0.5, 0))
	sq.collision_mask = 1 | 4
	sq.exclude = [host.player.get_rid()]
	if not space.intersect_shape(sq, 1).is_empty():
		return Vector3.INF
	return p + Vector3(0, 0.05, 0)


func debug() -> Dictionary:
	var bs: Array = []
	for b in st().beacons():
		var v: Node3D = visuals.get(String(b.uid))
		var scr := Vector2(-1, -1)
		if v != null and is_instance_valid(v) and host.camera_rig != null and host.camera_rig.camera != null:
			var cam: Camera3D = host.camera_rig.camera
			if not cam.is_position_behind(v.global_position):
				scr = cam.unproject_position(v.global_position + Vector3(0, 0.6, 0))
		bs.append({"uid": b.uid, "name": b.name, "pos": [b.pos.x, b.pos.y, b.pos.z], "layer": b.layer, "active": b.active,
			"visual": v != null and is_instance_valid(v), "screen": [scr.x, scr.y]})
	return {"beacons": bs, "activated": st().activated.duplicate(), "travels": st().travels, "panel_open": panel.is_open(),
		"from": from_uid, "busy": busy, "last": last_result.duplicate(), "buttons": panel.button_points(),
		"go_calls": panel.go_calls, "last_go": panel.last_go.duplicate(),
		"events": panel.events.slice(maxi(0, panel.events.size() - 6)), "event_total": panel.event_total}
