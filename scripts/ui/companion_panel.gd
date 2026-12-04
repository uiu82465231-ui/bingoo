class_name CompanionPanel
extends RefCounted
## Phase 4L Companion UI ([H], a Phase4JUI tab). Three columns: roster list,
## the selected creature's details + actions, and the ship facilities
## (incubator, eggs, breeding, habitat). Every button goes through
## CompanionController.ui_action so the rules stay in CompanionState.

const STATUS_LABEL := {
	"active": "ACTIVE COMPANION", "worker": "BASE WORKER", "resting": "RESTING", "storage": "IN STORAGE",
	"breeding": "BREEDING", "downed": "DOWNED", "dead": "DECEASED",
}
const TABS := [["overview", "Overview"], ["evolution", "Evolution Tree"], ["breeding", "Breeding"], ["habitat", "Habitat"],
	["work", "Work"], ["equipment", "Equipment"], ["history", "History"], ["codex", "Codex"]]
const STATUS_COLOR := {
	"active": Color(0.45, 1.0, 0.7), "worker": Color(1.0, 0.85, 0.45), "resting": Color(0.7, 0.85, 1.0),
	"storage": Color(0.6, 0.65, 0.75), "breeding": Color(1.0, 0.65, 0.9), "downed": Color(1.0, 0.5, 0.4),
	"dead": Color(0.55, 0.5, 0.5),
}


static func render(ui) -> void:
	var ctl: CompanionController = ui.host.companion_ctl
	var cs: CompanionState = ui.host.state.comp
	var reg := cs.reg
	ui._header_sub.text = "Companions %d/%d · %s · Mode %s" % [cs.living_count(), cs.capacity(),
		"At the ship" if ctl.at_ship() else "In the field (ship actions locked)", ctl.mode.to_upper()]
	if ui.comp_selected == "" or cs.find(ui.comp_selected).is_empty():
		ui.comp_selected = String(cs.roster[0].unique_creature_id) if not cs.roster.is_empty() else ""

	if ui.comp_msg != "":
		ui._body_host.add_child(_L(ui, ui.comp_msg, 13, Color(1.0, 0.75, 0.5) if ui.comp_msg_bad else Color(0.55, 1.0, 0.75)))

	var tabs := _row(ui._body_host)
	for tb in TABS:
		var on: bool = String(ui.comp_tab) == String(tb[0])
		var b: Button = ui._styled_button(String(tb[1]), Color(0.14, 0.32, 0.40) if on else Color(0.07, 0.11, 0.19),
			Color(0.55, 1.0, 0.9) if on else Color(0.7, 0.8, 0.92), 12)
		b.name = "Act_tab_%s" % String(tb[0])
		var tid := String(tb[0])
		b.pressed.connect(func() -> void: ui.companion_action("tab", "", tid))
		tabs.add_child(b)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 10)
	ui._body_host.add_child(cols)

	# --- Column 1: roster ---
	var left := _column(ui, cols, 0.9)
	left.add_child(_L(ui, "ROSTER", 13, Color(0.55, 0.95, 1.0)))
	if cs.roster.is_empty():
		left.add_child((_L(ui, "No creatures yet. Lock a creature (RMB) to scan it, then capture it with [Y] using a Capture Capsule (Crafting > Companions), feed a tameable one with [E], or hatch a nest egg.", 12, Color(0.75, 0.82, 0.92))))
	for c in cs.roster:
		var uid := String(c.unique_creature_id)
		var st := String(c.active_status)
		var jst: String = ui.host.state.compx.job_state(uid)
		var b: Button = ui._styled_button("%s  Lv%d\n%s" % [String(c.nickname) if String(c.nickname) != reg.display_name(String(c.species_id)) else cs.form_name(c), int(c.level),
			STATUS_LABEL.get(st, st) + ("" if jst == "" else " · " + jst)],
			Color(0.14, 0.30, 0.40) if uid == ui.comp_selected else Color(0.07, 0.11, 0.19),
			STATUS_COLOR.get(st, Color.WHITE), 12)
		b.name = "Roster_" + uid
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size.x = 40
		b.pressed.connect(func() -> void: ui.select_companion(uid))
		left.add_child(b)

	if String(ui.comp_tab) != "overview":
		var body := _column(ui, cols, 2.5)
		var sel := cs.find(ui.comp_selected)
		match String(ui.comp_tab):
			"evolution":
				CompanionPanel2.evolution_tab(ui, ctl, cs, body, sel)
			"breeding":
				CompanionPanel2.breeding_tab(ui, ctl, cs, body, sel)
				body.add_child(HSeparator.new())
				_facilities(ui, ctl, cs, reg, body)
			"habitat":
				CompanionPanel2.habitat_tab(ui, ctl, cs, body, sel)
			"work":
				CompanionPanel2.work_tab(ui, ctl, cs, body, sel)
			"equipment":
				CompanionPanel2.equipment_tab(ui, ctl, cs, body, sel)
			"history":
				CompanionPanel2.history_tab(ui, ctl, cs, body, sel)
			"codex":
				CompanionPanel2.codex_tab(ui, ctl, cs, body)
		return

	# --- Column 2: details ---
	var mid := _column(ui, cols, 1.4)
	var c := cs.find(ui.comp_selected)
	if c.is_empty():
		mid.add_child(_L(ui, "Select a creature", 13))
	else:
		_details(ui, ctl, cs, reg, mid, c)

	# --- Column 3: ship facilities ---
	var right := _column(ui, cols, 1.1)
	_facilities(ui, ctl, cs, reg, right)


