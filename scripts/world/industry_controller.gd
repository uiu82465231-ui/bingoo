class_name IndustryController
extends Node3D
## Phase 4M scene side of the industrial rules (IndustryState, state.ind).
##
## Draws every industrial building on the current layer from primitives in
## the STARLiT night palette: a navy steel body, a tier/category accent strip
## and a status light (mint working, amber waiting / low power, red no power /
## blocked / full, dim idle). Belts show their items as item icons that move
## with the logical progress; inserters swing an arm holding their item;
## machines spin a rotor while working; power links are drawn between the
## nodes of a network; cargo drones fly at their saved positions.
## The logic never reads these nodes: visuals follow the rules, not the reverse.
## Interaction: kind "industry" Interactables (E load / C take / Tab cycle / U dismantle).

const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const ICON_DIRS := ["res://assets/sprites/industry_4m/icon_%s.png", "res://assets/sprites/engineering_4p/icon_%s.png", "res://assets/sprites/resources_4j/icon_%s.png"]
const COL_MINT := Color(0.32, 0.98, 0.80)
const COL_AMBER := Color(1.0, 0.70, 0.26)
const COL_RED := Color(1.0, 0.30, 0.34)
const COL_DIM := Color(0.34, 0.38, 0.50)
const CAT_ACCENT := {
	"production": Color(1.0, 0.70, 0.30), "logistics": Color(0.36, 0.92, 0.84), "storage": Color(0.62, 0.70, 1.0),
	"power": Color(0.55, 1.0, 0.55), "transport": Color(0.95, 0.55, 1.0), "research": Color(0.75, 0.55, 1.0),
}
const HEIGHTS := {"machine": 1.05, "storage": 0.95, "generator": 1.15, "battery": 0.8, "research": 1.0,
	"drone_station": 0.35, "drone_pad": 0.12, "lift": 1.4, "item_lift": 2.4, "power_controller": 0.9,
	"power_switch": 0.65, "vehicle_workshop": 1.35, "flow": 0.28, "conveyor": 0.1, "conveyor_link": 0.32,
	"inserter": 0.22, "power_node": 0.12}

var host                       # ForestLanding
var _nodes: Dictionary = {}    # sid -> record
var _drone_nodes: Dictionary = {}
var _ghost_nodes: Dictionary = {}
var _ghost_rev := -1
var _rev := -1
var _layer := ""
var _t := 0.0
var _icon_cache: Dictionary = {}
var _sprite_cache: Dictionary = {}
var _mats: Dictionary = {}
var _links_mesh: MeshInstance3D
var _links_im: ImmediateMesh
var _links_dirty := true
var _status_counts: Dictionary = {}
var _slow_t := -1.0
var _links_t := -1.0
const NEAR_M := 45.0


func setup(p_host) -> void:
	host = p_host
	name = "IndustryCtl"
	_links_im = ImmediateMesh.new()
	_links_mesh = MeshInstance3D.new()
	_links_mesh.name = "PowerLinks"
	_links_mesh.mesh = _links_im
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.vertex_color_use_as_albedo = true
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_links_mesh.material_override = lm
	add_child(_links_mesh)


func ind() -> IndustryState:
	return host.state.ind


func on_home() -> bool:
	return host != null and host.state.planet_id == Phase2BState.HOME


func active_layer() -> String:
	return host.state.ug.current_layer if host.state.ug != null else "surface"


# --- Materials / icons ------------------------------------------------------------------------

func _mat(key: String, col: Color, emissive := 0.0, unshaded := false) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.7
	m.metallic = 0.25
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emissive
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


func icon(iid: String) -> Texture2D:
	if _icon_cache.has(iid):
		return _icon_cache[iid]
	var tex: Texture2D = null
	var p := ind().reg.icon_path_for(iid) if ind().reg != null else ""
	if p != "" and ResourceLoader.exists(p):
		tex = load(p)
	if tex == null:
		for d in ICON_DIRS:
			var q := String(d) % iid
			if ResourceLoader.exists(q):
				tex = load(q)
				break
	_icon_cache[iid] = tex
	return tex


static func status_color(status: String) -> Color:
	match status:
		"Working", "Moving", "Researching", "Charging", "Flying", "Loading", "Unloading", "Returning", "Running", "Powered":
			return COL_MINT
		"Waiting for Input", "Low Power", "Waiting", "Destination Full", "Emergency Return", "Set a target layer", "Docked":
			return COL_AMBER
		"No Power", "Output Full", "Target Full", "No Target", "No Recipe", "Research Locked", "No Partner Lift", "No Route", "Out of Fuel", "Full":
			return COL_RED
	return COL_DIM


# --- Sync ------------------------------------------------------------------------------------

func sync_all() -> void:
	var lay := active_layer()
	var show := on_home()
	var op: OutpostState = host.state.outpost
	if _rev != op.rev or _layer != lay:
		_rev = op.rev
		_layer = lay
		_links_dirty = true
		for sid in _nodes.keys():
			if not op.structures.has(sid) or String(op.structures[sid].get("layer_id", "surface")) != lay:
				(_nodes[sid].root as Node3D).queue_free()
				_nodes.erase(sid)
		for sid in op.structures:
			var s: Dictionary = op.structures[sid]
			if not op.is_industrial_module(String(s.module_id)) or String(s.get("layer_id", "surface")) != lay:
				continue
			if not _nodes.has(sid):
				_nodes[sid] = _spawn(s)
			var rec: Dictionary = _nodes[sid]
			(rec.root as Node3D).position = s.position
			(rec.root as Node3D).rotation_degrees.y = -float(s.rotation_deg)
	visible = show
	_sync_ghosts(lay, show)


