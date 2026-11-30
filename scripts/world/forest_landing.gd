class_name ForestLanding
extends Node3D
## Phase 1B vertical slice controller (2A/2B hook in via Phase2AController
## and Phase2BController). GameState1B owns every rule and value;
## this node reads input, runs gameplay timers on physics delta, and renders
## the state into the scene (pet, gate, ores, roof, Beacon/Pod, HUD).

const ROLE_ORDER := ["follow", "work"]
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")

## Save file used by the game. Tests point this at a throwaway path.
@export var save_path := SaveService.DEFAULT_PATH
@export var load_save_on_start := true
@export var autosave := true
@export var enemy_ai_enabled := true
@export var hide_os_cursor := true

var state: GameState1B
var saver: SaveService
## True when the save on disk could not be loaded; autosave stays off so the
## original file is preserved until the player chooses New game (F9).
var save_locked := false
var _conflict_action := ""
var _boot_load_pending := false
var _web_save_callback: JavaScriptObject
var load_status := SaveService.Status.NO_SAVE

var interact_target: Interactable
var mining: MiningAction
var mining_node: OreNode
var last_safe_position := Vector3.ZERO
var dying := false

var _down_left := 0.0
var _revive_left := 0.0
var _recover_left := 0.0
var _gate_channel := 0.0
var _thorn_cooldown := 0.0
var _last_hp := 0
var _web_debug_left := 0.0
var _sim_actions: Array[StringName] = []
var _sparks: SpriteFrames
var _db: ContentDB

@onready var player: PlayerController = $Player
@onready var pet: PetController = $Pet
@onready var enemy: PrototypeEnemy = $Enemy
@onready var camera_rig: CameraRig = $CameraRig
@onready var hud: Hud1B = $HUD
@onready var interior: ShipInterior = $Level/Ship/Interior
@onready var gate: ShortcutGate = $Level/Shortcut/Gate
@onready var lever: Interactable = $Level/Shortcut/Lever
@onready var spawn: Marker3D = $Markers/Spawn
@onready var clone_bay: Marker3D = $Markers/CloneBay
@onready var pet_pad: Marker3D = $Markers/PetPad
@onready var pet_work: Marker3D = $Level/Ship/BatteryStation/PetWork
@onready var station_leds: Node3D = $Level/Ship/BatteryStation/Leds
@onready var field_markers: Node3D = $FieldMarkers

var beacon_marker: FieldMarker
var pod_marker: FieldMarker
var released_pod_visual: Node3D
var _route_zones: Array[Node3D] = []
## Phase 2A (nest, boss, eggs, incubator, Emberling): see Phase2AController.
var phase2a: Phase2AController
## Phase 2B (Star Map, Spore moon zone, rebreather): see Phase2BController.
var phase2b: Phase2BController
## Phase 3 forest route (river glade, swim/climb, supplies): ForestRouteController.
var forest_route: ForestRouteController
## Lookout survey route (ridge, parts, station, return ramp): LookoutSurveyController.
var survey_route: LookoutSurveyController
## Phase 4A rover and quarry haul.
var rover_ctl: RoverController
## Phase 4B survey drone, scan site and pin.
var drone_ctl: DroneController
var _enemy_patrol: Array[Vector3] = []


func _enter_tree() -> void:
	InputSetup.ensure_actions()


func _ready() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.querySelector('canvas')?.addEventListener('contextmenu', e => e.preventDefault());", true)
	_db = ContentDB.load_default()
	if not _db.is_valid():
		push_error("1B content invalid: %s" % ", ".join(_db.errors))
	state = GameState1B.new(_db)
	saver = SaveService.new(save_path)
	var m := SpriteManifest.load_phase_1b()
	player.set_camera(camera_rig.camera)
	var orders := ClickOrders.new()
	orders.level = $Level
	orders.gate = gate
	var ramp: Node3D = $Level/Ship/Ramp
	orders.ramp_start = ramp.to_global(Vector3(0, 0, -1.2))
	orders.ramp_end = ramp.to_global(Vector3(0, 0.45, 1.6))
	add_child(orders)
	player.click_orders = orders
	player.visual.add_animations(m, ["player_mine", "player_recover", "player_down", "player_revive"], "player_")
	player.downed.connect(_on_player_downed)
	_sparks = m.build_sprite_frames(["vfx_mining"], "vfx_")
	pet.setup(player, pet_pad, pet_work, camera_rig.camera)
	_enemy_patrol.clear()
	for c in $Markers/EnemyPatrol.get_children():
		_enemy_patrol.append((c as Node3D).global_position)
	enemy.setup(player, camera_rig.camera)
	enemy.reset_at(_enemy_patrol[0], _enemy_patrol)
	enemy.ai_enabled = enemy_ai_enabled
	# Web automation/playtest switch: ?noenemy pauses the bug (like 1A's P key).
	if OS.has_feature("web"):
		_web_save_callback = JavaScriptBridge.create_callback(_on_web_save_lock)
		JavaScriptBridge.get_interface("window").starlitSaveLocked = _web_save_callback
		var q = JavaScriptBridge.eval("window.location.search", true)
		if typeof(q) == TYPE_STRING and String(q).contains("noenemy"):
			enemy.ai_enabled = false
	for z in [$Level/Shortcut/RouteShortcut, $Level/Detour/RouteDetour]:
		_route_zones.append(z)
	phase2a = Phase2AController.new()
	phase2a.name = "Phase2A"
	add_child(phase2a)
	phase2a.setup(self)
	$Level.add_child(preload("res://scenes/world/forest_camp.tscn").instantiate())
	orders.camp_gate = $Level/ForestCamp/Gate/Solid
	phase2b = Phase2BController.new()
	phase2b.name = "Phase2B"
	add_child(phase2b)
	phase2b.setup(self)
	forest_route = ForestRouteController.new()
	forest_route.name = "ForestRouteCtl"
	add_child(forest_route)
	forest_route.setup(self)
	survey_route = LookoutSurveyController.new()
	survey_route.name = "LookoutSurveyCtl"
	add_child(survey_route)
	survey_route.setup(self)
	rover_ctl = RoverController.new()
	rover_ctl.name = "RoverCtl"
	add_child(rover_ctl)
	rover_ctl.setup(self)
	drone_ctl = DroneController.new()
	drone_ctl.name = "DroneCtl"
	add_child(drone_ctl)
	drone_ctl.setup(self)
	if load_save_on_start and saver.has_save():
		_boot_load_pending = true
	else:
		_apply_world()
	if hide_os_cursor and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


