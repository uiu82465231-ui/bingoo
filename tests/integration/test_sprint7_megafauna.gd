extends "res://tests/integration/test_forest_landing.gd"
## Sprint 7 Integration Suite: Colossal 3D Alien Megafauna.
##   1. MegafaunaMeshS7: Canopy Titan >= 8 m tall, Sky Leviathan >= 11 m wingspan, Basalt Behemoth >= 5 m tall (all > 2.8x the
##      1.8 m explorer), non-empty parts, grounded feet in the rest pose.
##   2. CreatureRegistry lists them as megafauna (size metadata), not as companion species.
##   3. MegafaunaBrainS7: peaceful vs provoked Titan (pods, stomp, calm down), Behemoth aggro across the WorldWrap seam, telegraphed
##      ground-slam shockwave and charge lunge, ship / modal / AI-off immunity (wind-ups fizzle), leash, defeat drops.
##   4. Territories: never within 35 m of the landing / ship / SafeSpawn core, the Frontier Gate, caves, settlements or dungeon gates;
##      one body per species, at most 3 active, own group (never "enemy" / "wildlife"), modal freeze, weapon damage and drops.

const S7_SAVE := "user://test_saves/sprint7_megafauna.json"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	_test_meshes()
	_test_registry()
	_test_titan_brain()
	_test_behemoth_brain()
	_test_sky()
	_test_drops()
	_test_territories()
	await _boot()
	scene.autosave = false
	scene.save_path = S7_SAVE
	scene.saver = SaveService.new(S7_SAVE)
	scene.state.exp4q.skip_opening()
	scene.state.frontier.ensure_seed()
	await _test_scene()
	scene.queue_free()
	await t.process_frame
	SaveService.new(S7_SAVE).delete_save()


# --- 1. meshes --------------------------------------------------------------------------------------------------------

