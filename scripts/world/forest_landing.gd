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
@export var show_title_on_boot := true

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
var _pod_action: MiningAction          # Phase 4N timed pod harvest
var planet_ctl: PlanetController       # Phase 4N living planet (weather, light, hints)
var menu_ui: MainMenuOverlay           # Phase 4Q Main Menu, Settings, Story & Tips
var title_screen: TitleScreen          # Sprint 1 Minecraft-style Title Screen
var occlusion_ctl: OcclusionFadeController # Sprint 1 Universal Camera-to-Player Occlusion Fade
var wrap_ctl: WorldWrapController           # Sprint 2 seamless toroidal overworld (WorldWrap)
var music: MusicDirector4V             # Phase 4V music contexts + biome ambience (Music / Ambient buses)
var _pod_target: Interactable
var last_safe_position := Vector3.ZERO
var pods_repaired := 0                 # 4X-fix P1-A: saved pods moved off a thorn patch on load (counter for tests)
var ember_pods_repaired := 0           # 4Y: saved Emberling pods moved off a thorn patch on load (counter for tests)
var dying := false

var _down_left := 0.0
var _revive_left := 0.0
var _recover_left := 0.0
var _gate_channel := 0.0
var _thorn_cooldown := 0.0
var _low_lamp_warned := false
var _last_live_hp := -1
var _hurt_left := 0.0
var _last_hp := 0
var _web_debug_left := 0.0
var _sim_actions: Array[StringName] = []
var _sparks: SpriteFrames
var _db: ContentDB
## Phase 4W-05A: single authoritative pause & modal ownership state (no competing pause manager).
## _pause_owners holds explicit true-pause tokens (&"esc_menu", &"star_map", &"focus_lost") driving SceneTree.paused.
## _modal_owners holds non-pausing blocking UI tokens (&"phase4j_ui", &"dialogue_ui", &"civ_ui", &"beacon_panel").
var _pause_owners: Dictionary = {}
var _modal_owners: Dictionary = {}
var _pause_driver: Node
var _tree_paused_by_host := false
var _last_phys_frame := -1
var _last_proc_frame := -1


class _PauseDriver extends Node:
	var _host: WeakRef

	func _init(p_host: ForestLanding) -> void:
		_host = weakref(p_host)
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _physics_process(delta: float) -> void:
		var h := _host.get_ref() as ForestLanding
		if h != null and h.is_inside_tree() and h.get_tree().paused and h._tree_paused_by_host and h._last_phys_frame != Engine.get_physics_frames():
			h._physics_process_paused(delta)

	func _process(delta: float) -> void:
		var h := _host.get_ref() as ForestLanding
		if h != null and h.is_inside_tree() and h.get_tree().paused and h._tree_paused_by_host and h._last_proc_frame != Engine.get_process_frames():
			h._process_paused(delta)

	func _input(event: InputEvent) -> void:
		var h := _host.get_ref() as ForestLanding
		if h != null and h.is_inside_tree() and h.get_tree().paused and h._tree_paused_by_host:
			h._input(event)

	func _exit_tree() -> void:
		var h := _host.get_ref() as ForestLanding
		if get_tree() != null and get_tree().paused and (h == null or h._tree_paused_by_host):
			get_tree().paused = false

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
var guardian_ctl: GuardianController
var outpost_ctl: OutpostController
var industry_ctl: IndustryController
var frontier_ctl: FrontierController
## Phase 4T world exploration (features, discoveries, shortcuts, waypoints).
var exploration_ctl: ExplorationController4T
var beacon_ctl: BeaconController4U
## Sprint 3: farming, water, cooking (Farm Plots, collectors, Field Stove, galley, shore water).
var farm_ctl: FarmingController
var habitat_ctl: HabitatControllerS14
var survival_rules := ""
## Sprint 6: ground digging, mine shafts and the L-1 return ladder (DigWorldS6 rules in state.dig6).
var dig_ctl: DigControllerS6
## Sprint 8: megafauna symbiosis (bait, Sealed Basalt Monoliths, Titan canopy harvest, L-1 tremors). Rules: state.symb8.
var symb_ctl: SymbiosisControllerS8
## Sprint 9: bioluminescent weather (glow, spore mist, motes, HUD badge, toasts). Rules: state.weather9.
var weather_ctl: WeatherControllerS9
## Sprint 10: Field Journal ([F1]), Scan Pulse ([`]), Planet Loop + Antipodal Waystone. Rules: state.journal10.
var journal_ctl: JournalControllerS10
## Sprint 11 Calm Planet: camera zoom / rotate, the walk-in camp home.
var cam_ctl: CameraControlS11
var home_ctl: HomeControllerS11
var space_art: SpaceArtControllerS13
var finale: FinaleS15
var _world_pixel_filter: CanvasLayer
var utility_ctl: UtilityController4S
var cave_ctl: CaveController
var ug_ctl: UndergroundController
var harvest_ctl: HarvestController
var companion_ctl: CompanionController
var phase4j_ui: Phase4JUI
## Phase 4O settlements + NPCs (scene) and the NPC dialogue / trade window.
var settlement_ctl: SettlementController
var dungeon_ctl: DungeonController
var defense_ctl: DefenseController
var construction_ctl: ConstructionController
var spaceship_ctl: SpaceshipController
## Phase 4W-04: explicit recovery at the Clone Bay (rules in ShipRest; the [E] point is built in _build_ship_rest_point).
var ship_rest: ShipRest
var _ship_rest_point: Interactable
var dialogue_ui: DialoguePanel
var civ_ui: CivPanel
var build_sha := "local"
var build_short_sha := "local"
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
	var study := SpriteManifest.study_id()
	if SpriteManifest.review_id() != "" and save_path == SaveService.DEFAULT_PATH:
		save_path = "user://field_review_%s.json" % study
	_world_pixel_filter = CanvasLayer.new()
	_world_pixel_filter.layer = -1
	add_child(_world_pixel_filter)
	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pixel_material := ShaderMaterial.new()
	pixel_material.shader = preload("res://shaders/quarter_pixel.gdshader")
	surface.material = pixel_material
	_world_pixel_filter.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.querySelector('canvas')?.addEventListener('contextmenu', e => e.preventDefault());", true)
	_db = ContentDB.load_default()
	if not _db.is_valid():
		push_error("1B content invalid: %s" % ", ".join(_db.errors))
	state = GameState1B.new(_db)
	state.habitat.enabled = space_survival_at_start()
	saver = SaveService.new(save_path)
	var m := SpriteManifest.load_phase_1b()
	# Enforce 3/4 oblique orthographic camera in the main game (F5 & Web) across loads, cave & rover transitions.
	camera_rig.pitch_deg = -36.0
	camera_rig.yaw_deg = -18.0
	camera_rig.distance = 28.0
	camera_rig.ortho_size = 10.8
	camera_rig.look_offset = Vector3(0.0, 0.75, -1.1)
	camera_rig.apply_projection()
	player.set_camera(camera_rig.camera)
	var orders := ClickOrders.new()
	orders.level = $Level
	orders.gate = gate
	orders.water_check = func(wp: Vector3) -> bool: return not is_nan(player.water_float_y(wp))
	orders.feedback_cb = func(msg: String) -> void: hud.show_toast(msg, 1.8)
	var ramp: Node3D = $Level/Ship/Ramp
	orders.ramp_start = ramp.to_global(Vector3(0, 0, -1.2))
	orders.ramp_end = ramp.to_global(Vector3(0, 0.45, 1.6))
	add_child(orders)
	player.click_orders = orders
	player.visual.add_animations(m, ["player_mine", "player_recover", "player_down", "player_revive"], "player_")
	player.downed.connect(_on_player_downed)
	player.mine_requested.connect(_on_mine_requested)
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
	# Sprint 13: space sky + starlight before Phase2B snapshots the forest environment.
	space_art = SpaceArtControllerS13.new()
	add_child(space_art)
	space_art.setup_atmosphere(self)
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
	guardian_ctl = GuardianController.new()
	guardian_ctl.name = "GuardianCtl"
	add_child(guardian_ctl)
	guardian_ctl.setup(self)
	outpost_ctl = OutpostController.new()
	outpost_ctl.name = "OutpostCtl"
	add_child(outpost_ctl)
	outpost_ctl.setup(self)
	industry_ctl = IndustryController.new()
	add_child(industry_ctl)
	industry_ctl.setup(self)
	frontier_ctl = FrontierController.new()
	frontier_ctl.name = "FrontierCtl"
	add_child(frontier_ctl)
	frontier_ctl.setup(self)
	exploration_ctl = ExplorationController4T.new()
	exploration_ctl.name = "ExplorationCtl"
	add_child(exploration_ctl)
	exploration_ctl.setup(self)
	beacon_ctl = BeaconController4U.new()
	add_child(beacon_ctl)
	beacon_ctl.setup(self)
	farm_ctl = FarmingController.new()
	add_child(farm_ctl)
	farm_ctl.setup(self)
	dig_ctl = DigControllerS6.new()
	add_child(dig_ctl)
	dig_ctl.setup(self)
	symb_ctl = SymbiosisControllerS8.new()
	add_child(symb_ctl)
	symb_ctl.setup(self)
	# Sprint 6: the landing's rock cliffs, ridges and rock walls are climbable (Shift + walk into them).
	for b in find_children("*", "StaticBody3D", true, false):
		if String(b.name) in CLIMBABLE_LANDING_BODIES:
			b.add_to_group("climbable")
	utility_ctl = UtilityController4S.new()
	add_child(utility_ctl)
	utility_ctl.setup(self)
	cave_ctl = CaveController.new()
	cave_ctl.name = "CaveCtl"
	add_child(cave_ctl)
	cave_ctl.setup(self)
	ug_ctl = UndergroundController.new()
	ug_ctl.name = "UndergroundCtl"
	add_child(ug_ctl)
	ug_ctl.setup(self)
	harvest_ctl = HarvestController.new()
	harvest_ctl.name = "HarvestCtl"
	add_child(harvest_ctl)
	harvest_ctl.setup(self)
	companion_ctl = CompanionController.new()
	companion_ctl.name = "CompanionCtl"
	add_child(companion_ctl)
	companion_ctl.setup(self)
	phase4j_ui = Phase4JUI.new()
	phase4j_ui.name = "Phase4JUI"
	add_child(phase4j_ui)
	phase4j_ui.setup(self)
	settlement_ctl = SettlementController.new()
	settlement_ctl.name = "SettlementCtl"
	add_child(settlement_ctl)
	settlement_ctl.setup(self)
	dialogue_ui = DialoguePanel.new()
	dialogue_ui.name = "DialogueUI"
	add_child(dialogue_ui)
	dialogue_ui.setup(self)
	civ_ui = CivPanel.new()
	civ_ui.name = "CivUI"
	add_child(civ_ui)
	civ_ui.setup(self)
	dungeon_ctl = DungeonController.new()
	dungeon_ctl.name = "DungeonCtl"
	add_child(dungeon_ctl)
	dungeon_ctl.setup(self)
	defense_ctl = DefenseController.new()
	defense_ctl.name = "DefenseCtl"
	add_child(defense_ctl)
	defense_ctl.setup(self)
	construction_ctl = ConstructionController.new()
	construction_ctl.name = "ConstructionCtl"
	add_child(construction_ctl)
	construction_ctl.setup(self)
	spaceship_ctl = SpaceshipController.new()
	spaceship_ctl.name = "SpaceshipCtl"
	add_child(spaceship_ctl)
	spaceship_ctl.setup(self)
	ship_rest = ShipRest.new(self)
	_build_ship_rest_point()
	planet_ctl = PlanetController.new()
	add_child(planet_ctl)
	planet_ctl.setup(self)
	weather_ctl = WeatherControllerS9.new()
	add_child(weather_ctl)
	weather_ctl.setup(self)
	journal_ctl = JournalControllerS10.new()
	add_child(journal_ctl)
	journal_ctl.setup(self)
	# 4W-05A: ForestLanding stays PAUSABLE so all gameplay nodes & culling controllers pause cleanly with SceneTree.paused,
	# while PauseDriver, HUD (incl. Star Map), MainMenuOverlay and MusicDirector stay PROCESS_MODE_ALWAYS.
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_driver = _PauseDriver.new(self)
	_pause_driver.name = "PauseDriver"
	add_child(_pause_driver)
	menu_ui = MainMenuOverlay.new()
	menu_ui.name = "MainMenuUI"
	menu_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu_ui)
	menu_ui.setup(self)
	cam_ctl = CameraControlS11.new()
	add_child(cam_ctl)
	cam_ctl.setup(self)
	cam_ctl.apply_saved()
	if menu_ui.settings != null:
		if civ_ui:
			civ_ui.set_tracker_collapsed(menu_ui.settings.quest_tracker_collapsed or menu_ui.settings.explore_hud)
		hud.set_explore_hud(menu_ui.settings.explore_hud)
	home_ctl = HomeControllerS11.new()
	add_child(home_ctl)
	home_ctl.setup(self)
	space_art.setup(self)
	habitat_ctl = HabitatControllerS14.new()
	add_child(habitat_ctl)
	habitat_ctl.setup(self)
	finale = FinaleS15.new()
	add_child(finale)
	finale.setup(self)
	title_screen = TitleScreen.new()
	title_screen.name = "TitleScreen"
	title_screen.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(title_screen)
	title_screen.setup(self)
	occlusion_ctl = OcclusionFadeController.new()
	occlusion_ctl.name = "OcclusionFadeCtl"
	add_child(occlusion_ctl)
	occlusion_ctl.setup(self)
	wrap_ctl = WorldWrapController.new()
	wrap_ctl.name = "WorldWrapCtl"
	add_child(wrap_ctl)
	wrap_ctl.setup(self)
	music = MusicDirector4V.new()
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music)
	music.setup(self)
	player.frontier_water_check = func(wp: Vector3) -> bool:
		if state.planet_id != Phase2BState.HOME:
			return false
		if state.ug.is_underground() or state.cave.in_cave:
			return ug_ctl.water_at(wp) if ug_ctl else state.cave.water_at(wp)
		return state.frontier.water_at(wp)
	_load_build_info()
	if _should_show_title_on_boot():
		_apply_world()
		title_screen.open("main")
	elif load_save_on_start and saver.has_save():
		_boot_load_pending = true
	else:
		_apply_world()
	sync_pause_and_locks()
	sync_cursor_mode()
	if study != "":
		var review := preload("res://scripts/art/study.gd").new()
		hud.get_node("Root").add_child(review)
		review.setup(self, study, pixel_material)


