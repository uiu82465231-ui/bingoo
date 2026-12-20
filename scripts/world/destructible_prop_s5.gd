class_name DestructiblePropS5
extends Interactable
## Sprint 5 3D world object on a Frontier chunk: a stylized tree / bush / rock / boulder / ore outcrop (WorldMeshBuilderS5 meshes,
## never a flat sprite) that E / LMB chops or mines. Rules live in DestructibleWorldS5 (`state.dest5`, key = target_id
## "cx:cz:idx"); HarvestController drives the swing. Children: `Model` (yaw + scale; Trunk / Canopy or Rock MeshInstance3D),
## `PropSolid` (Layer-1 StaticBody3D, removed from physics when felled), `Stump` / `Rubble` (shown after the fall).
## The occlusion fade (OcclusionFadeController) picks the tall meshes up by itself; the collider never fades.

const KIND := "destructible_s5"

var s5_kind := ""
var prop_class := ""          # tree | bush | rock | ore
var display_name := ""
## HarvestController / SFX compatibility with HarvestNode (impact sound, tool visual).
var item_id := ""
var node_type := ""
var required_tool := "cutting"
var solid := true
var felled := false
var stump_visible := false
var model: Node3D
var trunk_mi: MeshInstance3D
var canopy_mi: MeshInstance3D
var body: StaticBody3D
var col: CollisionShape3D
var stump_mi: MeshInstance3D
var _shake_t := 0.0
var _fall_t := 0.0
var _yaw := 0.0
var _scale := 1.0


## Build before add_child. `key` = DestructibleWorldS5 key; `p_solid` false leaves the prop walk-through (road corridor).
func setup_prop(key: String, p_kind: String, yaw: float, scl: float, p_solid := true) -> void:
	target_id = key
	kind = KIND
	s5_kind = p_kind
	prop_class = DestructibleWorldS5.prop_class(p_kind)
	display_name = String(DestructibleWorldS5.def(p_kind).get("name", p_kind.capitalize()))
	item_id = DestructibleWorldS5.primary_item(p_kind)
	node_type = {"tree": "tree", "bush": "flora", "rock": "rock", "ore": "vein"}.get(prop_class, "rock")
	required_tool = "cutting" if prop_class == "tree" else ("harvester" if prop_class == "bush" else "mining")
	solid = p_solid
	_yaw = yaw
	_scale = scl
	needs_facing = false
	range_m = 2.5 if prop_class in ["tree", "rock", "ore"] else 1.9
	max_height_diff = 1.4
	_build()


func _ready() -> void:
	super()
	kind = KIND
	set_process(_fall_t > 0.0 or _shake_t > 0.0)   # only while a hit shake / fall plays (a stream window holds hundreds)


func _build() -> void:
	model = Node3D.new()
	model.name = "Model"
	model.rotation.y = _yaw
	model.scale = Vector3.ONE * _scale
	add_child(model)
	if prop_class == "tree":
		var parts := WorldMeshBuilderS5.tree_parts(s5_kind)
		trunk_mi = MeshInstance3D.new()
		trunk_mi.name = "Trunk"
		trunk_mi.mesh = parts.trunk
		model.add_child(trunk_mi)
		canopy_mi = MeshInstance3D.new()
		canopy_mi.name = "Canopy"
		canopy_mi.mesh = parts.canopy
		model.add_child(canopy_mi)
	else:
		trunk_mi = MeshInstance3D.new()
		trunk_mi.name = "Bush" if prop_class == "bush" else "Rock"
		trunk_mi.mesh = WorldMeshBuilderS5.mesh(s5_kind)
		if prop_class == "bush":
			trunk_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(trunk_mi)
	for mi in [trunk_mi, canopy_mi]:
		if mi != null:
			(mi as MeshInstance3D).visibility_range_end = 80.0
	var d := DestructibleWorldS5.def(s5_kind)
	var r := float(d.get("solid_r", 0.0)) * _scale
	if r > 0.05:
		body = StaticBody3D.new()
		body.name = "PropSolid"
		body.collision_layer = 1 if solid else 0
		body.collision_mask = 0
		body.add_to_group("world")
		if s5_kind in ["rock_outcrop", "boulder", "ore_cyan", "ore_violet", "crystal"]:
			body.add_to_group("climbable")   # Sprint 6 freeform climbing
		col = CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = r
		cyl.height = float(d.get("solid_h", 1.0)) * _scale
		col.shape = cyl
		col.position = Vector3(0.0, cyl.height * 0.5, 0.0)
		col.disabled = not solid
		body.add_child(col)
		add_child(body)


## Show the intact model, or the stump / rubble left after the fall. `animate` plays the fall (a live hit, not a load).
func show_state(is_cleared: bool, has_stump: bool, animate := false) -> void:
	felled = is_cleared
	stump_visible = is_cleared and has_stump
	if body != null:
		var on := solid and not is_cleared
		body.collision_layer = 1 if on else 0
		if col != null:
			col.disabled = not on
	if is_cleared and animate and model.visible:
		_fall_t = 0.45
		set_process(true)
	elif _fall_t <= 0.0:
		model.visible = not is_cleared
		model.scale = Vector3.ONE * _scale
		model.rotation = Vector3(0.0, _yaw, 0.0)
	_sync_leftover(is_cleared, has_stump)
	enabled = not is_cleared or has_stump
	if not is_cleared:
		prompt = "%s %s" % [action_verb(), display_name]
	elif has_stump:
		prompt = "Clear stump"
	else:
		prompt = display_name


