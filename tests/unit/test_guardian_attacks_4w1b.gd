extends RefCounted
## Phase 4W-01B Guardian attack rules (no scene): data integrity (3 Guardians x 3 attack families, every attack telegraphed,
## heavy attacks recover with a weak point), shape hit tests (inside / outside / edges), limited tracking, deterministic
## scheduling with range rules, difficulty profiles (Explorer / Standard / Hardcore differ), zone layouts always leave an
## escape route, no attack covers a whole arena.

var t

const ARENAS := {
	"vespara": Rect2(-14.4, -12.4, 8.0, 6.6),   # the nest clearing (4W-01B; GuardianController.ARENAS)
	"kryolith": Rect2(44.5, -16.5, 15.0, 11.0),
	"neravoss": Rect2(44.5, -80.5, 19.0, 15.0),
}


func run(runner) -> void:
	t = runner
	_data()
	_shapes()
	_tracking()
	_scheduling()
	_difficulty()
	_zones_escape()
	_arena_coverage()
	_grid()


func _data() -> void:
	var ids := {}
	for gid in ["vespara", "kryolith", "neravoss"]:
		var atk := GuardianAttacks4W.attack_ids(gid)
		t.check(atk.size() == 3, "%s has three attack families %s" % [gid, str(atk)])
		var heavy := 0
		var ok := true
		for aid in atk:
			ids[aid] = gid
			var a := GuardianAttacks4W.attack_def(gid, aid)
			ok = ok and float(a.get("telegraph_s", 0.0)) >= 0.75 and float(a.get("recover_s", 0.0)) > 0.0 and float(a.get("execute_s", 0.0)) > 0.0
			if bool(a.get("heavy", false)):
				heavy += 1
		t.check(ok, "%s: every attack has a telegraph >= 0.75 s, an execute window and a recovery" % gid)
		t.check(heavy >= 1, "%s: at least one heavy attack (weak point after it)" % gid)
		var own := true
		for ph in [1, 2, 3]:
			for aid in GuardianAttacks4W.pattern(gid, ph):
				own = own and atk.has(aid)
		t.check(own, "%s: every pattern entry is one of its own attacks" % gid)
		var all3 := {}
		for ph in [1, 2, 3]:
			for aid in GuardianAttacks4W.pattern(gid, ph):
				all3[aid] = true
		t.check(all3.size() == 3, "%s: all three families appear by phase 3 %s" % [gid, str(all3.keys())])
		t.check(GuardianAttacks4W.pattern(gid, 1).size() < GuardianAttacks4W.pattern(gid, 3).size(), "%s: phase 1 is simpler than phase 3" % gid)
	t.check(ids.size() == 9, "nine distinct attack ids across the three Guardians")


func _shapes() -> void:
	var r := GuardianAttacks4W.rect(Vector2(0, 0), Vector2(1, 0), 6.0, 1.0)
	t.check(GuardianAttacks4W.contains(r, Vector2(3, 0.9)) and not GuardianAttacks4W.contains(r, Vector2(3, 1.1)), "lane: 0.9 m off the line is inside, 1.1 m outside")
	t.check(GuardianAttacks4W.contains(r, Vector2(6.0, 0)) and not GuardianAttacks4W.contains(r, Vector2(6.2, 0)), "lane: ends at its length")
	t.check(GuardianAttacks4W.contains(r, Vector2(-0.5, 0)) and not GuardianAttacks4W.contains(r, Vector2(-0.8, 0)), "lane: covers the Guardian body (0.6 m behind), not more")
	var f := GuardianAttacks4W.fan(Vector2.ZERO, Vector2(0, 1), 3.6, deg_to_rad(60.0))
	t.check(GuardianAttacks4W.contains(f, Vector2(0, 3.5)) and GuardianAttacks4W.contains(f, Vector2(sin(deg_to_rad(55)) * 3, cos(deg_to_rad(55)) * 3)), "fan: inside along the axis and at 55 deg")
	t.check(not GuardianAttacks4W.contains(f, Vector2(sin(deg_to_rad(65)) * 3, cos(deg_to_rad(65)) * 3)) and not GuardianAttacks4W.contains(f, Vector2(0, -2)) and not GuardianAttacks4W.contains(f, Vector2(0, 3.7)), "fan: outside at 65 deg, behind, and past its radius")
	var c := GuardianAttacks4W.circle(Vector2(1, 1), 4.2)
	t.check(GuardianAttacks4W.contains(c, Vector2(1, 5.1)) and not GuardianAttacks4W.contains(c, Vector2(1, 5.3)), "disk: radius edge")
	var rg := GuardianAttacks4W.ring(Vector2.ZERO, 4.2, 7.2)
	t.check(not GuardianAttacks4W.contains(rg, Vector2(2, 0)) and GuardianAttacks4W.contains(rg, Vector2(5, 0)) and not GuardianAttacks4W.contains(rg, Vector2(7.5, 0)), "ring: safe inside the inner radius and outside the outer one")


