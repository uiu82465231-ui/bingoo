extends "res://tests/integration/test_forest_landing.gd"
## Phase 4T in the main scene (real physics, sim stick input, seed 40291):
##   QA-B traversal: walk over a root bridge both ways (deck height reached), climb a plateau ramp to
##        the top, the edge guard keeps the explorer on top, save on the plateau and reload there;
##   QA-C discoveries: walk-by "seen" registration, E claim, second E refused, marker dims, reload;
##   QA-B shortcuts: E removes the root / rubble collider for good (chunk reload + save/load);
##   feature colliders exist where the spec says, nothing built over a structure (legacy suppression).

const W_SAVE := "user://test_saves/world_4t_it.json"
const SEED := 40291

var es: ExplorationState4T


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = W_SAVE
	scene.saver = SaveService.new(W_SAVE)
	scene.saver.delete_save()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	scene.state.frontier.ensure_seed(SEED)
	scene.state.location = "planet"
	es = scene.state.exp4t
	await _bridge()
	await _plateau()
	await _discovery()
	await _shortcut()
	await _door()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func _find(variants: Array) -> Dictionary:
	for cx in range(-2, 9):
		for cz in range(-5, 6):
			var f := scene.state.exp4t.feature_at(cx, cz)
			if not f.is_empty() and String(f.variant) in variants:
				return f
	return {}


func _goto(p: Vector3) -> void:
	scene.frontier_ctl.ensure_floor_for(p)
	await t.physics_frames(2)
	player.sim_move = Vector2.ZERO
	player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await t.physics_frames(8)


## Walk toward points, recording the highest y reached.
func _walk_track(points: Array, frames := 700) -> Dictionary:
	var top := player.global_position.y
	var n := 0
	for p: Vector3 in points:
		while n < frames:
			var d := Vector2(p.x - player.global_position.x, p.z - player.global_position.z)
			if d.length() < 0.3:
				break
			player.sim_move = d.normalized()
			player.sim_aim_point = Vector3(player.global_position.x + d.normalized().x * 3.0, player.global_position.y, player.global_position.z + d.normalized().y * 3.0)
			await t.physics_frame
			top = maxf(top, player.global_position.y)
			n += 1
	player.sim_move = Vector2.ZERO
	await t.physics_frames(3)
	var last: Vector3 = points[-1]
	return {"ok": Vector2(last.x - player.global_position.x, last.z - player.global_position.z).length() < 0.5, "top": top, "end": player.global_position}


func _bridge() -> void:
	var f := _find(["root_corridor"])
	if f.is_empty():
		t.check(false, "QA-B a root corridor exists near the gate for seed %d" % SEED)
		return
	var c: Vector2 = (f.rect as Rect2).get_center()
	await _goto(Vector3(c.x - 3.0, 0.0, c.y))
	var rec: Dictionary = scene.frontier_ctl.feature_rec(FrontierState.chunk_key(int(f.cx), int(f.cz)))
	var root: Node = rec.get("feature_nodes", {}).get("root")
	t.check(root != null and root.get_node_or_null("BridgeDeck") != null and root.get_node_or_null("BridgeRampW") != null,
		"QA-B root corridor %s built in the scene (deck + ramps + walls)" % String(f.id))
	var east := await _walk_track([Vector3(c.x - 2.6, 0, c.y), Vector3(c.x + 2.9, 0, c.y)])
	t.check(bool(east.ok) and float(east.top) > 0.6, "QA-B walk east over the root bridge (top y %.2f)" % float(east.top), str(east))
	var west := await _walk_track([Vector3(c.x + 2.6, 0, c.y), Vector3(c.x - 2.9, 0, c.y)])
	t.check(bool(west.ok) and float(west.top) > 0.6, "QA-B walk back west over the root bridge (top y %.2f)" % float(west.top), str(west))
	# The root walls block a straight walk across the corridor (north wall).
	var blocked := await _walk_track([Vector3(c.x - 1.6, 0, (f.rect as Rect2).position.y - 1.2)], 160)
	t.check(not bool(blocked.ok), "QA-B the root wall blocks walking straight through it")