func _sync_ghosts(lay: String, show: bool) -> void:
	if host == null or host.state == null or host.state.blueprints == null:
		return
	var bp: BlueprintState = host.state.blueprints
	if _ghost_rev == bp.rev and _layer == lay:
		return
	_ghost_rev = bp.rev
	for gid in _ghost_nodes.keys():
		if not bp.ghosts.has(gid) or String(bp.ghosts[gid].layer_id) != lay or not show:
			if is_instance_valid(_ghost_nodes[gid]):
				(_ghost_nodes[gid] as Node).queue_free()
			_ghost_nodes.erase(gid)
	if not show:
		return
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.28, 0.92, 1.0, 0.32)
	gm.emission_enabled = true
	gm.emission = Color(0.28, 0.92, 1.0)
	gm.emission_energy_multiplier = 0.6
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for gid in bp.ghosts:
		var g: Dictionary = bp.ghosts[gid]
		if String(g.layer_id) != lay or _ghost_nodes.has(gid):
			continue
		var fpa: Array = host.state.outpost.module_def(String(g.module_id)).get("footprint", [1.0, 1.0])
		var fp := Vector2(float(fpa[0]), float(fpa[1]))
		var wy := ConstructionState.elevation_y(lay, int(g.elevation))
		var root := Node3D.new()
		root.name = "Ghost_" + String(gid)
		root.position = Vector3(float(g.x), wy, float(g.z))
		root.rotation_degrees.y = -float(g.rot_deg)
		_box(root, Vector3(fp.x, 0.75, fp.y), Vector3(0, 0.38, 0), gm)
		add_child(root)
		_ghost_nodes[gid] = root


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, nm := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	if nm != "":
		mi.name = nm
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, nm := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	if nm != "":
		mi.name = nm
	parent.add_child(mi)
	return mi


func machine_sprite(mid: String) -> Texture2D:
	if _sprite_cache.has(mid):
		return _sprite_cache[mid]
	var alias := mid
	if mid == "industrial_smelter":
		alias = "ore_smelter"
	elif mid == "mechanical_assembler":
		alias = "component_fabricator"
	elif mid == "biofuel_generator":
		alias = "bio_fuel_generator"
	elif mid == "industrial_battery":
		alias = "industrial_battery_bank"
	elif mid == "cross_layer_dock":
		alias = "cross_layer_cargo_dock"
	var p := "res://assets/sprites/engineering_4p/machine_%s.png" % alias
	var tex := SpriteManifest.study_texture("machine_" + alias)
	if tex == null and ResourceLoader.exists(p): tex = load(p)
	_sprite_cache[mid] = tex
	return tex


func _spawn(s: Dictionary) -> Dictionary:
	var sid := String(s.id)
	var mid := String(s.module_id)
	var b: Dictionary = ind().bdef(mid)
	var kind := String(b.kind)
	var cells := int(b.get("cells", 1))
	var size := float(cells) - 0.16
	var h := float(HEIGHTS.get(kind, 0.6))
	var acc: Color = CAT_ACCENT.get(String(b.category), COL_MINT)
	var root := Node3D.new()
	root.name = "Ind_" + sid
	add_child(root)
	root.position = s.position
	root.rotation_degrees.y = -float(s.rotation_deg)
	var body_mat := _mat("body", Color(0.16, 0.20, 0.30))
	var dark := _mat("dark", Color(0.08, 0.10, 0.16))
	var acc_mat := _mat("acc_" + String(b.category), acc, 0.9)
	var rec := {"root": root, "kind": kind, "mid": mid, "items": [], "arm": null, "held": null, "rotor": null, "light": null, "lbl": null, "anim": 0.0}
	match kind:
		"conveyor", "conveyor_link":
			var belt := _box(root, Vector3(0.96, h, 0.62), Vector3(0, h * 0.5, 0), dark)
			belt.name = "Belt"
			_box(root, Vector3(0.96, 0.04, 0.08), Vector3(0, h + 0.01, -0.33), acc_mat)
			_box(root, Vector3(0.96, 0.04, 0.08), Vector3(0, h + 0.01, 0.33), acc_mat)
			# Chevrons show the direction (+X local is forward).
			for k in 3:
				var ch := _box(root, Vector3(0.06, 0.02, 0.34), Vector3(-0.3 + k * 0.3, h + 0.012, 0), _mat("chev", Color(0.26, 0.42, 0.55), 0.4))
				ch.rotation_degrees.y = 0.0
			if kind == "conveyor_link":
				_box(root, Vector3(0.5, 0.3, 0.7), Vector3(-0.2, h + 0.1, 0), body_mat)
			if bool(b.get("ramp", false)):
				var dz := int(b.get("port_dz", 1))
				belt.rotation_degrees.z = 16.0 if dz >= 0 else -16.0
			if bool(b.get("weather_shielded", false)):
				var glass := _mat("covered_glass", Color(0.55, 0.85, 1.0, 0.32))
				glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				_box(root, Vector3(0.94, 0.38, 0.68), Vector3(0, h + 0.22, 0), glass)
			for i in int(b.get("capacity", 4)):
				var spr := Sprite3D.new()
				spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				spr.pixel_size = 0.0062
				spr.visible = false
				spr.shaded = false
				spr.position = Vector3(0, h + 0.2, 0)
				root.add_child(spr)
				(rec.items as Array).append(spr)
		"inserter":
			_cyl(root, 0.22, h, Vector3(0, h * 0.5, 0), body_mat)
			var pivot := Node3D.new()
			pivot.position = Vector3(0, h + 0.08, 0)
			root.add_child(pivot)
			var reach := float(b.get("reach", 1))
			_box(pivot, Vector3(0.9 * reach, 0.07, 0.09), Vector3(0.45 * reach, 0.12, 0), acc_mat)
			var hand := Sprite3D.new()
			hand.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			hand.pixel_size = 0.006
			hand.shaded = false
			hand.position = Vector3(0.9 * reach, 0.3, 0)
			hand.visible = false
			pivot.add_child(hand)
			rec.arm = pivot
			rec.held = hand
		"flow":
			_box(root, Vector3(size, h, size), Vector3(0, h * 0.5, 0), body_mat)
			_box(root, Vector3(0.3, 0.05, 0.12), Vector3(0.28, h + 0.02, 0), acc_mat)
			var flow := String(b.get("flow", ""))
			if flow in ["splitter", "priority", "overflow"]:
				_box(root, Vector3(0.12, 0.05, 0.3), Vector3(0, h + 0.02, 0.25 if flow != "splitter" else 0.0), acc_mat)
			if flow == "sorter" or flow == "gate":
				var ic := Sprite3D.new()
				ic.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				ic.pixel_size = 0.006
				ic.shaded = false
				ic.position = Vector3(0, h + 0.35, 0)
				root.add_child(ic)
				rec["filter_icon"] = ic
		"power_node":
			var tall := 2.2 if mid == "power_pole" or mid == "power_relay" else (0.9 if mid == "power_junction" else 0.18)
			_cyl(root, 0.08 if tall > 1.0 else 0.2, tall, Vector3(0, tall * 0.5, 0), body_mat)
			_box(root, Vector3(0.24, 0.12, 0.24), Vector3(0, tall + 0.06, 0), acc_mat)
			rec["top"] = tall + 0.1
		_:
			_box(root, Vector3(size, h, size), Vector3(0, h * 0.5, 0), body_mat, "Body")
			_box(root, Vector3(size + 0.02, 0.09, size + 0.02), Vector3(0, h * 0.72, 0), acc_mat)
			if kind == "machine" or kind == "generator" or kind == "research":
				var rotor := _cyl(root, size * 0.22, 0.12, Vector3(0, h + 0.07, 0), _mat("rotor", Color(0.55, 0.62, 0.78)))
				_box(rotor, Vector3(size * 0.42, 0.13, 0.08), Vector3.ZERO, acc_mat)
				rec.rotor = rotor
				var out_ic := Sprite3D.new()
				out_ic.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				out_ic.pixel_size = 0.009
				out_ic.shaded = false
				out_ic.position = Vector3(0, h + 0.65, 0)
				root.add_child(out_ic)
				rec["out_icon"] = out_ic
			if kind == "drone_station" or kind == "drone_pad":
				_cyl(root, size * 0.38, 0.03, Vector3(0, h + 0.02, 0), _mat("pad_ring", COL_MINT, 0.6, true))
			if kind == "lift" or kind == "item_lift":
				_box(root, Vector3(0.12, 2.5, 0.12), Vector3(size * 0.4, 1.25, size * 0.4), body_mat)
				_box(root, Vector3(0.12, 2.5, 0.12), Vector3(-size * 0.4, 1.25, -size * 0.4), body_mat)
				rec["cage"] = _box(root, Vector3(size * 0.62, 0.45, size * 0.62), Vector3(0, 0.45, 0), acc_mat)
			if kind == "battery":
				rec["gauge"] = _box(root, Vector3(size * 0.7, 0.05, 0.12), Vector3(0, h + 0.03, 0), _mat("gauge", COL_MINT, 1.2, true))
			if kind == "power_switch":
				rec["lever"] = _box(root, Vector3(0.14, 0.55, 0.14), Vector3(0, h + 0.2, 0), acc_mat)
			# Phase 4P P10: Semi-Pixel HD-2D painted machine sprite + contact shadow overlay!
			var mtex := machine_sprite(mid)
			if mtex != null:
				var mspr := Sprite3D.new()
				mspr.name = "MachineSprite"
				mspr.texture = mtex
				mspr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				mspr.pixel_size = 0.0135 * maxf(1.0, float(cells) * 0.68)
				mspr.shaded = false
				mspr.position = Vector3(0, h * 0.62, 0)
				root.add_child(mspr)
				rec["sprite"] = mspr
			# Collider for the solid buildings.
			var body := StaticBody3D.new()
			body.collision_layer = 1
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(size * 0.86, 0.9, size * 0.86)
			cs.shape = box
			cs.position.y = 0.45
			body.add_child(cs)
			root.add_child(body)
	# Status light on top.
	var top := float(rec.get("top", h + 0.16))
	var lamp := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07 if size < 1.0 else 0.11
	sm.height = sm.radius * 2.0
	lamp.mesh = sm
	lamp.position = Vector3(-size * 0.35 if size >= 1.0 else 0.0, top, -size * 0.35 if size >= 1.0 else 0.0)
	lamp.material_override = _mat("lamp_dim", COL_DIM, 0.3, true)
	lamp.name = "StatusLamp"
	root.add_child(lamp)
	rec.light = lamp
	if kind in ["machine", "storage", "generator", "research", "drone_station", "lift", "battery", "power_controller"]:
		var lbl := Label3D.new()
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.pixel_size = 0.008
		lbl.font_size = 22
		lbl.outline_size = 7
		lbl.no_depth_test = true
		lbl.position = Vector3(0, h + 1.05, 0)
		lbl.modulate = Color(0.86, 0.93, 1.0)
		root.add_child(lbl)
		rec.lbl = lbl
	var it := Interactable.new()
	it.name = "Use"
	it.kind = "industry"
	it.target_id = sid
	it.range_m = maxf(1.5, float(cells) * 0.5 + 1.4)   # past the explorer's body at the footprint edge
	it.prompt = String(b.get("name", mid))
	root.add_child(it)
	rec["it"] = it
	return rec


