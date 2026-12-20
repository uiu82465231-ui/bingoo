class_name UndergroundController
extends Node3D
## Phase 4K Multi-Layer Underground World Controller owned by ForestLanding.
## Streams only the active Underground Layer (L-1..L-5) cleanly (freeing previous layer root
## on layer switch or surface return -> bounded memory & 0 node leaks!).
## Owns:
##   - Procedural floors, bedrock perimeter walls, destructible walls, water pools & O2 vents
##   - Layer-specific HarvestNodes & 11 new underground creatures with distinct AI behaviors
##   - L-5 Forgotten Civilization landmarks, switches, repairable conduit, lore & Aethron miniboss
##   - Timed wall excavation (scaled by tool tier + Deep Mining Upgrade, WASD/hit safe cancel)
##   - Layer transitions (Descend / Ascend / Vertical Shortcuts / Mining Elevator).

const CanopyCave := preload("res://scripts/art/canopy_cave.gd")
const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")
const FrontierPondShader := preload("res://shaders/frontier_pond.gdshader")
const UG_DIR := "res://assets/sprites/underground_4k/"
const NIGHT_DIR := "res://assets/sprites/starlit_night/"

var host              # ForestLanding
var active_layer := "surface"
var layer_root: Node3D
var wall_nodes: Dictionary = {}       # wall_id -> DestructibleWall
var creatures: Array[Dictionary] = [] # [{id, species, def, node, spr, home, anchor, state, cd, phase}]
var aethron: AethronBoss
var core_pedestal: Interactable
var vault_door: Node3D
var _tex_cache: Dictionary = {}
var _elapsed := 0.0

var excavate_action: MiningAction
var excavate_wall: DestructibleWall


func setup(p_host) -> void:
	host = p_host


func _tex(dir_path: String, fname: String) -> Texture2D:
	var art := SpriteManifest.study_texture("wild_" + fname.get_basename())
	if art:
		return art
	var full := dir_path + fname
	if not _tex_cache.has(full):
		_tex_cache[full] = load(full) if ResourceLoader.exists(full) else null
	return _tex_cache[full]


func on_home() -> bool:
	return host != null and host.state.planet_id == Phase2BState.HOME


func is_excavating() -> bool:
	return excavate_action != null


func cancel_excavate(show_msg := false) -> void:
	if excavate_action != null:
		excavate_action.cancel()
		excavate_action = null
	excavate_wall = null
	if host != null and host.player != null and not host.dying and host.mining == null and (host.harvest_ctl == null or not host.harvest_ctl.is_harvesting()):
		host.player.movement_locked = false
		host.player.visual.set_override(&"")
	if show_msg and host != null and host.hud != null:
		host.hud.show_toast("Excavation interrupted", 1.2)


# --- Layer Streaming & Lifecycle -------------------------------------------

func clear_layer() -> void:
	cancel_excavate(false)
	wall_nodes.clear()
	creatures.clear()
	aethron = null
	core_pedestal = null
	vault_door = null
	if layer_root != null and is_instance_valid(layer_root):
		layer_root.queue_free()
	layer_root = null
	active_layer = "surface"


func apply_world() -> void:
	if not on_home():
		clear_layer()
		return
	var want_layer: String = host.state.ug.current_layer
	if host.state.cave.in_cave and want_layer == "surface":
		# Legacy pre-4K SaveV3 mid-cave: map cleanly to underground_l1!
		host.state.ug.current_layer = "underground_l1"
		host.state.ug.discovered_layers["underground_l1"] = true
		want_layer = "underground_l1"
	if want_layer == "surface":
		clear_layer()
		if host.player:
			host.player.layer_base_y = 0.0
		return
	if active_layer != want_layer or layer_root == null:
		_build_layer(want_layer)
	if host.player:
		host.player.layer_base_y = host.state.ug.layer_y(want_layer)
	_sync_walls()
	_sync_vault_door()
	_sync_aethron_pedestal()