static func _column(ui, parent: Control, ratio: float) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", ui._card_style())
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = ratio
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 5)
	sc.add_child(v)
	return v


## Labels wrap inside their column so the modal never grows past the screen.
static func _L(ui, text: String, size := 13, color := Color(0.92, 0.95, 1.0)) -> Label:
	var l: Label = ui._mk_label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 40
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func _row(parent: Control) -> HFlowContainer:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 5)
	r.add_theme_constant_override("v_separation", 5)
	parent.add_child(r)
	return r


static func _btn(ui, parent: Control, label: String, action: String, uid := "", arg: Variant = null, enabled := true) -> Button:
	var b: Button = ui._styled_button(label, Color(0.12, 0.28, 0.30) if enabled else Color(0.12, 0.13, 0.18),
		Color(0.45, 0.98, 0.84) if enabled else Color(0.32, 0.36, 0.44), 12)
	b.name = "Act_%s_%s" % [action, str(arg) if arg != null else ""]
	b.disabled = not enabled
	b.pressed.connect(func() -> void: ui.companion_action(action, uid, arg))
	parent.add_child(b)
	return b


static func _details(ui, ctl: CompanionController, cs: CompanionState, reg: CreatureRegistry, v: VBoxContainer, c: Dictionary) -> void:
	var uid := String(c.unique_creature_id)
	var sid := String(c.species_id)
	var s := reg.species(sid)
	var st := String(c.active_status)
	var dead := bool(c.permanent_death_status)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	var tr := TextureRect.new()
	tr.texture = ctl._species_texture(sid)
	tr.custom_minimum_size = Vector2(56, 56)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(tr)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)
	var form := cs.form_name(c)
	tv.add_child(_L(ui, String(c.nickname) if form == String(c.nickname) else "%s · %s" % [String(c.nickname), form], 15, Color(0.95, 0.98, 1.0)))
	tv.add_child(_L(ui, "%s · %s · %s" % [STATUS_LABEL.get(st, st), String(s.get("rarity", "")).capitalize(), String(s.get("family", "")).capitalize()], 12, STATUS_COLOR.get(st, Color.WHITE)))
	var need := cs.xp_to_next(int(c.level))
	v.add_child(_L(ui, "Level %d · XP %d/%s · Bond %d/100" % [int(c.level), int(c.experience), str(need) if need > 0 else "MAX", int(c.bond)], 12))
	v.add_child(_L(ui, "HP %d/%d · Food %d · Stamina %d/%d · Morale %d" % [int(c.health), cs.max_health(c), int(c.hunger), int(c.stamina), cs.stamina_max(c), int(c.morale)], 12))
	v.add_child(_L(ui, "ATK %d · DEF %d · SPD %.1f · Work x%.2f" % [cs.attack(c), cs.defense(c), cs.speed(c), cs.work_efficiency(c)], 12))
	var traits := PackedStringArray()
	for t in c.get("traits", []):
		traits.append(String(reg.trait_effect(String(t)).get("name", t)))
	v.add_child((_L(ui, "Traits: %s · Roles: %s" % ["none" if traits.is_empty() else ", ".join(traits), ", ".join(PackedStringArray(s.get("companion_roles", [])))], 11, Color(0.75, 0.85, 0.95))))
	var sk = cs.skill_of(c)
	if sk is Dictionary:
		v.add_child((_L(ui, "Skill: %s (%s, %ds cooldown, %d stamina)" % [String(sk.name), String(sk.kind), int(sk.cooldown), int(sk.get("stamina", reg.tune("skill_stamina_cost", 20)))], 11, Color(1.0, 0.88, 0.55))))
	if String(c.assigned_role) != "":
		v.add_child(_L(ui, "Job: %s" % String(c.assigned_role).replace("_", " ").to_upper(), 12, Color(1.0, 0.85, 0.45)))
	var gear := String(c.equipped_gear)
	v.add_child(_L(ui, "Gear: %s" % ("none" if gear == "" else String(ui.host._db.item(gear).get("name", gear))), 12))
	var env := cs.env_check(uid, ctl._region_now())
	if not bool(env.ok):
		v.add_child((_L(ui, "Here it needs: " + ", ".join(env.missing_names), 12, Color(1.0, 0.6, 0.45))))
	if dead:
		v.add_child(_L(ui, "Deceased. Kept in the record.", 12, Color(0.7, 0.6, 0.6)))
		return

	v.add_child(HSeparator.new())
	var r1 := _row(v)
	if st == CompanionState.STATUS_ACTIVE:
		_btn(ui, r1, "Recall to ship", "recall", uid)
	else:
		_btn(ui, r1, "Set active companion", "summon", uid, null, st not in ["downed", "breeding"])
	_btn(ui, r1, "Rest", "rest", uid, null, st not in ["resting", "downed", "breeding"])
	_btn(ui, r1, "Store", "store", uid, null, st not in ["storage", "downed", "breeding"])
	if st == CompanionState.STATUS_DOWNED:
		_btn(ui, r1, "Revive", "revive", uid)
	var food := String(s.get("preferred_food", ""))
	if food != "":
		_btn(ui, r1, "Feed %s (%d)" % [String(ui.host._db.item(food).get("name", food)), ui.host.state.bag.count(food)], "feed", uid, food, ui.host.state.bag.count(food) > 0)
	_btn(ui, r1, "Mode: %s" % ctl.mode.to_upper(), "mode", uid)

	var roles: Array = s.get("companion_roles", [])
	var work_roles := PackedStringArray()
	for r in CompanionState.WORK_ROLES:
		if roles.has(r):
			work_roles.append(r)
	if not work_roles.is_empty():
		v.add_child(_L(ui, "Base work", 12, Color(0.55, 0.95, 1.0)))
		var r2 := _row(v)
		for r in work_roles:
			var wr := reg.work_role(r)
			_btn(ui, r2, "%s -> %s" % [r.replace("_", " ").capitalize(), String(ui.host._db.item(String(wr.get("item_id", ""))).get("name", wr.get("item_id", "")))], "work", uid, r, st not in ["downed", "breeding"])

	v.add_child(_L(ui, "Environment gear", 12, Color(0.55, 0.95, 1.0)))
	var r3 := _row(v)
	if gear != "":
		_btn(ui, r3, "Take off", "unequip", uid)
	for gid: String in (reg.data.get("environment_gear", {}) as Dictionary):
		var n: int = ui.host.state.bag.count(gid)
		if n > 0 and gid != gear:
			_btn(ui, r3, "Equip %s" % String(ui.host._db.item(gid).get("name", gid)), "equip", uid, gid)

	var ev := cs.evolution_status(uid)
	v.add_child(_L(ui, "Evolution", 12, Color(0.55, 0.95, 1.0)))
	if bool(ev.get("branching", false)) and bool(ev.get("available", false)):
		v.add_child(_L(ui, "Branching: %d path(s) open · see the Evolution Tree tab" % (ev.options as Array).size(), 11, Color(0.85, 0.92, 1.0)))
		_btn(ui, _row(v), "Open Evolution Tree", "tab", "", "evolution")
	elif bool(ev.get("final", false)) or not bool(ev.get("available", false)):
		v.add_child(_L(ui, ", ".join(PackedStringArray(ev.get("reasons", []))), 11, Color(0.75, 0.82, 0.92)))
	else:
		var cost := PackedStringArray()
		for cst in ev.cost:
			cost.append("%d %s (%d)" % [int(cst.count), String(ui.host._db.item(String(cst.item_id)).get("name", cst.item_id)), ui.host.state.bag.count(String(cst.item_id))])
		v.add_child((_L(ui, "-> %s · cost %s" % [String(ev.to_name), ", ".join(cost)], 11)))
		if not (ev.reasons as Array).is_empty():
			v.add_child((_L(ui, "Needs: " + ", ".join(PackedStringArray(ev.reasons)), 11, Color(1.0, 0.7, 0.5))))
		_btn(ui, _row(v), "Evolve (ship)", "evolve", uid, null, bool(ev.ready) and ctl.at_ship())

	var br = s.get("breeding_rules")
	if br is Dictionary:
		v.add_child(_L(ui, "Breeding (min Lv%d)" % int(br.maturity_level), 12, Color(0.55, 0.95, 1.0)))
		var r4 := _row(v)
		var any := false
		for o in cs.roster:
			var ouid := String(o.unique_creature_id)
			if ouid == uid or bool(o.permanent_death_status) or not (br.compatible as Array).has(String(o.species_id)):
				continue
			any = true
			var chk := cs.breeding_check(uid, ouid, ui.host.state.bag, ctl.can_breed_here())
			var b := _btn(ui, r4, "Breed with %s" % String(o.nickname), "breed", uid, ouid, bool(chk.ok))
			if not bool(chk.ok):
				b.tooltip_text = ", ".join(PackedStringArray(chk.reasons))
		if not any:
			v.add_child(_L(ui, "No compatible partner in the roster", 11, Color(0.7, 0.78, 0.88)))


