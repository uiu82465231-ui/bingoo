class_name SpaceshipController
extends Node3D
## Phase 4P P8 3D scene representation of Modular Spaceship Expansion Rooms,
## External Aerospace Components & Shipyard Terminal.
##
## Attaches cleanly beside Level/Ship without moving or obstructing ANY existing
## Ship Hub station (Cargo Locker, Clone Bay, Incubator, Pet Pad, Workbench, Star Map).
## Renders cutaway walkable 3D ship modules (floor colliders, low cutaway walls,
## warm amber/mint interior lights) and external thrusters/antennas/hull armor.

var host
var _room_nodes: Dictionary = {}
var _comp_nodes: Dictionary = {}
var _terminal_node: Node3D = null
var _capsule_node: Node3D = null       # Phase 4R R7: 3-chamber glowing Guardian Energy Capsule inside Ship!
var _capsule_state_vis := ""
var _rev := -1

## Origin of the modular expansion drydock wing immediately northwest of Ship Hub
## (leaving the existing ship hull, boarding ramp, rover bay and yard paths 100% clear).
const DOCK_ORIGIN := Vector3(-6.2, 0.0, -5.8)
const CELL_W := 3.2
const CELL_D := 3.2

const ROLE_COLORS := {
	"bio_lab": Color(0.24, 0.88, 0.72),
	"research": Color(0.68, 0.48, 0.98),
	"cargo": Color(0.56, 0.66, 0.84),
	"power": Color(1.0, 0.74, 0.28),
	"companion": Color(0.36, 0.96, 0.76),
	"life_support": Color(0.30, 0.86, 0.96),
	"engine": Color(1.0, 0.46, 0.24),
	"navigation": Color(0.42, 0.90, 1.0),
	"airlock": Color(0.76, 0.82, 0.92),
}


func setup(p_host) -> void:
	host = p_host
	name = "SpaceshipCtl"
	_spawn_terminal()
	sync_all()


func ship() -> SpaceshipState:
	return host.state.ship if host != null and host.state != null else null


