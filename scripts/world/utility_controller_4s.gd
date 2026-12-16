class_name UtilityController4S
extends Node
## 4W-03B: the scene side of the 4S base utilities that had none (supply station, equipment rack, repair
## terminal, trophy display). Beacons stay with BeaconController4U. Rules: `SandboxState4S.placed_utilities`.
## Placeholder visuals only. [E] use, [C] take stored items back (supply station), [U] dismantle (full refund).

const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const KIND := "utility_4s"
const TYPES := ["expedition_supply_station", "equipment_rack", "repair_terminal", "guardian_trophy_display"]
## Sprint 3: farm buildings are placed through the same checked spot, but drawn / used by FarmingController (not in TYPES).
const PLACEABLE := ["expedition_supply_station", "equipment_rack", "repair_terminal", "guardian_trophy_display", "farm_plot", "rain_collector", "field_stove"]
const SYNC_S := 0.5
const PLACE_DIST := 1.5
const CLEAR_M := 1.5
const REPAIR_RANGE_M := 10.0
const COLORS := {
	"expedition_supply_station": Color("2f6f68"),
	"equipment_rack": Color("8a5a34"),
	"repair_terminal": Color("2f5f8a"),
	"guardian_trophy_display": Color("5b4690"),
}

var host   # ForestLanding
var root: Node3D
var visuals: Dictionary = {}   # uid -> Node3D
var _sync_left := 0.0


func setup(p_host) -> void:
	host = p_host
	name = "UtilityCtl4S"
	root = Node3D.new()
	root.name = "BaseUtilities"
	host.add_child(root)


func s4s() -> SandboxState4S:
	return host.state.s4s


func _layer() -> String:
	return String(host.state.ug.current_layer) if host.state.ug != null else "surface"


func apply_world() -> void:
	# A load or new game: rebuild from the saved list.
	for uid in visuals.keys():
		_drop(uid)
	_sync_left = 0.0
	sync_visuals()


func tick(delta: float) -> void:
	_sync_left -= delta
	if _sync_left <= 0.0:
		_sync_left = SYNC_S
		sync_visuals()


func entry(uid: String) -> Dictionary:
	for e in s4s().placed_utilities:
		if String(e.uid) == uid:
			return e
	return {}


static func pos_of(e: Dictionary) -> Vector3:
	var p: Array = e.get("pos", [0, 0, 0])
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


func sync_visuals() -> void:
	var want := {}
	if host.state.planet_id == Phase2BState.HOME:
		var layer := _layer()
		for e in s4s().placed_utilities:
			if String(e.id) in TYPES and String(e.layer) == layer:
				want[String(e.uid)] = e
	for uid in visuals.keys():
		if not want.has(uid):
			_drop(uid)
	for uid in want:
		if not visuals.has(uid):
			visuals[uid] = _build(want[uid])


func _drop(uid: String) -> void:
	var n: Node = visuals.get(uid)
	if n != null and is_instance_valid(n):
		root.remove_child(n)
		n.queue_free()
	visuals.erase(uid)


