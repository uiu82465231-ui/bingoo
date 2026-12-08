class_name IndustryPanel
extends RefCounted
## Phase 4M Industrial Management window ([8], a Phase4JUI tab).
## Eight sub-tabs: Overview, Production, Logistics, Power, Storage, Workers,
## Drones, Research. Every button goes through IndustryController.ui_action,
## so the rules stay in IndustryState. Buttons are named Act_ind_<action>_<arg>
## (Web QA clicks them by their centres, like the Companion tabs).

const TABS := [["overview", "Overview"], ["production", "Production"], ["logistics", "Logistics"], ["power", "Power"],
	["storage", "Storage"], ["workers", "Workers"], ["drones", "Drones"], ["research", "Research"],
	["blueprints", "Blueprints"], ["analytics", "Analytics"], ["vehicles", "Vehicles"], ["shipyard", "Shipyard"]]


static func render(ui) -> void:
	var ctl: IndustryController = ui.host.industry_ctl
	var I: IndustryState = ui.host.state.ind
	I.refresh()
	var counts := _counts(I)
	ui._header_sub.text = "Factory: %d buildings · %d machines · %d networks · research %s" % [I.ent.size(), int(counts.get("machine", 0)),
		I.networks().size(), String(I.research_node(I.research_active).get("name", "idle")) if I.research_active != "" else "idle"]
	if String(ui.ind_msg) != "":
		ui._body_host.add_child(_L(ui, String(ui.ind_msg), 13, Color(1.0, 0.75, 0.5) if ui.ind_msg_bad else Color(0.55, 1.0, 0.75)))
	var tabs := _row(ui._body_host)
	for tb in TABS:
		var on: bool = String(ui.ind_tab) == String(tb[0])
		var b: Button = ui._styled_button(String(tb[1]), Color(0.14, 0.32, 0.40) if on else Color(0.07, 0.11, 0.19),
			Color(0.55, 1.0, 0.9) if on else Color(0.7, 0.8, 0.92), 12)
		b.name = "Act_ind_tab_%s" % String(tb[0])
		var tid := String(tb[0])
		b.pressed.connect(func() -> void: ui.industry_action("tab", tid))
		tabs.add_child(b)
	var body := _column(ui, ui._body_host)
	match String(ui.ind_tab):
		"overview":
			_overview(ui, ctl, I, body, counts)
		"production":
			_production(ui, I, body)
		"logistics":
			_logistics(ui, I, body)
		"power":
			_power(ui, I, body)
		"storage":
			_storage(ui, I, body)
		"workers":
			_workers(ui, I, body)
		"drones":
			_drones(ui, I, body)
		"research":
			_research(ui, I, body)
		"blueprints":
			_blueprints(ui, I, body)
		"analytics":
			_analytics(ui, I, body)
		"vehicles":
			_vehicles(ui, I, body)
		"shipyard":
			_shipyard(ui, I, body)


static func _counts(I: IndustryState) -> Dictionary:
	var out := {}
	for sid in I.ent:
		var k := I.kind_of(String(sid))
		out[k] = int(out.get(k, 0)) + 1
	return out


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


static func _column(ui, parent: Control) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", ui._card_style())
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var sc := ScrollContainer.new()
	sc.name = "IndScroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 5)
	sc.add_child(v)
	return v


static func _btn(ui, parent: Control, label: String, action: String, a: Variant = "", b: Variant = "", enabled := true) -> Button:
	var bt: Button = ui._styled_button(label, Color(0.12, 0.28, 0.30) if enabled else Color(0.12, 0.13, 0.18),
		Color(0.45, 0.98, 0.84) if enabled else Color(0.32, 0.36, 0.44), 12)
	bt.name = "Act_ind_%s_%s" % [action, str(a).replace("_", "-") if str(a) != "" else "x"]
	bt.disabled = not enabled
	bt.pressed.connect(func() -> void: ui.industry_action(action, a, b))
	parent.add_child(bt)
	return bt


static func _line(ui, parent: Control, icon_id: String, text: String, col: Color) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	var dot := ColorRect.new()
	dot.color = col
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(dot)
	if icon_id != "":
		var tr := TextureRect.new()
		tr.texture = ui.host.industry_ctl.icon(icon_id)
		tr.custom_minimum_size = Vector2(22, 22)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(tr)
	var l := _L(ui, text, 12)
	h.add_child(l)
	return h