func _exit_tree() -> void:
	_pause_owners.clear()
	_modal_owners.clear()
	if _tree_paused_by_host and get_tree() != null and get_tree().paused:
		get_tree().paused = false
	_tree_paused_by_host = false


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
			if action == "expedition_complete" and finale:
				finale.save_result(false)
		return
	_commit_action(action)


func _on_web_save_lock(args: Array) -> void:
	if args[0] == "lock_failed":
		hud.show_toast("Save failed: browser could not lock storage", 5.0)
		if finale and finale.ending:
			finale.save_result(false)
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
	elif action == "expedition_launch":
		if finale and not finale.active and phase4j_ui._launch_confirm and habitat_ctl.console_in_use():
			if save_game(action, confirm):
				finale.start()
	elif action == "expedition_complete":
		if finale and finale.ending:
			finale.save_result(save_game(action, confirm))
	else:
		save_game(action, confirm)


func save_game(reason := "", confirm := false) -> bool:
	if save_locked:
		hud.show_toast("Save is locked: the file on disk could not be loaded. F9 starts a new save.", 4.0)
		return false
	if player.is_down:
		# 4W-04: HP 0 is not a loadable state (a save needs HP >= 1); the explorer revives at the Clone Bay in a moment.
		hud.show_toast("Cannot save while down", 2.0)
		return false
	_sync_player_into_state()
	var ok := saver.save(state, false, confirm)
	if ok:
		_conflict_action = ""
	elif saver.last_status == SaveService.Status.CONFLICT:
		_conflict_action = reason if reason.begins_with("expedition_") else "manual"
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
		apply_loaded_state(fresh)
	else:
		_conflict_action = ""
		save_locked = load_status != SaveService.Status.NO_SAVE
		if at_boot:
			_apply_world()
		hud.show_toast("Could not load save (%s): %s. File kept unchanged. F9 = new game." % [
			SaveService.status_name(load_status), saver.last_error.left(90)], 6.0)
	return load_status


## Shared atomic world-application path for both disk load and JSON import.
func apply_loaded_state(fresh: GameState1B) -> void:
	# The checkpoint is checked against the zone of the saved planet.
	phase2b.set_zone(fresh.planet_id)
	var fresh_ug := fresh.cave.in_cave or fresh.ug.is_underground()
	if fresh.planet_id == Phase2BState.HOME and fresh_ug:
		state.cave = fresh.cave
		state.ug = fresh.ug
		if cave_ctl:
			cave_ctl.apply_world()
		if ug_ctl:
			ug_ctl.apply_world()
	elif frontier_ctl and fresh.planet_id == Phase2BState.HOME and fresh.frontier.world_seed > 0:
		# Sprint 2: older saves (V1/V2/Sprint 1) are already inside the wrap rectangle; any
		# overworld point outside it is folded back to its canonical spot.
		fresh.checkpoint_position = canonical_surface_point(fresh.checkpoint_position, fresh)
		if fresh.rover.unlocked:
			fresh.rover.position = canonical_surface_point(fresh.rover.position, fresh)
		# The rover's chunks first, the explorer's last: near the world seam the two windows can share a chunk drawn at
		# different images, and the explorer's checkpoint must be tested on the canonical copy it stands on.
		if fresh.rover.unlocked and FrontierState.is_in_frontier(fresh.rover.position):
			var rfc := FrontierState.world_to_chunk(fresh.rover.position)
			if fresh.frontier.discovered.has(FrontierState.chunk_key(rfc.x, rfc.y)):
				state.frontier = fresh.frontier
				frontier_ctl.ensure_floor_for(fresh.rover.position)
		if FrontierState.is_in_frontier(fresh.checkpoint_position):
			var fc := FrontierState.world_to_chunk(fresh.checkpoint_position)
			if fresh.frontier.discovered.has(FrontierState.chunk_key(fc.x, fc.y)):
				state.frontier = fresh.frontier
				frontier_ctl.ensure_floor_for(fresh.checkpoint_position)
	# Phase 4O: a save inside a dungeon reloads inside (checked against the room layout).
	var fresh_dg: bool = fresh.planet_id == Phase2BState.HOME and fresh.in_dungeon() and dungeon_ctl != null
	if fresh_dg:
		fresh.checkpoint_position = dungeon_ctl.safe_load_point(fresh.dungeons, fresh.checkpoint_position)
	var expedition_dive := fresh.habitat.enabled and fresh.uw.diving and fresh.planet_id == Phase2BState.HOME
	if expedition_dive and not _in_dive_corridor(fresh.checkpoint_position):
		# Earlier Standard snapshots could pair a diving suit with its last dry checkpoint.
		fresh.checkpoint_position = ExpeditionS15.REEF_VENT
	var fresh_layer := fresh.ug.current_layer if fresh_ug else "surface"
	var on_const_deck: bool = fresh.planet_id == Phase2BState.HOME and fresh.construction.has_walkable_deck_at(fresh.checkpoint_position, fresh_layer)
	var recovered := not fresh_dg and not on_const_deck and (not _supported_checkpoint(fresh.checkpoint_position, fresh_ug, fresh.ug) \
		or (fresh.planet_id == Phase2BState.HOME and not fresh_ug and forest_route.unsafe_checkpoint(fresh.checkpoint_position)))
	var route_safe: Variant = null
	if recovered and fresh.planet_id == Phase2BState.HOME:
		route_safe = ExpeditionS15.REEF_VENT if expedition_dive else forest_route.safe_point_for(fresh.checkpoint_position)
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
		fresh.cave.exit()
		fresh.ug.exit_to_surface()
	_conflict_action = ""
	state = fresh
	save_locked = false
	_apply_world()
	var msg := "Save loaded: moved to the nearest safe spot" if route_safe != null \
		else ("Save loaded: unsafe checkpoint, returned to ship" if recovered else "Save loaded")
	if rover_ctl.recovered:
		msg += " · Rover recovered to the ship bay"
	if not state.relocated_on_load.is_empty():
		msg += " · %d structure%s moved off a creature nest (contents kept)" % [state.relocated_on_load.size(),
			"" if state.relocated_on_load.size() == 1 else "s"]
	hud.show_toast(msg, 3.0)


func space_survival_at_start() -> bool:
	if survival_rules != "":
		return survival_rules == "space"
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('rules') !== 'legacy'", true))
	return OS.get_environment("STARLIT_RULES") != "legacy" and not OS.get_cmdline_user_args().has("--legacy-survival")


func _should_show_title_on_boot() -> bool:
	if not show_title_on_boot:
		return false
	if DisplayServer.get_name().to_lower().contains("headless"):
		return false
	if OS.get_cmdline_args().has("--no-title") or SpriteManifest.review_id() != "":
		return false
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("window.location.search || ''", true)
		if q is String and (String(q).contains("notitle=1") or String(q).contains("noenemy")):
			return false
	return true


## F9. A rejected file is moved aside (".rejected"), never silently deleted.
func new_game(confirm := false, difficulty := "standard") -> void:
	var fresh := GameState1B.new(_db)
	fresh.p2.difficulty = difficulty
	fresh.habitat.enabled = space_survival_at_start()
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


## Sprint 1: starts a new world with Difficulty, World Seed (blank = random), and Safe Random Spawn.
func start_new_world(difficulty := "standard", seed_text := "", world_name := "Verdant Moon", confirm := true) -> Vector3:
	var seed_val := SafeSpawn.parse_seed(seed_text)
	var thorns := get_tree().get_nodes_in_group("thorns") if is_inside_tree() else []
	var extra_avoid: Array = []
	for pt: Vector3 in _enemy_patrol:
		extra_avoid.append(pt)
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("ore_nodes"):
			if n is Node3D and (n as Node).can_process():
				extra_avoid.append((n as Node3D).global_position)
		for n in get_tree().get_nodes_in_group("harvest_nodes"):
			if n is Node3D and (n as Node).can_process():
				extra_avoid.append((n as Node3D).global_position)
	var spawn_pos := SafeSpawn.pick_safe_spawn(seed_val, get_world_3d() if is_inside_tree() else null, thorns, extra_avoid)
	var fresh := GameState1B.new(_db)
	fresh.habitat.enabled = space_survival_at_start()
	if fresh.habitat.enabled:
		spawn_pos = spawn.global_position
	fresh.p2.difficulty = difficulty if difficulty in ["explorer", "standard", "hardcore"] else "standard"
	fresh.exp4q.world_seed = seed_val
	var clean_world := world_name.strip_edges()
	fresh.exp4q.world_name = clean_world if clean_world != "" else "Verdant Moon"
	fresh.frontier.world_seed = seed_val
	fresh.planet.world_seed = seed_val
	fresh.ug.world_seed = seed_val
	fresh.checkpoint_position = spawn_pos
	fresh.location = "ship" if (interior != null and interior.on_ship(spawn_pos)) else "planet"
	if not saver.save(fresh, save_locked, confirm):
		if saver.last_status == SaveService.Status.CONFLICT:
			_conflict_action = "new"
		hud.show_toast("Save failed: %s" % saver.last_error, 5.0)
		return spawn.global_position
	_conflict_action = ""
	save_locked = false
	state = fresh
	_apply_world()
	hud.show_toast("New World: %s (%s · Seed %d)" % [fresh.exp4q.world_name, fresh.p2.difficulty.capitalize(), seed_val], 3.0)
	return spawn_pos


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


func _supported_checkpoint(point: Vector3, underground := false, ug_ref: UndergroundState = null) -> bool:
	# ZERO is the original SaveV1 start-of-game sentinel.
	if point == Vector3.ZERO:
		return true
	if underground:
		var ug_s: UndergroundState = ug_ref if ug_ref != null else state.ug
		if ug_s != null and ug_s.is_underground():
			var spec := ug_s.current_spec()
			if not spec.is_empty() and absf(point.y - float(spec.layer_y)) <= 0.45 and CaveGenerator.point_in_walkable(spec, Vector2(point.x, point.z)):
				return true
	# Layer-separated raycast around point.y so underground caves (y=-40..-200) never mix with surface (y=0)
	# and elevated Phase 4P platforms (y=2.5..7.5) are detected cleanly at point.y!
	var ray_from := Vector3(point.x, point.y + 4.0, point.z) if (underground or point.y > 0.6) else Vector3(point.x, 6.0, point.z)
	var ray_to := Vector3(point.x, point.y - 1.5, point.z) if (underground or point.y > 0.6) else Vector3(point.x, -1.0, point.z)
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to,
		ShotResolver.LAYER_WORLD, [rover_ctl.body.get_rid()] if rover_ctl else [])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	if hit.collider is Node and (hit.collider as Node).is_in_group("construction_floor") and absf(hit.position.y - point.y) <= 0.35:
		return true
	if underground:
		return cave_ctl != null and cave_ctl.is_supported_floor(hit.collider) and absf(hit.position.y - point.y) <= 0.25
	var ok_col: bool = hit.collider in [$Level/Ground, $Level/Ship/Deck, $Level/Ship/Ramp, $Level/ForestRoute/Cliff,
		$Level/ForestRoute/Survey/Ridge, $Level/ForestRoute/Quarry/Floor] \
		or (frontier_ctl != null and frontier_ctl.is_supported_floor(hit.collider))
	return ok_col and absf(hit.position.y - point.y) <= 0.15


## Phase 4W-02A: Max HP follows the equipped armour (`GameState1B.effective_max_hp`). Called every physics frame (also while
## downed), before a save, and by the craft paths, so equip / unequip / swap / craft / layer changes all show at once. A higher
## maximum never raises HP; a lower one clamps it; a downed explorer (HP 0) stays down.
func sync_max_hp() -> void:
	if state == null or player == null:
		return
	var m := state.effective_max_hp()
	if m == player.max_hp and m == state.max_hp:
		return
	player.max_hp = m
	player.hp = mini(player.hp, m)
	state.max_hp = m
	state.hp = mini(state.hp, m)
	player.health_changed.emit(player.hp, player.max_hp)


## 4W-04: the [E] point of the ship's recovery, on the existing Clone Bay (no new room or prop).
func _build_ship_rest_point() -> void:
	_ship_rest_point = Interactable.new()
	_ship_rest_point.name = "ShipRestPoint"
	_ship_rest_point.kind = "ship_rest"
	_ship_rest_point.target_id = "clone_bay_rest"
	_ship_rest_point.prompt = "Rest at the Clone Bay"
	_ship_rest_point.range_m = 2.0
	$Level/Ship.add_child(_ship_rest_point)
	_ship_rest_point.global_position = clone_bay.global_position


func _ship_rest_prompt() -> String:
	if ship_rest.resting:
		return "Resting: +1 HP every %ds · [E] or moving stops" % int(ship_rest.seconds_per_hp())
	var why := ship_rest.refusal()
	if why != "":
		return "Clone Bay · %s" % why
	return "[E] Rest at the Clone Bay (+1 HP every %ds, no cost; hunger and thirst keep running)" % int(ship_rest.seconds_per_hp())


func _ship_rest_interact() -> void:
	if ship_rest.resting:
		ship_rest.cancel()
		hud.show_toast("You stop resting", 1.6)
		return
	if ship_rest.start():
		hud.show_toast("Resting at the Clone Bay: stay still, +1 HP every %ds" % int(ship_rest.seconds_per_hp()), 2.4)
	else:
		hud.show_toast(ship_rest.last_refusal, 2.4)


func _sync_player_into_state() -> void:
	sync_max_hp()
	_apply_pending_heal()
	state.hp = player.hp
	state.checkpoint_position = player.global_position if state.location == "ship" else last_safe_position
	if state.habitat.enabled and state.uw.diving and state.planet_id == Phase2BState.HOME:
		state.checkpoint_position = player.global_position if _in_dive_corridor(player.global_position) else ExpeditionS15.REEF_VENT
	if dying:
		state.checkpoint_position = clone_bay.global_position
	elif rover_ctl:
		rover_ctl.sync_into_state()
	# Sprint 2: overworld saves always store canonical (wrapped) coordinates.
	state.checkpoint_position = canonical_surface_point(state.checkpoint_position, state)


