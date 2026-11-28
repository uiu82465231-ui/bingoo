class_name Greybox1A
extends Node3D
## Phase 1A test room controller: wires player, enemy, camera and HUD, owns the
## enemy fixtures and the R reset, and places the dark-zone light blocker.

const FIXTURES := ["upper", "behind_wall", "open", "ramp"]

@export var start_fixture := "upper"
@export var enemy_ai_enabled := true
## Hide the OS cursor (the HUD reticle replaces it) when running the game.
@export var hide_os_cursor := true

var fixture := "upper"

@onready var player: PlayerController = $Player
@onready var enemy: PrototypeEnemy = $Enemy
@onready var camera_rig: CameraRig = $CameraRig
@onready var hud: Hud1A = $HUD
@onready var sun: DirectionalLight3D = $Sun
@onready var dark_zone: Node3D = $Level/DarkZone
@onready var player_spawn: Marker3D = $Markers/PlayerSpawn
@onready var fixtures_root: Node3D = $Markers/EnemyFixtures

var _web_debug_left := 0.0


func _enter_tree() -> void:
	InputSetup.ensure_actions()


func _ready() -> void:
	player.set_camera(camera_rig.camera)
	player.spawn_transform = player_spawn.global_transform
	enemy.setup(player, camera_rig.camera)
	enemy.ai_enabled = enemy_ai_enabled
	hud.bind(player, enemy)
	_place_dark_zone_blocker()
	set_fixture(start_fixture)
	if hide_os_cursor and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"reset_test"):
		reset_test()
	elif event.is_action_pressed(&"fixture_next"):
		set_fixture(FIXTURES[(FIXTURES.find(fixture) + 1) % FIXTURES.size()])
	elif event.is_action_pressed(&"flashlight"):
		player.toggle_flashlight()
	elif event.is_action_pressed(&"toggle_enemy_ai"):
		set_enemy_ai(not enemy.ai_enabled)
	else:
		for i in FIXTURES.size():
			if event.is_action_pressed(StringName("fixture_%d" % (i + 1))):
				set_fixture(FIXTURES[i])


func _process(delta: float) -> void:
	if OS.has_feature("web"):
		_web_debug_left -= delta
		if _web_debug_left <= 0.0:
			_web_debug_left = 0.25
			_publish_web_debug()


## R: restore player HP/position, enemy HP/position and timers. Keeps fixture.
func reset_test() -> void:
	set_fixture(fixture)


func set_fixture(name_: String) -> void:
	if not FIXTURES.has(name_):
		push_warning("Unknown fixture '%s'" % name_)
		return
	fixture = name_
	var node := fixtures_root.get_node(name_) as Node3D
	var points: Array[Vector3] = []
	for child in node.get_children():
		if child is Marker3D:
			points.append((child as Marker3D).global_position)
	var start := points[0] if points.size() > 0 else node.global_position
	enemy.reset_at(start, points)
	player.reset_to(player_spawn.global_position)
	camera_rig.snap_to_target()
	hud.hide_toast()
	hud.set_fixture_name(fixture, enemy.ai_enabled)
	hud.show_toast("Reset · enemy spot: %s" % fixture, 1.5)


func set_enemy_ai(on: bool) -> void:
	enemy.ai_enabled = on
	hud.set_fixture_name(fixture, on)


## The dark zone gets only ambient light: an invisible, shadow-only slab is
## placed so its shadow from the sun exactly covers the zone's floor.
func _place_dark_zone_blocker() -> void:
	var blocker := dark_zone.get_node_or_null("SunBlocker") as MeshInstance3D
	if blocker == null or sun == null:
		return
	var light_dir := -sun.global_basis.z.normalized()
	var height := 6.0
	if light_dir.y > -0.05:
		return
	# Move the slab back along the light ray so its shadow lands on the zone.
	var t := height / -light_dir.y
	var offset := -light_dir * t
	var zone_center := dark_zone.global_position
	blocker.global_position = Vector3(zone_center.x + offset.x, height, zone_center.z + offset.z)
	blocker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _publish_web_debug() -> void:
	var state := {
		"pos": [player.global_position.x, player.global_position.y, player.global_position.z],
		"hp": player.hp,
		"on_floor": player.is_on_floor(),
		"flashlight": player.flashlight_on,
		"aim_kind": player.aim_kind,
		"aim_blocked": player.aim_blocked,
		"dash_ready": player.dash.is_ready(),
		"enemy_hp": enemy.hp,
		"enemy_state": enemy.state_name(),
		"fixture": fixture,
		"enemy_screen": _screen_pos(enemy.global_position + Vector3(0, 0.65, 0)),
		"enemy_feet_screen": _screen_pos(enemy.global_position),
		"enemy_top_screen": _screen_pos(enemy.global_position + Vector3.UP * _enemy_art_height()),
		"viewport": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y],
		"player_screen": _screen_pos(player.global_position + Vector3(0, 0.9, 0)),
		"shot": _shot_summary(),
		"anim": String(player.visual.current),
		"fps": Engine.get_frames_per_second(),
	}
	JavaScriptBridge.eval("window.__starlit = %s;" % JSON.stringify(state), true)


## Height of the bug's opaque art above its feet (top of art is row 87 of the
## 256 px frames across all enemy poses; feet pivot is row 232).
func _enemy_art_height() -> float:
	var sprite := enemy.body_sprite
	return (232.0 - 87.0) * sprite.pixel_size * sprite.scale.y


func _screen_pos(p: Vector3) -> Array:
	var s := camera_rig.camera.unproject_position(p)
	return [s.x, s.y]


func _shot_summary() -> String:
	if player.last_shot.is_empty():
		return "none"
	if not player.last_shot.get("hit", false):
		return "miss"
	var c = player.last_shot.collider
	return (c as Node).name if c is Node else "?"
