extends SceneTree
## STARLiT 4X-fix P1-A · Lumen's stasis pod must never be placed on a hazard (thorn patch), must stay on the layer the explorer died on,
## on supported ground, and must survive repeated deaths and save/reload as exactly one pod with every item accounted for.
## The unsafe-placement proof does NOT depend on enemy damage: the explorer is staged inside ThornsNorth and the death is finished directly.
##   godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_pod_placement_4x_qa.gd
const MIN_CHECKS := 40
const SAVE := "user://test_saves/pod_placement_4x.json"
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


func _boot() -> void:
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	for i in 15:
		await physics_frame


func _thorn(id: String) -> ThornPatch:
	return scene.get_node("Level/Detour/" + id) as ThornPatch


## Is the point on ANY thorn patch footprint (burned or not is irrelevant for the geometry test)?
func _in_any_thorns(p: Vector3, margin := 0.0) -> bool:
	for id in ["ThornsSouth", "ThornsMid", "ThornsNorth"]:
		var tp := _thorn(id)
		var l := tp.global_transform.affine_inverse() * p
		if absf(l.x) <= tp.size.x * 0.5 + margin and absf(l.z) <= tp.size.z * 0.5 + margin:
			return true
	return false


func _stage_death_in(patch_id: String, pet_offset := Vector3(0.4, 0, 0.3)) -> void:
	var tp := _thorn(patch_id)
	var inside := tp.global_position + Vector3(0, 0.2, 0)
	scene.state.pet_status = GameState1B.STATUS_FOLLOWING
	scene.pet.set_status(GameState1B.STATUS_FOLLOWING, true)
	scene.player.global_position = inside
	scene.pet.global_position = inside + pet_offset
	await physics_frame
	await physics_frame


func _items_total() -> int:
	var n := 0
	for s in scene.state.bag.to_array():
		n += int(s.count)
	for s in scene.state.locker.to_array():
		n += int(s.count)
	if scene.state.beacon != null:
		for s in scene.state.beacon.loot:
			n += int(s.count)
	return n


func _pod_markers() -> int:
	var n := 0
	for c in scene.field_markers.get_children():
		if c is FieldMarker and (c as FieldMarker).kind == "pod" and not c.is_queued_for_deletion():
			n += 1
	return n


func _finish_fall(last_safe: Vector3) -> void:
	scene.last_safe_position = last_safe
	scene.dying = true            # the real flow: _on_player_downed set it, _tick_death finishes and releases the revive lock
	scene._down_left = 0.0
	scene._finish_death()
	for i in 40:
		await physics_frame
		if not scene.dying:
			break