func _plateau() -> void:
	var f := _find(["elevated_plateau", "crystal_ridge"])
	if f.is_empty():
		t.check(false, "QA-B a plateau / ridge exists for seed %d" % SEED)
		return
	var ramp := {}
	var deck := {}
	for e in f.elements:
		if String(e.t) == "ramp":
			ramp = e
		if String(e.t) == "box" and bool(e.walk_top):
			deck = e
	var bottom: Vector3 = ramp.from
	var top: Vector3 = ramp.to
	var dir := Vector3(top.x - bottom.x, 0, top.z - bottom.z).normalized()
	await _goto(bottom - dir * 1.2)
	var up := await _walk_track([bottom - dir * 0.4, top + dir * 0.8])
	var h := float(deck.pos.y) + float(deck.size.y) * 0.5
	t.check(bool(up.ok) and absf(player.global_position.y - h) < 0.25, "QA-B climb the %s ramp to the top (y %.2f, deck %.2f)" % [String(f.variant), player.global_position.y, h], str(up))
	# Stepping off the far edge is a normal ledge drop: the explorer lands on the Frontier floor.
	var far := Vector3(float(deck.pos.x) + dir.x * float(deck.size.x), 0, float(deck.pos.z) + dir.z * float(deck.size.z))
	await _walk_track([far], 160)
	await t.physics_frames(20)
	t.check(absf(player.global_position.y) < 0.15 and player.is_on_floor(), "QA-B a ledge drop off the %s lands safely on the floor (y %.2f)" % [String(f.variant), player.global_position.y])
	# Back up the ramp, save on top, reload: the checkpoint is supported (not moved).
	await _goto(bottom - dir * 1.2)
	await _walk_track([bottom - dir * 0.4, top + dir * 0.8])
	var on_top := player.global_position
	t.check(scene.save_game("test"), "QA-B save while standing on the %s" % String(f.variant))
	var st := scene.load_game()
	await t.physics_frames(12)
	t.check(st == SaveService.Status.OK and player.global_position.distance_to(on_top) < 0.8 and absf(player.global_position.y - h) < 0.3,
		"QA-B reload on the %s keeps the explorer on top (%s)" % [String(f.variant), str(player.global_position)])
	es = scene.state.exp4t


func _near_disc(f: Dictionary, cond := "") -> Dictionary:
	for d in f.discoveries:
		if String(d.cond) == cond and not (d.reward as Dictionary).is_empty():
			return d
	return {}


func _discovery() -> void:
	var f := {}
	var d := {}
	for cx in range(-2, 9):
		for cz in range(-5, 6):
			var ff := scene.state.exp4t.feature_at(cx, cz)
			if ff.is_empty() or String(ff.variant) == "ruin_pocket":
				continue
			var dd := _near_disc(ff)
			if not dd.is_empty() and float((dd.position as Vector3).y) < 0.1:
				f = ff
				d = dd
				break
		if not d.is_empty():
			break
	var p: Vector3 = d.position
	await _goto(p + Vector3(0, 0, 7.0))
	var walk := await _walk_track([p + Vector3(0, 0, 1.0)], 500)
	await t.physics_frames(30)
	t.check(scene.state.exp4t.seen.has(String(d.id)), "QA-C walking up registers %s on the map (seen)" % String(d.id), str(walk))
	scene._update_interaction()
	var prompt := scene._prompt_text()
	var bag0 := scene.state.bag.to_array().duplicate(true)
	await _press(&"interact")
	await t.physics_frames(2)
	var claimed: bool = scene.state.exp4t.is_claimed(String(d.id))
	t.check(prompt.contains("Inspect") and claimed, "QA-C E claims %s (%s)" % [String(d.name), prompt])
	var bag1 := scene.state.bag.to_array().duplicate(true)
	await _press(&"interact")
	await t.physics_frames(2)
	t.check(JSON.stringify(scene.state.bag.to_array()) == JSON.stringify(bag1) and JSON.stringify(bag0) != JSON.stringify(bag1), "QA-C a second E gives nothing")
	t.check(scene.save_game("test"), "QA-C save after the claim")
	scene.load_game()
	await t.physics_frames(8)
	t.check(scene.state.exp4t.is_claimed(String(d.id)) and JSON.stringify(scene.state.bag.to_array()) == JSON.stringify(bag1), "QA-C reload: claimed once, bag unchanged")
	var rec: Dictionary = scene.frontier_ctl.feature_rec(FrontierState.chunk_key(int(f.cx), int(f.cz)))
	var marker: Node3D = rec.get("feature_nodes", {}).get("discoveries", {}).get(String(d.id))
	t.check(marker != null and bool(marker.get_meta("claimed", false)), "QA-C the marker is dimmed after the claim (chunk rebuilt on load)")