func _build_layer(lid: String) -> void:
	clear_layer()
	active_layer = lid
	var spec: Dictionary = host.state.ug.spec_for(lid)
	if spec.is_empty():
		return
	var ldef: Dictionary = host.state.ug.layer_def(lid)
	var y: float = float(spec.layer_y)
	var fcol_arr: Array = ldef.get("floor_color", [0.08, 0.08, 0.14])
	var wcol_arr: Array = ldef.get("wall_color", [0.10, 0.10, 0.18])
	var acol_arr: Array = ldef.get("accent_color", [0.40, 0.94, 1.0])
	var fcol := Color(float(fcol_arr[0]), float(fcol_arr[1]), float(fcol_arr[2]))
	var wcol := Color(float(wcol_arr[0]), float(wcol_arr[1]), float(wcol_arr[2]))
	var acol := Color(float(acol_arr[0]), float(acol_arr[1]), float(acol_arr[2]))

	layer_root = Node3D.new()
	layer_root.name = "Underground_" + lid
	add_child(layer_root)

	# 1. Walkable room & corridor solid floors (group "cave_floor")
	# On L-1, skip recreating l1_main's floor since CaveController already owns CaveFloor for CHAMBER_RECT!
	var floor_body := StaticBody3D.new()
	floor_body.name = "UGFloor_" + lid
	floor_body.collision_layer = 1
	floor_body.add_to_group("cave_floor")
	floor_body.add_to_group("world")
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = fcol
	fmat.roughness = 0.92
	var level := int(lid.right(1))
	var floor_finish := CanopyCave.rock(fmat,level,false)
	for r_idx in range(spec.walkable_rects.size()):
		var r: Rect2 = spec.walkable_rects[r_idx]
		if lid == "underground_l1" and r == CaveState.CHAMBER_RECT:
			continue
		var c := r.get_center()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(r.size.x + 0.30, 0.8, r.size.y + 0.30)
		cs.shape = bx
		cs.position = Vector3(c.x, y - 0.4, c.y)
		floor_body.add_child(cs)
		var fm := MeshInstance3D.new()
		var qm := BoxMesh.new()
		qm.size = Vector3(r.size.x + 0.15, 0.08, r.size.y + 0.15)
		fm.mesh = qm
		fm.position = Vector3(c.x, y - 0.04, c.y)
		fm.material_override = floor_finish
		floor_body.add_child(fm)
	layer_root.add_child(floor_body)

	# 2. Unbreakable outer bedrock perimeter walls (prevents falling into void!)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = wcol
	wmat.roughness = 0.94
	var wall_finish := CanopyCave.rock(wmat,level,true)
	var wall_body := StaticBody3D.new()
	wall_body.name = "UGBedrockWalls"
	wall_body.collision_layer = 1
	wall_body.add_to_group("world")
	for pw: Dictionary in spec.get("perimeter_walls", []):
		var ppos: Vector3 = pw.pos
		var psz: Vector3 = pw.size
		if lid == "underground_l1" and CaveState.CHAMBER_RECT.grow(1.2).has_point(Vector2(ppos.x, ppos.z)):
			continue
		var cs2 := CollisionShape3D.new()
		var bx2 := BoxShape3D.new()
		bx2.size = psz
		cs2.shape = bx2
		cs2.position = ppos
		wall_body.add_child(cs2)
		var wm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = psz
		wm.mesh = bm
		wm.position = ppos
		wm.material_override = wall_finish
		# Rows with walkable space immediately north are the foreground lip.
		var north := Vector2(ppos.x, ppos.z - psz.z)
		for rect: Rect2 in spec.walkable_rects:
			if rect.has_point(north):
				CanopyCave.lower_lip(wm, psz)
				break
		wall_body.add_child(wm)
	layer_root.add_child(wall_body)

	# 3. Room lighting, atmospheric labels & safe rest alcoves
	for rm: Dictionary in spec.rooms:
		var rc := (rm.rect as Rect2).get_center()
		var bounds: Rect2 = rm.rect
		for j in 4:
			var margin := bounds.size * Vector2(.35 if j%2 else -.35, .29 if j>=2 else -.29)
			var spot := rc + margin
			CanopyCave.fringe(layer_root, Vector3(spot.x, y+.02, spot.y), level, j)
		var lt := OmniLight3D.new()
		lt.position = Vector3(rc.x, y + 2.8, rc.y)
		lt.light_color = Color(0.45, 1.0, 0.85) if bool(rm.safe_zone) else acol
		lt.omni_range = 13.0
		lt.light_energy = 1.65 if bool(rm.safe_zone) else 1.40
		layer_root.add_child(lt)
		if String(rm.id) != "l1_main":
			var rl := Label3D.new()
			rl.text = String(rm.name) + (" (SAFE REST)" if bool(rm.safe_zone) else "")
			rl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			rl.pixel_size = 0.0085
			rl.font_size = 22
			rl.outline_size = 7
			rl.modulate = Color(0.55, 1.0, 0.86) if bool(rm.safe_zone) else acol.lightened(0.25)
			rl.position = Vector3(rc.x, y + 2.9, rc.y - 2.0)
			layer_root.add_child(rl)

	# 4. Destructible Walls
	for wd: Dictionary in spec.get("destructible_walls", []):
		var wid := String(wd.id)
		var wtype := String(wd.wall_type)
		var dw := DestructibleWall.new()
		dw.name = "DW_" + wid
		dw.position = wd.pos as Vector3
		dw.configure_wall(wid, wtype, host.state.ug.wall_def(wtype), wd.size as Vector3)
		layer_root.add_child(dw)
		wall_nodes[wid] = dw

	# 5. Subterranean Water Pools (L-3 Wetlands!) & O2 Vents
	if lid != "underground_l1":
		for wr: Rect2 in spec.get("water_rects", []):
			var pool := MeshInstance3D.new()
			pool.name = "UGWaterPool"
			var pm := PlaneMesh.new()
			pm.size = Vector2(wr.size.x, wr.size.y)
			pool.mesh = pm
			pool.position = Vector3(wr.get_center().x, y + 0.03, wr.get_center().y)
			var pmat := StandardMaterial3D.new()
			pmat.albedo_color = Color(0.10, 0.56, 0.58, 0.86)
			pmat.emission_enabled = true
			pmat.emission = Color(0.14, 0.62, 0.68)
			pmat.emission_energy_multiplier = 0.55
			pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pool.material_override = pmat
			layer_root.add_child(pool)
	for vp: Vector3 in spec.get("o2_vents", []):
		var vent := Node3D.new()
		vent.position = vp
		layer_root.add_child(vent)
		CanopyCave.fringe(vent, Vector3.ZERO, 0, 2)
		CanopyCave.bubbles(vent, Vector3.UP * .72)
		var vlight := OmniLight3D.new()
		vlight.position = Vector3(0.0, 0.9, 0.0)
		vlight.light_color = Color(0.36, 0.98, 1.0)
		vlight.omni_range = 4.8
		vlight.light_energy = 1.4
		vent.add_child(vlight)
		var vlbl := Label3D.new()
		vlbl.text = "O2 VENT"
		vlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		vlbl.pixel_size = 0.0065
		vlbl.font_size = 26
		vlbl.outline_size = 7
		vlbl.modulate = Color(0.45, 0.98, 1.0)
		vlbl.position = Vector3(0.0, 1.35, 0.0)
		vlbl.no_depth_test = true
		vent.add_child(vlbl)

	# 6. Hazard Zone Visual Overlays (L-2 Spore Mist / L-4 Magma Cracks)
	for hz: Dictionary in spec.get("hazard_zones", []):
		var hr: Rect2 = hz.rect
		var hm := MeshInstance3D.new()
		var hpm := PlaneMesh.new()
		hpm.size = hr.size
		hm.mesh = hpm
		hm.position = Vector3(hr.get_center().x, y + 0.04, hr.get_center().y)
		var hmat := StandardMaterial3D.new()
		var is_heat := String(hz.kind) == "thermal_heat"
		hmat.albedo_color = Color(1.0, 0.34, 0.10, 0.24) if is_heat else Color(0.44, 0.96, 0.42, 0.18)
		hmat.emission_enabled = true
		hmat.emission = Color(1.0, 0.38, 0.12) if is_heat else Color(0.42, 0.92, 0.48)
		hmat.emission_energy_multiplier = 0.75 if is_heat else 0.45
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.material_override = hmat
		layer_root.add_child(hm)

	# 7. Layer HarvestNodes
	var reg: ResourceRegistry = host._db.registry
	for nd: Dictionary in spec.get("resources", []):
		var nid := String(nd.id)
		var iid := String(nd.item_id)
		var rdef := reg.resource(iid)
		var hn := HarvestNode.new()
		hn.name = nid
		hn.position = nd.pos as Vector3
		hn.configure_node(
			nid, String(nd.type), iid,
			String(rdef.get("display_name", iid.replace("_", " ").capitalize())),
			int(nd.charges),
			String(rdef.get("required_tool", "mining")),
			int(rdef.get("required_tool_tier", 1))
		)
		layer_root.add_child(hn)
		var left: int = host.state.res4j.node_charges_left(nid, int(nd.charges))
		var chk: Dictionary = host.state.res4j.check_tool_requirement(iid)
		hn.show_state(left, bool(chk.ok), String(chk.get("reason", "")))

	# 8. Layer Creatures (11 Underground Species!)
	for cspec: Dictionary in spec.get("creatures", []):
		_spawn_ug_creature(cspec)

	# 9. Layer Navigation Shafts (Ascend, Descend, Vertical Shortcut)
	var prev_l := String(ldef.get("prev_layer", ""))
	var next_l := String(ldef.get("next_layer", ""))
	var short_l := String(ldef.get("shortcut_up", ""))
	if lid != "underground_l1" and prev_l != "":
		var plbl := String(host.state.ug.layer_def(prev_l).get("short", prev_l))
		_spawn_shaft("AscendShaft", "ug_ascend", prev_l, spec.exit_pos as Vector3, "ASCEND TO %s\n[E] CLIMB UP" % plbl, Color(0.48, 1.0, 0.84))
	if next_l != "" and spec.get("next_layer_pos") is Vector3:
		var nlbl := String(host.state.ug.layer_def(next_l).get("short", next_l))
		var nname := String(host.state.ug.layer_def(next_l).get("name", next_l))
		_spawn_shaft("DescendShaft", "ug_descend", next_l, spec.next_layer_pos as Vector3, "%s · %s\n[E] DESCEND" % [nlbl, nname], acol)
	if short_l != "" and spec.get("shortcut_up_pos") is Vector3:
		var slbl := String(host.state.ug.layer_def(short_l).get("short", short_l))
		_spawn_shaft("ShortcutShaft", "ug_shortcut", short_l, spec.shortcut_up_pos as Vector3, "EXPRESS SHAFT -> %s\n[E] ASCEND" % slbl, Color(1.0, 0.84, 0.36))

	# 10. L-5 Forgotten Civilization Ruins Objects & Aethron Miniboss
	if lid == "underground_l5":
		_build_l5_ruins(spec)

	# 11. Phase 4U Mistfall Grotto (waterfall chamber, additive to generator v1)
	if spec.has("waterfall"):
		_build_waterfall(spec.waterfall as Dictionary, y)


