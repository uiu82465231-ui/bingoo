class_name HarvestController
extends Node3D
## Unified Phase 4J World Resource, Harvesting & Creature Loot Controller owned by ForestLanding.
## Manages:
##   1. Handcrafted biome resource nodes & environmental landmarks across Surface, Cave & Underwater
##   2. Timed harvesting loop (scaled by tool tier speed, cancelled cleanly on WASD / hit / out-of-range)
##   3. Persistent Creature Loot / Corpse interactables synced with HarvestState (SaveV3, zero duplication)
##   4. Visual VFX bursts, floating popups, SFX, and one-time Resource Codex discovery toasts.

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")
const TEX_LOOT_POD := preload("res://assets/sprites/resources_4j/harvest_loot_pod.png")

## Handcrafted biome resource placements carefully cleared of Ship, Ramp, Rover lanes,
## Pond, Drone Cradle, Relay Camp, Cave Mouth, and Guardian Boss Arenas.
const WORLD_NODES := [
	# Landing Clearing / Starter Woods (harvestable from minute 1 with Tier 1 starter tools)
	{"id": "hn_start_tree_a",   "type": "tree",  "item_id": "alien_wood",       "charges": 3, "pos": Vector3(-7.2, 0.0, -1.8),    "layer": "surface"},
	{"id": "hn_start_tree_b",   "type": "tree",  "item_id": "alien_wood",       "charges": 3, "pos": Vector3(-9.2, 0.0, -3.5),    "layer": "surface"},
	{"id": "hn_start_lumina_a", "type": "tree",  "item_id": "lumina_sap",       "charges": 3, "pos": Vector3(-5.8, 0.0, -7.8),    "layer": "surface"},
	{"id": "hn_start_basalt_a", "type": "rock",  "item_id": "basalt_core",      "charges": 3, "pos": Vector3(10.6, 0.0, -3.4),    "layer": "surface"},
	{"id": "hn_start_basalt_b", "type": "rock",  "item_id": "basalt_core",      "charges": 3, "pos": Vector3(14.8, 0.0, -4.2),    "layer": "surface"},
	{"id": "hn_start_flora_a",  "type": "flora", "item_id": "bio_filament",     "charges": 3, "pos": Vector3(5.6, 0.0, -4.6),     "layer": "surface"},
	{"id": "hn_start_spore_a",  "type": "flora", "item_id": "spore_dust",       "charges": 3, "pos": Vector3(-3.8, 0.0, -8.5),    "layer": "surface"},

	# Giant Root Forest — "Root Hollow Grove" landmark
	{"id": "hn_root_tree_a",    "type": "tree",  "item_id": "alien_wood",       "charges": 3, "pos": Vector3(31.2, 0.0, -22.5),   "layer": "surface"},
	{"id": "hn_root_lumina_a",  "type": "tree",  "item_id": "lumina_sap",       "charges": 3, "pos": Vector3(35.8, 0.0, -25.4),   "layer": "surface"},
	{"id": "hn_root_spore_a",   "type": "flora", "item_id": "spore_dust",       "charges": 3, "pos": Vector3(33.4, 0.0, -23.6),   "layer": "surface"},
	{"id": "hn_root_flora_a",   "type": "flora", "item_id": "bio_filament",     "charges": 3, "pos": Vector3(39.2, 0.0, -21.8),   "layer": "surface"},

	# Bioluminescent Wetlands — "Glow-Moss Pool" landmark
	{"id": "hn_wet_flora_a",    "type": "flora", "item_id": "bio_filament",     "charges": 3, "pos": Vector3(47.2, 0.0, -21.2),   "layer": "surface"},
	{"id": "hn_wet_lumina_a",   "type": "tree",  "item_id": "lumina_sap",       "charges": 3, "pos": Vector3(57.4, 0.0, -26.8),   "layer": "surface"},
	{"id": "hn_wet_shell_a",    "type": "flora", "item_id": "shed_shell",       "charges": 2, "pos": Vector3(54.2, 0.0, -19.6),   "layer": "surface"},

	# Crystal Highlands — "Crystal Spire Outcrop" landmark
	{"id": "hn_high_basalt_a",  "type": "rock",  "item_id": "basalt_core",      "charges": 3, "pos": Vector3(46.8, 0.0, -13.8),   "layer": "surface"},
	{"id": "hn_high_crys_a",    "type": "vein",  "item_id": "crystal_fragment", "charges": 3, "pos": Vector3(49.2, 0.0, -14.4),   "layer": "surface"},
	{"id": "hn_high_crys_b",    "type": "vein",  "item_id": "crystal_fragment", "charges": 3, "pos": Vector3(57.2, 0.0, -8.4),    "layer": "surface"},

	# Luminous Cavern (y = -40.0) — "Prism Cavern Shelf" landmark (Tier 2 Mining required for Cavern Prism!)
	{"id": "hn_cave_prism_a",   "type": "vein",  "item_id": "cavern_prism",     "charges": 3, "pos": Vector3(-6.4, -40.0, -4.6),  "layer": "cave"},
	{"id": "hn_cave_prism_b",   "type": "vein",  "item_id": "cavern_prism",     "charges": 3, "pos": Vector3(9.4, -40.0, -6.2),   "layer": "cave"},
	{"id": "hn_cave_basalt_a",  "type": "rock",  "item_id": "basalt_core",      "charges": 3, "pos": Vector3(4.2, -40.0, -2.4),   "layer": "cave"},
	{"id": "hn_cave_chitin_a",  "type": "flora", "item_id": "chitin_plate",     "charges": 2, "pos": Vector3(-1.8, -40.0, -10.8), "layer": "cave"},

	# Underwater Regions (Shallow Glow Reef / Abyssal Root Caverns / Crystal Abyss)
	{"id": "hn_uw_shell_a",     "type": "flora", "item_id": "shed_shell",       "charges": 2, "pos": Vector3(48.8, 0.0, -41.2),   "layer": "surface"},
	{"id": "hn_uw_resin_a",     "type": "flora", "item_id": "abyssal_resin",    "charges": 2, "pos": Vector3(56.4, 0.0, -56.0),   "layer": "surface"},
	{"id": "hn_uw_tissue_a",    "type": "flora", "item_id": "luminous_tissue",  "charges": 2, "pos": Vector3(51.5, 0.0, -70.5),   "layer": "surface"},
]

