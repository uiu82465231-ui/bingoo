class_name CompanionPanel2
extends RefCounted
## Phase 4L-II Companion UI tabs (inside the [H] Companions panel): Evolution
## Tree, Breeding, Habitat, Work, Equipment, History and Codex. Every button
## goes through CompanionController.ui_action (rules stay in CompanionState /
## CompanionAdvanced). Layout wraps (HFlow rows, word-wrapped labels) so the
## tabs fit 960x540 up to 1920x1080.

const BRANCH_COLOR := {"combat": Color(1.0, 0.55, 0.5), "worker": Color(1.0, 0.82, 0.42), "exploration": Color(0.45, 0.88, 1.0)}
const BRANCH_LABEL := {"combat": "COMBAT", "worker": "WORKER", "exploration": "EXPLORATION"}
const HEAD := Color(0.55, 0.95, 1.0)
const DIM := Color(0.72, 0.8, 0.9)


static func _L(ui, text: String, size := 13, color := Color(0.92, 0.95, 1.0)) -> Label:
	return CompanionPanel._L(ui, text, size, color)


## Label + button line: the label takes the rest of the width and wraps.
static func _hrow(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(r)
	return r


static func _item_name(ui, iid: String) -> String:
	return String(ui.host._db.item(iid).get("name", iid))


static func _need(ui, sel: Dictionary, v: VBoxContainer) -> bool:
	if sel.is_empty():
		v.add_child(_L(ui, "Select a creature in the roster.", 13, DIM))
		return false
	return true


# --- Evolution Tree -----------------------------------------------------------------------

static func evolution_tab(ui, ctl: CompanionController, cs: CompanionState, v: VBoxContainer, c: Dictionary) -> void:
	if not _need(ui, c, v):
		return
	var uid := String(c.unique_creature_id)
	var sid := String(c.species_id)
	var tree := cs.tree_of(sid)
	v.add_child(_L(ui, "EVOLUTION TREE · %s (Lv%d, bond %d)" % [cs.form_name(c), int(c.level), int(c.bond)], 14, HEAD))
	if tree.is_empty():
		var ev := cs.evolution_status(uid)
		v.add_child(_L(ui, "%s evolves along one path." % cs.reg.display_name(sid), 12, DIM))
		if bool(ev.get("available", false)):
			v.add_child(_L(ui, "-> %s · %s" % [String(ev.to_name), ", ".join(PackedStringArray(ev.reasons)) if not (ev.reasons as Array).is_empty() else "ready"], 12))
			CompanionPanel._btn(ui, CompanionPanel._row(v), "Evolve (ship)", "evolve", uid, null, bool(ev.ready) and ctl.at_ship())
		else:
			v.add_child(_L(ui, ", ".join(PackedStringArray(ev.get("reasons", []))), 12, DIM))
		return
	var chosen := String(c.get("evolution_branch", ""))
	var stage := int(c.evolution_stage)
	var ev := cs.evolution_status(uid)
	var ready_by_branch := {}
	for o in ev.get("options", []):
		ready_by_branch[String(o.branch)] = o
	v.add_child(_L(ui, "Base form: %s%s" % [cs.reg.display_name(sid), "  (choose ONE branch: it is permanent)" if chosen == "" else ""], 12,
		Color(0.95, 0.98, 1.0)))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 8)
	v.add_child(cols)
	for b in CompanionState.BRANCHES:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ui._card_style())
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(card)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		card.add_child(col)
		var locked: bool = chosen != "" and chosen != b
		col.add_child(_L(ui, BRANCH_LABEL[b] + (" · LOCKED" if locked else ""), 13, BRANCH_COLOR[b] if not locked else Color(0.45, 0.48, 0.55)))
		var tiers: Array = tree.get(b, [])
		for i in tiers.size():
			var t: Dictionary = tiers[i]
			var reached: bool = chosen == b and stage >= i + 1
			var mark := "✔ " if reached else ("▶ " if chosen == b and stage == i or (chosen == "" and i == 0) else "· ")
			col.add_child(_L(ui, "%s%s (Lv%d · bond %d)" % [mark, String(t.display_name), int(t.min_level), int(t.min_bond)], 12,
				Color(0.55, 1.0, 0.75) if reached else (Color(0.92, 0.95, 1.0) if not locked else Color(0.5, 0.53, 0.6))))
			var bits := PackedStringArray()
			for k: String in (t.get("stat_mult", {}) as Dictionary):
				var m := float(t.stat_mult[k])
				if absf(m - 1.0) > 0.01:
					bits.append("%s %+d%%" % [k.to_upper().left(4), int(round((m - 1.0) * 100.0))])
			if t.get("skill") is Dictionary:
				bits.append("Skill: " + String(t.skill.name))
			if not (t.get("work_roles", []) as Array).is_empty():
				bits.append("Jobs: " + ", ".join(PackedStringArray(t.work_roles)).replace("_", " "))
			if t.get("mount") is Dictionary:
				bits.append("Mount: %s" % String(t.mount.type))
			if String(t.get("requires_module", "")) != "":
				bits.append("Needs %s" % String(t.requires_module).replace("_", " ").capitalize())
			var cost := PackedStringArray()
			for cst in t.get("cost", []):
				cost.append("%d %s (%d)" % [int(cst.count), _item_name(ui, String(cst.item_id)), ui.host.state.bag.count(String(cst.item_id))])
			bits.append("Cost: " + ", ".join(cost))
			col.add_child(_L(ui, " · ".join(bits), 11, DIM if not locked else Color(0.45, 0.48, 0.55)))
		var opt: Dictionary = ready_by_branch.get(b, {})
		if not opt.is_empty():
			if not bool(opt.ready):
				col.add_child(_L(ui, "Needs: " + ", ".join(PackedStringArray(opt.reasons)), 11, Color(1.0, 0.7, 0.5)))
			var need := {}
			for cst in opt.cost:
				need[String(cst.item_id)] = int(need.get(String(cst.item_id), 0)) + int(cst.count)
			var have: bool = ui.host.state.bag.can_remove(need)
			if not have:
				col.add_child(_L(ui, "Materials missing (bag)", 11, Color(1.0, 0.7, 0.5)))
			var btn := CompanionPanel._btn(ui, CompanionPanel._row(col), "Evolve -> %s" % String(opt.to_name), "evolve", uid, b,
				bool(opt.ready) and have and ctl.at_ship() and not bool(c.permanent_death_status))
			if not ctl.at_ship():
				btn.tooltip_text = "Evolve at the ship"
	if not ctl.at_ship():
		v.add_child(_L(ui, "Evolution happens at the ship's Evolution Chamber.", 11, Color(1.0, 0.75, 0.5)))


