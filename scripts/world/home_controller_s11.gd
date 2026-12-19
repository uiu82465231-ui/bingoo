class_name HomeControllerS11
extends Node3D
## Sprint 11 "Calm Planet": the walk-in camp home (`ForestLanding.home_ctl`). The nomad camp's little painted dome tent
## (Level/Decor/CampArt/DomeTent, a 0.8 m solid sprite nobody could enter) becomes a real walk-in dome hut in the quiet south-east
## corner of the camp, `CampHomeS11` under Level/ForestCamp (so it hides with the forest on Spore-moon travel):
##   - a ring of Layer-1 wall segments with a 1.1 m door gap facing the campfire / gate, an interior floor disc;
##   - the upper walls, the door lintel and the dome roof hide while the explorer stands inside the footprint (Area3D `Inside`,
##     player layer) and come back on the way out; no scene load, no camera change;
##   - inside: a bedroll ([E]: rest through the existing ShipRest rules + a save), a storage chest ([E]: opens the [I] inventory
##     with the ship locker) and a cook pot ([E]: the existing Campfire Cooking window, galley recipes). No new item ids.
##   - warm interior from brightened albedo colours (unshaded lantern globe); no OmniLight3D / SpotLight3D.
## Placement keeps the camp gate, the trader, the generator, the cache (and the Web QA cache spot (17, 8.85)), the campfire and the
## brood-egg border free; it is far from Beacon A / B, the Frontier road and gate and Kharuun.

const CENTER := Vector3(16.0, 0.0, 11.85)
const R_OUT := 1.5
const R_IN := 1.32
const WALL_H := 2.0
const LOW_H := 0.55                          # the wall band that stays visible while inside
const SEGMENTS := 16
const DOOR_TOWARD := Vector3(15.2, 0.0, 10.0)   # the door faces the free ground between trader and cache
const DOOR_HALF_RAD := 0.42
const KIND_BED := "home_bed_s11"
const KIND_CHEST := "home_chest_s11"
const KIND_POT := "home_pot_s11"

var host                                     # ForestLanding
var root: Node3D
var upper: Node3D
var inside_area: Area3D
var player_inside := false
var enters := 0
var exits := 0
var points: Dictionary = {}                  # kind -> Interactable
var door_angle := 0.0
var last_toast := ""
var saves := 0


func setup(p_host) -> void:
	host = p_host
	name = "HomeCtlS11"
	var camp: Node3D = host.get_node_or_null("Level/ForestCamp") as Node3D
	if camp == null:
		return
	_retire_tent()
	var d := DOOR_TOWARD - CENTER
	door_angle = atan2(d.z, d.x)
	root = Node3D.new()
	root.name = "CampHomeS11"
	camp.add_child(root)
	root.global_position = CENTER
	_build()