func _build(e: Dictionary) -> Node3D:
	var id := String(e.id)
	var n := Node3D.new()
	n.name = "Utility_" + String(e.uid)
	root.add_child(n)
	var at := pos_of(e)
	n.global_position = at
	var mesh := MeshInstance3D.new()
	mesh.name = "Body"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.9, 0.6)
	mesh.mesh = bm
	mesh.position = Vector3(0, 0.45, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLORS.get(id, Color.GRAY)
	mat.roughness = 0.85
	mesh.material_override = mat
	n.add_child(mesh)
	var lbl := Label3D.new()
	lbl.name = "Name"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.0075
	lbl.font_size = 22
	lbl.outline_size = 7
	lbl.position = Vector3(0, 1.45, 0)
	lbl.no_depth_test = true
	lbl.text = String(_def(id).get("name", id))
	n.add_child(lbl)
	# A utility saved on top of a station, a doorway marker or the explorer (builds from before 4W-03B had no
	# placement check) stays usable but not solid, so it can never block the way.
	if _crowding(at, String(e.uid)) == "" and _flat(at, host.player.global_position) > 0.8:
		var body := StaticBody3D.new()
		body.name = "Solid"
		body.collision_layer = 1
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = bm.size
		cs.shape = box
		cs.position = mesh.position
		body.add_child(cs)
		n.add_child(body)
	var it := Interactable.new()
	it.name = "Use"
	it.kind = KIND
	it.target_id = String(e.uid)
	it.range_m = 1.8
	it.max_height_diff = 1.4
	it.position = Vector3(0, 0.5, 0)
	n.add_child(it)
	return n


func _def(util_id: String) -> Dictionary:
	for d in s4s().base_utilities():
		if String(d.id) == util_id:
			return d
	return {}


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Name of the first other usable point closer than CLEAR_M, "" when the spot is free of them.
func _crowding(at: Vector3, own_uid: String) -> String:
	for node in get_tree().get_nodes_in_group("interactables"):
		var it := node as Interactable
		if it == null or not it.is_inside_tree() or not it.can_process() or it.is_queued_for_deletion():
			continue
		if it.kind == KIND and it.target_id == own_uid:
			continue
		if absf(it.global_position.y - at.y) < 2.0 and _flat(it.global_position, at) < CLEAR_M:
			return it.prompt if it.prompt != "Use" else it.kind.replace("_", " ")
	return ""


## Where a new utility would go (in front of the explorer): {ok, pos} or {ok=false, reason}. Nothing changes.
func place_spot() -> Dictionary:
	var p: PlayerController = host.player
	if host.state.planet_id != Phase2BState.HOME:
		return {"ok": false, "reason": "Base utilities can only be built on Verdant Moon"}
	if p.traverse != "walk" or p.in_vehicle or p.remote_control or p.is_down or host.dying:
		return {"ok": false, "reason": "Stand on solid ground to build"}
	var dir := Vector3(p.aim_dir.x, 0.0, p.aim_dir.z)
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var at := p.global_position + dir * PLACE_DIST
	var space: PhysicsDirectSpaceState3D = host.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 1.0, 1, [p.get_rid()])
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or absf((hit.position as Vector3).y - p.global_position.y) > 0.45:
		return {"ok": false, "reason": "No level floor in front of you"}
	at.y = (hit.position as Vector3).y
	# A wall between the explorer and the spot.
	var sight := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 0.6, at + Vector3.UP * 0.6, 1, [p.get_rid()])
	if not space.intersect_ray(sight).is_empty():
		return {"ok": false, "reason": "Something is in the way"}
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, 0.7, 0.9)
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.55)
	query.collision_mask = 1
	query.exclude = [p.get_rid()]
	if not space.intersect_shape(query, 1).is_empty():
		return {"ok": false, "reason": "No room here"}
	var blocked: String = host.state.outpost.utility_site_block(at, _layer())
	if blocked != "":
		return {"ok": false, "reason": blocked}
	var near := _crowding(at, "")
	if near != "":
		return {"ok": false, "reason": "Too close to %s" % near}
	return {"ok": true, "pos": at}


## Build from the menu: the spot is checked first, so a refusal consumes nothing.
func place(util_id: String) -> Dictionary:
	var spot := place_spot()
	if not bool(spot.ok):
		return spot
	var r := s4s().place_utility(util_id, spot.pos, _layer(), host.state.bag, host.state.locker)
	if bool(r.ok):
		sync_visuals()
		var fc: Variant = host.get("frontier_ctl")
		if fc != null:
			fc.s5_yield_to_structures()   # Sprint 5: scatter scenery gives way to the new utility
		host._autosave("utility_build")
	return r


func owns(it: Interactable) -> bool:
	return it != null and it.kind == KIND