static func _in_dive_corridor(pos: Vector3) -> bool:
	if not pos.is_finite() or absf(pos.y) > 0.6:
		return false
	var local := Vector2(pos.x, pos.z)
	for id in UnderwaterState.UW_ZONE_IDS:
		if (RoverController.BOUNDS[id] as Rect2).has_point(local):
			return true
	return false


## Sprint 2: `pos` folded into the toroidal wrap rectangle when it is an overworld point of the
## home planet; ship interior, caves, underground layers, dungeons and the moon keep raw values.
static func canonical_surface_point(pos: Vector3, st: GameState1B) -> Vector3:
	if st == null or st.planet_id != Phase2BState.HOME or st.cave.in_cave or st.in_dungeon():
		return pos
	if st.ug != null and st.ug.is_underground():
		return pos
	if pos.y < WorldWrap.MIN_SURFACE_Y or not pos.is_finite():
		return pos
	return WorldWrap.wrap_pos(pos)


## Make the scene match `state` (load, new game, death).
func _apply_world() -> void:
	if finale:
		finale.close()
	if space_art:
		space_art.sync_repair()
	if menu_ui and menu_ui.settings:
		apply_world_graphics(menu_ui.settings)
	mining = null
	mining_node = null
	if ship_rest != null:
		ship_rest.cancel()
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
	player.max_hp = state.effective_max_hp()
	state.sync_max_hp()
	player.hp = mini(state.hp, player.max_hp)
	player.health_changed.emit(player.hp, player.max_hp)
	if guardian_ctl:
		guardian_ctl.apply_world()
	if outpost_ctl:
		outpost_ctl.exit_build_mode()
		outpost_ctl.sync_all()
	if industry_ctl:
		industry_ctl.sync_all()
	if frontier_ctl:
		frontier_ctl.apply_world()
	if exploration_ctl:
		exploration_ctl.apply_world()
	if beacon_ctl:
		beacon_ctl.apply_world()
	if farm_ctl:
		farm_ctl.apply_world()
	if dig_ctl:
		dig_ctl.apply_world()
	if symb_ctl:
		symb_ctl.apply_world()
	if utility_ctl:
		utility_ctl.apply_world()
	if cave_ctl:
		cave_ctl.apply_world()
	if ug_ctl:
		ug_ctl.apply_world()
	if harvest_ctl:
		harvest_ctl.apply_world()
	if companion_ctl:
		companion_ctl.apply_world()
	if phase4j_ui:
		phase4j_ui.close()
	if dialogue_ui:
		dialogue_ui.close()
	if civ_ui:
		civ_ui.close()
	if beacon_ctl and beacon_ctl.panel:
		beacon_ctl.panel.close("world_reset")
	if farm_ctl and farm_ctl.panel:
		farm_ctl.panel.close("world_reset")
	if settlement_ctl:
		settlement_ctl.apply_world()
	if dungeon_ctl:
		dungeon_ctl.apply_world()
	if defense_ctl:
		defense_ctl.apply_world()
	if construction_ctl:
		construction_ctl.apply_world()
	if spaceship_ctl:
		spaceship_ctl.apply_world()
	_last_hp = player.hp
	last_safe_position = pos
	player.set_flashlight(state.flashlight_on)
	pet.set_status(state.pet_status, true)
	gate.set_open(state.shortcut_open)
	if not _enemy_patrol.is_empty():
		enemy.reset_at(_enemy_patrol[0], _enemy_patrol)
	# The landing trail is a preparation area in the expedition. The prototype patrol belongs to Legacy.
	enemy.visible = not state.habitat.enabled
	enemy.process_mode = Node.PROCESS_MODE_DISABLED if state.habitat.enabled else Node.PROCESS_MODE_INHERIT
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
	_repair_unsafe_pod()   # after phase2a/2b synced the thorn patches (burned ones are harmless)
	_sync_field_markers()
	sync_pause_and_locks()


# --- Per frame -----------------------------------------------------------

func _physics_process(delta: float) -> void:
	_last_phys_frame = Engine.get_physics_frames()
	if _boot_load_pending:
		_boot_load_pending = false
		load_game(true)
	sync_max_hp()
	if dying:
		_tick_death(delta)
		_publish(delta)
		return
	if explicit_pause():
		sync_pause_and_locks()
		_physics_process_paused(delta)
		return
	state.begin_survival()   # 4W-04: needs run from the first frame of active play, never from "the first gather"
	var ev := state.tick(delta, combat_paused())
	if ev.produced > 0:
		hud.show_toast("Battery station: %d cell(s) ready" % state.station.stored, 2.0)
	if ev.auto_cell:
		hud.show_toast("Flashlight swapped in a fresh cell (%d left)" % state.bag.count("battery"), 2.0)
	if ev.flashlight_empty:
		hud.show_warning("Flashlight empty. Q inserts a cell; the station makes more.", 3.0)
	_tick_early_guidance(delta)
	if player.flashlight_on != state.flashlight_on:
		player.set_flashlight(state.flashlight_on)
	if ev.get("oxygen_dmg", 0) > 0 and not player.is_down:
		player.take_hit(int(ev.oxygen_dmg), player.global_position)
		hud.show_warning("Oxygen depleted! Press [V] to surface", 2.0)
	if ev.get("pressure_dmg", 0) > 0 and not player.is_down:
		player.take_hit(int(ev.pressure_dmg), player.global_position)
		hud.show_warning("High pressure · use a Pressure Seal or surface [V]" if state.habitat.enabled else "High pressure! Craft Pressure-resistant suit or ascend", 2.0)

	# The rover moves first: while driving it carries the explorer, so the
	# location, chunk streamers and checks below all see the vehicle position.
	rover_ctl.tick(delta)
	drone_ctl.tick(delta)
	# Sprint 2: a seam crossing moves explorer / rover, camera and followers by one lattice vector
	# before anything below reads a position (and before the explorer's own move this frame).
	if wrap_ctl:
		wrap_ctl.tick()
	var ppos := player.global_position
	var underground := state.planet_id == Phase2BState.HOME and (state.cave.in_cave or state.ug.is_underground() or state.in_dungeon())
	if not underground:
		_tick_underwater(ppos)
	elif player.diving and (state.ug.current_layer != "underground_l3" or not ug_ctl.water_at(ppos)):
		player.diving = false
	var trip_was_active: bool = state.trip.active
	state.set_location("ship" if (not underground and interior.on_ship(ppos)) else "planet")
	if not trip_was_active and state.trip.active:
		var job := state.pet_role()
		hud.show_toast("Trip %d started · Lumen: %s" % [state.trips.size() + 1,
			"no job (resting on ship)" if job == "none" else job.to_upper()], 2.5)
	if not underground:
		for z in _route_zones:
			if state.planet_id == Phase2BState.HOME and _in_box(z, ppos):
				state.note_route(String(z.get_meta("route")))
		interior.update_roof(ppos)
		_tick_thorns(delta)
		_tick_gate(delta)
	else:
		_apply_gear_effects(false)
	_tick_mining(delta)
	_tick_pod_harvest(delta)
	_tick_recover(delta)
	phase2a.tick(delta, ev)
	phase2b.tick(delta)
	var rest_gain := ship_rest.tick(delta, combat_paused())
	if rest_gain > 0:
		hud.show_toast("Rested: HP %d / %d" % [player.hp, player.max_hp], 1.4)
	if ship_rest.notice != "":
		hud.show_toast(ship_rest.notice, 2.2)
		ship_rest.notice = ""
	if not underground:
		forest_route.tick(delta)
		survey_route.tick(delta)
		if guardian_ctl:
			guardian_ctl.tick(delta)
	if frontier_ctl:
		frontier_ctl.tick(delta)
	if exploration_ctl:
		exploration_ctl.tick(delta)
	if beacon_ctl:
		beacon_ctl.tick(delta)
	if farm_ctl:
		farm_ctl.tick(delta)
	if dig_ctl:
		dig_ctl.tick(delta)
	if symb_ctl:
		symb_ctl.tick(delta)
	if utility_ctl:
		utility_ctl.tick(delta)
	if cave_ctl:
		cave_ctl.tick(delta)
	if ug_ctl:
		ug_ctl.tick(delta)
	if harvest_ctl:
		harvest_ctl.tick(delta)
	if companion_ctl:
		_comp_events(ev.get("comp", {}))
		companion_ctl.tick(delta)
	if outpost_ctl:
		player.build_mode_active = outpost_ctl.build_mode
		outpost_ctl.tick(delta)
	if industry_ctl:
		industry_ctl.tick(delta)
	if planet_ctl:
		planet_ctl.tick(delta)
	if weather_ctl:
		weather_ctl.tick(delta)
	if journal_ctl:
		journal_ctl.tick(delta)
	if home_ctl:
		home_ctl.tick(delta)
	if habitat_ctl:
		habitat_ctl.sync_world()
		habitat_ctl.tick(delta, ppos, underground)
	if space_art:
		space_art.tick(delta)
	if menu_ui:
		menu_ui.tick(delta)
	if settlement_ctl:
		settlement_ctl.tick(delta)
	if dungeon_ctl:
		dungeon_ctl.tick(delta)
	if defense_ctl:
		defense_ctl.tick(delta)
	if spaceship_ctl:
		spaceship_ctl.sync_all()
	if civ_ui:
		civ_ui.tick(delta)
		_update_civ_markers()
	_track_safe_position()
	if pet.status != state.pet_status:
		pet.set_status(state.pet_status)
	_update_leds()
	_handle_input()
	_update_interaction()
	if hud != null:
		hud.sync_prompt(_prompt_text())
	if beacon_marker:
		beacon_marker.update_prompt(interact_target == beacon_marker, delta)
	if pod_marker:
		pod_marker.update_prompt(interact_target == pod_marker, delta)
	_last_hp = player.hp
	_publish(delta)


func _physics_process_paused(delta: float) -> void:
	_last_phys_frame = Engine.get_physics_frames()
	if _boot_load_pending:
		_boot_load_pending = false
		load_game(true)
	sync_max_hp()
	_apply_pending_heal()
	sync_pause_and_locks()
	if not explicit_pause():
		return
	# 4W-05A: SceneTree.paused suspends all gameplay nodes (player, enemies, wildlife, companions, Guardians,
	# physics, ActionJuice timers/tweens). PauseDriver keeps only menu/Star Map input, rematch-cancel safety,
	# HUD/menu refresh and Web QA state publication active.
	if guardian_ctl:
		guardian_ctl.pause_tick()
	_handle_input()
	interact_target = null
	if menu_ui:
		menu_ui.tick(delta)
	_last_hp = player.hp
	_publish(delta)


func _process_paused(delta: float) -> void:
	_process(delta)


func apply_world_graphics(preference: SettingsState) -> void:
	if _world_pixel_filter:
		_world_pixel_filter.visible = preference.pixel_filter
	if OS.has_feature("web"):
		var low_web := state.habitat.enabled and preference.graphics_preset == "low"
		get_viewport().scaling_3d_scale = 0.75 if low_web else 1.0


func _load_build_info() -> void:
	if FileAccess.file_exists("res://data/build_info.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/build_info.json"))
		if typeof(parsed) == TYPE_DICTIONARY:
			build_sha = String(parsed.get("sha", "local"))
			build_short_sha = String(parsed.get("short_sha", build_sha.left(7)))


func _process(_delta: float) -> void:
	_last_proc_frame = Engine.get_process_frames()
	if cam_ctl != null:
		cam_ctl.tick(_delta)
	if music != null:
		music.tick(_delta)
	hud.set_reticle(get_viewport().get_mouse_position(), player.aim_blocked)
	hud.refresh(state, player, _objective_text(), _prompt_text(), "pos %.1f %.1f %.1f · %s · FPS %d · sha %s" % [
		player.global_position.x, player.global_position.y, player.global_position.z,
		state.location, Engine.get_frames_per_second(), build_short_sha])
	if hud.has_method("refresh_boss"):
		var active_b: Variant = null
		if state.ug.is_underground() and ug_ctl and ug_ctl.aethron and is_instance_valid(ug_ctl.aethron) and ug_ctl.aethron.boss_state != GuardianBoss.BossState.DORMANT and ug_ctl.aethron.boss_state != GuardianBoss.BossState.DEFEATED:
			active_b = ug_ctl.aethron
		elif guardian_ctl:
			active_b = guardian_ctl.active_boss
		hud.refresh_boss(active_b)
	if hud.minimap:
		var ember_p: Variant = phase2a.ember.global_position if (phase2a and phase2a.ember and phase2a.ember.visible) else null
		var rover_p: Variant = rover_ctl.body.global_position if (rover_ctl and rover_ctl.body) else null
		var drone_p: Variant = drone_ctl.body.global_position if (drone_ctl and drone_ctl.flying() and drone_ctl.body) else null
		var beacon_p: Variant = beacon_marker.global_position if beacon_marker else null
		var pod_p: Variant = pod_marker.global_position if pod_marker else null
		hud.minimap.update_radar(player.global_position, player.aim_dir,
			pet.global_position if pet.visible else null, ember_p, rover_p, drone_p, beacon_p, pod_p,
			state.planet_id == Phase2BState.HOME)
		hud.minimap.update_dungeon(dungeon_ctl.minimap_spec() if dungeon_ctl else {}, dungeon_ctl.visited if dungeon_ctl else {})
		if state.ug.is_underground():
			var ug_ops: Array[Vector3] = []
			for s_ug in state.outpost.structures_on_layer(state.ug.current_layer):
				ug_ops.append(s_ug.position as Vector3)
			var ldef_m := state.ug.layer_def()
			hud.minimap.update_underground("Cave " + String(ldef_m.get("short", "L-1")), int(ldef_m.get("depth_m", 40)),
				state.ug.current_spec(), state.ug.explored_rooms, state.ug.destroyed_walls, ug_ops)
		else:
			var op_pos: Array[Vector3] = []
			for s_sf in state.outpost.structures_on_layer("surface"):
				op_pos.append(s_sf.position as Vector3)
			hud.minimap.update_frontier(op_pos, state.frontier.discovered.keys(), state.frontier.world_seed)