static func _name(I: IndustryState, sid: String) -> String:
	return "%s %s" % [String(I.bdef(String(I.outpost.structures[sid].module_id)).get("name", sid)), sid.get_slice("_", 1)]


static func _first_output(I: IndustryState, e: Dictionary) -> String:
	var r := I.recipe(String(e.get("recipe", "")))
	for k in r.get("outputs", {}):
		return String(k)
	return ""


# --- Tabs ------------------------------------------------------------------------------------------

static func _overview(ui, ctl: IndustryController, I: IndustryState, v: VBoxContainer, counts: Dictionary) -> void:
	if I.ent.is_empty():
		v.add_child(_L(ui, "No industrial buildings yet. Open Build Mode [B], press [9] for a category (Production, Logistics, Power, Storage, Transport, Research) or [0] to search. Tier 1 machines and the Research Station need no research; a Power Unit or a Bio-Fuel Generator powers them.", 13, Color(0.75, 0.85, 0.95)))
	var parts := PackedStringArray()
	for k in ["machine", "conveyor", "inserter", "flow", "storage", "generator", "battery", "power_node", "drone_station", "lift", "research"]:
		if counts.has(k):
			parts.append("%s %d" % [k.replace("_", " ").capitalize(), int(counts[k])])
	v.add_child(_L(ui, "Buildings: " + (", ".join(parts) if not parts.is_empty() else "none"), 13))
	# Status board: how many machines in each state, worst first.
	var st := {}
	for sid in I.ent:
		if I.kind_of(String(sid)) == "machine":
			var s := I.machine_status(String(sid))
			st[s] = int(st.get(s, 0)) + 1
	for s in ["No Power", "Output Full", "Low Power", "Waiting for Input", "No Recipe", "Working", "Idle", "Disabled"]:
		if st.has(s):
			_line(ui, v, "", "%d machine(s): %s" % [int(st[s]), s], IndustryController.status_color(s))
	var sup := 0
	var dem := 0
	var bat := 0
	var cap := 0
	for ns in I.net_stats():
		sup += int(ns.supply_w)
		dem += int(ns.demand_w)
		bat += int(ns.battery_j)
		cap += int(ns.battery_cap_j)
	_line(ui, v, "", "Power: supply %.1f kW · demand %.1f kW · batteries %d / %d kJ" % [sup / 1000.0, dem / 1000.0, bat / 1000, cap / 1000],
		IndustryController.COL_MINT if sup >= dem else IndustryController.COL_RED)
	_line(ui, v, "", "Crafted so far: %d · items moved: %d · drones: %d · factory workers: %d" % [int(I.stats.crafted), int(I.stats.moved), I.air.drones.size(), I.labor.workers.size()], IndustryController.COL_DIM)
	var tot := I.total_items()
	var keys := tot.keys()
	keys.sort()
	var shown := 0
	var row := _row(v)
	for k in keys:
		if shown >= 18:
			break
		shown += 1
		var h := HBoxContainer.new()
		var tr := TextureRect.new()
		tr.texture = ctl.icon(String(k))
		tr.custom_minimum_size = Vector2(20, 20)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(tr)
		h.add_child(ui._mk_label("%d" % int(tot[k]), 12))
		row.add_child(h)


static func _production(ui, I: IndustryState, v: VBoxContainer) -> void:
	var any := false
	for sid in I._sorted_sids():
		if I.kind_of(sid) != "machine":
			continue
		any = true
		var e: Dictionary = I.ent[sid]
		var r := I.recipe(String(e.recipe))
		var pct := int(100.0 * float(e.progress_ms) / float(maxi(1, int(r.get("ms", 1)))))
		var ins := PackedStringArray()
		for k in r.get("inputs", {}):
			ins.append("%d/%d %s" % [int((e.inb as Dictionary).get(k, 0)), int(r.inputs[k]), I.item_name(String(k))])
		var outs := PackedStringArray()
		for k in e.outb:
			outs.append("%d %s" % [int(e.outb[k]), I.item_name(String(k))])
		var op := I.labor.operator_boost_pm(sid)
		_line(ui, v, _first_output(I, e), "%s · %s · %d%% · in: %s · out: %s%s" % [_name(I, sid), String(e.status), pct, ", ".join(ins) if not ins.is_empty() else "-",
			", ".join(outs) if not outs.is_empty() else "-", (" · operator +%d%%" % (op / 10)) if op > 0 else ""], IndustryController.status_color(String(e.status)))
		var row := _row(v)
		_btn(ui, row, "Recipe >", "recipe", sid)
		_btn(ui, row, "Turn off" if bool(e.enabled) else "Turn on", "toggle", sid)
	if not any:
		v.add_child(_L(ui, "No production machines built.", 12, Color(0.75, 0.82, 0.92)))


