extends RefCounted
## Phase 1B rules without scenes: content data, inventory, station timing,
## mining swing, roles, craft, two trips, Standard death, Beacon, Pod.

const DT := 1.0 / 60.0


func run(t) -> void:
	_content(t)
	_inventory(t)
	_station(t)
	_mining(t)
	_roles_and_trips(t)
	_craft_and_battery(t)
	_death_beacon_pod(t)
	_manifest_1b(t)


func _content(t) -> void:
	var db := ContentDB.load_default()
	t.check(db.is_valid(), "content_1b + tuning_1b validate", ", ".join(db.errors))
	t.check(db.has_item("ore_cyan") and db.has_item("ore_violet") and db.has_item("battery"), "items have stable IDs")
	t.check(db.recipe("craft_battery").station_id == "battery_station", "recipe uses the single station")
	var bad := db.content.duplicate(true)
	bad.recipes.append({"id": "craft_battery", "station_id": "nowhere", "inputs": [{"item_id": "ghost", "count": -1}],
		"output": {"item_id": "battery", "count": 1}, "duration_ms": 0})
	var bad_db := ContentDB.from_dictionaries(bad, db.tuning)
	t.check(not bad_db.is_valid(), "duplicate recipe id / unknown station / bad input rejected", ", ".join(bad_db.errors))
	t.check(bad_db.errors.size() >= 3, "each content problem reported", str(bad_db.errors.size()))


func _inventory(t) -> void:
	var db := ContentDB.load_default()
	var bag := Inventory.new(db, 3)
	t.check(bag.add("ore_cyan", 5) == 0, "5 cyan fill 2 stacks (max 4)")
	t.check(bag.stacks.size() == 2, "cyan split into 4 + 1", str(bag.to_array()))
	t.check(bag.add("ore_violet", 3) == 1, "last slot takes a full violet stack (2); 1 returned")
	t.check(bag.space_for("battery") == 0, "full bag has no room for a new item")
	t.check(not bag.remove({"ore_cyan": 9}), "over-remove refused")
	t.check(bag.count("ore_cyan") == 5, "failed remove changes nothing")
	t.check(not bag.remove({"ore_cyan": -1}), "negative remove refused")
	t.check(bag.remove({"ore_cyan": 5}) and bag.count("ore_cyan") == 0, "exact remove clears stacks")
	var errs := Inventory.new(db, 3).load_array([{"item_id": "ore_cyan", "count": 0}, {"item_id": "ghost", "count": 1}])
	t.check(errs.size() == 2, "load rejects zero count and unknown ID", ", ".join(errs))


func _station(t) -> void:
	var st := BatteryStationModel.new().configure({"id": "battery_station", "first_unit_ms": 8000, "period_ms": 18000, "capacity": 3})
	st.start()
	var produced_at: Array[float] = []
	var time := 0.0
	for i in 60 * 120:
		time += DT
		if st.tick(DT) > 0:
			produced_at.append(time)
	t.check(produced_at.size() == 3, "station stops at capacity 3", str(produced_at))
	t.near(produced_at[0], 8.0, DT * 1.5, "first unit at ~8 s")
	t.near(produced_at[1] - produced_at[0], 18.0, DT * 1.5, "then every 18 s")
	t.check(st.stored == 3 and st.tick(10.0) == 0, "full station produces nothing more")
	t.check(st.collect(2) == 2 and st.stored == 1, "collect takes what was asked")
	# Pause / resume keeps remaining time.
	var s2 := BatteryStationModel.new()
	s2.start()
	s2.tick(5.0)
	s2.pause()
	var left := s2.time_left_ms
	s2.tick(100.0)
	t.near(s2.time_left_ms, left, 0.001, "paused station does not advance")
	s2.start()
	s2.tick(2.9)
	t.check(s2.stored == 0, "resumed station continues remaining time (not done yet)")
	s2.tick(0.2)
	t.check(s2.stored == 1, "resumed station finishes at 8 s total running time")
	var s3 := BatteryStationModel.new()
	t.check(not s3.load_dict({"station_id": "battery_station", "running": false, "stored": 9, "time_left_ms": 100}).is_empty(),
		"stored over capacity rejected on load")


func _mining(t) -> void:
	var m := MiningAction.new("n", 250, 510)
	var hits := 0
	var ticks := 0
	while m.is_active() and ticks < 200:
		if m.tick(DT) == MiningAction.Result.HIT:
			hits += 1
			t.near(m.elapsed_ms, 250.0, DT * 1000.0, "strike lands at ~250 ms")
		ticks += 1
	t.check(hits == 1, "one strike per swing")
	t.near(ticks * DT, 0.51, DT * 1.5, "swing ends at 510 ms")
	t.check(m.tick(DT) == MiningAction.Result.DONE and not m.cancel(), "finished swing cannot hit or cancel")
	var c := MiningAction.new("n", 250, 510)
	c.tick(0.1)
	t.check(c.cancel(), "cancel before strike")
	t.check(c.tick(1.0) == MiningAction.Result.CANCELLED, "cancelled swing never strikes")
	var late := MiningAction.new("n", 250, 510)
	late.tick(0.3)
	t.check(not late.cancel(), "cannot cancel after the strike landed")