func _objective_text() -> String:
	if state.habitat.enabled and habitat_ctl and state.planet_id == Phase2BState.HOME:
		if state.beacon != null and state.beacon.planet_id == Phase2BState.HOME:
			return "Recovery Marker %.0f m · %s" % [
				WorldWrap.wrapped_distance(player.global_position, state.beacon.position), habitat_ctl.objective()]
		return habitat_ctl.objective()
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

## 4V-III: Guardian gear that promises speed (Mobility module, Titan armour, Abyssal suit) and less damage taken, and healing queued
## by items, are applied here every frame, on the surface and underground (BUGs 4V3-01 and 4V3-06). The rules in
## GuardianProgression4R existed since 4R but nothing in the scene read them; supplies healed gs.hp, which the save sync overwrites.
func _apply_gear_effects(in_unlit: bool) -> void:
	var gear_speed := 1.0
	var gear_reduce := 0.0
	var gear_bio := 0.0
	if state.guardian4r != null:
		var wet: bool = player.traverse == "swim" or player.traverse == "dive"
		gear_speed = state.guardian4r.swim_speed_mult() if wet else state.guardian4r.move_speed_mult()
		gear_reduce = state.guardian4r.armor_damage_reduction()
		gear_bio = state.guardian4r.armor_bio_resist()
	# Sprint 3: meal / tonic buffs (Swift, Hardened, Ward) stack with the gear.
	var s3_speed := 1.0
	if state.surv3 != null:
		s3_speed = state.surv3.speed_mult()
		gear_reduce = 1.0 - (1.0 - gear_reduce) * (1.0 - state.surv3.defense_cut())
	player.speed_scale = (float(_db.tune("thorns.slow_factor", 0.45)) if in_unlit else 1.0) * gear_speed * s3_speed
	player.damage_reduction = gear_reduce
	player.bio_resist = gear_bio
	_apply_pending_heal()


## Moves healing queued by rules code onto the player. Called every physics frame and before any save sync, so a save made in the
## same frame as a consumed item (an autosave from a UI callback) never writes the pre-heal HP (4W-00 review).
func _apply_pending_heal() -> void:
	if state.pending_heal > 0:
		var queued := state.pending_heal
		state.pending_heal = 0
		player.heal(queued)
		state.hp = player.hp


func _tick_thorns(delta: float) -> void:
	var paused := combat_paused()
	if not paused:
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
	_apply_gear_effects(in_unlit)
	if paused:
		return
	if in_unlit and _thorn_cooldown <= 0.0 and not player.is_down and not player.in_vehicle:
		_thorn_cooldown = float(_db.tune("thorns.damage_interval_s", 1.2))
		player.take_hit(int(_db.tune("thorns.damage", 1)), player.global_position)
		if state.flashlight_charge <= 0.0:
			var way := "[Q] inserts a cell" if state.bag.count("battery") > 0 else "craft a Battery Cell [C] at the station"
			hud.show_warning("Thorns! The flashlight is empty: back away, then %s." % way, 3.0)
		else:
			hud.show_toast("Thorns! Shine the flashlight on them to make them curl back.", 2.0)


## 4W-03B: one low-lamp warning per drain, and what the contextual tips need from the scene.
func _tick_early_guidance(delta: float) -> void:
	var low := state.flashlight_on and state.flashlight_charge > 0.0 and state.lamp_seconds_left() <= Hud1B.LOW_LAMP_S \
		and state.bag.count("battery") == 0
	if low and not _low_lamp_warned:
		hud.show_warning("Flashlight low: %ds left and no spare cell. Head to safety or craft one [C]." % int(ceil(state.lamp_seconds_left())), 2.8)
	if low:
		_low_lamp_warned = true
	elif state.lamp_seconds_left() > Hud1B.LOW_LAMP_S or state.bag.count("battery") > 0:
		_low_lamp_warned = false
	if _last_live_hp >= 0 and player.hp < _last_live_hp:
		_hurt_left = 6.0
	_last_live_hp = player.hp
	_hurt_left = maxf(0.0, _hurt_left - delta)
	if state.exp4q:
		state.exp4q.live_hurt = player.hp < player.max_hp
		state.exp4q.live_in_combat = _hurt_left > 0.0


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
	if state.bag.space_for(ore.item_id) < 1:
		hud.show_toast("Bag full: deposit ore at the ship cargo locker [E]", 3.0)
		return
	# 4W-05E: the advertised mod_mining / Resonance Mining Module bonus applies to ore swings too (same rule as HarvestNode rock/vein).
	var spd := 1.0
	if state.guardian4r != null:
		spd = maxf(1.0, float(state.guardian4r.mining_speed_mult()))
	var hit_ms := maxf(100.0, float(_db.tune("mining.hit_ms", 250)) / spd)
	var total_ms := maxf(hit_ms + 60.0, float(_db.tune("mining.total_ms", 510)) / spd)
	mining = MiningAction.new(ore.target_id, hit_ms, total_ms)
	mining_node = ore
	player.visual.ore_pose(ore.global_position - player.global_position, mining)
	player.movement_locked = true
	player.velocity = Vector3.ZERO
	player.visual.set_tool(state.res4j.best_tool_id("mining"), "mining")
	player.visual.set_override(&"mine")


func _tick_mining(delta: float) -> void:
	if mining == null:
		return
	# Cancel before the strike: hit by an enemy/thorns, out of range, or moving away.
	var hurt := player.hp < _last_hp
	var out_of_range := mining_node == null or mining_node.distance_from(player.global_position) > mining_node.range_m + 0.4
	var moving := (_move_input().length() > 0.3) or (player.click_orders != null and player.click_orders.has_move_order)
	if (hurt or out_of_range or moving) and mining.cancel():
		hud.show_toast("Mining interrupted", 1.2)
		_end_mining()
		return
	var r := mining.tick(delta)
	if mining_node:
		player.visual.ore_pose(mining_node.global_position - player.global_position, mining)
	if r == MiningAction.Result.HIT:
		var res := state.mine_hit(mining.node_id)
		var spark_pos := mining_node.global_position + Vector3(0, 0.55, 0.35)
		_spawn_spark(spark_pos)
		var is_violet := mining_node.item_id == "ore_violet"
		var spark_col := Color(0.75, 0.45, 1.0, 0.9) if is_violet else Color(0.30, 0.96, 1.0, 0.9)
		ActionJuice.spawn_burst(self, spark_pos, spark_col, 10, 2.6, 0.13, 0.35, 1)
		SfxSynthScript.play_tone(self, &"ore_hit")
		if res == "":
			var item := String(_db.ore_node(mining.node_id).item_id)
			var item_name := String(_db.item(item).get("name", item))
			hud.show_toast("+1 %s" % item_name, 1.2)
			mining_node.play_pickup_pop("+1 %s" % item_name)
		else:
			hud.show_toast(res, 1.5)
		mining_node.show_charges(int(state.ore_charges.get(mining.node_id, 0)))
		if mining_node.has_meta("scan_site"):
			drone_ctl.style_site(mining_node)
	if mining.finished:
		_end_mining()


# --- Phase 4N: timed pollen pod harvest ---------------------------------------
# A short hold (planet.pod_harvest_ms). The pollen and the pod change together at
# the end only; moving, getting hurt or stepping out of range before then cancels
# and leaves both the pod (still ready) and the bag untouched.

func _start_pod_harvest(it: Interactable) -> void:
	if _pod_action != null or mining != null:
		return
	var st := state.eco.pod_status(it.target_id)
	if st != EcosystemState.STATUS_READY or state.bag.space_for(state.eco.pollen_item()) < 1:
		# Same messages as the rule (nothing changes on failure).
		var probe := ""
		if st == EcosystemState.STATUS_RECOVERING:
			probe = "Pod recovering (%ds left)" % int(ceil(float(state.eco.pod_recover_ms(it.target_id)) / 1000.0))
		elif st != EcosystemState.STATUS_READY:
			probe = "Pod closed: wait for the spore wind to carry moths to it"
		else:
			probe = "Bag full: make room for %s" % String(_db.item(state.eco.pollen_item()).get("name", "Wetland pollen"))
		hud.show_toast(probe, 2.2)
		return
	var ms := float(_db.tune("planet.pod_harvest_ms", 900))
	_pod_action = MiningAction.new(it.target_id, ms, ms + 60.0)
	_pod_target = it
	player.movement_locked = true
	player.velocity = Vector3.ZERO
	player.visual.set_tool(state.res4j.best_tool_id("mining"), "mining")
	player.visual.set_override(&"mine")
	SfxSynthScript.play_tone(self, &"deposit")


func pod_harvest_active() -> bool:
	return _pod_action != null


func _tick_pod_harvest(delta: float) -> void:
	if _pod_action == null:
		return
	var hurt := player.hp < _last_hp
	var out_of_range := _pod_target == null or not is_instance_valid(_pod_target) \
		or _pod_target.global_position.distance_to(player.global_position) > _pod_target.range_m + 0.5
	var moving := (_move_input().length() > 0.3) or (player.click_orders != null and player.click_orders.has_move_order)
	if (hurt or out_of_range or moving) and _pod_action.cancel():
		hud.show_toast("Harvest cancelled · the pod is still ready", 1.4)
		_end_pod_harvest()
		return
	var r := _pod_action.tick(delta)
	if r == MiningAction.Result.HIT:
		var it := _pod_target
		var herr := state.eco.harvest(it.target_id, state.bag, state.route)
		if herr != "":
			hud.show_toast(herr, 2.2)
		else:
			SfxSynthScript.play_tone(self, &"ore_hit")
			ActionJuice.spawn_burst(self, it.global_position + Vector3(0.0, 0.55, 0.0), Color(0.55, 1.0, 0.86, 0.90), 12, 2.0, 0.12, 0.40)
			if rover_ctl and rover_ctl.resident.has("BiolumWetlands"):
				var wet = rover_ctl.resident["BiolumWetlands"]
				if wet.has_method("sync_pods_from_state"):
					wet.sync_pods_from_state()
			if state.res4j != null:
				state.res4j.discover_resource(state.eco.pollen_item())
			var tip := " · Plant it in a Grow Bed at base [E]" if state.planet.hint_once("pod") else ""
			hud.show_toast("+1 Wetland pollen (bag %d)%s" % [state.bag.count(state.eco.pollen_item()), tip], 3.0)
			_autosave("pollen")
	if _pod_action != null and _pod_action.finished:
		_end_pod_harvest()


func _end_pod_harvest() -> void:
	_pod_action = null
	_pod_target = null
	if mining == null and not dying:
		player.movement_locked = false
		player.visual.set_override(&"")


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
	ship_rest.cancel()
	state.hp = 0   # 4W-04: the rules layer sees the explorer is down at once (items are refused, nothing queued is lost)
	state.pending_heal = 0
	rover_ctl.force_exit()
	drone_ctl.stow_now()
	if outpost_ctl:
		outpost_ctl.exit_build_mode()
	if state.uw.diving:
		state.uw.surface()
		player.clear_orders()
		player.diving = false
	player.click_orders.cancel()
	if dying:
		return
	if mining:
		mining.cancel()
		_end_mining()
	if _pod_action:
		_pod_action.cancel()
		_end_pod_harvest()
	if harvest_ctl:
		harvest_ctl.cancel_harvest(false)
	if ug_ctl:
		ug_ctl.cancel_excavate(false)
	if phase4j_ui:
		phase4j_ui.close()
	if farm_ctl and farm_ctl.panel:
		farm_ctl.panel.close("downed")   # Sprint 4: a window open while a hazard downs the explorer must not keep its modal token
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
	# Phase 4O: dying inside a dungeon drops the Beacon at its gate (the zone is unloaded).
	if dungeon_ctl and state.in_dungeon():
		var gate_drop := dungeon_ctl.on_death()
		last_safe_position = gate_drop
		pet.global_position = gate_drop
		if frontier_ctl:
			frontier_ctl.ensure_floor_for(gate_drop)
	var pet_ground := safe_pod_ground(_ground_point(pet.global_position))
	var habitat_recovery := state.habitat.enabled and state.habitat.recovery_bound and state.planet_id == Phase2BState.HOME
	var recovery := HomeControllerS11.CENTER if habitat_recovery else clone_bay.global_position
	var result := state.die(last_safe_position, pet_ground, recovery, phase2a.ember_ground())
	if habitat_recovery:
		state.location = "planet"
	player.reset_to(recovery)
	_last_hp = player.hp
	player.set_flashlight(false)
	pet.set_status(state.pet_status, true)
	_sync_field_markers()
	interior.update_roof(player.global_position, true)
	camera_rig.snap_to_target()
	player.movement_locked = true
	player.visual.set_override(&"revive")
	_revive_left = 0.27
	var msg := "Revived at the Habitat refuge." if habitat_recovery else "Revived at the Clone Bay with your basic tools."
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


## 4X-fix P1-A: live thorn patches (burned ones left the group; hidden / disabled zones are not processing) as pod hazards.
func pod_hazards() -> Array:
	var out: Array = []
	for t in get_tree().get_nodes_in_group("thorns"):
		if t is ThornPatch and (t as Node).can_process():
			out.append(PodPlacement.hazard((t as Node3D).global_transform, (t as ThornPatch).size))
	return out


## A supported, reachable spot for a stasis pod near `p` on the explorer's layer (surface of the home planet): never on a live
## thorn patch (keeps PodPlacement.CLEARANCE_M so the pod can be opened from outside), solid ground at the fall height, no wall or
## gap between it and the last supported spot. Underground / other planets / dungeons keep their own rules (die() overrides there).
func safe_pod_ground(p: Vector3, margin := PodPlacement.CLEARANCE_M) -> Vector3:
	if state.planet_id != Phase2BState.HOME or (state.cave != null and state.cave.in_cave) \
			or (state.ug != null and state.ug.is_underground()) or (state.in_dungeon() and dungeon_ctl != null):
		return p
	var from := last_safe_position
	var resolve := func(q: Vector3) -> Variant: return _pod_spot(q, from)
	var r := PodPlacement.choose(p, from, pod_hazards(), resolve, margin)
	return r.position