# --- Per-frame visuals ------------------------------------------------------------------------------

func tick(delta: float) -> void:
	_t += delta
	sync_all()
	_refresh_window()
	if not visible:
		return
	var I := ind()
	# Status lamps, labels and icons: 5 times a second, written only when they change
	# (re-setting a Label3D text re-shapes it). Belts, arms and rotors animate every
	# frame, but only near the explorer (or the flying drone).
	var slow := _t - _slow_t >= 0.2
	if slow:
		_slow_t = _t
		_status_counts = {}
	var focus: Vector3 = host.player.global_position if host.player else Vector3.ZERO
	var dp = host.drone_ctl.stream_point() if host.drone_ctl else null
	for sid in _nodes:
		var rec: Dictionary = _nodes[sid]
		if not I.ent.has(sid):
			continue
		var e: Dictionary = I.ent[sid]
		var at: Vector3 = (rec.root as Node3D).global_position
		var near := at.distance_squared_to(focus) < NEAR_M * NEAR_M or (dp != null and at.distance_squared_to(dp) < NEAR_M * NEAR_M)
		if near:
			match String(rec.kind):
				"conveyor", "conveyor_link":
					_draw_belt(String(sid), rec, e)
				"inserter":
					_draw_inserter(String(sid), rec, e, delta)
			if rec.rotor != null and bool(rec.get("spin", false)):
				(rec.rotor as Node3D).rotation.y += delta * (5.0 if String(rec.get("st", "")) != "Low Power" else 1.8)
			if rec.has("cage"):
				if String(rec.kind) == "item_lift":
					var t_req := float(I.bdef(String(rec.mid)).get("transfer_ms", 1200))
					var frac := clampf(float(e.get("t_ms", 0)) / maxf(1.0, t_req), 0.0, 1.0)
					var up := String(e.get("dir", "up")) == "up"
					(rec.cage as Node3D).position.y = lerpf(0.35, 2.25, frac if up else (1.0 - frac))
				else:
					var moving := not (e.transit as Array).is_empty()
					(rec.cage as Node3D).position.y = 0.6 + (absf(sin(_t * 1.2)) * 1.6 if moving else 0.0)
			if rec.has("sprite"):
				var sp3 := rec.sprite as Sprite3D
				if bool(rec.get("spin", false)):
					var pulse := 1.0 + sin(_t * 7.0) * 0.025
					sp3.scale = Vector3(pulse, 2.0 - pulse, 1.0)
					sp3.modulate = Color(1.05, 1.03, 1.0)
				else:
					sp3.scale = Vector3.ONE
					sp3.modulate = Color(0.68, 0.72, 0.80) if String(rec.get("st", "")) in ["No Power", "Disabled"] else Color(0.92, 0.94, 0.98)
			if rec.has("lever"):
				(rec.lever as Node3D).rotation_degrees.z = -24.0 if bool(e.get("closed", true)) else 32.0
		if not slow:
			continue
		var st := _status_of(String(sid), e)
		_status_counts[st] = int(_status_counts.get(st, 0)) + 1
		rec.st = st
		rec.spin = st in ["Working", "Low Power", "Researching", "Running"]
		var col := status_color(st)
		if rec.get("col", Color(-1, -1, -1)) != col:
			rec.col = col
			(rec.light as MeshInstance3D).material_override = _mat("lamp_%s" % col.to_html(false), col, 2.2 if col != COL_DIM else 0.3, true)
			if rec.lbl != null:
				(rec.lbl as Label3D).modulate = col.lerp(Color(0.9, 0.95, 1.0), 0.45)
		if String(rec.kind) == "flow" and rec.has("filter_icon"):
			var f := String(e.get("filter", ""))
			if String(rec.get("fi", "?")) != f:
				rec.fi = f
				(rec.filter_icon as Sprite3D).texture = icon(f) if f != "" else null
		if rec.has("out_icon"):
			var oi := ""
			if e.has("outb"):
				for k in e.outb:
					oi = String(k)
					break
			if oi == "" and e.has("recipe") and String(e.recipe) != "":
				var r := I.recipe(String(e.recipe))
				for k in r.get("outputs", {}):
					oi = String(k)
					break
			var full := e.has("outb") and not (e.outb as Dictionary).is_empty()
			if String(rec.get("oi", "?")) != oi or bool(rec.get("of", false)) != full:
				rec.oi = oi
				rec.of = full
				(rec.out_icon as Sprite3D).texture = icon(oi) if oi != "" else null
				(rec.out_icon as Sprite3D).modulate.a = 1.0 if full else 0.45
		if rec.has("gauge"):
			var cap := float(maxi(1, I.battery_cap(String(sid))))
			(rec.gauge as Node3D).scale.x = clampf(float(e.get("charge_j", 0)) / cap, 0.02, 1.0)
		if rec.lbl != null:
			var txt := _label_text(String(sid), e, st)
			if (rec.lbl as Label3D).text != txt:
				(rec.lbl as Label3D).text = txt
	_draw_drones()
	if _links_dirty or _t - _links_t >= 1.0:
		_links_t = _t
		_draw_links()


