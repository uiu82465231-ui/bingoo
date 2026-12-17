extends "res://tests/integration/test_forest_landing.gd"
## Sprint 2 Integration Suite: Seamless Wrap-Around Planet (Toroidal Overworld).
##   1. WorldWrap math: wrap rectangle == Frontier chunk grid (zero gap / overlap), wrap_pos,
##      wrapped_delta / wrapped_distance, chunk wrapping and image offsets.
##   2. Real walking East->West, West->East, North->South, South->North and diagonal corners:
##      no perimeter wall, no fall, exact CameraRig delta (same frame), no camera whip,
##      following Lumen never detaches.
##   3. Chunks across a seam are resident images with floor everywhere and grounded props.
##   4. Followers: companion actor, flying drone (+ launch point), nearby enemies, parked rover,
##      Frontier wildlife (moves once, with its chunk), far bodies untouched; Rover driven across.
##   5. Bounded rooms never wrap: ship interior, caves / underground L-1..L-5 (Mistfall Grotto on
##      L-1), dungeons, Spore moon.
##   6. HUD minimap / waypoint guidance use the shortest toroidal path.
##   7. SaveV3 near a seam: canonical coordinates saved and restored; older saves unchanged.

const W := WorldWrap.WIDTH
const H := WorldWrap.HEIGHT


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	SaveService.new(SAVE).delete_save()
	_test_wrap_math()
	await _boot()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	scene.state.exp4q.skip_opening()
	state.frontier.ensure_seed()
	await _test_no_perimeter_blockers()
	await _test_chunks_across_seam()
	await _test_walk_east_west()
	await _test_walk_north_south()
	await _test_walk_diagonal_corner()
	await _test_followers_shift()
	await _test_rover_drive_across()
	await _test_bounded_rooms_not_wrapped()
	_test_minimap_and_guidance()
	await _test_save_reload_near_seam()
	_test_old_saves_unchanged()
	scene.queue_free()
	await t.process_frame
	SaveService.new(SAVE).delete_save()


# --- helpers -------------------------------------------------------------------------------------

func _floor_hit(p: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 0.3, p.z), Vector3(p.x, -1.0, p.z), 1)
	return scene.get_world_3d().direct_space_state.intersect_ray(q)


## Floor right under a ground point (starts 5 cm up, so a prop's own collider never counts).
func _ground_under(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 0.05, p.z), Vector3(p.x, -1.0, p.z), 1)
	return _is_frontier_floor(scene.get_world_3d().direct_space_state.intersect_ray(q))


## A void: nothing solid at all in a 6 m column, or only below the ground line.
func _void_at(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 3.0, p.z), Vector3(p.x, -3.0, p.z), 1)
	var hit := scene.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or float((hit.position as Vector3).y) < -0.1


func _is_frontier_floor(hit: Dictionary) -> bool:
	return not hit.is_empty() and hit.collider is Node and (hit.collider as Node).is_in_group("frontier_floor") \
		and absf(float((hit.position as Vector3).y)) < 0.06


func _blocked_at(p: Vector3, radius: float, exclude: Array[RID]) -> bool:
	var space := scene.get_world_3d().direct_space_state
	for h: float in [radius + 0.08, radius + 0.08 + radius * 1.4]:
		var q := PhysicsShapeQueryParameters3D.new()
		var sh := SphereShape3D.new()
		sh.radius = radius
		q.shape = sh
		q.collision_mask = 1
		q.collide_with_areas = false
		q.exclude = exclude
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0.0, h, 0.0))
		if not space.intersect_shape(q, 1).is_empty():
			return true
	return false


## Clear, dry, floored straight lane (in the streamed world as it is now).
func _lane_clear(a: Vector3, b: Vector3, radius := 0.55, exclude: Array = []) -> bool:
	var n := int(ceil(a.distance_to(b) / 0.4))
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(maxi(n, 1)))
		if not _is_frontier_floor(_floor_hit(p)):
			return false
		if state.frontier.water_at(WorldWrap.wrap_pos(p)):
			return false
		var ex: Array[RID] = [player.get_rid()]
		for r in exclude:
			ex.append(r)
		if _blocked_at(p, radius, ex):
			return false
	return true


## Stand at `start`, stream the window, and report whether the lane start->end is walkable.
func _try_lane(start: Vector3, end: Vector3, radius := 0.55) -> bool:
	player.sim_move = Vector2.ZERO
	player.reset_to(start)
	scene.frontier_ctl.ensure_floor_for(start)
	scene.camera_rig.snap_to_target()
	await t.physics_frames(3)
	return _lane_clear(start, end, radius)


## First clear lane among `cands` ([start, end] pairs); [] when none.
func _find_lane(cands: Array, radius := 0.55) -> Array:
	for c in cands:
		if await _try_lane(c[0], c[1], radius):
			return c
	return []


## Walk with the real movement path (sim stick) in world direction `dir` until `want_wraps`
## seam crossings happened, then `extra` more frames. Records continuity metrics every frame.
func _walk_across(dir: Vector3, want_wraps: int, max_frames := 360, extra := 18, want_total := Vector3.ZERO) -> Dictionary:
	var d := Vector3(dir.x, 0.0, dir.z).normalized()
	var wraps0: int = scene.wrap_ctl.wraps
	var min_y := player.global_position.y
	var max_cam_jump := 0.0
	var max_pet := 0.0
	var max_step := 0.0
	var cam_deltas: Array[Vector3] = []
	var shifts: Array[Vector3] = []
	var total := Vector3.ZERO
	var prev_rel := scene.camera_rig.global_position - player.global_position
	var prev_p := player.global_position
	var left_floor := 0
	var after := -1
	for _i in max_frames:
		# Sim input uses the fixed un-yawed move basis (PlayerController): stick x = +X, stick y = +Z.
		player.sim_move = Vector2(d.x, d.z)
		var w_before: int = scene.wrap_ctl.wraps
		await t.physics_frame
		var p := player.global_position
		if scene.wrap_ctl.wraps != w_before:
			shifts.append(scene.wrap_ctl.last_shift)
			cam_deltas.append(scene.wrap_ctl.last_camera_delta)
			total += scene.wrap_ctl.last_shift
		# Ground distance walked this frame, with any lattice shift taken out.
		var step := WorldWrap.wrapped_distance_xz(prev_p, p)
		max_step = maxf(max_step, step)
		prev_p = p
		min_y = minf(min_y, p.y)
		if not player.is_on_floor():
			left_floor += 1
		var rel := scene.camera_rig.global_position - p
		max_cam_jump = maxf(max_cam_jump, (rel - prev_rel).length())
		prev_rel = rel
		if scene.pet.visible:
			max_pet = maxf(max_pet, Vector2(scene.pet.global_position.x - p.x, scene.pet.global_position.z - p.z).length())
		var done: bool = scene.wrap_ctl.wraps - wraps0 >= want_wraps
		if want_total != Vector3.ZERO:
			done = total.distance_to(want_total) < 0.01
		if after < 0 and done:
			after = extra
		if after >= 0:
			after -= 1
			if after <= 0:
				break
	player.sim_move = Vector2.ZERO
	await t.physics_frames(2)
	return {"wraps": scene.wrap_ctl.wraps - wraps0, "shifts": shifts, "cam_deltas": cam_deltas, "total": total,
		"min_y": min_y, "max_cam_jump": max_cam_jump, "max_pet": max_pet, "max_step": max_step,
		"left_floor": left_floor, "end": player.global_position}


