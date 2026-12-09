extends RefCounted
## Phase 4V-III V3-08: survival numbers measured from the real state (GameState1B.tick), per difficulty.
## Asserts the relationships the design states (Explorer 0.5x drain, Hardcore 1.5x) and prints the seconds it measured.

var t


func run(runner) -> void:
	t = runner
	_drain()
	_oxygen_and_light()


func _started(diff: String) -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.p2.difficulty = diff
	gs.route.gather("route_fruit_a", gs.bag)   # the drain starts with the first route resource
	return gs


func _seconds_to_zero(gs: GameState1B, which: String, cap_s := 4000) -> int:
	for s in cap_s:
		gs.tick(1.0)
		if (gs.route.hunger if which == "hunger" else gs.route.thirst) <= 0.0:
			return s + 1
	return -1


func _drain() -> void:
	var fresh := GameState1B.new(ContentDB.load_default())
	fresh.tick(60.0)
	t.check(fresh.route.hunger == 80.0 and fresh.route.thirst == 70.0, "4V-III S: before the first route resource nothing drains (hunger %.0f, thirst %.0f after 60 s)" % [fresh.route.hunger, fresh.route.thirst])
	var res := {}
	for diff in ["explorer", "standard", "hardcore"]:
		var gs := _started(diff)
		var h := await _sync(_seconds_to_zero(gs, "hunger"))
		var gs2 := _started(diff)
		var th := _seconds_to_zero(gs2, "thirst")
		res[diff] = {"hunger_to_0_s": h, "thirst_to_0_s": th}
		t.check(h > 0 and th > 0, "4V-III S: %s: hunger 80 -> 0 in %d s, thirst 70 -> 0 in %d s" % [diff, h, th])
	var r: Dictionary = res
	t.check(absi(int(r.standard.hunger_to_0_s) - 400) <= 2 and absi(int(r.standard.thirst_to_0_s) - 200) <= 2, "4V-III S: Standard = 400 s of food and 200 s of water from the start values")
	t.check(absi(int(r.explorer.hunger_to_0_s) - 2 * int(r.standard.hunger_to_0_s)) <= 2 and absi(int(r.explorer.thirst_to_0_s) - 2 * int(r.standard.thirst_to_0_s)) <= 2, "4V-III S: Explorer lasts twice as long (x0.5 drain)")
	t.check(absi(int(r.hardcore.hunger_to_0_s) * 3 - 2 * int(r.standard.hunger_to_0_s)) <= 4 and absi(int(r.hardcore.thirst_to_0_s) * 3 - 2 * int(r.standard.thirst_to_0_s)) <= 4, "4V-III S: Hardcore lasts two thirds as long (x1.5 drain)")
	# at zero: slower, never hurt
	var gz := _started("standard")
	gz.tick(1200.0)
	t.check(gz.route.hunger == 0.0 and gz.route.thirst == 0.0 and gz.route.speed_factor() == 0.8 and gz.deaths == 0, "4V-III S: at 0 / 0 after 20 min walking speed is x0.8 and nothing else happens (deaths %d)" % gz.deaths)
	# one ration
	gz.bag.add("trail_ration", 1)
	var e := gz.route.eat(gz.bag)
	t.check(e == "" and gz.route.hunger == 35.0 and gz.route.thirst == 45.0 and gz.route.speed_factor() == 1.0, "4V-III S: one Trail Ration from empty: food +35 (%.0f s of Standard), water +45 (%.0f s)" % [35.0 / 0.2, 45.0 / 0.35])
	var full := _started("standard")
	full.route.hunger = 100.0
	full.route.thirst = 100.0
	full.bag.add("trail_ration", 1)
	t.check(full.route.eat(full.bag) != "" and full.bag.count("trail_ration") == 1, "4V-III S: a ration is not wasted when both bars are full")


func _sync(v: int) -> int:
	return v


func _oxygen_and_light() -> void:
	var gs := GameState1B.new(ContentDB.load_default())
	var o2 := float(gs.uw.max_oxygen())
	var drain := float(gs.uw.cfg("oxygen_drain_per_s", 1.0))
	t.check(o2 == 100.0 and drain == 1.0, "4V-III S: oxygen %.0f at %.1f per s = %.0f s of diving (rebreather +50, tank +80)" % [o2, drain, o2 / drain])
	t.check(float(gs.db.tune("flashlight.capacity_s", 0.0)) == 40.0 and float(gs.db.tune("flashlight.battery_charge_s", 0.0)) == 25.0, "4V-III S: flashlight holds 40 s; one cell adds 25 s")