func _status_of(sid: String, e: Dictionary) -> String:
	var I := ind()
	match I.kind_of(sid):
		"machine":
			return String(e.status)
		"inserter", "lift":
			return String(e.status)
		"conveyor", "conveyor_link", "flow":
			if I.is_consumer(sid) and I.network_of(sid) < 0:
				return "No Power"
			var items: Array = e.get("items", e.get("buf", []))
			return "Moving" if not items.is_empty() else "Idle"
		"generator":
			return "Running" if int(e.out_w) > 0 else ("Out of Fuel" if (e.fuel as Inventory).is_empty() and int(e.burn_j) == 0 and String(I.bdef(String(I.outpost.structures[sid].module_id)).get("ambient", "")) == "" else "Idle")
		"battery":
			return "Charging" if int(e.charge_j) > 0 else "Idle"
		"research":
			if I.research_active == "":
				return "Idle"
			return "Researching" if I.satisfaction(sid) > 0 else "No Power"
		"storage":
			return "Full" if (e.inv as Inventory).slots > 0 and (e.inv as Inventory).stacks.size() >= (e.inv as Inventory).slots else ("Idle" if (e.inv as Inventory).is_empty() else "Powered")
		"drone_station":
			for d in I.air.drones_at(sid):
				return String(d.state)
			return "Idle"
		"power_node", "power_controller":
			return "Powered" if I.network_of(sid) >= 0 and _net_has_supply(I.network_of(sid)) else "Idle"
	return "Idle"


func _net_has_supply(ni: int) -> bool:
	for ns in ind().net_stats():
		if int(ns.id) == ni:
			return int(ns.supply_w) > 0 or int(ns.battery_j) > 0
	return false


func _label_text(sid: String, e: Dictionary, st: String) -> String:
	var I := ind()
	var mid := String(I.outpost.structures[sid].module_id)
	var nm := String(I.bdef(mid).get("name", mid))
	match I.kind_of(sid):
		"machine":
			var r := I.recipe(String(e.recipe))
			var pct := int(100.0 * float(e.progress_ms) / float(maxi(1, int(r.get("ms", 1)))))
			return "%s\n%s · %d%%" % [nm, st, pct]
		"generator":
			return "%s\n%.1f kW" % [nm, float(e.out_w) / 1000.0]
		"battery":
			return "%s\n%d%%" % [nm, int(100.0 * float(e.charge_j) / float(maxi(1, I.battery_cap(sid))))]
		"storage":
			var inv: Inventory = e.inv
			return "%s\n%d/%d" % [nm, inv.stacks.size(), inv.slots]
		"research":
			if I.research_active != "":
				var n := I.research_node(I.research_active)
				return "%s\n%s %d%%" % [nm, String(n.name), int(100.0 * float(I.research_ms) / float(n.ms))]
			return "%s\nIdle" % nm
		"drone_station":
			return "%s\n%s" % [nm, st]
		"lift":
			return "%s\n%s" % [nm, st]
	return "%s\n%s" % [nm, st]


func _draw_belt(sid: String, rec: Dictionary, e: Dictionary) -> void:
	var I := ind()
	var items: Array = e.items
	var sprites: Array = rec.items
	var travel := maxi(1, I._belt_travel(sid))
	var h := float(HEIGHTS.get(String(rec.kind), 0.1))
	for i in sprites.size():
		var spr: Sprite3D = sprites[i]
		if i < items.size():
			spr.visible = true
			spr.texture = icon(String(items[i][0]))
			var f := clampf(float(items[i][1]) / float(travel), 0.0, 1.0)
			spr.position = Vector3(-0.42 + 0.84 * f, h + 0.18, 0)
		else:
			spr.visible = false


