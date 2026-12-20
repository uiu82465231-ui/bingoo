extends "res://tests/integration/test_forest_landing.gd"
## Sprint 10 Integration Suite: Cozy Field Journal, Scan Pulse & World Circumnavigation.
##   1. JournalS10 pure logic: catalog integrity (built from the S7 / S3 / S5 / S8 tables, only registered items), scan recording,
##      cooldown and first-scan bonus, target priority and range across the WorldWrap seam, Planet Loop bands (wrapped_delta) and
##      circumnavigation, the Antipodal Waystone site (deterministic, far from the landing / beacons / gate / settlements, clear
##      ground), SaveV3 "journal_s10" round trip, strict validation, legacy saves.
##   2. Scene: Scan Pulse ([`] / sim `scan_pulse`) records a Sprint 7 giant, a Sprint 3 animal, a Sprint 5 prop and a giant across
##      the seam, without taking [E], adding lights or triggering an occlusion rescan; the waystone stands in its chunk
##      (no collider) and walking up to it records the antipode (map marker); coming home after a full band loop completes the
##      circumnavigation; the [F1] Field Journal opens as a blocking modal (creatures freeze, focus inside, tabs switch, locked
##      entries "???") and [Esc] closes only the journal (never the Esc menu underneath).

const S10_SAVE := "user://test_saves/sprint10_journal.json"
const BEACON_A := Vector3(6.0, 0.0, 17.0)
const BEACON_B := Vector3(52.0, 0.0, 5.0)
const FRONTIER_GATE := Vector3(36.0, 0.0, 5.0)

var _holder: Node3D


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	_test_catalog()
	_test_scan_logic()
	_test_loop_logic()
	_test_waystone_site()
	_test_save_block()
	await _boot()
	scene.autosave = false
	scene.save_path = S10_SAVE
	scene.saver = SaveService.new(S10_SAVE)
	scene.saver.delete_save()
	scene.state.exp4q.skip_opening()
	scene.state.frontier.ensure_seed()
	scene.state.set_location("planet")
	_holder = Node3D.new()
	_holder.name = "S10TestHolder"
	scene.add_child(_holder)
	await _test_scene_scan()
	await _test_scene_seam_scan()
	await _test_scene_journal_panel()
	await _test_scene_waystone()
	await _test_scene_circumnav_and_save()
	scene.queue_free()
	await t.process_frame
	SaveService.new(S10_SAVE).delete_save()


func _db() -> ContentDB:
	return ContentDB.load_default()


func _inv(slots := 12) -> Inventory:
	return Inventory.new(_db(), slots)


func _stand(p: Vector3) -> void:
	scene.frontier_ctl.ensure_floor_for(p)
	await t.physics_frames(2)
	player.sim_move = Vector2.ZERO
	player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await t.physics_frames(6)


func _frames(n: int) -> void:
	for i in n:
		player.hp = player.max_hp   # (night wildlife may wander by while the test waits)
		await t.physics_frame


# --- 1. pure logic ----------------------------------------------------------------------------------------------------------

