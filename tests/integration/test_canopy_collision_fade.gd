extends "res://tests/integration/test_forest_landing.gd"
## Canopy B collision + fade fix on forest_landing.tscn.
## P1-1: solid props that had no body (camp tent / campfire, giant roots, basalt rocks, ship workbench) block the explorer through a Layer-1
## ground-footprint cylinder (never the canopy); lane-edge art stays walk-through; the Rover lane, ship ramp, E points and key places stay clear.
## P1-2: tall props switch on the existing ForestProp occlude_fade; the fade is visual only (bodies stay solid, rays still hit).


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	_table()
	await _boot()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	await _solid_props_have_bodies()
	await _make_arena()
	# Sprint 12B: the synthetic arena (-90, -60) now lies in the Shallow Sea. It is the test's own dry floor, so the explorer
	# walks there (no swim) and the S3 shore-water E point (which follows the explorer along any shore) is parked: an E point
	# within r + 0.55 m would prune the footprints this suite measures.
	var water_check: Callable = player.frontier_water_check
	player.frontier_water_check = func(_p: Vector3) -> bool: return false
	scene.farm_ctl._shore_left = 1.0e9
	scene.farm_ctl.water_node.global_position = Vector3(0.0, -500.0, 0.0)
	await _footprint_shape()
	await _cannot_walk_through()
	_clutter_is_walkthrough()
	_tall_props_have_fade()
	await _fade_behind_and_restore()
	await _fade_is_visual_only()
	player.frontier_water_check = water_check
	scene.farm_ctl._shore_left = 0.0
	_layers_untouched()
	await _path_clearance()
	await _lanes_and_e_points()
	await _chunk_lanes()
	scene.queue_free()
	await t.process_frame


# --- data table (no scene) ------------------------------------------------------------------------------------------------------------

func _table() -> void:
	for f in ["rock_basalt_tall.png", "rock_basalt_low.png", "camp_dome_tent.png", "camp_campfire.png", "giant_root.png"]:
		var c := SolidFootprint.classify(f)
		t.check(String(c.kind) == "solid" and float(c.r) >= 0.30 and float(c.r) <= 0.80 and float(c.h) >= 1.0, "%s is SOLID with a footprint-sized radius (r=%.2f m)" % [f, c.r])
	for f in ["plant_fibers.png", "pond_lily_glow.png", "wetland_reed_glow.png", "food_stalk.png", "prop_glow_mushrooms.png", "marker_lamp.png", "nest_vines.png", "spore_veil.png"]:
		t.check(String(SolidFootprint.classify(f).kind) == "clutter", "%s is walk-through CLUTTER" % f)
	for f in ["tree_crescent_a.png", "camp_dome_tent.png", "giant_root.png", "drop_crate.png", "nest_vines.png", "spore_veil.png", "spore_vent.png", "ship_battery_station.png"]:
		t.check(SolidFootprint.is_occluder(f), "%s may hide the explorer (fade list)" % f)
	t.check(not SolidFootprint.is_occluder("plant_fibers.png") and not SolidFootprint.is_occluder("rock_basalt_low.png"), "ground plants and low rocks never fade")
	var b := SolidFootprint.make_body("X", 0.4, 2.0)
	t.check(b.collision_layer == 1 and b.collision_mask == 0, "footprint bodies are Layer 1 / mask 0 (World only)")
	var cs := b.get_node("CollisionShape3D") as CollisionShape3D
	t.check(cs.shape is CylinderShape3D and absf(cs.position.y - cs.shape.height * 0.5) < 0.001, "footprint cylinder stands on the floor (base at y 0)")
	b.free()


# --- helpers -------------------------------------------------------------------------------------------------------------------------

func _tex_file(fp: ForestProp) -> String:
	return fp.custom_texture.resource_path.get_file() if fp.custom_texture else fp.asset_key.get_file()


func _props(prefix: String) -> Array:
	var out: Array = []
	for p in scene.find_children("*", "ForestProp", true, false):
		var fp := p as ForestProp
		if _tex_file(fp).begins_with(prefix):
			out.append(fp)
	return out