const LANDMARK_SIGNS := [
	{"name": "Root Hollow Grove",     "pos": Vector3(34.5, 2.35, -24.0), "color": Color(0.45, 0.96, 0.78), "layer": "surface"},
	{"name": "Glow-Moss Pool",        "pos": Vector3(51.8, 2.35, -20.0), "color": Color(0.42, 0.96, 0.98), "layer": "surface"},
	{"name": "Crystal Spire Outcrop", "pos": Vector3(50.2, 2.40, -14.2), "color": Color(0.68, 0.78, 1.00), "layer": "surface"},
	{"name": "Prism Cavern Shelf",    "pos": Vector3(-6.2, -37.6, -4.6), "color": Color(0.84, 0.56, 1.00), "layer": "cave"},
]

var host              # ForestLanding
var surface_root: Node3D
var cave_root: Node3D
var loot_root: Node3D
var world_nodes: Dictionary = {}      # node_id -> HarvestNode
var loot_nodes: Dictionary = {}       # loot_id -> Interactable
var active_action: MiningAction
var active_node: HarvestNode
## Sprint 5: the 3D tree / rock being chopped or mined (DestructibleWorldS5 rules, one hit per swing).
var active_prop: DestructiblePropS5
var chops := 0                        # swings that landed on Sprint 5 props (diagnostics)
var _t := 0.0


func setup(p_host) -> void:
	host = p_host
	surface_root = Node3D.new()
	surface_root.name = "HarvestSurfaceNodes"
	add_child(surface_root)

	cave_root = Node3D.new()
	cave_root.name = "HarvestCaveNodes"
	add_child(cave_root)

	loot_root = Node3D.new()
	loot_root.name = "CreatureLootDrops"
	add_child(loot_root)

	_build_world_nodes()
	_build_landmarks()
	_connect_codex_signal()