func _test_catalog() -> void:
	var cat := JournalS10.catalog()
	var ids := {}
	var dup := false
	for e: Dictionary in cat:
		dup = dup or ids.has(String(e.id))
		ids[String(e.id)] = true
	t.check(not dup and cat.size() == ids.size(), "S10 catalog: entry ids are unique", str(cat.size()))
	t.check(JournalS10.entries_in(JournalS10.CAT_MEGAFAUNA).size() == 3 and ids.has("canopy_titan") and ids.has("sky_leviathan") and ids.has("basalt_behemoth"),
		"S10 catalog: the three Sprint 7 giants are Megafauna entries")
	var sd := SurvivalS3Data.load_default()
	var all_fauna := true
	for sid in sd.fauna_ids():
		all_fauna = all_fauna and JournalS10.category_of(String(sid)) == JournalS10.CAT_WILDLIFE
	t.check(all_fauna and JournalS10.entries_in(JournalS10.CAT_WILDLIFE).size() == sd.fauna_ids().size(), "S10 catalog: every Sprint 3 animal is a Wildlife entry")
	var all_kinds := true
	for k in DestructibleWorldS5.KINDS:
		all_kinds = all_kinds and JournalS10.category_of(JournalS10.entry_for_kind(String(k))) == JournalS10.CAT_FLORA
	t.check(all_kinds and JournalS10.entry_for_kind("cave_hill") == "cave_hill" and JournalS10.entry_for_kind("s8_monolith") == "sealed_monolith"
		and JournalS10.entry_for_kind("rock") == JournalS10.entry_for_kind("boulder"),
		"S10 catalog: every S5 prop kind, the S6 Cave Hill and the S8 monolith map to a Flora & Geology entry")
	for need in ["tree_giant", "tree_wetland", "tree_crystal", "bush", "crystal", "ore_cyan", "ore_violet"]:
		t.check(ids.has(need) and JournalS10.category_of(need) == JournalS10.CAT_FLORA, "S10 catalog: %s is listed" % need)
	var db := _db()
	var bad := PackedStringArray()
	for e: Dictionary in cat:
		for d in e.drops:
			if not db.has_item(String((d as Array)[0])):
				bad.append(String((d as Array)[0]))
		if String(e.name) == "" or String(e.desc) == "" or String(e.habitat) == "":
			bad.append("text:" + String(e.id))
	for c in JournalS10.FIRST_SCAN_BONUS:
		for b in JournalS10.FIRST_SCAN_BONUS[c]:
			if not db.has_item(String((b as Array)[0])):
				bad.append(String((b as Array)[0]))
	t.check(bad.is_empty(), "S10 catalog: drops and first-scan bonuses only use registered items; every entry has text", ", ".join(bad))


func _test_scan_logic() -> void:
	var j := JournalS10.new()
	var bag := _inv()
	var locker := _inv(40)
	t.check(j.is_default() and j.can_scan(), "S10 scan: a fresh journal is empty and default")
	var r := j.record_scan("canopy_titan", bag, locker)
	t.check(bool(r.ok) and bool(r.first) and j.scan_count("canopy_titan") == 1 and bag.count("luminous_tissue") == 1 and not j.is_default(),
		"S10 scan: the first scan records the entry and pays the small bonus")
	var r2 := j.record_scan("razorback_hound", bag, locker)
	t.check(not bool(r2.ok) and not j.is_scanned("razorback_hound"), "S10 scan: the cooldown refuses a scan (nothing changes)")
	j.tick_ms(JournalS10.SCAN_CD_MS - 1)
	t.check(not j.can_scan() and j.scan_cd_ms == 1 and typeof(j.scan_cd_ms) == TYPE_INT, "S10 scan: integer-ms cooldown")
	j.tick_ms(1)
	var r3 := j.record_scan("canopy_titan", bag, locker)
	t.check(bool(r3.ok) and not bool(r3.first) and int(r3.count) == 2 and bag.count("luminous_tissue") == 1, "S10 scan: a repeat scan counts but pays nothing")
	j.scan_cd_ms = 0
	t.check(not bool(j.record_scan("not_a_thing", bag, locker).ok), "S10 scan: unknown entries are refused")
	var full := Inventory.new(_db(), 1)
	full.add("alien_wood", 99)
	var r4 := j.record_scan("bush", full, locker)
	t.check(bool(r4.ok) and (r4.to_locker as Array).size() == 1 and locker.count("spore_dust") == 1, "S10 scan: a full bag sends the bonus to the ship locker")
	var mp := j.category_progress(JournalS10.CAT_MEGAFAUNA)
	t.check(mp[0] == 1 and mp[1] == 3 and j.survey_points() == 40, "S10 scan: category progress and survey points")
	# target priority: in range, not scanned yet, rarer category, nearest; across the seam
	var from := Vector3(WorldWrap.MIN_X + 2.0, 0.0, 20.0)
	var cands := [
		{"entry": "canopy_titan", "pos": from + Vector3(3, 0, 0)},                                     # scanned already
		{"entry": "tree_giant", "pos": from + Vector3(2, 0, 0)},                                       # flora, nearest
		{"entry": "mossback_strider", "pos": Vector3(WorldWrap.MAX_X - 6.0, 0.0, 20.0)},               # 8 m across the seam
		{"entry": "basalt_behemoth", "pos": from + Vector3(80, 0, 0)},                                 # out of range
	]
	var pick := j.pick_target(from, cands)
	t.check(String(pick.get("entry", "")) == "mossback_strider", "S10 scan: an unscanned animal across the seam beats nearer flora / a scanned giant", str(pick))
	t.check(JournalS10.in_scan_range(from, Vector3(WorldWrap.MAX_X - 6.0, 0.0, 20.0), JournalS10.CAT_WILDLIFE)
		and not JournalS10.in_scan_range(from, from + Vector3(80, 0, 0), JournalS10.CAT_MEGAFAUNA), "S10 scan: range is the wrapped ground distance")
	t.check(j.pick_target(from, [{"entry": "tree_giant", "pos": from + Vector3(30, 0, 0)}]).is_empty(), "S10 scan: flora beyond 10 m is out of range")