func _spawn_shaft(nname: String, kind_s: String, target_layer: String, pos: Vector3, label_txt: String, col: Color) -> void:
	var root_s := Node3D.new()
	root_s.name = nname
	root_s.position = pos
	layer_root.add_child(root_s)

	var spr := Sprite3D.new()
	spr.texture = _tex(UG_DIR, "descent_shaft.png")
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.pixel_size = 0.022
	spr.position = Vector3(0.0, 1.0, 0.0)
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	root_s.add_child(spr)
	# Sprint 6: 3D shafts (WorldMeshBuilderS5): a ladder up to the layer above, a timbered mine shaft down to the next one.
	var shaft3d := MeshInstance3D.new()
	shaft3d.name = "Shaft3D"
	shaft3d.mesh = WorldMeshBuilderS5.mesh("return_ladder" if kind_s in ["ug_ascend", "ug_shortcut"] else "mine_shaft")
	root_s.add_child(shaft3d)
	spr.visible = false

	var lt := OmniLight3D.new()
	lt.position = Vector3(0.0, 1.6, 0.0)
	lt.light_color = col
	lt.omni_range = 5.5
	lt.light_energy = 1.4
	root_s.add_child(lt)

	var lbl := Label3D.new()
	lbl.text = label_txt
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.0085
	lbl.font_size = 24
	lbl.outline_size = 8
	lbl.modulate = col
	lbl.position = Vector3(0.0, 2.55, 0.0)
	lbl.no_depth_test = true
	if SpriteManifest.study_id() == "B":
		lbl.position.y = 4.42
		lbl.font_size = 22
		lbl.text = label_txt.get_slice("\n", 0)
	root_s.add_child(lbl)

	var it := Interactable.new()
	it.name = "Use"
	it.kind = kind_s
	it.target_id = target_layer
	it.range_m = 2.8
	it.needs_facing = false
	it.prompt = label_txt.replace("\n", " · ")
	root_s.add_child(it)


func _spawn_ug_creature(cspec: Dictionary) -> void:
	var cid := String(cspec.id)
	var sp := String(cspec.species_id)
	var cdef: Dictionary = host.state.ug.creature_def(sp)
	var hp_v := maxi(2, int(cdef.get("health", 4)))
	var dname := String(cdef.get("name", sp.replace("_", " ").capitalize()))
	var body := WildlifeBody.new()
	body.name = cid
	body.stable_loot_id = "loot_ug_" + cid
	body.position = cspec.home as Vector3
	body.configure(sp, dname, hp_v, 0.78, 1.45, 0.72, Color(0.55, 0.96, 1.0, 0.92))
	body.combat_hostile = int(cdef.get("damage", 1)) > 0   # the same rule the creature AI uses before it chases and bites
	layer_root.add_child(body)

	var spr := Sprite3D.new()
	spr.name = "Sprite"
	spr.texture = _tex(UG_DIR, "creature_%s.png" % sp)
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.pixel_size = 0.0165
	spr.position = Vector3(0.0, 0.76, 0.0)
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	body.add_child(spr)
	body.add_child(ClickFeedbackScript.make_contact_shadow(0.62, 0.44))

	creatures.append({
		"id": cid,
		"species": sp,
		"def": cdef,
		"node": body,
		"spr": spr,
		"home": cspec.home as Vector3,
		"anchor": cspec.anchor as Vector3,
		"state": "patrol",
		"cd": 0.0,
		"phase": float(creatures.size()) * 1.3,
	})


