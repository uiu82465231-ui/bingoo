class_name DungeonController
extends Node3D
## Phase 4O dungeons, scene side (rules: scripts/game/dungeon_state.gd, state.dungeons).
## World gates stand in the Frontier (data "gate"); E enters. Each dungeon is an instanced zone
## built on demand far below the world (data "zone_origin", y -200): rooms in a row along +x,
## 12 x 10 m each, joined by 3 m corridors whose doors open when the room before is solved.
## While inside, `state.dungeons.inside` is set: surface systems treat it like being
## underground (GameState1B.in_dungeon()), the explorer's floor base is the zone floor, and a
## save made inside reloads inside. Death inside drops the Beacon at the gate.

const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const ART_DIR := "res://assets/sprites/starlit_4o/"
const ROOM_W := 12.0
const ROOM_D := 10.0
const ROOM_STEP := 16.0
const WALL_H := 3.0
const GATE_RANGE := 30.0
const THEMES := {
	"roots": {"floor": Color(0.16, 0.2, 0.14), "wall": Color(0.22, 0.18, 0.14), "accent": Color(0.45, 0.95, 0.55)},
	"foundry": {"floor": Color(0.2, 0.17, 0.16), "wall": Color(0.26, 0.22, 0.2), "accent": Color(1.0, 0.55, 0.25)},
	"observatory": {"floor": Color(0.12, 0.17, 0.22), "wall": Color(0.16, 0.22, 0.3), "accent": Color(0.45, 0.8, 1.0)},
	"archive": {"floor": Color(0.15, 0.14, 0.2), "wall": Color(0.2, 0.18, 0.28), "accent": Color(0.78, 0.6, 1.0)},
}
const PLATE_GLYPHS := ["SUN", "MOON", "ROOT", "TIDE"]
const ARROWS := ["N", "E", "S", "W"]

var host                        # ForestLanding
var cdb: CivDB
var gates_root: Node3D
var gate_nodes: Dictionary = {}       # did -> Node3D
var zone_root: Node3D
var zone_id := ""
var doors: Array = []                 # [StaticBody3D] exit door of room i
var puzzle_nodes: Dictionary = {}     # "rid|i" -> Node3D (mirror / crystal / relay / plate / part)
var beam_nodes: Dictionary = {}       # rid -> Array[MeshInstance3D]
var enemies: Array = []               # [{node: Enemy4O, rid, i}]
var chest: Node3D
var _plate_on := ""                   # "rid|i" the explorer stands on
var _tex_cache: Dictionary = {}
var visited: Dictionary = {}          # "did:rid" -> true (rooms the explorer stood in; minimap)


func setup(p_host) -> void:
	host = p_host
	cdb = CivDB.load_default()
	gates_root = Node3D.new()
	gates_root.name = "DungeonGates"
	host.get_node("Level").add_child(gates_root)
	for did in cdb.dungeons():
		_build_gate(String(did))


func ds() -> DungeonState:
	return host.state.dungeons


func on_home() -> bool:
	return host.state.planet_id == Phase2BState.HOME


func inside() -> bool:
	return zone_id != ""