func _hit_layer1(pos: Vector3, r := 0.12) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = r
	q.shape = sh
	q.collision_mask = 1
	q.transform = Transform3D(Basis.IDENTITY, pos)
	return not scene.get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty()


func _solid_props_have_bodies() -> void:
	for prefix in ["tree_crescent", "camp_dome_tent", "camp_campfire", "giant_root", "rock_basalt_tall", "rock_basalt_low"]:
		var props := _props(prefix)
		t.check(not props.is_empty(), "%s: the scene has props to audit (%d)" % [prefix, props.size()])
		var missing: PackedStringArray = []
		var audited := 0
		var exempt := 0
		for fp in props:
			# Sprint 11: the painted camp tent is retired (hidden, no collider): the walk-in CampHomeS11 replaced it.
			if (fp as ForestProp).walk_through or fp.has_meta("footprint_pruned") or fp.has_meta("retired_s11"):
				exempt += 1
				continue   # lane-edge boulders are walk-through on purpose; a footprint crowding an E point is pruned
			audited += 1
			if not _hit_layer1(fp.global_position + Vector3(0, 0.5, 0)):
				missing.append("%s@(%.1f,%.1f)" % [fp.name, fp.global_position.x, fp.global_position.z])
		t.check(missing.is_empty(), "%s: all %d audited props (%d exempt as lane / E-point art) have a Layer-1 body at the base (missing: %s)" % [prefix, audited, exempt, str(missing)])
	# The ship deck workbench stays walk-through: it sits on the straight line from the saved on-ship checkpoint to the ramp.
	var bench := _props("ship_workbench")
	t.check(bench.size() == 1 and String(SolidFootprint.classify("ship_workbench.png").kind) == "clutter" and bench[0].get_node_or_null("SolidFootprint") == null and not _hit_layer1(bench[0].global_position + Vector3(0, 0.5, 0), 0.1),
		"the ship workbench stays walk-through (ship -> ramp corridor guard)")
	# Sprint 11 (changed assertion): the painted tent gave way to the walk-in camp home; its wall is the Layer-1 body now.
	var home_wall := HomeControllerS11.CENTER + Vector3(HomeControllerS11.R_OUT - 0.09, 0.5, 0.0)
	t.check(not _props("camp_dome_tent").is_empty() and _props("camp_dome_tent")[0].has_meta("retired_s11") and _hit_layer1(home_wall),
		"the retired camp tent's place is taken by the walk-in home, whose wall blocks (Layer-1 body)")
	t.check(not _props("camp_campfire").is_empty() and _hit_layer1(_props("camp_campfire")[0].global_position + Vector3(0, 0.5, 0)), "the campfire blocks (Layer-1 body)")
	var roots := _props("giant_root")
	var rooted := 0
	for fp in roots:
		rooted += 1 if _hit_layer1(fp.global_position + Vector3(0, 0.5, 0)) else 0
	t.check(roots.size() == 4 and rooted == 4, "all 4 giant roots block (%d of %d)" % [rooted, roots.size()])
	# Spore crystal: the ore point carries its own Layer-1 `Body` (zone is switched on by travel), the sprite never gets a second one.
	var spore_ok := 0
	var spore_n := 0
	for fp in _props("spore_crystal"):
		spore_n += 1
		var ore: Node = fp.get_parent()
		var body := ore.get_node_or_null("Body") as StaticBody3D
		if body != null and body.collision_layer == 1 and fp.get_node_or_null("SolidFootprint") == null:
			spore_ok += 1
	t.check(spore_n == 3 and spore_ok == 3, "spore crystals: each ore point has exactly one Layer-1 body (%d of %d)" % [spore_ok, spore_n])
	# Lane-edge art the generator marks walk_through must own no body.
	var wt := 0
	var wt_bodies := 0
	for p in scene.find_children("*", "ForestProp", true, false):
		var fp := p as ForestProp
		if fp.walk_through:
			wt += 1
			if fp.get_node_or_null("SolidFootprint") != null:
				wt_bodies += 1
	t.check(wt >= 15 and wt_bodies == 0, "%d lane-edge boulders / corner rocks / the rock marker are walk_through and own no body (%d found)" % [wt, wt_bodies])
	for nm in ["Level/Detour/RockMarker", "Level/Decor/ForestEdge/Rock10"]:
		var fp := scene.get_node_or_null(nm) as ForestProp
		t.check(fp != null and fp.walk_through and fp.get_node_or_null("SolidFootprint") == null, "%s stays walk-through on the Rover lane" % nm)