func _check_crossing(r: Dictionary, label: String, want_total: Vector3) -> void:
	t.check(int(r.wraps) >= 1, "%s: the explorer crossed the seam (no perimeter wall)" % label, "wraps=%d end=%s" % [int(r.wraps), str(r.end)])
	t.check((r.total as Vector3).distance_to(want_total) < 0.01, "%s: shifted by exactly one lattice vector %s" % [label, str(want_total)], str(r.total))
	var cam_ok := (r.cam_deltas as Array).size() == (r.shifts as Array).size()
	for i in (r.shifts as Array).size():
		cam_ok = cam_ok and ((r.cam_deltas[i] as Vector3) - (r.shifts[i] as Vector3)).length() < 0.002
	t.check(cam_ok and not (r.shifts as Array).is_empty(), "%s: CameraRig moved by the exact same delta in the same frame" % label, "%s vs %s" % [str(r.cam_deltas), str(r.shifts)])
	t.check(float(r.max_cam_jump) < 0.6, "%s: no camera whip / snap (camera-to-explorer offset changes < 0.6 m per frame)" % label, "max=%.3f" % float(r.max_cam_jump))
	t.check(float(r.max_step) < 0.5, "%s: continuous motion across the seam (no 1-frame jump)" % label, "max step=%.3f" % float(r.max_step))
	t.check(float(r.min_y) > -0.2 and int(r.left_floor) <= 3, "%s: grounded the whole way (no void drop)" % label, "min_y=%.3f off-floor=%d" % [float(r.min_y), int(r.left_floor)])
	t.check(WorldWrap.is_canonical(r.end), "%s: explorer ends on canonical coordinates" % label, str(r.end))


# --- 1. Math -------------------------------------------------------------------------------------

