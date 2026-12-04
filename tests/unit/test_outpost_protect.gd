extends RefCounted
## Phase 4M (closing 4L-II): protected placement around creature nests, rules only.
## Circle-vs-rotated-footprint test, the reason text, no cost spent on refusal, older saves with a
## structure on a nest: the load moves it to the nearest valid spot with its contents untouched.

var t


func run(runner) -> void:
	t = runner
	_geometry()
	_placement()
	_old_save_relocation()


func _geometry() -> void:
	var sq: Array[Vector2] = [Vector2(0, 0), Vector2(2, 0), Vector2(2, 2), Vector2(0, 2)]
	t.check(OutpostState.poly_touches_circle(sq, Vector2(1, 1), 0.1), "circle centre inside the footprint touches it")
	t.check(OutpostState.poly_touches_circle(sq, Vector2(3.0, 1), 1.1), "circle reaching an edge touches it")
	t.check(not OutpostState.poly_touches_circle(sq, Vector2(3.5, 1), 1.4), "circle 1.5 m from the edge does not")
	t.check(OutpostState.poly_touches_circle(sq, Vector2(3.0, 3.0), 1.5), "circle reaching a corner touches it")
	t.check(not OutpostState.poly_touches_circle(sq, Vector2(3.1, 3.1), 1.5), "circle just past a corner does not")


func _placement() -> void:
	var s := GameState1B.new()
	var circles := s.protected_areas("surface")
	var ids: Array = []
	for c in circles:
		ids.append(String(c.id))
	t.check(ids.has("nest_crystal_a") and ids.has("nest_forest_a") and ids.has("nest_reef_a"), "surface nests are protected", str(ids))
	t.check(s.protected_areas("underground_l1").size() == 1 and s.protected_areas("underground_l4").size() == 1, "underground nests are protected on their layer")
	var v := s.outpost.validate_placement("field_storage", Vector3(6.2, 0, 6.4), 0.0)
	t.check(not bool(v.ok) and String(v.reason).contains("Crystal nest"), "placement on the crystal nest refused with its reason", String(v.reason))
	var v4h := s.outpost.validate_placement("grow_bed", Vector3(4.6, 0, 7.6), 0.0)
	t.check(bool(v4h.ok), "the 4H yard Grow Bed spot (edge 1.07 m from the nest) stays valid", String(v4h.reason))
	s.bag.slots = 6
	s.bag.add("ore_cyan", 4)
	s.bag.add("ore_violet", 4)
	var r := s.outpost.place_module("field_storage", Vector3(6.2, 0, 6.4), 0.0, s.bag, s.locker)
	t.check(not bool(r.ok) and s.bag.count("ore_cyan") == 4 and s.bag.count("ore_violet") == 4 and s.outpost.structures.is_empty(),
		"refused placement spends nothing")
	# Underground: a nest in its layer room.
	var ln: Variant = CompanionState.nest_world_position(s.comp.reg.nest("nest_cavern_a"), s.ug.world_seed)
	t.check(ln is Vector3, "underground nest has a world position")
	if ln is Vector3:
		var vu := s.outpost.validate_placement("underground_shelter", ln, 0.0, "", "underground_l1")
		t.check(not bool(vu.ok) and String(vu.reason).contains("nest"), "underground placement on the nest refused", String(vu.reason))


func _old_save_relocation() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/saves/save_v3_4l2_nest_overlap.json"))
	var before: Dictionary = {}
	for e in d.outpost.structures:
		before[String(e.id)] = e
	var s := GameState1B.new()
	var errs := s.load_dict(d)
	t.check(errs.is_empty(), "older 4L-II save with structures on a nest loads", ", ".join(errs))
	var moved_ids: Array = []
	for m in s.relocated_on_load:
		moved_ids.append(String(m.id))
	moved_ids.sort()
	# op_2: Field Storage placed on the nest; op_1: the 4L-II fixture habitat whose wide footprint reaches the 1.0 m circle.
	t.check(moved_ids == ["op_1", "op_2"], "the structures touching the crystal nest are moved (storage on it, habitat edge)", str(s.relocated_on_load))
	t.check(s.outpost.blocking_structures().is_empty(), "nothing blocks a nest after the load")
	for m in s.relocated_on_load:
		var st: Dictionary = s.outpost.structures[String(m.id)]
		t.check((st.position as Vector3).distance_to(m.from) <= 9.0 and String(st.module_id) == String(m.module_id),
			"%s moved %.1f m, same module" % [String(m.id), (st.position as Vector3).distance_to(m.from)])
	# Contents untouched: the habitat keeps its residents, the jobs keep their sites.
	t.check(s.compx.jobs.size() == 2 and (s.compx._rec("op_1").assigned as Array).size() >= 1 and String(s.compx.jobs.values()[0].site) != "", "habitat residents and jobs kept")
	var unmoved := 0
	for sid in s.outpost.structures:
		var moved := false
		for m in s.relocated_on_load:
			moved = moved or String(m.id) == String(sid)
		if not moved:
			var p: Array = before[String(sid)].position
			unmoved += 1 if (s.outpost.structures[sid].position as Vector3).is_equal_approx(Vector3(p[0], p[1], p[2])) else 0
	t.check(unmoved == s.outpost.structures.size() - s.relocated_on_load.size(), "other structures stay where they were")