static func _facilities(ui, ctl: CompanionController, cs: CompanionState, reg: CreatureRegistry, v: VBoxContainer) -> void:
	var bag: Inventory = ui.host.state.bag
	var ship := ctl.at_ship()
	v.add_child(_L(ui, "INCUBATOR · energy %ds · modules: %s" % [int(cs.incubator.energy_ms) / 1000,
		"none" if (cs.incubator.modules as Array).is_empty() else ", ".join(PackedStringArray(cs.incubator.modules))], 13, Color(0.55, 0.95, 1.0)))
	var slots := cs.incubator_view()
	for i in slots.size():
		var e: Dictionary = slots[i]
		if e.is_empty():
			v.add_child(_L(ui, "Slot %d: empty" % (i + 1), 12, Color(0.7, 0.75, 0.85)))
		elif bool(e.ready):
			var r := _row(v)
			r.add_child(_L(ui, "Slot %d: %s egg READY" % [i + 1, reg.display_name(String(e.species_id))], 12, Color(0.55, 1.0, 0.7)))
			_btn(ui, r, "Hatch", "hatch", "", i, ship)
		else:
			v.add_child(_L(ui, "Slot %d: %s egg · %ds%s" % [i + 1, reg.display_name(String(e.species_id)), int(e.remaining_s),
				"" if int(cs.incubator.energy_ms) > 0 else " (no energy)"], 12))
	var r1 := _row(v)
	_btn(ui, r1, "Add energy (1 cell, have %d)" % bag.count("battery"), "energy", "", null, ship and bag.count("battery") > 0)
	for mid in ["aquatic_incubator_module", "thermal_incubator_module"]:
		if bag.count(mid) > 0:
			_btn(ui, r1, "Install %s" % String(ui.host._db.item(mid).get("name", mid)), "module", "", mid)
	v.add_child(_L(ui, "EGGS (%d)" % cs.eggs.size(), 13, Color(0.55, 0.95, 1.0)))
	for e in cs.eggs:
		var r := _row(v)
		var hab := String(e.habitat)
		r.add_child(_L(ui, "%s egg%s" % [reg.display_name(String(e.species_id)), "" if hab == "standard" else " (%s)" % hab], 12))
		_btn(ui, r, "Incubate", "insert_egg", "", String(e.egg_id), ship)
	v.add_child(HSeparator.new())
	v.add_child(_L(ui, "BREEDING HABITAT", 13, Color(0.55, 0.95, 1.0)))
	if not cs.has_breeding_habitat:
		_btn(ui, _row(v), "Build (kit: %d)" % bag.count("breeding_habitat_kit"), "habitat", "", null, bag.count("breeding_habitat_kit") > 0)
	elif cs.breeding.is_empty():
		v.add_child(_L(ui, "Idle: pick a creature and 'Breed with'", 12, Color(0.7, 0.78, 0.88)))
	else:
		var r := _row(v)
		r.add_child(_L(ui, "Breeding · egg in %ds" % (int(cs.breeding.remaining_ms) / 1000), 12, Color(1.0, 0.65, 0.9)))
		_btn(ui, r, "Cancel", "cancel_breed")
	v.add_child(_L(ui, "ROSTER SPACE %d/%d" % [cs.living_count(), cs.capacity()], 13, Color(0.55, 0.95, 1.0)))
	_btn(ui, _row(v), "Add habitat module (have %d)" % bag.count("companion_habitat_module"), "roster_module", "", null, bag.count("companion_habitat_module") > 0)
	v.add_child(HSeparator.new())
	v.add_child(_L(ui, "FIELD GUIDE", 13, Color(0.55, 0.95, 1.0)))
	var ids := reg.species_ids()
	ids.sort()
	for sid: String in ids:
		var d := cs.discovery_of(sid)
		if d == "unknown":
			continue
		v.add_child(_L(ui, "%s · %s" % [reg.display_name(sid), d.to_upper()], 11, Color(0.8, 0.88, 0.96)))
