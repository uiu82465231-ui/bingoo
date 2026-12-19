class_name RoverController
extends Node3D
## Phase 4A rover in the forest scene. Rules: RoverState (state.rover).
## This node owns the one rover body (Level/ForestRoute/Rover, so it is
## hidden and disabled with the forest on other planets), drives it, streams
## the two quarry chunks (road and pit, seam at x 28), and handles E/C at the
## rover seat and cargo hold.
##
## While driving the explorer body rides on the seat: hidden, not simulated,
## not collidable, and its position is kept on the rover, so the camera
## (target = rover) and every chunk streamer (they read the player position)
## follow the vehicle. Leaving needs a checked walkable spot beside the rover.
##
## Save while driving (one rule): the rover is saved parked where it is and
## the explorer is saved standing on the nearest checked exit spot beside it,
## so a reload always starts on foot next to the rover. With no exit spot the
## rover goes back to the ship bay. Called from ForestLanding: setup,
## apply_world, tick, prompt_for, interact, craft_at_cargo, handle_interact_key,
## sync_into_state, objective_hint, safe_point_for, debug.

const CHUNKS := {
	"QuarryRoad": preload("res://scenes/world/quarry_road.tscn"),
	"QuarryPit": preload("res://scenes/world/quarry_pit.tscn"),
	"QuarryHollow": preload("res://scenes/world/quarry_hollow.tscn"),
	"GiantRootForest": preload("res://scenes/world/giant_root_forest.tscn"),
	"BiolumWetlands": preload("res://scenes/world/biolum_wetlands.tscn"),
	"CrystalHighlands": preload("res://scenes/world/crystal_highlands.tscn"),
	"ShallowGlowReef": preload("res://scenes/world/shallow_glow_reef.tscn"),
	"AbyssalRootCaverns": preload("res://scenes/world/abyssal_root_caverns.tscn"),
	"CrystalAbyss": preload("res://scenes/world/crystal_abyss.tscn"),
}
const BOUNDS := {
	"QuarryRoad": Rect2(19.5, 3.4, 8.5, 3.2),
	"QuarryPit": Rect2(28.0, -1.0, 8.0, 12.0),
	"QuarryHollow": Rect2(28.0, -19.0, 8.0, 17.0),
	"GiantRootForest": Rect2(28.0, -29.0, 16.0, 10.0),
	"BiolumWetlands": Rect2(44.0, -29.0, 16.0, 12.0),
	"CrystalHighlands": Rect2(44.0, -17.0, 16.0, 12.0),
	"ShallowGlowReef": Rect2(44.0, -49.0, 20.0, 16.0),
	"AbyssalRootCaverns": Rect2(44.0, -65.0, 20.0, 16.0),
	"CrystalAbyss": Rect2(44.0, -81.0, 20.0, 16.0),
}
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const SEAM_X := 28.0
## Same distances as the River Glade and survey chunks.
const LOAD_DISTANCE := 15.0
const UNLOAD_DISTANCE := 17.0
## Where a parked rover may be restored: the landing ground (minus the river
## trench) and the quarry floor.
const GROUND := Rect2(-20.0, -14.5, 39.5, 32.5)
const QUARRY_FLOOR := Rect2(21.0, -0.5, 14.5, 11.0)
## Phase 4B hollow north of the pit (through the x 30..33 gap).
const HOLLOW_FLOOR := Rect2(28.5, -18.5, 7.0, 18.0)
## Phase 4D/4F expansion & underwater zones north/east of Crescent Ridge.
const EXPANSION_FLOOR := Rect2(28.2, -80.8, 35.6, 75.6)
const RIVER := Rect2(-13.6, 4.4, 2.7, 8.2)
const HALF := Vector3(0.8, 0.5, 1.3)     # chassis half extents (x, y, z)
## Exit spots in the rover frame (+Z = nose): sides first, then rear, front.
const EXITS := [Vector3(-1.55, 0, 0.2), Vector3(1.55, 0, 0.2), Vector3(-1.55, 0, -0.9), Vector3(1.55, 0, -0.9),
	Vector3(0, 0, -2.15), Vector3(0, 0, 2.15)]