static func _logistics(ui, I: IndustryState, v: VBoxContainer) -> void:
	var belts := 0
	var on_belts := 0
	for sid in I.ent:
		var k := I.kind_of(String(sid))
		if k == "conveyor" or k == "conveyor_link":
			belts += 1
			on_belts += (I.ent[sid].items as Array).size()
	v.add_child(_L(ui, "Belts: %d · items on belts: %d · underground links paired: %d" % [belts, on_belts, I._links.size()], 13))
	for sid in I._sorted_sids():
		var k := I.kind_of(sid)
		if k == "inserter":
			var e: Dictionary = I.ent[sid]
			_line(ui, v, String(e.held), "%s · %s%s" % [_name(I, sid), String(e.status), (" · filter %s" % I.item_name(String(e.filter))) if String(e.filter) != "" else ""],
				IndustryController.status_color(String(e.status)))
		elif k == "flow":
			var e2: Dictionary = I.ent[sid]
			var flow := String(I.bdef(String(I.outpost.structures[sid].module_id)).get("flow", ""))
			var extra := ""
			if flow == "sorter":
				extra = " · left: %s" % (I.item_name(String(e2.filter)) if String(e2.filter) != "" else "(set with Tab)")
			elif flow == "gate":
				extra = " · %s" % ("open" if I.gate_open(sid) else "closed")
			_line(ui, v, String(e2.buf[0]) if not (e2.buf as Array).is_empty() else "", "%s · buffer %d%s" % [_name(I, sid), (e2.buf as Array).size(), extra], IndustryController.COL_MINT)
			if flow == "gate":
				_btn(ui, _row(v), "Open / Close", "gate", sid)


static func _power(ui, I: IndustryState, v: VBoxContainer) -> void:
	if I.networks().is_empty():
		v.add_child(_L(ui, "No power network. A Power Unit, a generator, a battery or a pole/cable starts one; consumers join the first node within its link range.", 12, Color(0.75, 0.82, 0.92)))
	for ns in I.net_stats():
		var ok := int(ns.supply_w) + (1 if int(ns.battery_j) > 0 else 0) >= int(ns.demand_w)
		_line(ui, v, "", "Network %d · supply %.1f kW · demand %.1f kW · used %.1f kW · battery %d/%d kJ · %d nodes, %d consumers, %d generators" % [int(ns.id),
			int(ns.supply_w) / 1000.0, int(ns.demand_w) / 1000.0, int(ns.used_w) / 1000.0, int(ns.battery_j) / 1000, int(ns.battery_cap_j) / 1000,
			int(ns.nodes), int(ns.consumers), int(ns.generators)], IndustryController.COL_MINT if ok else IndustryController.COL_RED)
	for sid in I._sorted_sids():
		match I.kind_of(sid):
			"generator":
				var e: Dictionary = I.ent[sid]
				var fuel := PackedStringArray()
				for st in (e.fuel as Inventory).stacks:
					fuel.append("%d %s" % [int(st.count), I.item_name(String(st.item_id))])
				_line(ui, v, "", "%s · %.1f kW · %s · fuel: %s" % [_name(I, sid), float(e.out_w) / 1000.0, "on" if bool(e.on) else "off", ", ".join(fuel) if not fuel.is_empty() else "-"],
					IndustryController.COL_MINT if int(e.out_w) > 0 else IndustryController.COL_AMBER)
				_btn(ui, _row(v), "On / Off", "gen", sid)
			"power_controller":
				_line(ui, v, "", "%s · battery reserve for essentials %d%%" % [_name(I, sid), int(I.ent[sid].reserve_pct)], IndustryController.COL_MINT)
				_btn(ui, _row(v), "Reserve +10%", "reserve", sid)
			"power_switch":
				var cl: bool = bool(I.ent[sid].get("closed", true))
				_line(ui, v, "", "%s · breaker %s" % [_name(I, sid), "CLOSED (bridged)" if cl else "OPEN (isolated)"],
					IndustryController.COL_MINT if cl else IndustryController.COL_AMBER)
				_btn(ui, _row(v), "Open Breaker" if cl else "Close Breaker", "sw", sid)


