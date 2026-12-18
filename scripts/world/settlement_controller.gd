class_name SettlementController
extends Node
## Phase 4O scene side of the four alien settlements (rules: CivilizationState,
## EconomyState, QuestState; data civilization_4o.json).
##   - Builds Level/Settlements at runtime: one Settlement_<id> per settlement with
##     buildings (StaticBody3D box = visual size, world layer 1), props, a gate arch,
##     faction banners and the NPC actors. Stable node names = data ids.
##   - A settlement is active (visible, colliders in physics, NPCs ticking) only on the
##     home planet, above ground, and within ACTIVE_RANGE of the stream point.
##   - Entering a settlement rect discovers it (toast + journal + minimap marker).
##   - NPCs follow CivilizationState.routine() on the planet clock: they WALK between
##     their home / work / social spots, SHELTER in rain, ALERT / DEFEND during a raid
##     alert and RETURN afterwards; TALK while the explorer has their dialogue open.
##   - E on an NPC opens the DialoguePanel (talk, lore, trade, quests).
##   - Alerts: a Hostile explorer inside a settlement, or an active raid whose base is
##     within ALERT_RAID_RANGE, raises CivilizationState.raise_alert (NPCs ALERT/DEFEND).
##   - Ambient: one looping AudioStreamPlayer3D per settlement (ambient_settlement_4o.wav),
##     playing only while that settlement is active.

const ACTIVE_RANGE := 34.0
const NPC_SPEED := 1.5
const ROOT_PATH := "Level/Settlements"
const ART_DIR := "res://assets/sprites/starlit_4o/"
const AMBIENT_PATH := "res://assets/audio/ambient_settlement_4o.wav"
const ALERT_MS := 4000
const ALERT_RAID_RANGE := 70.0

var host   # ForestLanding
var cdb: CivDB
var root: Node3D
var nodes: Dictionary = {}          # settlement id -> Node3D
var npc_nodes: Dictionary = {}      # npc id -> AnimatableBody3D
var npc_runtime: Dictionary = {}    # npc id -> {state, prev, target: Vector3, path: Array}
var talking_to := ""                # npc id with the dialogue open
var active: Dictionary = {}         # settlement id -> bool
var _last_inside := ""
var ambient: Dictionary = {}        # settlement id -> AudioStreamPlayer3D
var _ambient_stream: AudioStream = null
var alert_toasts := 0


func setup(p_host) -> void:
	host = p_host
	cdb = CivDB.load_default()
	root = Node3D.new()
	root.name = "Settlements"
	host.get_node("Level").add_child(root)
	for sid in cdb.settlements():
		_build_settlement(String(sid))
	for nid in cdb.npcs():
		_build_npc(String(nid))
	for sid in nodes:
		_set_active(String(sid), false)


static func looping_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var src := load(path) as AudioStreamWAV
	if src == null:
		return null
	var st := src.duplicate() as AudioStreamWAV
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = int(round(st.get_length() * float(st.mix_rate)))
	return st


func _build_ambient(sid: String, n: Node3D) -> void:
	if _ambient_stream == null:
		_ambient_stream = looping_stream(AMBIENT_PATH)
	if _ambient_stream == null:
		return
	var c: Array = cdb.settlement(sid).center
	var a := AudioStreamPlayer3D.new()
	a.name = "Ambient"
	a.stream = _ambient_stream
	a.position = Vector3(float(c[0]), 2.0, float(c[1]))
	a.unit_size = 10.0
	a.max_distance = ACTIVE_RANGE
	a.volume_db = -8.0
	n.add_child(a)
	ambient[sid] = a


func on_home() -> bool:
	return host.state.planet_id == Phase2BState.HOME


func above_ground() -> bool:
	return not host.state.cave.in_cave and not host.state.ug.is_underground() and not host.state.in_dungeon()


# --- Build ---------------------------------------------------------------------------

static func faction_color(cdb_: CivDB, fid: String) -> Color:
	return Color(String(cdb_.faction(fid).get("color", "#cccccc")))