func _test_wrap_math() -> void:
	var o := FrontierState.ORIGIN
	var cs := FrontierState.CHUNK_SIZE
	var m := FrontierState.MAX_COORD
	t.check(WorldWrap.MIN_CHUNK == -m and WorldWrap.MAX_CHUNK == m and WorldWrap.CHUNKS_X == 2 * m + 1 and WorldWrap.CHUNKS_Z == 2 * m + 1,
		"S2 math: wrap grid is the Frontier chunk grid [-%d..%d] (%d x %d chunks)" % [m, m, WorldWrap.CHUNKS_X, WorldWrap.CHUNKS_Z])
	t.check(is_equal_approx(WorldWrap.CHUNK_SIZE, cs) and is_equal_approx(WorldWrap.MIN_X, o.x - float(m) * cs) and is_equal_approx(WorldWrap.MAX_X, o.x + float(m + 1) * cs)
		and is_equal_approx(WorldWrap.MIN_Z, o.y - float(m) * cs) and is_equal_approx(WorldWrap.MAX_Z, o.y + float(m + 1) * cs),
		"S2 math: bounds match FrontierState.ORIGIN / CHUNK_SIZE / MAX_COORD")
	t.check(is_equal_approx(WorldWrap.WIDTH, WorldWrap.MAX_X - WorldWrap.MIN_X) and is_equal_approx(WorldWrap.HEIGHT, WorldWrap.MAX_Z - WorldWrap.MIN_Z)
		and is_equal_approx(WorldWrap.WIDTH, float(WorldWrap.CHUNKS_X) * cs) and is_equal_approx(WorldWrap.HEIGHT, float(WorldWrap.CHUNKS_Z) * cs),
		"S2 math: WIDTH = HEIGHT = %.0f m = whole chunks" % WorldWrap.WIDTH)
	# Zero gap / zero overlap: east edge of chunk +64 == west edge of chunk -64 + WIDTH.
	var east := FrontierState.chunk_rect(m, 0)
	var west := FrontierState.chunk_rect(-m, 0)
	var south := FrontierState.chunk_rect(0, m)
	var north := FrontierState.chunk_rect(0, -m)
	t.check(is_equal_approx(east.end.x, WorldWrap.MAX_X) and is_equal_approx(west.position.x, WorldWrap.MIN_X)
		and is_equal_approx(east.end.x - WorldWrap.WIDTH, west.position.x), "S2 math: east/west seam has zero gap and zero overlap")
	t.check(is_equal_approx(south.end.y, WorldWrap.MAX_Z) and is_equal_approx(north.position.y, WorldWrap.MIN_Z)
		and is_equal_approx(south.end.y - WorldWrap.HEIGHT, north.position.y), "S2 math: north/south seam has zero gap and zero overlap")
	t.check(FrontierState.has_frontier_floor(m, 0) and FrontierState.has_frontier_floor(-m, 0) and FrontierState.has_frontier_floor(0, m)
		and FrontierState.has_frontier_floor(0, -m) and FrontierState.has_frontier_floor(m, m) and FrontierState.has_frontier_floor(-m, -m),
		"S2 math: every seam / corner chunk has Frontier floor")
	t.check(FrontierState.world_to_chunk(Vector3(WorldWrap.MAX_X - 0.01, 0, 5)).x == m
		and FrontierState.world_to_chunk(WorldWrap.wrap_pos(Vector3(WorldWrap.MAX_X + 0.01, 0, 5))).x == -m,
		"S2 math: just past the east edge is chunk -64")
	# wrap_pos
	var mx := WorldWrap.MAX_X
	var mn := WorldWrap.MIN_X
	t.check(is_equal_approx(WorldWrap.wrap_pos(Vector3(mx, 1.5, 5)).x, mn) and is_equal_approx(WorldWrap.wrap_pos(Vector3(mx, 1.5, 5)).y, 1.5),
		"S2 math: wrap_pos(MAX_X) = MIN_X (y kept)")
	t.check(absf(WorldWrap.wrap_pos(Vector3(mn - 0.5, 0, 5)).x - (mx - 0.5)) < 1e-6 and absf(WorldWrap.wrap_pos(Vector3(mx + 0.25, 0, 5)).x - (mn + 0.25)) < 1e-6,
		"S2 math: wrap_pos crosses both ways")
	t.check(absf(WorldWrap.wrap_pos(Vector3(0, 0, WorldWrap.MAX_Z + 3.0)).z - (WorldWrap.MIN_Z + 3.0)) < 1e-6
		and absf(WorldWrap.wrap_pos(Vector3(0, 0, WorldWrap.MIN_Z - 3.0)).z - (WorldWrap.MAX_Z - 3.0)) < 1e-6, "S2 math: wrap_pos on Z")
	var p := Vector3(12.5, 0.4, -7.25)
	t.check(WorldWrap.wrap_pos(p) == p and WorldWrap.wrap_pos(p + Vector3(3.0 * W, 0, -2.0 * H)).distance_to(p) < 1e-3,
		"S2 math: canonical points unchanged; several periods fold back")
	t.check(WorldWrap.is_canonical(Vector3(mn, 0, WorldWrap.MIN_Z)) and not WorldWrap.is_canonical(Vector3(mx, 0, 0)) and not WorldWrap.is_canonical(Vector3(0, 0, WorldWrap.MAX_Z)),
		"S2 math: canonical rectangle is [MIN, MAX)")
	t.check(WorldWrap.seam_shift(Vector3(mx + 0.1, 0, 0)) == Vector3(-W, 0, 0) and WorldWrap.seam_shift(Vector3(mn - 0.1, 0, 0)) == Vector3(W, 0, 0)
		and WorldWrap.seam_shift(Vector3(0, 0, WorldWrap.MAX_Z + 0.1)) == Vector3(0, 0, -H) and WorldWrap.seam_shift(Vector3(mx + 1, 0, WorldWrap.MIN_Z - 1)) == Vector3(-W, 0, H)
		and WorldWrap.seam_shift(p) == Vector3.ZERO, "S2 math: seam_shift is a whole lattice vector (ZERO inside)")
	# wrapped_delta / distance
	var a := Vector3(mx - 1.0, 0, 5)
	var b := Vector3(mn + 1.0, 0, 5)
	t.check(WorldWrap.wrapped_delta(a, b).distance_to(Vector3(2, 0, 0)) < 1e-3 and WorldWrap.wrapped_delta(b, a).distance_to(Vector3(-2, 0, 0)) < 1e-3,
		"S2 math: wrapped_delta across the east/west seam is the short 2 m way")
	var c := Vector3(0, 0, WorldWrap.MIN_Z + 0.5)
	var d := Vector3(0, 1, WorldWrap.MAX_Z - 0.5)
	t.check(WorldWrap.wrapped_delta(c, d).distance_to(Vector3(0, 1, -1)) < 1e-3, "S2 math: wrapped_delta across north/south (y plain)")
	var e := Vector3(mx - 1, 0, WorldWrap.MAX_Z - 1)
	var f := Vector3(mn + 2, 0, WorldWrap.MIN_Z + 2)
	t.check(absf(WorldWrap.wrapped_distance(e, f) - sqrt(18.0)) < 1e-3 and absf(WorldWrap.wrapped_distance_xz(f, e) - sqrt(18.0)) < 1e-3,
		"S2 math: diagonal corner distance is the short way (3,3)")
	t.check(absf(WorldWrap.wrapped_distance(Vector3(0, 0, 0), Vector3(100, 0, 0)) - 100.0) < 1e-3, "S2 math: ordinary distances unchanged")
	t.check(WorldWrap.nearest_image(b, a).distance_to(Vector3(mn - 1.0, 0, 5)) < 1e-3, "S2 math: nearest_image puts the far copy beside the anchor")
	t.check(is_equal_approx(WorldWrap.bearing_deg(b, a), 270.0) and is_equal_approx(WorldWrap.bearing_deg(a, b), 90.0), "S2 math: bearing follows the short way")
	# chunks
	t.check(WorldWrap.wrap_chunk(m + 1, 0) == Vector2i(-m, 0) and WorldWrap.wrap_chunk(-m - 1, 0) == Vector2i(m, 0)
		and WorldWrap.wrap_chunk(3, m + 2) == Vector2i(3, -m + 1) and WorldWrap.wrap_chunk(7, -3) == Vector2i(7, -3), "S2 math: wrap_chunk")
	t.check(WorldWrap.chunk_image_offset(m + 1, 0) == Vector3(W, 0, 0) and WorldWrap.chunk_image_offset(-m - 1, -m - 1) == Vector3(-W, 0, -H)
		and WorldWrap.chunk_image_offset(5, 5) == Vector3.ZERO, "S2 math: chunk_image_offset")
	t.check(WorldWrap.chunk_dist2(Vector2i(m, 0), Vector2i(-m, 0)) == 1 and WorldWrap.chunk_dist2(Vector2i(m, m), Vector2i(-m, -m)) == 2
		and WorldWrap.chunk_dist2(Vector2i(0, 0), Vector2i(3, 4)) == 25, "S2 math: chunk_dist2 is toroidal")
	var win := FrontierController.window_around(Vector2i(m, 0))
	var k_img := FrontierState.chunk_key(-m, 0)
	t.check(win.size() == 9 and win.has(k_img) and (win[k_img][1] as Vector3) == Vector3(W, 0, 0) and (win[FrontierState.chunk_key(m, 0)][1] as Vector3) == Vector3.ZERO,
		"S2 math: the 3x3 window at chunk +64 includes chunk -64 as an image at +WIDTH")
	var corner := FrontierController.window_around(Vector2i(m, m))
	t.check(corner.size() == 9 and (corner[FrontierState.chunk_key(-m, -m)][1] as Vector3) == Vector3(W, 0, H), "S2 math: the corner window wraps on both axes")