static func _storage(ui, I: IndustryState, v: VBoxContainer) -> void:
	var any := false
	for sid in I._sorted_sids():
		if I.kind_of(sid) != "storage":
			continue
		any = true
		var e: Dictionary = I.ent[sid]
		var inv: Inventory = e.inv
		var parts := PackedStringArray()
		for st in inv.stacks:
			parts.append("%d %s" % [int(st.count), I.item_name(String(st.item_id))])
		var flt: Array = e.filter
		_line(ui, v, String(inv.stacks[0].item_id) if not inv.stacks.is_empty() else "", "%s · %d/%d slots · priority %d%s · %s" % [_name(I, sid), inv.stacks.size(), inv.slots, int(e.priority),
			(" · only %s" % ", ".join(PackedStringArray(flt))) if not flt.is_empty() else "", ", ".join(parts) if not parts.is_empty() else "empty"],
			IndustryController.COL_RED if inv.stacks.size() >= inv.slots else IndustryController.COL_MINT)
		var row := _row(v)
		_btn(ui, row, "Priority -", "prio", sid, -1)
		_btn(ui, row, "Priority +", "prio", sid, 1)
		_btn(ui, row, "Filter: first item" if flt.is_empty() else "Clear filter", "sfilter", sid)
		_btn(ui, row, "Reserve 5 of first item", "sreserve", sid, 5, not inv.stacks.is_empty())
	if not any:
		v.add_child(_L(ui, "No industrial storage built (Industrial Storage, Ore Silo, Biological Storage, Component Warehouse, Logistics Container).", 12, Color(0.75, 0.82, 0.92)))


static func _workers(ui, I: IndustryState, v: VBoxContainer) -> void:
	var cs: CompanionState = ui.host.state.comp
	v.add_child(_L(ui, "Creatures housed in a Creature Habitat work in the factory within %d m of it: Hauler (Transporter job), Operator (Processor Assistant), Supplier (Miner), Researcher (Research Assistant)." % int(I.labor.radius()), 12, Color(0.75, 0.85, 0.95)))
	for uid in I.labor._ids():
		var w: Dictionary = I.labor.workers[uid]
		var c := cs.find(String(uid))
		var site := String(w.site)
		_line(ui, v, String(w.carry_item), "%s · %s%s · %s · stamina %d · cycles %d" % [cs.form_name(c) if not c.is_empty() else uid, String(w.role).capitalize(),
			(" at " + _name(I, site)) if site != "" and I.outpost.structures.has(site) else "", String(w.state), int(c.get("stamina", 0)), int(w.cycles)],
			IndustryController.status_color("Working" if String(w.state) in ["Working", "Transporting", "Researching"] else ("No Power" if String(w.state) in ["Downed", "No Accessible Target"] else "Waiting")))
		_btn(ui, _row(v), "Recall", "recall", String(uid))
	v.add_child(HSeparator.new())
	for c in cs.roster:
		var uid2 := String(c.unique_creature_id)
		if I.labor.busy(uid2) or bool(c.permanent_death_status):
			continue
		var roles := PackedStringArray()
		for role in IndustryLabor.ROLES:
			if cs.jobs_of(c).has(String(IndustryLabor.ROLES[role])):
				roles.append(String(role))
		if roles.is_empty():
			continue
		v.add_child(_L(ui, "%s · %s · can be: %s" % [cs.form_name(c), String(c.active_status), ", ".join(roles)], 12))
		var row := _row(v)
		for role in roles:
			_btn(ui, row, "Assign %s" % role.capitalize(), "assign", uid2, role)