func _test_loop_logic() -> void:
	t.check(JournalS10.sector_of(JournalS10.LANDING) == Vector2i.ZERO, "S10 loop: the landing is band (0, 0)")
	t.check(JournalS10.sector_of(JournalS10.antipode_point()) == Vector2i(JournalS10.ANTIPODE_SECTOR, JournalS10.ANTIPODE_SECTOR), "S10 loop: the antipode is band (4, 4)")
	t.check(JournalS10.sector_of(Vector3(WorldWrap.MAX_X - 1.0, 0, 9)) == JournalS10.sector_of(Vector3(WorldWrap.MIN_X + 1.0, 0, 9)),
		"S10 loop: both sides of the seam are the same band (wrapped_delta)")
	var j := JournalS10.new()
	var ev := j.visit(JournalS10.LANDING)
	t.check(ev.has("sector") and j.sectors_x == 1 and j.sectors_z == 1, "S10 loop: visiting records the band bits")
	t.check(j.visit(JournalS10.LANDING + Vector3(5, 0, 0)).is_empty(), "S10 loop: staying in the band does nothing")
	# walk east all the way around (band centres 1..7, then over the seam home)
	var done := false
	for i in range(1, JournalS10.SECTORS):
		var e2 := j.visit(JournalS10.LANDING + Vector3(JournalS10.SECTOR_M * float(i), 0, 0))
		done = done or e2.has("circumnav_complete")
	t.check(not done and j.sectors_x == JournalS10.FULL_MASK and not j.circumnav_complete, "S10 loop: all 8 bands visited, not home yet")
	var home := j.visit(WorldWrap.wrap_pos(JournalS10.LANDING + Vector3(WorldWrap.WIDTH, 0, 0)))
	t.check(home.has("circumnav_complete") and j.circumnav_complete, "S10 loop: back in the landing band after a full loop completes the circumnavigation")
	t.check(j.visit(JournalS10.LANDING + Vector3(300, 0, 0)).find("circumnav_complete") < 0 and j.circumnav_complete, "S10 loop: the milestone is permanent and fires once")
	var half := JournalS10.new()
	for i in range(0, 5):
		half.visit(JournalS10.LANDING + Vector3(JournalS10.SECTOR_M * float(i), 0, 0))
	for i in range(4, -1, -1):
		half.visit(JournalS10.LANDING + Vector3(JournalS10.SECTOR_M * float(i), 0, 0))
	t.check(not half.circumnav_complete and JournalS10.bit_count(half.sectors_x) == 5, "S10 loop: out and back half way is no circumnavigation")
	t.check(half.reach_antipode() and not half.reach_antipode() and half.antipode_reached, "S10 loop: antipode_reached unlocks once")