func _pod_spot(q: Vector3, from: Vector3) -> Variant:
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 0.5, q + Vector3.DOWN * 6.0, ShotResolver.LAYER_WORLD))
	if hit.is_empty() or hit.normal.y < 0.7 or absf(hit.position.y - from.y) > 0.6:
		return null
	var g: Vector3 = hit.position
	if not _supported_checkpoint(g) or forest_route.unsafe_checkpoint(g):
		return null
	var lane := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.5, g + Vector3.UP * 0.5, ShotResolver.LAYER_WORLD)
	if not space.intersect_ray(lane).is_empty():
		return null
	return g


## Saves made before this fix can hold a pod inside a thorn patch: move it (only it; items and pet state untouched) to the nearest
## clear spot. One pod stays one pod.
func _repair_unsafe_pod() -> void:
	if state.planet_id != Phase2BState.HOME or state.cave.in_cave or state.ug.is_underground() or state.in_dungeon():
		return
	if state.pod_position != null:
		var moved: Variant = _relocated_pod_spot(state.pod_position)
		if moved != null:
			state.pod_position = moved
			pods_repaired += 1
	# 4Y: the Emberling's own stasis pod gets the same rules (old saves can hold it inside a live thorn patch).
	var ep: Variant = state.p2.incident_position() if state.p2 != null and state.p2.ember_status() == Phase2AState.STATUS_IN_POD else null
	if ep != null and String(state.p2.ember().incident.get("planet_id", Phase2BState.HOME)) == Phase2BState.HOME:
		var moved_e: Variant = _relocated_pod_spot(ep)
		if moved_e != null and state.p2.relocate_ember_pod(moved_e):
			ember_pods_repaired += 1
			if phase2a != null:
				phase2a._sync_ember_pod()


## The replacement spot for a saved pod that touches a live thorn patch, or null when it is fine (or no safe spot exists).
## Only the position changes; the search keeps the pod's own elevation and a clear lane from where it stood.
func _relocated_pod_spot(pod: Vector3) -> Variant:
	if not PodPlacement.in_hazard(pod, pod_hazards(), PodPlacement.REPAIR_MARGIN_M):
		return null
	var from := pod
	var resolve := func(q: Vector3) -> Variant: return _pod_spot(q, from)
	var r := PodPlacement.choose(pod, last_safe_position, pod_hazards(), resolve)
	if r.found and not (r.position as Vector3).is_equal_approx(pod):
		return r.position
	return null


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


func _system_modifier_held() -> bool:
	return Input.is_key_pressed(KEY_ALT) or Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		focus_lost = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		focus_lost = false


## Phase 4W-01B / 4W-05A: true while the window has lost focus (acquires/releases the &"focus_lost" pause token).
var focus_lost := false:
	set(v):
		if focus_lost == v:
			return
		focus_lost = v
		if v:
			acquire_pause(&"focus_lost")
		else:
			release_pause(&"focus_lost")