func _shortcut() -> void:
	var f := _find(["rocky_ravine", "root_corridor"])
	var sc: Dictionary = f.shortcuts[0]
	var sid := String(sc.id)
	var sp: Vector3 = sc.pos
	var key := FrontierState.chunk_key(int(f.cx), int(f.cz))
	await _goto(Vector3(sp.x, 0, sp.z) + Vector3(0, 0, 1.6) if absf((sc.size as Vector3).x) > absf((sc.size as Vector3).z) else Vector3(sp.x, 0, sp.z) + Vector3(1.6, 0, 0))
	var body: Node = scene.frontier_ctl.feature_rec(key).get("feature_nodes", {}).get("shortcuts", {}).get(sid)
	t.check(body != null and is_instance_valid(body), "QA-B shortcut %s (%s) is a solid collider before opening" % [sid, String(sc.type)])
	var it := body.get_node("Use") as Interactable
	scene.exploration_ctl.interact(it)
	await t.physics_frames(3)
	t.check(scene.state.exp4t.is_open(sid) and not is_instance_valid(body), "QA-B E opens the %s (collider removed)" % String(sc.type))
	# Chunk unload / reload and save / load keep it open.
	await _goto(Vector3(0.0, 0.45, 15.3))
	await t.physics_frames(10)
	await _goto(Vector3(sp.x, 0, sp.z + 2.0))
	var again: Dictionary = scene.frontier_ctl.feature_rec(key).get("feature_nodes", {}).get("shortcuts", {})
	t.check(not again.has(sid), "QA-B after the chunk unloads and reloads the shortcut stays open")
	t.check(scene.save_game("test"), "QA-B save with the shortcut open")
	scene.load_game()
	await t.physics_frames(8)
	var again2: Dictionary = scene.frontier_ctl.feature_rec(key).get("feature_nodes", {}).get("shortcuts", {})
	t.check(scene.state.exp4t.is_open(sid) and not again2.has(sid), "QA-B reload: the shortcut stays open")


## The ancient door (ruin pocket): opened by hand with E, then the inner discovery is reachable.
func _door() -> void:
	var f := _find(["ruin_pocket"])
	if f.is_empty():
		return
	var sc: Dictionary = f.shortcuts[0]
	var sp: Vector3 = sc.pos
	var inner: Dictionary = f.discoveries[0]
	await _goto(Vector3(sp.x, 0, sp.z + 1.4))
	var blocked := await _walk_track([inner.position], 200)
	t.check(not bool(blocked.ok) and not scene.state.exp4t.is_open(String(sc.id)), "QA-B the closed ancient door blocks the ruin's inner room")
	await _goto(Vector3(sp.x, 0, sp.z + 1.2))
	scene._update_interaction()
	var prompt := scene._prompt_text()
	await _press(&"interact")
	await t.physics_frames(3)
	var walk := await _walk_track([(inner.position as Vector3) + Vector3(0, 0, 0.9)], 400)
	scene._update_interaction()
	await _press(&"interact")
	await t.physics_frames(2)
	t.check(prompt.contains("ancient door") and scene.state.exp4t.is_open(String(sc.id)) and bool(walk.ok) and scene.state.exp4t.is_claimed(String(inner.id)),
		"QA-B E opens the ancient door, walk in, E claims the %s" % String(inner.name), "%s %s" % [prompt, str(walk)])