func _test_waystone_site() -> void:
	var fs := FrontierState.new(_db())
	fs.ensure_seed()
	var s := JournalS10.waystone_site(fs)
	t.check(not s.is_empty(), "S10 waystone: a site exists for the default world")
	if s.is_empty():
		return
	var p: Vector3 = s.pos
	t.check(WorldWrap.is_canonical(p) and WorldWrap.wrapped_distance_xz(p, JournalS10.antipode_point()) < 120.0,
		"S10 waystone: it stands near the antipode", str(p))
	for nm in ["landing", "Beacon A", "Beacon B", "Frontier Gate"]:
		var q: Vector3 = {"landing": JournalS10.LANDING, "Beacon A": BEACON_A, "Beacon B": BEACON_B, "Frontier Gate": FRONTIER_GATE}[nm]
		t.check(WorldWrap.wrapped_distance_xz(p, q) > 900.0, "S10 waystone: far from the %s" % nm)
	var cdb := CivDB.load_default()
	var near_civ := false
	for sid in cdb.settlements():
		var e: Array = cdb.settlement(String(sid)).entrance
		near_civ = near_civ or WorldWrap.wrapped_distance_xz(p, Vector3(float(e[0]), 0, float(e[1]))) < 60.0
	t.check(not near_civ and not FrontierState.in_civ_clearing(p), "S10 waystone: no settlement doorstep or clearing")
	var spec := fs.generate_chunk_spec(int(s.cx), int(s.cz))
	var wr: Rect2 = spec.get("water_rect", Rect2())
	t.check(not bool(spec.get("is_partial", false)) and not bool(spec.get("has_road", false))
		and (wr.size.x <= 0.0 or FrontierState.pond_radial(Vector2(p.x, p.z), wr) > 1.25) and SymbiosisS8.monolith_for(spec, fs.world_seed).is_empty(),
		"S10 waystone: its chunk has a full floor, no road, no monolith, and the spot is off the pond")
	var r: Rect2 = spec.rect
	var inner := r.grow(-0.6)
	t.check(inner.size.x > 0.0 and inner.size.y > 0.0 and inner.has_point(Vector2(p.x, p.z)), "S10 waystone: inside its chunk (size-guarded rect)")
	var avoid := [JournalS10.waystone_avoid(s)]
	var clash := 0
	for sc in DestructibleWorldS5.scatter(spec, fs.world_seed, avoid):
		var sp: Vector3 = sc.position
		if Vector2(sp.x - p.x, sp.z - p.z).length() < JournalS10.WAYSTONE_CLEAR_R:
			clash += 1
	t.check(clash == 0, "S10 waystone: the chunk's S5 scatter keeps clear of it")
	JournalS10._site_cache.clear()
	var s2 := JournalS10.waystone_site(fs)
	t.check(s2.pos == s.pos and int(s2.cx) == int(s.cx), "S10 waystone: deterministic for a seed")


