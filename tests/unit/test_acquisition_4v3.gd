extends RefCounted
## Phase 4V-III V3-04: runtime proof (GameState API, not input) that progression resources can be acquired.
##   U. Every underwater node: the right item enters the bag, the tool gate rejects without the tool and accepts with it, a full bag
##      destroys nothing and costs no charge, charges run out and recover with the timer, and a save round trip does not duplicate.
##   R. Forest route points (fruit, spring water): once each, refused with a full bag without losing the point, never twice.
## Scene-level acquisition (caves, Spore moon, eggs) is cited from the existing suites in PROGRESSION-VALIDATION-4V-III.

var t


func run(runner) -> void:
	t = runner
	_underwater()
	_route()


func _gs() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.bag.slots = 5
	return gs


func _underwater() -> void:
	var gs := _gs()
	var defs: Dictionary = gs.uw.node_defs()
	t.check(defs.size() == 7, "4V-III U: 7 underwater resource nodes are defined (%d)" % defs.size())
	for nid in defs:
		var d: Dictionary = defs[nid]
		var item := String(d.item_id)
		var req := String(d.get("requires_tool", ""))
		var gs2 := _gs()
		if req != "":
			var no_tool := gs2.uw.harvest(nid, gs2.bag)
			t.check(no_tool != "" and gs2.bag.count(item) == 0 and gs2.uw.node_charges(nid) == int(d.charges), "4V-III U: %s needs %s: refused without it, bag and charges untouched" % [nid, req])
			gs2.uw.equip_gear(req)
		var ok := gs2.uw.harvest(nid, gs2.bag)
		t.check(ok == "" and gs2.bag.count(item) == 1 and gs2.uw.node_charges(nid) == int(d.charges) - 1, "4V-III U: %s yields exactly 1 %s (charges %d -> %d)" % [nid, item, int(d.charges), gs2.uw.node_charges(nid)])
	# full bag: nothing destroyed, no charge spent
	var gf := _gs()
	for iid in ["ore_violet", "battery", "mining_tool", "flashlight", "water_clean"]:
		gf.bag.add(iid, 1)
	var before := gf.uw.node_charges("uw_aqua_a")
	var full := gf.uw.harvest("uw_aqua_a", gf.bag)
	t.check(full.begins_with("Bag full") and gf.bag.count("aqua_crystal") == 0 and gf.uw.node_charges("uw_aqua_a") == before, "4V-III U: a full bag refuses (%s), keeps the node's charge" % full)
	# charges run out, timer, recover
	var gr := _gs()
	var cap := int(defs["uw_aqua_a"].charges)
	for _i in cap:
		gr.uw.harvest("uw_aqua_a", gr.bag)
	var empty := gr.uw.harvest("uw_aqua_a", gr.bag)
	t.check(empty.begins_with("Resource regenerating") and gr.bag.count("aqua_crystal") == cap, "4V-III U: after %d harvests the node is empty (%s); %d crystals, no free extra" % [cap, empty, gr.bag.count("aqua_crystal")])
	gr.uw.tick(float(gr.uw.node_recover_ms("uw_aqua_a")) / 1000.0 + 1.0, true, false)
	t.check(gr.uw.node_charges("uw_aqua_a") > 0, "4V-III U: the node recovers after its timer (%d charges)" % gr.uw.node_charges("uw_aqua_a"))
	# save round trip: no duplicated charges or items
	var gs3 := _gs()
	gs3.uw.harvest("uw_aqua_a", gs3.bag)
	var d3 := gs3.uw.to_dict()
	var gs4 := _gs()
	var ok4 := gs4.uw.restore(d3)
	t.check(ok4 and gs4.uw.node_charges("uw_aqua_a") == int(defs["uw_aqua_a"].charges) - 1 and gs4.bag.count("aqua_crystal") == 0,
		"4V-III U: a save round trip keeps the spent charge (%d) and does not hand out the item again" % gs4.uw.node_charges("uw_aqua_a"))


func _route() -> void:
	var gs := _gs()
	var src: Dictionary = gs.route.sources()
	t.check(src.size() >= 2, "4V-III R: route points defined (%s)" % str(src.keys()))
	for sid in src:
		var item := String(src[sid])
		var gb := _gs()
		var e1 := gb.route.gather(sid, gb.bag)
		var e2 := gb.route.gather(sid, gb.bag)
		t.check(e1 == "" and gb.bag.count(item) == 1 and e2 != "" and gb.bag.count(item) == 1, "4V-III R: %s gives 1 %s once; a second gather is refused (%s)" % [sid, item, e2])
		var gf := _gs()
		for iid in ["ore_violet", "battery", "mining_tool", "flashlight", "ore_cyan"]:
			gf.bag.add(iid, 1)
		var ef := gf.route.gather(sid, gf.bag)
		t.check(ef.begins_with("Bag full") and not gf.route.gathered.has(sid), "4V-III R: %s with a full bag is refused and stays gatherable (%s)" % [sid, ef])
