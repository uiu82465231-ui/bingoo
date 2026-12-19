class_name FarmingController
extends Node
## Sprint 3 scene side of the living survival loop: Farm Plots (plant / water / grow / harvest / replant with [E]), Dew & Rain
## Collectors, the Field Stove and the ship galley (cooking window), and shore water gathering. The rules are FarmingState
## (`state.farm`) and SurvivalS3 (`state.surv3`); the three buildings are 4S base utilities (`farm_plot`, `rain_collector`,
## `field_stove`) placed from the Esc menu, so placement, cost, 100% refund and saving are the existing utility pipeline.
##
## Everything here is a runtime-built primitive (the generated scenes are never edited). Overworld objects keep their canonical
## position; the visual is drawn at the nearest lattice image to the explorer (WorldWrap.nearest_image) so a plot beside a seam
## is still there when you stand on the other side of it.

const KIND_PLOT := "s3_farm_plot"
const KIND_COLLECTOR := "s3_rain_collector"
const KIND_STOVE := "s3_field_stove"
const KIND_WATER := "s3_water_source"
const KIND_GALLEY := "s3_galley"
const UTIL_KINDS := {"farm_plot": KIND_PLOT, "rain_collector": KIND_COLLECTOR, "field_stove": KIND_STOVE}
const SYNC_S := 0.5
const SHORE_S := 0.25

var host                                   # ForestLanding
var root: Node3D
var panel: CookingPanel
var visuals: Dictionary = {}               # uid -> Node3D
var water_node: Interactable
var galley_node: Node3D
var galley_it: Interactable
var last_result: Dictionary = {}
var _sync_left := 0.0
var _shore_left := 0.0
var _wraps_seen := -1
var _shore := Vector3.INF
var _mats: Dictionary = {}
var _seed_selection := ""


func setup(p_host) -> void:
	host = p_host
	name = "FarmingCtlS3"
	root = Node3D.new()
	root.name = "SurvivalS3"
	host.add_child(root)
	panel = CookingPanel.new()
	panel.setup(host, self)
	host.add_child(panel)
	_build_water_source()
	_build_galley()


func farm() -> FarmingState:
	return host.state.farm


func sv() -> SurvivalS3:
	return host.state.surv3


func sdata() -> SurvivalS3Data:
	return SurvivalS3Data.load_default()


func _layer() -> String:
	if host.state.ug != null:
		return String(host.state.ug.current_layer)
	return "surface"


## True on the home-planet surface (not in a cave, dungeon, the moon or an underground layer).
func surface_ok() -> bool:
	if host == null or host.state == null:
		return false
	if host.state.planet_id != Phase2BState.HOME:
		return false
	if host.state.cave.in_cave or host.state.in_dungeon():
		return false
	return _layer() == "surface"


func apply_world() -> void:
	_sync_left = 0.0
	_shore_left = 0.0
	sync_visuals()
	_update_fixed()


func tick(delta: float) -> void:
	if host == null or host.state == null:
		return
	var wraps: int = host.wrap_ctl.wraps if host.wrap_ctl != null else 0
	_sync_left -= delta
	if _sync_left <= 0.0 or wraps != _wraps_seen:
		_wraps_seen = wraps
		_sync_left = SYNC_S
		sync_visuals()
	_shore_left -= delta
	if _shore_left <= 0.0:
		_shore_left = SHORE_S
		_update_fixed()


# --- shore water / galley (one fixed Interactable each) ----------------------------------------------------------------

func _build_water_source() -> void:
	water_node = Interactable.new()
	water_node.name = "ShoreWater"
	water_node.kind = KIND_WATER
	water_node.target_id = "shore"
	water_node.range_m = 1.2
	water_node.max_height_diff = 2.5
	water_node.enabled = false
	root.add_child(water_node)