# --- synthetic arena (flat floor far from every authored place) ----------------------------------------------------------------------

const ARENA := Vector2(-90.0, -60.0)
var _claimed: Array[Vector2] = []


func _make_arena() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "ArenaCB"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(60.0, 1.0, 60.0)
	cs.shape = bx
	floor_body.add_child(cs)
	scene.add_child(floor_body)
	floor_body.global_position = Vector3(ARENA.x, -0.5, ARENA.y)
	await t.physics_frames(2)


func _spot() -> Vector3:
	var c := Vector2(ARENA.x - 18.0 + 6.0 * float(_claimed.size()), ARENA.y)
	_claimed.append(c)
	return Vector3(c.x, 0.0, c.y)


## A prop the way the generator makes them: a ForestProp with a painted texture, `height_m` tall on screen.
func _spawn(tex_name: String, height_m: float, at: Vector3) -> ForestProp:
	var fp := ForestProp.new()
	var tex: Texture2D = load("res://assets/sprites/starlit_night/%s.png" % tex_name)
	fp.custom_texture = tex
	fp.smooth_alpha = true
	fp.pixel_size = height_m / float(tex.get_height())
	fp.position = at
	scene.get_node("Level/Decor").add_child(fp)
	await t.physics_frames(3)
	return fp


func _release(fp: ForestProp) -> void:
	_claimed.pop_back()
	fp.free()
	await t.physics_frames(2)


func _go(p: Vector3) -> void:
	player.sim_move = Vector2.ZERO
	player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await t.physics_frames(6)


func _footprint_shape() -> void:
	for pair in [["camp_dome_tent", 1.7], ["giant_root", 1.2], ["rock_basalt_tall", 1.4]]:
		var prefix: String = pair[0]
		var info := SolidFootprint.classify(prefix + ".png")
		var fp := await _spawn(prefix, float(pair[1]), _spot())
		var vis := fp._visual_height()
		var low := fp.global_position + Vector3(0, 0.5, 0)
		var out := fp.global_position + Vector3(float(info.r) + 0.45, vis * 0.7, 0)
		var top := fp.global_position + Vector3(0, float(info.h) + 0.25, 0)
		t.check(_hit_layer1(low, 0.1), "%s: the footprint holds the base" % prefix)
		t.check(not _hit_layer1(top, 0.1), "%s: the body stops at %.1f m, nothing above it" % [prefix, float(info.h)])
		if prefix == "camp_dome_tent":
			t.check(not _hit_layer1(out, 0.2), "tent: no collider out in the roof (%.1f m up beside the footprint, sprite %.1f m tall)" % [vis * 0.7, vis])
		var body := fp.get_node_or_null("SolidFootprint") as StaticBody3D
		t.check(body != null and body.collision_layer == 1 and body.collision_mask == 0, "%s: footprint body is Layer 1 / mask 0" % prefix)
		if body != null:
			var cyl := (body.get_node("CollisionShape3D") as CollisionShape3D).shape as CylinderShape3D
			t.check(cyl.radius <= 0.85 and cyl.height <= 1.5, "%s: radius %.2f m, height %.1f m (ground footprint, not the crown)" % [prefix, cyl.radius, cyl.height])
		await _release(fp)


func _walk_into(target: Vector3, from_dir: Vector3, frames := 140) -> float:
	## Walk the explorer at `target` from 2.6 m away, re-aiming every physics frame (the stick is camera-relative); returns the closest
	## horizontal approach, so an unobstructed spot is reached (~0 m) and a solid footprint stops the explorer at its edge.
	var start := target + from_dir.normalized() * 2.6
	await _go(start)
	var best := 99.0
	var cam := scene.camera_rig.camera
	var right := cam.global_basis.x
	right.y = 0.0
	right = right.normalized()
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	for _i in frames:
		var dir := target - player.global_position
		dir.y = 0.0
		var dist := dir.length()
		best = minf(best, dist)
		if dist < 0.05:
			break
		dir = dir / dist
		player.sim_move = Vector2(dir.dot(right), -dir.dot(fwd))
		await t.physics_frame
	player.sim_move = Vector2.ZERO
	return best