func _build_l5_ruins(spec: Dictionary) -> void:
	var y := float(spec.layer_y)
	for ro: Dictionary in spec.get("ruins_objects", []):
		var rroot := Node3D.new()
		rroot.name = String(ro.id)
		rroot.position = ro.pos as Vector3
		layer_root.add_child(rroot)
		var spr := Sprite3D.new()
		spr.texture = _tex(UG_DIR, "ancient_console.png")
		spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr.pixel_size = 0.019
		spr.position = Vector3(0.0, 0.92, 0.0)
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		rroot.add_child(spr)
		var lt := OmniLight3D.new()
		lt.position = Vector3(0.0, 1.25, 0.25)
		lt.light_color = Color(0.96, 0.80, 0.36)
		lt.omni_range = 4.6
		lt.light_energy = 1.2
		rroot.add_child(lt)
		var lbl := Label3D.new()
		lbl.text = String(ro.label)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.pixel_size = 0.0068
		lbl.font_size = 24
		lbl.outline_size = 7
		lbl.modulate = Color(1.0, 0.88, 0.48)
		lbl.position = Vector3(0.0, 1.95, 0.0)
		lbl.no_depth_test = true
		rroot.add_child(lbl)
		var it := Interactable.new()
		it.name = "Use"
		it.kind = String(ro.kind)
		it.target_id = String(ro.id)
		it.range_m = 2.6
		it.needs_facing = false
		it.prompt = String(ro.label)
		if ro.has("lore"):
			it.set_meta("lore", String(ro.lore))
		rroot.add_child(it)

	# Ancient Sealed Vault Door at (22, y, -12.5) — opens when 2 switches + conduit repaired!
	vault_door = Node3D.new()
	vault_door.name = "SealedVaultDoor"
	vault_door.position = Vector3(22.0, y, -13.0)
	layer_root.add_child(vault_door)
	var dspr := Sprite3D.new()
	dspr.texture = _tex(UG_DIR, "ancient_door.png")
	dspr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	dspr.pixel_size = 0.026
	dspr.position = Vector3(0.0, 1.3, 0.0)
	dspr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	vault_door.add_child(dspr)
	var dbody := StaticBody3D.new()
	dbody.name = "DoorSolid"
	dbody.collision_layer = 1
	var dcs := CollisionShape3D.new()
	var dbx := BoxShape3D.new()
	dbx.size = Vector3(3.8, 2.8, 0.9)
	dcs.shape = dbx
	dcs.position.y = 1.4
	dbody.add_child(dcs)
	vault_door.add_child(dbody)

	# AETHRON — The Forgotten Sentinel in Guardian Hall
	aethron = AethronBoss.new()
	aethron.name = "Boss_Aethron"
	layer_root.add_child(aethron)
	aethron.setup(host, spec.boss_pos as Vector3, spec.boss_arena_rect as Rect2)
	aethron.defeated.connect(_on_aethron_defeated)
	_sync_vault_door()
	_sync_aethron_pedestal()


