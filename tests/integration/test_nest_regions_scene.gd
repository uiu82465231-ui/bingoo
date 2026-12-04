extends "res://tests/integration/test_forest_landing.gd"
## Phase 4M (closing 4L-II): one creature nest per region, walked to in the main scene.
## L-1 Luminous Caverns, L-2 Ancient Root Network, L-3 Subterranean Wetlands, L-4 Abyssal
## Mineral Depths (each via the real layer travel) and the Shallow Glow Reef (underwater).
## For each: the nest stands on a floor collider, stick input (WASD) walks the explorer from the
## layer entry to it, E takes one egg, a second E gives nothing (no duplicate), the egg survives a
## layer change and a save/reload, the nest is still empty after leaving and coming back.
## Then the eggs are hatched at the ship and the hatchlings are the nest species.
## Also: a full bag still takes an egg (eggs are not bag items), and Build Mode refuses to place
## a module on a nest with the reason shown and nothing spent.
## Fixture help (stated): the layers are reached with UndergroundController.travel_to_layer (the
## same call the cave shafts/elevator make), and the incubation timer is fast-forwarded.

const NEST_SAVE := "user://test_saves/nest_regions_it.json"
const LAYERS := ["underground_l1", "underground_l2", "underground_l3", "underground_l4"]

var taken: Dictionary = {}           # nest_id -> egg_id
var ship_pos := Vector3.ZERO


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	ship_pos = player.global_position
	scene.save_path = NEST_SAVE
	scene.saver = SaveService.new(NEST_SAVE)
	scene.saver.delete_save()
	_fill_bag()
	for lid in LAYERS:
		await _layer_nest(lid)
	await _reef_nest()
	await _return_visits()
	await _save_reload()
	await _hatch_all()
	await _build_on_nest_refused()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func C() -> CompanionController:
	return scene.companion_ctl


func cs() -> CompanionState:
	return state.comp


func _nest_for(layer_id: String, kind := "") -> Dictionary:
	for n in cs().reg.nests():
		if String(n.layer_id) == layer_id and (kind == "" or String(n.kind) == kind):
			return n
	return {}


func _fill_bag() -> void:
	state.bag.slots = 3
	for iid in ["ore_cyan", "ore_violet", "alien_wood"]:
		state.bag.add(iid, 99)
	t.check(state.bag.space_for("battery") == 0, "bag is full before the nest run")


func _floor_under(p: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 1.5, 1)
	return scene.get_world_3d().direct_space_state.intersect_ray(q)


## Walk with stick input to a standing spot beside the nest, take one egg with E, then try again.
func _take_egg(n: Dictionary, label: String) -> void:
	var nid := String(n.nest_id)
	await t.physics_frames(4)
	var it: Interactable = C().nest_nodes.get(nid)
	t.check(it != null, "%s: nest %s is placed" % [label, nid], str(C().nest_nodes.keys()))
	if it == null:
		return
	var hit := _floor_under(it.global_position)
	t.check(not hit.is_empty() and absf(float(hit.position.y) - it.global_position.y) < 0.35,
		"%s: nest stands on a floor collider" % label, str(hit.get("position")))
	var start := player.global_position
	var stand := it.global_position + (start - it.global_position).normalized() * 1.0
	stand.y = it.global_position.y
	var walked := await _walk([stand], 1500)
	t.check(walked and Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length() > 1.0,
		"%s: WASD walks the explorer to the nest (%.1f m)" % [label, Vector2(stand.x - start.x, stand.z - start.z).length()],
		"at %s want %s" % [player.global_position, stand])
	t.check(absf(player.global_position.y - it.global_position.y) < 0.6, "%s: explorer stays on the floor" % label, str(player.global_position))
	await _aim(it.global_position)
	await t.physics_frames(3)
	t.check(scene.interact_target == it, "%s: the nest is the E target" % label, str(scene.interact_target))
	var before := cs().eggs.size()
	await _press(&"interact")
	t.check(cs().eggs.size() == before + 1 and String(cs().eggs[-1].species_id) == String(n.species_id),
		"%s: E takes one %s egg (bag full: eggs are not bag items)" % [label, String(n.species_id)])
	if cs().eggs.size() == before + 1:
		taken[nid] = String(cs().eggs[-1].egg_id)
	await _press(&"interact")
	t.check(cs().eggs.size() == before + 1 or int(n.eggs_max) > 1, "%s: a second E gives no duplicate" % label)
	# Nests with two eggs: the second press legitimately takes the second egg.
	if int(n.eggs_max) > 1:
		t.check(cs().eggs.size() == before + 2 and cs().nest_eggs(nid) == 0, "%s: two-egg nest empties after two E presses" % label)
		await _press(&"interact")
		t.check(cs().eggs.size() == before + 2, "%s: empty nest gives nothing more" % label)


func _layer_nest(lid: String) -> void:
	var ok: bool = scene.ug_ctl.travel_to_layer(lid)
	await t.physics_frames(8)
	t.check(ok and state.ug.current_layer == lid, "travel to %s" % lid)
	await _take_egg(_nest_for(lid), lid)


func _reef_nest() -> void:
	scene.ug_ctl.travel_to_layer("surface")
	await t.physics_frames(6)
	var n := _nest_for("surface", "reef")
	t.check(not n.is_empty(), "the Shallow Glow Reef has a nest (underwater regions)")
	var np := Vector3(float(n.position[0]), float(n.position[1]), float(n.position[2]))
	# Start on the reef floor 4 m from the nest (the reef chunk streams in around the explorer).
	await _place(np + Vector3(-4.0, 0.0, 1.5), np)
	await t.physics_frames(30)
	await _take_egg(n, "reef (underwater)")