func _mat(c: Color, emissive := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	return m


func _box_body(parent: Node3D, nm: String, center: Vector3, size: Vector3, col: Color) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = nm
	b.collision_layer = 1
	b.collision_mask = 0
	b.add_to_group("world")
	parent.add_child(b)
	b.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(col)
	mi.mesh = bm
	b.add_child(mi)
	return b


const KIND_STYLE := {
	"root_longhouse": [Color(0.32, 0.24, 0.18), Color(0.25, 0.55, 0.32)],
	"market_canopy": [Color(0.42, 0.3, 0.2), Color(0.55, 0.78, 0.4)],
	"seed_hall": [Color(0.3, 0.26, 0.2), Color(0.3, 0.6, 0.45)],
	"healer_hut": [Color(0.36, 0.3, 0.22), Color(0.5, 0.8, 0.62)],
	"great_forge": [Color(0.3, 0.26, 0.26), Color(0.62, 0.32, 0.18)],
	"stone_hall": [Color(0.38, 0.34, 0.32), Color(0.5, 0.36, 0.26)],
	"ore_store": [Color(0.34, 0.3, 0.3), Color(0.42, 0.34, 0.5)],
	"workshop": [Color(0.32, 0.3, 0.28), Color(0.6, 0.44, 0.22)],
	"stilt_observatory": [Color(0.24, 0.32, 0.4), Color(0.36, 0.62, 0.8)],
	"shell_market": [Color(0.4, 0.38, 0.42), Color(0.52, 0.74, 0.86)],
	"stilt_lodge": [Color(0.26, 0.3, 0.38), Color(0.4, 0.56, 0.74)],
	"pool_dock": [Color(0.3, 0.26, 0.22), Color(0.34, 0.5, 0.62)],
	"scrap_bazaar": [Color(0.3, 0.27, 0.26), Color(0.62, 0.3, 0.24)],
	"salvage_depot": [Color(0.32, 0.3, 0.3), Color(0.5, 0.4, 0.34)],
	"smugglers_den": [Color(0.22, 0.2, 0.22), Color(0.48, 0.22, 0.24)],
	"watch_tower": [Color(0.3, 0.28, 0.28), Color(0.56, 0.28, 0.22)],
}


var _finishes: Dictionary = {}
static var _dome: SphereMesh


## Sprint 13: the shared unit dome (hemisphere, 1 m wide, 0.5 m tall) every settlement roof scales.
static func _dome_cap() -> SphereMesh:
	if _dome == null:
		_dome = SphereMesh.new()
		_dome.radius = 0.5
		_dome.height = 1.0
		_dome.is_hemisphere = true
		_dome.radial_segments = 12
		_dome.rings = 4
	return _dome


func _finish_building(sid: String, mesh: MeshInstance3D, color: Color, roof: bool) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/canopy_town.gdshader")
	mat.set_shader_parameter("paint", color)
	mat.set_shader_parameter("roof", roof)
	_finishes[sid].append(mat)
	mesh.material_override = mat


func _build_settlement(sid: String) -> void:
	var s := cdb.settlement(sid)
	var fcol := faction_color(cdb, String(s.faction))
	var n := Node3D.new()
	n.name = "Settlement_%s" % sid
	root.add_child(n)
	nodes[sid] = n
	_build_ambient(sid, n)
	# Plaza floor tint (visual only; the Frontier floor carries the explorer).
	var r: Array = s.get("plaza_rect", s.rect)   # Nymari: the plaza stops at the glow pool
	var plaza := MeshInstance3D.new()
	plaza.name = "Plaza"
	var pm := PlaneMesh.new()
	pm.size = Vector2(float(r[2]) - 0.6, float(r[3]) - 0.6)
	pm.material = _mat(fcol.darkened(0.72))
	plaza.mesh = pm
	plaza.position = Vector3(float(r[0]) + float(r[2]) * 0.5, 0.012, float(r[1]) + float(r[3]) * 0.5)
	plaza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(plaza)
	_finishes[sid] = []
	if SpriteManifest.study_id() == "B":
		var paving := ShaderMaterial.new()
		paving.shader = preload("res://shaders/canopy_cavern.gdshader")
		paving.set_shader_parameter("stone", Color("523858"))
		paving.set_shader_parameter("vein", fcol.darkened(.35))
		plaza.material_override = paving
	var broot := Node3D.new()
	broot.name = "Buildings"
	n.add_child(broot)
	for b in s.buildings:
		var style: Array = KIND_STYLE.get(String(b.kind), [Color(0.3, 0.3, 0.3), fcol])
		var h := float(b.height)
		var size := Vector3(float(b.size[0]), h * 0.7, float(b.size[1]))
		var body := _box_body(broot, String(b.id), Vector3(float(b.pos[0]), size.y * 0.5, float(b.pos[1])), size, style[0])
		body.set_meta("label", String(b.label))
		# Roof: Sprint 13 habitat-module dome cap in the faction tone (visual only, inside the collider height). One shared
		# unit hemisphere, scaled to the building.
		var roof := MeshInstance3D.new()
		roof.name = "Roof"
		roof.mesh = _dome_cap()
		roof.material_override = _mat(style[1])
		roof.scale = Vector3(size.x + 0.4, h * 0.72, size.z + 0.3)
		roof.position = Vector3(0, size.y * 0.5, 0)
		body.add_child(roof)
		if SpriteManifest.study_id() == "B":
			_finish_building(sid, body.get_node("Mesh"), style[0], false)
			_finish_building(sid, roof, style[1], true)
		# Door + warm window glow on the door side.
		var door := MeshInstance3D.new()
		door.name = "Door"
		var dm := BoxMesh.new()
		dm.size = Vector3(0.7, 1.1, 0.06)
		dm.material = _mat(Color(0.95, 0.72, 0.4), 0.9)
		door.mesh = dm
		var dz: float = float(b.door[1]) - float(b.pos[1])
		door.position = Vector3(float(b.door[0]) - float(b.pos[0]), -size.y * 0.5 + 0.55, (size.z * 0.5 + 0.03) * signf(dz if absf(dz) > 0.01 else 1.0))
		body.add_child(door)
		if SpriteManifest.study_id() == "B":
			_finish_building(sid, door, Color("ffce84"), false)
		var sign_l := Label3D.new()
		sign_l.name = "Sign"
		sign_l.text = String(b.label)
		sign_l.font_size = 26
		sign_l.pixel_size = 0.006
		sign_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign_l.modulate = fcol.lightened(0.3)
		sign_l.outline_size = 6
		sign_l.position = Vector3(0, size.y * 0.5 + h * 0.42, 0)
		body.add_child(sign_l)
	var proot := Node3D.new()
	proot.name = "Props"
	n.add_child(proot)
	var i := 0
	for p in s.props:
		var kind := String(p[0])
		var pos := Vector3(float(p[1]), 0.0, float(p[2]))
		var pn := "%s_%d" % [kind, i]
		i += 1
		if kind.begins_with("banner"):
			var pole := _box_body(proot, pn, pos + Vector3(0, 1.0, 0), Vector3(0.12, 2.0, 0.12), Color(0.25, 0.22, 0.2))
			var flag := MeshInstance3D.new()
			var fm := QuadMesh.new()
			fm.size = Vector2(0.7, 0.9)
			var flm := _mat(fcol, 0.35)
			flm.cull_mode = BaseMaterial3D.CULL_DISABLED
			fm.material = flm
			flag.mesh = fm
			flag.position = Vector3(0.38, 0.45, 0)
			pole.add_child(flag)
		elif kind.ends_with("lantern") or kind.ends_with("lamp") or kind == "brazier":
			var lamp := _box_body(proot, pn, pos + Vector3(0, 0.6, 0), Vector3(0.22, 1.2, 0.22), Color(0.22, 0.2, 0.2))
			var glow := MeshInstance3D.new()
			var gm := SphereMesh.new()
			gm.radius = 0.18
			gm.height = 0.36
			gm.material = _mat(fcol.lightened(0.4) if kind != "brazier" else Color(1.0, 0.55, 0.2), 2.2)
			glow.mesh = gm
			glow.position = Vector3(0, 0.72, 0)
			lamp.add_child(glow)
		else:
			var sz := Vector3(0.7, 0.6, 0.7)
			var col := Color(0.4, 0.32, 0.24)
			match kind:
				"planter": sz = Vector3(1.2, 0.4, 1.2); col = Color(0.26, 0.44, 0.26)
				"anvil": sz = Vector3(0.8, 0.7, 0.45); col = Color(0.3, 0.3, 0.34)
				"ore_cart": sz = Vector3(1.0, 0.7, 0.7); col = Color(0.42, 0.36, 0.5)
				"scrap_pile": sz = Vector3(1.3, 0.6, 1.0); col = Color(0.4, 0.3, 0.28)
				"barrel": sz = Vector3(0.55, 0.8, 0.55); col = Color(0.44, 0.24, 0.2)
				"drying_rack": sz = Vector3(1.4, 1.0, 0.25); col = Color(0.36, 0.42, 0.5)
			_box_body(proot, pn, pos + Vector3(0, sz.y * 0.5, 0), sz, col)
	# Gate arch at the entrance (two posts, walkable gap 2.4 m).
	r = s.rect
	var e: Array = s.entrance
	var ep := Vector3(float(e[0]), 0.0, float(e[1]))
	var along_x := absf(float(e[1]) - float(r[1])) < 1.0 or absf(float(e[1]) - (float(r[1]) + float(r[3]))) < 1.0
	var off := Vector3(1.5, 0, 0) if along_x else Vector3(0, 0, 1.5)
	var groot := Node3D.new()
	groot.name = "Gate"
	n.add_child(groot)
	_box_body(groot, "PostA", ep - off + Vector3(0, 1.2, 0), Vector3(0.3, 2.4, 0.3), fcol.darkened(0.5))
	_box_body(groot, "PostB", ep + off + Vector3(0, 1.2, 0), Vector3(0.3, 2.4, 0.3), fcol.darkened(0.5))
	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(3.3, 0.24, 0.3) if along_x else Vector3(0.3, 0.24, 3.3)
	lm.material = _mat(fcol, 0.25)
	lintel.mesh = lm
	lintel.position = ep + Vector3(0, 2.45, 0)
	groot.add_child(lintel)
	var name_l := Label3D.new()
	name_l.name = "Name"
	name_l.text = String(s.name)
	name_l.font_size = 34
	name_l.pixel_size = 0.007
	name_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_l.modulate = fcol.lightened(0.35)
	name_l.outline_size = 8
	name_l.position = ep + Vector3(0, 2.9, 0)
	groot.add_child(name_l)


func _build_npc(nid: String) -> void:
	var d := cdb.npc(nid)
	var sid := String(d.settlement)
	var parent: Node3D = nodes[sid]
	var holder := parent.get_node_or_null("NPCs") as Node3D
	if holder == null:
		holder = Node3D.new()
		holder.name = "NPCs"
		parent.add_child(holder)
	var body := AnimatableBody3D.new()
	body.name = nid
	body.collision_layer = 1
	body.collision_mask = 0
	body.sync_to_physics = false
	holder.add_child(body)
	var start := CivilizationState.spot_position(d, "home")
	body.position = start
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.5
	cs.shape = cap
	cs.position = Vector3(0, 0.75, 0)
	body.add_child(cs)
	var vis := Node3D.new()
	vis.name = "Visual"
	body.add_child(vis)
	var tex_path := ART_DIR + "%s.png" % String(d.sprite)
	if ResourceLoader.exists(tex_path):
		var sp := Sprite3D.new()
		sp.name = "Sprite"
		var atlas := SpriteManifest.study_texture(String(d.sprite))
		if atlas and atlas.get_size() == Vector2(320, 960):
			sp.texture = atlas
			sp.hframes = 4
			sp.vframes = 8
			sp.frame_coords = Vector2i(0, 4)
		else:
			sp.texture = load(tex_path)
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.pixel_size = 0.0125
		sp.offset = Vector2(0, sp.texture.get_height() * 0.5 / sp.vframes)
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		vis.add_child(sp)
	else:
		var fcol := faction_color(cdb, String(d.faction))
		var torso := MeshInstance3D.new()
		torso.name = "Body"
		var cm := CapsuleMesh.new()
		cm.radius = 0.26
		cm.height = 1.1
		cm.material = _mat(fcol.darkened(0.25))
		torso.mesh = cm
		torso.position = Vector3(0, 0.6, 0)
		vis.add_child(torso)
		var head := MeshInstance3D.new()
		head.name = "Head"
		var hm := SphereMesh.new()
		hm.radius = 0.2
		hm.height = 0.4
		hm.material = _mat(fcol.lightened(0.25), 0.15)
		head.mesh = hm
		head.position = Vector3(0, 1.33, 0)
		vis.add_child(head)
	var tag := Label3D.new()
	tag.name = "NameTag"
	tag.text = String(d.name)
	tag.font_size = 22
	tag.pixel_size = 0.006
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.outline_size = 6
	tag.position = Vector3(0, 1.85, 0)
	body.add_child(tag)
	var it := Interactable.new()
	it.name = "Talk"
	it.kind = "npc_talk"
	it.target_id = nid
	it.prompt = "Talk"
	it.range_m = 2.0
	it.max_height_diff = 1.5
	body.add_child(it)
	it.position = Vector3(0, 0.1, 0)
	npc_nodes[nid] = body
	npc_runtime[nid] = {"state": "IDLE", "prev": "IDLE", "goal": start, "path": [], "spot": "home"}


# --- Activation ------------------------------------------------------------------------

func _set_active(sid: String, on: bool) -> void:
	if bool(active.get(sid, not on)) == on:
		return
	active[sid] = on
	var n: Node3D = nodes[sid]
	n.visible = on
	n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if ambient.has(sid):
		var a: AudioStreamPlayer3D = ambient[sid]
		if on and a.is_inside_tree():
			a.play()
		else:
			a.stop()


func is_active(sid: String) -> bool:
	return bool(active.get(sid, false))


func apply_world() -> void:
	talking_to = ""
	_last_inside = ""
	for nid in npc_nodes:
		var d := cdb.npc(nid)
		var rt: Dictionary = npc_runtime[nid]
		var r := _routine_for(nid)
		rt.state = r.state
		rt.prev = r.state
		rt.spot = r.spot
		rt.goal = CivilizationState.spot_position(d, r.spot)
		rt.path = []
		(npc_nodes[nid] as Node3D).position = rt.goal
	_update_activation()


func _stream_point() -> Vector3:
	if host.has_method("stream_distance") and host.player:
		return host.player.global_position
	return host.player.global_position


func _update_activation() -> void:
	var p := _stream_point()
	var ok := on_home() and above_ground()
	for sid in nodes:
		var c: Array = cdb.settlement(sid).center
		var near := Vector2(p.x - float(c[0]), p.z - float(c[1])).length() < ACTIVE_RANGE
		_set_active(String(sid), ok and near)


# --- Tick --------------------------------------------------------------------------------

func _routine_for(nid: String) -> Dictionary:
	var d := cdb.npc(nid)
	var pl: PlanetState = host.state.planet
	var alert: bool = host.state.civ.alert_ms.has(String(d.settlement))
	return CivilizationState.routine(d, pl.day_fraction(), pl.is_raining(), alert)


func tick(delta: float) -> void:
	_update_activation()
	if not on_home() or not above_ground():
		return
	var p: Vector3 = host.player.global_position
	for sid in _finishes:
		if is_active(sid):
			for mat: ShaderMaterial in _finishes[sid]:
				mat.set_shader_parameter("explorer", p + Vector3.UP * .95)
	var inside := cdb.settlement_at(p.x, p.z)
	if inside != "" and inside != _last_inside:
		if host.state.civ.discover(inside):
			var s := cdb.settlement(inside)
			host.state.quests.poll()
			host._autosave("settlement")
			host.hud.show_toast("Discovered: %s (%s)" % [String(s.name), String(cdb.faction(String(s.faction)).name)], 3.0)
	_last_inside = inside
	_update_alerts(inside)
	for nid in npc_nodes:
		var d := cdb.npc(nid)
		if not is_active(String(d.settlement)):
			continue
		_tick_npc(String(nid), d, delta)
	if SpriteManifest.study_id() == "B":
		_layout_tags()


## Work in viewport coordinates. Reserve roofs and visible building signs first,
## then give the actual dialogue/interaction target first choice of space.
func _layout_tags() -> void:
	var cam: Camera3D = host.player.camera
	if not cam or not cam.is_inside_tree():
		return
	var view := cam.get_viewport().get_visible_rect()
	var scale_px := view.size.y/cam.size
	var blocked: Array[Rect2] = []
	var actors: Array[Node3D] = []
	for sid in nodes:
		if not is_active(sid):
			continue
		for building in nodes[sid].get_node("Buildings").get_children():
			var roof: MeshInstance3D = building.get_node("Roof")
			var bounds := roof.get_aabb()
			var area := Rect2(cam.unproject_position(roof.global_position),Vector2.ZERO)
			for i in 8:
				area = area.expand(cam.unproject_position(roof.to_global(bounds.get_endpoint(i))))
			var sign := building.get_node_or_null("Sign") as Label3D
			if sign and sign.layers != 0:
				area = area.expand(cam.unproject_position(sign.global_position)).grow(14)
			blocked.append(area.grow(3))
	for nid in npc_nodes:
		var actor: Node3D = npc_nodes[nid]
		if not actor.is_visible_in_tree():
			continue
		if nid == talking_to or actor.get_node("Talk") == host.interact_target:
			actors.push_front(actor)
		else:
			actors.append(actor)
	for actor in actors:
		var tag: Label3D = actor.get_node("NameTag")
		var selected: bool = actor.get_node("Talk") == host.interact_target or String(actor.name) == talking_to
		tag.visible = false
		var anchor := cam.unproject_position(tag.global_position)
		if not view.has_point(anchor):
			continue
		tag.no_depth_test = true
		tag.pixel_size = .009 if selected else .0075
		tag.modulate = Color("fff0a6") if selected else Color("c7f5ef")
		var factor := scale_px * tag.pixel_size
		var extent := (ThemeDB.fallback_font.get_string_size(tag.text,HORIZONTAL_ALIGNMENT_LEFT,-1,tag.font_size) + Vector2(16,12))*factor
		for shift: Vector2 in [Vector2.ZERO,Vector2.UP,Vector2(0,-2),Vector2(0,-3),Vector2(0,-4),Vector2(-.68,0),Vector2(.68,0)]:
			var rect := Rect2(anchor - extent*.5 + shift*extent,extent)
			if not view.encloses(rect):
				continue
			if rect.position.y < view.size.y*.14 or rect.end.y > view.size.y*.78:
				continue
			if blocked.any(func(other: Rect2) -> bool: return other.intersects(rect)):
				continue
			tag.offset = shift * extent * Vector2(1,-1) / factor
			tag.visible = true
			blocked.append(rect.grow(2))
			break


## Hostile explorer inside a settlement, or a raid on a base near it -> alert.
func _update_alerts(inside: String) -> void:
	var civ: CivilizationState = host.state.civ
	var anchor: Variant = null
	if host.state.defense.raid_active():
		anchor = host.state.defense.base_anchor()
	for sid in nodes:
		var s := cdb.settlement(String(sid))
		var why := ""
		if String(sid) == inside and civ.tier(String(s.faction)) == "hostile":
			why = "hostile"
		elif anchor != null:
			var c: Array = s.center
			if (anchor as Vector2).distance_to(Vector2(float(c[0]), float(c[1]))) < ALERT_RAID_RANGE:
				why = "raid"
		if why == "":
			continue
		var fresh := not civ.alert_ms.has(String(sid))
		civ.raise_alert(String(sid), ALERT_MS)
		if fresh and is_active(String(sid)):
			alert_toasts += 1
			host.hud.show_toast("%s is on alert (%s)" % [String(s.name), "you are Hostile here" if why == "hostile" else "raid nearby"], 2.5)


func _blocked(a: Vector3, b: Vector3, sid: String) -> bool:
	for bd in cdb.settlement(sid).buildings:
		var r := Rect2(float(bd.pos[0]) - float(bd.size[0]) * 0.5 - 0.35, float(bd.pos[1]) - float(bd.size[1]) * 0.5 - 0.35,
			float(bd.size[0]) + 0.7, float(bd.size[1]) + 0.7)
		for k in 9:
			var q := a.lerp(b, float(k) / 8.0)
			if r.has_point(Vector2(q.x, q.z)):
				return true
	return false


func _face_actor(body: Node3D, direction: Vector3, distance: float) -> void:
	var actor := body.get_node_or_null("Visual/Sprite") as Sprite3D
	if not actor or actor.vframes != 8: return
	var face := PlayerVisual.heading(direction, host.player.camera.global_basis, actor.frame_coords.y)
	var step := fposmod(float(actor.get_meta("stride", 0.0)) + distance, 0.98)
	actor.set_meta("stride", step)
	actor.frame_coords = Vector2i(floori(step * 4 / 0.98) if distance > 0 else 0, face)


func _tick_npc(nid: String, d: Dictionary, delta: float) -> void:
	var body: AnimatableBody3D = npc_nodes[nid]
	var rt: Dictionary = npc_runtime[nid]
	if talking_to == nid:
		rt.state = "TALK"
		var to: Vector3 = host.player.global_position - body.global_position
		to.y = 0.0
		if to.length() > 0.1:
			(body.get_node("Visual") as Node3D).rotation.y = atan2(to.x, to.z)
			_face_actor(body, to, 0.0)
		return
	var r := _routine_for(nid)
	var goal := CivilizationState.spot_position(d, String(r.spot))
	if goal.distance_to(rt.goal) > 0.05:
		rt.goal = goal
		var sid := String(d.settlement)
		var c: Array = cdb.settlement(sid).center
		var plaza := Vector3(float(c[0]), 0.0, float(c[1]))
		rt.path = [plaza, goal] if _blocked(body.position, goal, sid) else [goal]
	var path: Array = rt.path
	if not path.is_empty():
		var tgt: Vector3 = path[0]
		var dv := tgt - body.position
		dv.y = 0.0
		var step := NPC_SPEED * delta
		_face_actor(body, dv, minf(step, dv.length()))
		if dv.length() <= step:
			body.position = Vector3(tgt.x, 0.0, tgt.z)
			path.pop_front()
		else:
			body.position += dv.normalized() * step
			(body.get_node("Visual") as Node3D).rotation.y = atan2(dv.x, dv.z)
		var was := String(rt.prev)
		rt.state = "RETURN" if ["ALERT", "DEFEND", "SHELTER"].has(was) and not ["ALERT", "DEFEND", "SHELTER"].has(String(r.state)) else "WALK"
	else:
		_face_actor(body, Vector3.ZERO, 0.0)
		rt.state = String(r.state)
		rt.prev = String(r.state)
	rt.spot = String(r.spot)


# --- Interaction --------------------------------------------------------------------------

func prompt_for(it: Interactable) -> String:
	if it == null or it.kind != "npc_talk":
		return ""
	var d := cdb.npc(it.target_id)
	var fid := String(d.faction)
	var extra := ""
	var q: QuestState = host.state.quests
	for qid in quests_of(it.target_id):
		var st := q.status(qid)
		if st == QuestState.COMPLETED:
			extra = "  [quest ready to turn in]"
			break
		if st == QuestState.AVAILABLE or q.can_repeat(qid):
			extra = "  [new quest]"
	return "[E] Talk to %s (%s · %s)%s" % [String(d.name), String(cdb.faction(fid).name), host.state.civ.tier_name(fid), extra]


func quests_of(nid: String) -> Array:
	var out: Array = []
	for qid in cdb.quests():
		if String(cdb.quest(qid).giver) == nid:
			out.append(qid)
	return out


func interact(it: Interactable) -> bool:
	if it == null or it.kind != "npc_talk":
		return false
	open_dialogue(it.target_id)
	return true


func open_dialogue(nid: String) -> void:
	talking_to = nid
	var st = host.state
	if st.civ.meet(nid):
		pass
	st.quests.event("talk", nid)
	if host.dialogue_ui:
		host.dialogue_ui.open_npc(nid)


func close_dialogue() -> void:
	talking_to = ""


func npc_state(nid: String) -> String:
	return String(npc_runtime.get(nid, {}).get("state", ""))


func debug() -> Dictionary:
	var states := {}
	var pos := {}
	for nid in npc_runtime:
		states[nid] = String(npc_runtime[nid].state)
		var b: Node3D = npc_nodes[nid]
		pos[nid] = [snappedf(b.global_position.x, 0.01), snappedf(b.global_position.z, 0.01)]
	var act := {}
	var amb := {}
	for sid in nodes:
		act[sid] = is_active(String(sid))
		if ambient.has(sid):
			amb[sid] = (ambient[sid] as AudioStreamPlayer3D).playing
	return {"active": act, "ambient": amb, "alerts": (host.state.civ.alert_ms as Dictionary).keys(), "alert_toasts": alert_toasts, "npc_states": states, "npc_pos": pos, "talking_to": talking_to, "inside": _last_inside,
		"discovered": (host.state.civ.settlements as Dictionary).keys()}