# --- Save / load ---------------------------------------------------------

# Serialize the compare-and-write across documents sharing this origin.
func _request_save(action: String) -> void:
	if not _conflict_action.is_empty() and action != "confirm":
		hud.show_toast(saver.last_error, 5.0)
		return
	if OS.has_feature("web"):
		var js := "if (navigator.locks) { navigator.locks.request(%s, () => window.starlitSaveLocked(%s)).catch(() => window.starlitSaveLocked('lock_failed')); true } else { false }"
		if not JavaScriptBridge.eval(js % [JSON.stringify("STARLiT/" + save_path), JSON.stringify(action)], true):
			hud.show_toast("Save failed: browser locking requires HTTPS or localhost", 5.0)
		return
	_commit_action(action)


func _on_web_save_lock(args: Array) -> void:
	if args[0] == "lock_failed":
		hud.show_toast("Save failed: browser could not lock storage", 5.0)
		return
	_commit_action(String(args[0]))


func _commit_action(action: String) -> void:
	var confirm := action == "confirm"
	if confirm:
		action = _conflict_action
		if action.is_empty():
			return
	elif not _conflict_action.is_empty():
		return
	if action == "new":
		new_game(confirm)
	elif action == "new_hardcore":
		new_game(confirm, "hardcore")
	else:
		save_game(action, confirm)


func save_game(reason := "", confirm := false) -> bool:
	if save_locked:
		hud.show_toast("Save is locked: the file on disk could not be loaded. F9 starts a new save.", 4.0)
		return false
	_sync_player_into_state()
	var ok := saver.save(state, false, confirm)
	if ok:
		_conflict_action = ""
	elif saver.last_status == SaveService.Status.CONFLICT:
		_conflict_action = "manual"
	if not ok:
		hud.show_toast("Save failed: %s" % saver.last_error, 4.0)
	elif reason == "manual":
		hud.show_toast("Game saved", 1.5)
	return ok


func _autosave(reason: String) -> void:
	if autosave:
		_request_save(reason)


## Load from disk. On any failure the running game and the file stay as they
## are. Lock autosave when the file cannot be read or validated.
func load_game(at_boot := false) -> SaveService.Status:
	var fresh := GameState1B.new(_db)
	load_status = saver.load_into(fresh)
	if load_status == SaveService.Status.OK:
		# The checkpoint is checked against the zone of the saved planet.
		phase2b.set_zone(fresh.planet_id)
		var recovered := not _supported_checkpoint(fresh.checkpoint_position) \
			or (fresh.planet_id == Phase2BState.HOME and forest_route.unsafe_checkpoint(fresh.checkpoint_position))
		var route_safe = forest_route.safe_point_for(fresh.checkpoint_position) if recovered and fresh.planet_id == Phase2BState.HOME else null
		if route_safe == null and recovered and fresh.planet_id == Phase2BState.HOME:
			# On the survey ramp (streamed) or off the ridge: nearest survey safe point.
			route_safe = survey_route.safe_point_for(fresh.checkpoint_position)
		if route_safe == null and recovered and fresh.planet_id == Phase2BState.HOME:
			# Quarry road/pit or the rover bay: nearest quarry safe point.
			route_safe = rover_ctl.safe_point_for(fresh.checkpoint_position)
		if route_safe != null:
			# In the river or on the ladder: nearest safe point, items kept.
			fresh.checkpoint_position = route_safe
		elif recovered:
			fresh.checkpoint_position = spawn.global_position
			fresh.location = "ship"
		_conflict_action = ""
		state = fresh
		save_locked = false
		_apply_world()
		var msg := "Save loaded: moved to the nearest safe spot" if route_safe != null \
			else ("Save loaded: unsafe checkpoint, returned to ship" if recovered else "Save loaded")
		if rover_ctl.recovered:
			msg += " · Rover recovered to the ship bay"
		hud.show_toast(msg, 3.0)
	else:
		_conflict_action = ""
		save_locked = load_status != SaveService.Status.NO_SAVE
		if at_boot:
			_apply_world()
		hud.show_toast("Could not load save (%s): %s. File kept unchanged. F9 = new game." % [
			SaveService.status_name(load_status), saver.last_error.left(90)], 6.0)
	return load_status