func _connect_codex_signal() -> void:
	if host != null and host.state != null and host.state.res4j != null:
		if not host.state.res4j.codex_discovered_new.is_connected(_on_codex_discovered):
			host.state.res4j.codex_discovered_new.connect(_on_codex_discovered)


func _on_codex_discovered(_item_id: String, display_name: String) -> void:
	if host != null and host.hud != null:
		host.hud.show_toast("Resource Codex Unlocked: %s · Press [J] to view" % display_name, 3.0)


func on_home() -> bool:
	return host != null and host.state.planet_id == Phase2BState.HOME


func in_cave() -> bool:
	return on_home() and (host.state.cave.in_cave or host.state.ug.is_underground())


func in_l1() -> bool:
	return on_home() and (host.state.ug.current_layer == "underground_l1" or (host.state.cave.in_cave and host.state.ug.current_layer == "surface"))


func _build_world_nodes() -> void:
	var reg: ResourceRegistry = host._db.registry if (host and host._db) else null
	for spec: Dictionary in WORLD_NODES:
		var nid := String(spec.id)
		var iid := String(spec.item_id)
		var rdef := reg.resource(iid) if reg != null else {}
		var dname := String(rdef.get("display_name", iid.replace("_", " ").capitalize()))
		var rtool := String(rdef.get("required_tool", "mining"))
		var rtier := int(rdef.get("required_tool_tier", 1))
		var hn := HarvestNode.new()
		hn.name = nid
		hn.position = spec.pos as Vector3
		hn.configure_node(nid, String(spec.type), iid, dname, int(spec.charges), rtool, rtier)
		var parent_root := cave_root if String(spec.layer) == "cave" else surface_root
		parent_root.add_child(hn)
		world_nodes[nid] = hn


func _build_landmarks() -> void:
	for lm: Dictionary in LANDMARK_SIGNS:
		var lbl := Label3D.new()
		lbl.text = String(lm.name)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.pixel_size = 0.0085
		lbl.font_size = 24
		lbl.outline_size = 7
		lbl.modulate = lm.color as Color
		lbl.position = lm.pos as Vector3
		lbl.no_depth_test = false
		var parent_root := cave_root if String(lm.layer) == "cave" else surface_root
		parent_root.add_child(lbl)


func apply_world() -> void:
	cancel_harvest()
	_connect_codex_signal()
	_sync_layer_visibility()
	sync_all_nodes()
	sync_loot_nodes()


func _sync_layer_visibility() -> void:
	var home := on_home()
	var underground := in_cave()
	var on_l1 := in_l1()
	if surface_root:
		var surf_vis := home and not underground
		surface_root.visible = surf_vis
		surface_root.process_mode = Node.PROCESS_MODE_INHERIT if surf_vis else Node.PROCESS_MODE_DISABLED
		_set_harvest_bodies_enabled(surface_root, surf_vis)
	if cave_root:
		cave_root.visible = on_l1
		cave_root.process_mode = Node.PROCESS_MODE_INHERIT if on_l1 else Node.PROCESS_MODE_DISABLED
		_set_harvest_bodies_enabled(cave_root, on_l1)
	if loot_root:
		loot_root.visible = home
		loot_root.process_mode = Node.PROCESS_MODE_INHERIT if home else Node.PROCESS_MODE_DISABLED


func _set_harvest_bodies_enabled(root_node: Node3D, active: bool) -> void:
	for ch in root_node.get_children():
		if ch is HarvestNode:
			var hn := ch as HarvestNode
			if hn._body != null and is_instance_valid(hn._body):
				if not active:
					hn._body.collision_layer = 0
				else:
					var intact := hn._last_charges > 0
					var r := hn._solid_radius if intact else hn._depleted_radius
					hn._body.collision_layer = 1 if r > 0.05 else 0


func is_harvesting() -> bool:
	return active_action != null


func cancel_harvest(show_msg := false) -> void:
	if active_action != null:
		active_action.cancel()
		active_action = null
	active_node = null
	active_prop = null
	if host != null and host.player != null and not host.dying and host.mining == null:
		host.player.movement_locked = false
		host.player.visual.set_override(&"")
	if show_msg and host != null and host.hud != null:
		host.hud.show_toast("Harvesting interrupted", 1.2)