# --- Breeding --------------------------------------------------------------------------------

static func breeding_tab(ui, ctl: CompanionController, cs: CompanionState, v: VBoxContainer, c: Dictionary) -> void:
	v.add_child(_L(ui, "BREEDING · %s" % ("Breeding Habitat ready" if cs.breeding_ready() else "build a Breeding Habitat (Build Mode [B] or the workbench kit)"), 14, HEAD))
	if not cs.breeding.is_empty():
		var names := PackedStringArray()
		for p in cs.breeding.parents:
			names.append(cs.form_name(cs.find(String(p))))
		var r := _hrow(v)
		r.add_child(_L(ui, "%s · egg in %ds (species fixed: %s)" % [" + ".join(names), int(cs.breeding.remaining_ms) / 1000, cs.reg.display_name(String(cs.breeding.species_id))], 12, Color(1.0, 0.65, 0.9)))
		CompanionPanel._btn(ui, r, "Cancel", "cancel_breed")
	if not _need(ui, c, v):
		return
	var uid := String(c.unique_creature_id)
	var br = cs.reg.species(String(c.species_id)).get("breeding_rules")
	if not br is Dictionary:
		v.add_child(_L(ui, "%s does not breed." % cs.form_name(c), 12, DIM))
		return
	v.add_child(_L(ui, "Parent A: %s · Lv%d (mature at %d) · gen %d · traits %s" % [cs.form_name(c), int(c.level), int(br.maturity_level),
		int(c.get("generation", 0)), ", ".join(PackedStringArray(c.get("traits", [])))], 12))
	var r4 := CompanionPanel._row(v)
	var any := false
	for o in cs.roster:
		var ouid := String(o.unique_creature_id)
		if ouid == uid or bool(o.permanent_death_status) or not (br.compatible as Array).has(String(o.species_id)):
			continue
		any = true
		var chk := cs.breeding_check(uid, ouid, ui.host.state.bag, ctl.at_ship() or cs.outpost_modules.has("breeding_habitat"))
		var pool := PackedStringArray()
		for t in c.get("traits", []) + o.get("traits", []):
			if not pool.has(String(t)):
				pool.append(String(t))
		var b := CompanionPanel._btn(ui, r4, "Breed with %s (gen %d -> %d)" % [cs.form_name(o), int(o.get("generation", 0)),
			maxi(int(c.get("generation", 0)), int(o.get("generation", 0))) + 1], "breed", uid, ouid, bool(chk.ok))
		b.tooltip_text = ("Inheritable: %s" % (", ".join(pool) if not pool.is_empty() else "none")) + ("" if bool(chk.ok) else "\n" + ", ".join(PackedStringArray(chk.reasons)))
		if not bool(chk.ok):
			v.add_child(_L(ui, "with %s: %s" % [cs.form_name(o), ", ".join(PackedStringArray(chk.reasons))], 11, Color(1.0, 0.7, 0.5)))
	if not any:
		v.add_child(_L(ui, "No compatible partner in the roster (%s)" % ", ".join(PackedStringArray(br.compatible)), 11, DIM))
	var food := PackedStringArray()
	for f in br.food:
		food.append("%d %s" % [int(f.count), _item_name(ui, String(f.item_id))])
	v.add_child(_L(ui, "Breeding food: %s · %ds · each parent trait passes at 50%%, small mutation chance, egg variant fixed at laying" % [", ".join(food), int(cs.reg.tune("breeding_s", 120))], 11, DIM))