func _mat(col: Color, emissive := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = 0.65
	m.metallic = 0.32
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emissive
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _spawn_terminal() -> void:
	if _terminal_node != null:
		return
	var root := Node3D.new()
	root.name = "ShipyardTerminal"
	# Placed right beside the ship boarding deck without blocking the ramp or stations.
	root.position = Vector3(-3.8, 0.0, -0.8)
	var hull_m := _mat(Color(0.18, 0.24, 0.36))
	var screen_m := _mat(Color(0.35, 0.94, 1.0), 1.1)
	var trim_m := _mat(Color(1.0, 0.76, 0.32), 0.5)
	_box(root, Vector3(0.9, 1.1, 0.6), Vector3(0, 0.55, 0), hull_m)
	_box(root, Vector3(0.72, 0.45, 0.08), Vector3(0, 0.92, 0.29), screen_m)
	_box(root, Vector3(0.96, 0.08, 0.66), Vector3(0, 1.14, 0), trim_m)
	var it := Interactable.new()
	it.name = "ShipyardTerminalInteract"
	it.kind = "shipyard_terminal"
	it.target_id = "shipyard_main"
	it.prompt = "[E] Shipyard Terminal — Modular Ship & Departure Readiness"
	var sh := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.6
	sh.shape = sph
	it.add_child(sh)
	root.add_child(it)
	add_child(root)
	_terminal_node = root


func _build_room_node(rid: String) -> Node3D:
	var rd: Dictionary = ship().room_defs.get(rid, {})
	var sl: Array = rd.get("slot", [0, 0])
	var role := String(rd.get("role", "cargo"))
	var accent: Color = ROLE_COLORS.get(role, Color(0.4, 0.9, 1.0))
	var root := Node3D.new()
	root.name = "ShipRoom_" + rid
	root.position = DOCK_ORIGIN + Vector3(float(sl[0]) * CELL_W, 0.0, float(sl[1]) * CELL_D)

	var floor_m := _mat(Color(0.15, 0.19, 0.28))
	var wall_m := _mat(Color(0.24, 0.28, 0.38))
	var acc_m := _mat(accent, 0.85)
	# Walkable cutaway ship deck floor + collider on layer 1
	_box(root, Vector3(CELL_W - 0.12, 0.22, CELL_D - 0.12), Vector3(0, 0.11, 0), floor_m)
	_box(root, Vector3(CELL_W - 0.10, 0.05, CELL_D - 0.10), Vector3(0, 0.23, 0), acc_m)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(CELL_W - 0.12, 0.22, CELL_D - 0.12)
	cs.shape = bsh
	cs.position = Vector3(0, 0.11, 0)
	sb.add_child(cs)
	root.add_child(sb)
	# Cutaway perimeter bulkheads (north & corner ribs so player can walk in and see full interior!)
	_box(root, Vector3(CELL_W - 0.16, 1.25, 0.18), Vector3(0, 0.74, -(CELL_D * 0.5 - 0.14)), wall_m)
	_box(root, Vector3(0.22, 1.35, 0.22), Vector3(-(CELL_W * 0.5 - 0.16), 0.78, CELL_D * 0.5 - 0.16), wall_m)
	_box(root, Vector3(0.22, 1.35, 0.22), Vector3(CELL_W * 0.5 - 0.16, 0.78, CELL_D * 0.5 - 0.16), wall_m)
	# Central station console unique to room role
	_box(root, Vector3(0.95, 0.78, 0.65), Vector3(0, 0.62, -0.55), wall_m)
	_box(root, Vector3(0.75, 0.28, 0.12), Vector3(0, 0.88, -0.20), acc_m)
	add_child(root)
	return root


func _build_comp_node(cid: String) -> Node3D:
	var root := Node3D.new()
	root.name = "ShipComp_" + cid
	var hull_m := _mat(Color(0.32, 0.38, 0.48))
	var glow_m := _mat(Color(1.0, 0.62, 0.24), 1.3)
	var cyan_m := _mat(Color(0.38, 0.94, 1.0), 1.0)
	match cid:
		"main_thrusters", "maneuvering_thrusters":
			var z_off := 3.2 * 2.5 if cid == "main_thrusters" else 3.2 * 1.8
			root.position = DOCK_ORIGIN + Vector3(0.0, 0.65, z_off)
			_box(root, Vector3(0.85, 0.85, 1.1), Vector3(-0.7, 0, 0), hull_m)
			_box(root, Vector3(0.85, 0.85, 1.1), Vector3(0.7, 0, 0), hull_m)
			_box(root, Vector3(0.55, 0.55, 0.35), Vector3(-0.7, 0, 0.62), glow_m)
			_box(root, Vector3(0.55, 0.55, 0.35), Vector3(0.7, 0, 0.62), glow_m)
		"sensor_array", "comm_antenna":
			root.position = DOCK_ORIGIN + Vector3(CELL_W * (1.2 if cid == "sensor_array" else -1.2), 1.5, 0.0)
			_box(root, Vector3(0.18, 1.8, 0.18), Vector3(0, 0.9, 0), hull_m)
			_box(root, Vector3(0.9, 0.18, 0.9), Vector3(0, 1.85, 0), cyan_m)
		"fuel_tank":
			root.position = DOCK_ORIGIN + Vector3(-CELL_W * 1.45, 0.7, CELL_D * 1.8)
			_box(root, Vector3(1.1, 1.1, 2.2), Vector3.ZERO, _mat(Color(0.24, 0.68, 0.88), 0.45))
		"cooling_radiator":
			root.position = DOCK_ORIGIN + Vector3(CELL_W * 1.45, 0.9, CELL_D * 1.0)
			for i in 3:
				_box(root, Vector3(1.2, 0.12, 0.55), Vector3(0, i * 0.35, 0), glow_m)
		_:
			# Hull panels, reinforced hull, landing gear, docking port -> perimeter structural ribs.
			var idx := ship().comp_defs.keys().find(cid)
			root.position = DOCK_ORIGIN + Vector3(-4.2 + float(idx % 5) * 2.1, 0.3, -2.1)
			_box(root, Vector3(1.6, 0.45, 0.35), Vector3.ZERO, hull_m)
			_box(root, Vector3(1.4, 0.1, 0.38), Vector3(0, 0.18, 0), cyan_m)
	add_child(root)
	return root


func sync_all() -> void:
	var sp := ship()
	if sp == null:
		return
	var show_home: bool = host.state.planet_id == Phase2BState.HOME and not host.state.in_dungeon() \
		and (host.state.ug == null or host.state.ug.current_layer == "surface")
	visible = show_home
	_sync_energy_capsule()
	if _rev == sp.rev:
		return
	_rev = sp.rev
	for rid in _room_nodes.keys():
		if not sp.has_room(String(rid)):
			if is_instance_valid(_room_nodes[rid]):
				(_room_nodes[rid] as Node).queue_free()
			_room_nodes.erase(rid)
	for rid in sp.rooms_built:
		if bool(sp.room_defs.get(rid, {}).get("builtin", false)):
			continue
		if not _room_nodes.has(rid):
			_room_nodes[rid] = _build_room_node(String(rid))
	for cid in _comp_nodes.keys():
		if not sp.has_component(String(cid)):
			if is_instance_valid(_comp_nodes[cid]):
				(_comp_nodes[cid] as Node).queue_free()
			_comp_nodes.erase(cid)
	for cid in sp.components_built:
		if not _comp_nodes.has(cid):
			_comp_nodes[cid] = _build_comp_node(String(cid))


func apply_world() -> void:
	_rev = -1
	_capsule_state_vis = ""
	sync_all()


## Phase 4R R7: Renders the tri-chamber Guardian Energy Capsule (Brood magenta, Crystal violet, Abyssal cyan)
## inside the landed Ship bay matching the owner's concept art!
func _sync_energy_capsule() -> void:
	var g4r: GuardianProgression4R = host.state.guardian4r if host != null and host.state != null else null
	var st := g4r.capsule_state if g4r != null else "locked"
	if st == _capsule_state_vis:
		return
	_capsule_state_vis = st
	if _capsule_node != null and is_instance_valid(_capsule_node):
		_capsule_node.queue_free()
		_capsule_node = null
	if st == "locked":
		return
	var root := Node3D.new()
	root.name = "GuardianEnergyCapsule3D"
	# Positioned prominently inside Ship Hub on the main deck (y=0.45) between Ramp and CargoLocker
	root.position = Vector3(0.75, 0.45, 14.15)
	var frame_m := _mat(Color(0.24, 0.28, 0.38))
	_box(root, Vector3(2.15, 0.22, 0.80), Vector3(0.0, 0.11, 0.0), frame_m)
	_box(root, Vector3(2.15, 0.18, 0.80), Vector3(0.0, 1.72, 0.0), frame_m)
	var cols := [Color(0.96, 0.28, 0.68), Color(0.68, 0.42, 1.0), Color(0.24, 0.92, 1.0)]
	var glow_strength := 2.2 if st == "active" else (1.1 if st == "installed" else 0.50)
	for i in 3:
		var cx := -0.66 + float(i) * 0.66
		var cm := CylinderMesh.new()
		cm.top_radius = 0.24
		cm.bottom_radius = 0.24
		cm.height = 1.40
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.position = Vector3(cx, 0.92, 0.0)
		var gmat := _mat(cols[i], glow_strength)
		mi.material_override = gmat
		root.add_child(mi)
	var sign := Label3D.new()
	sign.text = "ENERGY CAPSULE +120 kW" if st == "active" else ("ENERGY CAPSULE [READY]" if st == "installed" else "ENERGY CAPSULE [BUILDING]")
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 34
	sign.outline_size = 8
	sign.pixel_size = 0.005
	sign.position = Vector3(0.0, 2.15, 0.0)
	sign.modulate = Color(0.55, 1.0, 0.92) if st == "active" else Color(1.0, 0.84, 0.44)
	root.add_child(sign)
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 1.25, 0.55)
	light.light_color = Color(0.65, 0.86, 1.0) if st == "active" else Color(1.0, 0.78, 0.42)
	light.light_energy = 2.6 if st == "active" else 1.2
	light.omni_range = 7.0
	root.add_child(light)
	add_child(root)
	_capsule_node = root


func handles(it: Interactable) -> bool:
	return it != null and it.kind == "shipyard_terminal"


func interact(it: Interactable) -> bool:
	if not handles(it):
		return false
	if host != null and host.phase4j_ui != null:
		host.phase4j_ui.ind_tab = "shipyard"
		host.phase4j_ui.open_panel("industry")
		return true
	return false