func _cannot_walk_through() -> void:
	for pair in [["rock_basalt_tall", 1.4], ["rock_basalt_low", 0.9], ["camp_dome_tent", 1.7], ["giant_root", 1.2], ["camp_campfire", 0.9]]:
		var prefix: String = pair[0]
		var fp := await _spawn(prefix, float(pair[1]), _spot())
		var r := float(SolidFootprint.classify(prefix + ".png").r)
		var best := await _walk_into(fp.global_position, Vector3(1, 0, 0))
		t.check(best >= r - 0.02 and best < 2.0, "%s: the explorer walking straight at it is stopped at the footprint (closest %.2f m, footprint r=%.2f)" % [prefix, best, r])
		await _release(fp)
	# A walk_through prop of the same art does NOT stop the explorer.
	var wt := ForestProp.new()
	wt.custom_texture = load("res://assets/sprites/starlit_night/rock_basalt_tall.png")
	wt.pixel_size = 1.4 / float((wt.custom_texture as Texture2D).get_height())
	wt.walk_through = true
	wt.position = _spot()
	scene.get_node("Level/Decor").add_child(wt)
	await t.physics_frames(3)
	var best_wt := await _walk_into(wt.global_position, Vector3(1, 0, 0))
	t.check(best_wt < 0.45, "a walk_through rock lets the explorer pass over its spot (closest %.2f m)" % best_wt)
	wt.free()
	_claimed.pop_back()
	await t.physics_frames(2)


func _clutter_is_walkthrough() -> void:
	var bad := 0
	var n := 0
	for p in scene.find_children("*", "ForestProp", true, false):
		var fp := p as ForestProp
		if String(SolidFootprint.classify(_tex_file(fp), fp.asset_key).kind) == "clutter":
			n += 1
			for c in fp.get_children():
				if c is CollisionObject3D:
					bad += 1
	t.check(n > 100 and bad == 0, "%d ground-clutter props (plants / lilies / reeds / vines / spore veils) own NO collision body (%d found)" % [n, bad])


# --- fade (existing ForestProp occlude_fade) -------------------------------------------------------------------------------------------

func _tall_props_have_fade() -> void:
	var missing: PackedStringArray = []
	var tall := 0
	var by_kind := {}
	for p in scene.find_children("*", "ForestProp", true, false):
		var fp := p as ForestProp
		var fn := _tex_file(fp)
		if not SolidFootprint.is_occluder(fn):
			continue
		if fp._visual_height() < SolidFootprint.TALL_VISUAL_M:
			t.check(not fp.occlude_fade or fn.begins_with("tree_giant") or fn.begins_with("crystal_spire"), "%s (%.2f m) is below 1.2 m and does not fade" % [fp.name, fp._visual_height()])
			continue
		tall += 1
		var kind := fn.get_basename().trim_suffix("_glow")
		by_kind[kind] = int(by_kind.get(kind, 0)) + 1
		if not fp.occlude_fade or not fp.is_processing():
			missing.append("%s@(%.1f,%.1f)" % [fp.name, fp.global_position.x, fp.global_position.z])
	t.check(tall > 30 and missing.is_empty(), "%d tall props (>= 1.2 m) have occlude_fade on and processing (missing: %s)" % [tall, str(missing)])
	for kind in ["tree_crescent_a", "tree_crescent_b", "tree_crescent_c", "camp_dome_tent", "giant_root", "nest_vines", "spore_veil", "spore_vent", "drop_crate", "ship_battery_station", "ship_cargo_locker", "ship_clone_bay"]:
		t.check(int(by_kind.get(kind, 0)) >= 1, "fade is on for %s (%d placed)" % [kind, int(by_kind.get(kind, 0))])
	var crescents := int(by_kind.get("tree_crescent_a", 0)) + int(by_kind.get("tree_crescent_b", 0)) + int(by_kind.get("tree_crescent_c", 0))
	t.check(crescents >= 40, "the crescent trees all fade (%d)" % crescents)
	var tent := _props("camp_dome_tent")[0] as ForestProp
	t.check(tent.occlude_half_width < 1.85 and tent.occlude_depth < 3.6, "a smaller prop gets a fade zone sized to its sprite (tent %.2f x %.2f m)" % [tent.occlude_half_width, tent.occlude_depth])