var host   # ForestLanding
var root_node: Node3D
var quarry_node: Node3D
var body: CharacterBody3D
var seat: Interactable
var cargo_point: Interactable
var sign_label: Label3D
var beacon_mat: StandardMaterial3D
var paint_mat: StandardMaterial3D
var _cargo_cases: Array[Node3D] = []
var driving := false
var speed := 0.0
var resident := {}
var loads := 0
var unloads := 0
var last_block := ""
var distance_driven := 0.0
## Last checked exit spot while driving, and the rover pose it belongs to.
var _exit_spot: Variant = null
var _exit_pose := {}
var _exit_check_left := 0.0
var _block_toast_left := 0.0
var _dust_t := 0.0
## Test hook: handbrake as if Shift were held.
var sim_handbrake := false
## Set by apply_world when the saved position was not usable (load message).
var recovered := false


func setup(p_host) -> void:
	host = p_host
	root_node = host.get_node("Level/ForestRoute")
	quarry_node = root_node.get_node("Quarry")
	_build_body()


func rover() -> RoverState:
	return host.state.rover


func on_forest() -> bool:
	return host.state.planet_id == Phase2BState.HOME


func cfg(key: String, fallback: Variant) -> Variant:
	return host._db.tune("rover." + key, fallback)


func forward() -> Vector3:
	var yaw := body.rotation.y
	return Vector3(sin(yaw), 0.0, cos(yaw))


func in_bay() -> bool:
	var p := body.global_position
	return Vector2(p.x - RoverState.BAY.x, p.z - RoverState.BAY.z).length() <= float(cfg("bay_radius", 4.5))


# --- Body ------------------------------------------------------------------

func _build_body() -> void:
	body = CharacterBody3D.new()
	body.name = "Rover"
	body.collision_layer = 1
	body.collision_mask = 1
	body.floor_max_angle = deg_to_rad(float(cfg("max_slope_deg", 15.0)))
	body.floor_snap_length = 0.4
	body.floor_block_on_wall = true
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	root_node.add_child(body)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var bs := BoxShape3D.new()
	bs.size = HALF * 2.0
	cs.shape = bs
	cs.position = Vector3(0, HALF.y + 0.05, 0)
	body.add_child(cs)
	var vis := Node3D.new()
	vis.name = "Visual"
	body.add_child(vis)
	paint_mat = _mat(Color(0.56, 0.56, 0.6))
	var dark := _mat(Color(0.08, 0.09, 0.11))
	_mesh(vis, "Chassis", BoxMesh.new(), Vector3(1.6, 0.45, 2.6), Vector3(0, 0.6, 0), paint_mat)
	# Night-world kit: amber side stripe shared with the ship and drone.
	_mesh(vis, "Stripe", BoxMesh.new(), Vector3(1.62, 0.08, 1.8), Vector3(0, 0.72, -0.2), _mat(Color(1.0, 0.66, 0.25), Color(1.0, 0.6, 0.2), 0.8))
	_mesh(vis, "Cabin", BoxMesh.new(), Vector3(1.3, 0.5, 1.0), Vector3(0, 1.05, 0.35), _mat(Color(0.07, 0.09, 0.13), Color(0.2, 0.75, 0.9), 0.35))
	_mesh(vis, "CargoBed", BoxMesh.new(), Vector3(1.4, 0.12, 0.9), Vector3(0, 0.88, -0.8), dark)
	for side in [-1.0, 1.0]:
		_mesh(vis, "Rail%s" % ("L" if side < 0 else "R"), BoxMesh.new(), Vector3(0.08, 0.25, 0.9), Vector3(0.66 * side, 1.0, -0.8), dark)
		for z in [0.85, -0.85]:
			var w := CylinderMesh.new()
			w.top_radius = 0.34
			w.bottom_radius = 0.34
			var wheel := _mesh(vis, "Wheel", w, Vector3.ZERO, Vector3(0.86 * side, 0.34, z), dark)
			w.height = 0.26
			wheel.rotation = Vector3(0, 0, PI * 0.5)
	_mesh(vis, "Headlights", BoxMesh.new(), Vector3(1.1, 0.12, 0.06), Vector3(0, 0.7, 1.31), _mat(Color(1, 0.95, 0.75), Color(1, 0.9, 0.6), 2.5))
	beacon_mat = _mat(Color(0.5, 0.5, 0.5))
	var bm := SphereMesh.new()
	bm.radius = 0.12
	bm.height = 0.24
	_mesh(vis, "Beacon", bm, Vector3.ZERO, Vector3(0, 1.42, 0.35), beacon_mat)
	if SpriteManifest.study_id() == "B":
		_fit_canopy_rack(vis)
	# Ground contact: a dark disc so the rover reads as standing on the floor.
	var shadow := PlaneMesh.new()
	shadow.size = Vector2(1.9, 2.9)
	_mesh(vis, "Shadow", shadow, Vector3.ZERO, Vector3(0, 0.015, 0), _mat(Color(0, 0, 0, 0.45), Color.BLACK, 0.0, true))
	sign_label = Label3D.new()
	sign_label.name = "Sign"
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.font_size = 40
	sign_label.outline_size = 12
	sign_label.pixel_size = 0.0055
	sign_label.no_depth_test = true
	sign_label.render_priority = 5
	sign_label.position = Vector3(0, 2.0, 0)
	body.add_child(sign_label)
	# Board from any side (face the rover): parked with one side against a
	# wall, the other side still reaches the seat. The cargo point at the rear
	# stays the nearer target when you stand behind the rover.
	seat = _point("Seat", "rover", Vector3(0, 0, 0.2), 2.3)
	cargo_point = _point("Cargo", "rover_cargo", Vector3(0, 0, -1.75), 1.6)