func _test_save_block() -> void:
	var j := JournalS10.new()
	j.record_scan("canopy_titan", _inv(), _inv())
	j.visit(JournalS10.LANDING)
	j.reach_antipode()
	var d := j.to_dict()
	t.check(JournalS10.validate_dict(d) == "" and d.keys().size() == 6, "S10 save: the block is valid")
	var j2 := JournalS10.new()
	j2.load_dict(JSON.parse_string(JSON.stringify(d)))
	t.check(j2.scan_count("canopy_titan") == 1 and j2.sectors_x == 1 and j2.antipode_reached and not j2.circumnav_complete, "S10 save: round trip")
	var bad_cases := {
		"unknown field": func(x: Dictionary) -> void: x["extra"] = 1,
		"missing field": func(x: Dictionary) -> void: x.erase("sectors_z"),
		"unknown entry": func(x: Dictionary) -> void: x.scanned["dragon"] = 1,
		"fractional count": func(x: Dictionary) -> void: x.scanned["canopy_titan"] = 1.5,
		"zero count": func(x: Dictionary) -> void: x.scanned["canopy_titan"] = 0,
		"sector mask out of range": func(x: Dictionary) -> void: x.sectors_x = 256,
		"negative mask": func(x: Dictionary) -> void: x.sectors_z = -1,
		"non-bool flag": func(x: Dictionary) -> void: x.antipode_reached = 1,
		"loop without a full band set": func(x: Dictionary) -> void: x.circumnav_complete = true,
		"bad version": func(x: Dictionary) -> void: x.version = 2,
	}
	for label in bad_cases:
		var bad: Dictionary = JSON.parse_string(JSON.stringify(d))
		(bad_cases[label] as Callable).call(bad)
		t.check(JournalS10.validate_dict(bad) != "", "S10 save: strict validation refuses %s" % label)
	var path := "user://test_saves/s10_block.json"
	var svc := SaveService.new(path)
	svc.delete_save()
	var gs := GameState1B.new(_db())
	t.check(gs.journal10 != null and not svc.snapshot(gs).has("journal_s10"), "S10 save: a fresh game writes no journal_s10 block")
	gs.journal10.record_scan("basalt_behemoth", gs.bag, gs.locker)
	gs.journal10.sectors_x = JournalS10.FULL_MASK
	gs.journal10.circumnav_complete = true
	t.check(svc.snapshot(gs).has("journal_s10") and svc.save(gs, false, false), "S10 save: SaveV3 carries journal_s10 once something was scanned")
	var gs2 := GameState1B.new(_db())
	t.check(svc.load_into(gs2) == SaveService.Status.OK and gs2.journal10.is_scanned("basalt_behemoth") and gs2.journal10.circumnav_complete,
		"S10 save: SaveV3 load restores scans and milestones")
	var raw: Dictionary = svc.read().get("data", {})
	raw.journal_s10.sectors_x = 3
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	var gs_bad := GameState1B.new(_db())
	t.check(svc.load_into(gs_bad) != SaveService.Status.OK and gs_bad.journal10.is_default(), "S10 save: an inconsistent block is refused (whole save)")
	var legacy := GameState1B.new(_db())
	legacy.journal10 = null
	svc.delete_save()
	var wrote := svc.save(legacy, false, true)
	var raw2: Dictionary = svc.read().get("data", {})
	var gs3 := GameState1B.new(_db())
	gs3.journal10.reach_antipode()
	t.check(wrote and not raw2.has("journal_s10") and svc.load_into(gs3) == SaveService.Status.OK and gs3.journal10.is_default(),
		"S10 save: an older save without the block loads with an empty journal")
	svc.delete_save()


# --- 2. scene ------------------------------------------------------------------------------------------------------------------

func _point_lights() -> int:
	return scene.find_children("*", "OmniLight3D", true, false).size() + scene.find_children("*", "SpotLight3D", true, false).size()


func _giant(sid: String, home: Vector3) -> MegafaunaBodyS7:
	var c := FrontierState.world_to_chunk(home)
	var b := MegafaunaBodyS7.new()
	b.setup(scene, sid, {"cx": c.x, "cz": c.y, "home": home, "loot_id": "loot_test_s10_%s" % sid})
	scene.frontier_ctl.megafauna_s7.add_child(b)
	b.set_physics_process(false)
	return b