## F9. A rejected file is moved aside (".rejected"), never silently deleted.
func new_game(confirm := false, difficulty := "standard") -> void:
	var fresh := GameState1B.new(_db)
	fresh.p2.difficulty = difficulty
	fresh.checkpoint_position = spawn.global_position
	if not saver.save(fresh, save_locked, confirm):
		if saver.last_status == SaveService.Status.CONFLICT:
			_conflict_action = "new"
		hud.show_toast("Save failed: %s" % saver.last_error, 5.0)
		return
	_conflict_action = ""
	save_locked = false
	state = fresh
	_apply_world()
	hud.show_toast("New game" if difficulty == "standard" else "New HARDCORE game: pets left down are lost", 2.5)


## Chunk streaming distance to `area`: the nearest of the explorer (who
## carries the rover position while driving) and a flying drone.
func stream_distance(area: Rect2) -> float:
	var p := player.global_position
	var q := Vector2(p.x, p.z)
	var d := q.distance_to(q.clamp(area.position, area.end))
	var dp = drone_ctl.stream_point() if drone_ctl else null
	if dp != null:
		var r := Vector2(dp.x, dp.z)
		d = minf(d, r.distance_to(r.clamp(area.position, area.end)))
	return d


func _supported_checkpoint(point: Vector3) -> bool:
	# ZERO is the original SaveV1 start-of-game sentinel.
	if point == Vector3.ZERO:
		return true
	# The rover never counts as floor (it may still stand where it was before a load).
	var query := PhysicsRayQueryParameters3D.create(Vector3(point.x, 6, point.z),
		Vector3(point.x, -1, point.z), ShotResolver.LAYER_WORLD, [rover_ctl.body.get_rid()] if rover_ctl else [])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider in [$Level/Ground, $Level/Ship/Deck, $Level/Ship/Ramp, $Level/ForestRoute/Cliff,
		$Level/ForestRoute/Survey/Ridge, $Level/ForestRoute/Quarry/Floor] \
		and absf(hit.position.y - point.y) <= 0.15


func _sync_player_into_state() -> void:
	state.hp = player.hp
	state.checkpoint_position = player.global_position if state.location == "ship" else last_safe_position
	if dying:
		state.checkpoint_position = clone_bay.global_position
	elif rover_ctl:
		rover_ctl.sync_into_state()


## Make the scene match `state` (load, new game, death).
func _apply_world() -> void:
	mining = null
	mining_node = null
	dying = false
	_down_left = 0.0
	_revive_left = 0.0
	_recover_left = 0.0
	player.movement_locked = false
	player.visual.set_override(&"")
	var pos := state.checkpoint_position
	if pos == Vector3.ZERO:
		pos = spawn.global_position
	player.reset_to(pos)
	player.hp = state.hp
	player.health_changed.emit(player.hp, player.max_hp)
	_last_hp = player.hp
	last_safe_position = pos
	player.set_flashlight(state.flashlight_on)
	pet.set_status(state.pet_status, true)
	gate.set_open(state.shortcut_open)
	if not _enemy_patrol.is_empty():
		enemy.reset_at(_enemy_patrol[0], _enemy_patrol)
	for n in get_tree().get_nodes_in_group("ore_nodes"):
		var ore := n as OreNode
		ore.show_charges(int(state.ore_charges.get(ore.target_id, 0)))
	_sync_field_markers()
	interior.update_roof(player.global_position, true)
	camera_rig.snap_to_target()
	if phase2a:
		phase2a.apply_world()
	if phase2b:
		phase2b.apply_world()
	if forest_route:
		forest_route.apply_world()
	if survey_route:
		survey_route.apply_world()
	if rover_ctl:
		rover_ctl.apply_world()
	if drone_ctl:
		drone_ctl.apply_world()


# --- Per frame -----------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _boot_load_pending:
		_boot_load_pending = false
		load_game(true)
	if dying:
		_tick_death(delta)
		_publish(delta)
		return
	var ev := state.tick(delta)
	if ev.produced > 0:
		hud.show_toast("Battery station: %d cell(s) ready" % state.station.stored, 2.0)
	if ev.auto_cell:
		hud.show_toast("Flashlight swapped in a fresh cell (%d left)" % state.bag.count("battery"), 2.0)
	if ev.flashlight_empty:
		hud.show_toast("Flashlight empty. Q inserts a cell; the station makes more.", 3.0)
	if player.flashlight_on != state.flashlight_on:
		player.set_flashlight(state.flashlight_on)

	# The rover moves first: while driving it carries the explorer, so the
	# location, chunk streamers and checks below all see the vehicle position.
	rover_ctl.tick(delta)
	drone_ctl.tick(delta)
	var ppos := player.global_position
	var trip_was_active: bool = state.trip.active
	state.set_location("ship" if interior.on_ship(ppos) else "planet")
	if not trip_was_active and state.trip.active:
		var job := state.pet_role()
		hud.show_toast("Trip %d started · Lumen: %s" % [state.trips.size() + 1,
			"no job (resting on ship)" if job == "none" else job.to_upper()], 2.5)
	for z in _route_zones:
		if state.planet_id == Phase2BState.HOME and _in_box(z, ppos):
			state.note_route(String(z.get_meta("route")))
	interior.update_roof(ppos)

	_tick_thorns(delta)
	_tick_gate(delta)
	_tick_mining(delta)
	_tick_recover(delta)
	phase2a.tick(delta, ev)
	phase2b.tick(delta)
	forest_route.tick(delta)
	survey_route.tick(delta)
	_track_safe_position()
	if pet.status != state.pet_status:
		pet.set_status(state.pet_status)
	_update_leds()
	_handle_input()
	_update_interaction()
	if beacon_marker:
		beacon_marker.update_prompt(interact_target == beacon_marker, delta)
	if pod_marker:
		pod_marker.update_prompt(interact_target == pod_marker, delta)
	_last_hp = player.hp
	_publish(delta)