func _behind(fp: ForestProp, dist: float) -> Vector3:
	var cam := scene.camera_rig.camera
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	return fp.global_position + fwd.normalized() * dist


func _settle(fp: ForestProp, seconds: float) -> void:
	for _i in int(seconds / 0.05):
		fp._process(0.05)


func _fade_behind_and_restore() -> void:
	for pair in [["camp_dome_tent", 1.7], ["giant_root", 1.5], ["tree_crescent_a", 2.2], ["nest_vines", 1.5]]:
		var prefix: String = pair[0]
		var fp := await _spawn(prefix, float(pair[1]), _spot())
		t.check(fp.occlude_fade and fp.is_processing(), "%s: spawned like the generator does, the fade is switched on" % prefix)
		await _go(_behind(fp, 1.3))
		_settle(fp, 0.05)
		var mid := fp.current_occlude_alpha()
		t.check(mid < 1.0 and mid > fp.occlude_min_alpha, "%s: the fade is gradual, not a pop (after 50 ms alpha %.2f)" % [prefix, mid])
		_settle(fp, 0.6)
		t.check(absf(fp.current_occlude_alpha() - fp.occlude_min_alpha) < 0.02, "%s: standing BEHIND it fades it to ~0.30 (alpha %.2f)" % [prefix, fp.current_occlude_alpha()])
		t.check(fp.sprite.modulate.a < 0.4, "%s: the sprite carries that alpha (%.2f)" % [prefix, fp.sprite.modulate.a])
		t.check(fp.sprite.alpha_cut != SpriteBase3D.ALPHA_CUT_DISCARD, "%s: a faded sprite is blended, never cut out (so it fades instead of vanishing)" % prefix)
		await _go(fp.global_position + Vector3(4.5, 0, 0))
		_settle(fp, 0.8)
		t.check(fp.current_occlude_alpha() > 0.999 and fp.sprite.modulate.a > 0.999, "%s: stepping into open ground restores alpha 1.0 (%.3f)" % [prefix, fp.current_occlude_alpha()])
		await _go(_behind(fp, -1.6))
		_settle(fp, 0.5)
		t.check(fp.current_occlude_alpha() > 0.999, "%s: standing in FRONT of it does not fade it" % prefix)
		await _release(fp)


func _fade_is_visual_only() -> void:
	var fp := await _spawn("camp_dome_tent", 1.7, _spot())
	await _go(_behind(fp, 1.3))
	_settle(fp, 0.6)
	t.check(fp.current_occlude_alpha() < 0.4, "setup: tent faded")
	var body := fp.get_node_or_null("SolidFootprint") as StaticBody3D
	t.check(body != null and body.collision_layer == 1 and not (body.get_node("CollisionShape3D") as CollisionShape3D).disabled, "the faded tent's Layer-1 body is intact")
	var c := fp.global_position + Vector3(0, 0.6, 0)
	var q := PhysicsRayQueryParameters3D.create(c + Vector3(1.6, 0, 0), c - Vector3(0.1, 0, 0), 1)
	var hit := scene.get_world_3d().direct_space_state.intersect_ray(q)
	t.check(not hit.is_empty() and (hit.collider as Node) == body, "a ray at the FADED tent still hits its solid body (%s)" % str(hit.get("collider")))
	var best := await _walk_into(fp.global_position, Vector3(1, 0, 0))
	t.check(best >= 0.75, "a faded tent still blocks walking (closest %.2f m, r=0.80)" % best)
	await _release(fp)