## Waterfall, lower pool, rock layers, moss, glowing crystals, mist, a walkable terrace with a ramp.
## Colliders: terrace + ramp (group "cave_floor"); the pool is swimmable through the spec water rects.
func _build_waterfall(wf: Dictionary, y: float) -> void:
	var root := Node3D.new()
	root.name = "MistfallGrotto"
	layer_root.add_child(root)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("4b3a33").lerp(Color("1d2742"), 0.35)
	stone.roughness = 0.95
	var stone_dark := StandardMaterial3D.new()
	stone_dark.albedo_color = Color("141b2d")
	stone_dark.roughness = 0.96
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color("2f6b55")
	moss.roughness = 1.0
	var fall_pos: Vector3 = wf.fall_pos
	var fw: float = float(wf.fall_width)
	var fh: float = float(wf.fall_height)
	# Rock layers behind and beside the fall (stepped strata read as cliff thickness).
	for i in 4:
		var layer_w := fw + 3.6 - float(i) * 0.7
		var rock := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(layer_w, 1.5, 1.1 + float(i) * 0.15)
		rock.mesh = bm
		rock.position = Vector3(fall_pos.x, y + 0.75 + float(i) * 1.5, fall_pos.z - 0.7 - float(i) * 0.12)
		rock.material_override = CanopyCave.rock(stone if i % 2 == 0 else stone_dark, 1, true)
		for side in [-1,1]:
			var lip := Vector3(fall_pos.x + side*(fw*.5+.42), y+1.5*i, fall_pos.z+.13)
			CanopyCave.fringe(root, lip, 2 if i%2 else 3, i)
		root.add_child(rock)
	# The falling water and its foam base.
	var fall := MeshInstance3D.new()
	fall.name = "Waterfall"
	var qm := QuadMesh.new()
	qm.size = Vector2(fw, fh)
	fall.mesh = qm
	fall.position = Vector3(fall_pos.x, y + fh * 0.5, fall_pos.z + 0.02)
	var smat := ShaderMaterial.new()
	smat.shader = load("res://shaders/waterfall_4u.gdshader")
	fall.material_override = smat
	root.add_child(fall)
	var pool: Rect2 = wf.pool
	for j in 4:
		for x in [pool.position.x, pool.end.x]:
			CanopyCave.fringe(root,Vector3(x,y+.04,pool.position.y+pool.size.y*(j+.5)/4.0), 3 if j%2 else 2,j)
	var pm := MeshInstance3D.new()
	pm.name = "LowerPool"
	var plane := PlaneMesh.new()
	plane.size = pool.size
	pm.mesh = plane
	pm.position = Vector3(pool.get_center().x, y + 0.04, pool.get_center().y)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.10, 0.50, 0.58, 0.84)
	wmat.emission_enabled = true
	wmat.emission = Color("37d6f5") * 0.45
	wmat.emission_energy_multiplier = 0.6
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.material_override = wmat
	root.add_child(pm)
	var foam := MeshInstance3D.new()
	foam.name = "Foam"
	var fm := CylinderMesh.new()
	fm.top_radius = fw * 0.55
	fm.bottom_radius = fw * 0.55
	fm.height = 0.04
	foam.mesh = fm
	foam.position = Vector3(fall_pos.x, y + 0.07, fall_pos.z + 0.8)
	var foam_mat := StandardMaterial3D.new()
	foam_mat.albedo_color = Color(0.85, 1.0, 0.97, 0.75)
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.material_override = foam_mat
	root.add_child(foam)
	# Mist drifting off the fall (CPU particles; lower count on Low graphics).
	var mist := CPUParticles3D.new()
	mist.name = "Mist"
	mist.amount = 18 if _low_gfx() else 42
	mist.lifetime = 3.2
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(fw * 0.6, 0.2, 0.6)
	mist.direction = Vector3(0, 1, 0.4)
	mist.spread = 35.0
	mist.initial_velocity_min = 0.2
	mist.initial_velocity_max = 0.55
	mist.gravity = Vector3(0, 0.05, 0)
	mist.scale_amount_min = 0.5
	mist.scale_amount_max = 1.1
	var mq := QuadMesh.new()
	mq.size = Vector2(0.7, 0.7)
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.70, 0.95, 1.0, 0.16)
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mq.material = mmat
	mist.mesh = mq
	mist.position = Vector3(fall_pos.x, y + 0.3, fall_pos.z + 1.0)
	root.add_child(mist)
	var fl := OmniLight3D.new()
	fl.name = "FallLight"
	fl.light_color = Color("5cf2d6")
	fl.light_energy = 1.3
	fl.omni_range = 9.0
	fl.position = Vector3(fall_pos.x, y + 2.2, fall_pos.z + 2.0)
	root.add_child(fl)
	# Walkable rock terrace + ramp (vein on top).
	var tr: Rect2 = wf.terrace
	var th: float = float(wf.terrace_h)
	var tb := StaticBody3D.new()
	tb.name = "Terrace"
	tb.collision_layer = 1
	tb.add_to_group("cave_floor")
	tb.add_to_group("world")
	var tcs := CollisionShape3D.new()
	var tbx := BoxShape3D.new()
	tbx.size = Vector3(tr.size.x, th, tr.size.y)
	tcs.shape = tbx
	tcs.position = Vector3(tr.get_center().x, y + th * 0.5, tr.get_center().y)
	tb.add_child(tcs)
	var tmi := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = tbx.size
	tmi.mesh = tbm
	tmi.position = tcs.position
	tmi.material_override = stone
	tb.add_child(tmi)
	var a: Vector3 = wf.ramp_from
	var b: Vector3 = wf.ramp_to
	var run := Vector2(b.x - a.x, b.z - a.z)
	var length := sqrt(run.length_squared() + pow(b.y - a.y, 2.0))
	var rcs := CollisionShape3D.new()
	var rbx := BoxShape3D.new()
	rbx.size = Vector3(2.4, 0.3, length)
	rcs.shape = rbx
	var mid := (a + b) * 0.5
	rcs.position = mid + Vector3(0, -0.12, 0)
	rcs.rotation = Vector3(atan2(b.y - a.y, run.length()), atan2(-run.x, -run.y), 0.0)
	tb.add_child(rcs)
	var rmi := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = rbx.size
	rmi.mesh = rbm
	rmi.position = rcs.position
	rmi.rotation = rcs.rotation
	rmi.material_override = stone
	tb.add_child(rmi)
	root.add_child(tb)
	# Moss patches and glowing crystals around the room edge.
	var room: Rect2 = wf.room
	var crystal := StandardMaterial3D.new()
	crystal.albedo_color = Color("37d6f5")
	crystal.emission_enabled = true
	crystal.emission = Color("5cf2d6")
	crystal.emission_energy_multiplier = 1.5
	var spots := [Vector2(0.12, 0.2), Vector2(0.88, 0.85), Vector2(0.18, 0.86), Vector2(0.6, 0.92), Vector2(0.08, 0.55), Vector2(0.72, 0.3)]
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var px := room.position.x + room.size.x * sp.x
		var pz := room.position.y + room.size.y * sp.y
		var mp := MeshInstance3D.new()
		var mpm := PlaneMesh.new()
		mpm.size = Vector2(1.6, 1.1)
		mp.mesh = mpm
		mp.position = Vector3(px, y + 0.02, pz)
		mp.material_override = moss
		root.add_child(mp)
		if i % 2 == 0:
			var cr := MeshInstance3D.new()
			var prm := PrismMesh.new()
			prm.size = Vector3(0.35, 0.9 + float(i) * 0.12, 0.35)
			cr.mesh = prm
			cr.position = Vector3(px + 0.4, y + 0.45, pz)
			cr.material_override = crystal
			root.add_child(cr)
	var lbl := Label3D.new()
	lbl.text = "MISTFALL GROTTO"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.0085
	lbl.font_size = 22
	lbl.outline_size = 7
	lbl.modulate = Color("9cffe8")
	lbl.position = Vector3(fall_pos.x, y + fh + 0.6, fall_pos.z + 0.5)
	root.add_child(lbl)


func _low_gfx() -> bool:
	var ss = host.menu_ui.settings if host != null and host.get("menu_ui") != null and host.menu_ui != null else null
	if ss != null and ss.get("particle_quality") != null:
		return String(ss.particle_quality) == "low"
	return false


func _on_aethron_defeated(_b: AethronBoss) -> void:
	_sync_aethron_pedestal()
	host._autosave("aethron_defeated")


func _sync_vault_door() -> void:
	if vault_door == null or not is_instance_valid(vault_door):
		return
	var opened: bool = host.state.ug.ruins_vault_opened
	vault_door.visible = not opened
	var sb := vault_door.get_node_or_null("DoorSolid") as StaticBody3D
	if sb:
		sb.collision_layer = 0 if opened else 1