func _build_galley() -> void:
	var cfg := sdata()
	var gp: Array = cfg.cook_cfg("galley_pos", [-2.55, 0.45, 15.55])
	galley_node = Node3D.new()
	galley_node.name = "Galley"
	root.add_child(galley_node)
	galley_node.position = Vector3(float(gp[0]), float(gp[1]), float(gp[2]))
	var counter := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.5, 0.5)
	counter.mesh = bm
	counter.position = Vector3(0, 0.25, 0)
	counter.material_override = _mat(Color("3b4a63"))
	galley_node.add_child(counter)
	var burner := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.16
	cm.height = 0.04
	burner.mesh = cm
	burner.position = Vector3(0.0, 0.52, 0.0)
	burner.material_override = _mat(Color("ff9a3c"), 1.4)
	galley_node.add_child(burner)
	var lbl := Label3D.new()
	lbl.text = "Galley"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.006
	lbl.font_size = 22
	lbl.outline_size = 6
	lbl.no_depth_test = true
	lbl.position = Vector3(0, 1.0, 0)
	lbl.modulate = Color(1.0, 0.85, 0.55)
	galley_node.add_child(lbl)
	galley_it = Interactable.new()
	galley_it.name = "Use"
	galley_it.kind = KIND_GALLEY
	galley_it.target_id = "galley"
	galley_it.range_m = float(cfg.cook_cfg("galley_range_m", 1.8))
	galley_it.max_height_diff = 1.4
	galley_it.position = Vector3(0, 0.3, 0)
	galley_node.add_child(galley_it)