static func _drones(ui, I: IndustryState, v: VBoxContainer) -> void:
	if I.air.drones.is_empty():
		v.add_child(_L(ui, "No cargo drones. Build a Cargo Drone Station (Robotics I), make a Light Cargo Drone at an assembler and press [E] at the station with it in the bag.", 12, Color(0.75, 0.82, 0.92)))
	for id in I.air._ids():
		var d: Dictionary = I.air.drones[id]
		var st := I.air.stats_of(String(d.kind))
		var cargo := PackedStringArray()
		for k in d.cargo:
			cargo.append("%d %s" % [int(d.cargo[k]), I.item_name(String(k))])
		var route := "%s -> %s%s" % [_name(I, String(d.src)) if String(d.src) != "" else "?", _name(I, String(d.dst)) if String(d.dst) != "" else "?",
			(" (%s only)" % I.item_name(String(d.item))) if String(d.item) != "" else ""]
		var eta := I.air.drone_eta_s(String(id))
		var eta_s := (" · ETA %.1fs" % eta) if eta > 0.0 else ""
		_line(ui, v, String(d.kind), "%s · %s%s · energy %d%% · cargo %s · %s · trips %d, delivered %d" % [String(id), String(d.state), eta_s,
			int(100.0 * float(d.energy_j) / float(st.get("energy_j", 1))), ", ".join(cargo) if not cargo.is_empty() else "-", route, int(d.trips), int(d.delivered)],
			IndustryController.status_color(String(d.state)))
		var row := _row(v)
		_btn(ui, row, "Source >", "dsrc", String(id))
		_btn(ui, row, "Destination >", "ddst", String(id))
		_btn(ui, row, "Item >", "ditem", String(id))
		_btn(ui, row, "Apply route", "droute", String(id))
		_btn(ui, row, "Recall" if bool(d.enabled) else "Resume", "drecall", String(id))
		var pend: Dictionary = ui.ind_route.get(String(id), {})
		if not pend.is_empty():
			v.add_child(_L(ui, "  Planned: %s -> %s, %s" % [_name(I, String(pend.get("src", ""))) if String(pend.get("src", "")) != "" else "?",
				_name(I, String(pend.get("dst", ""))) if String(pend.get("dst", "")) != "" else "?", I.item_name(String(pend.get("item", ""))) if String(pend.get("item", "")) != "" else "any item"], 12, Color(0.8, 0.9, 1.0)))
	# Lifts.
	for sid in I._sorted_sids():
		if I.kind_of(sid) == "lift":
			var e: Dictionary = I.ent[sid]
			_line(ui, v, "transport_container", "%s · %s · target %s · %d items waiting" % [_name(I, sid), String(e.status), String(e.target_layer) if String(e.target_layer) != "" else "-", (e.inv as Inventory).total()],
				IndustryController.status_color(String(e.status)))


static func _research(ui, I: IndustryState, v: VBoxContainer) -> void:
	if ui.host != null and ui.host.state.exp4q != null:
		ui.host.state.exp4q.trigger_tip("open_research")
	if I.research_active != "":
		var n := I.research_node(I.research_active)
		var pct := int(100.0 * float(I.research_ms) / float(n.ms))
		_line(ui, v, "", "Researching %s · %d%% (%d / %d s)" % [String(n.name), pct, I.research_ms / 1000, int(n.ms) / 1000], IndustryController.COL_MINT)
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.value = pct
		bar.show_percentage = false
		bar.custom_minimum_size.y = 10
		v.add_child(bar)
		_btn(ui, _row(v), "Cancel (materials are not returned)", "rcancel", I.research_active)
	var ready_nodes: Array = []
	var cats := {}
	for n in I.research_nodes():
		var nid := String(n.id)
		var done := I.research_done.has(nid)
		if not done and I.research_block(nid) == "":
			ready_nodes.append(n)
			continue
		if not cats.has(String(n.category)):
			cats[String(n.category)] = []
		(cats[String(n.category)] as Array).append(n)
	if not ready_nodes.is_empty():
		v.add_child(_L(ui, "READY TO START", 12, IndustryController.COL_MINT))
		for rn in ready_nodes:
			_research_row(ui, I, v, rn)
	for cat in cats:
		v.add_child(_L(ui, String(cat).replace("_", " ").to_upper(), 12, Color(0.55, 0.95, 1.0)))
		for n in cats[cat]:
			_research_row(ui, I, v, n)