func _test_meshes() -> void:
	var player_h := MegafaunaS7.PLAYER_HEIGHT_M
	for sid in MegafaunaS7.ids():
		for e in MegafaunaMeshS7.layout(sid):
			var m: ArrayMesh = e.mesh
			var verts := 0
			for i in m.get_surface_count():
				verts += (m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			t.check(m.get_surface_count() >= 1 and verts >= 24, "S7 mesh %s/%s: non-empty 3D part (%d vertices)" % [sid, String(e.role), verts])
	var titan := MegafaunaMeshS7.assembled_aabb("canopy_titan")
	t.check(titan.end.y >= 8.0, "S7 mesh: Canopy Titan stands %.2f m tall (>= 8.0, %.1fx the explorer)" % [titan.end.y, titan.end.y / player_h])
	t.check(titan.size.z >= 11.0, "S7 mesh: Canopy Titan is %.2f m long" % titan.size.z)
	t.check(titan.position.y <= 0.0 and titan.position.y >= -0.4, "S7 mesh: Canopy Titan's feet are grounded (bottom %.2f)" % titan.position.y)
	var sky := MegafaunaMeshS7.assembled_aabb("sky_leviathan")
	t.check(sky.size.x >= 11.0, "S7 mesh: Sky Leviathan wingspan %.2f m (>= 11.0)" % sky.size.x)
	t.check(sky.size.z >= 9.0, "S7 mesh: Sky Leviathan is %.2f m long" % sky.size.z)
	var beh := MegafaunaMeshS7.assembled_aabb("basalt_behemoth")
	t.check(beh.end.y >= 5.0, "S7 mesh: Basalt Behemoth stands %.2f m tall (>= 5.0)" % beh.end.y)
	t.check(beh.size.z >= 7.0, "S7 mesh: Basalt Behemoth is %.2f m long" % beh.size.z)
	t.check(beh.position.y <= 0.0 and beh.position.y >= -0.4, "S7 mesh: Basalt Behemoth's feet are grounded (bottom %.2f)" % beh.position.y)
	for pair in [["canopy_titan", titan.end.y], ["sky_leviathan", sky.size.x], ["basalt_behemoth", beh.end.y]]:
		t.check(float(pair[1]) > 2.8 * player_h, "S7 mesh: %s is unmistakably larger than the explorer (%.2f m > %.2f m)" % [String(pair[0]), float(pair[1]), 2.8 * player_h])
	t.check(MegafaunaMeshS7.part("titan_leg") == MegafaunaMeshS7.part("titan_leg"), "S7 mesh: parts are cached and shared")


func _test_registry() -> void:
	var reg := CreatureRegistry.load_default()
	t.check(reg.megafauna_ids().size() == 3, "S7 registry: three megafauna species")
	for sid in reg.megafauna_ids():
		var d := reg.megafauna(sid)
		t.check(String(d.get("category", "")) == "megafauna" and float(d.get("scale_vs_player", 0.0)) > 2.8, "S7 registry: %s is categorized megafauna (%.1fx the explorer)" % [sid, float(d.get("scale_vs_player", 0.0))])
		t.check(reg.is_known(sid) and not reg.species_ids().has(sid) and reg.display_name(sid) != sid, "S7 registry: %s is known, named and not a companion species" % sid)
	var db := ContentDB.load_default()
	for iid in MegafaunaS7.drop_item_ids():
		t.check(db.item(iid).size() > 0, "S7 registry: drop %s is a real item" % iid)


# --- 2. brains --------------------------------------------------------------------------------------------------------

func _run(brain: MegafaunaBrainS7, pos: Vector3, target: Vector3, ok: bool, steps: int, dt_ms := 100) -> Dictionary:
	var kinds := {}
	var p := pos
	var hits: Array = []
	for i in steps:
		var r := brain.think(dt_ms, p, target, ok)
		p = WorldWrap.wrap_pos(p + (r.move as Vector3))
		for ev: Dictionary in r.events:
			kinds[String(ev.kind)] = int(kinds.get(String(ev.kind), 0)) + 1
			if String(ev.kind) == "hit":
				hits.append(ev)
	return {"kinds": kinds, "pos": p, "hits": hits}


func _test_titan_brain() -> void:
	var home := Vector3(300.0, 0.0, 300.0)
	var b := MegafaunaBrainS7.new("canopy_titan", home)
	var calm := _run(b, home, home + Vector3(3.0, 0, 0), true, 470, 100)
	t.check(not calm.kinds.has("telegraph") and not calm.kinds.has("hit"), "S7 titan: peaceful by default (explorer 3 m away, no attack)")
	t.check(int(calm.kinds.get("shed_pod", 0)) >= 1, "S7 titan: sheds a glowing pod while it grazes")
	t.check(int(calm.kinds.get("footstep", 0)) >= 1, "S7 titan: footsteps while it walks")
	var r := b.damage(5)
	t.check(not bool(r.defeated) and b.provoked and b.hp == b.max_hp - 5, "S7 titan: a hit provokes it")
	var pos: Vector3 = calm.pos
	var fight := _run(b, pos, pos + Vector3(3.0, 0, 0), true, 60, 100)
	t.check(fight.kinds.has("telegraph") and fight.kinds.has("shockwave") and not (fight.hits as Array).is_empty(), "S7 titan: provoked, it answers with a telegraphed stomp that lands", str(fight.kinds))
	if not (fight.hits as Array).is_empty():
		var h: Dictionary = fight.hits[0]
		t.check(int(h.damage) >= 3 and (h.knockback as Vector3).length() >= 5.0, "S7 titan: the stomp hits hard and knocks back")
	var settle := _run(b, fight.pos, fight.pos + Vector3(60.0, 0, 0), false, 230, 100)
	t.check(not b.provoked and settle.kinds.has("calm"), "S7 titan: it calms down when left alone and walks home")


func _test_behemoth_brain() -> void:
	var home := Vector3(WorldWrap.MIN_X + 3.0, 0.0, 200.0)
	var b := MegafaunaBrainS7.new("basalt_behemoth", home)
	var target := Vector3(WorldWrap.MAX_X - 3.0, 0.0, 200.0)   # 6 m away across the seam, 2058 m the long way round
	var first := b.think(100, home, target, true)
	t.check(b.state == MegafaunaBrainS7.S.CHASE, "S7 behemoth: aggro across the WorldWrap seam")
	var second := b.think(100, home, target, true)
	t.check((second.move as Vector3).x < 0.0 or b.state == MegafaunaBrainS7.S.TELEGRAPH, "S7 behemoth: chases the short way (west over the seam)", str(second.move))
	var fight := _run(b, home, target, true, 40, 100)
	t.check(fight.kinds.has("telegraph") and fight.kinds.has("shockwave") and not (fight.hits as Array).is_empty(), "S7 behemoth: telegraphed Ground-Slam Shockwave damages the explorer", str(fight.kinds))
	if not (fight.hits as Array).is_empty():
		var h: Dictionary = fight.hits[0]
		t.check(String(h.attack) == "slam" and int(h.damage) >= 3 and (h.knockback as Vector3).length() >= 6.0, "S7 behemoth: heavy damage and knockback")
	# ship / modal / downed: no aggro
	var b2 := MegafaunaBrainS7.new("basalt_behemoth", Vector3(500, 0, 500))
	var off := _run(b2, Vector3(500, 0, 500), Vector3(504, 0, 500), false, 40, 100)
	t.check(b2.state != MegafaunaBrainS7.S.CHASE and not off.kinds.has("telegraph"), "S7 behemoth: an explorer aboard the ship / in a modal / downed is ignored")
	# a wind-up fizzles when the target leaves reach
	var b3 := MegafaunaBrainS7.new("basalt_behemoth", Vector3(600, 0, 600))
	var guard := 0
	while b3.state != MegafaunaBrainS7.S.TELEGRAPH and guard < 60:
		b3.think(100, Vector3(600, 0, 600), Vector3(603, 0, 600), true)
		guard += 1
	var fz := _run(b3, Vector3(600, 0, 600), Vector3(603, 0, 600), false, 20, 100)
	t.check(b3.state != MegafaunaBrainS7.S.TELEGRAPH and fz.kinds.has("fizzle") and (fz.hits as Array).is_empty(), "S7 behemoth: the slam fizzles when the explorer boards the ship")
	# charge lunge at mid range
	var b4 := MegafaunaBrainS7.new("basalt_behemoth", Vector3(700, 0, 700))
	var ch := _run(b4, Vector3(700, 0, 700), Vector3(710, 0, 700), true, 30, 100)
	t.check(ch.kinds.has("charge_start"), "S7 behemoth: a telegraphed charge lunge at mid range", str(ch.kinds))
	# leash: a far explorer is not chased beyond the territory
	var b5 := MegafaunaBrainS7.new("basalt_behemoth", Vector3(800, 0, 800))
	b5.provoked = true
	var far := _run(b5, Vector3(800, 0, 800) + Vector3(31.0, 0, 0), Vector3(800, 0, 800) + Vector3(45.0, 0, 0), true, 5, 100)
	t.check(b5.state == MegafaunaBrainS7.S.RETREAT or b5.state == MegafaunaBrainS7.S.IDLE, "S7 behemoth: leash, it turns back home (%s)" % b5.state_name())
	t.check(MegafaunaS7.is_hostile("basalt_behemoth") and not MegafaunaS7.is_hostile("canopy_titan") and not MegafaunaS7.is_hostile("sky_leviathan"), "S7 data: only the Behemoth is hostile on sight")
	t.check(first.events is Array and far.pos is Vector3, "S7 brain: results are well formed")


func _test_sky() -> void:
	var lo := 1e9
	var hi := -1e9
	for i in 200:
		var o := MegafaunaBrainS7.sky_offset(i * 1000, 0.7)
		lo = minf(lo, o.y)
		hi = maxf(hi, o.y)
	t.check(lo >= 9.0 and hi <= 14.0, "S7 sky: the Sky Leviathan glides 9-14 m up (%.1f..%.1f)" % [lo, hi])
	t.check(not MegafaunaS7.is_damageable("sky_leviathan") and MegafaunaS7.def("sky_leviathan").get("drops", []).is_empty(), "S7 sky: a non-hostile wonder (no hit box, no drops)")


func _test_drops() -> void:
	var db := ContentDB.load_default()
	var bag := Inventory.new(db, 12)
	var locker := Inventory.new(db, 0)
	var b := MegafaunaBrainS7.new("basalt_behemoth", Vector3.ZERO)
	var r := b.damage(b.max_hp)
	t.check(bool(r.defeated) and b.is_dead(), "S7 drops: enough damage defeats the Behemoth")
	var d := MegafaunaS7.award("basalt_behemoth", bag, locker, MegafaunaS7.kill_roll("loot_mf7_test", 0))
	for iid in ["bio_core", "chitin_plate", "alien_meat_raw", "basalt_core", "alien_hide"]:
		t.check(bag.count(iid) + locker.count(iid) >= 1, "S7 drops: the Behemoth drops %s" % iid)
	t.check((d.items as Array).size() >= 5, "S7 drops: rich loot reported")
	var full := Inventory.new(db, 1)
	full.add("spore_dust", 1)
	var d2 := MegafaunaS7.award("canopy_titan", full, locker, 999)
	t.check((d2.to_locker as Array).size() >= 1, "S7 drops: a full bag sends the loot to the ship locker")


# --- 3. territories ---------------------------------------------------------------------------------------------------

func _test_territories() -> void:
	var fs := FrontierState.new(ContentDB.load_default())
	fs.ensure_seed()
	var found := {}
	var bad := PackedStringArray()
	for cx in range(-24, 25):
		for cz in range(-24, 25):
			for sid in MegafaunaS7.ids():
				var tr := MegafaunaS7.territory(fs, sid, cx, cz)
				if tr.is_empty():
					continue
				found[sid] = int(found.get(sid, 0)) + 1
				var h: Vector3 = tr.home
				var hp2 := Vector2(h.x, h.z)
				if not MegafaunaS7.home_clear(hp2):
					bad.append("%s %s" % [sid, str(h)])
				for r in FrontierState.RESERVED_RECTS:
					if MegafaunaS7._rect_distance(r as Rect2, hp2) < MegafaunaS7.MIN_CLEAR_M:
						bad.append("%s near the core %s" % [sid, str(h)])
				if hp2.distance_to(Vector2(36.0, 5.0)) < 35.0 or hp2.distance_to(Vector2(CaveState.SURFACE_ENTRANCE.x, CaveState.SURFACE_ENTRANCE.z)) < 35.0:
					bad.append("%s near the gate / cave %s" % [sid, str(h)])
				if FrontierState.in_civ_clearing(h):
					bad.append("%s in a settlement %s" % [sid, str(h)])
	for sid in MegafaunaS7.ids():
		t.check(int(found.get(sid, 0)) >= 1, "S7 spawn: %s has territories on the Frontier (%d)" % [sid, int(found.get(sid, 0))])
	t.check(bad.is_empty(), "S7 spawn: every territory keeps 35 m from the landing, ship, SafeSpawn, gates, caves and settlements", ", ".join(bad))
	for sd in [1, 777, 40291]:
		var sp := SafeSpawn.pick_safe_spawn(sd)
		var near := false
		for sid in MegafaunaS7.ids():
			var tr2 := MegafaunaS7.nearest_territory(fs, sid, FrontierState.world_to_chunk(sp))
			if not tr2.is_empty() and Vector2(sp.x - (tr2.home as Vector3).x, sp.z - (tr2.home as Vector3).z).length() < 35.0:
				near = true
		t.check(not near, "S7 spawn: no territory within 35 m of SafeSpawn %d" % sd)


# --- 4. scene ---------------------------------------------------------------------------------------------------------

func _find(sid: String) -> Dictionary:
	var fs: FrontierState = scene.state.frontier
	for r in range(2, 26):
		var tr := MegafaunaS7.nearest_territory(fs, sid, Vector2i(r, r), 4)
		if not tr.is_empty():
			return tr
	return {}


func _test_scene() -> void:
	var mc: MegafaunaControllerS7 = scene.frontier_ctl.megafauna_s7
	t.check(mc != null, "S7 scene: the megafauna controller is attached to the Frontier")
	var tr := _find("basalt_behemoth")
	t.check(not tr.is_empty(), "S7 scene: found a Behemoth territory")
	if tr.is_empty():
		return
	var home: Vector3 = tr.home
	# Sprint 11 Calm Planet (changed set-up): only one giant lives at a time, the one of the biome the explorer stands in, so the
	# explorer waits ~25 m from the Behemoth's home inside the Crystal Highlands.
	var stand := home + Vector3(25.0, 0.0, 0.0)
	for off in [Vector3(25, 0, 0), Vector3(-25, 0, 0), Vector3(0, 0, 25), Vector3(0, 0, -25), Vector3(18, 0, 18), Vector3(-18, 0, -18), Vector3(18, 0, -18), Vector3(-18, 0, 18), Vector3(12, 0, 0), Vector3(-12, 0, 0)]:
		var q := WorldWrap.wrap_pos(home + (off as Vector3))
		if String(scene.state.frontier.biome_at(q.x, q.z)) == "crystal_highlands":
			stand = home + (off as Vector3)
			break
	scene.frontier_ctl.ensure_floor_for(stand)
	player.reset_to(stand + Vector3(0.0, 0.1, 0.0))
	scene.camera_rig.snap_to_target()
	await t.physics_frames(6)
	mc.rescan()
	await t.physics_frames(2)
	t.check(mc.active_count() >= 1 and mc.active_count() <= MegafaunaS7.MAX_ACTIVE, "S7 scene: megafauna spawn near the explorer, capped at MAX_ACTIVE (Calm Planet: 1) (%d)" % mc.active_count())
	var beh: MegafaunaBodyS7 = mc.bodies.get("basalt_behemoth")
	t.check(beh != null and beh.is_in_group(MegafaunaS7.GROUP) and not beh.is_in_group("enemy") and not beh.is_in_group("wildlife"), "S7 scene: the Behemoth lives in megafauna_s7 only")
	var leaked := 0
	for n in scene.get_tree().get_nodes_in_group("enemy") + scene.get_tree().get_nodes_in_group("wildlife"):
		if n is MegafaunaBodyS7:
			leaked += 1
	t.check(leaked == 0, "S7 scene: no megafauna in the enemy / wildlife groups (older QA counts unchanged)")
	for k in mc.bodies:
		var b: MegafaunaBodyS7 = mc.bodies[k]
		t.check(MegafaunaS7.home_clear(Vector2(b.brain.home.x, b.brain.home.z)), "S7 scene: %s's home keeps 35 m from the landing and landmarks" % b.sid)
		t.check(b.collision_layer & ShotResolver.LAYER_WORLD == 0, "S7 scene: %s never blocks the explorer (no world-layer collider)" % b.sid)
	if beh == null:
		return
	t.check(beh.collision_layer == ShotResolver.LAYER_ENEMY and beh.get_node_or_null("HitBox") != null and ClickOrders.is_target_alive(beh), "S7 scene: weapons and lock-on reach the Behemoth")
	t.check(beh.visual.get_child_count() >= 6, "S7 scene: articulated parts (body, head, 4 legs)")
	# AI off in tests: no aggro even close by
	player.reset_to(WorldWrap.nearest_image(player.global_position, beh.canon_pos) + Vector3(4.0, 0.1, 0.0))
	await t.physics_frames(20)
	t.check(beh.hits_on_player == 0 and not beh.target_ok(), "S7 scene: with enemy AI off (test boot) the Behemoth does not engage")
	# modal freeze
	scene.enemy_ai_enabled = true
	scene.acquire_modal(&"s7_test")
	var at := beh.canon_pos
	var st_before := beh.brain.t_ms
	await t.physics_frames(15)
	t.check(beh.canon_pos.is_equal_approx(at) and beh.brain.t_ms == st_before, "S7 scene: megafauna freeze under a blocking modal")
	scene.release_modal(&"s7_test")
	scene.enemy_ai_enabled = false
	# ship immunity
	scene.state.set_location("ship")
	scene.enemy_ai_enabled = true
	t.check(not beh.target_ok(), "S7 scene: an explorer aboard the ship is never a target")
	scene.enemy_ai_enabled = false
	# weapon damage -> defeat -> drops + respawn record
	var chit0 := scene.state.bag.count("chitin_plate") + scene.state.locker.count("chitin_plate")
	var beh_loot := beh.loot_id
	var guard := 0
	while beh.hp > 0 and guard < 200:
		beh.apply_shot(5, {})
		guard += 1
	await t.physics_frames(2)
	t.check(scene.state.bag.count("chitin_plate") + scene.state.locker.count("chitin_plate") >= chit0 + 3, "S7 scene: defeating the Behemoth pays its loot")
	t.check(scene.state.res4j.is_creature_defeated(beh_loot), "S7 scene: the defeat is recorded (no instant respawn)")
	mc.rescan()
	await t.physics_frames(2)
	t.check(not mc.bodies.has("basalt_behemoth"), "S7 scene: a defeated Behemoth does not respawn at once")
	# sky leviathan: no collider, flies high
	var sky_tr := _find("sky_leviathan")
	if not sky_tr.is_empty():
		var sh: Vector3 = sky_tr.home
		scene.frontier_ctl.ensure_floor_for(sh + Vector3(20.0, 0, 0))
		player.reset_to(sh + Vector3(20.0, 0.1, 0.0))
		await t.physics_frames(4)
		mc.rescan()
		await t.physics_frames(4)
		var sky: MegafaunaBodyS7 = mc.bodies.get("sky_leviathan")
		t.check(sky != null and sky.collision_layer == 0 and sky.global_position.y >= 9.0 and sky.shadow != null, "S7 scene: the Sky Leviathan glides above the canopy with a ground shadow and no collider")
	t.check(mc.active_count() <= MegafaunaS7.MAX_ACTIVE, "S7 scene: never more than MAX_ACTIVE (Calm Planet: 1) megafauna active")
	# back to the landing: nothing within 35 m
	player.reset_to(Vector3(0.0, 0.1, 9.0))
	await t.physics_frames(4)
	mc.rescan()
	await t.physics_frames(2)
	for k in mc.bodies:
		var b2: MegafaunaBodyS7 = mc.bodies[k]
		t.check(WorldWrap.wrapped_distance_xz(b2.canon_pos, Vector3(0, 0, 9)) >= 35.0, "S7 scene: %s stays >= 35 m from the landing" % b2.sid)
