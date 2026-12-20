extends RefCounted
## Sprint 4 polish suite (rules only, no scene): toroidal-seam fixes (drone scan targeting, Enemy4O patrol anchors), hostile fauna fizzling a
## wind-up when the target leaves reach (ship / vehicle / downed), the Kharuun NPC rest positions, and the cozy palette contract.


func run(t) -> void:
	_drone_seam(t)
	_enemy_seam(t)
	_fauna_fizzle(t)
	_npc_spots(t)
	_cozy_palette(t)


func _drone_seam(t) -> void:
	var db := ContentDB.load_default()
	var dr := DroneState.new(db)
	var ids: Array = dr.site_ids()
	t.check(not ids.is_empty(), "S4 drone: survey sites exist")
	if ids.is_empty():
		return
	var id := String(ids[0])
	var q := dr.site_position(id)
	t.check(dr.site_in_range(q + Vector3(1.0, 0.0, 0.0)) == id, "S4 drone: a scan beside the site finds it")
	var image := q + Vector3(WorldWrap.WIDTH + 1.0, 0.0, 0.0)   # the drone on the far side of the seam sees the same site one world over
	t.check(dr.site_in_range(image) == id, "S4 drone: a scan one world-width away still finds the site (seam-aware)")
	t.check(dr.nearest_unfound(image) < 5.0, "S4 drone: the scanner signal uses the shortest toroidal distance", str(dr.nearest_unfound(image)))
	var far := q + Vector3(WorldWrap.WIDTH * 0.5, 0.0, 0.0)
	t.check(dr.site_in_range(far) == "", "S4 drone: half a world away is out of range")


func _enemy_seam(t) -> void:
	var e := Enemy4O.new()
	var east := Vector3(WorldWrap.MAX_X - 2.0, 0.0, 0.0)
	var west_home := Vector3(WorldWrap.MIN_X + 2.0, 0.0, 0.0)   # 4 m away across the seam, 2060 m the long way round
	t.check(e._flat(east, west_home) < 5.0, "S4 enemy: patrol home distance across the seam is the short way", str(e._flat(east, west_home)))
	var stepped: Vector3 = e._step_to(east, west_home, 4.0, 0.5, 0.2)
	t.check(stepped.x > east.x, "S4 enemy: a patrol heading home across the seam walks east over it, not back across the whole map", str(stepped))
	e.free()


func _fauna_fizzle(t) -> void:
	var data := SurvivalS3Data.load_default()
	for sid: String in data.fauna_ids():
		var def := data.fauna(sid)
		if String(def.get("temperament", "")) != "hostile":
			continue
		var brain := FaunaBrainS3.new(def, Vector3.ZERO)
		# close = inside its daytime sense range (Sprint 3: an Umbra Stalker by day only notices within 30% of its 12 m aggro)
		var tgt := Vector3(minf(6.0, brain.aggro_range(false) * 0.8), 0.0, 0.0)
		var pos := Vector3.ZERO
		var guard := 0
		while brain.state != FaunaBrainS3.S.TELEGRAPH and guard < 1200:
			var step := brain.think(1.0 / 60.0, pos, tgt, true, false)
			pos += step.move
			guard += 1
		if brain.state != FaunaBrainS3.S.TELEGRAPH:
			t.check(false, "S4 fauna %s: reaches a telegraph against a close explorer" % sid)
			continue
		var bad := 0
		for i in 120:
			var r := brain.think(1.0 / 60.0, pos, tgt, false, false)
			for ev: Dictionary in r.events:
				if ["spit", "strike", "hit"].has(String(ev.kind)):
					bad += 1
		t.check(bad == 0 and brain.state != FaunaBrainS3.S.TELEGRAPH, "S4 fauna %s: the wind-up fizzles when the target leaves reach (no bolt, no hit)" % sid, str(bad))


func _npc_spots(t) -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/civilization_4o.json"))
	t.check(d is Dictionary, "S4 npc: civilization data parses")
	if not (d is Dictionary):
		return
	var bad := PackedStringArray()
	for nid: String in d.npcs:
		var n: Dictionary = d.npcs[nid]
		var s: Dictionary = d.settlements[String(n.settlement)]
		for spot: String in n.spots:
			var p: Array = n.spots[spot]
			for b: Dictionary in s.buildings:
				var hx := float(b.size[0]) * 0.5 + 0.15
				var hz := float(b.size[1]) * 0.5 + 0.15
				if absf(float(p[0]) - float(b.pos[0])) <= hx and absf(float(p[1]) - float(b.pos[1])) <= hz:
					bad.append("%s.%s in %s" % [nid, spot, String(b.id)])
	t.check(bad.is_empty(), "S4 npc: no NPC stands on or against a building footprint (Rukka Deep / Vell Gearhand rest spots)", ", ".join(bad))


func _cozy_palette(t) -> void:
	t.check(CanopyUi.WOOD == Color("6e4b30") and CanopyUi.PARCH == Color("f4e9d2") and CanopyUi.HONEY == Color("e8a849"), "S4 cozy: oak / parchment / honey constants")
	t.check(CanopyUi.button_box("normal").bg_color == CanopyUi.HONEY and CanopyUi.slot_box(true).border_color == CanopyUi.GLOW, "S4 cozy: honey button and glowing selected slot")