func _tracking() -> void:
	var d := GuardianAttacks4W.rotate_toward(Vector2(1, 0), Vector2(0, 1), deg_to_rad(30.0))
	t.check(absf(rad_to_deg(Vector2(1, 0).angle_to(d)) - 30.0) < 0.01, "tracking turns at most the allowed angle per step")
	var d2 := GuardianAttacks4W.rotate_toward(Vector2(1, 0), Vector2(1, 0.01), deg_to_rad(30.0))
	t.check(d2.angle_to(Vector2(1, 0.01)) < 0.001, "tracking reaches a close target exactly")
	# a lane that tracks at 110 deg/s for half of 0.95 s cannot follow an explorer who moved 90 deg around the Guardian
	var a := GuardianAttacks4W.attack_def("vespara", "claw_rush")
	var max_turn := rad_to_deg(GuardianAttacks4W.turn_rate(a, GuardianAttacks4W.profile("standard"))) * GuardianAttacks4W.telegraph_s(a, GuardianAttacks4W.profile("standard")) * float(a.track_frac)
	t.check(max_turn < 60.0, "Claw Rush can turn %.0f deg before it commits (< 60): a sideways step escapes" % max_turn)


func _scheduling() -> void:
	var seq1: Array = []
	var seq2: Array = []
	for run_i in 2:
		var cursor := 0
		var seq: Array = seq1 if run_i == 0 else seq2
		for i in 8:
			var p := GuardianAttacks4W.pick_attack("vespara", 2, cursor, 5.0)
			seq.append(p.id)
			cursor = int(p.cursor)
	t.check(seq1 == seq2 and seq1.size() == 8, "attack scheduling is deterministic %s" % str(seq1))
	t.check(not seq1.has("sweeping_claw"), "Sweeping Claw is skipped out of its 3.8 m reach (at 5 m)")
	var p_close := GuardianAttacks4W.pick_attack("vespara", 1, 0, 1.0)
	t.check(String(p_close.id) == "sweeping_claw", "point blank: Claw Rush (min 2 m) is skipped for the Sweeping Claw (%s)" % p_close.id)
	var p_far := GuardianAttacks4W.pick_attack("vespara", 1, 0, 30.0)
	t.check(String(p_far.id) == "", "nothing reaches 30 m: the Guardian closes in instead")
	var p_k := GuardianAttacks4W.pick_attack("kryolith", 1, 0, 9.0)
	t.check(String(p_k.id) == "resonance_beam", "Kryolith at 9 m: beam (the quake only reaches 6 m)")