func _test_scene_scan() -> void:
	var jc: JournalControllerS10 = scene.journal_ctl
	t.check(jc != null and state.journal10 != null and jc.panel != null, "S10 scene: the journal controller and panel are attached")
	t.check(InputMap.has_action(&"scan_pulse") and InputMap.has_action(&"toggle_field_journal"), "S10 scene: Scan Pulse and Field Journal actions exist")
	var clash := PackedStringArray()
	for a in InputMap.get_actions():
		if String(a) in ["scan_pulse", "toggle_field_journal"] or String(a).begins_with("ui_"):
			continue
		for ev in InputMap.action_get_events(a):
			if ev is InputEventKey:
				var kc := (ev as InputEventKey).physical_keycode
				if kc == KEY_QUOTELEFT or kc == KEY_F1:
					clash.append(String(a))
	t.check(clash.is_empty(), "S10 scene: [`] and [F1] are bound to no other action", ", ".join(clash))
	await _stand(Vector3(-26.0, 0.0, 26.0))
	var p0 := player.global_position
	var titan := _giant("canopy_titan", Vector3(p0.x + 9.0, 0.0, p0.z))
	await _frames(2)
	var occ: OcclusionFadeController = scene.occlusion_ctl
	occ.refresh_candidates()
	var lights0 := _point_lights()
	var target0 = scene.interact_target
	var tissue0 := state.bag.count("luminous_tissue") + state.locker.count("luminous_tissue")
	scene.sim_press(&"scan_pulse")
	await _frames(2)
	t.check(state.journal10.is_scanned("canopy_titan") and jc.pulses == 1, "S10 scene: Scan Pulse records a Canopy Titan (S7 megafauna)", str(jc.last_scan))
	t.check(state.bag.count("luminous_tissue") + state.locker.count("luminous_tissue") == tissue0 + 1 and jc.last_toast.contains("Canopy Titan"),
		"S10 scene: first-scan bonus and a discovery toast")
	t.check(jc.ring.visible and not occ._dirty and _point_lights() == lights0, "S10 scene: the pulse ring shows; no occlusion rescan, no new light")
	t.check(scene.interact_target == target0, "S10 scene: the pulse never touches the [E] target")
	scene.sim_press(&"scan_pulse")
	await _frames(2)
	t.check(jc.pulses == 1 and state.journal10.scan_count("canopy_titan") == 1, "S10 scene: the cooldown holds a second pulse")
	await _frames(int(ceil(float(JournalS10.SCAN_CD_MS) / 1000.0 * 60.0)) + 4)
	t.check(not jc.ring.visible, "S10 scene: the ring hides again after the pulse")
	# a Sprint 3 animal next to the (already scanned) giant wins: not scanned yet
	var fs3: FaunaControllerS3 = scene.frontier_ctl.fauna_s3
	var moss := fs3.spawn_body(_holder, {"id": "fs3_test_s10_moss", "species": "mossback_strider", "pos": p0 + Vector3(-3.0, 0.0, 2.0)})
	moss.set_physics_process(false)
	await _frames(2)
	occ.refresh_candidates()
	scene.sim_press(&"scan_pulse")
	await _frames(2)
	t.check(state.journal10.is_scanned("mossback_strider") and not occ._dirty, "S10 scene: Scan Pulse records a Mossback Strider (S3 wildlife)", str(jc.last_scan))
	titan.queue_free()
	moss.queue_free()
	await _frames(int(ceil(float(JournalS10.SCAN_CD_MS) / 1000.0 * 60.0)) + 4)
	# a Sprint 5 prop of a resident chunk
	var best: DestructiblePropS5 = null
	var bd := INF
	for k in scene.frontier_ctl.resident:
		var props: Dictionary = scene.frontier_ctl.resident[k].get("s5_props", {})
		for key in props:
			var dp: DestructiblePropS5 = props[key]
			if is_instance_valid(dp) and not dp.felled:
				var dd := WorldWrap.wrapped_distance_xz(player.global_position, dp.global_position)
				if dd < bd:
					bd = dd
					best = dp
	t.check(best != null, "S10 scene: a Sprint 5 prop is resident")
	if best == null:
		return
	await _stand(best.global_position + Vector3(0.0, 0.0, 2.6))
	var hits0 := state.dest5.hits_done(best.target_id)
	occ.refresh_candidates()
	var flora0 := state.journal10.category_progress(JournalS10.CAT_FLORA)[0]
	var rec_id := ""
	for attempt in 4:   # live wildlife nearby ranks above flora: it is recorded first, then the unscanned flora wins
		state.journal10.scan_cd_ms = 0
		scene.sim_press(&"scan_pulse")
		await _frames(2)
		rec_id = String(jc.last_scan.get("id", ""))
		if JournalS10.category_of(rec_id) == JournalS10.CAT_FLORA:
			break
	t.check(bool(jc.last_scan.get("ok", false)) and JournalS10.category_of(rec_id) == JournalS10.CAT_FLORA
		and state.journal10.category_progress(JournalS10.CAT_FLORA)[0] == flora0 + 1, "S10 scene: Scan Pulse records a Flora & Geology entry (S5 prop)", rec_id)
	t.check(state.dest5.hits_done(best.target_id) == hits0 and not best.felled and not occ._dirty, "S10 scene: scanning never chops / mines the prop")