func start_harvest(node: HarvestNode) -> bool:
	if node == null or active_action != null or host.mining != null:
		return false
	var res4j: HarvestState = host.state.res4j
	var chk := res4j.can_harvest_node(node.target_id, node.item_id, node.max_charges, host.state.bag)
	if not chk.ok:
		host.hud.show_toast(String(chk.reason), 2.4)
		if String(chk.reason).begins_with("Requires Tier") and host.state.exp4q != null:
			host.state.exp4q.trigger_tip("tier_locked")
		return false
	var dur_ms := res4j.harvest_duration_ms(node.item_id)
	if host.state != null and host.state.guardian4r != null:
		var spd: float = float(host.state.guardian4r.mining_speed_mult()) if node.node_type in ["rock", "vein"] else float(host.state.guardian4r.harvest_speed_mult())
		dur_ms = maxf(180.0, dur_ms / maxf(1.0, spd))
	var hit_ms := maxf(140.0, dur_ms * 0.52)
	active_action = MiningAction.new(node.target_id, hit_ms, dur_ms)
	active_node = node
	host.player.movement_locked = true
	host.player.velocity = Vector3.ZERO
	var fam := String(node.required_tool) if node.required_tool in ["mining", "cutting", "harvester"] else "mining"
	host.player.visual.set_tool(res4j.best_tool_id(fam), fam)
	host.player.visual.set_override(&"mine")
	return true


func tick(delta: float) -> void:
	_t += delta
	_sync_layer_visibility()
	if not on_home():
		return
	sync_all_nodes()
	_tick_harvest(delta)
	_tick_loot_visuals()


func _tick_harvest(delta: float) -> void:
	if active_action == null:
		return
	if active_prop != null:
		_tick_chop(delta)
		return
	var hurt: bool = host.player.hp < host._last_hp
	var out_of_range := active_node == null or not is_instance_valid(active_node) \
		or active_node.distance_from(host.player.global_position) > active_node.range_m + 0.55
	var moving: bool = (host._move_input().length() > 0.3) or (host.player.click_orders != null and host.player.click_orders.has_move_order)
	if (hurt or out_of_range or moving) and active_action.cancel():
		cancel_harvest(true)
		return
	var r := active_action.tick(delta)
	if r == MiningAction.Result.HIT and active_node != null and is_instance_valid(active_node):
		var res: Dictionary = host.state.res4j.harvest_node(active_node.target_id, active_node.item_id, active_node.max_charges, host.state.bag)
		if res.ok:
			active_node.play_hit_shake()
			var burst_pos := active_node.aim_center() + Vector3(0.0, 0.05, 0.25)
			var burst_col := _burst_color_for(active_node.item_id)
			var strip := 2 if active_node.item_id in ["alien_wood", "lumina_sap"] else 3 if active_node.item_id in ["bio_filament", "spore_dust"] else 1
			ActionJuiceScript.spawn_burst(host, burst_pos, burst_col, 11, 2.5, 0.12, 0.38, strip)
			SfxSynthScript.play_tone(self, _impact_sound(active_node))
			var qty := int(res.quantity)
			if host.state != null and host.state.guardian4r != null and active_node.node_type in ["flora", "tree"]:
				var bonus: int = int(host.state.guardian4r.bio_yield_bonus())
				if bonus > 0 and host.state.bag.space_for(active_node.item_id) >= bonus:
					host.state.bag.add(active_node.item_id, bonus)
					qty += bonus
			if host.get("farm_ctl") != null:
				host.farm_ctl.on_foraged(String(active_node.target_id), String(active_node.item_id), int(res.charges_left))   # Sprint 3 wild seeds
			var msg := "+%d %s" % [qty, active_node.display_name]
			active_node.play_pickup_pop(msg)
			ActionJuiceScript.spawn_floating_text(host, burst_pos + Vector3(0.0, 0.35, 0.0), msg, burst_col)
			if not bool(res.get("newly_discovered", false)):
				host.hud.show_toast("%s (%d left)" % [msg, int(res.charges_left)], 1.6)
			if int(res.charges_left) <= 0 and host.player.click_orders and host.player.click_orders.target == active_node:
				host.player.click_orders.clear_target()
			host._autosave("harvest_4j")
		else:
			host.hud.show_toast(String(res.reason), 2.2)
		sync_all_nodes()
	if active_action != null and active_action.finished:
		cancel_harvest(false)