func prompt_for(it: Interactable) -> String:
	if not owns(it):
		return ""
	var e := entry(it.target_id)
	if e.is_empty():
		return ""
	var nm := String(_def(String(e.id)).get("name", e.id))
	match String(e.id):
		"expedition_supply_station":
			return "%s (%d/%d stacks) · [E] Store materials  [C] Take back  [U] Dismantle" % [
				nm, (e.storage as Array).size(), int(_def(String(e.id)).get("storage_slots", 0))]
		"equipment_rack":
			return "%s · [E] Loadout Presets  [U] Dismantle" % nm
		"repair_terminal":
			return "%s · [E] Recharge weapon energy / repair  [U] Dismantle" % nm
	return "%s · [E] View attuned Guardians  [U] Dismantle" % nm


func interact(it: Interactable) -> bool:
	if not owns(it):
		return false
	var e := entry(it.target_id)
	if e.is_empty():
		return true
	match String(e.id):
		"expedition_supply_station":
			var n := s4s().store_in_utility(it.target_id, host.state.bag)
			_say("Stored %d material(s)" % n if n > 0 else "Nothing to store (or the station is full)")
			if n > 0:
				SfxSynthScript.play_tone(self, &"deposit")
				host._autosave("utility_store")
		"equipment_rack":
			host.menu_ui._s4s_tab = "loadouts"
			host.menu_ui.open("sandbox_4s")
		"repair_terminal":
			_repair(pos_of(e))
		"guardian_trophy_display":
			var tr := s4s().trophy_display_summary()
			var names := PackedStringArray()
			for gid in ["vespara", "kryolith", "neravoss"]:
				if bool(tr[gid]):
					names.append(gid.capitalize())
			_say("Guardians attuned %d/3%s" % [int(tr.count), ": " + ", ".join(names) if not names.is_empty() else ""])
	return true


## [C]: take stored items back into the bag.
func secondary_action(it: Interactable) -> bool:
	if not owns(it):
		return false
	var e := entry(it.target_id)
	if e.is_empty() or String(e.id) != "expedition_supply_station":
		return true
	var n := s4s().take_from_utility(it.target_id, host.state.bag)
	_say("Took %d item(s) into your bag" % n if n > 0 else "Nothing taken (station empty or bag full)")
	if n > 0:
		host._autosave("utility_take")
	return true


func dismantle_target(it: Interactable) -> bool:
	if not owns(it):
		return false
	var e := entry(it.target_id)
	if e.is_empty():
		return true
	var nm := String(_def(String(e.id)).get("name", e.id))
	var r := s4s().dismantle_utility(it.target_id, host.state.bag, host.state.locker)
	if bool(r.ok):
		SfxSynthScript.play_tone(self, &"deposit")
		_say("Dismantled %s (materials refunded)" % nm)
		sync_visuals()
		host._autosave("utility_dismantle")
	return true


## Existing rules only: weapon energy refill, and one Repair Kit (+40) on the most damaged defense in range.
func _repair(at: Vector3) -> void:
	var parts := PackedStringArray()
	if s4s().weapon_energy < 100.0:
		s4s().weapon_energy = 100.0
		parts.append("Weapon energy recharged")
	var d: DefenseState = host.state.defense
	var worst := ""
	var missing := 0
	if d != null:
		for sid in d.defense_sids():
			var gap := d.max_hp(sid) - int(d.hp.get(sid, d.max_hp(sid)))
			var p: Vector3 = d.structure(sid).get("position", Vector3.INF)
			if gap > missing and _flat(p, at) <= REPAIR_RANGE_M:
				missing = gap
				worst = sid
	if worst != "":
		var r := d.repair_with_kit(worst, host.state.bag)
		parts.append("Defense repaired to %d HP (1 Repair Kit)" % int(r.hp) if bool(r.ok) else String(r.reason))
		if bool(r.ok):
			host._autosave("utility_repair")
	_say(" · ".join(parts) if not parts.is_empty() else "Nothing to recharge or repair within 10 m")


func _say(text: String) -> void:
	host.hud.show_toast(text, 2.6)