func _test_scene_seam_scan() -> void:
	var jc: JournalControllerS10 = scene.journal_ctl
	state.journal10.scan_cd_ms = 0
	var spot := Vector3(WorldWrap.MIN_X + 3.0, 0.0, 26.0)
	await _stand(spot)
	var lev := _giant("sky_leviathan", Vector3(WorldWrap.MAX_X - 6.0, 0.0, 26.0))
	await _frames(2)
	scene.sim_press(&"scan_pulse")
	await _frames(2)
	t.check(state.journal10.is_scanned("sky_leviathan"), "S10 scene: a Sky Leviathan 9 m away across the world seam is scanned", str(jc.last_scan))
	lev.queue_free()
	await _frames(2)


func _test_scene_journal_panel() -> void:
	var jc: JournalControllerS10 = scene.journal_ctl
	var pnl: FieldJournalPanelS10 = jc.panel
	await _stand(Vector3(-26.0, 0.0, 26.0))
	scene.sim_press(&"toggle_field_journal")
	await _frames(3)
	t.check(pnl.is_open() and scene.has_modal_owner(FieldJournalPanelS10.OWNER) and scene.combat_paused() and ModalFreeze.frozen_host(scene),
		"S10 journal: [F1] opens a blocking modal (creatures and combat freeze)")
	t.check(scene._active_modal_root() == pnl, "S10 journal: it is the active modal for keyboard focus")
	var fo := scene.get_viewport().gui_get_focus_owner()
	t.check(fo != null and pnl.is_ancestor_of(fo), "S10 journal: keyboard focus starts inside the journal", str(fo))
	var card := pnl.find_child("JournalEntry_canopy_titan", true, false)
	t.check(card != null and _text_of(card).contains("Canopy Titan") and _text_of(card).contains("Drops"), "S10 journal: a scanned giant shows its name and drops")
	(pnl.buttons["JournalTab_wildlife"] as Button).pressed.emit()
	await _frames(1)
	var unscanned: Dictionary = {}
	for e: Dictionary in JournalS10.entries_in(JournalS10.CAT_WILDLIFE):
		if not state.journal10.is_scanned(String(e.id)):
			unscanned = e
			break
	var locked := pnl.find_child("JournalEntry_%s" % String(unscanned.get("id", "")), true, false)
	t.check(pnl.tab == "wildlife" and locked != null and _text_of(locked).contains("???") and not _text_of(locked).contains(String(unscanned.get("name", "?!"))),
		"S10 journal: an unscanned animal is a locked '???' card")
	(pnl.buttons["JournalTab_loop"] as Button).pressed.emit()
	await _frames(1)
	t.check(pnl.tab == "loop" and pnl.find_child("JournalLoopX", true, false) != null and pnl.find_child("JournalLoopZ", true, false) != null,
		"S10 journal: the Planet Loop tab shows both band rows")
	var pulses := jc.pulses
	scene.sim_press(&"scan_pulse")
	await _frames(2)
	t.check(jc.pulses == pulses and pnl.is_open(), "S10 journal: no Scan Pulse while the journal is open")
	scene.sim_press(&"star_map_close")
	await _frames(3)
	t.check(not pnl.is_open() and not scene.menu_ui.is_open and not scene.has_modal_owner(FieldJournalPanelS10.OWNER) and not scene.combat_paused(),
		"S10 journal: [Esc] closes the journal only (no Esc menu underneath), the freeze lifts")
	var fo2 := scene.get_viewport().gui_get_focus_owner()
	t.check(fo2 == null or not pnl.is_ancestor_of(fo2), "S10 journal: no focus trap after closing")
	scene.sim_press(&"toggle_field_journal")
	await _frames(2)
	scene.sim_press(&"toggle_field_journal")
	await _frames(2)
	t.check(not pnl.is_open() and pnl.opens >= 2, "S10 journal: [F1] toggles it closed again")
	scene.sim_press(&"star_map_close")
	await _frames(3)
	t.check(scene.menu_ui.is_open, "S10 journal: with the journal closed, [Esc] opens the menu as before")
	scene.sim_press(&"star_map_close")
	await _frames(3)
	if scene.menu_ui.is_open:
		scene.menu_ui.escape_layer()
		await _frames(2)


