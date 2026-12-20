class_name DigControllerS6
extends Node3D
## Sprint 6 scene side of ground digging (`ForestLanding.dig_ctl`): G (until the survey drone is set up) or Shift+G digs the soft
## ground in front of the explorer. Pits and shafts are 3D WorldMeshBuilderS5 meshes drawn at the copy of their canonical cell nearest to
## the explorer (WorldWrap), within VIEW_M. The 3rd dig opens a wooden mine shaft; E there climbs down to the underground L-1 and a
## return ladder near the L-1 entry brings the explorer back up beside that same shaft. Natural Frontier cave hills (decor
## "cave_hill") use the same descent with their own mouth as the way back. Rules: DigWorldS6 (`state.dig6`).

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const VIEW_M := 70.0
const SYNC_S := 0.5
const KIND_SHAFT := "mine_shaft_s6"
const KIND_RETURN := "dig_return_s6"
const KIND_CAVE := "cave_hill_s6"

var host                          # ForestLanding
var pit_nodes: Dictionary = {}    # key -> Node3D
var return_node: Node3D
var return_it: Interactable
var last_result: Dictionary = {}
var descents := 0
var _rev_seen := -1
var _sync_left := 0.0
var _wraps_seen := -1


func setup(p_host) -> void:
	host = p_host
	name = "DigS6"


func dig6() -> DigWorldS6:
	return host.state.dig6


func on_surface() -> bool:
	return host.state.planet_id == Phase2BState.HOME and not host.state.cave.in_cave and not host.state.ug.is_underground() \
		and not host.state.in_dungeon()


func in_l1() -> bool:
	return host.state.planet_id == Phase2BState.HOME and host.state.ug.current_layer == DigWorldS6.RETURN_LAYER


# --- digging ---------------------------------------------------------------------------------------------------------

## G handling: true when this press is a dig (G is the drone's key once the drone is set up; Shift+G always digs).
func wants_g_dig(pressed: Callable, shift_held: bool) -> bool:
	if not pressed.call(&"drone"):
		return false
	var dc = host.drone_ctl
	if dc != null and (dc.flying() or String(dc.mode) != "stowed"):
		return false
	if shift_held:
		return true
	return dc == null or not host.state.drone.unlocked


## The ground point dug: 0.9 m in front of the explorer's feet.
func dig_point() -> Vector3:
	var p: PlayerController = host.player
	var fwd := Vector3(p.aim_dir.x, 0.0, p.aim_dir.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3(0.0, 0.0, -1.0)
	return p.global_position + fwd * 0.9


func block_context(at: Vector3) -> Dictionary:
	var p: PlayerController = host.player
	var canon := WorldWrap.wrap_pos(at)
	var ctx := {
		"home": host.state.planet_id == Phase2BState.HOME,
		"underground": host.state.cave.in_cave or host.state.ug.is_underground() or host.state.in_dungeon(),
		"ship": host.state.location == "ship",
		"vehicle": p.in_vehicle or p.remote_control,
		"swimming": p.traverse != "walk" or p.diving,
		"water": not is_nan(p.water_float_y(at)) or host.state.frontier.water_at(canon),
		"busy": host.dying or p.is_down or p.movement_locked or p.ui_modal_open or host.mining != null \
			or (host.harvest_ctl != null and host.harvest_ctl.is_harvesting()),
		"x": canon.x, "z": canon.z,
	}
	ctx["structure"] = _near_structure(at)
	ctx["no_floor"] = not _soft_floor_at(at)
	return ctx


func _near_structure(at: Vector3) -> bool:
	for n in get_tree().get_nodes_in_group("interactables"):
		var ia := n as Interactable
		if ia == null or not ia.is_visible_in_tree() or not ia.enabled or ia.kind == KIND_SHAFT:
			continue
		if absf(ia.global_position.y - at.y) < 2.0 and Vector2(ia.global_position.x - at.x, ia.global_position.z - at.z).length() < 1.3:
			return true
	var canon := WorldWrap.wrap_pos(at)
	if host.state.outpost != null:
		for sid in host.state.outpost.structures:
			var st: Dictionary = host.state.outpost.structures[sid]
			var sp: Variant = st.get("position")
			if sp is Vector3 and WorldWrap.wrapped_distance_xz(canon, sp as Vector3) < 2.0:
				return true
	return false


## Flat Layer-1 floor near ground level under the point (and no solid prop standing on it).
func _soft_floor_at(at: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var excl: Array[RID] = [host.player.get_rid()]
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 1.6, 0.0), at + Vector3(0.0, -1.2, 0.0), 1, excl)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return false
	var hn: Vector3 = hit.normal
	var hp: Vector3 = hit.position
	return hn.y > 0.85 and absf(hp.y - host.player.global_position.y) < 0.35