func _burst_color_for(item_id: String) -> Color:
	match item_id:
		"alien_wood":
			return Color(0.55, 0.88, 0.72, 0.92)
		"lumina_sap":
			return Color(1.0, 0.82, 0.30, 0.95)
		"basalt_core":
			return Color(1.0, 0.56, 0.24, 0.92)
		"bio_filament":
			return Color(0.32, 0.98, 0.86, 0.92)
		"spore_dust":
			return Color(0.78, 0.48, 1.0, 0.92)
		"crystal_fragment":
			return Color(0.45, 0.92, 1.0, 0.95)
		"cavern_prism":
			return Color(0.86, 0.52, 1.0, 0.96)
		_:
			return Color(0.42, 0.96, 0.92, 0.90)


func sync_all_nodes() -> void:
	if host == null or host.state == null or host.state.res4j == null:
		return
	var res4j: HarvestState = host.state.res4j
	for n in get_tree().get_nodes_in_group("harvest_nodes"):
		var hn := n as HarvestNode
		if hn == null or not is_instance_valid(hn):
			continue
		var left := res4j.node_charges_left(hn.target_id, hn.max_charges)
		var chk := res4j.check_tool_requirement(hn.item_id)
		hn.show_state(left, bool(chk.ok), String(chk.get("reason", "")))


# --- Creature Loot & Corpse Drop Integration -------------------------------

func on_wildlife_defeated(body: WildlifeBody) -> void:
	if host == null or host.state == null or host.state.res4j == null or body == null:
		return
	var lid := body.stable_loot_id if body.stable_loot_id != "" else "loot_%s_%s" % [body.species_id, body.name]
	var pos := body.global_position
	var reg_res: Dictionary = host.state.res4j.register_creature_loot(lid, body.species_id, pos)
	if not reg_res.ok:
		return
	if host.player and host.player.click_orders and host.player.click_orders.target == body:
		host.player.click_orders.clear_target()
	sync_loot_nodes()
	var drop: Dictionary = reg_res.drop
	var iname := String(host._db.item(String(drop.item_id)).get("name", String(drop.item_id)))
	if not bool(reg_res.get("existing", false)):
		host.hud.show_toast("%s dropped %s · Press [E] or [RMB+LMB] to loot" % [body.display_name, iname], 2.6)
		host._autosave("creature_loot_drop")


func sync_loot_nodes() -> void:
	if host == null or host.state == null or host.state.res4j == null or loot_root == null:
		return
	var drops: Dictionary = host.state.res4j.loot_drops
	var active_y: float = host.state.ug.layer_y() if in_cave() else 0.0
	# Remove claimed or erased loot nodes
	var to_del: Array[String] = []
	for lid: String in loot_nodes:
		var rec = drops.get(lid, null)
		if rec == null or bool(rec.get("claimed", false)):
			to_del.append(lid)
	for lid in to_del:
		var node: Node = loot_nodes[lid]
		if is_instance_valid(node):
			if host.player and host.player.click_orders and host.player.click_orders.target == node:
				host.player.click_orders.clear_target()
			node.queue_free()
		loot_nodes.erase(lid)
	# Spawn or update unclaimed loot pods
	for lid: String in drops:
		var d: Dictionary = drops[lid]
		if bool(d.get("claimed", false)):
			continue
		var drop_y: float = (d.position as Vector3).y
		if not loot_nodes.has(lid):
			loot_nodes[lid] = _spawn_loot_node(lid, d)
		var it: Interactable = loot_nodes[lid]
		var vis := on_home() and absf(drop_y - active_y) < 12.0
		it.visible = vis
		it.enabled = vis
		it.process_mode = Node.PROCESS_MODE_INHERIT if vis else Node.PROCESS_MODE_DISABLED