func _roles_and_trips(t) -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	t.check(s.pet_status == "ship" and s.pet_role() == "none", "pet starts resting on ship")
	t.check(s.assign_role("follow", false) != "", "role cannot be set off-ship")
	t.check(s.assign_role("work", true) == "" and s.pet_status == "working" and s.station.running, "Work runs station")
	t.check(s.assign_role("follow", true) == "" and s.pet_status == "following" and not s.station.running,
		"Follow pauses station (one role at a time)")
	s.shortcut_open = true
	s.assign_role("work", true)
	t.check(not s.shortcut_open, "choosing Work re-seals the shortcut")
	s.assign_role("follow", true)
	# Trip 1 (follow) via shortcut.
	s.set_location("planet")
	t.check(s.trip.active and s.trip.role == "follow", "trip starts when leaving the ship")
	s.note_route("shortcut")
	t.check(s.mine_hit("violet_field_a") == "", "mine violet")
	s.set_location("ship")
	var dep := s.deposit()
	t.check(dep.trip_completed and s.trips.size() == 1, "depositing violet completes trip 1")
	t.check(s.locker.count("ore_violet") == 1 and s.bag.count("ore_violet") == 0, "violet moved bag -> locker")
	t.check(s.objective().contains("try Work"), "objective asks for the other role", s.objective())
	t.check(not s.deposit().trip_completed, "depositing again completes nothing")
	# 4X P2: selecting the asked-for role answers the step; the pad instruction must not stay up.
	s.assign_role("work", true)
	t.check(s.objective().contains("Head north") and not s.objective().contains("try Work"), "after selecting Work the objective points at the trip", s.objective())
	s.assign_role("follow", true)
	t.check(s.objective().contains("try Work"), "back on Follow the objective asks for Work again", s.objective())
	# Trip 2 (work) via detour.
	s.assign_role("work", true)
	s.set_location("planet")
	s.note_route("detour")
	s.mine_hit("violet_field_b")
	s.set_location("ship")
	s.deposit()
	t.check(s.trips.size() == 2 and s.trips[1].role == "work" and s.trips[1].routes == ["detour"], "trip 2 recorded with Work + detour")
	t.check(s.demo_complete(), "both roles tried -> demo complete")


func _craft_and_battery(t) -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	t.check(s.craft("craft_battery") != "", "craft refused without ore")
	t.check(s.bag.is_empty() and s.locker.is_empty(), "failed craft creates nothing")
	s.bag.add("ore_cyan", 1)
	s.locker.add("ore_cyan", 1)
	t.check(s.craft("craft_battery") == "", "craft uses bag + locker ore")
	t.check(s.bag.count("battery") == 1 and s.bag.count("ore_cyan") == 0 and s.locker.count("ore_cyan") == 0,
		"2 cyan -> 1 battery, no negatives")
	# Station collect respects bag room.
	s.assign_role("work", true)
	for i in 60 * 30:
		s.tick(DT)
	t.check(s.station.stored == 2, "30 s of Work -> 2 cells", str(s.station.stored))
	t.check(s.collect_station() == 2 and s.bag.count("battery") == 3, "collect into bag")
	s.bag.add("ore_cyan", 8)   # fills the two free slots -> no room for cells
	s.tick(60.0)
	s.tick(60.0)
	t.check(s.collect_station() == 0 and s.station.stored >= 1, "full bag leaves cells at the station")
	s.bag.remove({"ore_cyan": 8})
	# Flashlight drain and cells (no cells carried -> it switches off).
	var cells := s.bag.count("battery")
	s.bag.remove({"battery": cells})
	s.flashlight_charge = 2.0
	s.set_flashlight(true)
	var ev := {}
	for i in 60 * 3:
		ev = s.tick(DT)
		if ev.flashlight_empty:
			break
	t.check(not s.flashlight_on and s.flashlight_charge == 0.0, "flashlight switches off when empty with no cells")
	s.bag.add("battery", cells)
	t.check(s.set_flashlight(true) and s.flashlight_charge > 20.0, "turning on with no charge inserts a cell")
	t.check(s.bag.count("battery") == 2, "one cell consumed")
	# Running dry while on swaps in a carried cell without switching off.
	s.flashlight_charge = 0.5
	var auto := false
	for i in 60:
		var e := s.tick(DT)
		auto = auto or e.auto_cell
	t.check(auto and s.flashlight_on and s.bag.count("battery") == 1, "empty while on -> next cell swaps in, light stays on")