## One dig at the point in front of the explorer. Returns the DigWorldS6 result (or {ok: false, reason}).
func try_dig() -> Dictionary:
	var at := dig_point()
	var why := DigWorldS6.block_reason(block_context(at))
	if why != "":
		host.hud.show_toast(why, 2.0)
		last_result = {"ok": false, "reason": why}
		return last_result
	var canon := WorldWrap.wrap_pos(at)
	var r := dig6().dig(canon.x, canon.z, host.state.bag, host.state.locker)
	last_result = r
	if not bool(r.ok):
		host.hud.show_toast(String(r.reason), 2.2)
		return r
	var shown := at + Vector3(0.0, 0.25, 0.0)
	ActionJuiceScript.spawn_burst(host, shown, Color(0.46, 0.33, 0.22, 0.95), 14, 2.6, 0.12, 0.42, 1)
	SfxSynthScript.play_tone(self, &"ore_hit")
	var bits: PackedStringArray = []
	for iid: String in r.gave:
		bits.append("+%d %s" % [int(r.gave[iid]), _item_name(iid)])
		host.state.res4j.discover_resource(iid)
	for iid: String in r.to_locker:
		bits.append("%d %s → ship locker" % [int(r.to_locker[iid]), _item_name(iid)])
	var found := ", ".join(bits) if not bits.is_empty() else "only soil"
	if bool(r.opened):
		host.hud.show_toast("Breached the cavern roof! A mine shaft is open: [E] to climb down (%s)" % found, 3.6)
		ActionJuiceScript.spawn_burst(host, shown, Color(1.0, 0.72, 0.32, 0.95), 18, 3.0, 0.14, 0.5, 2)
	else:
		host.hud.show_toast("Dug %d/%d · %s" % [int(r.depth), DigWorldS6.OPEN_DEPTH, found], 2.2)
	ActionJuiceScript.spawn_floating_text(host, shown + Vector3(0.0, 0.5, 0.0), found, Color(0.86, 0.68, 0.46))
	sync_visuals()
	host._autosave("dig_s6")
	return r


func _item_name(iid: String) -> String:
	return String(host._db.item(iid).get("name", iid))


# --- shafts, return ladder and natural caves ---------------------------------------------------------------------------

## E on an open shaft (or a natural cave hill): down to L-1, remembering the way back.
func descend(key: String, cave_front: Variant = null) -> bool:
	if host.rover_ctl and host.rover_ctl.driving:
		return false
	var back := Vector3.INF
	if cave_front is Vector3:
		back = WorldWrap.wrap_pos(cave_front as Vector3)
	else:
		if not dig6().go_down(key):
			return false
		back = dig6().pit_pos(key) + Vector3(0.0, 0.0, 1.0)
	if not host.ug_ctl.travel_to_layer(DigWorldS6.RETURN_LAYER):
		if not (cave_front is Vector3):
			dig6().return_key = ""
		return false
	host.state.cave.return_pos = back   # the ordinary L-1 ascend shaft leads back here too
	descents += 1
	sync_visuals()
	host.hud.show_toast("Climbed down to L-1 · the return ladder is right beside you", 3.0)
	host._autosave("dig_descend")
	return true


## E on the L-1 return ladder: back up beside the shaft (canonical position).
func ascend() -> bool:
	var p := dig6().come_up()
	if not p.is_finite():
		p = host.state.cave.exit()
	else:
		p += Vector3(0.0, 0.0, 1.0)
	var ok: bool = host.ug_ctl.travel_to_layer("surface", p)
	sync_visuals()
	return ok


## The L-1 spot for the return ladder: beside the entry, inside a room, clear of the ordinary ascend shaft.
func return_spot() -> Vector3:
	var spec: Dictionary = host.state.ug.current_spec()
	var entry: Vector3 = spec.get("entry_pos", Vector3(0.0, host.state.ug.layer_y(DigWorldS6.RETURN_LAYER), 1.5))
	var exit_p: Variant = spec.get("exit_pos")
	for off in [Vector3(1.7, 0, 0), Vector3(-1.7, 0, 0), Vector3(0, 0, 1.7), Vector3(0, 0, -1.7), Vector3(1.3, 0, 1.3), Vector3(-1.3, 0, -1.3)]:
		var c: Vector3 = entry + (off as Vector3)
		if CaveGenerator.room_at(spec, c).is_empty():
			continue
		if exit_p is Vector3 and Vector2(c.x - (exit_p as Vector3).x, c.z - (exit_p as Vector3).z).length() < 1.6:
			continue
		return c
	return entry + Vector3(1.2, 0.0, 0.0)


func prompt_for(it: Interactable) -> String:
	if it == null:
		return ""
	match it.kind:
		KIND_SHAFT:
			return "[E] Climb down the mine shaft to L-1"
		KIND_RETURN:
			return "[E] Climb the ladder back up to your shaft"
		KIND_CAVE:
			return "[E] Enter the cave (L-1)"
	return ""


