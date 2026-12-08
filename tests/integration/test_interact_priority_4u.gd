extends "res://tests/integration/test_forest_landing.gd"
## Phase 4U U0-04: E-target priority with several interactables side by side (keeps the 4T-D5 fix).
## A 4T/4Q discovery marker competes by distance only with field resources (ore, veins, flora);
## any other usable point in range (seat, cargo, station, door, NPC, beacon...) outranks it.
## All points are placed along the explorer's aim, so the facing bonus is the same for every one.

const P_SAVE := "user://test_saves/interact_priority_4u.json"
const SPOT := Vector3(0.0, 0.0, 12.5)

var made: Array[Interactable] = []
var muted: Array[Interactable] = []


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = P_SAVE
	scene.saver = SaveService.new(P_SAVE)
	scene.saver.delete_save()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	player.reset_to(SPOT + Vector3(0, 0.1, 0))
	await t.physics_frames(8)
	# Only the points made here take part.
	for n in scene.get_tree().get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it != null and it.enabled:
			it.enabled = false
			muted.append(it)
	await _cases()
	for it in muted:
		if is_instance_valid(it):
			it.enabled = true
	await _cave_seam()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func _mk(kind: String, dist: float) -> Interactable:
	var it := Interactable.new()
	it.kind = kind
	it.target_id = "u4_" + kind
	it.range_m = 2.5
	it.max_height_diff = 1.5
	scene.add_child(it)
	var dir := player.aim_dir
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.1 else Vector3.RIGHT
	it.global_position = player.global_position + dir * dist
	made.append(it)
	return it


func _clear() -> void:
	for it in made:
		if is_instance_valid(it):
			it.queue_free()
	made.clear()
	await t.process_frame


func _pick() -> Interactable:
	scene._update_interaction()
	var got := scene.interact_target
	scene.interact_target = null
	return got


func _cases() -> void:
	# Field resources: by distance.
	for res in ["ore", "cave_vein", "frontier_ore", "frontier_gather", "harvest_node", "flora_fibers", "destructible_wall", "creature_nest"]:
		for dk in ["discovery_4t", "discovery_4q"]:
			var d := _mk(dk, 0.5)
			var r := _mk(res, 1.4)
			t.check(_pick() == d, "%s at 0.5 m beats %s at 1.4 m" % [dk, res])
			await _clear()
			d = _mk(dk, 1.4)
			r = _mk(res, 0.5)
			t.check(_pick() == r, "%s at 0.5 m beats %s at 1.4 m" % [res, dk])
			await _clear()
	# Everything else outranks a marker even when the marker is closer.
	for k in ["station", "locker", "pet_pad", "beacon", "pod", "npc_talk", "cave_enter", "cave_exit", "industry", "guardian_altar", "shortcut_4t"]:
		var d := _mk("discovery_4q", 0.3)
		var o := _mk(k, 1.8)
		t.check(_pick() == o, "%s at 1.8 m outranks a discovery marker at 0.3 m" % k, "")
		await _clear()
	# Mixed cluster: marker, ore and a station together -> station; remove it -> nearer of marker / ore.
	var d2 := _mk("discovery_4t", 0.4)
	var o2 := _mk("ore", 0.9)
	var s2 := _mk("station", 2.0)
	t.check(_pick() == o2, "cluster marker 0.4 + ore 0.9 + station 2.0: the ore (nearest non-marker; a station in range blocks the marker)")
	s2.queue_free()
	await t.process_frame
	t.check(_pick() == d2, "cluster without the station: the nearer marker")
	await _clear()
	# Alone, a marker is the target; out of range, nothing.
	var d3 := _mk("discovery_4q", 1.0)
	t.check(_pick() == d3, "a lone marker is the E target")
	d3.global_position = player.global_position + Vector3(6.0, 0, 0)
	t.check(_pick() == null, "out of range: no target")
	await _clear()


## Real scene: the Luminous Hall Prism Seam (cdsc_l1) beside the cave's mineable rock, as Web QA-J walks it.
func _cave_seam() -> void:
	scene.state.frontier.ensure_seed(40291)
	t.check(scene.cave_ctl.enter_cave(), "entered the Frontier cave")
	await t.physics_frames(30)
	var m: Node3D = scene.exploration_ctl.cave_markers.get("cdsc_l1")
	if m == null:
		t.check(false, "cdsc_l1 marker exists in the cave")
		return
	var at := m.global_position + Vector3(0.0, 0.1, 1.0)
	player.reset_to(at)
	player.sim_aim_point = m.global_position + Vector3(0, 0.9, 0)
	await t.physics_frames(10)
	scene._update_interaction()
	var got := scene.interact_target
	var near: Array[String] = []
	for n in scene.get_tree().get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it != null and it.can_use_from(player.global_position, player.aim_dir) and absf(it.global_position.y - player.global_position.y) <= 4.0:
			near.append("%s:%s@%.1f(%s)" % [it.kind, it.target_id, it.distance_from(player.global_position), it.get_class()])
	t.check(got != null and got.kind == "discovery_4t" and got.target_id == "cdsc_l1",
		"cave: 1 m from the Prism Seam, E targets the seam (a mineable rock nearby does not block it)", ", ".join(near))