# --- 2/3. Seam chunks -----------------------------------------------------------------------------

func _test_no_perimeter_blockers() -> void:
	var m := FrontierState.MAX_COORD
	for spot: Vector3 in [Vector3(WorldWrap.MAX_X - 4.0, 0, 5.0), Vector3(WorldWrap.MIN_X + 4.0, 0, 5.0),
			Vector3(40.0, 0, WorldWrap.MAX_Z - 4.0), Vector3(40.0, 0, WorldWrap.MIN_Z + 4.0)]:
		scene.frontier_ctl.ensure_floor_for(spot)
	# Checked in the same frame (the streamer drops far chunks on its next tick).
	var edges := scene.frontier_ctl.chunks_root.find_children("WorldEdge*", "", true, false)
	t.check(edges.is_empty(), "S2 seam: no WorldEdge perimeter wall bodies in any streamed chunk", str(edges.size()))
	t.check(scene.frontier_ctl.resident.has(FrontierState.chunk_key(m, 0)) and scene.frontier_ctl.resident.has(FrontierState.chunk_key(-m, 0)),
		"S2 seam: both edge chunks stream")
	await t.physics_frame


func _test_chunks_across_seam() -> void:
	var m := FrontierState.MAX_COORD
	var fc := scene.frontier_ctl
	for row in [0, 7, -9]:
		var cz: int = row
		var zc := FrontierState.chunk_rect(m, cz).get_center().y
		player.reset_to(Vector3(WorldWrap.MAX_X - 2.0, 0.0, zc))
		fc.ensure_floor_for(player.global_position)
		scene.camera_rig.snap_to_target()
		await t.physics_frames(3)
		var k := FrontierState.chunk_key(-m, cz)
		var rec: Dictionary = fc.resident.get(k, {})
		t.check(not rec.is_empty() and (rec.offset as Vector3) == Vector3(W, 0, 0) and (rec.root as Node3D).global_position.distance_to(Vector3(W, 0, 0)) < 1e-3,
			"S2 seam row %d: chunk -64 is resident as the image beyond the east edge" % cz)
		if rec.is_empty():
			continue
		# Floor everywhere on the image (2 m grid over its walkable rects): no void.
		var holes := 0
		var samples := 0
		for fr: Rect2 in rec.spec.floor_rects:
			var gx := fr.position.x + 0.5
			while gx < fr.end.x:
				var gz := fr.position.y + 0.5
				while gz < fr.end.y:
					samples += 1
					if _void_at(Vector3(gx, 0, gz) + rec.offset):
						holes += 1
					gz += 2.0
				gx += 2.0
		t.check(samples > 30 and holes == 0, "S2 seam row %d: image chunk has floor under every sample (no void gap)" % cz, "%d holes / %d" % [holes, samples])
		# Grounded props: every generated prop, resource and harvest node of the image stands on the
		# floor at y=0 (terrain-feature pieces have their own footprint and are left out).
		var floating := 0
		var count := 0
		var base := state.frontier.generate_chunk_spec(-m, cz)
		var feat: Dictionary = rec.get("feature", {})
		var frect: Rect2 = (feat.rect as Rect2).grow(0.6) if not feat.is_empty() else Rect2()
		for list in [base.props, base.nodes, base.get("harvest_nodes", [])]:
			for it in list:
				var cp3: Vector3 = it.position
				if frect.size.x > 0.0 and frect.has_point(Vector2(cp3.x, cp3.z)):
					continue
				count += 1
				var pp: Vector3 = cp3 + rec.offset
				if absf(pp.y) > 0.05 or not _ground_under(pp):
					floating += 1
		t.check(count > 0 and floating == 0, "S2 seam row %d: image props / nodes are grounded on the floor" % cz, "%d of %d" % [floating, count])
		var gm := (rec.root as Node3D).get_node("Floor").find_children("Mesh_*", "MeshInstance3D", false, false)
		var mat_ok := not gm.is_empty()
		for mi in gm:
			var sm := (mi as MeshInstance3D).material_override as ShaderMaterial
			mat_ok = mat_ok and sm != null and (sm.get_shader_parameter("wrap_offset") as Vector2).distance_to(Vector2(W, 0)) < 1e-3 \
				and (sm.get_shader_parameter("wrap_size") as Vector2).distance_to(Vector2(W, H)) < 1e-3
		t.check(mat_ok, "S2 seam row %d: image ground samples the canonical pattern (wrap_offset uniform)" % cz)
		# Just inside the east edge and just beyond it: floor both sides of the seam line.
		t.check(_ground_under(Vector3(WorldWrap.MAX_X - 0.2, 0, zc)) and _ground_under(Vector3(WorldWrap.MAX_X + 0.2, 0, zc)),
			"S2 seam row %d: floor on both sides of the seam line" % cz)
	# North/south images too.
	var xc := FrontierState.chunk_rect(2, m).get_center().x
	player.reset_to(Vector3(xc, 0.0, WorldWrap.MAX_Z - 2.0))
	fc.ensure_floor_for(player.global_position)
	await t.physics_frames(3)
	var ks := FrontierState.chunk_key(2, -m)
	t.check(fc.resident.has(ks) and (fc.resident[ks].offset as Vector3) == Vector3(0, 0, H)
		and _ground_under(Vector3(xc, 0, WorldWrap.MAX_Z + 3.0)), "S2 seam: chunk (2,-64) is the image beyond the south edge, with floor")


# --- 2. Walking across --------------------------------------------------------------------------

func _x_lanes(east: bool) -> Array:
	var out: Array = []
	for i in 70:
		var z := 5.0 + float(i) * 6.3 * (1.0 if i % 2 == 0 else -1.0)
		if east:
			out.append([Vector3(WorldWrap.MAX_X - 3.5, 0, z), Vector3(WorldWrap.MAX_X + 3.0, 0, z)])
		else:
			out.append([Vector3(WorldWrap.MIN_X + 3.5, 0, z), Vector3(WorldWrap.MIN_X - 3.0, 0, z)])
	return out


func _z_lanes(south: bool) -> Array:
	var out: Array = []
	for i in 70:
		var x := 44.0 + float(i) * 6.3 * (1.0 if i % 2 == 0 else -1.0)
		if south:
			out.append([Vector3(x, 0, WorldWrap.MAX_Z - 3.5), Vector3(x, 0, WorldWrap.MAX_Z + 3.0)])
		else:
			out.append([Vector3(x, 0, WorldWrap.MIN_Z + 3.5), Vector3(x, 0, WorldWrap.MIN_Z - 3.0)])
	return out