func _sync_aethron_pedestal() -> void:
	if active_layer != "underground_l5" or layer_root == null:
		return
	var show_ped: bool = host.state.ug.aethron_defeated and not host.state.ug.aethron_core_claimed
	if show_ped and (core_pedestal == null or not is_instance_valid(core_pedestal)):
		core_pedestal = Interactable.new()
		core_pedestal.name = "AethronCorePedestal"
		core_pedestal.kind = "aethron_core"
		core_pedestal.target_id = "ancient_technology_core"
		core_pedestal.range_m = 2.6
		core_pedestal.needs_facing = false
		core_pedestal.prompt = "[E] Claim Ancient Technology Core"
		core_pedestal.position = Vector3(0.0, -200.0, -25.0)
		layer_root.add_child(core_pedestal)
		var lt := OmniLight3D.new()
		lt.position = Vector3(0.0, 1.1, 0.0)
		lt.light_color = Color(1.0, 0.84, 0.36)
		lt.omni_range = 6.0
		lt.light_energy = 2.0
		core_pedestal.add_child(lt)
		var lbl := Label3D.new()
		lbl.text = "ANCIENT TECHNOLOGY CORE\n[E] CLAIM"
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.pixel_size = 0.0085
		lbl.font_size = 28
		lbl.outline_size = 8
		lbl.modulate = Color(1.0, 0.88, 0.42)
		lbl.position = Vector3(0.0, 1.9, 0.0)
		lbl.no_depth_test = true
		core_pedestal.add_child(lbl)
	elif not show_ped and core_pedestal != null and is_instance_valid(core_pedestal):
		core_pedestal.queue_free()
		core_pedestal = null


# --- Layer Switching & Mining Elevator Travel ------------------------------

func travel_to_layer(target_layer: String, custom_pos: Variant = null) -> bool:
	if not on_home():
		return false
	if host.rover_ctl and host.rover_ctl.driving:
		host.hud.show_toast("Exit the Rover before changing underground layers", 2.2)
		return false
	cancel_excavate(false)
	if host.harvest_ctl:
		host.harvest_ctl.cancel_harvest(false)
	host.player.clear_orders()
	if host.player.click_orders:
		host.player.click_orders.cancel()
	if target_layer == "surface":
		host.state.ug.enter_layer("surface")
		var sp: Vector3 = custom_pos if custom_pos is Vector3 else host.state.cave.exit()
		host.state.cave.in_cave = false
		host.state.location = "planet"
		if host.frontier_ctl:
			host.frontier_ctl.ensure_floor_for(sp)
		host.cave_ctl.apply_world()
		apply_world()
		if host.harvest_ctl:
			host.harvest_ctl.apply_world()
		if host.outpost_ctl:
			host.outpost_ctl.sync_all()
		host.player.teleport_to(sp)
		host.last_safe_position = sp
		host.camera_rig.snap_to_target()
		SfxSynthScript.play_tone(self, &"deposit")
		host.hud.show_toast("Returned to Verdant Moon Surface", 2.6)
		host._autosave("layer_surface")
		return true

	# Entering L-1..L-5
	var seed_v: int = host.state.frontier.ensure_seed()
	var res: Dictionary = host.state.ug.enter_layer(target_layer, seed_v)
	if not res.ok:
		return false
	host.state.cave.enter(CaveState.SURFACE_RETURN)
	host.state.location = "planet"
	host.cave_ctl.apply_world()
	apply_world()
	if host.harvest_ctl:
		host.harvest_ctl.apply_world()
	if host.outpost_ctl:
		host.outpost_ctl.sync_all()
	var dest: Vector3 = custom_pos if custom_pos is Vector3 else (res.spawn as Vector3)
	host.player.teleport_to(dest)
	host.last_safe_position = dest
	host.camera_rig.snap_to_target()
	var ldef: Dictionary = host.state.ug.layer_def(target_layer)
	SfxSynthScript.play_tone(self, &"deposit")
	host.hud.show_toast("Entered %s · %s (-%dm)" % [String(ldef.get("short", target_layer)), String(ldef.get("name", target_layer)), int(ldef.get("depth_m", 40))], 3.0)
	host._autosave("layer_" + target_layer)
	return true


# --- Excavation Loop (Timed, Tool-Gated, WASD/Damage Cancel) ---------------

func start_excavate(dw: DestructibleWall) -> bool:
	if dw == null or excavate_action != null or host.mining != null or (host.harvest_ctl and host.harvest_ctl.is_harvesting()):
		return false
	var chk: Dictionary = host.state.ug.check_wall_tool(dw.wall_type, host.state.res4j)
	if not chk.ok:
		host.hud.show_toast(String(chk.reason), 2.5)
		return false
	var dur_ms: float = host.state.ug.wall_excavate_ms(dw.wall_type, host.state.res4j)
	excavate_action = MiningAction.new(dw.target_id, maxf(130.0, dur_ms * 0.52), dur_ms)
	excavate_wall = dw
	host.player.movement_locked = true
	host.player.velocity = Vector3.ZERO
	host.player.visual.set_tool(host.state.res4j.best_tool_id("mining"), "mining")
	host.player.visual.set_override(&"mine")
	return true


func _tick_excavate(delta: float) -> void:
	if excavate_action == null:
		return
	var hurt: bool = host.player.hp < host._last_hp
	var out_of_range := excavate_wall == null or not is_instance_valid(excavate_wall) \
		or excavate_wall.distance_from(host.player.global_position) > excavate_wall.range_m + 0.6
	var moving: bool = (host._move_input().length() > 0.3) or (host.player.click_orders != null and host.player.click_orders.has_move_order)
	if (hurt or out_of_range or moving) and excavate_action.cancel():
		cancel_excavate(true)
		return
	var r := excavate_action.tick(delta)
	if r == MiningAction.Result.HIT and excavate_wall != null and is_instance_valid(excavate_wall):
		var res: Dictionary = host.state.ug.excavate_hit(excavate_wall.target_id, excavate_wall.wall_type, excavate_wall.global_position, host.state.res4j, host.state.bag)
		if res.ok:
			excavate_wall.play_hit_shake()
			ActionJuiceScript.spawn_burst(host, excavate_wall.aim_center(), excavate_wall._accent_color(), 14 if bool(res.destroyed) else 8, 2.8, 0.13, 0.40)
			SfxSynthScript.play_tone(self, &"deposit" if bool(res.destroyed) else &"ore_hit")
			if bool(res.destroyed):
				var yname := String(host._db.item(String(res.yield_item)).get("name", String(res.yield_item)))
				if bool(res.dropped_as_loot):
					if host.harvest_ctl:
						host.harvest_ctl.sync_loot_nodes()
					host.hud.show_toast("Wall breached! Bag full -> +%d %s dropped as Loot pod" % [int(res.yield_count), yname], 2.8)
				else:
					excavate_wall.play_popup("OPEN! +%d %s" % [int(res.added), yname], Color(0.55, 1.0, 0.84))
					host.hud.show_toast("Breached %s (+%d %s)" % [excavate_wall.display_name, int(res.added), yname], 2.2)
				if host.player.click_orders and host.player.click_orders.target == excavate_wall:
					host.player.click_orders.clear_target()
				host._autosave("excavate_break")
			else:
				excavate_wall.play_popup("%d/%d" % [int(res.remaining_hp), excavate_wall.max_hp], Color(1.0, 0.84, 0.44))
		else:
			host.hud.show_toast(String(res.reason), 2.4)
		_sync_walls()
	if excavate_action != null and excavate_action.finished:
		cancel_excavate(false)