func _text_of(n: Node) -> String:
	var out := ""
	for l in n.find_children("*", "Label", true, false):
		out += (l as Label).text + "\n"
	return out


func _test_scene_waystone() -> void:
	var jc: JournalControllerS10 = scene.journal_ctl
	var sp := jc.site()
	t.check(not sp.is_empty(), "S10 waystone: the scene knows the site")
	if sp.is_empty():
		return
	var wp: Vector3 = sp.pos
	t.check(WorldMap4T.waystone_marker(scene) == Vector2.INF, "S10 waystone: no map marker before it is reached")
	await _stand(wp + Vector3(0.0, 0.0, 12.0))
	var node: Node3D = null
	for n in jc.waystone_nodes:
		if is_instance_valid(n):
			node = n
	t.check(node != null and node.is_inside_tree() and not state.journal10.antipode_reached, "S10 waystone: it stands in its streamed chunk; not reached from 12 m")
	if node == null:
		return
	t.check(node.find_children("*", "CollisionObject3D", true, false).is_empty() and node.find_children("*", "Light3D", true, false).is_empty(),
		"S10 waystone: no collider (never blocks a path), no light")
	t.check(WorldWrap.wrapped_distance_xz(node.global_position, wp) < 0.05, "S10 waystone: drawn at its site")
	await _stand(wp + Vector3(0.0, 0.0, 4.0))
	await _frames(3)
	t.check(state.journal10.antipode_reached and jc.last_toast.contains("Antipodal Waystone"), "S10 waystone: walking up to it records antipode_reached")
	var it := node.get_node_or_null("Use") as Interactable
	t.check(it != null and it.kind == JournalS10.WAYSTONE_KIND and jc.prompt_for(it).contains("recorded") and jc.interact(it),
		"S10 waystone: [E] at it answers (already recorded)")
	t.check(WorldMap4T.waystone_marker(scene).is_finite(), "S10 waystone: the World Map marks it once reached")
	t.check(state.journal10.sectors_x & (1 << JournalS10.ANTIPODE_SECTOR) and state.journal10.sectors_z & (1 << JournalS10.ANTIPODE_SECTOR),
		"S10 waystone: the far-side bands are recorded")


func _test_scene_circumnav_and_save() -> void:
	var jc: JournalControllerS10 = scene.journal_ctl
	state.journal10.sectors_x = JournalS10.FULL_MASK
	var upd := jc.sector_updates
	await _stand(Vector3(-26.0, 0.0, 26.0))
	t.check(state.journal10.circumnav_complete and jc.last_toast.contains("Planet Loop complete"), "S10 loop: home after a full band loop completes the circumnavigation")
	var upd2 := jc.sector_updates
	t.check(upd2 > upd, "S10 loop: the band updates on a chunk change")
	await _frames(20)
	t.check(jc.sector_updates == upd2, "S10 loop: standing still costs no band updates (idle)")
	t.check(scene.saver.save(state, false, true), "S10 scene: save")
	var gs2 := GameState1B.new(_db())
	t.check(scene.saver.load_into(gs2) == SaveService.Status.OK and gs2.journal10.circumnav_complete and gs2.journal10.antipode_reached
		and gs2.journal10.is_scanned("sky_leviathan"), "S10 scene: journal and milestones persist in SaveV3 journal_s10")