func _layers_untouched() -> void:
	var odd := 0
	var n := 0
	for b in scene.find_children("*", "StaticBody3D", true, false):
		var sb := b as StaticBody3D
		if sb.name == "SolidFootprint" and not (sb.get_parent() != null and sb.get_parent().has_meta("retired_s11")):
			n += 1
			if sb.collision_layer != 1 or sb.collision_mask != 0:
				odd += 1
	t.check(n >= 10 and odd == 0, "all %d footprint bodies are Layer 1 (World) / mask 0 (%d odd)" % [n, odd])
	t.check(player.collision_layer == 2 and scene.enemy.collision_layer == 4, "Layer 2 = Player and Layer 3 = Enemy unchanged (%d / %d)" % [player.collision_layer, scene.enemy.collision_layer])


# --- path clearance ----------------------------------------------------------------------------------------------------------------

## Ground height under (x, z) from a ray dropped from knee-high (-9 = no floor / inside a wall).
func _ground_at(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1.2, z), Vector3(x, -0.8, z), 1)
	var hit := scene.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
		return -9.0
	return float((hit.position as Vector3).y)


func _free_at(x: float, z: float, shape: Shape3D, gy: float, exclude: Array[RID]) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.exclude = exclude
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, gy + 0.80, z))
	return scene.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


const GX0 := -26.0
const GZ0 := -14.0
const GSTEP := 0.35
const GW := 171
const GH := 114


## 0.35 m occupancy grid for a player-like capsule (r 0.34 + the 0.35 m cell as lane margin); `exclude` drops bodies.
func _grid(exclude: Array[RID]) -> Dictionary:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.55
	var free := PackedByteArray()
	free.resize(GW * GH)
	var gys := PackedFloat32Array()
	gys.resize(GW * GH)
	for iz in GH:
		for ix in GW:
			var gy := _ground_at(GX0 + ix * GSTEP, GZ0 + iz * GSTEP)
			gys[iz * GW + ix] = gy
			free[iz * GW + ix] = 1 if gy > -5.0 and _free_at(GX0 + ix * GSTEP, GZ0 + iz * GSTEP, cap, gy, exclude) else 0
	return {"free": free, "gys": gys}


func _flood(g: Dictionary, from: Vector2) -> PackedByteArray:
	var free: PackedByteArray = g.free
	var gys: PackedFloat32Array = g.gys
	var seen := PackedByteArray()
	seen.resize(GW * GH)
	var start := Vector2i(int((from.x - GX0) / GSTEP), int((from.y - GZ0) / GSTEP))
	var queue: Array[Vector2i] = [start]
	if free[start.y * GW + start.x] == 1:
		seen[start.y * GW + start.x] = 1
	var qi := 0
	while qi < queue.size():
		var c: Vector2i = queue[qi]
		qi += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: Vector2i = c + d
			if nx.x < 0 or nx.y < 0 or nx.x >= GW or nx.y >= GH:
				continue
			var idx := nx.y * GW + nx.x
			if free[idx] == 1 and seen[idx] == 0 and absf(gys[idx] - gys[c.y * GW + c.x]) < 0.4:
				seen[idx] = 1
				queue.append(nx)
	return seen


func _near_seen(seen: PackedByteArray, v: Vector2, cells: int) -> bool:
	var cell := Vector2i(int((v.x - GX0) / GSTEP), int((v.y - GZ0) / GSTEP))
	for dz in range(-cells, cells + 1):
		for dx in range(-cells, cells + 1):
			var cc := Vector2i(cell.x + dx, cell.y + dz)
			if cc.x >= 0 and cc.y >= 0 and cc.x < GW and cc.y < GH and seen[cc.y * GW + cc.x] == 1:
				return true
	return false


func _ring_ok(seen: PackedByteArray, ia: Interactable) -> bool:
	var p := ia.global_position
	for k in 16:
		var ang := TAU * float(k) / 16.0
		var rr := minf(ia.range_m * 0.8, 1.8)
		var ix := int((p.x + cos(ang) * rr - GX0) / GSTEP)
		var iz := int((p.z + sin(ang) * rr - GZ0) / GSTEP)
		if ix >= 0 and iz >= 0 and ix < GW and iz < GH and seen[iz * GW + ix] == 1:
			return true
	return false


func _footprints() -> Array[RID]:
	var out: Array[RID] = []
	for b in scene.find_children("SolidFootprint", "StaticBody3D", true, false):
		out.append((b as StaticBody3D).get_rid())
	return out