# --- Habitat ---------------------------------------------------------------------------------

static func habitat_tab(ui, ctl: CompanionController, cs: CompanionState, v: VBoxContainer, c: Dictionary) -> void:
	var cx: CompanionAdvanced = ui.host.state.compx
	var habs := cx.structures_of("creature_habitat")
	v.add_child(_L(ui, "HABITATS (%d) · build them in Build Mode [B] (Tab cycles to the habitat modules)" % habs.size(), 14, HEAD))
	for mid in ["feeding_station", "companion_rest_pad", "breeding_habitat", "advanced_incubator", "creature_medical_station"]:
		var n := cx.structures_of(mid).size()
		var extra := ""
		if mid == "feeding_station":
			var food := 0
			for st in cx.structures_of(mid):
				food += (cx._rec(String(st.id)).food as Inventory).total()
			extra = " · %d food stocked" % food
		v.add_child(_L(ui, "%s: %s%s" % [String(cx.habitat_def(mid).get("label", mid)), "built x%d" % n if n > 0 else "not built", extra], 12,
			Color(0.6, 1.0, 0.8) if n > 0 else DIM))
	if habs.is_empty():
		v.add_child(_L(ui, "No Creature Habitat yet: creatures live at the ship.", 12, Color(1.0, 0.75, 0.5)))
	var uid := String(c.get("unique_creature_id", ""))
	for h in habs:
		var hid := String(h.id)
		var rec: Dictionary = cx._rec(hid)
		v.add_child(HSeparator.new())
		v.add_child(_L(ui, "%s · %s · %s · %d/%d%s" % [String(ui.host.state.outpost.module_def("creature_habitat").get("name", "Habitat")), hid,
			cx.habitat_kind(hid).to_upper(), (rec.assigned as Array).size(), cx.capacity_of(hid), "  (opened here)" if hid == String(ui.comp_structure) else ""],
			13, Color(0.95, 0.98, 1.0)))
		for a in rec.assigned:
			var ac := cs.find(String(a))
			var r := _hrow(v)
			var comfy := "comfortable" if cx.comfortable(String(a)) else "wrong climate (morale drops)"
			r.add_child(_L(ui, "%s · %s · %s" % [cs.form_name(ac), CompanionPanel.STATUS_LABEL.get(String(ac.active_status), ""), comfy], 12))
			CompanionPanel._btn(ui, r, "Move out", "unhouse", String(a))
		if uid != "" and String(c.get("assigned_habitat", "ship")) != hid and not bool(c.permanent_death_status):
			CompanionPanel._btn(ui, CompanionPanel._row(v), "House %s here" % cs.form_name(c), "house", uid, hid, (rec.assigned as Array).size() < cx.capacity_of(hid))
	v.add_child(_L(ui, "Housed creatures eat from Feeding Stations within 9 m, rest twice as fast beside a Rest Pad and heal near a Medical Station. A matching climate (forest / cavern / aquatic / thermal) raises bond.", 11, DIM))


# --- Work ------------------------------------------------------------------------------------