static func _mat(c: Color, unshaded := false, priority := 0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.render_priority = priority
	return m


## The painted 0.8 m dome tent gives way to the walk-in hut: hidden, and its footprint collider is switched off.
func _retire_tent() -> void:
	var tent := host.get_node_or_null("Level/Decor/CampArt/DomeTent") as Node3D
	if tent == null:
		return
	tent.visible = false
	tent.set_meta("retired_s11", true)
	for b in tent.find_children("*", "CollisionObject3D", true, false):
		(b as CollisionObject3D).collision_layer = 0
		(b as CollisionObject3D).collision_mask = 0
	var art := host.get_node_or_null("Level/Decor/CampArt") as Node3D
	if art != null:
		for ch in art.get_children():
			if String(ch.name).begins_with("ContactShadow") and (ch as Node3D).global_position.distance_to(tent.global_position) < 0.2:
				(ch as Node3D).visible = false


func _in_door(a: float) -> bool:
	return absf(angle_difference(a, door_angle)) < DOOR_HALF_RAD


func _build() -> void:
	var wall_mat := _mat(Color(0.74, 0.56, 0.38))
	var band_mat := _mat(Color(0.45, 0.3, 0.19))
	var roof_mat := _mat(Color(0.88, 0.74, 0.5))         # parchment canvas dome
	var floor_mat := _mat(Color(1.15, 0.92, 0.62), true, -1)   # warm rug: brightened albedo instead of a light
	var lamp_mat := _mat(Color(1.4, 1.05, 0.55), true)
	upper = Node3D.new()
	upper.name = "Upper"
	root.add_child(upper)
	var walls := StaticBody3D.new()
	walls.name = "Walls"
	walls.collision_layer = 1
	walls.collision_mask = 0
	walls.add_to_group("world")
	root.add_child(walls)
	var r_mid := (R_OUT + R_IN) * 0.5
	var seg_len := 2.0 * R_OUT * sin(PI / float(SEGMENTS)) * 1.06
	var thick := R_OUT - R_IN
	for i in SEGMENTS:
		var a := TAU * (float(i) + 0.5) / float(SEGMENTS)
		if _in_door(a):
			continue
		var pos := Vector3(cos(a) * r_mid, 0.0, sin(a) * r_mid)
		var basis := Basis(Vector3.UP, -a + PI * 0.5)
		var cs := CollisionShape3D.new()
		cs.name = "Seg%d" % i
		var bs := BoxShape3D.new()
		bs.size = Vector3(seg_len, WALL_H, thick + 0.06)
		cs.shape = bs
		cs.transform = Transform3D(basis, pos + Vector3(0.0, WALL_H * 0.5, 0.0))
		walls.add_child(cs)
		var low := MeshInstance3D.new()
		low.name = "WallLow%d" % i
		var lm := BoxMesh.new()
		lm.size = Vector3(seg_len, LOW_H, thick)
		low.mesh = lm
		low.material_override = band_mat
		low.transform = Transform3D(basis, pos + Vector3(0.0, LOW_H * 0.5, 0.0))
		root.add_child(low)
		var up := MeshInstance3D.new()
		up.name = "WallUp%d" % i
		var um := BoxMesh.new()
		um.size = Vector3(seg_len, WALL_H - LOW_H, thick)
		up.mesh = um
		up.material_override = wall_mat
		up.transform = Transform3D(basis, pos + Vector3(0.0, LOW_H + (WALL_H - LOW_H) * 0.5, 0.0))
		upper.add_child(up)
	# door lintel over the gap
	var dpos := Vector3(cos(door_angle) * r_mid, 0.0, sin(door_angle) * r_mid)
	var lintel := MeshInstance3D.new()
	lintel.name = "DoorLintel"
	var lim := BoxMesh.new()
	lim.size = Vector3(1.3, 0.25, thick + 0.04)
	lintel.mesh = lim
	lintel.material_override = band_mat
	lintel.transform = Transform3D(Basis(Vector3.UP, -door_angle + PI * 0.5), dpos + Vector3(0.0, WALL_H - 0.12, 0.0))
	upper.add_child(lintel)
	# dome roof
	var roof := MeshInstance3D.new()
	roof.name = "Roof"
	var sm := SphereMesh.new()
	sm.radius = R_OUT + 0.08
	sm.height = 1.5
	sm.is_hemisphere = true
	sm.radial_segments = 16
	sm.rings = 4
	roof.mesh = sm
	roof.material_override = roof_mat
	roof.position = Vector3(0.0, WALL_H - 0.02, 0.0)
	upper.add_child(roof)
	var cap := MeshInstance3D.new()
	cap.name = "RoofLamp"
	var cm := SphereMesh.new()
	cm.radius = 0.16
	cm.height = 0.32
	cap.mesh = cm
	cap.material_override = lamp_mat
	cap.position = Vector3(0.0, WALL_H + 0.78, 0.0)
	upper.add_child(cap)
	# interior floor (flat, never an occluder)
	var fl := MeshInstance3D.new()
	fl.name = "FloorRug"
	var fm := CylinderMesh.new()
	fm.top_radius = R_IN - 0.02
	fm.bottom_radius = R_IN - 0.02
	fm.height = 0.03
	fm.radial_segments = 20
	fl.mesh = fm
	fl.material_override = floor_mat
	fl.position = Vector3(0.0, 0.03, 0.0)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fl)
	# inside detection: the player layer inside the footprint
	inside_area = Area3D.new()
	inside_area.name = "Inside"
	inside_area.collision_layer = 0
	inside_area.collision_mask = 2
	inside_area.monitorable = false
	var acs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = R_IN - 0.05
	cyl.height = 2.2
	acs.shape = cyl
	acs.position = Vector3(0.0, 1.1, 0.0)
	inside_area.add_child(acs)
	root.add_child(inside_area)
	inside_area.body_entered.connect(_on_body_entered)
	inside_area.body_exited.connect(_on_body_exited)
	# furniture (low, walk-through) + their E points
	_furniture(KIND_BED, "Bedroll", Vector3(0.35, 0.0, 0.62), Vector3(1.1, 0.14, 0.55), Color(0.55, 0.78, 0.62), "Rest on the bedroll (heal, save)")
	_furniture(KIND_CHEST, "Chest", Vector3(0.82, 0.0, -0.22), Vector3(0.6, 0.5, 0.42), Color(0.72, 0.5, 0.3), "Open your storage (bag + ship locker)")
	_furniture(KIND_POT, "CookPot", Vector3(-0.62, 0.0, 0.55), Vector3(0.45, 0.42, 0.45), Color(0.38, 0.36, 0.42), "Cook at the hearth pot")