func _difficulty() -> void:
	var ex := GuardianAttacks4W.profile("explorer")
	var st := GuardianAttacks4W.profile("standard")
	var hc := GuardianAttacks4W.profile("hardcore")
	var a := GuardianAttacks4W.attack_def("neravoss", "tidal_charge")
	t.check(GuardianAttacks4W.telegraph_s(a, ex) > GuardianAttacks4W.telegraph_s(a, st) and GuardianAttacks4W.telegraph_s(a, st) > GuardianAttacks4W.telegraph_s(a, hc), "telegraph time: Explorer > Standard > Hardcore")
	t.check(GuardianAttacks4W.damage_out(a, ex) == 1 and GuardianAttacks4W.damage_out(a, st) == 2 and GuardianAttacks4W.damage_out(a, hc) == 3, "heavy Tidal Charge damage 1 / 2 / 3")
	var light := GuardianAttacks4W.attack_def("vespara", "sweeping_claw")
	t.check(GuardianAttacks4W.damage_out(light, ex) == 1 and GuardianAttacks4W.damage_out(light, hc) == 1, "light attacks stay 1 in every mode")
	t.check(GuardianAttacks4W.damage_out(GuardianAttacks4W.attack_def("neravoss", "current_surge"), hc) == 0, "Current Surge deals no damage (displacement only)")
	var z := GuardianAttacks4W.attack_def("kryolith", "crystal_eruption")
	t.check(GuardianAttacks4W.zone_count(z, 3, ex) < GuardianAttacks4W.zone_count(z, 3, hc), "hazard count: Explorer fewer, Hardcore more")
	t.check(GuardianAttacks4W.telegraph_s(GuardianAttacks4W.attack_def("vespara", "sweeping_claw"), hc) >= 0.6, "Hardcore never shortens a telegraph below 0.6 s")
	t.check(GuardianAttacks4W.profile("unknown_mode") == st, "unknown difficulty falls back to Standard")


func _zones_escape() -> void:
	var worst := INF
	var all_ok := true
	for gid in ["vespara", "kryolith"]:
		var aid := "spore_bloom" if gid == "vespara" else "crystal_eruption"
		var a := GuardianAttacks4W.attack_def(gid, aid)
		var arena: Rect2 = ARENAS[gid]
		for seq in 12:
			for px in [0.15, 0.5, 0.85]:
				for pz in [0.15, 0.5, 0.85]:
					var player := arena.position + arena.size * Vector2(px, pz)
					var boss := arena.get_center()
					var n := GuardianAttacks4W.zone_count(a, 3, GuardianAttacks4W.profile("hardcore"))
					var reach := 4.5 * GuardianAttacks4W.telegraph_s(a, GuardianAttacks4W.profile("hardcore")) * 0.8
					var pts := GuardianAttacks4W.place_zones(player, boss, arena, n, float(a.zone_radius), float(a.spacing_m), seq, reach)
					var shapes: Array = []
					for c in pts:
						shapes.append(GuardianAttacks4W.circle(c, float(a.zone_radius)))
					var esc = GuardianAttacks4W.escape_point(shapes, player, arena, reach)
					if esc == null:
						all_ok = false
					else:
						worst = minf(worst, reach - (esc as Vector2).distance_to(player))
	t.check(all_ok, "Spore Bloom / Crystal Eruption leave a reachable free point for every tested layout (27 positions x 12 attacks, Hardcore counts)")
	t.check(worst >= 0.0, "the escape point is always within the walk distance of the telegraph (margin %.1f m)" % worst)


func _arena_coverage() -> void:
	for gid in ["vespara", "kryolith", "neravoss"]:
		var arena: Rect2 = ARENAS[gid]
		var area := arena.size.x * arena.size.y
		for aid in GuardianAttacks4W.attack_ids(gid):
			var a := GuardianAttacks4W.attack_def(gid, aid)
			var s: Dictionary
			match String(a.shape):
				"rect":
					s = GuardianAttacks4W.rect(Vector2.ZERO, Vector2(1, 0), maxf(float(a.get("fixed_length", 0.0)), float(a.get("max_length", 0.0))), float(a.half_width))
				"fan":
					s = GuardianAttacks4W.fan(Vector2.ZERO, Vector2(1, 0), float(a.radius), deg_to_rad(float(a.half_angle_deg)))
				"circle", "quake":
					s = GuardianAttacks4W.circle(Vector2.ZERO, float(a.radius))
				"zones":
					s = GuardianAttacks4W.circle(Vector2.ZERO, float(a.zone_radius))
			var frac := GuardianAttacks4W.area(s) / area
			if String(a.shape) == "zones":
				frac *= 4.0
			t.check(frac < 0.5, "%s %s covers %.0f%% of the arena (< 50%%)" % [gid, aid, frac * 100.0])
			if String(a.shape) == "quake":
				# second wave: a ring; the disk inside it (where the first wave hit) is safe again, so the two waves are
				# dodged by timing (out, then back in), never by one unavoidable area
				t.check(float(a.radius) >= 3.0 and float(a.ring_outer) - float(a.radius) <= 3.5 and float(a.wave_delay_s) >= 0.5,
					"%s quake: ring wave leaves a %.1f m safe disk and comes %.1f s after the first wave" % [gid, float(a.radius), float(a.wave_delay_s)])