static func work_tab(ui, ctl: CompanionController, cs: CompanionState, v: VBoxContainer, c: Dictionary) -> void:
	var cx: CompanionAdvanced = ui.host.state.compx
	v.add_child(_L(ui, "CREATURE LABOR · %d working · research %d" % [cx.jobs.size(), cx.research_points], 14, HEAD))
	var uids := cx.jobs.keys()
	uids.sort()
	for wuid in uids:
		var j: Dictionary = cx.jobs[wuid]
		var wc := cs.find(String(wuid))
		var r := _hrow(v)
		var carry := "" if int(j.carry_count) == 0 else " · carrying %d %s" % [int(j.carry_count), _item_name(ui, String(j.carry_item))]
		var col := Color(0.55, 1.0, 0.75) if String(j.state) in ["Working", "Transporting", "Guarding", "Researching"] else Color(1.0, 0.72, 0.45)
		r.add_child(_L(ui, "%s · %s · %s · stamina %d · food %d%s" % [cs.form_name(wc), String(cx.job_def(String(j.job)).get("label", j.job)),
			String(j.state).to_upper(), int(wc.stamina), int(wc.hunger), carry], 12, col))
		CompanionPanel._btn(ui, r, "Stop", "cancel_job", String(wuid))
	if not _need(ui, c, v):
		return
	var uid := String(c.unique_creature_id)
	v.add_child(HSeparator.new())
	v.add_child(_L(ui, "%s · home: %s · can do: %s" % [cs.form_name(c), String(c.get("assigned_habitat", "ship")),
		", ".join(PackedStringArray(cs.jobs_of(c))).replace("_", " ")], 12))
	if cx.home_of(uid).is_empty():
		v.add_child(_L(ui, "House it in a Creature Habitat first (Habitat tab): the habitat is its work area (14 m, same layer).", 12, Color(1.0, 0.75, 0.5)))
	var r2 := CompanionPanel._row(v)
	for job in CompanionState.BASE_JOBS:
		var jd := cx.job_def(job)
		var ok := cs.jobs_of(c).has(job) and not cx.home_of(uid).is_empty() and String(c.active_status) not in ["downed", "breeding", "dead"]
		var b := CompanionPanel._btn(ui, r2, String(jd.get("label", job)), "job", uid, job, ok and String(c.get("job", "")) != job)
		b.tooltip_text = "Works at: %s · %ds cycle · %d stamina" % [String(jd.get("target", "")).replace("_", " "), int(jd.get("cycle_s", 0)), int(jd.get("stamina", 0))]
	v.add_child(_L(ui, "Loop: Miner -> Field Storage -> Transporter -> Alloy Furnace -> Field Storage. Workers stop when hungry, tired (rest), the storage is full, materials or power run out, or nothing is in reach.", 11, DIM))


# --- Equipment -------------------------------------------------------------------------------

static func equipment_tab(ui, ctl: CompanionController, cs: CompanionState, v: VBoxContainer, c: Dictionary) -> void:
	if not _need(ui, c, v):
		return
	var uid := String(c.unique_creature_id)
	var bag: Inventory = ui.host.state.bag
	var cx: CompanionAdvanced = ui.host.state.compx
	v.add_child(_L(ui, "EQUIPMENT · %s" % cs.form_name(c), 14, HEAD))
	var gear := String(c.equipped_gear)
	v.add_child(_L(ui, "Environment gear: %s" % ("none" if gear == "" else _item_name(ui, gear)), 12))
	var env := cs.env_check(uid, ctl._region_now())
	v.add_child(_L(ui, "Here (%s): %s" % [ctl._region_now(), "OK" if bool(env.ok) else "needs " + ", ".join(env.missing_names)], 12,
		Color(0.55, 1.0, 0.75) if bool(env.ok) else Color(1.0, 0.6, 0.45)))
	var r := CompanionPanel._row(v)
	if gear != "":
		CompanionPanel._btn(ui, r, "Take off", "unequip", uid)
	for gid: String in (cs.reg.data.get("environment_gear", {}) as Dictionary):
		if bag.count(gid) > 0 and gid != gear:
			CompanionPanel._btn(ui, r, "Equip %s" % _item_name(ui, gid), "equip", uid, gid)
	var m := cs.mount_of(c)
	v.add_child(HSeparator.new())
	if m.is_empty():
		v.add_child(_L(ui, "Mount: this form cannot be ridden (Worker/Exploration branches of Moss Shellback and Hollow Grazer can).", 12, DIM))
	else:
		v.add_child(_L(ui, "Mount: %s · speed %.1f · %.1f stamina/s%s · saddle: %s" % [String(m.type).to_upper(), float(m.speed), float(m.stamina_per_s),
			" · can dive" if bool(m.get("dive", false)) else "", "none" if String(c.saddle) == "" else _item_name(ui, String(c.saddle))], 12))
		var r2 := CompanionPanel._row(v)
		if String(c.saddle) != "":
			CompanionPanel._btn(ui, r2, "Remove saddle", "unsaddle", uid)
		for sd in ["riding_saddle", "aquatic_saddle"]:
			if bag.count(sd) > 0 and cx.saddle_types(sd).has(String(m.type)) and String(c.saddle) != sd:
				CompanionPanel._btn(ui, r2, "Fit %s" % _item_name(ui, sd), "saddle", uid, sd)
		v.add_child(_L(ui, "Ride: make it your active companion, stand beside it and press [E]. [E] again gets off.", 11, DIM))
	v.add_child(HSeparator.new())
	var r3 := CompanionPanel._row(v)
	CompanionPanel._btn(ui, r3, "Use Creature Medkit (%d)" % bag.count("creature_medkit"), "medkit", uid, null,
		String(c.active_status) == CompanionState.STATUS_DOWNED and bag.count("creature_medkit") > 0)