func _sync_leftover(is_cleared: bool, has_stump: bool) -> void:
	var want := ""
	if is_cleared:
		if prop_class == "tree":
			want = "stump" if has_stump else ""
		elif prop_class in ["rock", "ore"]:
			want = "rubble"
	if want == "":
		if stump_mi != null:
			stump_mi.visible = false
		return
	if stump_mi == null or String(stump_mi.get_meta("leftover", "")) != want:
		if stump_mi != null:
			stump_mi.queue_free()
		stump_mi = MeshInstance3D.new()
		stump_mi.name = "Stump" if want == "stump" else "Rubble"
		stump_mi.mesh = WorldMeshBuilderS5.mesh(want)
		stump_mi.set_meta("leftover", want)
		stump_mi.rotation.y = _yaw
		stump_mi.scale = Vector3.ONE * _scale
		stump_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(stump_mi)
	stump_mi.visible = true


func action_verb() -> String:
	match prop_class:
		"tree":
			return "Chop"
		"bush":
			return "Cut"
		_:
			return "Mine"


func aim_center() -> Vector3:
	return global_position + Vector3.UP * (1.05 if prop_class == "tree" else 0.55)


func play_hit_shake() -> void:
	_shake_t = 0.24
	set_process(true)


func _process(delta: float) -> void:
	if model == null or (_fall_t <= 0.0 and _shake_t <= 0.0):
		set_process(false)
		return
	if _fall_t > 0.0:
		_fall_t = maxf(0.0, _fall_t - delta)
		var t := 1.0 - _fall_t / 0.45
		if prop_class == "tree":
			model.rotation = Vector3(t * 1.35, _yaw, 0.0)
			model.scale = Vector3.ONE * _scale * (1.0 - 0.35 * t)
		else:
			model.scale = Vector3(1.0 + 0.2 * t, 1.0 - 0.9 * t, 1.0 + 0.2 * t) * _scale
		if _fall_t <= 0.0:
			model.visible = not felled
			model.rotation = Vector3(0.0, _yaw, 0.0)
			model.scale = Vector3.ONE * _scale
		return
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)
		var amp := 0.07 * (_shake_t / 0.24)
		model.position = Vector3(sin(_shake_t * 60.0) * amp, 0.0, cos(_shake_t * 47.0) * amp * 0.5)
		if _shake_t <= 0.0:
			model.position = Vector3.ZERO


## Height of the intact model's top (m, world scale) for tests / the occlusion audit.
func model_height() -> float:
	var top := 0.0
	for mi in [trunk_mi, canopy_mi]:
		if mi != null:
			var ab: AABB = (mi as MeshInstance3D).get_aabb()
			top = maxf(top, ab.end.y)
	return top * _scale


## Non-destructible Sprint 5 scenery (mushroom ring, terraced hill ridge, stone cave arch) with its Layer-1 colliders.
static func build_decor(p_kind: String, yaw: float, scl: float) -> Node3D:
	var root := Node3D.new()
	root.rotation.y = yaw
	root.scale = Vector3.ONE * scl
	var mi := MeshInstance3D.new()
	mi.mesh = WorldMeshBuilderS5.mesh(p_kind)
	mi.visibility_range_end = 90.0
	match p_kind:
		"hill_ridge":
			mi.name = "HillRidge"
			var hb := StaticBody3D.new()
			hb.name = "HillSolid"
			hb.collision_layer = 1
			hb.collision_mask = 0
			hb.add_to_group("world")
			hb.add_to_group("climbable")
			var hc := CollisionShape3D.new()
			hc.shape = WorldMeshBuilderS5.convex_shape(p_kind)
			hb.add_child(hc)
			root.add_child(hb)
		"arch_stone":
			mi.name = "StoneArch"
			for sx in [-1.6, 1.6]:
				var pb := StaticBody3D.new()
				pb.name = "ArchPillar"
				pb.collision_layer = 1
				pb.collision_mask = 0
				pb.add_to_group("world")
				pb.add_to_group("climbable")
				var pc := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.5
				cyl.height = 2.6
				pc.shape = cyl
				pc.position = Vector3(float(sx), 1.3, 0.0)
				pb.add_child(pc)
				root.add_child(pb)
		"cave_hill":
			# Sprint 6: a natural cave in a rock hill (the 3D cave mouth); E at its mouth climbs down to L-1 (DigControllerS6).
			mi.name = "CaveHill"
			mi.mesh = WorldMeshBuilderS5.mesh("cave_mouth")
			var cb := StaticBody3D.new()
			cb.name = "CaveHillSolid"
			cb.collision_layer = 1
			cb.collision_mask = 0
			cb.add_to_group("world")
			cb.add_to_group("climbable")
			for box in [[Vector3(-1.55, 1.2, -0.35), Vector3(1.1, 2.4, 1.3)], [Vector3(1.55, 1.2, -0.35), Vector3(1.1, 2.4, 1.3)],
					[Vector3(0.0, 1.5, -3.9), Vector3(4.4, 3.0, 2.0)], [Vector3(-2.05, 1.5, -1.9), Vector3(1.9, 3.0, 2.0)],
					[Vector3(2.05, 1.5, -1.9), Vector3(1.9, 3.0, 2.0)], [Vector3(0.0, 2.75, -0.6), Vector3(3.2, 0.7, 1.0)]]:
				var bc := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = box[1]
				bc.shape = bs
				bc.position = box[0]
				cb.add_child(bc)
			root.add_child(cb)
			var it := Interactable.new()
			it.name = "EnterCave"
			it.kind = "cave_hill_s6"
			it.prompt = "Enter the cave"
			it.range_m = 2.4
			it.needs_facing = false
			it.position = Vector3(0.0, 0.0, 0.7)
			root.add_child(it)
		_:
			mi.name = "MushroomRing"
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root