# Salvage carrier. Keep the cabin, player-selected paint, beacon and body shape intact.
func _fit_canopy_rack(vis: Node3D) -> void:
	var metal := _mat(Color("784f6f"))
	var enamel := _mat(Color("f09769"))
	var glass := _mat(Color("254258"),Color("3acfb4"),.44)
	var lamp := _mat(Color("ffce75"),Color("ffa757"),1.2)
	_mesh(vis,"Sunshade", BoxMesh.new(), Vector3(1.42,.09,1.12),Vector3(0,1.31,.35),metal)
	_mesh(vis,"Windscreen", BoxMesh.new(), Vector3(1.2,.32,.04),Vector3(0,1.06,.87),glass)
	for side in [-1,1]:
		_mesh(vis,"Pillar", BoxMesh.new(), Vector3(.08,.5,.1),Vector3(.63*side,1.06,.84),enamel)
		_mesh(vis,"Tail", BoxMesh.new(), Vector3(.27,.13,.05),Vector3(.59*side,.65,-1.31),lamp)
		_mesh(vis,"RailCap", BoxMesh.new(), Vector3(.13,.05,.92),Vector3(.66*side,1.14,-.8),enamel)
		for z in [-.85,.85]:
			var hub := CylinderMesh.new()
			hub.top_radius = .18
			hub.bottom_radius = .18
			hub.height = .045
			hub.radial_segments = 10
			var trim := _mesh(vis,"Hub",hub,Vector3.ZERO,Vector3(side,.34,z),enamel)
			trim.rotation.z = PI*.5
	for j in 4:
		_mesh(vis,"Slat", BoxMesh.new(),Vector3(1.15,.045,.075),Vector3(0,.96,-1.14+j*.22),metal)
	# Each visible case represents one occupied stack, up to the two rack bays.
	var ceramic := _mat(Color("ffe2af"))
	for side in [-1, 1]:
		var crate := Node3D.new()
		crate.name = "PortCase" if side < 0 else "StarboardCase"
		crate.position = Vector3(side * 0.29, 1.16, -0.79)
		crate.visible = false
		vis.add_child(crate)
		_cargo_cases.append(crate)
		_mesh(crate, "Case", BoxMesh.new(), Vector3(0.52, 0.35, 0.72), Vector3.ZERO, metal)
		_mesh(crate, "Lid", BoxMesh.new(), Vector3(0.54, 0.08, 0.74), Vector3.UP * 0.18, ceramic)
		_mesh(crate, "Strap", BoxMesh.new(), Vector3(0.12, 0.45, 0.76), Vector3.UP * 0.01, enamel)
		_mesh(crate, "Latch", BoxMesh.new(), Vector3(0.16, 0.09, 0.03), Vector3(0, 0.07, -0.39), lamp)
		_mesh(vis, "Fender", BoxMesh.new(), Vector3(0.28, 0.1, 0.86), Vector3(side * 0.84, 0.76, 0.85), enamel)
		_mesh(vis, "RoofStripe", BoxMesh.new(), Vector3(0.1, 0.04, 1.06), Vector3(side * 0.48, 1.36, 0.35), ceramic)