func _sync_walls() -> void:
	for wid: String in wall_nodes:
		var dw: DestructibleWall = wall_nodes[wid]
		if not is_instance_valid(dw):
			continue
		var rem: int = host.state.ug.wall_remaining_hp(wid, dw.wall_type)
		var chk: Dictionary = host.state.ug.check_wall_tool(dw.wall_type, host.state.res4j)
		dw.sync_state(rem, bool(chk.ok), String(chk.get("reason", "")))


# --- Per-Frame Tick (Survival, Creatures, Excavation) ----------------------

var suit_air_supply := false


func tick(delta: float) -> void:
	suit_air_supply = false
	var frozen := ModalFreeze.frozen_host(host)   # 4Y Issue M
	if not frozen:
		_elapsed += delta
	if not on_home() or not host.state.ug.is_underground():
		return
	_tick_excavate(delta)
	if not frozen:
		_tick_creatures(delta)

	# Underground survival hazard tick (paused cleanly while modal UI is open!)
	var ppos: Vector3 = host.player.global_position
	var near_shelter := _near_outpost_type("underground_shelter", ppos, 5.8)
	var near_purifier := _near_outpost_type("air_purifier", ppos, 8.8)
	var near_o2 := false
	for vp: Vector3 in host.state.ug.current_spec().get("o2_vents", []):
		if Vector2(ppos.x - vp.x, ppos.z - vp.z).length() <= 3.2:
			near_o2 = true
			break
	var ui_paused: bool = host.phase4j_ui != null and host.phase4j_ui.is_open()
	var space: bool = host.state.habitat.enabled
	var sev: Dictionary = host.state.ug.tick(delta, ppos, near_shelter, near_purifier, near_o2, host.player.diving, host.state.uw, ui_paused or (space and frozen), not space)
	suit_air_supply = bool(sev.get("air_supply", false))
	if int(sev.hazard_dmg) > 0 and not host.player.is_down:
		host.player.take_hit(int(sev.hazard_dmg), ppos, bool(sev.get("hazard_bio", false)))
		host.hud.show_toast(String(sev.warning), 2.5)


func _near_outpost_type(mod_id: String, pos: Vector3, rad: float) -> bool:
	var lid: String = host.state.ug.current_layer
	for sid in host.state.outpost.structures:
		var s: Dictionary = host.state.outpost.structures[sid]
		if String(s.module_id) == mod_id and String(s.get("layer_id", "surface")) == lid:
			if Vector2((s.position as Vector3).x - pos.x, (s.position as Vector3).z - pos.z).length() <= rad:
				return true
	return false


func _tick_creatures(delta: float) -> void:
	var p: Vector3 = host.player.global_position
	var p_ok: bool = not host.player.is_down and not host.dying
	var flash_on: bool = host.state.flashlight_on
	var pl: PlanetState = host.state.planet
	for c: Dictionary in creatures:
		var node: WildlifeBody = c.node
		if not is_instance_valid(node) or not node.is_alive():
			c.state = "dead"
			continue
		c.cd = maxf(0.0, float(c.cd) - delta)
		var pos := node.position
		var dist := Vector2(pos.x - p.x, pos.z - p.z).length()
		var beh := String(c.def.get("movement_behavior", "patrol"))
		var spd := float(c.def.get("speed", 2.0))
		var dmg := int(c.def.get("damage", 1))
		var spr: Sprite3D = c.spr

		if beh in ["forage_flee", "school_flee"]:
			if dist < 4.0:
				c.state = "flee"
				var away := Vector2(pos.x - p.x, pos.z - p.z).normalized()
				pos.x += away.x * spd * 1.3 * delta
				pos.z += away.y * spd * 1.3 * delta
				spr.flip_h = away.x < 0.0
			else:
				c.state = "forage"
				var t := 0.5 + 0.5 * sin(_elapsed * 0.65 + float(c.phase))
				var goal: Vector3 = (c.home as Vector3).lerp(c.anchor as Vector3, t)
				# Phase 4U habitats: clock / weather behaviour for grazers and weavers.
				var hb := HabitatRules4U.decide(String(c.species), HabitatRules4U.context(pl, flash_on, dist))
				if not hb.is_empty():
					c.state = String(hb.state)
					goal = HabitatRules4U.goal_point(hb, c.home, c.anchor, Vector3.INF, p, pos, _elapsed, float(c.phase))
					goal.y = pos.y
				var mv := goal - pos
				if mv.length() > 0.08:
					pos += mv.normalized() * minf(mv.length(), spd * 0.7 * delta)
					spr.flip_h = mv.x < 0.0
		elif beh == "light_averse_hunt" and flash_on and dist < 5.0:
			c.state = "flee"
			var away := Vector2(pos.x - p.x, pos.z - p.z).normalized()
			pos.x += away.x * spd * delta
			pos.z += away.y * spd * delta
			spr.flip_h = away.x < 0.0
		elif p_ok and dmg > 0 and dist < 5.2 and Vector2(pos.x - (c.home as Vector3).x, pos.z - (c.home as Vector3).z).length() < 8.5:
			c.state = "chase"
			var to_p := Vector2(p.x - pos.x, p.z - pos.z)
			if to_p.length() > 1.1:
				var dir := to_p.normalized()
				pos.x += dir.x * spd * delta
				pos.z += dir.y * spd * delta
				spr.flip_h = dir.x < 0.0
			elif float(c.cd) <= 0.0:
				c.state = "attack"
				c.cd = 1.7
				host.player.take_hit(dmg, node.global_position)
		else:
			c.state = "patrol"
			var t2 := 0.5 + 0.5 * sin(_elapsed * 0.55 + float(c.phase))
			var goal2: Vector3 = (c.home as Vector3).lerp(c.anchor as Vector3, t2)
			var hb2 := HabitatRules4U.decide(String(c.species), HabitatRules4U.context(pl, flash_on, dist))
			if not hb2.is_empty():
				c.state = String(hb2.state)
				goal2 = HabitatRules4U.goal_point(hb2, c.home, c.anchor, Vector3.INF, p, pos, _elapsed, float(c.phase))
				goal2.y = pos.y
			var mv2 := goal2 - pos
			if mv2.length() > 0.08:
				pos += mv2.normalized() * minf(mv2.length(), spd * 0.65 * delta)
				spr.flip_h = mv2.x < 0.0
		if SpriteManifest.study_id() == "B":
			var motion := pos - node.position
			var row := CanopyFacing.heading(spr, motion)
			var step := fposmod(float(spr.get_meta("stride", 0.0)) + motion.length(), 1.0)
			spr.set_meta("stride",step)
			var cell := CanopyFacing.frame("turn_"+c.species, int(step*4), row, 4, Vector2i(96,96))
			if cell:
				spr.texture = cell
				spr.flip_h = false
		# Keep inside walkable rooms so creatures never clip into bedrock
		var spec: Dictionary = host.state.ug.current_spec()
		if not CaveGenerator.room_at(spec, pos).is_empty():
			node.position = pos