static func _research_row(ui, I: IndustryState, v: VBoxContainer, n: Dictionary) -> void:
	var nid := String(n.id)
	var done := I.research_done.has(nid)
	var why := "" if done else I.research_block(nid)
	var cost := PackedStringArray()
	for k in n.cost:
		cost.append("%d %s" % [int(n.cost[k]), I.item_name(String(k))])
	var deps := PackedStringArray()
	for d in n.deps:
		deps.append(String(I.research_node(String(d)).get("name", d)))
	var col := IndustryController.COL_MINT if done else (IndustryController.COL_AMBER if why == "" or why.begins_with("Station needs") else IndustryController.COL_DIM)
	_line(ui, v, "", "%s%s · %d s · cost %s%s · %s" % [String(n.name), "  [DONE]" if done else "", int(n.ms) / 1000, ", ".join(cost),
		(" · after " + ", ".join(deps)) if not deps.is_empty() else "", String(n.description)], col)
	if not done:
		var row := _row(v)
		_btn(ui, row, "Start" if why == "" else why, "rstart", nid, "", why == "")


static func _blueprints(ui, I: IndustryState, v: VBoxContainer) -> void:
	var bp: BlueprintState = ui.host.state.blueprints
	if bp == null:
		return
	var top := _row(v)
	_btn(ui, top, "Capture Nearby (12x12m)", "bp_capture", "12")
	if not bp.ghosts.is_empty():
		_btn(ui, top, "Complete Ghosts (%d)" % bp.ghosts.size(), "bp_complete_ghosts", "")
		_btn(ui, top, "Clear Ghosts", "bp_clear_ghosts", "")
	if bp.blueprints.is_empty():
		v.add_child(_L(ui, "No blueprints saved yet. Stand near a factory layout and click Capture Nearby (up to 16x16 m, 128 buildings). Blueprints store layout, elevation, rotation, recipes and filters — never items or fuel.", 12, Color(0.75, 0.85, 0.95)))
		return
	for rec in bp.blueprints:
		var bid := String(rec.id)
		var cost := bp.cost_of(bid)
		var cparts := PackedStringArray()
		for k in cost:
			cparts.append("%d %s" % [int(cost[k]), I.item_name(String(k))])
		_line(ui, v, "", "%s · %d buildings · cost: %s" % [String(rec.name), (rec.entries as Array).size(), ", ".join(cparts) if not cparts.is_empty() else "free"], IndustryController.COL_MINT)
		var row := _row(v)
		_btn(ui, row, "Build All Here", "bp_build", bid)
		_btn(ui, row, "Ghost Plan", "bp_plan", bid)
		_btn(ui, row, "Rotate 90", "bp_rot", bid)
		_btn(ui, row, "Mirror X", "bp_mirror", bid)
		_btn(ui, row, "Duplicate", "bp_dup", bid)
		_btn(ui, row, "Delete", "bp_del", bid)


static func _analytics(ui, I: IndustryState, v: VBoxContainer) -> void:
	if I.analytics == null:
		return
	var win: String = String(ui.get_meta("ana_win", "1m"))
	var wrow := _row(v)
	for w in ["1m", "5m", "30m"]:
		_btn(ui, wrow, "Window %s%s" % [w, " *" if w == win else ""], "ana_win", w)
	var sm := I.analytics.summary(win)
	var surp: float = float(sm.power_surplus_kw)
	_line(ui, v, "", "Power (%s): supply %.1f kW · demand %.1f kW · %s %.1f kW · battery %.0f%%" % [
		win, float(sm.power_supply_kw), float(sm.power_demand_kw),
		"surplus" if surp >= 0.0 else "DEFICIT", absf(surp), float(sm.battery_pct)],
		IndustryController.COL_MINT if surp >= 0.0 else IndustryController.COL_RED)
	_line(ui, v, "", "Machines utilization %.1f%% · Storage fill %.1f%% · Belts %.1f/m · Drones %.1f/m" % [
		float(sm.utilization_pct), float(sm.storage_fill_pct),
		float(sm.belt_moved_per_min), float(sm.drone_delivered_per_min)], IndustryController.COL_MINT)
	var net: Dictionary = sm.net_per_min
	if not net.is_empty():
		v.add_child(_L(ui, "ITEM THROUGHPUT (%s / min)" % win, 12, Color(0.55, 0.95, 1.0)))
		var ks := net.keys()
		ks.sort()
		for k in ks:
			var prod_r := float((sm.produced_per_min as Dictionary).get(k, 0.0))
			var cons_r := float((sm.consumed_per_min as Dictionary).get(k, 0.0))
			var net_r := float(net[k])
			_line(ui, v, String(k), "%s · +%.1f/m produced · -%.1f/m consumed · net %+.1f/m" % [
				I.item_name(String(k)), prod_r, cons_r, net_r],
				IndustryController.COL_MINT if net_r >= 0.0 else IndustryController.COL_AMBER)
	var bns: Array = sm.bottlenecks
	v.add_child(_L(ui, "BOTTLENECKS (%d)" % bns.size(), 12, Color(1.0, 0.72, 0.42)))
	if bns.is_empty():
		v.add_child(_L(ui, "No active factory bottlenecks detected.", 12, Color(0.65, 0.92, 0.75)))
	else:
		for b in bns:
			var p: Array = b.pos
			_line(ui, v, "", "%s (%s) · %s · %s Lv%d at (%.0f, %.0f)" % [
				String(b.name), String(b.sid), String(b.reason), String(b.layer), int(b.elevation),
				float(p[0]), float(p[2])], IndustryController.status_color(String(b.reason)))


