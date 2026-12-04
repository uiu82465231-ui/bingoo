extends SceneTree
## Phase 4M stress run on the rules layer (headless, no rendering):
##   godot --headless --path . -s res://tools/qa/stress_industry_4m.gd -- [minutes]
## For small (1 line), medium (8) and large (24) factories it runs N minutes of
## game time in 100 ms steps, topping ore and fuel up every 10 s, and reports:
##   - build size (buildings, belts, items in flight)
##   - CPU cost per simulated second (mean, p95, worst) and per step
##   - conservation: ore in = ore left + 2 x fragments (nothing made from nothing)
##   - energy: used <= generated + battery discharge (no phantom energy)
##   - determinism: a second identical run ends in the same to_dict()
##   - save mid-run, load into a fresh state, continue: same end state
## These numbers are CPU cost of the industry rules only. They are NOT a GPU
## or frame-rate benchmark (see tools/qa/benchmark_4m.gd for the scene).

const L := preload("res://tools/qa/industry_layouts_4m.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var minutes := float(args[0]) if args.size() > 0 else 5.0
	var ok := true
	print("=== Phase 4M industry stress (rules layer, headless CPU; not a GPU benchmark) ===")
	print("game time per size: %.1f min, step 100 ms" % minutes)
	for size in ["small", "medium", "large"]:
		var r := _one(size, int(L.SIZES[size]), int(minutes * 60000.0), true)
		var r2 := _one(size, int(L.SIZES[size]), int(minutes * 60000.0), false)
		var det: bool = r.hash == r2.hash
		var good: bool = r.conserved and r.energy_ok and det and r.resume_ok and int(r.lines) == int(L.SIZES[size])
		ok = ok and good
		print("%-6s lines=%d buildings=%d belts=%d | cpu per game-second mean=%.3f ms p95=%.3f ms worst=%.3f ms (%.1f us/step) | crafted=%d moved=%d | conserved=%s energy_ok=%s deterministic=%s save-resume=%s => %s" % [
			size, int(r.lines), int(r.buildings), int(r.belts), float(r.mean_ms), float(r.p95_ms), float(r.worst_ms), float(r.us_step),
			int(r.crafted), int(r.moved), str(r.conserved), str(r.energy_ok), str(det), str(r.resume_ok), "PASS" if good else "FAIL"])
	print("STRESS 4M RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)


func _one(size: String, lines: int, game_ms: int, timed: bool) -> Dictionary:
	var g := GameState1B.new()
	var placed: Array = L.build(g, lines)
	var I := g.ind
	var ore_in := 0
	var fuel_in := 0
	var per_sec: Array[float] = []
	var resume_ok := true
	var half := game_ms / 2
	var snap := {}
	var t := 0
	while t < game_ms:
		if t % 10000 == 0:
			for ln in placed:
				var a: Dictionary = L.feed(g, ln, 6, 1)
				ore_in += int(a.ore_cyan)
				fuel_in += int(a.bio_fuel_cell)
		if t == half and timed:
			snap = {"save": I.to_dict(), "outpost": g.outpost.to_dict(), "ore_in": ore_in}
		var t0 := Time.get_ticks_usec()
		I.tick_ms(1000)
		per_sec.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		t += 1000
	var end := I.to_dict()
	# Save mid-run -> fresh state -> replay the second half with the same feeds.
	if timed and not snap.is_empty():
		var g2 := GameState1B.new()
		L.unlock_all(g2)
		# Same outpost structures (the industry block references them by id).
		g2.outpost.load_dict(JSON.parse_string(JSON.stringify(snap.outpost)))
		var errs: PackedStringArray = g2.ind.load_dict(JSON.parse_string(JSON.stringify(snap.save)))
		if not errs.is_empty():
			resume_ok = false
			print("  resume load errors: %s" % str(errs))
		else:
			var t2 := half
			while t2 < game_ms:
				if t2 % 10000 == 0 and t2 != half:   # the feed at `half` is already in the snapshot
					for ln in placed:
						L.feed(g2, ln, 6, 1)
				g2.ind.tick_ms(1000)
				t2 += 1000
			resume_ok = JSON.stringify(g2.ind.to_dict()) == JSON.stringify(end)
	var tot := I.total_items()
	# Ore inside a running crusher cycle was taken at cycle start and is not in any inventory yet.
	var in_cycle := 0
	for sid in I.ent:
		if I.kind_of(String(sid)) == "machine" and int(I.ent[sid].progress_ms) > 0:
			in_cycle += int(I.recipe(String(I.ent[sid].recipe)).inputs.get("ore_cyan", 0))
	var conserved := int(tot.get("ore_cyan", 0)) + 2 * int(tot.get("crystal_fragment", 0)) + in_cycle == ore_in
	var energy_ok := int(I.stats.used_j) + int(I.stats.charged_j) <= int(I.stats.gen_j) + int(I.stats.discharged_j)
	per_sec.sort()
	var mean := 0.0
	for v in per_sec:
		mean += v
	mean /= maxf(1.0, float(per_sec.size()))
	var belts := 0
	for sid in I.ent:
		if I.kind_of(String(sid)) == "conveyor":
			belts += 1
	if not conserved:
		print("  %s conservation: ore_in=%d totals=%s" % [size, ore_in, str(tot)])
	return {"lines": placed.size(), "buildings": I.ent.size(), "belts": belts, "mean_ms": mean,
		"p95_ms": per_sec[int(per_sec.size() * 0.95)] if not per_sec.is_empty() else 0.0,
		"worst_ms": per_sec[per_sec.size() - 1] if not per_sec.is_empty() else 0.0,
		"us_step": mean * 1000.0 / 10.0, "crafted": int(I.stats.crafted), "moved": int(I.stats.moved),
		"conserved": conserved, "energy_ok": energy_ok, "resume_ok": resume_ok, "hash": JSON.stringify(end).hash()}