func _process(_delta: float) -> void:
	hud.set_reticle(get_viewport().get_mouse_position(), player.aim_blocked)
	hud.refresh(state, player, _objective_text(), _prompt_text(), "pos %.1f %.1f %.1f · %s · FPS %d" % [
		player.global_position.x, player.global_position.y, player.global_position.z,
		state.location, Engine.get_frames_per_second()])


func _objective_text() -> String:
	# Beacon and pet rescues outrank the survey and River Glade hints.
	if state.planet_id == Phase2BState.HOME and state.beacon == null and state.pet_status != GameState1B.STATUS_IN_POD \
			and state.p2.ember_status() != Phase2AState.STATUS_CRITICAL and state.p2.ember_status() != Phase2AState.STATUS_IN_POD:
		var survey_hint := survey_route.objective_hint()
		if not survey_hint.is_empty():
			return survey_hint
		var rover_hint := rover_ctl.objective_hint()
		# Phase 4B: once the rover runs, the drone survey leads unless the
		# rover has cargo aboard or a delivered haul still waits for its craft.
		var rv := state.rover
		if rv.unlocked and rv.cargo.is_empty() and not (rv.delivered and not rv.crafted):
			var drone_hint := drone_ctl.objective_hint()
			if not drone_hint.is_empty():
				return drone_hint
		if not rover_hint.is_empty():
			return rover_hint
		var hint := forest_route.objective_hint()
		if not hint.is_empty():
			return hint
	return state.objective()


func _in_box(n: Node3D, p: Vector3) -> bool:
	var size: Vector3 = n.get_meta("size", Vector3.ONE)
	var l := n.global_transform.affine_inverse() * p
	return absf(l.x) <= size.x * 0.5 and absf(l.z) <= size.z * 0.5


func _track_safe_position() -> void:
	# Driving: RoverController keeps last_safe_position on a checked exit spot.
	if player.in_vehicle or not player.is_on_floor() or player.traverse != "walk":
		return
	for t in get_tree().get_nodes_in_group("thorns"):
		if t.can_process() and (t as ThornPatch).contains(player.global_position):
			return
	last_safe_position = player.global_position


# --- Thorns (flashlight) ---------------------------------------------------

func _tick_thorns(delta: float) -> void:
	_thorn_cooldown = maxf(0.0, _thorn_cooldown - delta)
	var in_unlit := false
	for t in get_tree().get_nodes_in_group("thorns"):
		var patch := t as ThornPatch
		if not patch.can_process():
			continue
		var lit := patch.is_lit_by(player.flashlight, state.flashlight_on)
		patch.set_lit(lit)
		if not lit and patch.contains(player.global_position):
			in_unlit = true
	player.speed_scale = float(_db.tune("thorns.slow_factor", 0.45)) if in_unlit else 1.0
	if in_unlit and _thorn_cooldown <= 0.0 and not player.is_down and not player.in_vehicle:
		_thorn_cooldown = float(_db.tune("thorns.damage_interval_s", 1.2))
		player.take_hit(int(_db.tune("thorns.damage", 1)), player.global_position)
		hud.show_toast("Thorns! Shine the flashlight on them to make them curl back.", 2.0)


# --- Shortcut gate (Lumen's light) ---------------------------------------------

func _tick_gate(delta: float) -> void:
	if gate.is_open != state.shortcut_open:
		gate.set_open(state.shortcut_open)
	if state.shortcut_open or state.pet_status != GameState1B.STATUS_FOLLOWING or state.planet_id != Phase2BState.HOME:
		_gate_channel = 0.0
		return
	var d := Vector2(pet.global_position.x - gate.global_position.x, pet.global_position.z - gate.global_position.z).length()
	if d <= float(_db.tune("pet.gate_range_m", 3.5)):
		if _gate_channel == 0.0:
			pet.play_light()
		_gate_channel += delta
		if _gate_channel >= float(_db.tune("pet.light_channel_s", 0.3)):
			open_shortcut("pet")
	else:
		_gate_channel = 0.0


func open_shortcut(by: String) -> void:
	state.shortcut_open = true
	gate.set_open(true, by)
	hud.show_toast("Lumen's light opened the shortcut" if by == "pet" else "Vine lever pulled: shortcut open", 2.5)


# --- Mining --------------------------------------------------------------