func _furniture(kind: String, nm: String, local: Vector3, size: Vector3, col: Color, prompt: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(col)
	mi.position = local + Vector3(0.0, size.y * 0.5, 0.0)
	root.add_child(mi)
	var it := Interactable.new()
	it.name = "Use%s" % nm
	it.kind = kind
	it.target_id = kind
	it.prompt = prompt
	it.range_m = 1.0
	it.max_height_diff = 1.0
	root.add_child(it)
	it.position = local
	points[kind] = it


func _on_body_entered(b: Node3D) -> void:
	if host != null and b == host.player:
		_set_inside(true)


func _on_body_exited(b: Node3D) -> void:
	if host != null and b == host.player:
		_set_inside(false)


func _set_inside(on: bool) -> void:
	if on == player_inside:
		return
	player_inside = on
	if on:
		enters += 1
	else:
		exits += 1
		if host.ship_rest != null and host.ship_rest.resting and host.state.location != "ship":
			host.ship_rest.cancel("Rest ended: you left the home")
	if upper != null:
		upper.visible = not on


## Safety net (teleports, loads, travel): the Area3D signals drive the state; this only corrects a missed exit / entry.
func tick(_delta: float) -> void:
	if root == null or host.player == null:
		return
	var p: Vector3 = host.player.global_position
	var d := Vector2(p.x - CENTER.x, p.z - CENTER.z).length()
	var want: bool = d < R_IN - 0.05 and absf(p.y - CENTER.y) < 2.0 and host.state.planet_id == Phase2BState.HOME \
		and not host.state.ug.is_underground() and not host.state.cave.in_cave
	if want != player_inside and (d > R_OUT + 0.3 or d < R_IN - 0.3 or not want):
		_set_inside(want)


func owns(it: Interactable) -> bool:
	return it != null and it.kind in [KIND_BED, KIND_CHEST, KIND_POT]


func prompt_for(it: Interactable) -> String:
	if not owns(it):
		return ""
	match it.kind:
		KIND_BED:
			if host.ship_rest.resting:
				return "Resting at home: +1 HP every %ds · [E] or moving stops" % int(host.ship_rest.seconds_per_hp())
			if host.state.habitat.enabled and host.state.habitat.repaired:
				return "[E] Habitat refuge · rest, save and set recovery point"
			return "[E] Rest on the bedroll (heal + save)"
		KIND_CHEST:
			return "[E] Open your storage (bag + ship locker)"
		_:
			return "[E] Cook at the hearth pot"


func interact(it: Interactable) -> bool:
	if not owns(it):
		return false
	match it.kind:
		KIND_BED:
			_bed()
		KIND_CHEST:
			if host.phase4j_ui != null:
				host.phase4j_ui.open_panel("inventory")
		_:
			if host.farm_ctl != null and host.farm_ctl.panel != null:
				host.farm_ctl.panel.open("galley")
	return true


func _bed() -> void:
	var sr = host.ship_rest
	if sr.resting:
		sr.cancel()
		_toast("You get up from the bedroll", 1.6)
		return
	saves += 1
	if host.state.habitat.enabled and host.state.habitat.repaired:
		host.state.habitat.recovery_bound = true
	host._request_save("manual")   # the same save as [K] (locks, Web storage, conflict rules)
	if sr.start():
		_toast("Resting at home: stay still, +1 HP every %ds · game saved" % int(sr.seconds_per_hp()), 2.6)
	else:
		_toast("Game saved at home%s" % ("" if sr.last_refusal == "" else " · " + sr.last_refusal), 2.4)


func _toast(t: String, secs: float) -> void:
	last_toast = t
	if host.hud != null:
		host.hud.show_toast(t, secs)


func debug() -> Dictionary:
	return {"inside": player_inside, "enters": enters, "exits": exits, "upper_visible": upper.visible if upper != null else true,
		"center": [CENTER.x, CENTER.z]}