func water_at(pos: Vector3) -> bool:
	if not host.state.ug.is_underground():
		return false
	return CaveGenerator.water_at(host.state.ug.current_spec(), pos)


# --- Prompts & Interactions ------------------------------------------------

func prompt_for(it: Interactable) -> String:
	if it == null:
		return ""
	if it is DestructibleWall:
		var dw := it as DestructibleWall
		var rem: int = host.state.ug.wall_remaining_hp(dw.target_id, dw.wall_type)
		var chk: Dictionary = host.state.ug.check_wall_tool(dw.wall_type, host.state.res4j)
		if not chk.ok:
			return "%s — %s" % [dw.display_name, String(chk.reason)]
		return "[E / LMB] %s %s (%d/%d)" % [dw.action_verb(), dw.display_name, rem, dw.max_hp]
	match it.kind:
		"ug_descend", "ug_ascend", "ug_shortcut":
			return it.prompt
		"ruins_switch":
			return "Switch already ONLINE" if host.state.ug.ruins_switches.has(it.target_id) else "[E] Activate %s" % it.prompt
		"ruins_machine":
			return "Ancient Conduit ONLINE" if host.state.ug.ruins_machine_repaired else "[E] Repair Ancient Conduit (2 Proto-Tech Fragment)"
		"ruins_log", "ruins_artifact":
			return "[E] Inspect %s" % it.prompt
		"aethron_core":
			return "[E] Claim Ancient Technology Core"
	return ""


func interact(it: Interactable) -> bool:
	if it == null:
		return false
	if it is DestructibleWall:
		start_excavate(it as DestructibleWall)
		return true
	match it.kind:
		"ug_descend", "ug_ascend", "ug_shortcut":
			travel_to_layer(it.target_id)
			return true
		"ruins_switch":
			if host.state.ug.activate_switch(it.target_id):
				SfxSynthScript.play_tone(self, &"lumen_chime")
				_sync_vault_door()
				var msg := "Power Switch ONLINE (%d/2)" % host.state.ug.ruins_switches.size()
				if host.state.ug.ruins_vault_opened:
					msg += " · SEALED VAULT OPENED!"
				host.hud.show_toast(msg, 3.0)
				host._autosave("ruins_switch")
			else:
				host.hud.show_toast("Power Switch already active", 1.8)
			return true
		"ruins_machine":
			var r: Dictionary = host.state.ug.repair_ruins_machine(host.state.bag, host.state.locker)
			if r.ok:
				SfxSynthScript.play_tone(self, &"lumen_chime")
				_sync_vault_door()
				host.hud.show_toast("Ancient Conduit Generator ONLINE!" + (" · SEALED VAULT OPENED!" if bool(r.vault_opened) else " Activate both switches to open Sealed Vault."), 3.2)
				host._autosave("ruins_machine")
			else:
				host.hud.show_toast(String(r.reason), 2.5)
			return true
		"ruins_log", "ruins_artifact":
			host.state.ug.ruins_logs_found[it.target_id] = true
			SfxSynthScript.play_tone(self, &"lumen_chime")
			host.hud.show_toast(String(it.get_meta("lore", "Ancient builder archive decoded.")), 4.2)
			host._autosave("ruins_log")
			return true
		"aethron_core":
			var cr: Dictionary = host.state.ug.claim_aethron_core(host.state.bag, host.state.res4j)
			if cr.ok:
				SfxSynthScript.play_tone(self, &"lumen_chime")
				_sync_aethron_pedestal()
				host.hud.show_toast("Claimed ANCIENT TECHNOLOGY CORE! Return to Surface to expand your outpost.", 4.0)
				host._autosave("aethron_core")
			else:
				host.hud.show_toast(String(cr.reason), 2.6)
			return true
	return false


func debug() -> Dictionary:
	var alive_cr := 0
	for c: Dictionary in creatures:
		if is_instance_valid(c.node) and (c.node as WildlifeBody).is_alive():
			alive_cr += 1
	return {
		"layer": host.state.ug.current_layer,
		"depth_m": int(host.state.ug.layer_def().get("depth_m", 0)),
		"discovered_layers": host.state.ug.discovered_layers.keys(),
		"explored_rooms": host.state.ug.explored_rooms.size(),
		"destroyed_walls": host.state.ug.destroyed_walls.keys(),
		"alive_creatures": alive_cr,
		"in_safe_zone": host.state.ug.in_safe_zone,
		"gas": snappedf(host.state.ug.gas_exposure, 0.1),
		"heat": snappedf(host.state.ug.heat_exposure, 0.1),
		"ug_oxygen": snappedf(host.state.ug.ug_oxygen, 0.1),
		"aethron_defeated": host.state.ug.aethron_defeated,
		"aethron_core_claimed": host.state.ug.aethron_core_claimed,
		"aethron_hp": snappedf(aethron.hp, 0.1) if (aethron != null and is_instance_valid(aethron)) else 0.0,
	}