func interact(it: Interactable) -> bool:
	if it == null:
		return false
	match it.kind:
		KIND_SHAFT:
			descend(it.target_id)
			return true
		KIND_RETURN:
			ascend()
			return true
		KIND_CAVE:
			descend(it.target_id, it.get_meta("front", Vector3.INF))
			return true
	return false


# --- visuals -----------------------------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	if host == null or host.state == null or host.state.dig6 == null:
		return
	_sync_left -= delta
	var wraps: int = host.wrap_ctl.wraps if host.get("wrap_ctl") != null and host.wrap_ctl != null else 0
	if dig6().rev != _rev_seen or _sync_left <= 0.0 or wraps != _wraps_seen:
		_wraps_seen = wraps
		sync_visuals()


func apply_world() -> void:
	_rev_seen = -1
	sync_visuals()


func sync_visuals() -> void:
	if host == null or host.state == null or host.state.dig6 == null:
		return
	_sync_left = SYNC_S
	_rev_seen = dig6().rev
	var surface := on_surface()
	var pp: Vector3 = host.player.global_position
	var keep := {}
	if surface:
		for k in dig6().pits:
			var key := String(k)
			var cp := dig6().pit_pos(key)
			var img := WorldWrap.nearest_image(Vector3(pp.x, 0.0, pp.z), cp)
			if Vector2(img.x - pp.x, img.z - pp.z).length() > VIEW_M:
				continue
			keep[key] = true
			var n: Node3D = pit_nodes.get(key)
			var depth := dig6().depth_at(key)
			if n == null or not is_instance_valid(n) or int(n.get_meta("depth", -1)) != depth:
				if n != null and is_instance_valid(n):
					n.queue_free()
				n = _build_pit_node(key, depth)
				pit_nodes[key] = n
			n.position = Vector3(img.x, 0.0, img.z)
	for k in pit_nodes.keys():
		if not keep.has(k):
			var old: Node3D = pit_nodes[k]
			if is_instance_valid(old):
				old.queue_free()
			pit_nodes.erase(k)
	_sync_return_ladder()


func _build_pit_node(key: String, depth: int) -> Node3D:
	var n := Node3D.new()
	n.name = "DigPit_" + key.replace(":", "_")
	n.set_meta("depth", depth)
	n.set_meta("key", key)
	add_child(n)
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if depth >= DigWorldS6.OPEN_DEPTH:
		mi.name = "MineShaft"
		mi.mesh = WorldMeshBuilderS5.mesh("mine_shaft")
		mi.rotation.y = float(absi(key.hash()) % 4) * PI * 0.5
		n.add_child(mi)
		var lt := OmniLight3D.new()
		lt.position = Vector3(0.0, 0.9, 0.0)
		lt.light_color = Color(1.0, 0.68, 0.3)
		lt.omni_range = 3.5
		lt.light_energy = 0.9
		n.add_child(lt)
		var it := Interactable.new()
		it.name = "Use"
		it.kind = KIND_SHAFT
		it.target_id = key
		it.prompt = "Climb down the mine shaft"
		it.range_m = 1.9
		it.needs_facing = false
		n.add_child(it)
	else:
		mi.name = "DigPit"
		mi.mesh = WorldMeshBuilderS5.mesh("dig_pit_deep" if depth >= 2 else "dig_pit")
		mi.rotation.y = float(absi(key.hash()) % 628) / 100.0
		n.add_child(mi)
	return n


func _sync_return_ladder() -> void:
	var want := in_l1() and dig6().return_key != ""
	if not want:
		if return_node != null and is_instance_valid(return_node):
			return_node.queue_free()
		return_node = null
		return_it = null
		return
	if return_node != null and is_instance_valid(return_node):
		return
	return_node = Node3D.new()
	return_node.name = "ShaftReturnLadder"
	add_child(return_node)
	return_node.global_position = return_spot()
	var mi := MeshInstance3D.new()
	mi.name = "ReturnLadder"
	mi.mesh = WorldMeshBuilderS5.mesh("return_ladder")
	return_node.add_child(mi)
	var lt := OmniLight3D.new()
	lt.position = Vector3(0.0, 2.6, 0.0)
	lt.light_color = Color(1.0, 0.86, 0.6)
	lt.omni_range = 5.0
	lt.light_energy = 1.2
	return_node.add_child(lt)
	return_it = Interactable.new()
	return_it.name = "Use"
	return_it.kind = KIND_RETURN
	return_it.target_id = dig6().return_key
	return_it.prompt = "Climb back up"
	return_it.range_m = 2.2
	return_it.max_height_diff = 1.5
	return_it.needs_facing = false
	return_node.add_child(return_it)


func debug() -> Dictionary:
	return {"pits": dig6().pits.size(), "open": dig6().open_keys().size(), "digs": dig6().digs, "return_key": dig6().return_key,
		"pit_nodes": pit_nodes.size(), "return_ladder": return_node != null and is_instance_valid(return_node), "descents": descents}