func _test_walk_east_west() -> void:
	# Lumen follows for this crossing (it must never detach or fly across the map).
	var pet_before := state.pet_status
	state.pet_status = GameState1B.STATUS_FOLLOWING
	var lane := await _find_lane(_x_lanes(true))
	t.check(not lane.is_empty(), "S2 walk E->W: found a clear lane across the east seam")
	if not lane.is_empty():
		await _try_lane(lane[0], lane[1])
		scene.pet.set_status(GameState1B.STATUS_FOLLOWING, true)
		await t.physics_frames(20)
		var r := await _walk_across(Vector3.RIGHT, 1)
		_check_crossing(r, "S2 walk E->W", Vector3(-W, 0, 0))
		t.check((r.end as Vector3).x < WorldWrap.MIN_X + 6.0, "S2 walk E->W: arrives on the west edge of the map", str(r.end))
		t.check(float(r.max_pet) < 8.0, "S2 walk E->W: following Lumen stays beside the explorer (never detaches)", "max=%.2f" % float(r.max_pet))
		var m := FrontierState.MAX_COORD
		var k64 := FrontierState.chunk_key(m, FrontierState.world_to_chunk(r.end).y)
		t.check(scene.frontier_ctl.resident.has(k64) and (scene.frontier_ctl.resident[k64].offset as Vector3) == Vector3(-W, 0, 0),
			"S2 walk E->W: the chunk we came from is now drawn behind us as an image at -WIDTH")
		# And straight back again (West->East).
		var r2 := await _walk_across(Vector3.LEFT, 1)
		_check_crossing(r2, "S2 walk W->E (return)", Vector3(W, 0, 0))
		t.check((r2.end as Vector3).x > WorldWrap.MAX_X - 6.0, "S2 walk W->E: back on the east edge", str(r2.end))
	state.pet_status = pet_before
	# A separate West->East start from the west edge.
	var lane_w := await _find_lane(_x_lanes(false))
	t.check(not lane_w.is_empty(), "S2 walk W->E: found a clear lane across the west seam")
	if not lane_w.is_empty():
		await _try_lane(lane_w[0], lane_w[1])
		var r3 := await _walk_across(Vector3.LEFT, 1)
		_check_crossing(r3, "S2 walk W->E", Vector3(W, 0, 0))


func _test_walk_north_south() -> void:
	var lane := await _find_lane(_z_lanes(true))
	t.check(not lane.is_empty(), "S2 walk N->S: found a clear lane across the south seam")
	if not lane.is_empty():
		await _try_lane(lane[0], lane[1])
		var r := await _walk_across(Vector3.BACK, 1)
		_check_crossing(r, "S2 walk N->S", Vector3(0, 0, -H))
		t.check((r.end as Vector3).z < WorldWrap.MIN_Z + 6.0, "S2 walk N->S: arrives on the north edge", str(r.end))
		var r2 := await _walk_across(Vector3.FORWARD, 1)
		_check_crossing(r2, "S2 walk S->N (return)", Vector3(0, 0, H))
	var lane_n := await _find_lane(_z_lanes(false))
	t.check(not lane_n.is_empty(), "S2 walk S->N: found a clear lane across the north seam")
	if not lane_n.is_empty():
		await _try_lane(lane_n[0], lane_n[1])
		var r3 := await _walk_across(Vector3.FORWARD, 1)
		_check_crossing(r3, "S2 walk S->N", Vector3(0, 0, H))


func _test_walk_diagonal_corner() -> void:
	var cands: Array = []
	var corners := [[WorldWrap.MAX_X, WorldWrap.MAX_Z, 1.0, 1.0], [WorldWrap.MIN_X, WorldWrap.MIN_Z, -1.0, -1.0],
		[WorldWrap.MAX_X, WorldWrap.MIN_Z, 1.0, -1.0], [WorldWrap.MIN_X, WorldWrap.MAX_Z, -1.0, 1.0]]
	for cn in corners:
		var sx: float = cn[2]
		var sz: float = cn[3]
		for k in 9:
			var s := (float(k) - 4.0) * 1.2
			var start := Vector3(float(cn[0]) - sx * 3.2 + sz * s * 0.5, 0, float(cn[1]) - sz * 3.2 - sx * s * 0.5)
			cands.append([start, start + Vector3(sx, 0, sz) * 8.0, Vector3(sx, 0, sz)])
	var lane := await _find_lane(cands)
	t.check(not lane.is_empty(), "S2 walk diagonal: found a clear diagonal lane through a map corner")
	if lane.is_empty():
		return
	await _try_lane(lane[0], lane[1])
	var dir: Vector3 = lane[2]
	var want := Vector3(-W * dir.x, 0, -H * dir.z)
	var r := await _walk_across(dir, 2, 420, 18, want)
	t.check(int(r.wraps) >= 1 and int(r.wraps) <= 2, "S2 walk diagonal: crossed through the corner (%d seam event(s))" % int(r.wraps))
	t.check((r.total as Vector3).distance_to(want) < 0.01, "S2 walk diagonal: total shift is one lattice vector on both axes %s" % str(want), str(r.total))
	var cam_ok := (r.cam_deltas as Array).size() == (r.shifts as Array).size() and not (r.shifts as Array).is_empty()
	for i in (r.shifts as Array).size():
		cam_ok = cam_ok and ((r.cam_deltas[i] as Vector3) - (r.shifts[i] as Vector3)).length() < 0.002
	t.check(cam_ok, "S2 walk diagonal: CameraRig delta equals every shift, same frame")
	t.check(float(r.max_cam_jump) < 0.6 and float(r.max_step) < 0.5, "S2 walk diagonal: no camera whip, continuous motion",
		"cam=%.3f step=%.3f" % [float(r.max_cam_jump), float(r.max_step)])
	t.check(float(r.min_y) > -0.2 and WorldWrap.is_canonical(r.end), "S2 walk diagonal: grounded and canonical at the end", str(r.end))


# --- 4. Followers --------------------------------------------------------------------------------

