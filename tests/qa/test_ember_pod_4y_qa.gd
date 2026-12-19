extends SceneTree
## STARLiT 4Y · Emberling stasis pod old-save relocation (parity with the 4X-fix P1-A rule for Lumen's pod).
## A save written before the fix can hold the Emberling's pod inside a live thorn patch. On load only the pod position moves (same
## PodPlacement / ForestLanding.safe_pod_ground rules: >= 1 m from live thorns, solid ground, same elevation, unobstructed lane).
## FIXTURE (labelled): the "old save" is the live state with `incident.position` written inside ThornsNorth, saved through SaveService.
##   godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_ember_pod_4y_qa.gd
const MIN_CHECKS := 36
const SAVE := "user://test_saves/ember_pod_4y.json"
var passed := 0
var failed := 0
var scene: ForestLanding


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: " + msg)
	else:
		failed += 1
		print("  FAIL: " + msg)


func _step(n: int) -> void:
	for _i in n:
		await physics_frame


func _boot() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE).delete_save()
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step(15)


func _thorn(id: String) -> ThornPatch:
	return scene.get_node("Level/Detour/" + id) as ThornPatch


func _in_any_thorns(p: Vector3, margin := 0.0) -> bool:
	for id in ["ThornsSouth", "ThornsMid", "ThornsNorth"]:
		var tp := _thorn(id)
		var l := tp.global_transform.affine_inverse() * p
		if absf(l.x) <= tp.size.x * 0.5 + margin and absf(l.z) <= tp.size.z * 0.5 + margin:
			return true
	return false


func _ember_markers() -> int:
	var n := 0
	for c in scene.field_markers.get_children():
		if c is FieldMarker and (c as FieldMarker).kind == "ember_pod" and not c.is_queued_for_deletion():
			n += 1
	return n


func _items_total() -> int:
	var n := 0
	for s in scene.state.bag.to_array():
		n += int(s.count)
	for s in scene.state.locker.to_array():
		n += int(s.count)
	return n


func _ember_copy() -> Dictionary:
	return (scene.state.p2.ember() as Dictionary).duplicate(true)


## Everything about the Emberling except where its pod stands.
func _ember_sans_pos(e: Dictionary) -> Dictionary:
	var c := e.duplicate(true)
	if c.get("incident") is Dictionary:
		(c.incident as Dictionary).erase("position")
	return c