func start_mining(ore: OreNode) -> void:
	if mining != null:
		return
	mining = MiningAction.new(ore.target_id, float(_db.tune("mining.hit_ms", 250)), float(_db.tune("mining.total_ms", 510)))
	mining_node = ore
	player.movement_locked = true
	player.velocity = Vector3.ZERO
	player.visual.set_override(&"mine")


func _tick_mining(delta: float) -> void:
	if mining == null:
		return
	# Cancel before the strike: hit by an enemy/thorns, out of range, or moving away.
	var hurt := player.hp < _last_hp
	var out_of_range := mining_node == null or mining_node.distance_from(player.global_position) > mining_node.range_m + 0.4
	var moving := _move_input().length() > 0.3
	if (hurt or out_of_range or moving) and mining.cancel():
		hud.show_toast("Mining interrupted", 1.2)
		_end_mining()
		return
	var r := mining.tick(delta)
	if r == MiningAction.Result.HIT:
		var res := state.mine_hit(mining.node_id)
		var spark_pos := mining_node.global_position + Vector3(0, 0.55, 0.35)
		_spawn_spark(spark_pos)
		var is_violet := mining_node.item_id == "ore_violet"
		var spark_col := Color(0.75, 0.45, 1.0, 0.9) if is_violet else Color(0.30, 0.96, 1.0, 0.9)
		ActionJuice.spawn_burst(self, spark_pos, spark_col, 10, 2.6, 0.13, 0.35)
		SfxSynthScript.play_tone(self, &"ore_hit")
		if res == "":
			var item := String(_db.ore_node(mining.node_id).item_id)
			hud.show_toast("+1 %s" % _db.item(item).get("name", item), 1.2)
		else:
			hud.show_toast(res, 1.5)
		mining_node.show_charges(int(state.ore_charges.get(mining.node_id, 0)))
		if mining_node.has_meta("scan_site"):
			drone_ctl.style_site(mining_node)
	if mining.finished:
		_end_mining()


func _end_mining() -> void:
	mining = null
	mining_node = null
	player.movement_locked = false
	player.visual.set_override(&"")


func _spawn_spark(at: Vector3) -> void:
	var fx := AnimatedSprite3D.new()
	SpriteFx.configure_fx(fx, true, 0.006)
	fx.sprite_frames = _sparks
	fx.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fx.no_depth_test = true
	fx.render_priority = 8
	add_child(fx)
	fx.global_position = at
	fx.animation_finished.connect(fx.queue_free)
	fx.play(&"mining")


# --- Recover pose ----------------------------------------------------------

func _play_recover_pose() -> void:
	_recover_left = 0.34
	player.movement_locked = true
	player.visual.set_override(&"recover")


func _tick_recover(delta: float) -> void:
	if _recover_left <= 0.0:
		return
	_recover_left -= delta
	if _recover_left <= 0.0:
		player.movement_locked = false
		player.visual.set_override(&"")


# --- Death (Standard) ------------------------------------------------------

func _on_player_downed() -> void:
	rover_ctl.force_exit()
	drone_ctl.stow_now()
	player.click_orders.cancel()
	if dying:
		return
	if mining:
		mining.cancel()
		_end_mining()
	dying = true
	_down_left = float(_db.tune("death.down_s", 1.2))
	player.movement_locked = true
	player.visual.set_override(&"down")
	hud.show_toast("You went down...", 1.5)


func _tick_death(delta: float) -> void:
	if _down_left > 0.0:
		_down_left -= delta
		if _down_left <= 0.0:
			_finish_death()
		return
	if _revive_left > 0.0:
		_revive_left -= delta
		if _revive_left <= 0.0:
			dying = false
			player.movement_locked = false
			player.visual.set_override(&"")


func _finish_death() -> void:
	var pet_ground := _ground_point(pet.global_position)
	var result := state.die(last_safe_position, pet_ground, clone_bay.global_position, phase2a.ember_ground())
	player.reset_to(clone_bay.global_position)
	_last_hp = player.hp
	player.set_flashlight(false)
	pet.set_status(state.pet_status, true)
	_sync_field_markers()
	interior.update_roof(player.global_position, true)
	camera_rig.snap_to_target()
	player.movement_locked = true
	player.visual.set_override(&"revive")
	_revive_left = 0.27
	var msg := "Revived at the Clone Bay with your basic tools."
	match result.beacon:
		"created":
			msg += " Field items dropped in a Beacon."
		"kept":
			msg += " Your old Beacon is still out there, so this run's items stay with you."
	if result.pod:
		msg += " Lumen is safe in a stasis pod where you fell."
	msg += phase2a.after_player_death(result)
	hud.show_toast(msg, 6.0)
	_autosave("death")


func _ground_point(p: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 6.0, ShotResolver.LAYER_WORLD)
	var r := space.intersect_ray(q)
	if r.is_empty() or r.normal.y < 0.7 or absf(r.position.y - last_safe_position.y) > 0.6:
		return last_safe_position
	return r.position