func _test_followers_shift() -> void:
	var m := FrontierState.MAX_COORD
	var lane := await _find_lane(_x_lanes(true))
	if lane.is_empty():
		t.check(false, "S2 followers: needs a clear east-seam lane")
		return
	await _try_lane(lane[0], lane[1])
	var base: Vector3 = player.global_position
	await t.physics_frames(2)
	var cc := scene.companion_ctl
	var dr := scene.drone_ctl
	var rv := scene.rover_ctl
	# Stand-in following companion actor (real CompanionController hooks).
	var old_actor := cc.actor
	var fake := CharacterBody3D.new()
	fake.name = "S2FakeCompanion"
	scene.add_child(fake)
	fake.global_position = base + Vector3(-1.5, 0, 0.6)
	cc.actor = fake
	cc._last_pos = fake.global_position
	cc.last_safe = base + Vector3(-1.0, 0, 0)
	# Flying drone (+ its launch point).
	var dr_mode := dr.mode
	var dr_body_pos := dr.body.global_position
	var dr_launch := dr.launch_point
	dr.mode = DroneController.FLYING
	dr.body.global_position = base + Vector3(-3.0, 3.0, 1.0)
	dr.launch_point = base + Vector3(-2.0, 0, 0)
	# Parked rover close by, and its saved (canonical) position.
	state.survey.started = true
	for pid in state.survey.part_ids():
		state.survey.parts[String(pid)] = true
	state.survey.repaired = true
	state.rover.unlocked = true
	var rv_pos_state := state.rover.position
	var rv_body := rv.body.global_position
	var rv_yaw := rv.body.rotation.y
	rv._place(base + Vector3(-5.0, 0, 2.5), 0.0)
	# Hostile near (shifted) and far (left alone).
	var near_e := Node3D.new()
	near_e.name = "S2NearHostile"
	near_e.add_to_group("enemy")
	scene.add_child(near_e)
	near_e.global_position = base + Vector3(-6.0, 0, -2.0)
	var far_e := Node3D.new()
	far_e.name = "S2FarHostile"
	far_e.add_to_group("enemy")
	scene.add_child(far_e)
	far_e.global_position = Vector3(0, 0, 0)
	# Frontier wildlife in the two seam columns (must move exactly once, with the chunk image).
	var wild_before := {}
	for k in scene.frontier_ctl.resident:
		var c := FrontierController._key_to_chunk(String(k))
		if absi(c.x) != m:
			continue
		for cr: Dictionary in scene.frontier_ctl.resident[k].creatures:
			if is_instance_valid(cr.node):
				wild_before[cr.node] = (cr.node as Node3D).global_position
	var cam_before := scene.camera_rig.global_position
	var safe_before: Vector3 = scene.last_safe_position
	# The explorer is now just past the east edge: the next wrap tick carries everything across.
	var crossed := Vector3(WorldWrap.MAX_X + 0.3, base.y, base.z)
	player.global_position = crossed
	var fake_before := fake.global_position
	var drone_before := dr.body.global_position
	var rover_before := rv.body.global_position
	var near_before := near_e.global_position
	var shift: Vector3 = scene.wrap_ctl.tick()
	t.check(shift == Vector3(-W, 0, 0), "S2 followers: wrap tick returns the lattice shift", str(shift))
	t.check(player.global_position.distance_to(crossed + shift) < 1e-3 and WorldWrap.is_canonical(player.global_position), "S2 followers: explorer wrapped to canonical")
	t.check((scene.camera_rig.global_position - cam_before).distance_to(shift) < 0.002, "S2 followers: camera moved by the same delta")
	t.check(fake.global_position.distance_to(fake_before + shift) < 1e-3 and cc._last_pos.distance_to(fake_before + shift) < 1e-3
		and cc.last_safe.distance_to(base + Vector3(-1.0, 0, 0) + shift) < 1e-3, "S2 followers: following companion (+ its tracked points) crossed with the explorer")
	t.check(dr.body.global_position.distance_to(drone_before + shift) < 1e-3 and dr.launch_point.distance_to(base + Vector3(-2.0, 0, 0) + shift) < 1e-3,
		"S2 followers: flying drone and its launch point crossed (range check unchanged)")
	t.check(rv.body.global_position.distance_to(rover_before + shift) < 1e-3 and state.rover.position == rv_pos_state,
		"S2 followers: parked rover nearby is shown on our side; its saved position is untouched")
	t.check(near_e.global_position.distance_to(near_before + shift) < 1e-3 and far_e.global_position == Vector3.ZERO,
		"S2 followers: nearby hostile crossed, far hostile untouched")
	t.check(scene.last_safe_position.distance_to(safe_before + shift) < 1e-3, "S2 followers: last safe position travels with the explorer")
	var wild_ok := true
	for n in wild_before:
		if is_instance_valid(n):
			wild_ok = wild_ok and ((n as Node3D).global_position - (wild_before[n] as Vector3)).distance_to(shift) < 1e-3
	t.check(wild_ok, "S2 followers: Frontier wildlife at the seam moved exactly once with its chunk image (%d animals)" % wild_before.size())
	t.check(_ground_under(player.global_position) and _ground_under(fake.global_position),
		"S2 followers: floor exists under the explorer and the follower in the same frame")
	# Restore.
	cc.actor = old_actor
	fake.queue_free()
	near_e.queue_free()
	far_e.queue_free()
	dr.mode = dr_mode
	dr.body.global_position = dr_body_pos
	dr.launch_point = dr_launch
	rv._place(rv_body, rv_yaw)
	state.rover.position = rv_pos_state
	await t.physics_frames(3)