func _draw_inserter(_sid: String, rec: Dictionary, e: Dictionary, _delta: float) -> void:
	var swing := float(ind().bdef(String(rec.mid)).get("swing_ms", 1200))
	var held := String(e.held)
	var f := clampf(float(e.t_ms) / swing, 0.0, 1.0) if held != "" else 0.0
	# Holding: swings from the source (back, 180 deg) to the target (front, 0 deg).
	(rec.arm as Node3D).rotation_degrees.y = 180.0 * (1.0 - f) if held != "" else 180.0
	var hand: Sprite3D = rec.held
	hand.visible = held != ""
	if held != "":
		hand.texture = icon(held)


func _draw_drones() -> void:
	var I := ind()
	var lay := active_layer()
	var seen := {}
	for id in I.air.drones:
		var d: Dictionary = I.air.drones[id]
		if String(d.layer) != lay:
			continue
		seen[id] = true
		if not _drone_nodes.has(id):
			_drone_nodes[id] = _spawn_drone(String(d.kind))
		var n: Node3D = _drone_nodes[id]
		var y := CaveGenerator.layer_y(lay) + (2.6 if bool(d.flying) and String(d.state) not in ["Loading", "Unloading"] else 0.55)
		var target := Vector3(float(d.x_mm) / 1000.0, y, float(d.z_mm) / 1000.0)
		n.position = n.position.lerp(target, 0.35) if n.position.distance_to(target) < 6.0 else target
		for r in n.get_children():
			if r.name.begins_with("Rotor"):
				(r as Node3D).rotation.y += 0.6
		var cargo_spr: Sprite3D = n.get_node("Cargo")
		var ck := ""
		for k in d.cargo:
			ck = String(k)
			break
		cargo_spr.texture = icon(ck) if ck != "" else null
	for id in _drone_nodes.keys():
		if not seen.has(id):
			(_drone_nodes[id] as Node3D).queue_free()
			_drone_nodes.erase(id)


func _spawn_drone(kind: String) -> Node3D:
	var n := Node3D.new()
	n.name = "CargoDrone"
	add_child(n)
	var sc := {"light_cargo_drone": 0.8, "industrial_cargo_drone": 1.0, "heavy_transport_drone": 1.3}.get(kind, 1.0) as float
	var col: Color = {"light_cargo_drone": Color(0.6, 0.68, 0.85), "industrial_cargo_drone": Color(0.35, 0.6, 0.78), "heavy_transport_drone": Color(0.85, 0.55, 0.26)}.get(kind, Color.WHITE)
	_box(n, Vector3(0.5, 0.16, 0.4) * sc, Vector3.ZERO, _mat("drone_" + kind, col))
	for k in 4:
		var a := deg_to_rad(45.0 + 90.0 * k)
		var r := _cyl(n, 0.2 * sc, 0.02, Vector3(cos(a), 0.08, sin(a)) * 0.42 * sc, _mat("rotor_disc", Color(0.7, 0.95, 1.0, 0.5), 0.6, true))
		r.name = "Rotor%d" % k
		_box(r, Vector3(0.36 * sc, 0.02, 0.04), Vector3.ZERO, _mat("dark", Color(0.08, 0.10, 0.16)))
	var lamp := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	lamp.mesh = sm
	lamp.position = Vector3(0, -0.1, 0)
	lamp.material_override = _mat("lamp_" + COL_MINT.to_html(false), COL_MINT, 2.2, true)
	n.add_child(lamp)
	var cargo := Sprite3D.new()
	cargo.name = "Cargo"
	cargo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cargo.pixel_size = 0.007
	cargo.shaded = false
	cargo.position = Vector3(0, -0.38, 0)
	n.add_child(cargo)
	return n


## Power links between the nodes of each network (mint when it has supply, dim otherwise).
func _draw_links() -> void:
	_links_dirty = false
	_links_im.clear_surfaces()
	var I := ind()
	var lay := active_layer()
	var segs: Array = []
	for net in I.networks():
		var live := _net_has_supply(int(net.id))
		var col := Color(0.35, 1.0, 0.8, 0.75) if live else Color(0.45, 0.5, 0.65, 0.45)
		var nodes: Array = net.nodes
		for i in nodes.size():
			var a := String(nodes[i])
			if I.layer_of(a) != lay:
				continue
			for j in range(i + 1, nodes.size()):
				var b := String(nodes[j])
				if I._pos2(a).distance_to(I._pos2(b)) <= maxf(I._link_m(a), I._link_m(b)) + 0.01:
					segs.append([a, b, col])
			for c in net.cons:
				if I._reach(a, String(c)) <= I._link_m(a) + 0.01 and int(I._net_of.get(String(c), -1)) == int(net.id) and _first_node_for(String(c), nodes) == a:
					segs.append([a, String(c), col.darkened(0.25)])
	if segs.is_empty():
		return
	_links_im.surface_begin(Mesh.PRIMITIVE_LINES)
	for sg in segs:
		var pa: Vector3 = I.outpost.structures[String(sg[0])].position
		var pb: Vector3 = I.outpost.structures[String(sg[1])].position
		_links_im.surface_set_color(sg[2])
		_links_im.surface_add_vertex(pa + Vector3(0, _node_top(String(sg[0])), 0))
		_links_im.surface_set_color(sg[2])
		_links_im.surface_add_vertex(pb + Vector3(0, _node_top(String(sg[1])), 0))
	_links_im.surface_end()


func _first_node_for(c: String, nodes: Array) -> String:
	var I := ind()
	for a in nodes:
		if I._reach(String(a), c) <= I._link_m(String(a)) + 0.01:
			return String(a)
	return ""


func _node_top(sid: String) -> float:
	var rec: Dictionary = _nodes.get(sid, {})
	if rec.has("top"):
		return float(rec.top)
	var mid := String(ind().outpost.structures[sid].module_id)
	return float(HEIGHTS.get(String(ind().bdef(mid).get("kind", "")), 0.6)) + 0.1


# --- Interaction -------------------------------------------------------------------------------------------