## Walkability grid: walls / spires are never an escape point, the way there is clear, lanes stop at a spire.
func _grid() -> void:
	t.check(GuardianAttacks4W.data().has("max_hazards"), "grid tests: data loaded")
	var arena := Rect2(0.0, 0.0, 10.0, 8.0)
	var g := GuardianAttacks4W.make_grid(arena, 0.5)
	t.check(int(g.c) == 21 and int(g.r) == 17 and GuardianAttacks4W.free_fraction(g) == 1.0, "an empty grid is 21 x 17 cells, all free")
	# a spire of radius ~1 m at (5, 4) and a wall along x <= 1.0
	for cz in int(g.r):
		for cx in int(g.c):
			var p := GuardianAttacks4W.grid_cell_pos(g, cx, cz)
			if p.distance_to(Vector2(5.0, 4.0)) <= 1.0 or p.x <= 1.0:
				GuardianAttacks4W.grid_set(g, cx, cz, true)
	t.check(not GuardianAttacks4W.grid_free(g, Vector2(5.0, 4.0)) and GuardianAttacks4W.grid_free(g, Vector2(7.5, 4.0)) and not GuardianAttacks4W.grid_free(g, Vector2(0.5, 4.0)), "solid cells: spire and wall solid, open floor free")
	t.check(not GuardianAttacks4W.grid_free(g, Vector2(-3.0, 4.0)), "outside the scanned arena counts as not free")
	t.check(not GuardianAttacks4W.path_free(g, Vector2(3.0, 4.0), Vector2(7.0, 4.0)) and GuardianAttacks4W.path_free(g, Vector2(3.0, 1.5), Vector2(7.0, 1.5)), "path_free: through the spire blocked, beside it clear")
	var ln := GuardianAttacks4W.lane_length(g, Vector2(2.5, 4.0), Vector2(1.0, 0.0), 9.0, arena)
	t.check(ln >= 1.5 and ln <= 1.75, "a lane toward the spire stops in front of it (%.2f m of 9)" % ln)
	var ln2 := GuardianAttacks4W.lane_length(g, Vector2(2.5, 1.5), Vector2(1.0, 0.0), 12.0, arena)
	t.check(ln2 >= 7.0 and ln2 <= 8.0, "a clear lane stops at the arena edge (%.2f m of 12)" % ln2)
	t.check(is_equal_approx(GuardianAttacks4W.lane_length({}, Vector2(2.5, 1.5), Vector2(1.0, 0.0), 6.0, Rect2(-50, -50, 100, 100)), 6.0), "no grid, open arena: full lane length")
	# player pressed against the spire's west side, a disk around them: the escape point is free and reachable
	var shapes: Array = [GuardianAttacks4W.circle(Vector2(3.6, 4.0), 1.4)]
	var esc = GuardianAttacks4W.escape_point(shapes, Vector2(3.6, 4.0), arena, 4.0, Vector2.ZERO, g)
	t.check(esc != null and GuardianAttacks4W.grid_free(g, esc) and GuardianAttacks4W.path_free(g, Vector2(3.6, 4.0), esc) and not GuardianAttacks4W.inside_any(shapes, esc),
		"escape point with a grid is free, reachable in a straight line and outside the marked area (%s)" % str(esc))
	var pts := GuardianAttacks4W.place_zones(Vector2(3.6, 4.0), Vector2(8.0, 4.0), arena, 3, 1.3, 3.0, 2, 3.5, g)
	var zs: Array = []
	var zones_free := true
	for c in pts:
		zs.append(GuardianAttacks4W.circle(c, 1.3))
		zones_free = zones_free and GuardianAttacks4W.grid_free(g, c) or c == GuardianAttacks4W.clamp_to_arena(Vector2(3.6, 4.0), arena, 0.65)
	t.check(zones_free and GuardianAttacks4W.escape_point(zs, Vector2(3.6, 4.0), arena, 3.5, Vector2.ZERO, g) != null, "zones placed with a grid avoid solid cells and keep an escape (%d zones)" % pts.size())