func _sync_field_markers() -> void:
	if state.beacon != null:
		if beacon_marker == null:
			beacon_marker = FieldMarker.new()
			beacon_marker.name = "Beacon"
			beacon_marker.kind = "beacon"
			beacon_marker.asset_key = "forest/beacon"
			beacon_marker.light_color = Color(0.32, 0.94, 1.0)
			beacon_marker.prompt = "Recover Beacon"
			field_markers.add_child(beacon_marker)
		beacon_marker.global_position = state.beacon.position
		var n := 0
		for s in state.beacon.loot:
			n += int(s.count)
		beacon_marker.set_text("BEACON · %d" % n)
	elif beacon_marker != null:
		beacon_marker.queue_free()
		beacon_marker = null
	if state.pod_position != null:
		if pod_marker == null:
			pod_marker = FieldMarker.new()
			pod_marker.name = "Pod"
			pod_marker.kind = "pod"
			pod_marker.asset_key = "ship/stasis_pod"
			pod_marker.light_color = Color(0.28, 0.96, 1.0)
			pod_marker.prompt = "Open stasis pod (Lumen)"
			field_markers.add_child(pod_marker)
		pod_marker.global_position = state.pod_position
		pod_marker.set_text("POD · LUMEN")
	elif pod_marker != null:
		pod_marker.queue_free()
		pod_marker = null
	if state.pod_position == null and state.released_pod_position != null:
		if released_pod_visual == null or not is_instance_valid(released_pod_visual):
			released_pod_visual = FieldMarker.make_open_pod_shell()
			field_markers.add_child(released_pod_visual)
		released_pod_visual.global_position = state.released_pod_position
	elif released_pod_visual != null and is_instance_valid(released_pod_visual):
		released_pod_visual.queue_free()
		released_pod_visual = null


# --- Input & interaction ---------------------------------------------------

## Test hook: queue an action as if its key had just been pressed.
func sim_press(action: StringName) -> void:
	_sim_actions.append(action)


func _pressed(action: StringName) -> bool:
	return _sim_actions.has(action) or Input.is_action_just_pressed(action)


func _move_input() -> Vector2:
	if player.use_sim_input:
		return player.sim_move
	return Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")


func _handle_input() -> void:
	if phase2b.map_open:
		phase2b.handle_map_input(_pressed)
		_sim_actions.clear()
		return
	if _pressed(&"flashlight"):
		var want := not state.flashlight_on
		var on := state.set_flashlight(want)
		player.set_flashlight(on)
		if want and not on:
			hud.show_toast("Flashlight empty. Get cells at the battery station (Work) or craft one (C).", 3.0)
	if _pressed(&"use_battery"):
		if state.use_battery():
			hud.show_toast("Cell inserted: flashlight %ds" % int(state.flashlight_charge), 1.5)
		else:
			hud.show_toast("No cell to insert" if state.bag.count("battery") == 0 else "Flashlight already full", 1.5)
	if _pressed(&"save_game"):
		_request_save("manual")
	if _pressed(&"load_game"):
		load_game()
	if _pressed(&"new_game"):
		_request_save("new")
	if _pressed(&"new_game_hardcore"):
		_request_save("new_hardcore")
	if _pressed(&"confirm_overwrite"):
		_request_save("confirm")
	if _pressed(&"toggle_debug"):
		hud.toggle_debug()
	if _pressed(&"craft"):
		craft_at_station()
	drone_ctl.handle_input(_pressed)
	if _pressed(&"interact") and not rover_ctl.handle_interact_key() and not drone_ctl.handle_interact_key():
		interact()
	phase2a.handle_input(_pressed)
	forest_route.handle_input(_pressed)
	_sim_actions.clear()


func craft_at_station() -> void:
	if rover_ctl.driving or drone_ctl.flying() or rover_ctl.craft_at_cargo():
		return
	if phase2a.craft_at_incubator():
		return
	if interact_target and interact_target.kind == "camp_trader":
		_use_camp("camp_trade")
		return
	if forest_route.craft_at_camp():
		return
	if phase2b.craft_at_pet_pad():
		return
	var st := get_node("Level/Ship/BatteryStation/Use") as Interactable
	if not st.can_use_from(player.global_position, player.aim_dir):
		hud.show_toast("Craft at the battery station", 1.5)
		return
	var locker_cyan := state.locker.count("ore_cyan")
	var err := state.craft("craft_battery")
	if err == "":
		hud.show_toast("Crafted 1 battery cell from 2 cyan ore", 2.0)
		if state.locker.count("ore_cyan") < locker_cyan:
			rover_ctl.note_craft()
			drone_ctl.note_craft()
		_autosave("craft")
	else:
		hud.show_toast(err, 1.5)


func _update_interaction() -> void:
	interact_target = null
	# Swimming and climbing: no E targets (the ladder is used from either end).
	# Driving: E means "get out".
	if mining != null or player.movement_locked or player.traverse != "walk" or player.in_vehicle or player.remote_control:
		return
	var best_d := INF
	for n in get_tree().get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it == null or not it.can_use_from(player.global_position, player.aim_dir):
			continue
		if it.kind == "gate_lever" and player.global_position.z > gate.global_position.z - 0.3:
			continue
		# Prefer what you aim at: distance shrinks by up to 40% when facing it.
		var d := it.distance_from(player.global_position)
		var to := it.global_position - player.global_position
		to.y = 0.0
		if to.length() > 0.05:
			d *= 1.0 - 0.4 * maxf(0.0, player.aim_dir.dot(to.normalized()))
		if d < best_d:
			best_d = d
			interact_target = it
	survey_route.clear_confirm_if_away(interact_target)