func _spawn_loot_node(lid: String, d: Dictionary) -> Interactable:
	var iid := String(d.item_id)
	var cnt := int(d.count)
	var iname := String(host._db.item(iid).get("name", iid))
	var it := Interactable.new()
	it.name = "Loot_" + lid
	it.kind = "creature_loot"
	it.target_id = lid
	it.range_m = 2.25
	it.needs_facing = false
	it.prompt = "Loot %s x%d" % [iname, cnt]
	it.set_meta("item_id", iid)
	it.set_meta("count", cnt)
	it.set_meta("display_name", iname)
	var p: Vector3 = d.position
	# Keep loot cleanly on the layer's exact ground floor level (Surface=0, L-1=-40 .. L-5=-200)
	var snapped_y := snappedf(p.y, 40.0) if p.y < -15.0 else 0.0
	it.position = Vector3(p.x, snapped_y, p.z)
	loot_root.add_child(it)

	var spr := Sprite3D.new()
	spr.name = "Sprite"
	spr.texture = TEX_LOOT_POD
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.pixel_size = 0.0155
	spr.position = Vector3(0.0, 0.50, 0.0)
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	it.add_child(spr)

	it.add_child(ClickFeedbackScript.make_contact_shadow(0.50, 0.36))

	var light := OmniLight3D.new()
	light.name = "Glow"
	light.position = Vector3(0.0, 0.65, 0.0)
	light.light_color = Color(0.45, 0.98, 0.88)
	light.omni_range = 3.2
	light.light_energy = 1.05
	it.add_child(light)

	var lbl := Label3D.new()
	lbl.name = "LootLabel"
	lbl.text = "%s x%d" % [iname, cnt]
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.0052
	lbl.font_size = 30
	lbl.outline_size = 8
	lbl.modulate = Color(0.52, 1.0, 0.86)
	lbl.position = Vector3(0.0, 1.05, 0.0)
	lbl.no_depth_test = true
	it.add_child(lbl)
	return it


func _tick_loot_visuals() -> void:
	for lid: String in loot_nodes:
		var it: Interactable = loot_nodes[lid]
		if not is_instance_valid(it) or not it.visible:
			continue
		var spr := it.get_node_or_null("Sprite") as Sprite3D
		if spr:
			spr.position.y = 0.50 + 0.06 * sin(_t * 3.4 + it.position.x)


# --- Prompts & Interactions ------------------------------------------------

func prompt_for(it: Interactable) -> String:
	if it == null:
		return ""
	if it is DestructiblePropS5:
		return prop_prompt(it as DestructiblePropS5)
	if it is HarvestNode:
		var hn := it as HarvestNode
		var res4j: HarvestState = host.state.res4j
		var left := res4j.node_charges_left(hn.target_id, hn.max_charges)
		if left <= 0:
			return "%s (Depleted · regenerating)" % hn.display_name
		var chk := res4j.check_tool_requirement(hn.item_id)
		if not chk.ok:
			return "%s — %s" % [hn.display_name, String(chk.reason)]
		return "[E / LMB] %s %s (%d/%d)" % [hn.action_verb(), hn.display_name, left, hn.max_charges]
	if it.kind == "creature_loot":
		var iname := String(it.get_meta("display_name", "Loot"))
		var cnt := int(it.get_meta("count", 1))
		return "[E / LMB] Loot %s x%d" % [iname, cnt]
	return ""


func interact(it: Interactable) -> bool:
	if it == null:
		return false
	if it is DestructiblePropS5:
		start_chop(it as DestructiblePropS5)
		return true
	if it is HarvestNode:
		start_harvest(it as HarvestNode)
		return true
	if it.kind == "creature_loot":
		var res: Dictionary = host.state.res4j.collect_loot(it.target_id, host.state.bag)
		if not res.ok:
			host.hud.show_toast(String(res.reason), 2.5)
			return true
		SfxSynthScript.play_tone(self, &"lumen_chime")
		ActionJuiceScript.spawn_burst(host, it.global_position + Vector3(0.0, 0.55, 0.0), Color(0.45, 1.0, 0.86, 0.94), 12, 2.4, 0.11, 0.42)
		var iname := String(host._db.item(String(res.item_id)).get("name", String(res.item_id)))
		if not bool(res.get("newly_discovered", false)):
			host.hud.show_toast("Looted +%d %s" % [int(res.count), iname], 2.0)
		sync_loot_nodes()
		host._autosave("creature_loot_collect")
		return true
	return false