func prompt_for(it: Interactable) -> String:
	if it == null or it.kind != "industry":
		return ""
	var I := ind()
	var sid := it.target_id
	if not I.outpost.structures.has(sid) or not I.ent.has(sid):
		return ""
	var e: Dictionary = I.ent[sid]
	var mid := String(I.outpost.structures[sid].module_id)
	var nm := String(I.bdef(mid).get("name", mid))
	var st := _status_of(sid, e)
	match I.kind_of(sid):
		"machine":
			var r := I.recipe(String(e.recipe))
			var ins := PackedStringArray()
			for k in r.get("inputs", {}):
				ins.append("%d %s" % [int(r.inputs[k]), I.item_name(String(k))])
			var outs := PackedStringArray()
			for k in r.get("outputs", {}):
				outs.append("%d %s" % [int(r.outputs[k]), I.item_name(String(k))])
			return "%s · %s · %s -> %s · [E] Load from bag  [C] Take output  [Tab] Recipe  [U] Dismantle" % [nm, st, " + ".join(ins), " + ".join(outs)]
		"conveyor", "conveyor_link":
			return "%s (%d items) · [C] Pick items off the belt  [U] Dismantle" % [nm, (e.items as Array).size()]
		"inserter":
			var flt := String(e.filter)
			if bool(I.bdef(mid).get("filtered", false)):
				return "%s · %s · Filter: %s · [Tab] Filter from bag item  [U] Dismantle" % [nm, st, I.item_name(flt) if flt != "" else "any"]
			return "%s · %s · [U] Dismantle" % [nm, st]
		"flow":
			match String(I.bdef(mid).get("flow", "")):
				"sorter":
					return "%s · Sort left: %s · [Tab] Set from bag item  [U] Dismantle" % [nm, I.item_name(String(e.filter)) if String(e.filter) != "" else "(none)"]
				"gate":
					return "%s · %s · [E] Open / Close  [Tab] Threshold %d  [U] Dismantle" % [nm, "Open" if I.gate_open(sid) else "Closed", int(e.threshold)]
			return "%s · [U] Dismantle" % nm
		"storage":
			var inv: Inventory = e.inv
			return "%s (%d/%d slots, %d items, priority %d) · [E] Store bag items  [C] Take all  [Tab] Priority  [U] Dismantle" % [nm, inv.stacks.size(), inv.slots, inv.total(), int(e.priority)]
		"generator":
			return "%s · %s · %.1f kW · [E] Add fuel  [C] On / Off  [U] Dismantle" % [nm, st, float(e.out_w) / 1000.0]
		"battery":
			return "%s · %d kJ · [U] Dismantle" % [nm, int(e.charge_j) / 1000]
		"power_controller":
			return "%s · keeps %d%% battery for essentials · [Tab] Reserve  [U] Dismantle" % [nm, int(e.reserve_pct)]
		"power_node":
			return "%s · network %d · [U] Dismantle" % [nm, I.network_of(sid)]
		"research":
			var act := I.research_active
			return "%s · %s · [E] Load research materials  [C] Open Research (8)  [U] Dismantle" % [nm, ("Researching " + String(I.research_node(act).name)) if act != "" else "Idle"]
		"drone_station":
			var ds := I.air.drones_at(sid)
			var dtext := ("%s %s" % [I.item_name(String(ds[0].kind)), String(ds[0].state)]) if not ds.is_empty() else "no drone"
			return "%s · %s · [E] Register drone / load cargo  [C] Take cargo  [8] Routes  [U] Dismantle" % [nm, dtext]
		"drone_pad":
			return "%s · [U] Dismantle" % nm
		"lift":
			var tl := String(e.target_layer)
			return "%s · %s · to %s · [E] Load  [C] Take  [Tab] Target layer  [U] Dismantle" % [nm, st, _layer_name(tl) if tl != "" else "(none)"]
	return nm


func _layer_name(lid: String) -> String:
	if lid == "surface":
		return "Surface"
	return String(host.state.ug.layer_def(lid).get("name", lid))


func _toast(msg: String, t := 2.2) -> void:
	host.hud.show_toast(msg, t)


## E on an industrial building.
func interact(it: Interactable) -> bool:
	if it == null or it.kind != "industry":
		return false
	var I := ind()
	var sid := it.target_id
	if not I.ent.has(sid):
		return true
	var bag: Inventory = host.state.bag
	match I.kind_of(sid):
		"flow":
			if String(I.bdef(String(I.outpost.structures[sid].module_id)).get("flow", "")) == "gate":
				I.ent[sid].open = not bool(I.ent[sid].open)
				_toast("Gate %s" % ("open" if bool(I.ent[sid].open) else "closed"))
				return true
			_toast(prompt_for(it))
			return true
		"drone_station":
			if I.air.docks_of(sid) > 0 and I.air.drones_at(sid).size() < I.air.docks_of(sid):
				for k in IndustryDrones.KINDS:
					if bag.count(k) > 0:
						var err := I.air.register(sid, bag, k)
						_toast("Registered %s" % I.item_name(k) if err == "" else err)
						if err == "":
							SfxSynthScript.play_tone(self, &"lumen_chime")
							host._autosave("industry_drone")
						return true
	var r := I.deposit_from(sid, bag)
	if bool(r.ok):
		SfxSynthScript.play_tone(self, &"deposit")
		_toast("Loaded %d item(s) into %s" % [int(r.moved), it.prompt])
		host._autosave("industry_load")
	else:
		_toast(String(r.reason))
	return true


## C on an industrial building.
func secondary_action(it: Interactable) -> bool:
	if it == null or it.kind != "industry":
		return false
	var I := ind()
	var sid := it.target_id
	if not I.ent.has(sid):
		return true
	match I.kind_of(sid):
		"generator":
			I.ent[sid].on = not bool(I.ent[sid].on)
			_toast("Generator %s" % ("on" if bool(I.ent[sid].on) else "off"))
			return true
		"research":
			if host.phase4j_ui and host.phase4j_ui.has_method("open_industry"):
				host.phase4j_ui.open_industry("research")
			return true
	var r := I.withdraw_to(sid, host.state.bag)
	if bool(r.ok):
		SfxSynthScript.play_tone(self, &"deposit")
		_toast("Took %d item(s)" % int(r.moved))
		host._autosave("industry_take")
	else:
		_toast(String(r.reason))
	return true