static func _vehicles(ui, I: IndustryState, v: VBoxContainer) -> void:
	var ve: VehicleEngineering = ui.host.state.vehicles
	if ve == null:
		return
	var ws := ve.has_workshop()
	_line(ui, v, "", "Vehicle Workshop: %s · Rover HP %d/%d, Energy %d/%d, Cargo %d slots, Speed %.0f%% · Drone HP %d/%d, Energy %d/%d" % [
		"ONLINE" if ws else "NOT BUILT (build in Build Mode [B] -> Transport)",
		ve.rover_hp, ve.rover_max_hp(), ve.rover_energy, ve.rover_max_energy(), ve.rover_cargo_slots(),
		ve.rover_speed_mult() * 100.0, ve.drone_hp, ve.drone_max_hp(), ve.drone_energy, ve.drone_max_energy()],
		IndustryController.COL_MINT if ws else IndustryController.COL_AMBER)
	if ws:
		_btn(ui, _row(v), "Repair & Recharge All Vehicles", "veh_service", "")
	v.add_child(_L(ui, "ROVER UPGRADES (8)", 12, Color(0.55, 0.95, 1.0)))
	for uid in ve.rover_defs:
		var ud: Dictionary = ve.rover_defs[uid]
		var inst := ve.has_rover_upgrade(String(uid))
		var cp := PackedStringArray()
		for k in ud.get("cost", {}):
			cp.append("%d %s" % [int(ud.cost[k]), I.item_name(String(k))])
		_line(ui, v, "", "%s%s · %s · cost: %s" % [String(ud.name), " [INSTALLED]" if inst else "", String(ud.desc), ", ".join(cp)],
			IndustryController.COL_MINT if inst else IndustryController.COL_DIM)
		var r := _row(v)
		if inst:
			_btn(ui, r, "Remove", "veh_rem_r", String(uid))
		else:
			_btn(ui, r, "Install", "veh_inst_r", String(uid), "", ws)
	v.add_child(_L(ui, "SURVEY DRONE UPGRADES (6)", 12, Color(0.55, 0.95, 1.0)))
	for uid2 in ve.drone_defs:
		var ud2: Dictionary = ve.drone_defs[uid2]
		var inst2 := ve.has_drone_upgrade(String(uid2))
		var cp2 := PackedStringArray()
		for k in ud2.get("cost", {}):
			cp2.append("%d %s" % [int(ud2.cost[k]), I.item_name(String(k))])
		_line(ui, v, "", "%s%s · %s · cost: %s" % [String(ud2.name), " [INSTALLED]" if inst2 else "", String(ud2.desc), ", ".join(cp2)],
			IndustryController.COL_MINT if inst2 else IndustryController.COL_DIM)
		var r2 := _row(v)
		if inst2:
			_btn(ui, r2, "Remove", "veh_rem_d", String(uid2))
		else:
			_btn(ui, r2, "Install", "veh_inst_d", String(uid2), "", ws)