func _run() -> void:
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE).delete_save()
	await _boot()
	var st: GameState1B = scene.state
	var north := _thorn("ThornsNorth")
	check(north != null and north.is_in_group("thorns"), "fixture: ThornsNorth exists and is live")

	# --- 1. unsafe placement, independent of enemy damage (enemy AI is off; the death is finished directly) --------------------
	var south_of_north := Vector3(16.2, 0, -7.5)   # last supported spot on the detour trail east of the patch (the pond bank wall is to its south)
	await _stage_death_in("ThornsNorth")
	var fall := scene.pet.global_position
	check(_in_any_thorns(fall), "staged: Lumen stands inside ThornsNorth (%s)" % str(fall))
	check(PodPlacement.in_hazard(scene._ground_point(fall), scene.pod_hazards(), 0.0), "the OLD rule's spot (_ground_point of Lumen) is on the thorn patch")
	await _finish_fall(south_of_north)
	check(st.pet_status == GameState1B.STATUS_IN_POD and st.pod_position != null, "death with Lumen following -> a pod exists")
	var pod: Vector3 = st.pod_position
	print("  info: fall %s -> pod %s (last supported %s)" % [str(fall), str(pod), str(south_of_north)])
	check(not _in_any_thorns(pod), "P1-A: the pod is NOT on a thorn patch")
	check(not _in_any_thorns(pod, 0.8), "P1-A: >= 0.8 m clearance from every thorn patch")
	check(Vector2(pod.x - fall.x, pod.z - fall.z).length() < 4.0, "the pod stays near the fall point (%.2f m)" % Vector2(pod.x - fall.x, pod.z - fall.z).length())
	check(absf(pod.y - south_of_north.y) <= 0.6, "same layer: pod height %.2f vs explorer %.2f" % [pod.y, south_of_north.y])
	check(scene._supported_checkpoint(pod), "the pod stands on supported ground (same test the save loader uses)")
	check(not scene.forest_route.unsafe_checkpoint(pod), "the pod is not in the river")
	var lane := PhysicsRayQueryParameters3D.create(south_of_north + Vector3.UP * 0.5, pod + Vector3.UP * 0.5, ShotResolver.LAYER_WORLD)
	check(scene.get_world_3d().direct_space_state.intersect_ray(lane).is_empty(), "no wall between the explorer's last spot and the pod (reachable)")
	check(scene.get_tree().get_nodes_in_group("thorns").size() == 3, "all 3 thorn patches are still live (hazard not removed as a 'fix')")
	check(_pod_markers() == 1, "exactly one pod marker in the world")

	# --- 2. the pod can be opened from outside the thorns, with no thorn damage ---------------------------------------------
	var spot := pod + Vector3(1.4, 0, 0)
	spot.y = 0.0
	check(not _in_any_thorns(spot), "an opening spot 1.4 m from the pod is outside every thorn patch (%s)" % str(spot))
	scene.player.use_sim_input = true
	scene.player.use_sim_aim = true
	scene.player.sim_move = Vector2.ZERO
	scene.player.reset_to(spot)
	scene.player.sim_aim_point = pod
	await physics_frame
	await physics_frame
	var hp_before: int = scene.player.hp
	for i in 4:
		await physics_frame
	var pm: FieldMarker = null
	for c in scene.field_markers.get_children():
		if c is FieldMarker and (c as FieldMarker).kind == "pod":
			pm = c
	if pm != null:
		print("  info: player %s aim %s pod_marker %s inside=%s can_use=%s los=%s target=%s en=%s" % [str(scene.player.global_position), str(scene.player.aim_dir), str(pm.global_position), str(pm.is_inside_tree()), str(pm.can_use_from(scene.player.global_position, scene.player.aim_dir)), str(pm.has_line_of_sight_from(scene.player.global_position)), str(scene.interact_target), str(pm.enabled)])
	check(scene.interact_target != null and scene.interact_target.kind == "pod", "the pod is the interaction target from outside the thorns")
	scene.sim_press(&"interact")
	for i in 20:
		await physics_frame
	check(st.pet_status == GameState1B.STATUS_FOLLOWING and st.pod_position == null, "E opened the pod: Lumen follows again")
	check(scene.player.hp == hp_before, "no thorn damage while opening the pod (HP %d -> %d)" % [hp_before, scene.player.hp])
	check(_pod_markers() == 0, "no pod marker left after opening")

	# --- 3. a real hazard death (thorn damage, no enemy): last supported spot tracked by the game itself ---------------------
	scene.player.global_position = Vector3(16.2, 0.05, -7.5)
	for i in 30:
		await physics_frame
	check(scene.last_safe_position.distance_to(Vector3(16.2, 0, -7.5)) < 0.6, "the game tracked the last supported spot outside the patch (%s)" % str(scene.last_safe_position))
	var tp := north.global_position
	scene.state.pet_status = GameState1B.STATUS_FOLLOWING
	scene.pet.set_status(GameState1B.STATUS_FOLLOWING, true)
	scene.pet.global_position = tp + Vector3(0, 0, 0.5)
	scene.player.global_position = tp + Vector3(0.2, 0.1, 0)
	scene.state.flashlight_on = false
	scene.player.hp = 1
	scene.state.hp = 1
	scene._thorn_cooldown = 0.0
	var deaths0: int = st.deaths
	for i in 600:
		await physics_frame
		if st.deaths > deaths0 and not scene.dying:
			break
	check(st.deaths == deaths0 + 1, "thorn damage alone downed the explorer (deaths %d -> %d)" % [deaths0, st.deaths])
	check(st.pet_status == GameState1B.STATUS_IN_POD and st.pod_position != null, "death by thorns -> Lumen is in a pod")
	var pod2: Vector3 = st.pod_position
	check(not _in_any_thorns(pod2, 0.8), "thorn-death pod is outside the patches with clearance (%s)" % str(pod2))
	check(_pod_markers() == 1, "one pod marker after the thorn death")

	# --- 4. repeated deaths: still one pod, same place, every item accounted for -----------------------------------------------
	st.bag.add("ore_cyan", 2)
	var total0 := _items_total()
	for n in 2:
		scene.player.global_position = Vector3(16.2, 0.05, -7.5)
		scene.last_safe_position = Vector3(16.2, 0, -7.5)
		scene.player.hp = 1
		scene.player.take_hit(5, scene.player.global_position)
		for i in 400:
			await physics_frame
			if not scene.dying:
				break
		check(st.pod_position != null and (st.pod_position as Vector3).is_equal_approx(pod2), "repeat death %d: same single pod %s" % [n + 1, str(st.pod_position)])
		check(_items_total() == total0, "repeat death %d: item total unchanged (%d)" % [n + 1, _items_total()])
		check(_pod_markers() == 1, "repeat death %d: one pod marker" % [n + 1])
		check(st.beacon == null or st.beacon.loot.size() <= 4, "repeat death %d: at most one Beacon" % [n + 1])
	for i in 60:
		await physics_frame

	# --- 5. save / reload keeps the one pod, and its items -----------------------------------------------------------------------
	var total1 := _items_total()
	check(scene.save_game("manual"), "saved")
	var pod_saved: Vector3 = st.pod_position
	scene.load_game()
	st = scene.state
	for i in 10:
		await physics_frame
	check(st.pet_status == GameState1B.STATUS_IN_POD and st.pod_position != null and (st.pod_position as Vector3).distance_to(pod_saved) < 0.01, "reload: the pod is where it was")
	check(_pod_markers() == 1 and scene.pods_repaired == 0, "reload: one pod marker, nothing needed repair (repaired %d)" % scene.pods_repaired)
	check(_items_total() == total1, "reload: item total unchanged (%d)" % _items_total())

	# --- 6. a save made BEFORE the fix (pod inside a live thorn patch) is repaired on load, items untouched -----------------------
	st.pod_position = north.global_position + Vector3(0.3, 0, 0.2)
	check(PodPlacement.in_hazard(st.pod_position, scene.pod_hazards(), 0.0), "old-save fixture: pod written inside ThornsNorth")
	check(scene.save_game("manual"), "old-save fixture saved")
	var total2 := _items_total()
	scene.load_game()
	st = scene.state
	for i in 10:
		await physics_frame
	check(st.pod_position != null and not _in_any_thorns(st.pod_position, 0.8), "old save: the pod was moved out of the thorns (%s)" % str(st.pod_position))
	check(scene.pods_repaired == 1 and _pod_markers() == 1, "old save: repaired once, still exactly one pod")
	check(_items_total() == total2 and st.pet_status == GameState1B.STATUS_IN_POD, "old save: items and Lumen's state untouched")
	var repaired: Vector3 = st.pod_position
	check(scene.save_game("manual"), "repaired state saved")
	scene.load_game()
	for i in 10:
		await physics_frame
	check((scene.state.pod_position as Vector3).distance_to(repaired) < 0.01 and scene.pods_repaired == 1, "repair is stable: a second load does not move it again")

	# --- 7. a BURNED patch is harmless: a pod there is left alone ------------------------------------------------------------------
	scene.state.p2.cleared_thorns.append("ThornsNorth")
	scene.phase2a._sync_thorns()
	check(not north.is_in_group("thorns"), "fixture: ThornsNorth burned (left the thorns group)")
	scene.state.pod_position = north.global_position
	var burned_pos: Vector3 = scene.state.pod_position
	scene._repair_unsafe_pod()
	check((scene.state.pod_position as Vector3).is_equal_approx(burned_pos), "a pod on a burned patch is not moved")

	check(passed >= MIN_CHECKS, "all checks ran (%d)" % passed)
	scene.queue_free()
	SaveService.new(SAVE).delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