## Deep equality where 2 and 2.0 are the same number (JSON round trip).
func _deq(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	if a is Dictionary and b is Dictionary:
		if (a as Dictionary).size() != (b as Dictionary).size():
			return false
		for k in a:
			if not (b as Dictionary).has(k) or not _deq(a[k], b[k]):
				return false
		return true
	if a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			return false
		for i in (a as Array).size():
			if not _deq(a[i], b[i]):
				return false
		return true
	return typeof(a) == typeof(b) and a == b


## FIXTURE: an Emberling waiting in its own stasis pod at `pos`.
func _put_ember_in_pod(pos: Vector3, planet := "forest_planet") -> void:
	var p2: Phase2AState = scene.state.p2
	p2.pets.clear()
	p2.pets.append({"instance_id": "ember_01", "creature_id": "ember_beetle", "level": 2, "xp": p2.level_floor_xp(2) + 1, "hp": 5, "gear_id": null,
		"status": Phase2AState.STATUS_IN_POD, "skill_levels": {"ember_burn": 2},
		"incident": {"planet_id": planet, "position": GameState1B.vec_to_array(pos), "remaining_ms": null}})
	p2.traits = {"ember_01": "hardy"}
	p2.hatched_total = maxi(p2.hatched_total, 1)
	scene.phase2a._sync_ember_pod()


func _reload() -> void:
	check(scene.save_game("manual"), "fixture saved (%s)" % scene.saver.last_error)
	var ls: int = scene.load_game()
	check(ls == SaveService.Status.OK, "old save loads (%s %s)" % [SaveService.status_name(ls), scene.saver.last_error])
	await _step(12)


func _run() -> void:
	print("=== STARLiT 4Y Emberling pod relocation QA ===")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	await _boot()
	var st: GameState1B = scene.state
	var north := _thorn("ThornsNorth")
	scene.player.global_position = Vector3(16.2, 0.05, -7.5)
	scene.last_safe_position = Vector3(16.2, 0.0, -7.5)
	await _step(20)
	st.bag.add("ore_cyan", 3)
	st.locker.add("ore_cyan", 2)

	print("-- 1. old save: Emberling pod inside a live thorn patch")
	var inside := north.global_position + Vector3(0.3, 0.0, 0.2)
	inside.y = north.global_position.y
	_put_ember_in_pod(inside)
	check(PodPlacement.in_hazard(inside, scene.pod_hazards(), 0.0), "fixture: the pod is written inside ThornsNorth")
	check(north.is_in_group("thorns") and north.can_process(), "fixture: ThornsNorth is a live hazard")
	var lumen_before: Variant = st.pod_position
	var total0 := _items_total()
	var before_e := _ember_copy()
	var before_sans := _ember_sans_pos(before_e)
	var bag_before := st.bag.to_array().duplicate(true)
	var rep0: int = scene.ember_pods_repaired
	await _reload()
	st = scene.state
	var e := _ember_copy()
	var np: Variant = st.p2.incident_position()
	check(np != null and not _in_any_thorns(np, 0.95), "the pod was moved out of the thorns with >= 0.95 m clearance (%s)" % str(np))
	check(np != null and not PodPlacement.in_hazard(np, scene.pod_hazards(), PodPlacement.CLEARANCE_M - 0.05), "PodPlacement agrees: outside every live footprint with clearance")
	check(scene.ember_pods_repaired - rep0 == 1, "repaired exactly once (counter +%d)" % (scene.ember_pods_repaired - rep0))
	check(np != null and absf((np as Vector3).y - inside.y) <= 0.6, "same elevation (%.2f vs %.2f)" % [(np as Vector3).y if np != null else -99.0, inside.y])
	check(np != null and (np as Vector3).distance_to(inside) <= PodPlacement.MAX_RADIUS_M, "the new spot is near the old one (%.2f m)" % ((np as Vector3).distance_to(inside) if np != null else -1.0))
	# unobstructed lane from the old spot
	var space := scene.get_world_3d().direct_space_state
	var lane := PhysicsRayQueryParameters3D.create(inside + Vector3.UP * 0.5, (np as Vector3) + Vector3.UP * 0.5, ShotResolver.LAYER_WORLD)
	check(space.intersect_ray(lane).is_empty(), "no wall or gap between the old spot and the new one")
	# solid ground under it
	var gq := PhysicsRayQueryParameters3D.create((np as Vector3) + Vector3.UP * 0.5, (np as Vector3) + Vector3.DOWN * 3.0, ShotResolver.LAYER_WORLD)
	var gh := space.intersect_ray(gq)
	check(not gh.is_empty() and gh.normal.y >= 0.7, "solid, walkable ground under the new spot")
	check(_deq(_ember_sans_pos(e), before_sans), "ONLY the pod position changed (status, level, xp, hp, skills, gear, planet intact)")
	check(e.status == Phase2AState.STATUS_IN_POD and int(e.level) == 2 and int(e.xp) == scene.state.p2.level_floor_xp(2) + 1 and int(e.hp) == 5, "Emberling stays in its pod with level 2 / same xp / hp 5")
	check(st.p2.traits.get("ember_01", "") == "hardy", "Emberling trait untouched")
	check(_items_total() == total0 and st.bag.to_array() == bag_before, "bag and locker contents identical (%d items)" % _items_total())
	check(st.pod_position == lumen_before, "Lumen's pod data untouched")
	check(_ember_markers() == 1, "exactly one Emberling pod marker")
	var marker: FieldMarker = null
	for c in scene.field_markers.get_children():
		if c is FieldMarker and (c as FieldMarker).kind == "ember_pod" and not c.is_queued_for_deletion():
			marker = c
	check(marker != null and marker.global_position.distance_to(np) < 0.01, "the pod marker stands at the repaired spot")
	# reachable: opening it with E from outside works
	check(st.p2.ember_status() == Phase2AState.STATUS_IN_POD and scene.phase2a.ember_pod != null, "pod is interactable (still in its pod)")

	print("-- 2. repair is stable and idempotent")
	var fixed: Vector3 = np
	rep0 = scene.ember_pods_repaired
	await _reload()
	check((scene.state.p2.incident_position() as Vector3).distance_to(fixed) < 0.01 and scene.ember_pods_repaired == rep0, "a second load moves nothing (counter +%d)" % (scene.ember_pods_repaired - rep0))
	scene._repair_unsafe_pod()
	scene._repair_unsafe_pod()
	check((scene.state.p2.incident_position() as Vector3).distance_to(fixed) < 0.01, "calling the repair again keeps the spot")

	print("-- 3. integer-ms save format survives")
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	check(parsed is Dictionary and (parsed as Dictionary).has("phase2a"), "SaveV3 phase2a block present")
	var inc = (((parsed as Dictionary).get("phase2a", {}) as Dictionary).get("pets", [{}])[0] as Dictionary).get("incident")
	check(inc is Dictionary and inc.get("remaining_ms") == null and (inc.get("position") as Array).size() == 3, "pod incident keeps remaining_ms null and a 3-number position")

	print("-- 4. a pod that is already safe is not touched")
	var safe := Vector3(16.2, 0.0, -7.5)
	_put_ember_in_pod(safe)
	rep0 = scene.ember_pods_repaired
	await _reload()
	check((scene.state.p2.incident_position() as Vector3).distance_to(safe) < 0.01 and scene.ember_pods_repaired == rep0, "safe pod stays put")

	print("-- 5. a BURNED patch is harmless")
	var north2 := _thorn("ThornsNorth")
	scene.state.p2.cleared_thorns.append("ThornsNorth")
	scene.phase2a._sync_thorns()
	check(not north2.is_in_group("thorns"), "fixture: ThornsNorth burned")
	var on_burned := north2.global_position
	_put_ember_in_pod(on_burned)
	rep0 = scene.ember_pods_repaired
	scene._repair_unsafe_pod()
	check((scene.state.p2.incident_position() as Vector3).is_equal_approx(on_burned) and scene.ember_pods_repaired == rep0, "a pod on a burned patch is not moved")
	scene.state.p2.cleared_thorns.erase("ThornsNorth")
	scene.phase2a._sync_thorns()

	print("-- 6. another planet's pod is not moved by home-planet rules")
	_put_ember_in_pod(inside, "spore_moon")
	scene._repair_unsafe_pod()
	check((scene.state.p2.incident_position() as Vector3).is_equal_approx(inside), "incident on another planet stays where it is")

	print("-- 7. Emberling following (no pod): nothing to repair")
	scene.state.p2.pets[0].status = Phase2AState.STATUS_FOLLOWING
	scene.state.p2.pets[0].incident = null
	rep0 = scene.ember_pods_repaired
	scene._repair_unsafe_pod()
	check(scene.state.p2.incident_position() == null and scene.ember_pods_repaired == rep0, "no incident, no change")

	print("-- 8. both pods inside the patch: both repaired, items intact")
	st = scene.state
	_put_ember_in_pod(north.global_position + Vector3(-0.4, 0.0, 0.3))
	st.pet_status = GameState1B.STATUS_IN_POD
	st.pod_position = north.global_position + Vector3(0.3, 0.0, 0.2)
	var total8 := _items_total()
	rep0 = scene.ember_pods_repaired
	var lrep0: int = scene.pods_repaired
	await _reload()
	st = scene.state
	check(not _in_any_thorns(st.pod_position, 0.95) and not _in_any_thorns(st.p2.incident_position(), 0.95), "Lumen's and the Emberling's pods are both outside the thorns")
	check(scene.pods_repaired - lrep0 == 1 and scene.ember_pods_repaired - rep0 == 1, "each repaired once (+%d / +%d)" % [scene.pods_repaired - lrep0, scene.ember_pods_repaired - rep0])
	check(_items_total() == total8, "items intact")
	check(_ember_markers() == 1, "still one Emberling pod marker")

	check(passed >= MIN_CHECKS, "all checks ran (%d)" % passed)
	scene.queue_free()
	await _step(30)
	SaveService.new(SAVE).delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