static func _shipyard(ui, I: IndustryState, v: VBoxContainer) -> void:
	if ui.host.state.exp4q != null:
		ui.host.state.exp4q.trigger_tip("open_shipyard")
	var sp: SpaceshipState = ui.host.state.ship
	if sp == null:
		return
	var m := sp.metrics()
	var rd := sp.departure_readiness()
	_line(ui, v, "", "STARLiT Modular Vessel · Rooms %d/%d · Components %d/%d · Mass %d t · Integrity %d · Power %+d kW · Thrust %d kN · Fuel %d/%d (%d%%)" % [
		int(m.rooms_built), int(m.rooms_total), int(m.components_built), int(m.components_total),
		int(m.mass), int(m.integrity), int(m.power_balance_kw), int(m.thrust_kn),
		int(m.fuel_units), int(m.fuel_capacity), int(m.fuel_pct)],
		IndustryController.COL_MINT if bool(rd.ready) else IndustryController.COL_AMBER)
	var frow := _row(v)
	_btn(ui, frow, "Load Cryogenic Fuel Cell (+25)", "ship_fuel", "1", "", int(m.fuel_capacity) > int(m.fuel_units))
	if not sp.queue.is_empty():
		v.add_child(_L(ui, "BUILD QUEUE (%d)" % sp.queue.size(), 12, Color(1.0, 0.78, 0.36)))
		for qi in sp.queue.size():
			var q: Dictionary = sp.queue[qi]
			var pct := int(100.0 * float(int(q.total_ms) - int(q.remaining_ms)) / float(maxi(1, int(q.total_ms))))
			_line(ui, v, "", "#%d %s: %s · %d%% (%ds left)" % [qi + 1, String(q.kind).capitalize(), String(q.id), pct, int(q.remaining_ms) / 1000], IndustryController.COL_AMBER)
			_btn(ui, _row(v), "Cancel & Refund", "ship_cancel", str(qi))
	v.add_child(_L(ui, "DEPARTURE READINESS (%d / %d)%s" % [int(rd.passed), int(rd.total), " — READY!" if bool(rd.ready) else ""], 12, Color(0.45, 0.98, 0.84) if bool(rd.ready) else Color(1.0, 0.78, 0.42)))
	for it in rd.items:
		_line(ui, v, "", "%s %s · %s" % ["[OK]" if bool(it.ok) else "[  ]", String(it.label), String(it.detail)],
			IndustryController.COL_MINT if bool(it.ok) else IndustryController.COL_DIM)
	v.add_child(_L(ui, "MODULAR SHIP ROOMS (11)", 12, Color(0.55, 0.95, 1.0)))
	for rid in sp.room_defs:
		var rdef: Dictionary = sp.room_defs[rid]
		var built := sp.has_room(String(rid))
		var why := "" if built else sp.build_block("room", String(rid))
		var cp := PackedStringArray()
		for k in rdef.get("cost", {}):
			cp.append("%d %s" % [int(rdef.cost[k]), I.item_name(String(k))])
		_line(ui, v, "", "%s%s · %s%s" % [String(rdef.name), " [BUILT]" if built else "", String(rdef.desc),
			(" · cost: " + ", ".join(cp)) if not built and not cp.is_empty() else ""],
			IndustryController.COL_MINT if built else IndustryController.COL_DIM)
		if not built:
			_btn(ui, _row(v), "Build Room" if why == "" else why, "ship_room", String(rid), "", why == "")
	v.add_child(_L(ui, "EXTERNAL AEROSPACE COMPONENTS (10)", 12, Color(0.55, 0.95, 1.0)))
	for cid in sp.comp_defs:
		var cdef: Dictionary = sp.comp_defs[cid]
		var inst := sp.has_component(String(cid))
		var why2 := "" if inst else sp.build_block("component", String(cid))
		var cp2 := PackedStringArray()
		for k in cdef.get("cost", {}):
			cp2.append("%d %s" % [int(cdef.cost[k]), I.item_name(String(k))])
		_line(ui, v, "", "%s%s · %s%s" % [String(cdef.name), " [INSTALLED]" if inst else "", String(cdef.desc),
			(" · cost: " + ", ".join(cp2)) if not inst and not cp2.is_empty() else ""],
			IndustryController.COL_MINT if inst else IndustryController.COL_DIM)
		if not inst:
			_btn(ui, _row(v), "Install Component" if why2 == "" else why2, "ship_comp", String(cid), "", why2 == "")