func _prompt_text() -> String:
	if rover_ctl.driving:
		return rover_ctl.drive_prompt()
	if drone_ctl.flying():
		return drone_ctl.drive_prompt()
	if mining != null:
		return "Mining..."
	if interact_target == null:
		return ""
	if interact_target.kind.begins_with("camp_"):
		return "%s camp · %s" % [state.camp.standing(), _camp_prompt(interact_target.kind)]
	var p2_prompt := phase2a.prompt_for(interact_target)
	if p2_prompt != "":
		return p2_prompt
	var p2b_prompt := phase2b.prompt_for(interact_target)
	if p2b_prompt != "":
		return p2b_prompt
	var drone_prompt := drone_ctl.prompt_for(interact_target)
	if drone_prompt != "":
		return drone_prompt
	var rover_prompt := rover_ctl.prompt_for(interact_target)
	if rover_prompt != "":
		return rover_prompt
	var survey_prompt := survey_route.prompt_for(interact_target)
	if survey_prompt != "":
		return survey_prompt
	var route_prompt := forest_route.prompt_for(interact_target)
	if route_prompt != "":
		return route_prompt
	match interact_target.kind:
		"station":
			var s := state.station
			if s.stored > 0:
				return "[E] Take %d battery cell(s)   [C] Craft cell (2 cyan)" % s.stored
			return "[C] Craft cell (2 cyan)   Station: %s" % ("working" if s.running else "needs Lumen on Work")
		"locker":
			return "[E] Deposit ore in cargo"
		"pet_pad":
			return "[E] Set Lumen to %s (now: %s)%s" % [_next_role().to_upper(), state.pet_role().to_upper(), phase2b.pet_pad_hint()]
		"gate_lever":
			return "[E] Pull vine lever (open shortcut)"
		"beacon":
			return "[E] Recover Beacon items"
		"pod":
			return "[E] Open stasis pod"
	return "[E] %s" % interact_target.prompt


## Camp prompts follow the saved camp state (powered / claimed / looted).
func _camp_prompt(kind: String) -> String:
	var c := state.camp
	match kind:
		"camp_generator":
			if c.powered:
				return "Generator running"
			return "Hostile: no repairs" if c.looted else "[E] Repair generator (2 cyan)"
		"camp_trader":
			if c.looted:
				return "Hostile: no rewards or trade"
			if not c.powered:
				return "Repair the generator to trade"
			return "[C] Trade 1 cyan for 1 cell" if c.claimed else "[E] Claim 2 cells   [C] Trade 1 cyan"
		"camp_cache":
			return "Cache empty" if c.looted else "[E] Raid cache for 3 cells (turns camp hostile)"
	return ""


func _use_camp(action: String) -> void:
	if state.planet_id != Phase2BState.HOME:
		return
	var error := state.camp.act(action, state.bag)
	if not error.is_empty():
		hud.show_toast(error, 3.0)
		return
	sync_camp_gate()
	var messages := {"camp_generator": "Generator powered. Shortcut open.", "camp_trader": "Received 2 cells.",
		"camp_trade": "Traded 1 cyan for 1 cell.", "camp_cache": "Took 3 cells. Camp is hostile."}
	hud.show_toast(messages[action], 3.0)
	_autosave("camp")


func sync_camp_gate() -> void:
	var barrier := $Level/ForestCamp/Gate as StaticBody3D
	barrier.visible = not state.camp.powered
	barrier.get_node("Solid").set_deferred("disabled", state.camp.powered)


func _next_role() -> String:
	return "work" if state.pet_status == GameState1B.STATUS_FOLLOWING else "follow"


func interact() -> void:
	if interact_target == null:
		return
	var it := interact_target
	if it.kind.begins_with("camp_"):
		_use_camp(it.kind)
		return
	if phase2a.interact(it):
		return
	if phase2b.interact(it):
		return
	if drone_ctl.interact(it):
		return
	if rover_ctl.interact(it):
		return
	if survey_route.interact(it):
		return
	if forest_route.interact(it):
		return
	match it.kind:
		"ore":
			start_mining(it as OreNode)
		"station":
			var got := state.collect_station()
			if got > 0:
				hud.show_toast("Took %d battery cell(s)" % got, 1.5)
				_autosave("collect")
			elif state.station.stored > 0:
				hud.show_toast("Bag full: cells stay at the station", 2.0)
			else:
				hud.show_toast("No cells yet. Lumen on Work makes them; C crafts one from 2 cyan.", 2.5)
		"locker":
			var r := state.deposit()
			drone_ctl.note_unload(r.moved)
			if r.moved.is_empty():
				hud.show_toast("Nothing to deposit (bring ore)", 1.5)
			elif r.trip_completed:
				SfxSynthScript.play_tone(self, &"deposit")
				var t: Dictionary = state.trips[-1]
				hud.show_toast("Trip %d complete: %s via %s in %ds" % [state.trips.size(), String(t.role).to_upper(),
					"/".join(t.routes) if not t.routes.is_empty() else "open ground", int(t.duration_ms / 1000)], 5.0)
				_autosave("trip")
			else:
				SfxSynthScript.play_tone(self, &"deposit")
				hud.show_toast("Deposited ore", 1.5)
				_autosave("deposit")
		"pet_pad":
			var role := _next_role()
			var err := state.assign_role(role, state.location == "ship")
			if err != "":
				hud.show_toast(err, 2.0)
			else:
				SfxSynthScript.play_tone(self, &"lumen_chime")
				pet.set_status(state.pet_status)
				gate.set_open(state.shortcut_open)
				hud.show_toast("Lumen: %s" % ("FOLLOW. Its mint light opens the dark shortcut; the station stops."
					if role == "follow" else "WORK. It makes battery cells for your flashlight; the shortcut stays sealed."), 4.0)
				_autosave("role")
		"gate_lever":
			if not state.shortcut_open:
				open_shortcut("lever")
		"beacon":
			var rec := state.recover_beacon()
			_play_recover_pose()
			if beacon_marker:
				beacon_marker.play_recover()
			if rec.cleared:
				hud.show_toast("Beacon recovered", 2.0)
			elif rec.moved.is_empty():
				hud.show_toast("Bag full: nothing taken. Beacon keeps %d item(s)" % rec.remaining, 2.5)
			else:
				hud.show_toast("Bag full: took what fits, Beacon keeps %d item(s)" % rec.remaining, 2.5)
			_sync_field_markers()
			_autosave("beacon")
		"pod":
			if state.release_pod():
				_play_recover_pose()
				if pod_marker:
					pod_marker.play_recover()
				pet.set_status(state.pet_status, true)
				hud.show_toast("Lumen is back and following you", 2.0)
				_sync_field_markers()
				if released_pod_visual and is_instance_valid(released_pod_visual):
					released_pod_visual.visible = false
					var rtw := released_pod_visual.create_tween()
					rtw.tween_interval(1.12)
					rtw.tween_property(released_pod_visual, "visible", true, 0.0)
				_autosave("pod")