func _test_rover_drive_across() -> void:
	var rv := scene.rover_ctl
	state.survey.started = true
	for pid in state.survey.part_ids():
		state.survey.parts[String(pid)] = true
	state.survey.repaired = true
	state.rover.unlocked = true
	var cands: Array = []
	for l in _x_lanes(true):
		var z: float = (l[0] as Vector3).z
		cands.append([Vector3(WorldWrap.MAX_X - 9.0, 0, z), Vector3(WorldWrap.MAX_X + 9.0, 0, z)])
	var lane := await _find_lane(cands, 1.05)
	t.check(not lane.is_empty(), "S2 rover: found a clear lane for the rover across the east seam")
	if lane.is_empty():
		return
	var start: Vector3 = lane[0]
	player.reset_to(start + Vector3(0, 0, 2.6))
	rv._place(start, PI * 0.5)   # nose +X
	scene.frontier_ctl.ensure_floor_for(start)
	await t.physics_frames(4)
	rv.board()
	await t.physics_frames(2)
	t.check(rv.driving and scene.wrap_ctl.anchor() == rv.body, "S2 rover: driving makes the rover the wrap anchor")
	var wraps0: int = scene.wrap_ctl.wraps
	var shift := Vector3.ZERO
	var cam_d := Vector3.ZERO
	var max_track := 0.0
	var min_y := 0.0
	var max_cam_jump := 0.0
	var prev_rel := scene.camera_rig.global_position - rv.body.global_position
	player.sim_move = Vector2(0, -1)
	var after := -1
	for _i in 300:
		var w0: int = scene.wrap_ctl.wraps
		await t.physics_frame
		if scene.wrap_ctl.wraps != w0:
			shift = scene.wrap_ctl.last_shift
			cam_d = scene.wrap_ctl.last_camera_delta
			after = 12
		max_track = maxf(max_track, player.global_position.distance_to(rv.body.global_position))
		min_y = minf(min_y, rv.body.global_position.y)
		var rel := scene.camera_rig.global_position - rv.body.global_position
		max_cam_jump = maxf(max_cam_jump, (rel - prev_rel).length())
		prev_rel = rel
		if after >= 0:
			after -= 1
			if after <= 0:
				break
	player.sim_move = Vector2.ZERO
	t.check(scene.wrap_ctl.wraps > wraps0 and shift == Vector3(-W, 0, 0), "S2 rover: driven across the east seam with one lattice shift",
		"wraps=%d shift=%s last_block=%s" % [scene.wrap_ctl.wraps - wraps0, str(shift), rv.last_block])
	t.check(cam_d.distance_to(shift) < 0.002 and max_cam_jump < 1.0, "S2 rover: camera on the rover moved by the same delta, no whip", "jump=%.3f" % max_cam_jump)
	t.check(max_track < 0.05 and min_y > -0.3 and WorldWrap.is_canonical(rv.body.global_position), "S2 rover: explorer stays on the seat, rover grounded and canonical",
		"track=%.3f min_y=%.3f pos=%s" % [max_track, min_y, str(rv.body.global_position)])
	for _i in 120:
		if absf(rv.speed) < 0.3:
			break
		player.sim_move = Vector2(0, 1) if rv.speed > 0.6 else Vector2.ZERO
		await t.physics_frame
	player.sim_move = Vector2.ZERO
	rv.speed = 0.0
	await t.physics_frames(2)
	rv.sync_into_state()
	t.check(WorldWrap.is_canonical(state.rover.position) and state.rover.position.x < WorldWrap.MIN_X + 20.0,
		"S2 rover: the rover's saved position is canonical (west edge)", str(state.rover.position))
	if not rv.try_exit():
		rv._dismount(rv.body.global_position + Vector3(0, 0, 2.4))
	await t.physics_frames(2)
	scene.camera_rig.snap_to_target()


# --- 5. Bounded rooms ---------------------------------------------------------------------------

func _test_bounded_rooms_not_wrapped() -> void:
	var wc := scene.wrap_ctl
	var outside := Vector3(WorldWrap.MAX_X + 5.0, 0.0, 5.0)
	# Ship interior.
	player.reset_to(scene.clone_bay.global_position)
	await t.physics_frames(2)
	t.check(scene.interior.on_ship(player.global_position) and not wc.surface_active(), "S2 rooms: ship interior never wraps")
	# Caves / underground layers (Mistfall Grotto is on L-1) / dungeon: flags checked synchronously.
	var keep := player.global_position
	var wraps0: int = wc.wraps
	state.cave.in_cave = true
	player.global_position = outside
	var s1 := wc.tick()
	t.check(s1 == Vector3.ZERO and player.global_position == outside and not wc.surface_active(), "S2 rooms: cave positions never wrap")
	t.check(ForestLanding.canonical_surface_point(outside, state) == outside, "S2 rooms: cave checkpoint saved raw (not folded)")
	state.cave.in_cave = false
	var all_ok := true
	for layer in ["underground_l1", "underground_l2", "underground_l3", "underground_l4", "underground_l5"]:
		state.ug.current_layer = layer
		player.global_position = outside
		all_ok = all_ok and wc.tick() == Vector3.ZERO and player.global_position == outside and not wc.surface_active() \
			and ForestLanding.canonical_surface_point(outside, state) == outside
	state.ug.current_layer = "surface"
	t.check(all_ok, "S2 rooms: underground L-1..L-5 (incl. Mistfall Grotto) never wrap")
	var inside_before := String(state.dungeons.inside)
	state.dungeons.inside = "s2_probe"
	player.global_position = outside
	t.check(wc.tick() == Vector3.ZERO and not wc.surface_active() and player.global_position == outside
		and ForestLanding.canonical_surface_point(outside, state) == outside, "S2 rooms: dungeons never wrap")
	state.dungeons.inside = inside_before
	state.planet_id = Phase2BState.MOON
	player.global_position = Vector3(WorldWrap.MAX_X + 5.0, 0.0, 5.0)
	t.check(wc.tick() == Vector3.ZERO and ForestLanding.canonical_surface_point(player.global_position, state) == player.global_position,
		"S2 rooms: the Spore moon never wraps")
	state.planet_id = Phase2BState.HOME
	t.check(wc.wraps == wraps0, "S2 rooms: no wrap happened in any bounded room")
	player.reset_to(keep)
	scene.camera_rig.snap_to_target()
	await t.physics_frames(2)


# --- 6. HUD -------------------------------------------------------------------------------------