## The new footprints must not cut any lane the player had before them: everything reachable on foot from the ship ramp foot without them
## stays reachable with them (key places, every E point's use ring), and the landing yard is one big region.
func _path_clearance() -> void:
	var new_bodies := _footprints()
	t.check(new_bodies.size() >= 10, "the scene carries %d new footprint bodies to audit" % new_bodies.size())
	var with_g := _grid([])
	var base_g := _grid(new_bodies)
	var origin := Vector2(0.0, 12.6)
	var with_seen := _flood(with_g, origin)
	var base_seen := _flood(base_g, origin)
	var n_with := 0
	var n_base := 0
	for i in GW * GH:
		n_with += with_seen[i]
		n_base += base_seen[i]
	t.check(n_with > 2000, "the walkable region round the landing is large and connected (%d cells of %.2f m)" % [n_with, GSTEP])
	t.check(float(n_with) >= 0.97 * float(n_base), "the footprints keep >= 97%% of the walkable ground (%d of %d cells)" % [n_with, n_base])
	var key := {
		"ship ramp foot": Vector2(0.0, 14.5), "ship deck beside the workbench": Vector2(0.0, 13.8), "Beacon / pod yard": Vector2(6.0, 18.5),
		"relay camp": Vector2(14.0, 11.0), "rover bay": Vector2(-3.0, 8.5), "quarry gate": Vector2(26.0, 5.0), "landing ore": Vector2(6.4, 10.5),
		"drone cradle": Vector2(1.6, 9.0), "RETURN RAMP corridor": Vector2(-17.5, 2.0), "river glade bank": Vector2(-16.0, 9.0),
		"glade berry bush": Vector2(-9.6, 10.7), "camp tent door": Vector2(15.65, 7.7),
	}
	for k in key:
		var v: Vector2 = key[k]
		var before := _near_seen(base_seen, v, 3)
		var after := _near_seen(with_seen, v, 3)
		t.check(after or not before, "key place keeps its on-foot lane (>= player diameter + margin): %s (reachable %s -> %s)" % [k, str(before), str(after)])
	for k in ["ship ramp foot", "ship deck beside the workbench", "Beacon / pod yard", "relay camp", "rover bay", "quarry gate", "landing ore", "drone cradle"]:
		t.check(_near_seen(with_seen, key[k], 3), "landing-yard place reachable on foot: %s" % k)
	var cut: PackedStringArray = []
	var checked := 0
	for it in scene.find_children("*", "Interactable", true, false):
		var ia := it as Interactable
		if not ia.is_visible_in_tree() or ia.kind == "" or absf(ia.global_position.y) > 0.6:
			continue
		var p := ia.global_position
		if p.x < GX0 or p.x > GX0 + 59.0 or p.z < GZ0 or p.z > GZ0 + 39.0:
			continue
		if not _ring_ok(base_seen, ia):
			continue   # never reachable on foot from the ship (cliff ledge, water, other floor): not a regression of the footprints
		checked += 1
		if not _ring_ok(with_seen, ia):
			cut.append("%s@(%.1f,%.1f)" % [ia.kind, p.x, p.z])
	t.check(checked > 8 and cut.is_empty(), "%d reachable E points keep a free approach inside their use range (cut off: %s)" % [checked, str(cut)])