func _death_beacon_pod(t) -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	s.assign_role("follow", true)
	s.set_location("planet")
	s.bag.add("ore_violet", 1)
	s.bag.add("ore_cyan", 2)
	var r := s.die(Vector3(1, 0, -5), Vector3(2, 0.6, -5), Vector3(0, 0.45, 16))
	t.check(r.beacon == "created" and s.beacon != null and s.bag.is_empty(), "first death drops field items into a Beacon")
	t.check(r.pod and s.pet_status == "in_pod" and s.pod_position == Vector3(2, 0.6, -5), "following pet -> Pod at its position")
	t.check(s.hp == s.max_hp and s.location == "ship", "respawn at ship with full HP")
	t.check(s.tools.has("mining_tool") and s.tools.has("flashlight"), "basic tools kept")
	t.check(s.assign_role("work", true) != "", "cannot reassign a pet that is in a Pod")
	# Second death while the Beacon is still out.
	s.bag.add("ore_cyan", 3)
	var r2 := s.die(Vector3(5, 0, 0), Vector3.ZERO, Vector3(0, 0.45, 16))
	t.check(r2.beacon == "kept" and s.bag.count("ore_cyan") == 3, "repeat death keeps old Beacon and this run's items")
	t.check(s.beacon.position == Vector3(1, 0, -5) and s.beacon.loot.size() == 2, "old Beacon unchanged")
	t.check(not r2.pod and s.pod_position == Vector3(2, 0.6, -5), "existing Pod kept")
	# Full bag: partial recovery.
	s.bag.add("battery", 3)    # slots: cyan(3), battery(3) -> 1 free slot
	var rec := s.recover_beacon()
	var total_before := 3
	t.check(not rec.cleared and rec.remaining > 0, "full bag takes what fits, rest stays in Beacon", str(rec))
	var violet_in_bag := s.bag.count("ore_violet")
	var cyan_in_bag := s.bag.count("ore_cyan")
	var beacon_total := 0
	for st in s.beacon.loot:
		beacon_total += int(st.count)
	t.check(violet_in_bag + cyan_in_bag - 3 + beacon_total == total_before, "no item duplicated or lost in partial recovery")
	var again := s.recover_beacon()
	t.check(again.moved.is_empty() and s.bag.count("ore_violet") == violet_in_bag, "recovering again with a full bag adds nothing")
	s.bag.remove({"battery": 3})
	s.recover_beacon()
	t.check(s.beacon == null, "Beacon cleared once everything is taken")
	t.check(s.release_pod() and s.pet_status == "following" and s.pod_position == null, "Pod releases pet to Follow")
	t.check(not s.release_pod(), "Pod can only be opened once")
	# Pet working on ship is unaffected by death.
	var w := GameState1B.new()
	w.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	w.assign_role("work", true)
	w.bag.add("ore_cyan", 1)
	var rw := w.die(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	t.check(not rw.pod and w.pet_status == "working" and w.station.running, "working pet keeps working after a death")


func _manifest_1b(t) -> void:
	var m := SpriteManifest.load_from(SpriteManifest.PHASE_1B_PATH, false, SpriteManifest.PHASE_1B_ROOT)
	t.check(m.is_valid(), "1B manifest validates", ", ".join(m.errors))
	var reference_only := ["ship/hull", "ship/roof", "ship/deck", "ship/ramp", "forest/forest_soil", "set/pond_water"]
	var missing := PackedStringArray()
	for key: String in m.asset_keys():
		if reference_only.has(key):
			t.check(not ResourceLoader.exists(m.asset_path(key)), "reference-only %s not shipped" % key)
			continue
		if m.texture(key) == null:
			missing.append(key)
	t.check(missing.is_empty(), "every runtime 1B PNG loads (42)", ", ".join(missing))
	t.check(Array(m.frame_keys("player_mine")) == ["player/mine_01", "player/mine_02", "player/mine_03", "player/mine_04"],
		"mine frame order from manifest")
	var mine_ms := 0.0
	for ms in m.frame_durations_ms("player_mine"):
		mine_ms += ms
	t.near(mine_ms, 510.0, 0.01, "mine clip 510 ms matches tuning total_ms")
	t.check(m.event_at_ms("mine_impact") == 250 and m.event_animation("mine_impact") == "vfx_mining", "mine_impact at 250 ms -> vfx_mining")
	t.check(m.icon_texture("ore_violet") != null and m.icon_texture("battery") != null, "item icons resolve by ID")
	t.check(m.sprite_offset("pet/hover_01") == Vector2.ZERO and m.sprite_offset("forest/ore_cyan") == Vector2(0, 196),
		"pivots: pet centre, prop base [256,452] -> (0,196)")