func _test_minimap_and_guidance() -> void:
	var mm: MinimapWidget = scene.hud.minimap
	var keep_layer := mm.layer_name
	mm.layer_name = ""
	mm.update_radar(Vector3(WorldWrap.MIN_X + 1.0, 0, 5.0), Vector3.RIGHT, null, null, null, null, null, null, true)
	var c := mm._to_px(Vector2(WorldWrap.MIN_X + 1.0, 5.0))
	var px := mm._to_px(Vector2(WorldWrap.MAX_X - 1.0, 5.0))
	t.check(mm.wraps_here() and absf((px.x - c.x) - (-2.0 * MinimapWidget.PX_PER_METER)) < 0.01 and absf(px.y - c.y) < 0.01,
		"S2 HUD: minimap draws a point across the seam 2 m to the west (shortest way)", "%s vs %s" % [str(px), str(c)])
	var r := mm._clip_rect_px(FrontierState.chunk_rect(FrontierState.MAX_COORD, 0), Rect2(c - Vector2(200, 200), Vector2(400, 400)))
	t.check(r.size.x > 0.0 and r.end.x <= c.x + 0.01, "S2 HUD: chunk +64 is drawn just west of an explorer on chunk -64")
	# Sprint 12A (changed assertion): the Frontier zone line names the macro biome ("Crater Plains (64,0) · Gate ...").
	var zl: String = mm._resolve_zone(Vector2(WorldWrap.MAX_X - 1.0, 5.0))
	t.check(zl.contains("(64,0)") and zl.contains("Gate") and zl.begins_with(BiomeMapS12.display_name(BiomeMapS12.chunk_biome(64, 0, mm.world_seed))),
		"S2 HUD: zone line on the far edge names the Frontier biome and chunk", zl)
	mm.layer_name = "underground_l1"
	t.check(not mm.wraps_here(), "S2 HUD: minimap does not wrap underground")
	mm.layer_name = keep_layer
	var e := state.exp4t
	var res := e.add_waypoint("S2 seam", Vector3(WorldWrap.MAX_X - 2.0, 0, 5.0))
	if bool(res.get("ok", false)):
		var prev := e.active_waypoint
		e.set_active(String(res.id))
		var g := e.active_guidance(Vector3(WorldWrap.MIN_X + 3.0, 0, 5.0))
		t.check(absf(float(g.distance) - 5.0) < 0.05 and absf(float(g.bearing) - 270.0) < 0.5,
			"S2 HUD: waypoint guidance uses the shortest way round the planet (5 m west)", str(g))
		e.remove_waypoint(String(res.id))
		e.active_waypoint = prev if e.waypoint(prev).size() > 0 else ""
	else:
		t.check(false, "S2 HUD: could add a test waypoint", str(res))


# --- 7. Saves ----------------------------------------------------------------------------------

func _test_save_reload_near_seam() -> void:
	var lane := await _find_lane(_x_lanes(true))
	if lane.is_empty():
		t.check(false, "S2 save: needs a clear east-seam lane")
		return
	await _try_lane(lane[0], lane[1])
	await t.physics_frames(6)
	var saved_pos := player.global_position
	t.check(scene.save_game(), "S2 save: saved standing 3.5 m from the east seam")
	t.check(WorldWrap.is_canonical(state.checkpoint_position) and state.checkpoint_position.distance_to(saved_pos) < 0.6, "S2 save: checkpoint is canonical", str(state.checkpoint_position))
	scene.load_game()
	await t.physics_frames(12)
	state = scene.state
	var m := FrontierState.MAX_COORD
	var img_k := FrontierState.chunk_key(-m, FrontierState.world_to_chunk(saved_pos).y)
	t.check(player.global_position.distance_to(saved_pos) < 0.6 and player.is_on_floor() and player.global_position.y > -0.15,
		"S2 save: reload restores the exact spot near the seam, grounded", "%s vs %s" % [str(player.global_position), str(saved_pos)])
	t.check(scene.frontier_ctl.resident.has(img_k) and (scene.frontier_ctl.resident[img_k].offset as Vector3) == Vector3(W, 0, 0),
		"S2 save: after reload the far side is streamed beyond the seam again")
	# Walk across after the reload, save on the west side, reload.
	var r := await _walk_across(Vector3.RIGHT, 1)
	t.check(int(r.wraps) == 1 and (r.end as Vector3).x < WorldWrap.MIN_X + 6.0, "S2 save: walked across after reload", str(r.end))
	await t.physics_frames(4)
	var west_pos := player.global_position
	t.check(scene.save_game(), "S2 save: saved just past the seam on the west edge", "locked=%s down=%s err=%s" % [scene.save_locked, player.is_down, scene.saver.last_error])
	var data: Dictionary = SaveService.new(SAVE).read().data
	var cp: Array = data.get("checkpoint_position", []) if data.get("checkpoint_position", []) is Array else []
	t.check(WorldWrap.is_canonical(state.checkpoint_position), "S2 save: written checkpoint is canonical (west edge)", str(state.checkpoint_position))
	t.check(cp.size() == 3 and float(cp[0]) >= WorldWrap.MIN_X and float(cp[0]) < WorldWrap.MIN_X + 8.0, "S2 save: SaveV3 file stores the wrapped x", str(cp))
	scene.load_game()
	await t.physics_frames(12)
	state = scene.state
	t.check(player.global_position.distance_to(west_pos) < 0.6 and player.is_on_floor(), "S2 save: reload on the west edge restores the wrapped coordinates",
		"%s vs %s" % [str(player.global_position), str(west_pos)])
	t.check(int(state.frontier.world_seed) > 0 and state.frontier.discovered.has(FrontierState.chunk_key(-m, FrontierState.world_to_chunk(west_pos).y))
		and state.frontier.discovered.has(FrontierState.chunk_key(m, FrontierState.world_to_chunk(west_pos).y)),
		"S2 save: world state (seed + both seam chunks discovered) restored")
	# A raw (non-canonical) overworld spot is folded before it is written.
	var raw := Vector3(WorldWrap.MAX_X + 1.25, 0.0, 5.0)
	t.check(ForestLanding.canonical_surface_point(raw, state).distance_to(Vector3(WorldWrap.MIN_X + 1.25, 0.0, 5.0)) < 1e-3,
		"S2 save: an overworld point past the seam is saved as its canonical twin")


func _test_old_saves_unchanged() -> void:
	for path in ["res://tests/fixtures/saves/save_v1_from_1b.json", "res://tests/fixtures/saves/save_v2_from_2a.json",
			"res://tests/fixtures/saves/save_v3_from_2b.json"]:
		var tmp := "user://test_saves/s2_fixture.json"
		var f := FileAccess.open(tmp, FileAccess.WRITE)
		f.store_string(FileAccess.get_file_as_string(path))
		f.close()
		var s := GameState1B.new()
		var svc := SaveService.new(tmp)
		var st := svc.load_into(s)
		var cp := s.checkpoint_position
		t.check(st == SaveService.Status.OK and WorldWrap.is_canonical(cp) and ForestLanding.canonical_surface_point(cp, s) == cp
			and WorldWrap.is_canonical(s.rover.position),
			"S2 old saves: %s loads and its positions are already canonical (unchanged)" % path.get_file(), svc.last_error)
		svc.delete_save()