func _input(event: InputEvent) -> void:
	if focus_lost and (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		focus_lost = false
	# 4W-05D D3: keyboard-only navigation. With no control focused Godot's Tab / arrows do nothing; the first one lands on the open modal.
	if event is InputEventKey and event.is_pressed() and not (event as InputEventKey).echo and _modal_or_pause_ui_open() and is_inside_tree():
		var k := event as InputEventKey
		if get_viewport().gui_get_focus_owner() == null and k.keycode in [KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			var backwards: bool = (k.keycode == KEY_TAB and k.shift_pressed) or k.keycode in [KEY_UP, KEY_LEFT]
			if focus_active_modal(backwards):
				get_viewport().set_input_as_handled()


## Phase 4W-05A: central explicit-pause ownership. One source can never release another source's pause.
func acquire_pause(source: StringName) -> void:
	_pause_owners[source] = true
	sync_pause_and_locks()
	sync_cursor_mode()
	call_deferred("sync_ui_focus")


func release_pause(source: StringName) -> void:
	_pause_owners.erase(source)
	sync_pause_and_locks()
	if player != null:
		player.require_shoot_release()
	sync_cursor_mode()
	call_deferred("sync_ui_focus")


## 4W-05D D3: the control tree of the modal that currently owns the keyboard (the Esc menu above any ordinary panel, then the
## ordinary panels). Null when no modal with focusable controls is open (Star Map and lost focus are driven by their own keys).
func _active_modal_root() -> Node:
	if finale and finale.active:
		return finale.focus_root()
	if title_screen != null and title_screen.is_open:
		return title_screen.focus_root()
	if menu_ui != null and menu_ui.is_open:
		return menu_ui.focus_root()
	if phase2b != null and phase2b.map_open:
		return null
	if dialogue_ui != null and dialogue_ui.is_open():
		return dialogue_ui
	if beacon_ctl != null and beacon_ctl.panel != null and beacon_ctl.panel.is_open():
		return beacon_ctl.panel
	if farm_ctl != null and farm_ctl.panel != null and farm_ctl.panel.is_open():
		return farm_ctl.panel
	if journal_ctl != null and journal_ctl.panel != null and journal_ctl.panel.is_open():
		return journal_ctl.panel
	if civ_ui != null and civ_ui.is_open():
		return civ_ui
	if phase4j_ui != null and phase4j_ui.is_open():
		return phase4j_ui
	return null


func _modal_or_pause_ui_open() -> bool:
	return _active_modal_root() != null


## Focus the first (or last) focusable control of the open modal. False when there is none.
func focus_active_modal(from_end := false) -> bool:
	var root: Node = _active_modal_root()
	return root != null and UiFocus.focus_first(root, from_end)


## Called one frame after any pause / modal owner changed: an open modal gets its first focus; with none open the focus is released
## so a HUD button or a hidden panel control can never swallow Space (dash) / Enter in gameplay.
func sync_ui_focus() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport()
	if vp == null:
		return
	var root: Node = _active_modal_root()
	var owner := vp.gui_get_focus_owner()
	if root == null:
		if owner != null:
			vp.gui_release_focus()
		return
	if owner == null or not root.is_ancestor_of(owner) or not owner.is_visible_in_tree():
		UiFocus.focus_first(root)


func has_pause_owner(source: StringName) -> bool:
	return _pause_owners.has(source)


func pause_owners() -> Array[StringName]:
	var out: Array[StringName] = []
	for k in _pause_owners.keys():
		out.append(StringName(k))
	out.sort()
	return out


## Phase 4W-05A: central non-pausing blocking modal ownership ([I], [O], [H], dialogue, civ, Beacon).
func acquire_modal(source: StringName) -> void:
	_modal_owners[source] = true
	if player != null:
		player.ui_modal_open = true
		player.clear_orders()
	sync_cursor_mode()
	call_deferred("sync_ui_focus")


func release_modal(source: StringName) -> void:
	_modal_owners.erase(source)
	if player != null:
		player.ui_modal_open = not _modal_owners.is_empty()
		player.require_shoot_release()
	sync_cursor_mode()
	call_deferred("sync_ui_focus")


func has_modal_owner(source: StringName) -> bool:
	return _modal_owners.has(source)


func modal_owners() -> Array[StringName]:
	var out: Array[StringName] = []
	for k in _modal_owners.keys():
		out.append(StringName(k))
	out.sort()
	return out


func _gameplay_movement_locked() -> bool:
	return (dying
		or mining != null
		or _pod_action != null
		or _gate_channel > 0.0
		or (harvest_ctl != null and harvest_ctl.is_harvesting())
		or (ug_ctl != null and ug_ctl.is_excavating()))


func sync_pause_and_locks() -> void:
	var paused := explicit_pause()
	if is_inside_tree() and get_tree() != null:
		if paused:
			_tree_paused_by_host = true
			if not get_tree().paused:
				get_tree().paused = true
		elif _tree_paused_by_host:
			_tree_paused_by_host = false
			if get_tree().paused:
				get_tree().paused = false
	if player != null:
		player.movement_locked = paused or _gameplay_movement_locked()
		if paused:
			player.velocity = Vector3.ZERO
			player.clear_orders()


func sync_cursor_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var need_cursor := explicit_pause() or not _modal_owners.is_empty() or (player != null and player.ui_modal_open)
	if need_cursor:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif hide_os_cursor:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func is_ui_input_blocked() -> bool:
	return (explicit_pause()
		or not _modal_owners.is_empty()
		or (player != null and player.ui_modal_open)
		or (outpost_ctl != null and outpost_ctl.search_active))


## Sprint 11: the Explore HUD ([\\]) collapses bag strip, Guardian rows, weather / region line and the quest tracker.
func set_explore_hud(on: bool, persist := true) -> void:
	hud.set_explore_hud(on)
	var s: SettingsState = menu_ui.settings if menu_ui != null else null
	if civ_ui:
		civ_ui.set_tracker_collapsed(on or (s != null and s.quest_tracker_collapsed))
	if s != null:
		s.explore_hud = on
		if persist:
			s.save()
	hud.show_toast("Explore HUD %s  [\\]" % ("on: minimal panels" if on else "off: full panels"), 1.6)


func is_gameplay_input_blocked() -> bool:
	return is_ui_input_blocked() or (player != null and player.movement_locked)


## Phase 4W-01B / 4W-04 / 4W-05A: explicit true-pause sources (Esc menu, Star Map, lost window focus).
## Ordinary gameplay panels ([I], [O], [H], dialogue, civ, Beacon) are NOT global pauses (4W-04 policy):
## they acquire modal ownership, block movement/attacks and freeze Guardian fights (`combat_paused`).
func explicit_pause() -> bool:
	if not _pause_owners.is_empty() or focus_lost:
		return true
	if title_screen != null and title_screen.is_open:
		return true
	if menu_ui != null and menu_ui.is_open:
		return true
	return phase2b != null and phase2b.map_open


func combat_paused() -> bool:
	if explicit_pause():
		return true
	if not _modal_owners.is_empty():
		return true
	return player != null and player.ui_modal_open


func _pressed(action: StringName) -> bool:
	if _sim_actions.has(action):
		return true
	if _system_modifier_held():
		return false
	return Input.is_action_just_pressed(action)


func _move_input() -> Vector2:
	if is_ui_input_blocked():
		return Vector2.ZERO
	if player.use_sim_input:
		return player.sim_move
	if _system_modifier_held():
		return Vector2.ZERO
	return Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")


func _handle_input() -> void:
	if finale and finale.active:
		_sim_actions.clear()
		return
	if title_screen != null and title_screen.is_open:
		player.clear_orders()
		if _pressed(&"star_map_close"):
			title_screen.escape_layer()
		_sim_actions.clear()
		return
	if menu_ui and menu_ui.is_open:
		player.clear_orders()
		if _pressed(&"star_map_close"):
			menu_ui.escape_layer()   # 4Y: one layer per Esc (confirm / sub-screen / menu)
		_sim_actions.clear()
		return
	if phase2b.map_open:
		player.clear_orders()
		phase2b.handle_map_input(_pressed)
		_sim_actions.clear()
		return
	# Typing in the Build Mode search box: letters are text, not hotkeys (H, I, U, C...).
	if outpost_ctl and outpost_ctl.search_active:
		outpost_ctl.handle_build_input(_pressed)
		player.clear_orders()
		_sim_actions.clear()
		return
	if dialogue_ui and dialogue_ui.handle_input(_pressed):
		player.clear_orders()
		_sim_actions.clear()
		return
	if beacon_ctl and beacon_ctl.panel.handle_input(_pressed):
		player.clear_orders()
		_sim_actions.clear()
		return
	if farm_ctl and farm_ctl.panel.handle_input(_pressed):
		player.clear_orders()
		_sim_actions.clear()
		return
	if journal_ctl and journal_ctl.panel.handle_input(_pressed):
		player.clear_orders()
		_sim_actions.clear()
		return
	if civ_ui and civ_ui.handle_input(_pressed):
		player.clear_orders()
		_sim_actions.clear()
		return
	if phase4j_ui and phase4j_ui.handle_input(_pressed):
		if phase4j_ui.is_open():
			player.clear_orders()
		_sim_actions.clear()
		return
	if outpost_ctl and outpost_ctl.handle_build_input(_pressed):
		player.build_mode_active = outpost_ctl.build_mode
		if outpost_ctl.build_mode:
			player.clear_orders()
			if state and state.exp4q:
				state.exp4q.trigger_tip("build_mode")
		_sim_actions.clear()
		return
	# Sprint 10: [F1] opens the Field Journal (a blocking modal; [Esc] / [F1] close it again, one layer).
	if journal_ctl and _pressed(&"toggle_field_journal") and not is_gameplay_input_blocked():
		journal_ctl.open_journal()
		player.clear_orders()
		_sim_actions.clear()
		return
	if _pressed(&"star_map_close") and menu_ui:
		menu_ui.open("main")
		player.clear_orders()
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
			hud.show_toast("Cell inserted: flashlight %ds" % int(state.lamp_seconds_left()), 1.5)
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
		if not (habitat_ctl and habitat_ctl.service(_valid_interact_target())):
			craft_at_station()
	if _pressed(&"dive"):
		toggle_dive()
	if _pressed(&"use_o2_canister") and state.habitat.enabled:
		var capsule := "oxygen_capsule" if state.bag.count("oxygen_capsule") > 0 else "emergency_oxygen_canister"
		phase4j_ui.use_item(capsule)
	elif _pressed(&"use_o2_canister"):
		var o2r: Dictionary = state.ug.use_o2_canister(state.bag)
		if o2r.ok:
			SfxSynthScript.play_tone(self, &"lumen_chime")
			hud.show_toast("Emergency Oxygen Canister used! Underground O2 100%%", 2.4)
			_autosave("ug_o2_canister")
		else:
			hud.show_toast(String(o2r.reason), 2.0)
	if _pressed(&"cycle_recipe") and farm_ctl and farm_ctl.cycle_culture(interact_target):
		pass
	elif _pressed(&"cycle_recipe") and interact_target and industry_ctl and industry_ctl.cycle(interact_target):
		pass
	elif _pressed(&"cycle_recipe") and interact_target and outpost_ctl:
		if interact_target.kind == "locker":
			outpost_ctl.cycle_locker_recipe()
		else:
			outpost_ctl.cycle_machine_target(interact_target)
	if _pressed(&"dismantle") and utility_ctl and utility_ctl.dismantle_target(interact_target):
		pass
	elif _pressed(&"dismantle") and interact_target and beacon_ctl and beacon_ctl.dismantle_target(interact_target):
		pass
	elif _pressed(&"dismantle") and interact_target and farm_ctl and farm_ctl.dismantle_target(interact_target):
		pass
	elif _pressed(&"dismantle") and interact_target and industry_ctl and industry_ctl.dismantle_target(interact_target):
		pass
	elif _pressed(&"dismantle") and interact_target and outpost_ctl:
		outpost_ctl.dismantle_target(interact_target)
	# Sprint 6: G digs until the survey drone is set up (then G is the drone again); Shift+G always digs.
	var shift_held := Input.is_physical_key_pressed(KEY_SHIFT) and not player.use_sim_input
	if dig_ctl and (_sim_actions.has(&"dig") or dig_ctl.wants_g_dig(_pressed, shift_held)) and not is_gameplay_input_blocked():
		dig_ctl.try_dig()
	else:
		drone_ctl.handle_input(_pressed)
	if companion_ctl:
		companion_ctl.handle_input(_pressed)
	if _pressed(&"interact") and not rover_ctl.handle_interact_key() and not drone_ctl.handle_interact_key():
		if companion_ctl and (companion_ctl.try_revive() or companion_ctl.try_ride_key(interact_target == null)):
			pass
		elif interact_target == null and companion_ctl:
			companion_ctl.interact_fallback()
		else:
			interact()
	phase2a.handle_input(_pressed)
	# Sprint 8: Shift+R drops a cooked meal as bait (plain R still eats a trail ration).
	# Sprint 11: camera zoom [-] [=] / rotate [,] [.] and the Explore HUD [\\] (gameplay only; the wheel is read by cam_ctl).
	if cam_ctl and not is_gameplay_input_blocked():
		cam_ctl.handle_input(_pressed)
	if _pressed(&"toggle_explore_hud") and not is_ui_input_blocked():
		set_explore_hud(not hud.explore_hud)
	# Sprint 10: [`] Scan Pulse (its own key: never E, never a panel key).
	if journal_ctl and _pressed(&"scan_pulse") and not is_gameplay_input_blocked():
		journal_ctl.scan_pulse()
	if symb_ctl and (_sim_actions.has(&"bait") or (shift_held and _pressed(&"eat_ration"))) and not is_gameplay_input_blocked():
		symb_ctl.place_bait()
	else:
		forest_route.handle_input(_pressed)
	_sim_actions.clear()


## C: the station named in the HUD prompt (`interact_target`) wins; when the prompt is not a crafting
## point, the nearest reachable one. 4W-03B: the old fixed order ran the incubator / pet pad before a
## targeted locker.
func craft_at_station() -> void:
	if is_gameplay_input_blocked():
		return
	var cur := _valid_interact_target()
	if rover_ctl.driving or drone_ctl.flying() or rover_ctl.craft_at_cargo():
		return
	if utility_ctl and utility_ctl.secondary_action(cur):
		return
	if cur:
		if cur.kind == "camp_trader":
			_use_camp("camp_trade")
			return
		match _craft_point_of(cur):
			"incubator":
				phase2a.craft_at_incubator()
				return
			"route_camp":
				forest_route.craft_at_camp()
				return
			"pet_pad":
				phase2b.craft_at_pet_pad()
				return
			"locker":
				_craft_at_locker()
				return
			"station":
				_craft_battery()
				return
	if outpost_ctl and outpost_ctl.secondary_action(cur):
		return
	if industry_ctl and industry_ctl.secondary_action(cur):
		return
	match _nearest_craft_point():
		"incubator":
			phase2a.craft_at_incubator()
		"route_camp":
			forest_route.craft_at_camp()
		"pet_pad":
			phase2b.craft_at_pet_pad()
		"locker":
			_craft_at_locker()
		"station":
			_craft_battery()
		_:
			hud.show_toast("Move next to a crafting station for [C], or open the Workbench [O]", 2.2)


## The ship / camp crafting points by their own id ("station" is also Interactable's default kind).
const CRAFT_POINTS := {"incubator": "incubator", "route_camp": "route_camp", "pet_pad": "pet_pad",
	"cargo_locker": "locker", "battery_station": "station"}


func _craft_point_of(it: Interactable) -> String:
	return String(CRAFT_POINTS.get(it.target_id, ""))


func _nearest_craft_point() -> String:
	var best := ""
	var best_d := INF
	var best_key := ""
	for n in get_tree().get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it == null or not is_instance_valid(it) or it.is_queued_for_deletion() or _craft_point_of(it) == "":
			continue
		if not it.can_use_from(player.global_position, player.aim_dir):
			continue
		var d := it.distance_from(player.global_position)
		var key := _interact_tie_key(it)
		if d < best_d - 0.0005 or (absf(d - best_d) <= 0.0005 and (best_key == "" or key < best_key)):
			best_d = d
			best_key = key
			best = _craft_point_of(it)
	return best


func _craft_at_locker() -> void:
	if outpost_ctl:
		outpost_ctl.craft_selected_at_locker()


func _craft_battery() -> void:
	var locker_cyan := state.locker.count("ore_cyan")
	var err := state.craft("craft_battery")
	if err == "":
		hud.show_toast("Crafted 1 battery cell from 2 cyan ore", 2.0)
		if state.locker.count("ore_cyan") < locker_cyan:
			rover_ctl.note_craft()
			drone_ctl.note_craft()
		_autosave("craft")
	else:
		hud.show_toast(CraftInfo.refusal(_db, state, "craft_battery", err, "Battery Station"), 3.2)


func _on_mine_requested(ore: Interactable) -> void:
	if not is_instance_valid(ore) or explicit_pause() or player.ui_modal_open or mining != null or (harvest_ctl and harvest_ctl.is_harvesting()) or (ug_ctl and ug_ctl.is_excavating()) or dying or player.in_vehicle or player.remote_control or player.movement_locked or player.is_down or player.traverse not in ["walk", "dive"]:
		return
	if ore.can_use_from(player.global_position, player.aim_dir):
		interact_target = ore
		interact()
	else:
		var dist := ore.distance_from(player.global_position)
		hud.show_toast("Move closer to mine/harvest (%.1fm) — [E] or [LMB]" % dist, 1.4)


static func _interact_tie_key(it: Interactable) -> String:
	return "%s|%s|%s" % [it.kind, it.target_id, String(it.get_path())]


func _valid_interact_target() -> Interactable:
	if interact_target == null or not is_instance_valid(interact_target) or interact_target.is_queued_for_deletion():
		interact_target = null
		return null
	if not interact_target.can_use_from(player.global_position, player.aim_dir):
		interact_target = null
		return null
	return interact_target


func _update_interaction() -> void:
	interact_target = null
	# Swimming and climbing: no E targets (the ladder is used from either end).
	# Driving: E means "get out".
	if is_gameplay_input_blocked() or mining != null or (harvest_ctl and harvest_ctl.is_harvesting()) or (ug_ctl and ug_ctl.is_excavating()) or not (player.traverse in ["walk", "dive"]) or player.in_vehicle or player.remote_control:
		return
	if player.click_orders and player.click_orders.has_locked_target() and player.click_orders.target is Interactable:
		var ore := player.click_orders.target as Interactable
		if is_instance_valid(ore) and not ore.is_queued_for_deletion() and ore.can_use_from(player.global_position, player.aim_dir):
			interact_target = ore
			survey_route.clear_confirm_if_away(interact_target)
			return
	var best_d := INF
	var best_key := ""
	# 4T/4Q discovery markers compete by distance only with field resources (ore, veins,
	# flora); any other reachable point in range (seat, cargo hatch, station, door, NPC) wins,
	# so a cache marker never steals E from the rover or the survey station.
	# 4W-05A: reachability (range, height, facing, layer-1 line of sight) is validated BEFORE
	# priority so an obstructed high-priority target never blocks a reachable lower-priority target.
	var disc_target: Interactable = null
	var disc_d := INF
	var disc_key := ""
	var structure_in_range := false
	for n in get_tree().get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it == null or not is_instance_valid(it) or it.is_queued_for_deletion() or absf(it.global_position.y - player.global_position.y) > 4.0 or not it.can_use_from(player.global_position, player.aim_dir):
			continue
		if it.kind == "gate_lever" and player.global_position.z > gate.global_position.z - 0.3:
			continue
		# Prefer what you aim at: distance shrinks by up to 40% when facing it.
		var d := it.distance_from(player.global_position)
		var to := it.global_position - player.global_position
		to.y = 0.0
		if to.length() > 0.05:
			d *= 1.0 - 0.4 * maxf(0.0, player.aim_dir.dot(to.normalized()))
		if it.kind == "destructible_s5" or it.kind == FarmingController.KIND_WATER:
			# Sprint 5: a dedicated resource node / station beside a 3D tree or rock keeps E when about as close.
			# Sprint 3: the same for the shore-water point (it follows the explorer along the whole bank).
			d += 0.6
		var key := _interact_tie_key(it)
		if it.kind == "discovery_4t" or it.kind == "discovery_4q":
			if d < disc_d - 0.0005 or (absf(d - disc_d) <= 0.0005 and (disc_key == "" or key < disc_key)):
				disc_d = d
				disc_key = key
				disc_target = it
			continue
		if not _is_field_resource(it):
			structure_in_range = true
		if d < best_d - 0.0005 or (absf(d - best_d) <= 0.0005 and (best_key == "" or key < best_key)):
			best_d = d
			best_key = key
			interact_target = it
	if disc_target != null and (interact_target == null or (not structure_in_range and (disc_d < best_d - 0.0005 or (absf(disc_d - best_d) <= 0.0005 and disc_key < best_key)))):
		interact_target = disc_target
	survey_route.clear_confirm_if_away(interact_target)


## Sprint 6: generated landing bodies that freeform climbing may grab (cliff faces, ridges, rock walls).
const CLIMBABLE_LANDING_BODIES := ["Cliff", "Ridge", "RockE", "RockN", "RockW", "NorthEastRocks"]


## Field resources (picked by distance against discovery markers; everything else outranks a marker).
const FIELD_RESOURCE_KINDS := ["ore", "frontier_ore", "frontier_gather", "cave_vein", "harvest_node", "uw_resource",
	"reed", "tree", "giant_tree", "crystal_spire", "spore_crystal", "wetland_pollen", "rock_low", "rock_outcrop",
	"flora_fins", "flora_fibers", "flora_cups", "creature_loot", "nest_drop", "destructible_wall",
	"creature_nest", "crystal_mist", "destructible_s5", FarmingController.KIND_WATER, SymbiosisS8.CANOPY_KIND,
	SymbiosisS8.MONOLITH_KIND, SymbiosisS8.SHARD_KIND]


## Mineable / harvestable points (by class first, then by kind for plain Interactables).
func _is_field_resource(it: Interactable) -> bool:
	return it is HarvestNode or it is DestructibleWall or it is OreNode or it.kind in FIELD_RESOURCE_KINDS


## 4W-05C: read-only snapshot explaining why a locked Interactable does or does not offer E.
## Reports the FIRST failing eligibility rule of Interactable.can_use_from (same order). Changes nothing.
func _interact_diag() -> Dictionary:
	var d := {"selected": interact_target.target_id if (interact_target != null and is_instance_valid(interact_target)) else "", "mining": mining != null}
	var tgt: Variant = player.click_orders.target if (player and player.click_orders and player.click_orders.has_locked_target()) else null
	if not (tgt is Interactable) or not is_instance_valid(tgt):
		d["locked"] = ""
		return d
	var it := tgt as Interactable
	var delta := it.global_position - player.global_position
	var flat := Vector2(delta.x, delta.z)
	var face := 1.0
	if flat.length() > 0.35:
		face = Vector2(player.aim_dir.x, player.aim_dir.z).normalized().dot(flat.normalized())
	var first := "ok"
	if not it.enabled or not it.is_inside_tree() or not it.can_process():
		first = "disabled"
	elif absf(delta.y) > it.max_height_diff:
		first = "height"
	elif flat.length() > it.range_m:
		first = "range"
	elif it.needs_facing and flat.length() > 0.35 and face < it.facing_dot:
		first = "facing"
	elif not it.has_line_of_sight_from(player.global_position):
		first = "line_of_sight"
	d.merge({"locked": it.target_id, "target_pos": [snappedf(it.global_position.x, 0.01), snappedf(it.global_position.y, 0.01), snappedf(it.global_position.z, 0.01)], "flat_dist": snappedf(flat.length(), 0.001), "range_m": it.range_m,
		"dy": snappedf(delta.y, 0.001), "max_dy": it.max_height_diff, "facing_dot": snappedf(face, 0.001), "needs_facing": it.needs_facing,
		"enabled": it.enabled, "first_failed_rule": first, "blocked_gameplay": is_gameplay_input_blocked(), "traverse": player.traverse})
	return d



func _prompt_text() -> String:
	if rover_ctl.driving:
		return rover_ctl.drive_prompt()
	if drone_ctl.flying():
		return drone_ctl.drive_prompt()
	if player.traverse == PlayerController.FREE_CLIMB:
		return "Climbing · stamina %d%% · W/S up-down · A/D along · Space let go" % player.climb6.stamina_pct()
	if mining != null or (harvest_ctl and harvest_ctl.is_harvesting()) or (ug_ctl and ug_ctl.is_excavating()):
		return "Excavating..." if (ug_ctl and ug_ctl.is_excavating()) else ("Harvesting..." if (harvest_ctl and harvest_ctl.is_harvesting()) else "Mining...")
	if _valid_interact_target() == null:
		return ""
	if interact_target.kind.begins_with("camp_"):
		return "%s camp · %s" % [state.camp.standing(), _camp_prompt(interact_target.kind)]
	if interact_target.kind == "ship_rest":
		return _ship_rest_prompt()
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
	if guardian_ctl:
		var g_prompt := guardian_ctl.prompt_for(interact_target)
		if g_prompt != "":
			return g_prompt
	if dungeon_ctl:
		var dg_prompt := dungeon_ctl.prompt_for(interact_target)
		if dg_prompt != "":
			return dg_prompt
	if defense_ctl:
		var df_prompt := defense_ctl.prompt_for(interact_target)
		if df_prompt != "":
			return df_prompt
	if construction_ctl:
		var cs_prompt := construction_ctl.prompt_for(interact_target)
		if cs_prompt != "":
			return cs_prompt
	if outpost_ctl:
		var o_prompt := outpost_ctl.prompt_for(interact_target)
		if o_prompt != "":
			return o_prompt
	if industry_ctl:
		var i_prompt := industry_ctl.prompt_for(interact_target)
		if i_prompt != "":
			return i_prompt
	if beacon_ctl:
		var b_prompt := beacon_ctl.prompt_for(interact_target)
		if b_prompt != "":
			return b_prompt
	if dig_ctl:
		var dg_prompt := dig_ctl.prompt_for(interact_target)
		if dg_prompt != "":
			return dg_prompt
	if symb_ctl:
		var s8_prompt := symb_ctl.prompt_for(interact_target)
		if s8_prompt != "":
			return s8_prompt
	if journal_ctl:
		var s10_prompt := journal_ctl.prompt_for(interact_target)
		if s10_prompt != "":
			return s10_prompt
	if habitat_ctl:
		var h_prompt := habitat_ctl.prompt_for(interact_target)
		if h_prompt != "":
			return h_prompt
	if home_ctl:
		var s11_prompt := home_ctl.prompt_for(interact_target)
		if s11_prompt != "":
			return s11_prompt
	if farm_ctl:
		var f_prompt := farm_ctl.prompt_for(interact_target)
		if f_prompt != "":
			return f_prompt
	if utility_ctl:
		var u_prompt := utility_ctl.prompt_for(interact_target)
		if u_prompt != "":
			return u_prompt
	if exploration_ctl:
		var x_prompt := exploration_ctl.prompt_for(interact_target)
		if x_prompt != "":
			return x_prompt
	if frontier_ctl:
		var f_prompt := frontier_ctl.prompt_for(interact_target)
		if f_prompt != "":
			return f_prompt
	if cave_ctl:
		var c_prompt := cave_ctl.prompt_for(interact_target)
		if c_prompt != "":
			return c_prompt
	if ug_ctl:
		var ug_prompt := ug_ctl.prompt_for(interact_target)
		if ug_prompt != "":
			return ug_prompt
	if harvest_ctl:
		var h_prompt := harvest_ctl.prompt_for(interact_target)
		if h_prompt != "":
			return h_prompt
	if companion_ctl:
		var cm_prompt := companion_ctl.prompt_for(interact_target)
		if cm_prompt != "":
			return cm_prompt
	if settlement_ctl:
		var st_prompt := settlement_ctl.prompt_for(interact_target)
		if st_prompt != "":
			return st_prompt
	match interact_target.kind:
		"station":
			var s := state.station
			if s.stored > 0:
				return "[E] Take %d battery cell(s)   [C] Craft cell (2 cyan)" % s.stored
			return "[C] Craft cell (2 cyan)   Station: %s" % ("working" if s.running else "needs Lumen on Work")
		"locker":
			if outpost_ctl:
				return outpost_ctl.locker_prompt()
			return "[E] Deposit ore in cargo"
		"wetland_pollen":
			return "[E] Harvest wetland pollen"
		"crystal_mist":
			return planet_ctl.mist_prompt() if planet_ctl else ""
		"pet_pad":
			if state.pet_status == GameState1B.STATUS_IN_POD:
				return _lumen_rescue_hint() + phase2b.pet_pad_hint()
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


func _lumen_rescue_hint() -> String:
	if state.pod_position == null:
		return "Rescue Lumen from the stasis pod"
	# Sprint 2: shortest way round the wrapped overworld. Same XZ bearing as the world map: north is -Z, east is +X.
	var offset: Vector3 = WorldWrap.wrapped_delta(player.global_position, state.pod_position)
	var bearing := atan2(offset.x, -offset.z)
	var directions := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var sector := posmod(roundi(bearing / (TAU / 8.0)), 8)
	return "Rescue Lumen · Pod %.0f m %s" % [Vector2(offset.x, offset.z).length(), directions[sector]]


func _next_role() -> String:
	return "work" if state.pet_status == GameState1B.STATUS_FOLLOWING else "follow"


func interact() -> void:
	if is_gameplay_input_blocked():
		return
	var it := _valid_interact_target()
	if it == null:
		return
	if it.kind.begins_with("camp_"):
		_use_camp(it.kind)
		return
	if it.kind == "ship_rest":
		_ship_rest_interact()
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
	if guardian_ctl and guardian_ctl.interact(it):
		return
	if dungeon_ctl and dungeon_ctl.interact(it):
		return
	if defense_ctl and defense_ctl.interact(it):
		return
	if construction_ctl and construction_ctl.interact(it):
		return
	if spaceship_ctl and spaceship_ctl.interact(it):
		return
	if outpost_ctl and outpost_ctl.interact(it):
		return
	if industry_ctl and industry_ctl.interact(it):
		return
	if beacon_ctl and beacon_ctl.interact(it):
		return
	if dig_ctl and dig_ctl.interact(it):
		return
	if symb_ctl and symb_ctl.interact(it):
		return
	if journal_ctl and journal_ctl.interact(it):
		return
	if habitat_ctl and habitat_ctl.interact(it):
		return
	if home_ctl and home_ctl.interact(it):
		return
	if farm_ctl and farm_ctl.interact(it):
		return
	if utility_ctl and utility_ctl.interact(it):
		return
	if exploration_ctl and exploration_ctl.interact(it):
		return
	if frontier_ctl and frontier_ctl.interact(it):
		return
	if cave_ctl and cave_ctl.interact(it):
		return
	if ug_ctl and ug_ctl.interact(it):
		return
	if harvest_ctl and harvest_ctl.interact(it):
		return
	if companion_ctl and companion_ctl.interact(it):
		return
	if settlement_ctl and settlement_ctl.interact(it):
		return
	match it.kind:
		"ore":
			start_mining(it as OreNode)
		"wetland_pollen":
			_start_pod_harvest(it)
		"crystal_mist":
			if planet_ctl:
				planet_ctl.interact_mist()
		"uw_resource":
			var uerr := state.uw.harvest(it.target_id, state.bag)
			if uerr != "":
				hud.show_toast(uerr, 2.4)
			else:
				SfxSynthScript.play_tone(self, &"ore_hit")
				ActionJuice.spawn_burst(self, it.global_position + Vector3(0.0, 0.55, 0.0), Color(0.45, 0.96, 1.0, 0.90), 10, 2.2, 0.11, 0.42)
				var item_id := String(state.uw.node_defs().get(it.target_id, {}).get("item_id", ""))
				var iname := String(_db.item(item_id).get("name", item_id))
				hud.show_toast("+1 %s" % iname, 2.0)
				for zid in UnderwaterState.UW_ZONE_IDS:
					if rover_ctl and rover_ctl.resident.has(zid):
						var zn = rover_ctl.resident[zid]
						if zn.has_method("sync_resources_from_state"):
							zn.sync_resources_from_state()
				_autosave("uw_harvest")
		"ancient_signal":
			if state.uw.discover_signal():
				SfxSynthScript.play_tone(self, &"lumen_chime")
				ActionJuice.spawn_burst(self, it.global_position + Vector3(0.0, 1.2, 0.0), Color(0.38, 0.96, 1.0, 0.95), 16, 3.2, 0.15, 0.65)
				hud.show_toast("Ancient Alien Signal decoded! Return to the Ship with your findings", 3.5)
				_autosave("ancient_signal")
			else:
				hud.show_toast("Ancient Alien Signal already decoded · Phase 4G Guardian coordinates locked", 2.5)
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
			if state.pet_status == GameState1B.STATUS_IN_POD:
				return
			var role := _next_role()
			var err := state.assign_role(role, state.location == "ship")
			if err != "":
				hud.show_toast(err, 2.0)
			else:
				SfxSynthScript.play_tone(self, &"lumen_work" if role == "work" else &"lumen_chime")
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
				if pod_marker:
					pet.emerge_from_pod(pod_marker.global_position)
				hud.show_toast("Lumen is back and following you", 2.0)
				_sync_field_markers()
				if released_pod_visual and is_instance_valid(released_pod_visual):
					released_pod_visual.visible = false
					var rtw := released_pod_visual.create_tween()
					rtw.tween_interval(1.12)
					rtw.tween_property(released_pod_visual, "visible", true, 0.0)
				_autosave("pod")


# --- Phase 4F Underwater Exploration ---------------------------------------

func _tick_underwater(ppos: Vector3) -> void:
	var on_home := state.planet_id == Phase2BState.HOME
	var is_diving := state.uw.diving and on_home
	player.diving = is_diving
	if not on_home:
		return
	var p2 := Vector2(ppos.x, ppos.z)
	if not is_diving:
		if not state.uw.entrance_found and Rect2(46.0, -27.5, 11.5, 8.5).has_point(p2):
			state.uw.entrance_found = true
			hud.show_toast("Discovered Bioluminescent Dive Trench — swim into the pool & press [V] to dive", 3.2)
		if state.uw.signal_found and state.location == "ship":
			state.uw.returned_with_loot = true
		return
	state.uw.depth_m = UnderwaterState.depth_for_position(ppos, true)
	if Rect2(44.0, -49.0, 20.0, 16.0).has_point(p2):
		state.uw.note_zone("ShallowGlowReef")
	elif Rect2(44.0, -65.0, 20.0, 16.0).has_point(p2):
		state.uw.note_zone("AbyssalRootCaverns")
	elif Rect2(44.0, -81.0, 20.0, 16.0).has_point(p2):
		state.uw.note_zone("CrystalAbyss")
	# Pet underwater environmental restrictions (Phase 4R Abyssal Companion Harness grants aquatic safety)
	var pet_aq := state.guardian4r != null and state.guardian4r.companion_aquatic_safe()
	if state.pet_status == GameState1B.STATUS_FOLLOWING:
		pet.visible = pet_aq or state.uw.can_pet_dive("lumen")
	if phase2a and phase2a.ember and state.p2.ember_following():
		phase2a.ember.visible = pet_aq


func toggle_dive() -> bool:
	if state.planet_id != Phase2BState.HOME or player.is_down or player.in_vehicle or drone_ctl.flying():
		return false
	# Subterranean Wetlands (L-3) local dive toggle
	if state.ug.is_underground():
		if state.ug.current_layer != "underground_l3":
			hud.show_toast("Subterranean diving is available in L-3 Subterranean Wetlands water pools", 2.2)
			return false
		if not player.diving:
			if not ug_ctl.water_at(player.global_position):
				hud.show_toast("Wade into an L-3 Subterranean Wetlands water pool to dive [V]", 2.2)
				return false
			player.diving = true
			SfxSynthScript.play_tone(self, &"pod_open")
			hud.show_toast("Submerged in L-3 Subterranean Wetlands · Press [V] to surface · Find O2 vents!", 2.8)
			return true
		else:
			player.diving = false
			hud.show_toast("Surfaced in L-3 Subterranean Wetlands", 2.0)
			return true
	if not state.uw.diving:
		var p2 := Vector2(player.global_position.x, player.global_position.z)
		if not Rect2(46.0, -27.5, 11.5, 8.5).has_point(p2):
			hud.show_toast("Dive at the Bioluminescent Wetlands pool [V]", 2.0)
			return false
		state.uw.enter_dive(Vector3(52.0, 0.0, -35.5))
		player.clear_orders()
		player.diving = true
		player.global_position = Vector3(52.0, 0.0, -35.5)
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		camera_rig.snap_to_target()
		ActionJuice.spawn_burst(self, player.global_position + Vector3(0.0, 0.4, 0.0), Color(0.45, 0.96, 1.0, 0.9), 14, 2.6, 0.14, 0.55)
		SfxSynthScript.play_tone(self, &"pod_open")
		var msg := "Diving into Shallow Glow Reef · Press [V] to surface"
		if state.pet_status == GameState1B.STATUS_FOLLOWING and not state.uw.can_pet_dive("lumen"):
			msg += " · Lumen waits at surface (needs Aquatic pet gear)"
		elif state.p2.ember_following():
			msg += " · Emberling waits safely on the Ship"
		hud.show_toast(msg, 3.2)
		_autosave("dive_enter")
		return true
	else:
		state.uw.surface()
		player.clear_orders()
		player.diving = false
		player.global_position = Vector3(51.8, 0.05, -23.2)
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		camera_rig.snap_to_target()
		if state.pet_status == GameState1B.STATUS_FOLLOWING:
			pet.visible = true
		if phase2a and phase2a.ember and state.p2.ember_following():
			phase2a.ember.visible = true
		ActionJuice.spawn_burst(self, player.global_position + Vector3(0.0, 0.3, 0.0), Color(0.45, 0.98, 0.92, 0.9), 12, 2.2, 0.12, 0.45)
		hud.show_toast("Surfaced at Alien Sea · return to shelter for O2" if state.habitat.enabled else "Surfaced at Bioluminescent Wetlands · Oxygen refilling", 2.4)
		_autosave("dive_surface")
		return true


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


## Phase 4L time events from GameState1B.tick (hatch, eggs, base work, downed).
func _comp_events(ce: Dictionary) -> void:
	if ce.is_empty():
		return
	if not (ce.get("hatch_ready", []) as Array).is_empty():
		hud.show_toast("An egg is ready to hatch! Open Companions [H] at the ship", 3.0)
	if String(ce.get("egg_laid", "")) != "":
		hud.show_toast("A breeding pair laid an egg · Companions [H]", 3.0)
		_autosave("egg_4l")
	if not (ce.get("downed_lost", []) as Array).is_empty():
		hud.show_toast("Your companion was not revived in time and was lost.", 3.5)
		_autosave("comp_lost_4l")
	if not (ce.get("recovered", []) as Array).is_empty():
		hud.show_toast("Your companion recovered (resting at the ship)", 2.6)
	if companion_ctl and not (ce.get("jobs", []) as Array).is_empty():
		companion_ctl.on_job_events(ce.jobs)


# --- Web / automation ------------------------------------------------------

var _civ_marker_t := 0.0


func _update_civ_markers() -> void:
	_civ_marker_t -= get_physics_process_delta_time()
	if _civ_marker_t > 0.0 or hud == null or hud.minimap == null:
		return
	_civ_marker_t = 0.5
	var cdb := CivDB.load_default()
	var out: Array = []
	for sid in cdb.settlements():
		var s := cdb.settlement(sid)
		out.append({"pos": Vector2(float(s.center[0]), float(s.center[1])), "kind": "settlement",
			"color": SettlementController.faction_color(cdb, String(s.faction)), "found": state.civ.is_discovered(sid)})
	for did in cdb.dungeons():
		var g: Array = cdb.dungeon(did).gate
		var dg = state.get("dungeons")
		out.append({"pos": Vector2(float(g[0]), float(g[1])), "kind": "dungeon", "color": Color(0.95, 0.8, 0.4),
			"found": dg != null and dg.is_discovered(did)})
	hud.minimap.civ_markers = out
	# Phase 4P P5: Cargo drone markers on active layer + P10 gentle weather ambient SFX.
	var cds: Array = []
	var cur_l := state.ug.current_layer if state.ug != null else "surface"
	if state.ind != null and state.ind.air != null:
		for did2 in state.ind.air.drones:
			var dr: Dictionary = state.ind.air.drones[did2]
			if String(dr.get("layer", "surface")) == cur_l:
				cds.append({"pos": Vector2(float(dr.x_mm) / 1000.0, float(dr.z_mm) / 1000.0), "flying": bool(dr.flying)})
	hud.minimap.cargo_drones = cds
	if state.planet != null and state.planet_id == Phase2BState.HOME and cur_l == "surface":
		var wk := state.planet.current_weather()
		if wk == PlanetState.KIND_RAIN:
			SfxSynthScript.play_tone(self, &"ambient_rain", -18.0)
		elif wk == PlanetState.KIND_SPORE:
			SfxSynthScript.play_tone(self, &"ambient_wind", -18.0)


## Phase 4O state for Web QA (window.__starlit.civ_4o).
func _civ_debug() -> Dictionary:
	var rep := {}
	for fid in state.civ.rep:
		rep[fid] = [int(state.civ.rep[fid]), state.civ.tier(fid)]
	var qs := {}
	for qid in state.quests.records:
		qs[qid] = [String(state.quests.records[qid].status), (state.quests.records[qid].progress as Array).duplicate()]
	return {"credits": state.market.credits, "rep": rep, "quests": qs, "tracked": state.quests.tracked,
		"main_step": state.quests.main_step(), "stage": String(state.quests.progression_stage().get("name", "")),
		"settlements": settlement_ctl.debug() if settlement_ctl else {},
		"dialogue": dialogue_ui.debug() if dialogue_ui else {},
		"panel": civ_ui.debug() if civ_ui else {},
		"dungeons": dungeon_ctl.debug() if dungeon_ctl else {},
		"defense": defense_ctl.debug() if defense_ctl else {}}


## Phase 4O: entering / leaving a dungeon zone refreshes the surface systems that hide or stream.
func apply_world_surface_state() -> void:
	if frontier_ctl:
		frontier_ctl.apply_world()
	if settlement_ctl:
		settlement_ctl.apply_world()
	if harvest_ctl:
		harvest_ctl.apply_world()
	if outpost_ctl:
		outpost_ctl.sync_all()
	if defense_ctl:
		defense_ctl.apply_world()
	if construction_ctl:
		construction_ctl.apply_world()
	if spaceship_ctl:
		spaceship_ctl.apply_world()


## Phase 4O kill feedback (dungeon fights, raids, patrols): credits, loot, items lost to a full bag.
func combat_feedback(kind: String, aw: Dictionary) -> void:
	var parts: Array = ["%s defeated" % String(state.civ.cdb.enemy(kind).get("name", kind))]
	if int(aw.get("credits", 0)) > 0:
		parts.append("+%d Star Credits" % int(aw.credits))
	for it in aw.get("items", []):
		parts.append("+%d %s" % [int(it[1]), String(_db.item(String(it[0])).get("name", it[0]))])
	if not (aw.get("lost", []) as Array).is_empty():
		parts.append("bag full: loot lost")
	hud.show_toast(" · ".join(parts), 2.4)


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
		"viewport_s15": _v2(get_viewport().get_visible_rect().size),
		"hp": player.hp,
		"expedition_survival": {"deaths": state.deaths, "last_hit_from": _vec(player.last_hit_from)},
		"location": state.location,
		"roof_visible": interior.roof.visible if interior.roof else null,
		"roof_alpha": snappedf(interior.roof_alpha, 0.01),
		"wall_alpha": snappedf(interior.wall_alpha, 0.01),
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
		"eco": state.eco.to_dict(),
		"planet": planet_ctl.debug() if planet_ctl else {},
		"pod_harvest": _pod_action != null,
		"uw": state.uw.to_dict(),
		"guardians": state.guardians.to_dict(),
		"outpost": state.outpost.to_dict(),
		"companions_4l": companion_ctl.debug() if companion_ctl else {},
		"outpost_ui": outpost_ctl.debug() if outpost_ctl else {},
		"industry_4m": industry_ctl.debug() if industry_ctl else {},
		"engineering_4p": {
			"construction_count": state.construction.construction_sids().size() if state.construction else 0,
			"build_elevation": outpost_ctl.build_elevation if outpost_ctl else 0,
			"blueprints": state.blueprints.blueprints.size() if state.blueprints else 0,
			"ghosts": state.blueprints.ghosts.size() if state.blueprints else 0,
			"rover_upgrades": state.vehicles.rover_installed.size() if state.vehicles else 0,
			"drone_upgrades": state.vehicles.drone_installed.size() if state.vehicles else 0,
			"ship_metrics": state.ship.metrics() if state.ship else {},
			"ship_readiness": state.ship.departure_readiness() if state.ship else {},
		},
		"experience_4q": menu_ui.debug() if menu_ui else {},
		"civ_4o": _civ_debug(),
		"frontier": state.frontier.to_dict(),
		"frontier_rt": frontier_ctl.debug() if frontier_ctl else {},
		"world_wrap": wrap_ctl.debug() if wrap_ctl else {},
		"exploration_4t": exploration_ctl.debug() if exploration_ctl else {},
		"beacons_4u": beacon_ctl.debug() if beacon_ctl else {},
		"title_s15": title_screen.release_controls() if title_screen else {},
		"finale_s15": finale.debug() if finale else {},
		"home_s11": home_ctl.debug() if home_ctl else {},
		"habitat_s14": state.habitat.to_dict() if state.habitat.enabled else {},
		"suit_oxygen": state.uw.oxygen,
		"survival_s3": farm_ctl.debug() if farm_ctl else {},
		"dig_s6": dig_ctl.debug() if dig_ctl else {},
		"symbiosis_s8": symb_ctl.debug() if symb_ctl else {},
		"weather_s9": weather_ctl.debug() if weather_ctl else {},
		"space_s13": space_art.debug() if space_art else {},
		"journal_s10": journal_ctl.debug() if journal_ctl else {},
		"climb_s6": {"traverse": player.traverse, "stamina_pct": player.climb6.stamina_pct(), "climbs": player.climb6.climbs, "mantles": player.climb6.mantles},
		"fauna_s3": frontier_ctl.fauna_s3.debug() if frontier_ctl and frontier_ctl.fauna_s3 else {},
		"presentation_4u": _presentation_4u_debug(),
		"presentation_4v": _presentation_4v_debug(),
		"traverse": String(player.traverse) if player else "",
		"cave": cave_ctl.debug() if cave_ctl else {},
		"underground_4k": state.ug.to_dict(),
		"ug_rt": ug_ctl.debug() if ug_ctl else {},
		"resources_4j": state.res4j.to_dict(),
		"harvest_rt": harvest_ctl.debug() if harvest_ctl else {},
		"world_s5": frontier_ctl.s5_debug() if frontier_ctl else {},
		"megafauna_s7": frontier_ctl.megafauna_s7.debug() if frontier_ctl and frontier_ctl.megafauna_s7 else {},
		"phase4j_ui": phase4j_ui.debug() if phase4j_ui else {},
		"locked_target": (player.click_orders.target.name if (player.click_orders and player.click_orders.has_locked_target()) else ""),
		"enemy_screen": _v2(cam.unproject_position(enemy.global_position + Vector3.UP * 0.7)) if (enemy and is_instance_valid(enemy)) else [],
		"enemy_hp": enemy.hp if (enemy and is_instance_valid(enemy)) else 0,
		"boss_rt": _boss_debug(cam),
		"guardians_4r": state.guardian4r.summary() if state.guardian4r != null else {},
		"sandbox_4s": state.s4s.summary() if state.s4s != null else {},
		"camera": {"pitch_deg": camera_rig.pitch_deg, "yaw_deg": camera_rig.view_yaw_deg(), "ortho_size": camera_rig.ortho_size,
			"base_yaw_deg": camera_rig.yaw_deg, "view_yaw_offset": camera_rig.view_yaw_offset},
		"build_sha": build_sha,
		"build_short_sha": build_short_sha,
		"needs": {"food": snappedf(state.route.hunger, 0.1), "water": snappedf(state.route.thirst, 0.1)},
		"released_pod": released_pod_visual != null and is_instance_valid(released_pod_visual),
		"objective": _objective_text(),
		"prompt": _prompt_text(),
		# 4W-05C: read-only input / pause ownership snapshot for Web QA first-failure diagnostics (never mutated by tests).
		"interact_diag": _interact_diag(),
		"input_diag": {
			"movement_locked": player.movement_locked, "ui_modal_open": player.ui_modal_open, "explicit_pause": explicit_pause(),
			"focus_lost": focus_lost, "tree_paused": get_tree().paused, "ui_blocked": is_ui_input_blocked(),
			"gameplay_blocked": is_gameplay_input_blocked(), "pause_owners": _pause_owners.keys().map(func(k): return String(k)),
			"modal_owners": _modal_owners.keys().map(func(k): return String(k)), "click_move_order": player.click_orders != null and player.click_orders.has_move_order,
		},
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
		"performance_s15": {"frame_ms": get_process_delta_time() * 1000.0,
			"nodes": get_tree().get_node_count(), "objects": Performance.get_monitor(Performance.OBJECT_COUNT),
			"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)},
	}


func _boss_debug(cam: Camera3D) -> Dictionary:
	var out := {}
	if guardian_ctl == null:
		return out
	for gid: String in guardian_ctl.bosses:
		var b: GuardianBoss = guardian_ctl.bosses[gid]
		if is_instance_valid(b):
			out[gid] = {
				"name": b.display_name,
				"pos": _vec(b.global_position),
				"attack_seq": b.attack_seq,
				"danger": _release_danger(b) if state.habitat.enabled else [],
				"hp": snappedf(b.hp, 0.1),
				"max_hp": snappedf(b.max_hp, 0.1),
				"phase": b.phase,
				"state": b.state_name(),
				"weak": b.weak_point_open,
				"screen": _v2(cam.unproject_position(b.aim_center())),
			}
	return out


func _release_danger(boss: GuardianBoss) -> Array:
	var zones := boss.danger_zones()
	for zone in zones:
		var shape: Dictionary = zone.shape.duplicate()
		for key in shape:
			if shape[key] is Vector2:
				shape[key] = _v2(shape[key])
		zone.shape = shape
	return zones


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



## Phase 4V QA view: music / ambience, buses + volumes, voices, bag, Guardian tracker, tips, art slots, menu.
func _presentation_4v_debug() -> Dictionary:
	var vols := {}
	if menu_ui != null and menu_ui.settings != null:
		for b in AudioBuses4V.BUSES:
			vols[b] = menu_ui.settings.volume_for(b)
	var buses := []
	for i in AudioServer.bus_count:
		buses.append(AudioServer.get_bus_name(i))
	var v = player.visual if player != null else null
	var ar := AssetLibrary4V.report()
	return {"version": 1, "music": music.report() if music != null else {}, "buses": buses, "volumes": vols,
		"voices": SfxSynth.active_voices(), "peak_voices": SfxSynth.peak_voices, "bag_slots": state.bag.slots,
		"bag_stacks": state.bag.stacks.size(), "guardians": hud.guardian_summary if hud != null else {},
		"tips_done": state.exp4q.completed_tips.duplicate() if state.exp4q != null else [],
		"active_tip": state.exp4q.active_tip() if state.exp4q != null else "",
		"menu_open": menu_ui.is_open if menu_ui != null else false, "menu_screen": menu_ui.screen if menu_ui != null else "",
		"diag_len": menu_ui.diagnostics_text.length() if menu_ui != null else 0,
		"diag_copy": menu_ui.diagnostics_copy_mode if menu_ui != null else "",
		"anim_source": String(v.anim_source) if v != null else "", "tool_id": String(v.tool_id) if v != null else "",
		"tool_visible": bool(v.tool_visible) if v != null else false,
		"art_slots": int(ar.slots), "art_filled": int(ar.filled), "missing_icons": hud.missing_icons.keys() if hud != null else []}


## Phase 4U QA view: held weapon, animation state, sound requests, graphics preset, Mistfall Grotto layout.
func _presentation_4u_debug() -> Dictionary:
	var sfx := {}
	for k in SfxSynth.requests:
		sfx[String(k)] = int(SfxSynth.requests[k])
	var grotto := {}
	var spec := CaveGenerator.generate_layer(state.frontier.world_seed if state.frontier.world_seed > 0 else FrontierState.DEFAULT_SEED, "underground_l1")
	if spec.has("waterfall"):
		var wf: Dictionary = spec.waterfall
		var rr: Rect2 = wf.room
		grotto = {"room": [rr.position.x, rr.position.y, rr.size.x, rr.size.y], "exit": [(wf.exit_pos as Vector3).x, (wf.exit_pos as Vector3).z],
			"wall_open": state.ug.is_wall_destroyed("w_l1_east_sed")}
	var v = player.visual if player != null else null
	return {"weapon_id": String(v.weapon_id) if v != null else "", "weapon_visible": bool(v.weapon_visible) if v != null else false,
		"anim_state": String(v._anim4d_state) if v != null else "", "sfx": sfx, "sfx_dropped": SfxSynth.dropped,
		"graphics_preset": menu_ui.settings.graphics_preset if menu_ui != null and menu_ui.settings != null else "",
		"particle_scale": ActionJuice.particle_scale, "grotto": grotto}