func _update_leds() -> void:
	for i in station_leds.get_child_count():
		var led := station_leds.get_child(i) as MeshInstance3D
		var mat := led.material_override as StandardMaterial3D
		if mat == null:
			mat = StandardMaterial3D.new()
			mat.emission_enabled = true
			led.material_override = mat
		var lit := i < state.station.stored
		var c := Color(0.4, 1.0, 0.6) if lit else (Color(1.0, 0.6, 0.2) if state.station.running else Color(0.25, 0.25, 0.3))
		mat.albedo_color = c
		mat.emission = c
		mat.emission_energy_multiplier = 2.5 if lit else (0.8 if state.station.running else 0.1)


# --- Web / automation ------------------------------------------------------

func debug_state() -> Dictionary:
	var cam := camera_rig.camera
	var points := {}
	var screen := {}
	for n in get_tree().get_nodes_in_group("interactables"):
		var it := n as Interactable
		var key := it.target_id if it.target_id != "" else it.kind
		if it.kind == "beacon" or it.kind == "pod":
			key = it.kind
		points[key] = _vec(it.global_position)
		screen[key] = _v2(cam.unproject_position(it.global_position + Vector3.UP * 0.5))
	return {
		"pos": _vec(player.global_position),
		"screen": _v2(cam.unproject_position(player.global_position + Vector3.UP * 0.9)),
		"hp": player.hp,
		"location": state.location,
		"roof_visible": interior.roof.visible if interior.roof else null,
		"roof_alpha": snappedf(interior.roof_alpha, 0.01),
		"pet": state.pet_status,
		"pet_pos": _vec(pet.global_position),
		"pet_anim": String(pet.current_animation()),
		"station": state.station.to_dict(),
		"flashlight": {"on": state.flashlight_on, "charge": snappedf(state.flashlight_charge, 0.1)},
		"bag": state.bag.to_array(),
		"locker": state.locker.to_array(),
		"trips": state.trips,
		"trip": state.trip,
		"shortcut_open": state.shortcut_open,
		"beacon": state.beacon != null,
		"pod": state.pod_position != null,
		"released_pod": released_pod_visual != null and is_instance_valid(released_pod_visual),
		"objective": _objective_text(),
		"prompt": _prompt_text(),
		"toast": hud.toast_text(),
		"anim": String(player.visual.current),
		"dying": dying,
		"mining": mining != null,
		"save_locked": save_locked,
		"points": points,
		"points_screen": screen,
		"enemy_ai": enemy.ai_enabled,
		"p2": phase2a.debug(),
		"p2b": phase2b.debug(),
		"route": forest_route.debug(),
		"survey": survey_route.debug(),
		"rover": rover_ctl.debug(),
		"drone": drone_ctl.debug(),
		"camp": {"standing": state.camp.standing(), "powered": state.camp.powered, "claimed": state.camp.claimed,
			"looted": state.camp.looted, "gate_open": ($Level/ForestCamp/Gate/Solid as CollisionShape3D).disabled},
		"game_time_s": snappedf(state.game_time_ms / 1000.0, 0.1),
		"fps": Engine.get_frames_per_second(),
	}


func _vec(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


func _v2(v: Vector2) -> Array:
	return [snappedf(v.x, 0.1), snappedf(v.y, 0.1)]


func _publish(delta: float) -> void:
	if not OS.has_feature("web"):
		return
	_web_debug_left -= delta
	if _web_debug_left > 0.0:
		return
	_web_debug_left = 0.2
	JavaScriptBridge.eval("window.__starlit = %s;" % JSON.stringify(debug_state()), true)
