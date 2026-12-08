extends RefCounted
## Phase 3 forest route rules without scenes: content (fruit, clean water,
## trail ration recipe), gathering once per point, bag-full and not-enough
## cases that change nothing, crafting atomically from the bag, eating,
## needs that only drain once the route has started, the speed factor, and
## the strict forest_route save block.

var t


func run(runner) -> void:
	t = runner
	_content()
	_gather()
	_craft_and_eat()
	_needs()
	_save_block()


func _content() -> void:
	var db := ContentDB.load_default()
	t.check(db.is_valid(), "content valid with route data", ", ".join(db.errors))
	var r := db.recipe("craft_ration")
	t.check(r.station_id == "route_camp" and r.output.item_id == "trail_ration" and r.inputs.size() == 2, "trail ration recipe: fruit + water at the lookout camp")
	t.check(db.tune("route.sources", {}).size() == 3, "three resource points in tuning")


func _gather() -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	var rt := s.route
	t.check(not rt.started and s.objective() != "", "route not started in a new game")
	t.check(rt.gather("route_fruit_a", s.bag) == "" and s.bag.count("fruit_forest") == 1 and rt.started, "fruit gathered into the bag; route starts")
	t.check(rt.gather("route_fruit_a", s.bag) != "" and s.bag.count("fruit_forest") == 1, "the same point gives once")
	t.check(rt.gather("nowhere", s.bag) != "", "unknown point refused")
	s.bag.add("ore_cyan", 4)
	s.bag.add("battery", 3)
	s.bag.add("ore_violet", 1)   # no free slot left, fruit stack 1/3
	t.check(rt.gather("route_spring", s.bag).begins_with("Bag full") and not rt.gathered.has("route_spring") and s.bag.count("water_clean") == 0,
		"bag full: water refused, the spring stays ungathered")
	t.check(rt.gather("route_fruit_b", s.bag) == "" and s.bag.count("fruit_forest") == 2, "fruit still fits on its own stack")


func _craft_and_eat() -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	var rt := s.route
	rt.gather("route_fruit_a", s.bag)
	var before := JSON.stringify(s.bag.to_array())
	t.check(rt.craft(s.bag) != "" and JSON.stringify(s.bag.to_array()) == before, "not enough (no water): nothing consumed")
	rt.gather("route_spring", s.bag)
	s.bag.add("ore_cyan", 4)          # third slot used: the ration needs the freed slot
	t.check(rt.craft(s.bag) == "" and s.bag.count("trail_ration") == 1 and s.bag.count("fruit_forest") == 0 and s.bag.count("water_clean") == 0,
		"craft: 1 fruit + 1 water -> 1 ration in the slot the inputs freed")
	t.check(rt.craft(s.bag) != "" and s.bag.count("trail_ration") == 1, "pressing again without inputs does nothing")
	s.locker.add("fruit_forest", 1)
	s.locker.add("water_clean", 1)
	t.check(rt.craft(s.bag) != "" and s.locker.count("fruit_forest") == 1, "the camp crafts from the bag only (locker is on the ship)")
	rt.hunger = 30.0
	rt.thirst = 20.0
	t.check(rt.eat(s.bag) == "" and s.bag.count("trail_ration") == 0 and rt.hunger == 65.0 and rt.thirst == 65.0, "eating: +35 food, +45 water")
	t.check(rt.eat(s.bag) != "", "no ration left")
	s.bag.add("trail_ration", 1)
	rt.hunger = 100.0
	rt.thirst = 100.0
	t.check(rt.eat(s.bag) != "" and s.bag.count("trail_ration") == 1, "not eaten when full")


func _needs() -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	var h := s.route.hunger
	s.tick(60.0)
	t.check(s.route.hunger == h and s.route.speed_factor() == 1.0, "needs do not drain before the route starts")
	s.route.gather("route_fruit_a", s.bag)
	s.tick(10.0)
	t.check(is_equal_approx(s.route.hunger, h - 2.0) and is_equal_approx(s.route.thirst, 70.0 - 3.5), "drain: food 0.2/s, water 0.35/s",
		"%s %s" % [s.route.hunger, s.route.thirst])
	s.tick(1000.0)
	t.check(s.route.hunger == 0.0 and s.route.thirst == 0.0 and s.route.speed_factor() == 0.8, "empty needs clamp at 0 and slow walking to 80%")


func _save_block() -> void:
	var s := GameState1B.new()
	s.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	s.route.gather("route_fruit_a", s.bag)
	s.tick(5.0)
	var snap: Dictionary = JSON.parse_string(JSON.stringify(SaveService.new("user://test_saves/unused.json").snapshot(s)))
	t.check(snap.forest_route.gathered == ["route_fruit_a"] and snap.forest_route.started, "snapshot carries the forest_route block")
	var a := GameState1B.new()
	a.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	t.check(a.load_dict(snap).is_empty() and a.route.gathered.has("route_fruit_a") and is_equal_approx(a.route.hunger, s.route.hunger),
		"forest_route round trip")
	var legacy := snap.duplicate(true)
	legacy.forest_route.erase("progress")
	var older_route := GameState1B.new()
	older_route.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	t.check(older_route.load_dict(legacy).is_empty() and older_route.route.progress == ForestRoute.OUTBOUND
		and older_route.route.gathered.has("route_fruit_a"), "older forest route blocks retain resources and default to outbound")
	legacy.erase("forest_route")
	var b := GameState1B.new()
	b.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
	t.check(b.load_dict(legacy).is_empty() and not b.route.started and b.route.gathered.is_empty(), "save without the block: fresh route")
	for label in ["unknown point", "hunger > 100", "gathered but not started", "unknown field", "invalid route progress", "SaveV2 with the block"]:
		var d := snap.duplicate(true)
		match label:
			"unknown point":
				d.forest_route.gathered = ["route_gold"]
			"hunger > 100":
				d.forest_route.hunger = 140
			"gathered but not started":
				d.forest_route.started = false
			"unknown field":
				d.forest_route.speed = 2
			"invalid route progress":
				d.forest_route.progress = "unknown"
			"SaveV2 with the block":
				d.save_version = 2
				d.erase("phase2b")
				d.erase("forest_camp")
		var c := GameState1B.new()
		c.bag.slots = 3   # 1B full-bag rule scenario: the original 3-slot bag (4V starts at 5)
		var before := JSON.stringify(c.route.to_dict())
		t.check(not c.load_dict(d).is_empty() and JSON.stringify(c.route.to_dict()) == before, "rejected: %s" % label)