## Leave each layer and come back: the nest is still empty (no duplicate egg on return).
func _return_visits() -> void:
	for lid in ["underground_l1", "underground_l4"]:
		scene.ug_ctl.travel_to_layer(lid)
		await t.physics_frames(6)
		var nid := String(_nest_for(lid).nest_id)
		t.check(cs().nest_eggs(nid) == 0, "%s: back in the layer, the nest is still empty" % lid)
		var it: Interactable = C().nest_nodes.get(nid)
		t.check(it != null and not (it.get_node("Egg") as Node3D).visible, "%s: no egg shown on return" % lid)
	scene.ug_ctl.travel_to_layer("surface")
	await t.physics_frames(6)


func _save_reload() -> void:
	var count := cs().eggs.size()
	t.check(count >= 5, "eggs from all five regions carried (%d)" % count)
	scene.save_game()
	await t.physics_frames(2)
	t.check(scene.load_game() == SaveService.Status.OK, "save -> reload")
	state = scene.state
	await t.physics_frames(6)
	t.check(state.comp.eggs.size() == count, "eggs kept through reload (%d)" % state.comp.eggs.size())
	for nid: String in taken:
		t.check(state.comp.nest_eggs(nid) == 0 or int(state.comp.reg.nest(nid).eggs_max) > 1 and state.comp.nest_eggs(nid) == 0,
			"%s stays empty after reload" % nid)


## Hatch every carried egg at the ship (aquatic/thermal eggs need the incubator modules).
func _hatch_all() -> void:
	await _place(ship_pos, ship_pos + Vector3(0, 0.9, 2.0))
	await t.physics_frames(4)
	t.check(C().at_ship(), "at the ship to incubate")
	state.comp.roster_modules = 3
	for iid in ["ore_cyan", "ore_violet", "alien_wood"]:
		state.bag.remove({iid: state.bag.count(iid)})
	state.bag.add("battery", 6)
	for m in ["aquatic_incubator_module", "thermal_incubator_module"]:
		state.bag.add(m, 1)
		C().ui_action("module", "", m)
	t.check(cs().has_module("aquatic") and cs().has_module("thermal"), "incubator modules installed")
	C().ui_action("energy")
	C().ui_action("energy")
	var species_want: Array = []
	var hatched: Array = []
	var guard := 0
	while not cs().eggs.is_empty() and guard < 12:
		guard += 1
		var egg: Dictionary = cs().eggs[0]
		var err := C().ui_action("insert_egg", "", String(egg.egg_id))
		if err != "":
			t.check(false, "insert egg %s" % String(egg.species_id), err)
			break
		species_want.append(String(egg.species_id))
		for e in cs().incubator.slots:
			if e != null:
				e.progress_ms = int(e.hatch_ms) - 200       # fixture: fast-forward incubation
		await t.physics_frames(30)
		for i in (cs().incubator.slots as Array).size():
			if cs().incubator.slots[i] != null and int(cs().incubator.slots[i].progress_ms) >= int(cs().incubator.slots[i].hatch_ms):
				var before := cs().roster.size()
				var herr := C().ui_action("hatch", "", i)
				if herr == "" and cs().roster.size() == before + 1:
					hatched.append(String(cs().roster[-1].species_id))
	species_want.sort()
	hatched.sort()
	t.check(hatched == species_want and hatched.size() >= 5, "every nest egg hatches into its nest species", "%s vs %s" % [hatched, species_want])


func _build_on_nest_refused() -> void:
	var n := _nest_for("surface", "crystal")
	var np := Vector3(float(n.position[0]), 0.0, float(n.position[2]))
	await _place(np + Vector3(0.0, 0.0, 2.2), np)
	state.locker.add("ore_cyan", 6)
	state.locker.add("ore_violet", 6)
	var before_c := state.locker.count("ore_cyan") + state.bag.count("ore_cyan")
	if not scene.outpost_ctl.build_mode:
		await _press(&"build_mode")
	scene.outpost_ctl.set_ghost_for_test("field_storage", np + Vector3(0.6, 0, 0.4), 0.0)
	await t.physics_frames(3)
	var dbg: Dictionary = scene.outpost_ctl.debug()
	t.check(not bool(dbg.ghost_valid) and String(dbg.ghost_reason).contains("nest"), "ghost over a nest is invalid, reason names the nest", String(dbg.ghost_reason))
	var count: int = state.outpost.structures.size()
	await _press(&"interact")
	t.check(state.outpost.structures.size() == count, "placing on the nest is refused")
	t.check(state.locker.count("ore_cyan") + state.bag.count("ore_cyan") == before_c, "nothing is spent")
	# Rotated footprint: 1.75 m east of the nest a Field Storage (1.3 x 1.0) is clear at 0 deg (edge
	# 1.10 m away) but its corner reaches 0.94 m from the nest at 45 deg, inside the 1.0 m keep-out.
	var v0: Dictionary = state.outpost.validate_placement("field_storage", np + Vector3(1.75, 0, 0), 0.0)
	var v45: Dictionary = state.outpost.validate_placement("field_storage", np + Vector3(1.75, 0, 0), 45.0)
	t.check(not String(v0.reason).contains("nest"), "unrotated footprint beside the nest keep-out is not blocked by it", String(v0.reason))
	t.check(not bool(v45.ok) and String(v45.reason).contains("nest"), "rotated 45 deg, its corner reaches the nest: refused", String(v45.reason))
	if scene.outpost_ctl.build_mode:
		await _press(&"build_mode")