## Tab on an industrial building.
func cycle(it: Interactable) -> bool:
	if it == null or it.kind != "industry":
		return false
	var I := ind()
	var sid := it.target_id
	if not I.ent.has(sid):
		return true
	var e: Dictionary = I.ent[sid]
	var mid := String(I.outpost.structures[sid].module_id)
	match I.kind_of(sid):
		"machine":
			var err := I.cycle_recipe(sid)
			_toast("Recipe: %s" % _recipe_label(String(e.recipe)) if err == "" else err)
		"inserter", "flow":
			if I.kind_of(sid) == "flow" and String(I.bdef(mid).get("flow", "")) == "gate":
				e.threshold = (int(e.threshold) + 10) % 60
				_toast("Gate opens while the storage ahead holds < %d items" % int(e.threshold) if int(e.threshold) > 0 else "Gate threshold off (manual)")
				return true
			if I.kind_of(sid) == "inserter" and not bool(I.bdef(mid).get("filtered", false)):
				return true
			var opts: Array = [""]
			for st in host.state.bag.stacks:
				if not opts.has(String(st.item_id)):
					opts.append(String(st.item_id))
			var i := opts.find(String(e.filter))
			e.filter = String(opts[(i + 1) % opts.size()])
			_toast("Filter: %s" % (I.item_name(String(e.filter)) if String(e.filter) != "" else "any / none"))
		"storage":
			e.priority = (int(e.priority) + 1) % 10
			_toast("Storage priority %d (haulers and drones fill higher first)" % int(e.priority))
		"power_controller":
			e.reserve_pct = (int(e.reserve_pct) + 10) % 60
			_toast("Battery reserve for essentials: %d%%" % int(e.reserve_pct))
		"lift":
			var layers: Array = ["surface"]
			for lid in CaveGenerator.LAYER_IDS:
				if host.state.ug.discovered_layers.has(lid):
					layers.append(lid)
			var j := layers.find(String(e.target_layer))
			var nxt := String(layers[(j + 1) % layers.size()])
			if nxt == I.layer_of(sid):
				nxt = String(layers[(j + 2) % layers.size()])
			var err2 := I.air.set_lift_target(sid, nxt)
			_toast("Lift target: %s%s" % [_layer_name(nxt), (" · " + err2) if err2 != "" else ""])
	return true


func _recipe_label(rid: String) -> String:
	var r := ind().recipe(rid)
	var outs := PackedStringArray()
	for k in r.get("outputs", {}):
		outs.append("%d %s" % [int(r.outputs[k]), ind().item_name(String(k))])
	return ", ".join(outs)


func dismantle_target(it: Interactable) -> bool:
	if it == null or it.kind != "industry":
		return false
	var sid := it.target_id
	var op: OutpostState = host.state.outpost
	var r: Dictionary = op.dismantle(sid, host.state.bag, host.state.locker)
	if not bool(r.ok):
		_toast(String(r.reason), 2.8)
		return true
	var n := 0
	for k in r.get("contents", {}):
		n += int(r.contents[k])
	SfxSynthScript.play_tone(self, &"deposit")
	_toast("Dismantled %s (cost refunded%s)" % [String(op.module_def(String(r.module_id)).get("name", r.module_id)), (", %d item(s) inside returned" % n) if n > 0 else ""], 2.6)
	sync_all()
	host._autosave("industry_dismantle")
	return true


var _ui_sig := ""
var _ui_t := 0.0


## Redraw the open Industry window when what it shows has changed (checked twice a second;
## a redraw rebuilds the buttons, so it never runs every frame).
func _refresh_window() -> void:
	var ui = host.phase4j_ui
	if ui == null or not ui.is_open() or ui.active_tab != "industry":
		_ui_sig = ""
		return
	if _t - _ui_t < 0.5:
		return
	_ui_t = _t
	var I := ind()
	var sig := "%s|%d|%d|%d|%d|%d|%d|%d|%s" % [I.research_active, I.research_done.size(), I.research_ms / 5000, I.ent.size(),
		I.air.drones.size(), I.labor.workers.size(), int(I.stats.crafted), int(I.stats.moved) / 10, str(_status_counts)]
	if sig != _ui_sig:
		if _ui_sig != "":
			ui.refresh()
		_ui_sig = sig