func debug() -> Dictionary:
	var unclaimed := 0
	for lid: String in host.state.res4j.loot_drops:
		if not bool(host.state.res4j.loot_drops[lid].get("claimed", false)):
			unclaimed += 1
	return {
		"harvesting": active_action != null,
		"world_node_count": get_tree().get_nodes_in_group("harvest_nodes").size(),
		"unclaimed_loot": unclaimed,
		"owned_tools": host.state.res4j.owned_tools.duplicate(),
		"codex_count": host.state.res4j.discovered_count(),
	}



## Phase 4U: impact sound by material (metal / rock / crystal / wood / organic).
func _impact_sound(hn) -> StringName:
	var iid := String(hn.item_id) if hn != null and hn.get("item_id") != null else ""
	var nt := String(hn.node_type) if hn != null and hn.get("node_type") != null else ""
	if iid.contains("crystal") or iid.contains("prism"):
		return &"hit_crystal"
	if iid.contains("wood") or nt == "tree":
		return &"hit_wood"
	if nt in ["rock", "vein"]:
		return &"ore_hit"
	return &"hit_organic"


# --- Sprint 5: chop / mine the 3D world props (DestructibleWorldS5) -----------------------------------------------------

func prop_prompt(p: DestructiblePropS5) -> String:
	var d5: DestructibleWorldS5 = host.state.dest5
	if d5.is_cleared(p.target_id):
		return "[E / LMB] Clear stump (+1 Alien Wood)" if d5.has_stump(p.target_id) else ""
	var chk := DestructibleWorldS5.can_hit(p.s5_kind, host.state.res4j)
	if not bool(chk.ok):
		return "%s — %s" % [p.display_name, String(chk.reason)]
	return "[E / LMB] %s %s (%d/%d)" % [p.action_verb(), p.display_name, d5.hits_done(p.target_id), DestructibleWorldS5.hits_needed(p.s5_kind)]


## Starts one swing at a Sprint 5 prop (or clears its stump at once). Returns true when something started.
func start_chop(p: DestructiblePropS5) -> bool:
	if p == null or active_action != null or host.mining != null:
		return false
	var d5: DestructibleWorldS5 = host.state.dest5
	if d5.is_cleared(p.target_id):
		if not d5.has_stump(p.target_id):
			return false
		var cr := d5.clear_stump(p.target_id, host.state.bag, host.state.locker)
		if bool(cr.ok):
			p.show_state(true, false)
			ActionJuiceScript.spawn_burst(host, p.global_position + Vector3(0.0, 0.3, 0.0), Color(0.72, 0.52, 0.32, 0.92), 10, 2.0, 0.1, 0.32, 2)
			ActionJuiceScript.spawn_floating_text(host, p.global_position + Vector3(0.0, 0.8, 0.0), "+1 Alien Wood", Color(0.86, 0.66, 0.42))
			SfxSynthScript.play_tone(self, &"hit_wood")
			_clear_lock(p)
			host._autosave("stump_s5")
		return true
	var chk := DestructibleWorldS5.can_hit(p.s5_kind, host.state.res4j)
	if not bool(chk.ok):
		host.hud.show_toast(String(chk.reason), 2.4)
		if String(chk.reason).begins_with("Requires Tier") and host.state.exp4q != null:
			host.state.exp4q.trigger_tip("tier_locked")
		return false
	var res4j: HarvestState = host.state.res4j
	var dur_ms := clampf(res4j.harvest_duration_ms(p.item_id) * 0.6, 360.0, 900.0)
	if host.state.guardian4r != null:
		var spd: float = float(host.state.guardian4r.mining_speed_mult()) if p.prop_class in ["rock", "ore"] else float(host.state.guardian4r.harvest_speed_mult())
		dur_ms = maxf(240.0, dur_ms / maxf(1.0, spd))
	active_action = MiningAction.new(p.target_id, maxf(140.0, dur_ms * 0.52), dur_ms)
	active_prop = p
	host.player.movement_locked = true
	host.player.velocity = Vector3.ZERO
	host.player.visual.set_tool(res4j.best_tool_id(p.required_tool), p.required_tool)
	host.player.visual.set_override(&"mine")
	return true