func _mat(c: Color, emission := Color.BLACK, energy := 0.0, alpha := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _mesh(parent: Node3D, n: String, mesh: PrimitiveMesh, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	if mesh is BoxMesh:
		(mesh as BoxMesh).size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func _point(n: String, kind: String, pos: Vector3, rng: float) -> Interactable:
	var it := Interactable.new()
	it.name = n
	it.kind = kind
	it.target_id = "rover_01" if kind == "rover" else "rover_01_cargo"
	it.prompt = "Rover"
	it.range_m = rng
	it.position = pos
	# Face the rover to use it: ore or a station right beside it stays the
	# E target while you look at that instead.
	it.needs_facing = true
	body.add_child(it)
	return it


# --- World sync --------------------------------------------------------------

## Make the scene match state (boot, load, new game, death, travel).
func apply_world() -> void:
	if driving:
		driving = false
		host.camera_rig.target = host.player
		host.camera_rig.snap_to_target()
	speed = 0.0
	_exit_spot = null
	_exit_pose = {}
	last_block = ""
	sim_handbrake = false
	var rv := rover()
	if host.frontier_ctl and host.state.frontier.world_seed > 0 and FrontierState.is_in_frontier(rv.position):
		var rfc := FrontierState.world_to_chunk(rv.position)
		if host.state.frontier.discovered.has(FrontierState.chunk_key(rfc.x, rfc.y)):
			host.frontier_ctl.ensure_floor_for(rv.position)
	recovered = false
	if rv.position != RoverState.BAY and not parking_ok(rv.position):
		rv.recall()
		recovered = true
		if on_forest():
			host.hud.show_toast("Rover recovered to the ship bay", 3.0)
	_place(rv.position, rv.yaw)
	_stream(true)


func _place(p: Vector3, yaw: float) -> void:
	body.velocity = Vector3.ZERO
	body.global_position = p
	body.rotation = Vector3(0, yaw, 0)
	body.reset_physics_interpolation()


## A restore position is fine when it is on known land (not the river), at
## ground height, and the floor there really holds the rover.
func parking_ok(p: Vector3) -> bool:
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
		return false
	var q := Vector2(p.x, p.z)
	var in_disc_frontier := false
	if host and host.state.frontier.world_seed > 0 and FrontierState.is_in_frontier(p):
		var rfc := FrontierState.world_to_chunk(p)
		in_disc_frontier = host.state.frontier.discovered.has(FrontierState.chunk_key(rfc.x, rfc.y))
	if not (GROUND.has_point(q) or QUARRY_FLOOR.has_point(q) or HOLLOW_FLOOR.has_point(q) or EXPANSION_FLOOR.has_point(q) or in_disc_frontier) or RIVER.grow(0.8).has_point(q):
		return false
	if absf(p.y) > 0.3:
		return false
	var hit := _ray(Vector3(p.x, 3.0, p.z), Vector3(p.x, -1.5, p.z))
	if hit.is_empty() or absf(hit.position.y - p.y) > 0.3 or hit.normal.y < 0.9:
		return false
	return _clear_box(p, rover().yaw)


func _clear_box(p: Vector3, yaw: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var bs := BoxShape3D.new()
	bs.size = HALF * 2.0 - Vector3(0.1, 0.2, 0.1)
	q.shape = bs
	q.transform = Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, HALF.y + 0.15, 0))
	q.collision_mask = ShotResolver.LAYER_WORLD
	q.exclude = [body.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, ShotResolver.LAYER_WORLD, [body.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


func _stream(refresh := false) -> void:
	var changed := false
	for id: String in CHUNKS:
		var area: Rect2 = BOUNDS[id]
		var distance: float = host.stream_distance(area)
		if resident.has(id):
			if on_forest() and distance <= UNLOAD_DISTANCE:
				continue
			var old: Node3D = resident[id]
			quarry_node.remove_child(old)
			old.queue_free()
			resident.erase(id)
			unloads += 1
			changed = true
		elif on_forest() and distance <= LOAD_DISTANCE:
			var chunk: Node3D = CHUNKS[id].instantiate()
			quarry_node.add_child(chunk)
			resident[id] = chunk
			loads += 1
			changed = true
	if changed or refresh:
		_refresh()
		if changed and host.forest_route != null:
			host.forest_route._stream_glade(true)


func _refresh() -> void:
	for id: String in resident:
		for n in (resident[id] as Node).find_children("*", "OreNode", true, false):
			var ore := n as OreNode
			ore.show_charges(int(host.state.ore_charges.get(ore.target_id, 0)))
			if ore.has_meta("scan_site") and host.drone_ctl:
				host.drone_ctl.style_site(ore)
	var rv := rover()
	for i in _cargo_cases.size():
		_cargo_cases[i].visible = rv.unlocked and i < rv.cargo.stacks.size()
	seat.enabled = not driving
	cargo_point.enabled = not driving and rv.unlocked
	if rv.unlocked:
		paint_mat.albedo_color = Color(0.56, 0.56, 0.6)
		beacon_mat.albedo_color = Color(0.4, 1.0, 0.5)
		beacon_mat.emission_enabled = true
		beacon_mat.emission = Color(0.4, 1.0, 0.5)
		beacon_mat.emission_energy_multiplier = 2.0
		var n := 0
		for st in rv.cargo.to_array():
			n += int(st.count)
		sign_label.text = "ROVER · cargo %d" % n if n > 0 else "ROVER"
		sign_label.modulate = Color(1.0, 0.85, 0.5)
	else:
		paint_mat.albedo_color = Color(0.3, 0.29, 0.34)
		beacon_mat.albedo_color = Color(0.5, 0.25, 0.2)
		beacon_mat.emission_enabled = false
		sign_label.text = "ROVER · OFFLINE"
		sign_label.modulate = Color(1.0, 0.6, 0.45)
	sign_label.visible = not driving


# --- Per frame -----------------------------------------------------------------

func tick(delta: float) -> void:
	_block_toast_left = maxf(0.0, _block_toast_left - delta)
	if driving:
		_drive(delta)
	_stream()


func _drive(delta: float) -> void:
	if not on_forest():
		return
	var move: Vector2 = host._move_input()
	var throttle := -move.y
	var steer := move.x
	var handbrake: bool = sim_handbrake or (not host.player.use_sim_input and not host.is_gameplay_input_blocked() and Input.is_action_pressed(&"handbrake"))
	var accel := float(cfg("accel", 6.0))
	var brake := float(cfg("brake", 10.0))
	if handbrake:
		speed = move_toward(speed, 0.0, brake * 1.5 * delta)
	elif throttle > 0.1:
		speed = move_toward(speed, 0.0, brake * delta) if speed < -0.05 \
			else move_toward(speed, float(cfg("max_speed", 8.0)) * throttle, accel * delta)
	elif throttle < -0.1:
		speed = move_toward(speed, 0.0, brake * delta) if speed > 0.05 \
			else move_toward(speed, -float(cfg("reverse_speed", 3.0)) * -throttle, accel * delta)
	else:
		speed = move_toward(speed, 0.0, float(cfg("drag", 3.0)) * delta)
	# Steering scales with speed (none when standing) and flips in reverse.
	body.rotation.y -= steer * float(cfg("turn_rate", 2.2)) * delta * clampf(speed / 2.5, -1.0, 1.0)
	var fwd := forward()
	if absf(speed) > 0.01:
		var reason := _land_ahead(fwd * signf(speed), absf(speed) * delta)
		if reason != "":
			speed = 0.0
			last_block = reason
			if _block_toast_left <= 0.0:
				_block_toast_left = 2.0
				host.hud.show_toast("Rover stopped: %s. Reverse (S) or steer away." % reason, 2.0)
	var vy := body.velocity.y
	body.velocity = fwd * speed
	body.velocity.y = -0.5 if body.is_on_floor() else maxf(vy - 24.0 * delta, -20.0)
	var before := body.global_position
	body.move_and_slide()
	var real := body.global_position - before
	real.y = 0.0
	distance_driven += real.length()
	if absf(speed) > 1.2 and body.is_on_floor():
		_dust_t += delta
		if _dust_t >= 0.14:
			_dust_t = 0.0
			var rear := body.global_position - fwd * 1.15 + Vector3(0.0, 0.14, 0.0)
			ActionJuiceScript.spawn_burst(host, rear, Color(0.68, 0.56, 0.44, 0.62), 5, 1.4, 0.12, 0.32)
	else:
		_dust_t = 0.0
	# Walls slow the rover to what it really managed.
	var along := real.dot(fwd) / maxf(delta, 0.0001)
	if absf(along) < absf(speed) - 0.5:
		speed = along
	if body.global_position.y < -2.0 or not is_finite(body.global_position.y):
		host.hud.show_toast("Rover recovered to the ship bay", 3.0)
		rover().recall()
		_place(rover().position, rover().yaw)
		speed = 0.0
	host.player.global_position = body.global_position
	_exit_check_left -= delta
	if _exit_check_left <= 0.0:
		_exit_check_left = 0.2
		var spot = find_exit_spot()
		if spot != null:
			_exit_spot = spot
			_exit_pose = {"position": body.global_position, "yaw": body.rotation.y}
			host.last_safe_position = spot


## "" when the ground ahead holds the rover, else why not. Three probes
## (nose centre and corners) so a wheel never hangs over the river trench.
func _land_ahead(dir: Vector3, step: float) -> String:
	var p := body.global_position
	var side := dir.cross(Vector3.UP).normalized()
	var reach := HALF.z + 0.35 + step * 2.0
	var max_slope := cos(deg_to_rad(float(cfg("max_slope_deg", 15.0))) + 0.01)
	for off in [0.0, -HALF.x + 0.1, HALF.x - 0.1]:
		var q: Vector3 = p + dir * reach + side * off
		var hit := _ray(Vector3(q.x, p.y + 2.5, q.z), Vector3(q.x, p.y - 1.5, q.z))
		if hit.is_empty():
			return "no ground ahead"
		if hit.position.y < p.y - 0.3:
			if _over_water(hit.position):
				return "water ahead"
			return "drop ahead"
		if hit.position.y < p.y + 0.35 and hit.normal.y < max_slope:
			return "slope too steep"
	return ""


func _over_water(at: Vector3) -> bool:
	if RIVER.grow(0.5).has_point(Vector2(at.x, at.z)):
		return true
	if host and host.state and host.state.planet_id == Phase2BState.HOME and not host.state.cave.in_cave:
		return host.state.frontier.water_at(at)
	return false


# --- Board / leave -----------------------------------------------------------------

## Sprint 2: the rover body was carried across a seam by WorldWrapController (`moved`), so the
## stored exit spot / pose move with it. Saved RoverState positions are always canonical.
func wrap_shift(shift: Vector3, moved: bool) -> void:
	if not moved:
		return
	if _exit_spot is Vector3:
		_exit_spot = (_exit_spot as Vector3) + shift
	if _exit_pose.has("position"):
		_exit_pose["position"] = (_exit_pose.position as Vector3) + shift


func board() -> void:
	driving = true
	speed = 0.0
	last_block = ""
	host.player.enter_vehicle()
	host.player.global_position = body.global_position
	host.camera_rig.target = body
	_exit_spot = find_exit_spot()
	_exit_pose = {"position": body.global_position, "yaw": body.rotation.y}
	_exit_check_left = 0.2
	_refresh()
	host.hud.show_toast("Driving: W gas · S brake/reverse · A/D steer · Shift handbrake · E get out", 4.0)


## E while driving. Stays aboard (with the reason) when no spot beside the
## rover is walkable.
func try_exit() -> bool:
	if absf(speed) > 1.0:
		host.hud.show_toast("Stop the rover first (S or Shift), then E", 2.0)
		return false
	var spot = find_exit_spot()
	if spot == null:
		host.hud.show_toast("Can't get out here: no flat, clear ground beside the rover (wall, water or drop). Drive to open ground.", 3.5)
		return false
	_dismount(spot)
	host.hud.show_toast("Rover parked%s" % (" in the bay" if in_bay() else ""), 2.0)
	host._autosave("rover_park")
	return true


func _dismount(spot: Vector3) -> void:
	driving = false
	speed = 0.0
	body.velocity = Vector3.ZERO
	rover().park(WorldWrap.wrap_pos(body.global_position), body.rotation.y)
	host.player.leave_vehicle(spot)
	host.camera_rig.target = host.player
	host.last_safe_position = spot
	_exit_spot = null
	_refresh()


## Down while aboard (should not happen: the explorer is safe inside), or a
## forced stop: get out at the last known spot.
func force_exit() -> void:
	if not driving:
		return
	var spot = find_exit_spot()
	if spot == null:
		spot = _exit_spot if _exit_spot != null else host.spawn.global_position
	_dismount(spot)


## Nearest checked walkable spot beside the rover, or null. Checks floor
## (flat, same height, not water) and room for the explorer's capsule.
func find_exit_spot() -> Variant:
	var space := get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = ShotResolver.LAYER_WORLD
	q.exclude = [body.get_rid()]
	var base := body.global_position
	var basis := Basis(Vector3.UP, body.rotation.y)
	for local: Vector3 in EXITS:
		var w := base + basis * local
		var hit := _ray(w + Vector3.UP * 1.6, w + Vector3.DOWN * 1.2)
		if hit.is_empty() or hit.normal.y < 0.85 or absf(hit.position.y - base.y) > 0.35 or _over_water(hit.position):
			continue
		q.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.9)
		if not space.intersect_shape(q, 1).is_empty():
			continue
		return hit.position
	return null


# --- Save --------------------------------------------------------------------

## Called before a save. The rover is saved where it is; the explorer stands
## on the exit spot beside it (see the class note).
func sync_into_state() -> void:
	if not driving:
		return
	var spot = find_exit_spot()
	if spot != null:
		rover().park(WorldWrap.wrap_pos(body.global_position), body.rotation.y)
	elif _exit_spot != null:
		spot = _exit_spot
		rover().park(WorldWrap.wrap_pos(_exit_pose.position), _exit_pose.yaw)
	else:
		rover().recall()
		spot = safe_point_for(RoverState.BAY)
	host.state.checkpoint_position = spot


# --- Interaction ---------------------------------------------------------------

func _cost_text() -> String:
	var parts := PackedStringArray()
	for item_id: String in rover().repair_cost():
		parts.append("%d %s (have %d)" % [rover().repair_cost()[item_id], host._db.item(item_id).get("name", item_id).to_lower() + "s",
			host.state.bag.count(item_id)])
	return ", ".join(parts)


func prompt_for(it: Interactable) -> String:
	var rv := rover()
	match it.kind:
		"rover":
			if not rv.unlocked:
				if not host.state.survey.repaired:
					return "Rover · OFFLINE · needs the survey station online first (Lookout ridge)"
				return "[E] Repair rover: fit %s · cells: survey reward, battery station (Lumen Work), or craft from 2 cyan (C)" % _cost_text()
			return "[E] Drive rover"
		"rover_cargo":
			var hold := _hold_text()
			if in_bay():
				return "Rover cargo %s · [E] Unload ore into the ship locker   [C] Take cargo into bag" % hold
			return "Rover cargo %s · [E] Load ore from bag   [C] Take cargo into bag" % hold
	return ""


func _hold_text() -> String:
	var t := RoverState.describe(_cargo_counts(), host._db)
	return "(%s)" % (t if t != "" else "empty")


func _cargo_counts() -> Dictionary:
	var out := {}
	for st in rover().cargo.to_array():
		out[String(st.item_id)] = int(out.get(String(st.item_id), 0)) + int(st.count)
	return out


## Returns true when the interactable was the rover's.
func interact(it: Interactable) -> bool:
	match it.kind:
		"rover":
			if not rover().unlocked:
				_repair()
			else:
				board()
		"rover_cargo":
			if in_bay():
				_unload_to_ship()
			else:
				_load_from_bag()
		_:
			return false
	return true


func _repair() -> void:
	var err := rover().repair(host.state.bag, host.state.survey.repaired)
	if err != "":
		host.hud.show_toast(err, 2.5)
		return
	_refresh()
	SfxSynthScript.play_tone(self, &"lumen_chime")
	host.hud.show_toast("Rover repaired: E at the driver's side to drive. The quarry is east through the forest gap.", 4.0)
	host._autosave("rover_repair")


func _load_from_bag() -> void:
	var moved := rover().load_from(host.state.bag)
	if moved.is_empty():
		var has_ore: bool = host.state.bag.count("ore_cyan") + host.state.bag.count("ore_violet") > 0
		host.hud.show_toast("Rover cargo full: nothing moved" if has_ore else "No ore in your bag to load", 2.0)
		return
	_refresh()
	host.hud.show_toast("Loaded %s into the rover %s" % [RoverState.describe(moved, host._db), _hold_text()], 2.5)
	host._autosave("rover_cargo")


func _unload_to_ship() -> void:
	var r: Dictionary = host.state.deposit_from(rover().cargo)
	if r.moved.is_empty():
		host.hud.show_toast("Rover cargo is empty" if rover().cargo.is_empty() else "Locker cannot take this cargo", 2.0)
		return
	rover().note_unloaded_to_ship(r.moved)
	if host.drone_ctl:
		host.drone_ctl.note_unload(r.moved)
	_refresh()
	SfxSynthScript.play_tone(self, &"deposit")
	host.hud.show_toast("Unloaded %s into the ship locker" % RoverState.describe(r.moved, host._db), 2.5)
	host._autosave("rover_unload")


## C at the cargo hold: everything that fits goes into the bag.
func craft_at_cargo() -> bool:
	var it: Interactable = host.interact_target
	if it == null or it.kind != "rover_cargo":
		return false
	var moved := rover().unload_to(host.state.bag)
	if moved.is_empty():
		host.hud.show_toast("Rover cargo is empty" if rover().cargo.is_empty() else "Bag full: cargo stays in the rover", 2.0)
		return true
	_refresh()
	host.hud.show_toast("Took %s into your bag %s" % [RoverState.describe(moved, host._db), _hold_text()], 2.5)
	host._autosave("rover_cargo")
	return true


## E pressed. While driving it means "get out"; returns true when used.
func handle_interact_key() -> bool:
	if not driving:
		return false
	try_exit()
	return true


func drive_prompt() -> String:
	return "DRIVING %.1f m/s · W gas · S brake/reverse · A/D steer · Shift handbrake · E get out" % absf(speed)


## A craft just used locker ore: the haul loop is done once.
func note_craft() -> void:
	if rover().delivered and not rover().crafted:
		rover().note_crafted()
		host.hud.show_toast("Rover haul complete: hauled ore became a battery cell", 3.0)


# --- Objective / save safety ---------------------------------------------------------

func objective_hint() -> String:
	var rv := rover()
	if not host.state.survey.repaired or rv.crafted:
		return ""
	if driving:
		if rv.cargo.is_empty():
			return "Rover: Drive east through the forest gap to the cyan quarry" if not rv.delivered else ""
		return "Rover: Drive back to the rover bay by the ship"
	if not rv.unlocked:
		return "Rover: Repair the rover at the bay west of the ship (2 battery cells)"
	if not rv.cargo.is_empty():
		if in_bay():
			return "Rover: Unload the cargo into the ship locker (E at the rover's rear)"
		return "Rover: Drive the cargo back to the rover bay by the ship"
	if not rv.delivered:
		if host.state.bag.count("ore_cyan") + host.state.bag.count("ore_violet") > 0 and body.global_position.x > 20.0:
			return "Rover: Load the ore into the rover (E at the rear), then drive back"
		return "Rover: Drive to the cyan quarry east of the camp, mine ore and load it"
	return "Rover: Craft a battery cell at the ship's battery station (C) from the hauled ore"


## Nearest quarry/bay safe point for a position in the quarry area, else null.
func safe_point_for(p: Vector3) -> Variant:
	var near_bay := Vector2(p.x - RoverState.BAY.x, p.z - RoverState.BAY.z).length() < 3.0
	var q := Vector2(p.x, p.z)
	if not (QUARRY_FLOOR.grow(1.0).has_point(q) or HOLLOW_FLOOR.grow(1.0).has_point(q) or Rect2(17.0, 3.0, 4.5, 4.0).has_point(q) or near_bay):
		return null
	var best = null
	var best_d := INF
	for m in quarry_node.get_node("SafePoints").get_children():
		var m_pos: Vector3 = (m as Node3D).global_position
		var d := m_pos.distance_to(p)
		if d < best_d:
			best_d = d
			best = m_pos
	return best


## Named area for QA and debug: bay, passage (fork band past the pond),
## road, pit, hollow, or forest elsewhere.
func zone_of(p: Vector3) -> String:
	var q := Vector2(p.x, p.z)
	if Vector2(p.x - RoverState.BAY.x, p.z - RoverState.BAY.z).length() <= float(cfg("bay_radius", 4.5)):
		return "bay"
	if HOLLOW_FLOOR.has_point(q):
		return "hollow"
	if BOUNDS["QuarryPit"].has_point(q):
		return "pit"
	if BOUNDS["QuarryRoad"].has_point(q):
		return "road"
	if Rect2(9.0, 3.5, 10.0, 3.1).has_point(q):
		return "passage"
	return "forest"


func debug() -> Dictionary:
	var d := rover().to_dict()
	var p := body.global_position
	d["driving"] = driving
	d["speed"] = snappedf(speed, 0.01)
	d["body"] = [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]
	d["body_yaw"] = snappedf(body.rotation.y, 0.001)
	d["in_bay"] = in_bay()
	d["resident"] = resident.keys()
	d["loads"] = loads
	d["unloads"] = unloads
	d["last_block"] = last_block
	d["zone"] = zone_of(p)
	var es = find_exit_spot() if not driving else null
	d["exit_spot"] = [snappedf(es.x, 0.01), snappedf(es.y, 0.01), snappedf(es.z, 0.01)] if es != null else null
	d["distance"] = snappedf(distance_driven, 0.1)
	d["player_hidden"] = not host.player.visible
	d["camera_on_rover"] = host.camera_rig.target == body
	return d