## Industry window ([8]) buttons. Returns "" on success or the reason it was refused.
func ui_action(action: String, a: Variant = "", b: Variant = "") -> String:
	var I := ind()
	I.refresh()
	var sid := String(a)
	var ui = host.phase4j_ui
	match action:
		"recipe":
			if not I.ent.has(sid):
				return "Building is gone"
			return I.cycle_recipe(sid)
		"toggle":
			if not I.ent.has(sid):
				return "Building is gone"
			I.ent[sid].enabled = not bool(I.ent[sid].enabled)
			# Show the new state at once (the next machine step keeps it current).
			I.ent[sid].status = "Disabled" if not bool(I.ent[sid].enabled) else "Idle"
			_status_counts.clear()
			return ""
		"gate":
			if not I.ent.has(sid):
				return "Building is gone"
			I.ent[sid].open = not bool(I.ent[sid].open)
			return ""
		"gen":
			if not I.ent.has(sid):
				return "Building is gone"
			I.ent[sid].on = not bool(I.ent[sid].on)
			return ""
		"reserve":
			if not I.ent.has(sid):
				return "Building is gone"
			I.ent[sid].reserve_pct = (int(I.ent[sid].reserve_pct) + 10) % 60
			return ""
		"sw":
			if not I.ent.has(sid):
				return "Building is gone"
			I.toggle_power_switch(sid)
			SfxSynthScript.play_tone(host, &"switch_clack")
			_links_dirty = true
			return ""
		"prio":
			if not I.ent.has(sid):
				return "Building is gone"
			I.ent[sid].priority = clampi(int(I.ent[sid].priority) + int(b), 0, 9)
			return ""
		"sfilter", "sreserve":
			if not I.ent.has(sid):
				return "Building is gone"
			var e: Dictionary = I.ent[sid]
			var inv: Inventory = e.inv
			if action == "sfilter":
				if not (e.filter as Array).is_empty():
					e.filter = []
					return ""
				if inv.stacks.is_empty():
					return "Storage is empty: put the item to keep in first"
				e.filter = [String(inv.stacks[0].item_id)]
				return ""
			if inv.stacks.is_empty():
				return "Storage is empty"
			var iid := String(inv.stacks[0].item_id)
			var res: Dictionary = e.reserve
			res[iid] = 0 if int(res.get(iid, 0)) > 0 else int(b)
			return ""
		"assign":
			return I.labor.assign(sid, String(b))
		"recall":
			var left := I.labor.recall(sid)
			for k in left:
				host.state.bag.add(String(k), int(left[k]))
			return ""
		"dsrc", "ddst", "ditem":
			if not I.air.drones.has(sid):
				return "No such drone"
			var plan: Dictionary = ui.ind_route.get(sid, {})
			if plan.is_empty():
				var d: Dictionary = I.air.drones[sid]
				plan = {"src": String(d.src), "dst": String(d.dst), "item": String(d.item)}
			var key := {"dsrc": "src", "ddst": "dst", "ditem": "item"}[action] as String
			var opts: Array = [""] if key == "item" else []
			if key == "item":
				var have := {}
				var src := String(plan.src)
				if src != "" and I.ent.has(src):
					for k in I.contents_of(src):
						have[String(k)] = true
				var ks := have.keys()
				ks.sort()
				opts.append_array(ks)
			else:
				for s2 in I._sorted_sids():
					var k2 := I.kind_of(s2)
					if k2 in ["storage", "drone_station", "research", "lift", "machine", "legacy_storage"] and I.layer_of(s2) == String(I.air.drones[sid].layer):
						opts.append(s2)
			if opts.is_empty():
				return "No storage in range on this layer"
			var i := opts.find(String(plan[key]))
			plan[key] = String(opts[(i + 1) % opts.size()])
			ui.ind_route[sid] = plan
			return ""
		"droute":
			var plan2: Dictionary = ui.ind_route.get(sid, {})
			if plan2.is_empty():
				return "Pick a source and a destination first"
			var why2 := I.air.set_route(sid, String(plan2.src), String(plan2.dst), String(plan2.item))
			if why2 == "":
				ui.ind_route.erase(sid)
			return why2
		"drecall":
			if not I.air.drones.has(sid):
				return "No such drone"
			if bool(I.air.drones[sid].enabled):
				return I.air.recall(sid)
			I.air.resume(sid)
			return ""
		"rstart":
			return I.start_research(sid)
		"rcancel":
			I.cancel_research()
			return ""
		"bp_capture":
			var bp: BlueprintState = host.state.blueprints
			var pl: Vector3 = host.player.global_position
			var half := float(sid) * 0.5 if sid.is_valid_float() else 6.0
			var res := bp.capture_area(Vector2(pl.x, pl.z), Vector2(half, half), active_layer())
			return "" if bool(res.ok) else String(res.get("reason", "Capture failed"))
		"bp_rot":
			host.state.blueprints.rotate_90(sid)
			return ""
		"bp_mirror":
			host.state.blueprints.mirror_x(sid)
			return ""
		"bp_dup":
			var rd: Dictionary = host.state.blueprints.duplicate_bp(sid)
			return "" if bool(rd.ok) else String(rd.get("reason", "Duplicate failed"))
		"bp_del":
			host.state.blueprints.delete_bp(sid)
			return ""
		"bp_build", "bp_plan":
			var bp2: BlueprintState = host.state.blueprints
			var pl2: Vector3 = host.player.global_position
			var origin := Vector2(round(pl2.x + 2.0), round(pl2.z))
			var elev := int(host.outpost_ctl.build_elevation) if host.outpost_ctl != null else 0
			var r2 := bp2.build_all(sid, origin, elev, active_layer(), 0, host.state.bag, host.state.locker) if action == "bp_build" else bp2.build_plan(sid, origin, elev, active_layer(), 0)
			if bool(r2.ok):
				if host.outpost_ctl != null:
					host.outpost_ctl.sync_all()
				if host.construction_ctl != null:
					host.construction_ctl.sync_all()
				sync_all()
				return ""
			return String(r2.get("reason", "Blueprint failed"))
		"bp_complete_ghosts":
			var rc: Dictionary = host.state.blueprints.complete_all_ghosts(active_layer(), host.state.bag, host.state.locker)
			if host.outpost_ctl != null:
				host.outpost_ctl.sync_all()
			if host.construction_ctl != null:
				host.construction_ctl.sync_all()
			sync_all()
			return "" if bool(rc.ok) else "No affordable/valid ghost plans to complete"
		"bp_clear_ghosts":
			host.state.blueprints.clear_ghosts(active_layer())
			sync_all()
			return ""
		"ana_win":
			ui.set_meta("ana_win", sid)
			return ""
		"veh_service":
			var sr: Dictionary = host.state.vehicles.service_vehicles()
			return "" if bool(sr.ok) else String(sr.get("reason", "Service failed"))
		"veh_inst_r", "veh_inst_d":
			var veh := "rover" if action == "veh_inst_r" else "drone"
			var ir: Dictionary = host.state.vehicles.install_upgrade(veh, sid, host.state.bag, host.state.locker)
			return "" if bool(ir.ok) else String(ir.get("reason", "Install failed"))
		"veh_rem_r", "veh_rem_d":
			var veh2 := "rover" if action == "veh_rem_r" else "drone"
			host.state.vehicles.remove_upgrade(veh2, sid)
			return ""
		"ship_room", "ship_comp":
			var skind := "room" if action == "ship_room" else "component"
			var sr2: Dictionary = host.state.ship.start_build(skind, sid, host.state.bag, host.state.locker)
			if bool(sr2.ok):
				SfxSynthScript.play_tone(host, &"shipyard_weld")
				if host.spaceship_ctl != null:
					host.spaceship_ctl.sync_all()
			return "" if bool(sr2.ok) else String(sr2.get("reason", "Shipyard build failed"))
		"ship_cancel":
			var cr: Dictionary = host.state.ship.cancel_build(int(sid), host.state.bag, host.state.locker)
			return "" if bool(cr.ok) else String(cr.get("reason", "Cancel failed"))
		"ship_fuel":
			var fr: Dictionary = host.state.ship.load_fuel(host.state.bag, host.state.locker, int(sid) if sid.is_valid_int() else 1)
			return "" if bool(fr.ok) else String(fr.get("reason", "Fuel load failed"))
	return "Unknown action"


func debug() -> Dictionary:
	var I := ind()
	var kinds := {}
	for sid in I.ent:
		var k := I.kind_of(String(sid))
		kinds[k] = int(kinds.get(k, 0)) + 1
	var drones: Array = []
	for id in I.air.drones:
		var d: Dictionary = I.air.drones[id]
		drones.append({"id": String(id), "state": String(d.state), "x": float(d.x_mm) / 1000.0, "z": float(d.z_mm) / 1000.0, "energy_j": int(d.energy_j), "flying": bool(d.flying)})
	var done := I.research_done.keys()
	done.sort()
	var ents := {}
	for sid in I._sorted_sids():
		if not I.ent.has(sid):
			continue
		var e: Dictionary = I.ent[sid]
		var p: Vector3 = I.outpost.structures[sid].position
		ents[sid] = {"mid": String(I.outpost.structures[sid].module_id), "kind": I.kind_of(sid), "pos": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)],
			"status": _status_of(sid, e), "items": I.contents_of(sid), "enabled": bool(e.get("enabled", true))}
	return {"ents": ents, "buildings": I.ent.size(), "kinds": kinds, "nodes_shown": _nodes.size(), "status": _status_counts.duplicate(),
		"networks": I.net_stats().duplicate(true), "research_done": done, "research_active": I.research_active,
		"research_ms": I.research_ms, "drones": drones, "workers": I.labor.workers.size(), "crafted": int(I.stats.crafted),
		"step": I.step, "items": I.total_items()}