func _mat(c: Color, emissive := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.92
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	return m


func _box(parent: Node3D, nm: String, center: Vector3, size: Vector3, col: Color, solid := true, emissive := 0.0) -> Node3D:
	var n: Node3D
	if solid:
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		b.add_to_group("world")
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		b.add_child(cs)
		n = b
	else:
		n = Node3D.new()
	n.name = nm
	parent.add_child(n)
	n.position = center
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(col, emissive)
	mi.mesh = bm
	n.add_child(mi)
	return n


func _label(parent: Node3D, text: String, pos: Vector3, col := Color(0.9, 0.95, 1.0), size := 26) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 8
	l.pixel_size = 0.0055
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = col
	l.position = pos
	parent.add_child(l)
	return l


func _interactable(parent: Node3D, kind: String, target: String, prompt: String, pos: Vector3, rng := 1.8) -> Interactable:
	var it := Interactable.new()
	it.name = "Use_" + target.replace("|", "_")
	it.kind = kind
	it.target_id = target
	it.prompt = prompt
	it.range_m = rng
	it.max_height_diff = 1.6
	parent.add_child(it)
	it.position = pos
	return it


func _light(parent: Node3D, pos: Vector3, col: Color, energy := 1.4, rng := 9.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.position = pos
	parent.add_child(l)


# --- World gates ---------------------------------------------------------------------------

func _build_gate(did: String) -> void:
	var d := cdb.dungeon(did)
	var g: Array = d.gate
	var theme: Dictionary = THEMES.get(String(d.get("theme", "roots")), THEMES.roots)
	var n := Node3D.new()
	n.name = "Gate_" + did
	gates_root.add_child(n)
	n.position = Vector3(float(g[0]), 0.0, float(g[1]))
	var stone: Color = (theme.wall as Color).lightened(0.25)
	_box(n, "PillarW", Vector3(-1.5, 1.4, 0.0), Vector3(0.6, 2.8, 0.6), stone)
	_box(n, "PillarE", Vector3(1.5, 1.4, 0.0), Vector3(0.6, 2.8, 0.6), stone)
	_box(n, "Lintel", Vector3(0.0, 3.0, 0.0), Vector3(3.8, 0.5, 0.7), stone)
	_box(n, "Portal", Vector3(0.0, 1.3, 0.0), Vector3(2.4, 2.4, 0.08), theme.accent, false, 1.2)
	_label(n, String(d.name), Vector3(0.0, 3.7, 0.0), theme.accent)
	_light(n, Vector3(0.0, 1.6, 0.8), theme.accent, 1.0, 6.0)
	_interactable(n, "dungeon_gate", did, "Enter", Vector3(0.0, 0.0, 0.9), 2.2)
	gate_nodes[did] = n


func _sync_gates() -> void:
	var p: Vector3 = host.player.global_position
	var show: bool = on_home() and not host.state.in_dungeon() and not host.state.cave.in_cave and not host.state.ug.is_underground()
	for did in gate_nodes:
		var n: Node3D = gate_nodes[did]
		var near: bool = show and Vector2(p.x - n.position.x, p.z - n.position.z).length() < GATE_RANGE
		if n.visible != near:
			n.visible = near
			n.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
		# Reaching a gate discovers the site (explore objectives).
		if near and Vector2(p.x - n.position.x, p.z - n.position.z).length() < 6.0 and ds().discover(did):
			host._autosave("dungeon_found")
			host.hud.show_toast("Discovered: %s" % String(cdb.dungeon(did).name), 2.6)


# --- Zone build ---------------------------------------------------------------------------

func room_center(did: String, i: int) -> Vector3:
	return ds().origin(did) + Vector3(float(i) * ROOM_STEP, 0.0, 0.0)


func room_rect(did: String, i: int) -> Rect2:
	var c := room_center(did, i)
	return Rect2(c.x - ROOM_W * 0.5, c.z - ROOM_D * 0.5, ROOM_W, ROOM_D)


func entry_point(did: String) -> Vector3:
	return room_center(did, 0) + Vector3(-3.5, 0.0, 0.0)


## A saved spot inside dungeon `ds.inside`: kept when it is on a reachable room floor,
## otherwise the entry point (static layout maths, no physics needed before the zone exists).
func safe_load_point(d: DungeonState, p: Vector3) -> Vector3:
	var did := d.inside
	var o := d.origin(did)
	var reach := mini(d.frontier_room(did), d.room_defs(did).size() - 1)
	if absf(p.y - o.y) < 0.8:
		for i in reach + 1:
			var c := o + Vector3(float(i) * ROOM_STEP, 0.0, 0.0)
			if absf(p.x - c.x) <= ROOM_W * 0.5 - 0.5 and absf(p.z - c.z) <= ROOM_D * 0.5 - 0.5:
				return Vector3(p.x, o.y, p.z)
	return o + Vector3(-3.5, 0.0, 0.0)


func clear_zone() -> void:
	for e in enemies:
		if is_instance_valid(e.node):
			(e.node as Node).queue_free()
	enemies.clear()
	doors.clear()
	puzzle_nodes.clear()
	beam_nodes.clear()
	chest = null
	_plate_on = ""
	if zone_root != null and is_instance_valid(zone_root):
		remove_child(zone_root)       # free the name at once (a rebuild reuses "Dungeon_<id>")
		zone_root.queue_free()
	zone_root = null
	zone_id = ""


func _build_zone(did: String) -> void:
	clear_zone()
	zone_id = did
	var d := cdb.dungeon(did)
	var theme: Dictionary = THEMES.get(String(d.get("theme", "roots")), THEMES.roots)
	zone_root = Node3D.new()
	zone_root.name = "Dungeon_" + did
	add_child(zone_root)
	var rooms: Array = d.rooms
	for i in rooms.size():
		var rdef: Dictionary = rooms[i]
		var c := room_center(did, i)
		var rn := Node3D.new()
		rn.name = "Room_" + String(rdef.id)
		zone_root.add_child(rn)
		rn.position = c
		_box(rn, "Floor", Vector3(0.0, -0.25, 0.0), Vector3(ROOM_W, 0.5, ROOM_D), theme.floor)
		# Walls: north/south full; west/east with a 3 m gap at z 0 (except the ends).
		var hw := ROOM_W * 0.5
		var hd := ROOM_D * 0.5
		_box(rn, "WallN", Vector3(0.0, WALL_H * 0.5, -hd - 0.25), Vector3(ROOM_W + 1.0, WALL_H, 0.5), theme.wall)
		_box(rn, "WallS", Vector3(0.0, WALL_H * 0.5, hd + 0.25), Vector3(ROOM_W + 1.0, 0.6, 0.5), theme.wall)
		for side in [-1, 1]:
			var open: bool = (side == -1 and i > 0) or (side == 1 and i < rooms.size() - 1)
			var x := float(side) * (hw + 0.25)
			if open:
				var seg := (ROOM_D - 3.0) * 0.5
				_box(rn, "Wall%s_N" % ("W" if side < 0 else "E"), Vector3(x, WALL_H * 0.5, -hd + seg * 0.5), Vector3(0.5, WALL_H, seg), theme.wall)
				_box(rn, "Wall%s_S" % ("W" if side < 0 else "E"), Vector3(x, WALL_H * 0.5, hd - seg * 0.5), Vector3(0.5, WALL_H, seg), theme.wall)
			else:
				_box(rn, "Wall%s" % ("W" if side < 0 else "E"), Vector3(x, WALL_H * 0.5, 0.0), Vector3(0.5, WALL_H, ROOM_D), theme.wall)
		_label(rn, String(rdef.get("label", rdef.id)), Vector3(0.0, 2.6, -hd + 0.4), theme.accent, 30)
		_light(rn, Vector3(0.0, 2.6, 0.0), (theme.accent as Color).lerp(Color.WHITE, 0.4), 1.6, 11.0)
		# Corridor + door to the next room.
		if i < rooms.size() - 1:
			var cx := hw + (ROOM_STEP - ROOM_W) * 0.5
			_box(rn, "Corridor", Vector3(cx, -0.25, 0.0), Vector3(ROOM_STEP - ROOM_W + 0.6, 0.5, 3.0), (theme.floor as Color).darkened(0.15))
			_box(rn, "CorrN", Vector3(cx, WALL_H * 0.5, -1.75), Vector3(ROOM_STEP - ROOM_W, WALL_H, 0.5), theme.wall)
			_box(rn, "CorrS", Vector3(cx, 0.3, 1.75), Vector3(ROOM_STEP - ROOM_W, 0.6, 0.5), theme.wall)
			var door := _box(rn, "Door", Vector3(hw + 0.8, WALL_H * 0.5, 0.0), Vector3(0.4, WALL_H, 3.0), (theme.accent as Color).darkened(0.35), true, 0.5)
			doors.append(door)
		_build_room_content(did, i, rdef, rn, theme)
	var exit_room: Node3D = zone_root.get_node("Room_" + String(rooms[0].id))
	_box(exit_room, "ExitPortal", Vector3(-ROOM_W * 0.5 + 0.9, 1.2, 0.0), Vector3(0.1, 2.2, 1.8), theme.accent, false, 1.4)
	_interactable(exit_room, "dungeon_exit", did, "Leave", Vector3(-ROOM_W * 0.5 + 1.4, 0.0, 0.0), 2.0)
	sync_zone()


func _build_room_content(did: String, i: int, rdef: Dictionary, rn: Node3D, theme: Dictionary) -> void:
	var rid := String(rdef.id)
	var accent: Color = theme.accent
	match String(rdef.kind):
		"fight":
			var en: Array = rdef.get("enemies", [])
			for k in en.size():
				if ds().enemy_defeated(did, rid, k):
					continue
				var e := Enemy4O.new()
				e.name = "E_%s_%s_%d" % [did, rid, k]
				var home := rn.position + Vector3(2.0 + float(k) * 1.4, 0.0, -1.5 + float(k) * 2.0)
				e.setup_kind(String(en[k]), cdb.enemy(String(en[k])), host, home)
				e.bounds = room_rect(did, i)
				e.leash = 9.0
				zone_root.add_child(e)
				e.global_position = home
				e.defeated.connect(_on_enemy_defeated.bind(did, rid, k, String(en[k])))
				enemies.append({"node": e, "rid": rid, "i": k})
		"reward":
			chest = _box(rn, "Chest", Vector3(2.5, 0.45, 0.0), Vector3(1.4, 0.9, 0.9), Color(0.55, 0.42, 0.22), true, 0.0)
			_box(chest, "Gem", Vector3(0.0, 0.55, 0.0), Vector3(0.4, 0.2, 0.4), accent, false, 1.6)
			_interactable(rn, "dungeon_chest", did, "Open", Vector3(1.4, 0.0, 0.0), 2.0)
		"puzzle":
			var pt := DungeonState.puzzle_type(rdef)
			var n := DungeonState._puzzle_n(rdef)
			match pt:
				"light":
					_box(rn, "Emitter", Vector3(-4.8, 0.9, -3.0), Vector3(0.6, 1.2, 0.6), accent, true, 1.0)
					_box(rn, "Receiver", Vector3(4.8, 0.9, 3.0), Vector3(0.6, 1.2, 0.6), Color(0.3, 0.3, 0.34), true, 0.2)
					for k in n:
						var mpos := Vector3(-3.0 + float(k) * (6.0 / maxf(1.0, float(n - 1))), 0.0, -2.2 + float(k % 2) * 3.2)
						var m := Node3D.new()
						m.name = "Mirror_%d" % k
						rn.add_child(m)
						m.position = mpos
						_box(m, "Base", Vector3(0.0, 0.3, 0.0), Vector3(0.7, 0.6, 0.7), (theme.wall as Color).lightened(0.2))
						var plate := _box(m, "Plate", Vector3(0.0, 1.05, 0.0), Vector3(0.9, 0.9, 0.08), Color(0.8, 0.85, 0.9), false, 0.3)
						plate.set_meta("is_plate", true)
						_interactable(m, "dungeon_mirror", "%s|%s|%d" % [did, rid, k], "Rotate mirror", Vector3(0.0, 0.0, 0.8), 1.6)
						puzzle_nodes["%s|%d" % [rid, k]] = m
					_label(rn, "Turn each mirror until the beam passes on", Vector3(0.0, 1.9, -ROOM_D * 0.5 + 0.6), Color(0.85, 0.9, 1.0), 20)
				"crystal":
					for k in n:
						var cpos := Vector3(-3.6 + float(k) * (7.2 / maxf(1.0, float(n - 1))), 0.0, 1.6)   # off the door lane (z 0)
						var c := Node3D.new()
						c.name = "Crystal_%d" % k
						rn.add_child(c)
						c.position = cpos
						_box(c, "Base", Vector3(0.0, 0.25, 0.0), Vector3(0.8, 0.5, 0.8), (theme.wall as Color).lightened(0.25))
						var gem := _box(c, "Gem", Vector3(0.0, 1.05, 0.0), Vector3(0.35, 1.0, 0.35), accent, false, 0.8)
						gem.set_meta("is_gem", true)
						_label(c, "N", Vector3(0.0, 1.9, 0.0), accent, 30).name = "Facing"
						_interactable(c, "dungeon_crystal", "%s|%s|%d" % [did, rid, k], "Turn crystal", Vector3(0.0, 0.0, 0.8), 1.5)
						puzzle_nodes["%s|%d" % [rid, k]] = c
					_label(rn, "Face every crystal N · turning one turns its right neighbour", Vector3(0.0, 1.9, -ROOM_D * 0.5 + 0.6), Color(0.85, 0.9, 1.0), 20)
				"power":
					for k in n:
						var spos := Vector3(-3.6 + float(k) * (7.2 / maxf(1.0, float(n - 1))), 0.0, -1.0)
						var s := Node3D.new()
						s.name = "Relay_%d" % k
						rn.add_child(s)
						s.position = spos
						_box(s, "Post", Vector3(0.0, 0.6, 0.0), Vector3(0.5, 1.2, 0.5), (theme.wall as Color).lightened(0.2))
						var lamp := _box(s, "Lamp", Vector3(0.0, 1.4, 0.0), Vector3(0.45, 0.35, 0.45), Color(0.9, 0.2, 0.2), false, 1.2)
						lamp.set_meta("is_lamp", true)
						_interactable(s, "dungeon_relay", "%s|%s|%d" % [did, rid, k], "Flip relay", Vector3(0.0, 0.0, 0.8), 1.5)
						puzzle_nodes["%s|%d" % [rid, k]] = s
					_label(rn, "Light every relay · each switch flips its neighbours", Vector3(0.0, 1.9, -ROOM_D * 0.5 + 0.6), Color(0.85, 0.9, 1.0), 20)
				"pressure":
					var order := ds().pressure_order(did, rid)
					for k in n:
						var ppos := Vector3(-3.6 + float(k) * (7.2 / maxf(1.0, float(n - 1))), 0.0, 1.2 - float(k % 2) * 2.6)
						var pl := _box(rn, "Plate_%d" % k, ppos + Vector3(0.0, 0.03, 0.0), Vector3(1.3, 0.06, 1.3), (theme.wall as Color).lightened(0.35), false, 0.15)
						_label(pl, PLATE_GLYPHS[k % PLATE_GLYPHS.size()], Vector3(0.0, 0.6, 0.0), accent, 26)
						puzzle_nodes["%s|%d" % [rid, k]] = pl
					var seq: Array = []
					for o in order:
						seq.append(PLATE_GLYPHS[int(o) % PLATE_GLYPHS.size()])
					_label(rn, "Mural: " + "  >  ".join(seq), Vector3(0.0, 1.9, -ROOM_D * 0.5 + 0.6), Color(1.0, 0.92, 0.7), 24).name = "Mural"
				"repair":
					var mach := _box(rn, "Machine", Vector3(3.6, 0.8, -2.6), Vector3(1.8, 1.6, 1.2), Color(0.34, 0.3, 0.28), true, 0.0)
					_box(mach, "Light", Vector3(0.0, 0.9, 0.0), Vector3(0.4, 0.2, 0.4), Color(0.9, 0.25, 0.2), false, 1.2).name = "Status"
					_interactable(rn, "dungeon_machine", "%s|%s|0" % [did, rid], "Install parts", Vector3(3.6, 0.0, -1.5), 1.8)
					for k in n:
						var ppos2 := Vector3(-4.2 + float(k) * 2.4, 0.0, 3.2 - float(k % 2) * 6.0)
						var part := _box(rn, "Part_%d" % k, ppos2 + Vector3(0.0, 0.25, 0.0), Vector3(0.5, 0.5, 0.5), Color(0.75, 0.62, 0.3), false, 0.4)
						_interactable(part, "dungeon_part", "%s|%s|%d" % [did, rid, k], "Pick up spare part", Vector3.ZERO, 1.5)
						puzzle_nodes["%s|%d" % [rid, k]] = part
					_label(rn, "Find the spare parts and repair the machine", Vector3(0.0, 1.9, -ROOM_D * 0.5 + 0.6), Color(0.85, 0.9, 1.0), 20)


## Refreshes doors, puzzle visuals and the chest from the rules.
func sync_zone() -> void:
	if zone_root == null or zone_id == "":
		return
	var did := zone_id
	for i in doors.size():
		var door: StaticBody3D = doors[i]
		var open: bool = ds().door_open(did, i)
		door.visible = not open
		(door.get_node("Shape") as CollisionShape3D).disabled = open
	for rdef in ds().room_defs(did):
		var rid := String(rdef.id)
		if String(rdef.kind) != "puzzle":
			continue
		var rec := ds().room(did, rid)
		var p: Array = rec.p
		var solved := bool(rec.solved)
		match DungeonState.puzzle_type(rdef):
			"light":
				var reach := ds().beam_reach(did, rid)
				for k in p.size():
					var m: Node3D = puzzle_nodes.get("%s|%d" % [rid, k])
					if m == null:
						continue
					var plate: Node3D = m.get_node("Plate")
					plate.rotation.y = float(int(p[k])) * PI * 0.5 + PI * 0.25
					var lit := k < reach
					((plate.get_node("Mesh") as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(0.5, 1.0, 0.7) if lit else Color(0.8, 0.85, 0.9)
				_draw_beam(did, rid, reach, p.size())
			"crystal":
				for k in p.size():
					var c: Node3D = puzzle_nodes.get("%s|%d" % [rid, k])
					if c == null:
						continue
					var v := int(p[k])
					(c.get_node("Gem") as Node3D).rotation.y = -float(v) * PI * 0.5
					var f := c.get_node("Facing") as Label3D
					f.text = ARROWS[v]
					f.modulate = Color(0.5, 1.0, 0.7) if v == 0 else Color(1.0, 0.7, 0.5)
			"power":
				for k in p.size():
					var s: Node3D = puzzle_nodes.get("%s|%d" % [rid, k])
					if s == null:
						continue
					var lamp := s.get_node("Lamp/Mesh") as MeshInstance3D
					var mat := (lamp.mesh as BoxMesh).material as StandardMaterial3D
					var on := int(p[k]) == 1
					mat.albedo_color = Color(0.35, 1.0, 0.5) if on else Color(0.9, 0.2, 0.2)
					mat.emission = mat.albedo_color
			"pressure":
				var order := ds().pressure_order(did, rid)
				var steps := int(p[0])
				for k in order.size():
					var pl: Node3D = puzzle_nodes.get("%s|%d" % [rid, k])
					if pl == null:
						continue
					var pressed := solved or order.slice(0, steps).has(k)
					pl.position.y = 0.0 if pressed else 0.03
					var pm := ((pl.get_node("Mesh") as MeshInstance3D).mesh as BoxMesh).material as StandardMaterial3D
					pm.emission_energy_multiplier = 1.2 if pressed else 0.15
			"repair":
				var parts_n := int(DungeonState._puzzle_n(rdef))
				for k in parts_n:
					var part: Node3D = puzzle_nodes.get("%s|%d" % [rid, k])
					if part != null:
						part.visible = not ds().part_picked(did, rid, k)
						part.process_mode = Node.PROCESS_MODE_INHERIT if part.visible else Node.PROCESS_MODE_DISABLED
				var st := zone_root.get_node_or_null("Room_%s/Machine/Status/Mesh" % rid) as MeshInstance3D
				if st != null:
					var sm := (st.mesh as BoxMesh).material as StandardMaterial3D
					sm.albedo_color = Color(0.35, 1.0, 0.5) if solved else Color(0.9, 0.25, 0.2)
					sm.emission = sm.albedo_color
	if chest != null:
		var opened := ds().is_cleared(did)
		(chest.get_node("Gem") as Node3D).visible = not opened


func _draw_beam(did: String, rid: String, reach: int, n: int) -> void:
	for b in beam_nodes.get(rid, []):
		if is_instance_valid(b):
			(b as Node).queue_free()
	var segs: Array = []
	var rn := zone_root.get_node_or_null("Room_" + rid) as Node3D
	if rn == null:
		return
	var pts: Array[Vector3] = [Vector3(-4.8, 1.05, -3.0)]
	for k in mini(reach + 1, n):
		var m: Node3D = puzzle_nodes.get("%s|%d" % [rid, k])
		if m != null:
			pts.append(m.position + Vector3(0.0, 1.05, 0.0))
	if reach >= n:
		pts.append(Vector3(4.8, 1.05, 3.0))
	var theme: Dictionary = THEMES.get(String(cdb.dungeon(did).get("theme", "roots")), THEMES.roots)
	for k in range(pts.size() - 1):
		var a := pts[k]
		var b := pts[k + 1]
		var mi := MeshInstance3D.new()
		mi.name = "Beam_%d" % k
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.08, a.distance_to(b))
		bm.material = _mat(theme.accent, 2.0)
		mi.mesh = bm
		rn.add_child(mi)
		mi.position = (a + b) * 0.5
		mi.look_at_from_position(mi.position, b, Vector3.UP)
		segs.append(mi)
	beam_nodes[rid] = segs
	var recv := rn.get_node_or_null("Receiver/Mesh") as MeshInstance3D
	if recv != null:
		var rm := (recv.mesh as BoxMesh).material as StandardMaterial3D
		rm.albedo_color = theme.accent if reach >= n else Color(0.3, 0.3, 0.34)
		rm.emission = rm.albedo_color
		rm.emission_energy_multiplier = 1.4 if reach >= n else 0.2


# --- Lifecycle ----------------------------------------------------------------------------

func apply_world() -> void:
	var want := ds().inside if on_home() else ""
	if want == "":
		if zone_id != "":
			clear_zone()
	else:
		_build_zone(want)   # load / new game: always rebuild from the (possibly older) rules state
		host.player.layer_base_y = ds().origin(want).y
	_sync_gates()


func tick(_delta: float) -> void:
	_sync_gates()
	if zone_id == "":
		return
	var pp: Vector3 = host.player.global_position
	var defs := ds().room_defs(zone_id)
	for i in defs.size():
		if room_rect(zone_id, i).has_point(Vector2(pp.x, pp.z)):
			visited["%s:%s" % [zone_id, String(defs[i].id)]] = true
	var paused: bool = host.player.ui_modal_open
	for e in enemies:
		if is_instance_valid(e.node):
			(e.node as Enemy4O).paused = paused
	_tick_plates()


func _tick_plates() -> void:
	var did := zone_id
	var p: Vector3 = host.player.global_position
	var on := ""
	for rdef in ds().room_defs(did):
		if DungeonState.puzzle_type(rdef) != "pressure":
			continue
		var rid := String(rdef.id)
		var n := int(DungeonState._puzzle_n(rdef))
		for k in n:
			var pl: Node3D = puzzle_nodes.get("%s|%d" % [rid, k])
			if pl != null and absf(pl.global_position.x - p.x) <= 0.7 and absf(pl.global_position.z - p.z) <= 0.7:
				on = "%s|%d" % [rid, k]
	if on == _plate_on:
		return
	_plate_on = on
	if on == "":
		return
	var rid2 := on.get_slice("|", 0)
	var k2 := int(on.get_slice("|", 1))
	var res := ds().step_plate(did, rid2, k2)
	if not bool(res.ok):
		return
	SfxSynthScript.play_tone(self, &"ore_hit")
	if bool(res.get("reset", false)):
		host.hud.show_toast("The plates sink back · wrong order", 1.8)
	_after_move(rid2, res)


func enter(did: String) -> bool:
	if not on_home() or host.state.in_dungeon():
		return false
	if host.rover_ctl and host.rover_ctl.driving:
		host.hud.show_toast("Leave the Rover outside the gate", 2.0)
		return false
	var res := ds().enter(did, host.state.quests)
	if not bool(res.ok):
		host.hud.show_toast(String(res.reason), 2.6)
		return false
	_prepare_travel()
	visited.clear()
	host.state.location = "planet"
	host.apply_world_surface_state()
	apply_world()
	var dest := entry_point(did)
	host.player.teleport_to(dest)
	host.last_safe_position = dest
	host.camera_rig.snap_to_target()
	SfxSynthScript.play_tone(self, &"deposit")
	host.hud.show_toast("Entered %s" % String(cdb.dungeon(did).name), 2.6)
	host._autosave("dungeon_enter")
	return true


func leave(reason := "") -> void:
	if zone_id == "" and ds().inside == "":
		return
	var did := ds().inside if ds().inside != "" else zone_id
	_prepare_travel()
	ds().leave()
	clear_zone()
	host.player.layer_base_y = 0.0
	host.apply_world_surface_state()
	var g := ds().gate(did)
	var dest := Vector3(g.x, 0.0, g.y + 2.2)
	if host.frontier_ctl:
		host.frontier_ctl.ensure_floor_for(dest)
	host.player.teleport_to(dest)
	host.last_safe_position = dest
	host.camera_rig.snap_to_target()
	_sync_gates()
	if reason != "death":
		host.hud.show_toast("Back outside %s" % String(cdb.dungeon(did).name), 2.2)
		host._autosave("dungeon_leave")


## Death inside: the explorer revives at the Clone Bay; the Beacon falls at the gate.
func on_death() -> Vector3:
	var did := ds().inside
	if did == "":
		return Vector3.INF
	ds().leave()
	clear_zone()
	host.player.layer_base_y = 0.0
	var g := ds().gate(did)
	_sync_gates()
	return Vector3(g.x, 0.0, g.y + 2.2)


func _prepare_travel() -> void:
	host.player.clear_orders()
	if host.player.click_orders:
		host.player.click_orders.cancel()
	if host.harvest_ctl:
		host.harvest_ctl.cancel_harvest(false)


# --- Interaction ---------------------------------------------------------------------------

const KINDS := ["dungeon_gate", "dungeon_exit", "dungeon_mirror", "dungeon_crystal", "dungeon_relay", "dungeon_part", "dungeon_machine", "dungeon_chest"]


func prompt_for(it: Interactable) -> String:
	if it == null or not KINDS.has(it.kind):
		return ""
	match it.kind:
		"dungeon_gate":
			var d := cdb.dungeon(it.target_id)
			var ce := ds().can_enter(it.target_id, host.state.quests)
			var tag := "  [cleared]" if ds().is_cleared(it.target_id) else ""
			if not bool(ce.ok):
				return "%s · %s" % [String(d.name), String(ce.reason)]
			return "[E] Enter %s%s" % [String(d.name), tag]
		"dungeon_exit":
			return "[E] Leave the dungeon"
		"dungeon_chest":
			return "[E] Open the reward chest" if not ds().is_cleared(it.target_id) else "The chest is empty"
		"dungeon_machine":
			var parts := it.target_id.split("|")
			var c := ds().parts_carried(parts[0], parts[1])
			return "[E] Install parts (carrying %d)" % c if not ds().is_solved(parts[0], parts[1]) else "The machine runs"
	return "[E] " + it.prompt


func interact(it: Interactable) -> bool:
	if it == null or not KINDS.has(it.kind):
		return false
	match it.kind:
		"dungeon_gate":
			enter(it.target_id)
		"dungeon_exit":
			leave()
		"dungeon_chest":
			var res := ds().claim_reward(host.state, it.target_id)
			if bool(res.ok):
				var names: Array = []
				for row in res.items:
					names.append("%d %s" % [int(row[1]), String(host._db.item(String(row[0])).get("name", row[0]))])
				SfxSynthScript.play_tone(self, &"deposit")
				host.hud.show_toast("%s cleared! +%d Star Credits · %s" % [String(cdb.dungeon(it.target_id).name), int(res.credits), ", ".join(names)], 4.0)
				host._autosave("dungeon_cleared")
			else:
				host.hud.show_toast(String(res.reason), 2.0)
			sync_zone()
		_:
			var parts := it.target_id.split("|")
			var did := parts[0]
			var rid := parts[1]
			var k := int(parts[2])
			var res2: Dictionary = {}
			match it.kind:
				"dungeon_mirror":
					res2 = ds().rotate_mirror(did, rid, k)
				"dungeon_crystal":
					res2 = ds().turn_crystal(did, rid, k)
				"dungeon_relay":
					res2 = ds().switch_relay(did, rid, k)
				"dungeon_part":
					res2 = ds().pick_part(did, rid, k)
					if bool(res2.get("ok", false)):
						host.hud.show_toast("Spare part picked up", 1.4)
				"dungeon_machine":
					res2 = ds().install_parts(did, rid, host.state.bag)
					if not bool(res2.get("ok", false)) and String(res2.get("reason", "")) != "":
						host.hud.show_toast(String(res2.reason), 2.0)
					elif bool(res2.get("used_kit", false)):
						host.hud.show_toast("A Repair Kit stands in for the missing part", 2.0)
			if bool(res2.get("ok", false)):
				SfxSynthScript.play_tone(self, &"ore_hit")
				_after_move(rid, res2)
	return true


func _after_move(rid: String, res: Dictionary) -> void:
	sync_zone()
	if bool(res.get("solved", false)) and _just_solved(rid):
		SfxSynthScript.play_tone(self, &"deposit")
		host.hud.show_toast("%s solved · the door opens" % String(ds().room_def(zone_id, rid).get("label", rid)), 2.4)
		host._autosave("dungeon_room")


var _announced: Dictionary = {}
func _just_solved(rid: String) -> bool:
	var key := zone_id + "|" + rid
	if _announced.has(key):
		return false
	_announced[key] = true
	return true


func _on_enemy_defeated(_body: WildlifeBody, did: String, rid: String, k: int, kind: String) -> void:
	var res := ds().defeat_enemy(did, rid, k)
	var aw := EnemyRules.award_kill(host.state, kind, ds().rng)
	ds().rng = int(aw.seed)
	host.combat_feedback(kind, aw)
	if bool(res.get("solved", false)):
		_after_move(rid, res)
	else:
		sync_zone()


## Minimap spec for the open zone (drawn by MinimapWidget.update_dungeon): rooms, the door
## corridors between them, the exit portal; visited rooms are drawn, the rest stay hidden.
func minimap_spec() -> Dictionary:
	if zone_id == "":
		return {}
	var rooms: Array = []
	var corridors: Array = []
	var defs := ds().room_defs(zone_id)
	for i in defs.size():
		var rr := room_rect(zone_id, i)
		rooms.append({"id": String(defs[i].id), "rect": rr, "kind": String(defs[i].get("kind", "")), "solved": ds().is_solved(zone_id, String(defs[i].id))})
		if i + 1 < defs.size():
			corridors.append(Rect2(rr.end.x, rr.get_center().y - 1.0, ROOM_STEP - ROOM_W, 2.0))
	var c0 := room_center(zone_id, 0)
	return {"layer_id": zone_id, "name": String(cdb.dungeon(zone_id).name), "rooms": rooms, "corridors": corridors,
		"exit": Vector2(c0.x - ROOM_W * 0.5 + 1.4, c0.z)}


func debug() -> Dictionary:
	var en: Array = []
	var cam: Camera3D = host.get_viewport().get_camera_3d() if host else null
	for e in enemies:
		if is_instance_valid(e.node) and (e.node as Enemy4O).is_alive():
			var ed := (e.node as Enemy4O).debug()
			ed["rid"] = String(e.rid)
			ed["name"] = String((e.node as Node).name)
			if cam:
				var sp := cam.unproject_position((e.node as Node3D).global_position + Vector3.UP * 0.7)
				ed["screen"] = [roundi(sp.x), roundi(sp.y)]
			en.append(ed)
	return {"zone": zone_id, "rooms": _rooms_debug(), "inside": ds().inside, "visited": visited.keys(), "discovered": ds().discovered.keys(), "cleared": ds().cleared.keys(),
		"frontier_room": ds().frontier_room(zone_id) if zone_id != "" else -1, "enemies": en,
		"gates_visible": gate_nodes.keys().filter(func(k): return (gate_nodes[k] as Node3D).visible)}


## Web QA view of the open zone: room centres, puzzle state and the points the
## explorer walks to (read-only; every action in a test is still a key or click).
func _rooms_debug() -> Array:
	var out: Array = []
	if zone_id == "":
		return out
	var d := ds()
	var defs := d.room_defs(zone_id)
	for i in defs.size():
		var rdef: Dictionary = defs[i]
		var rid := String(rdef.id)
		var c := room_center(zone_id, i)
		var pts: Array = []
		var k := 0
		while puzzle_nodes.has("%s|%d" % [rid, k]):
			var pn: Node3D = puzzle_nodes["%s|%d" % [rid, k]]
			pts.append([snappedf(pn.global_position.x, 0.01), snappedf(pn.global_position.z, 0.01)])
			k += 1
		var ptype := DungeonState.puzzle_type(rdef)
		var r := {"id": rid, "kind": String(rdef.get("kind", "")), "center": [c.x, c.y, c.z], "puzzle": ptype,
			"solved": d.is_solved(zone_id, rid), "door_open": d.door_open(zone_id, i), "points": pts,
			"state": d.room(zone_id, rid).get("p", [])}
		if ptype == "light":
			var tg: Array = []
			for j in pts.size():
				tg.append(d.light_target(zone_id, rid, j))
			r["targets"] = tg
		elif ptype == "pressure":
			r["order"] = d.pressure_order(zone_id, rid)
		out.append(r)
	return out