func _tick_chop(delta: float) -> void:
	var p := active_prop
	var hurt: bool = host.player.hp < host._last_hp
	var out_of_range := p == null or not is_instance_valid(p) or p.distance_from(host.player.global_position) > p.range_m + 0.55
	var moving: bool = (host._move_input().length() > 0.3) or (host.player.click_orders != null and host.player.click_orders.has_move_order)
	if (hurt or out_of_range or moving) and active_action.cancel():
		cancel_harvest(true)
		return
	var r := active_action.tick(delta)
	if r == MiningAction.Result.HIT and p != null and is_instance_valid(p):
		apply_prop_hit(p)
	if active_action != null and active_action.finished:
		cancel_harvest(false)


## One landed swing on a Sprint 5 prop: rules, feedback (shake, chips, sound, floating text), drops, fall, wild seeds, autosave.
func apply_prop_hit(p: DestructiblePropS5) -> Dictionary:
	var d5: DestructibleWorldS5 = host.state.dest5
	var res := d5.hit(p.target_id, p.s5_kind, host.state.bag, host.state.locker, host.state.res4j)
	if not bool(res.ok):
		host.hud.show_toast(String(res.reason), 2.0)
		return res
	chops += 1
	p.play_hit_shake()
	var burst_pos := p.aim_center() + Vector3(0.0, 0.05, 0.25)
	var chip := Color(0.70, 0.50, 0.30, 0.94) if p.prop_class in ["tree", "bush"] else Color(0.62, 0.62, 0.70, 0.94)
	if p.prop_class == "ore":
		chip = _burst_color_for(p.item_id)
	ActionJuiceScript.spawn_burst(host, burst_pos, chip, 12, 2.6, 0.12, 0.38, 2 if p.prop_class == "tree" else 1)
	SfxSynthScript.play_tone(self, _impact_sound(p))
	if not bool(res.broke):
		var step := "%s %d/%d" % [p.action_verb(), int(res.hits), int(res.need)]
		ActionJuiceScript.spawn_floating_text(host, burst_pos + Vector3(0.0, 0.35, 0.0), step, chip.lightened(0.2))
		return res
	p.show_state(true, d5.has_stump(p.target_id), true)
	var bits: PackedStringArray = []
	for iid: String in res.gave:
		bits.append("+%d %s" % [int(res.gave[iid]), _item_name(iid)])
		host.state.res4j.discover_resource(iid)
	for iid: String in res.to_locker:
		bits.append("%d %s → ship locker" % [int(res.to_locker[iid]), _item_name(iid)])
		host.state.res4j.discover_resource(iid)
	var msg := ", ".join(bits)
	ActionJuiceScript.spawn_floating_text(host, burst_pos + Vector3(0.0, 0.5, 0.0), msg, chip.lightened(0.3))
	ActionJuiceScript.spawn_burst(host, p.global_position + Vector3(0.0, 0.4, 0.0), chip, 18, 3.2, 0.14, 0.5, 2)
	host.hud.show_toast("%s %s: %s" % ["Felled" if p.prop_class == "tree" else ("Cut" if p.prop_class == "bush" else "Broke"), p.display_name, msg], 2.2)
	var seed_src := String(res.get("seed_src", ""))
	if seed_src != "" and host.get("farm_ctl") != null:
		host.farm_ctl.on_foraged(p.target_id, seed_src, 0)   # Sprint 3 wild seeds from felled trees / bushes
	_clear_lock(p)
	host._autosave("chop_s5")
	return res


func _clear_lock(p: DestructiblePropS5) -> void:
	if host.player.click_orders and host.player.click_orders.target == p and not p.enabled:
		host.player.click_orders.clear_target()


func _item_name(iid: String) -> String:
	return String(host._db.item(iid).get("name", iid))