## Explicit guards: the 1.6 m Rover lane (ForkBand z ~4.7, x -3.5..27), the ship-to-ramp corridor and every E point.
func _lanes_and_e_points() -> void:
	var worst := 99.0
	var near_lane: PackedStringArray = []
	for b in scene.find_children("SolidFootprint", "StaticBody3D", true, false):
		var bp := (b as StaticBody3D).global_position
		var r := float(((b.get_node("CollisionShape3D") as CollisionShape3D).shape as CylinderShape3D).radius)
		if bp.x < -3.5 or bp.x > 27.0:
			continue
		var gap := absf(bp.z - 4.7) - r - 0.8
		worst = minf(worst, gap)
		if gap < 0.0:
			near_lane.append("%s@(%.1f,%.1f)" % [b.get_parent().name, bp.x, bp.z])
	t.check(near_lane.is_empty(), "no footprint inside the 1.6 m Rover lane (ForkBand z 4.7, x -3.5..27); worst clearance %.2f m (%s)" % [worst, str(near_lane)])
	# Rover-sized cylinder sweep along the lane with the footprints present: free everywhere it was free without them.
	var rover := CylinderShape3D.new()
	rover.radius = 0.8
	rover.height = 1.0
	var new_bodies := _footprints()
	var blocked := 0
	var swept := 0
	for ix in range(0, 87):
		var x := -3.0 + float(ix) * 0.35
		var gy := _ground_at(x, 4.7)
		if gy < -5.0:
			continue
		swept += 1
		if _free_at(x, 4.7, rover, gy, new_bodies) and not _free_at(x, 4.7, rover, gy, []):
			blocked += 1
	t.check(swept > 60 and blocked == 0, "a Rover-wide cylinder sweeps the lane: %d of %d steps newly blocked" % [blocked, swept])
	# Ship ramp corridor: a player capsule walks (0, 9.5) -> (0, 15.5) with every step free.
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.55
	var stuck := 0
	for iz in range(0, 18):
		var z := 9.5 + float(iz) * 0.35
		var gy := _ground_at(0.0, z)
		if gy > -5.0 and not _free_at(0.0, z, cap, gy, []):
			stuck += 1
	t.check(stuck == 0, "the ship ramp / deck centre line is free for the explorer (%d blocked steps)" % stuck)
	# E points: no footprint sits closer than its radius + 0.55 m to a visible Interactable.
	var crowd: PackedStringArray = []
	for b in scene.find_children("SolidFootprint", "StaticBody3D", true, false):
		var bp := (b as StaticBody3D).global_position
		var r := float(((b.get_node("CollisionShape3D") as CollisionShape3D).shape as CylinderShape3D).radius)
		for n in scene.get_tree().get_nodes_in_group("interactables"):
			var ia := n as Node3D
			if ia == null or not ia.is_visible_in_tree() or absf(ia.global_position.y - bp.y) > 1.2:
				continue
			if Vector2(bp.x, bp.z).distance_to(Vector2(ia.global_position.x, ia.global_position.z)) < r + SolidFootprint.E_POINT_CLEARANCE_M - 0.01:
				crowd.append("%s~%s" % [b.get_parent().name, ia.name])
	t.check(crowd.is_empty(), "no footprint crowds an E point's approach (%s)" % str(crowd))


## Streamed lane chunks (survey ridge + RETURN RAMP, river glade, quarry road / pit, lookout) get no footprint on a lane; the quarry hollow only
## on its ridge crown, never in the pit gap (x 32.5..35.5) or the hollow floor (z > -11).
func _chunk_lanes() -> void:
	var total := 0
	for f in ["survey_ramp", "survey_south", "survey_north", "river_east", "river_west", "quarry_road", "quarry_pit", "lookout_deck", "lookout_foot", "quarry_hollow"]:
		var n: Node = (load("res://scenes/world/%s.tscn" % f) as PackedScene).instantiate()
		scene.add_child(n)
		await t.physics_frames(2)
		var bad := 0
		var count := 0
		for b in n.find_children("SolidFootprint", "StaticBody3D", true, false):
			count += 1
			var p := (b as StaticBody3D).global_position
			if f != "quarry_hollow" or p.z > -11.0:
				bad += 1
		total += count
		t.check(bad == 0, "%s: %d footprint bodies, none on a lane (ramp / glade / quarry road / pit gap / hollow floor)" % [f, count])
		n.free()
	await t.physics_frames(2)
	# The Crystal Highlands boulder sits on the Guardian's firing line from the south entrance: walk-through, so shots are not blocked by a footprint.
	var ch: Node = (load("res://scenes/world/crystal_highlands.tscn") as PackedScene).instantiate()
	scene.add_child(ch)
	await t.physics_frames(2)
	var hp16 := ch.get_node_or_null("HighlandProp16") as ForestProp
	t.check(hp16 != null and hp16.walk_through and hp16.get_node_or_null("SolidFootprint") == null, "Crystal Highlands: the boulder on the Guardian's firing line stays walk-through")
	ch.free()
	await t.physics_frames(2)