func _water_rects() -> Array:
	var out: Array = []
	for r in sdata().water_cfg("core_water_rects", []):
		out.append(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
	if host.player != null and host.player.layer_base_y > -10.0:
		for w in host.player.water_areas:
			out.append(w.rect)
	return out


func _update_fixed() -> void:
	var ok := surface_ok()
	if galley_node != null:
		var galley_on: bool = ok and host.state.planet_id == Phase2BState.HOME
		galley_it.enabled = galley_on
	if water_node == null:
		return
	_shore = Vector3.INF
	if ok and host.player != null and not host.player.in_vehicle:
		var p: Vector3 = host.player.global_position
		_shore = sv().find_shore(p, _water_rects(), host.state.frontier)
	water_node.enabled = _shore.is_finite()
	water_node.global_position = _shore if _shore.is_finite() else Vector3(0.0, -500.0, 0.0)


# --- visuals -------------------------------------------------------------------------------------------------------

func _mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var key := "%s_%s" % [c.to_html(), glow]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m


func _util_entries() -> Array:
	var out: Array = []
	if not surface_ok():
		return out
	for e in host.state.s4s.placed_utilities:
		if UTIL_KINDS.has(String(e.id)) and String(e.layer) == "surface":
			out.append(e)
	var habitat: HabitatStateS14 = host.state.habitat
	if habitat.enabled and habitat.planters_online:
		for uid: String in HabitatStateS14.FIXED_PLOTS:
			out.append(FarmingState.fixed_plot(uid))
	return out


func sync_visuals() -> void:
	var want := {}
	for e in _util_entries():
		want[String(e.uid)] = e
	for uid in visuals.keys():
		if not want.has(uid):
			if is_instance_valid(visuals[uid]):
				(visuals[uid] as Node).queue_free()
			visuals.erase(uid)
	var anchor: Vector3 = host.player.global_position if host.player != null else Vector3.ZERO
	for uid in want:
		var e: Dictionary = want[uid]
		var pa: Array = e.pos
		var canon := WorldWrap.wrap_pos(Vector3(float(pa[0]), float(pa[1]), float(pa[2])))
		var at := WorldWrap.nearest_image(anchor, canon)
		var n: Node3D = visuals.get(uid)
		if n == null or not is_instance_valid(n):
			n = _build(e)
			visuals[uid] = n
		n.global_position = at
		_style(n, e)


func _build(e: Dictionary) -> Node3D:
	var id := String(e.id)
	var n := Node3D.new()
	n.name = "S3_" + String(e.uid)
	root.add_child(n)
	match id:
		"farm_plot":
			_build_plot(n)
		"rain_collector":
			_build_collector(n)
		_:
			_build_stove(n)
	var lbl := Label3D.new()
	lbl.name = "Name"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.0065
	lbl.font_size = 20
	lbl.outline_size = 6
	lbl.no_depth_test = true
	lbl.position = Vector3(0, 1.7 if id != "farm_plot" else 1.35, 0)
	n.add_child(lbl)
	var it := Interactable.new()
	it.name = "Use"
	it.kind = String(UTIL_KINDS[id])
	it.target_id = String(e.uid)
	it.range_m = 1.9 if id == "farm_plot" else 2.2
	it.max_height_diff = 1.4
	it.position = Vector3(0, 0.4, 0)
	n.add_child(it)
	return n


func _box(parent: Node3D, nm: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## Sprint 13: a hydroponic planter (alloy hex tray, nutrient gel bed, glass dome with ribs). The Soil / Rim* / Crop node names and
## the footprint stay as before; every mesh is built before it enters the tree (no occlusion rescan).
func _build_plot(n: Node3D) -> void:
	_box(n, "Soil", Vector3(1.2, 0.14, 1.2), Vector3(0, 0.07, 0), SpaceMeshS13.material("nutrient_gel"))
	var alloy := SpaceMeshS13.material("alloy")
	_box(n, "RimN", Vector3(1.3, 0.06, 0.05), Vector3(0, 0.2, -0.6), alloy)
	_box(n, "RimS", Vector3(1.3, 0.06, 0.05), Vector3(0, 0.2, 0.6), alloy)
	_box(n, "RimW", Vector3(0.05, 0.06, 1.2), Vector3(-0.6, 0.2, 0), alloy)
	_box(n, "RimE", Vector3(0.05, 0.06, 1.2), Vector3(0.6, 0.2, 0), alloy)
	var frame := MeshInstance3D.new()
	frame.name = "PlanterFrameS13"
	frame.mesh = SpaceMeshS13.mesh("planter_frame")
	n.add_child(frame)
	var dome := MeshInstance3D.new()
	dome.name = "GlassDomeS13"
	dome.mesh = SpaceMeshS13.planter_dome()
	dome.position = Vector3(0, 0.21, 0)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(dome)
	var crop := Node3D.new()
	crop.name = "Crop"
	crop.position = Vector3(0, 0.14, 0)
	n.add_child(crop)


func _build_collector(n: Node3D) -> void:
	_box(n, "Base", Vector3(0.7, 0.12, 0.7), Vector3(0, 0.06, 0), _mat(Color("4a4f5c")))
	var tank := MeshInstance3D.new()
	tank.name = "Tank"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.26
	cyl.bottom_radius = 0.28
	cyl.height = 0.7
	tank.mesh = cyl
	tank.position = Vector3(0, 0.47, 0)
	tank.material_override = _mat(Color("5a7fa8"))
	n.add_child(tank)
	var funnel := MeshInstance3D.new()
	funnel.name = "Funnel"
	var fm := CylinderMesh.new()
	fm.top_radius = 0.55
	fm.bottom_radius = 0.2
	fm.height = 0.35
	funnel.mesh = fm
	funnel.position = Vector3(0, 1.0, 0)
	funnel.material_override = _mat(Color("8fb7d6"))
	n.add_child(funnel)
	var water := MeshInstance3D.new()
	water.name = "Level"
	var wm := CylinderMesh.new()
	wm.top_radius = 0.2
	wm.bottom_radius = 0.2
	wm.height = 0.5
	water.mesh = wm
	water.position = Vector3(0, 0.47, 0)
	water.material_override = _mat(Color("37d6f5"), 0.8)
	n.add_child(water)
	_collider(n, 0.4, 1.2)


func _build_stove(n: Node3D) -> void:
	_box(n, "Body", Vector3(0.9, 0.55, 0.7), Vector3(0, 0.28, 0), _mat(Color("3b4a63")))
	_box(n, "Top", Vector3(0.95, 0.06, 0.75), Vector3(0, 0.58, 0), _mat(Color("1d2742")))
	var fire := MeshInstance3D.new()
	fire.name = "Fire"
	var pm := PrismMesh.new()
	pm.size = Vector3(0.3, 0.4, 0.3)
	fire.mesh = pm
	fire.position = Vector3(0, 0.82, 0)
	fire.material_override = _mat(Color("ff9a3c"), 1.8)
	n.add_child(fire)
	var light := OmniLight3D.new()
	light.name = "Glow"
	light.position = Vector3(0, 1.0, 0)
	light.light_color = Color("ffb54d")
	light.omni_range = 3.5
	light.light_energy = 0.9
	n.add_child(light)
	_collider(n, 0.55, 1.0)


func _collider(n: Node3D, radius: float, height: float) -> void:
	var col := StaticBody3D.new()
	col.name = "Body"
	col.collision_layer = 1
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	cs.shape = cyl
	cs.position = Vector3(0, height * 0.5, 0)
	col.add_child(cs)
	n.add_child(col)


func _style(n: Node3D, e: Dictionary) -> void:
	var uid := String(e.uid)
	var lbl := n.get_node("Name") as Label3D
	match String(e.id):
		"farm_plot":
			_style_plot(n, uid, lbl)
		"rain_collector":
			var stored := sv().collector_stored(uid)
			var cap := int(sdata().collector_cfg("capacity", 4))
			lbl.text = "Rain Collector %d/%d" % [stored, cap]
			lbl.modulate = Color(0.62, 0.95, 1.0)
			var lvl := n.get_node("Level") as MeshInstance3D
			var f := clampf(float(stored) / float(maxi(1, cap)), 0.0, 1.0)
			lvl.visible = stored > 0
			lvl.scale = Vector3(1.0, maxf(0.05, f), 1.0)
			lvl.position.y = 0.2 + 0.25 * f
		_:
			lbl.text = "Field Stove\n[E] Cook"
			lbl.modulate = Color(1.0, 0.85, 0.55)


func _style_plot(n: Node3D, uid: String, lbl: Label3D) -> void:
	var f := farm()
	var soil := n.get_node("Soil") as MeshInstance3D
	var cid := f.crop_of(uid) if f.has_crop(uid) else ""
	var st := f.stage(uid) if cid != "" else -1
	var wet := cid != "" and f.is_watered(uid)
	var sig := "%s|%d|%s" % [cid, st, str(wet)]
	if n.has_meta("sig") and String(n.get_meta("sig")) == sig:
		_plot_label(uid, lbl, cid)
		return
	n.set_meta("sig", sig)
	soil.material_override = SpaceMeshS13.material("nutrient_gel_wet" if wet else "nutrient_gel")
	var crop := n.get_node("Crop") as Node3D
	for c in crop.get_children():
		crop.remove_child(c)
		c.queue_free()
	if cid != "":
		_build_crop(crop, st, String(SpaceMeshS13.CROP_STYLE.get(cid, "algae")))
	_plot_label(uid, lbl, cid)


func _plot_label(uid: String, lbl: Label3D, cid: String) -> void:
	var f := farm()
	if host.state.habitat.enabled:
		lbl.text = _hydro_prompt(uid)
		lbl.modulate = Color("a2ecdf")
		return
	if cid == "":
		lbl.text = "Farm Plot\n[E] Plant"
		lbl.modulate = Color(0.85, 0.85, 0.9)
		return
	var nm := String(sdata().crop(cid).name)
	if f.is_mature(uid):
		lbl.text = "%s · Ripe\n[E] Harvest" % nm
		lbl.modulate = Color(0.62, 1.0, 0.7)
	else:
		# Sprint 9: spore rain grows crops 1.5x; the countdown follows the current speed.
		var gpm := growth_pm()
		var secs := int(ceil(float(f.ms_left(uid)) / float(gpm)))
		var boost := " · Spore rain x%.1f" % (float(gpm) / 1000.0) if gpm > 1000 else ""
		lbl.text = "%s · %s %d%%\n%s · %ds%s" % [nm, f.stage_name(uid), floori(float(f.progress_pm(uid)) / 10.0), "Watered" if f.is_watered(uid) else "Needs water", secs, boost]
		lbl.modulate = Color(0.6, 0.9, 1.0) if f.is_watered(uid) else Color(1.0, 0.85, 0.55)


## Sprint 9: current crop growth speed in permille (WeatherS9: spore rain 1500 on the home planet, else 1000).
func growth_pm() -> int:
	var st = host.state if host != null else null
	if st == null or st.weather9 == null or st.planet_id != Phase2BState.HOME:
		return 1000
	return st.weather9.crop_growth_pm()


## Three visible stages: 0 sprout, 1 growing, 2 mature (Sprint 13 space crops: cyan O2 algae fronds, amber energy crystal shards,
## violet bio-polymer bulbs, by SpaceMeshS13.CROP_STYLE). Each spot gets a body mesh; growing / mature add a glowing head, so a later
## stage always has more parts. Shared cached meshes, built before they enter the tree.
func _build_crop(parent: Node3D, st: int, style: String) -> void:
	var spots := [Vector3(-0.3, 0, -0.3), Vector3(0.3, 0, -0.3), Vector3(-0.3, 0, 0.3), Vector3(0.3, 0, 0.3)]
	var stage := clampi(st, 0, 2)
	for i in spots.size():
		var s: Vector3 = spots[i]
		var body := MeshInstance3D.new()
		body.name = ["Sprout", "Stem", "Stem"][stage]
		body.mesh = SpaceMeshS13.mesh("crop:%s:%d:0" % [style, stage])
		body.position = s
		body.rotation.y = 0.9 * float(i)
		parent.add_child(body)
		if stage >= 1:
			var head := MeshInstance3D.new()
			head.name = "LeafA" if stage == 1 else "Fruit"
			head.mesh = SpaceMeshS13.mesh("crop:%s:%d:1" % [style, stage])
			head.position = s
			head.rotation.y = 0.9 * float(i)
			parent.add_child(head)


# --- interaction -------------------------------------------------------------------------------------------------------

func owns(it: Interactable) -> bool:
	return it != null and (String(it.kind).begins_with("s3_"))


func _item_name(iid: String) -> String:
	if host.state.habitat.enabled:
		if HabitatStateS14.SEEDS.has(iid):
			return HabitatStateS14.SEEDS[iid]
		if HabitatStateS14.CROPS.has(iid):
			return HabitatStateS14.CROPS[iid]
	return String(host.state.db.item(iid).get("name", iid))


func _crop_label(id: String) -> String:
	return String(HabitatStateS14.CROPS.get(id, id))


func _selected_culture() -> String:
	if not _seed_selection.is_empty() and host.state.bag.count(_seed_selection) > 0:
		return _seed_selection
	return farm().first_seed(host.state.bag)


func cycle_culture(it: Interactable) -> bool:
	if not host.state.habitat.enabled or it == null or it.kind != KIND_PLOT or farm().has_crop(it.target_id):
		return false
	var seeds := sdata().seed_items().filter(func(id): return host.state.bag.count(id) > 0)
	if not seeds.is_empty():
		_seed_selection = seeds[(seeds.find(_selected_culture()) + 1) % seeds.size()]
	return true


func _hydro_prompt(uid: String) -> String:
	var f := farm()
	if not f.has_crop(uid):
		var sid := _selected_culture()
		if sid.is_empty():
			return "Hydroponic Planter · fabricate a culture"
		return "[E] Plant %s · [Tab] Switch" % _item_name(sid)
	var crop := _crop_label(f.crop_of(uid))
	if f.is_mature(uid):
		return "[E] Harvest %s · %s" % [crop, HabitatStateS14.USES[crop]]
	if not f.is_watered(uid):
		return "[E] Feed %s · Raw or Purified Water" % crop
	var grid: HabitatStateS14 = host.state.habitat
	var phase := "Culture" if f.stage(uid) == FarmingState.STAGE_SPROUT else "Growing"
	return "%s · %s %d%% · %s" % [crop, phase, f.progress_pm(uid) / 10.0,
		"Powered" if grid.planted_powered(f.placed(uid)) else "Waiting for power"]


func prompt_for(it: Interactable) -> String:
	if not owns(it):
		return ""
	match it.kind:
		KIND_PLOT:
			var uid := it.target_id
			if host.state.habitat.enabled:
				return _hydro_prompt(uid)
			var f := farm()
			if not f.has_crop(uid):
				var sid := f.first_seed(host.state.bag)
				if sid == "":
					return "Farm Plot · no seeds (forage plants for wild seeds) · [U] Dismantle"
				return "[E] Plant %s · [U] Dismantle" % _item_name(sid)
			if f.is_mature(uid):
				return "[E] Harvest %s · [U] Dismantle" % String(sdata().crop(f.crop_of(uid)).name)
			if f.is_watered(uid):
				return "%s growing · %d%% · [U] Dismantle" % [String(sdata().crop(f.crop_of(uid)).name), floori(float(f.progress_pm(uid)) / 10.0)]
			return "[E] Water %s (Raw / Purified Water) · [U] Dismantle" % String(sdata().crop(f.crop_of(uid)).name)
		KIND_COLLECTOR:
			var n := sv().collector_stored(it.target_id)
			return "[E] Collect %d Raw Water · [U] Dismantle" % n if n > 0 else "Rain Collector · fills over time, faster in rain · [U] Dismantle"
		KIND_STOVE:
			return "[E] Cook at the Field Stove · [U] Dismantle"
		KIND_WATER:
			return "[E] Collect Raw Water (boil it before drinking)"
		KIND_GALLEY:
			return "[E] Cook in the galley"
	return ""


func interact(it: Interactable) -> bool:
	if not owns(it):
		return false
	match it.kind:
		KIND_PLOT:
			_interact_plot(it.target_id)
		KIND_COLLECTOR:
			_interact_collector(it.target_id)
		KIND_STOVE:
			panel.open("stove")
		KIND_GALLEY:
			panel.open("galley")
		KIND_WATER:
			gather_water()
	return true


func _toast(text: String, secs := 2.4) -> void:
	if host.hud != null and text != "":
		host.hud.show_toast(text, secs)


func _interact_plot(uid: String) -> Dictionary:
	var f := farm()
	var gs = host.state
	var r: Dictionary
	if not f.has_crop(uid):
		var sid := _selected_culture() if gs.habitat.enabled else f.first_seed(gs.bag)
		if sid == "":
			_toast("No seeds in your bag. Forage fruit, filaments, sap or pollen for wild seeds.", 2.8)
			return {"ok": false}
		r = f.plant(uid, sid, gs.bag)
		var label := _crop_label(String(r.get("crop_id", ""))) if gs.habitat.enabled else String(r.get("name", ""))
		_toast("Planted %s · water it to grow" % label if bool(r.ok) else String(r.reason))
		if bool(r.ok):
			SfxSynth.play_tone(self, &"deposit")
			host._autosave("farm_plant")
	elif f.is_mature(uid):
		r = f.harvest(uid, gs.bag, gs.locker)
		if bool(r.ok):
			var bits: PackedStringArray = []
			for iid: String in r.gave:
				bits.append("+%d %s" % [int(r.gave[iid]), _item_name(iid)])
			for iid: String in r.to_locker:
				bits.append("%d %s → ship locker" % [int(r.to_locker[iid]), _item_name(iid)])
			_toast("Harvested %s: %s · [E] again to replant" % [(_crop_label(String(r.crop_id)) if gs.habitat.enabled else String(r.name)), ", ".join(bits)], 3.0)
			for iid: String in r.gave:
				gs.res4j.discover_resource(iid)
			SfxSynth.play_tone(self, &"deposit")
			host._autosave("farm_harvest")
		else:
			_toast(String(r.reason))
	else:
		r = f.water(uid, gs.bag)
		_toast("Watered · %s" % _item_name(String(r.get("used", ""))) if bool(r.ok) else String(r.reason))
		if bool(r.ok):
			SfxSynth.play_tone(self, &"switch_clack")
	last_result = r
	sync_visuals()
	return r


func _interact_collector(uid: String) -> void:
	var gs = host.state
	var r: Dictionary = sv().collect(uid, gs.bag)
	last_result = r
	_toast("Collected %d Raw Water" % int(r.count) if bool(r.ok) else String(r.reason))
	if bool(r.ok):
		SfxSynth.play_tone(self, &"deposit")
	sync_visuals()


## [E] at the shore: one flask of Raw Water. Returns the SurvivalS3.gather result.
func gather_water() -> Dictionary:
	var r: Dictionary = sv().gather(host.state.bag, host.state.locker)
	last_result = r
	if bool(r.ok):
		_toast("Raw Water collected · boil it at a stove for clean Purified Water", 2.6)
		SfxSynth.play_tone(self, &"deposit")
	elif not bool(r.get("silent", false)):
		_toast(String(r.reason))
	return r


## Cook a recipe from the panel. {ok, text}. Needs a stove in range or to stand at the galley.
func cook(recipe_id: String) -> Dictionary:
	var gs = host.state
	var p: Vector3 = host.player.global_position
	var near_stove := not sv().nearest_cooker(p, _layer()).is_empty()
	var near_galley := false
	if galley_node != null and surface_ok():
		var d := WorldWrap.wrapped_delta(p, galley_node.global_position)
		near_galley = Vector2(d.x, d.z).length() <= float(sdata().cook_cfg("galley_range_m", 1.8)) + 0.8 and absf(d.y) <= 1.6
	if not near_stove and not near_galley:
		return {"ok": false, "text": "Stand next to a Field Stove or the ship galley to cook."}
	var rd: Dictionary = gs.db.recipe(recipe_id)
	if rd.is_empty():
		return {"ok": false, "text": "That is not a cooking recipe"}
	var oid := String(rd.output.item_id)
	var locker_before: int = gs.locker.count(oid)
	var err: String = sv().cook(recipe_id, gs)
	if err != "":
		last_result = {"ok": false, "text": err}
		return last_result
	var to_locker: int = maxi(0, int(gs.locker.count(oid)) - locker_before)   # a full bag sends the dish to the ship locker (never lost)
	gs.res4j.discover_resource(oid)
	SfxSynth.play_tone(self, &"craft_done")
	host._autosave("cook")
	var done_text := "Cooked %s ×%d · eat it from your inventory [I]" % [_item_name(oid), int(rd.output.count)]
	if to_locker > 0:
		done_text = "Cooked %s ×%d · bag full: %d went to the ship locker" % [_item_name(oid), int(rd.output.count), to_locker]
	last_result = {"ok": true, "text": done_text, "output": oid, "to_locker": to_locker}
	return last_result


## One-line effect summary of a consumable ("+35 Food · +20 Water · Swift 60s").
func effect_text(item_id: String) -> String:
	var u: Dictionary = sdata().usable(item_id)
	if u.is_empty():
		return ""
	var bits: PackedStringArray = []
	if u.has("food"):
		bits.append("+%d Food" % int(u.food))
	if u.has("water"):
		bits.append("+%d Water" % int(u.water))
	if u.has("heal_hp"):
		bits.append("+%d HP" % int(u.heal_hp))
	if u.has("buff"):
		var bd: Dictionary = sdata().buff(String(u.buff.id))
		bits.append("%s %ds" % [String(bd.get("name", u.buff.id)), floori(float(u.buff.ms) / 1000.0)])
	if u.has("sick_ms"):
		bits.append("water sickness")
	if bool(u.get("cure_sick", false)):
		bits.append("cures sickness")
	return "  ·  ".join(bits)


## [U]: take a farm building down. The growing seed comes back, a collector's water goes to the bag (rest to the locker), then
## the 4S refund (100% of the cost). All through the one utility pipeline; the S3 state is pruned in the same step.
func dismantle_target(it: Interactable) -> bool:
	if it != null and HabitatStateS14.FIXED_PLOTS.has(it.target_id):
		return false
	if not owns(it) or it.kind == KIND_WATER or it.kind == KIND_GALLEY:
		return false
	var gs = host.state
	var uid := it.target_id
	if panel.is_open():
		panel.close("dismantle")
	var seed_back := ""
	if it.kind == KIND_PLOT:
		seed_back = farm().take_seed_back(uid)
	var water_back := 0
	if it.kind == KIND_COLLECTOR:
		water_back = sv().collector_stored(uid)
	var r: Dictionary = gs.s4s.dismantle_utility(uid, gs.bag, gs.locker)
	if not bool(r.ok):
		_toast(String(r.reason))
		return true
	if seed_back != "":
		var left: int = gs.bag.add(seed_back, 1)
		if left > 0:
			gs.locker.add(seed_back, left)
	if water_back > 0:
		var left2: int = gs.bag.add("water_raw", water_back)
		if left2 > 0:
			gs.locker.add("water_raw", left2)
	farm().prune()
	sv()._sync_collectors()
	sync_visuals()
	SfxSynth.play_tone(self, &"deposit")
	_toast("Dismantled (materials refunded)")
	host._autosave("s3_dismantle")
	return true


## Wild seeds: called when a field plant / fruit / pollen harvest finished. Returns the seed id given ("" for none).
func on_foraged(node_id: String, source_item: String, charges_left: int) -> String:
	if host == null or host.state == null or host.state.farm == null:
		return ""
	var sid: String = farm().forage(node_id, source_item, charges_left, host.state.bag, host.state.locker)
	if sid != "":
		_toast("Found a wild seed: %s" % _item_name(sid), 2.4)
		host.state.res4j.discover_resource(sid)
	return sid


func debug() -> Dictionary:
	var rows: Array = []
	for uid in visuals:
		var n: Node3D = visuals[uid]
		if is_instance_valid(n):
			rows.append({"uid": uid, "pos": [n.global_position.x, n.global_position.y, n.global_position.z]})
	return {"visuals": rows, "plots": farm().plots.size(), "harvests": farm().harvests, "wild_seeds": farm().wild_seeds,
		"shore": _shore.is_finite(), "water_enabled": water_node != null and water_node.enabled,
		"galley_enabled": galley_it != null and galley_it.enabled, "panel_open": panel.is_open(),
		"gathered": sv().gathered, "cooked": sv().cooked, "sick_ms": sv().sick_ms, "buffs": sv().buffs.duplicate(),
		"kills": sv().kills, "growth_pm": growth_pm()}