# --- History ---------------------------------------------------------------------------------

static func history_tab(ui, ctl: CompanionController, cs: CompanionState, v: VBoxContainer, c: Dictionary) -> void:
	if not _need(ui, c, v):
		return
	v.add_child(_L(ui, "HISTORY · %s (%s)" % [String(c.nickname), cs.form_name(c)], 14, HEAD))
	var parents := PackedStringArray()
	for p in c.get("parentage", []):
		var pc := cs.find(String(p))
		parents.append("%s (%s)" % [String(p), cs.form_name(pc) if not pc.is_empty() else "gone"])
	v.add_child(_L(ui, "Id %s · source %s · generation %d · variant %d · parents: %s" % [String(c.unique_creature_id), String(c.source),
		int(c.get("generation", 0)), int(c.get("variant", 0)), "wild-born" if parents.is_empty() else ", ".join(parents)], 12))
	v.add_child(_L(ui, "Branch: %s · stage %d · regions: %s" % [String(c.get("evolution_branch", "")).capitalize() if String(c.get("evolution_branch", "")) != "" else "base",
		int(c.evolution_stage), ", ".join(PackedStringArray(c.get("regions_seen", []))) if not (c.get("regions_seen", []) as Array).is_empty() else "none yet"], 12))
	if bool(c.permanent_death_status):
		v.add_child(_L(ui, "DECEASED · kept in the record", 12, Color(0.75, 0.6, 0.6)))
	for line in c.get("history", []):
		v.add_child(_L(ui, "• " + String(line), 12, DIM))


# --- Codex -----------------------------------------------------------------------------------

static func codex_tab(ui, ctl: CompanionController, cs: CompanionState, v: VBoxContainer) -> void:
	var ids := cs.reg.species_ids()
	ids.sort()
	var known := 0
	for sid: String in ids:
		if cs.discovery_of(sid) != "unknown":
			known += 1
	v.add_child(_L(ui, "CREATURE CODEX · %d/%d discovered" % [known, ids.size()], 14, HEAD))
	for sid: String in ids:
		var d := cs.discovery_of(sid)
		if d == "unknown":
			v.add_child(_L(ui, "??? · unknown", 11, Color(0.45, 0.5, 0.58)))
			continue
		var s := cs.reg.species(sid)
		var line := "%s · %s · %s · %s" % [cs.reg.display_name(sid), d.to_upper(), String(s.get("rarity", "")).capitalize(), String(s.get("habitat_kind", "")).capitalize()]
		var tree := cs.tree_of(sid)
		if not tree.is_empty() and cs.discovery_rank(sid) >= CompanionState.DISCOVERY.find("scanned"):
			var forms := PackedStringArray()
			for b in CompanionState.BRANCHES:
				for t in tree.get(b, []):
					forms.append(String(t.display_name))
			line += " · forms: " + ", ".join(forms)
		v.add_child(_L(ui, line, 11, Color(0.82, 0.9, 0.98)))
