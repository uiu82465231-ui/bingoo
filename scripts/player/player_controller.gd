class_name PlayerController
extends CharacterBody3D
## Phase 1A explorer: camera-relative WASD, dash with cooldown, 360° mouse aim
## from a camera ray, hitscan from MuzzleSocket, and a SpotLight3D flashlight.
## Gameplay timing (dash, fire rate, hit stun) uses physics delta only.

signal health_changed(hp: int, max_hp: int)
signal shot_fired(result: Dictionary)
signal dash_started(direction: Vector3)
signal flashlight_toggled(on: bool)
signal downed
signal mine_requested(target: Interactable)

@export_group("Movement")
@export var walk_speed := 4.5
@export var dash_speed := 17.0
@export var dash_duration := 0.18
@export var dash_cooldown := 0.65
@export var dash_buffer := 0.1
@export var gravity := 24.0
@export var max_fall_speed := 30.0
@export var kill_height := -15.0

@export_group("Combat")
@export var max_hp := 5
## Share of incoming damage absorbed by Guardian armour / modules (0..0.6, set by ForestLanding each frame). HP is whole numbers,
## so the absorbed part is carried: over many hits the HP lost matches (1 - reduction) of the damage dealt, never below 0 for a hit.
var damage_reduction := 0.0
## 4W-02D: extra cut of biological damage only (spore gas, Spore Bloom), from the equipped Guardian armour.
var bio_resist := 0.0
var _dmg_carry := 0.0
@export var fire_interval := 0.24
@export var shot_range := 30.0
@export var shot_damage := 1
## Shots aim this far above the floor under the cursor (chest height).
@export var aim_height := 0.9
@export var hit_stun := 0.225

@export_group("Flashlight")
@export var flashlight_on := true
@export var flashlight_min_pitch_deg := -35.0
@export var flashlight_max_pitch_deg := 25.0

@export_group("Scene")
@export var camera_path: NodePath

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")

var hp := 5
var is_down := false
var camera: Camera3D
var click_orders: ClickOrders
var _pending_click: Variant = null
var _aim_hits_click_target := false
var _swim_splash_t := 0.0
var diving := false
var dive_sprinting := false
var dive_speed := 3.1
var dive_sprint_speed := 5.2

## Aim state (world space). aim_dir is flat (XZ) and always valid.
var aim_point := Vector3.ZERO
var aim_surface := Vector3.ZERO
var aim_dir := Vector3.RIGHT
var aim_valid := false
var aim_kind := "none"
## Result of the preview ray used by the reticle (clear vs blocked).
var aim_blocked := false
var last_shot: Dictionary = {}
var spawn_transform: Transform3D

## Test / automation hooks. When enabled, these replace device input.
## Gameplay locks used by 1B activities (mining, down, revive). While locked
## the explorer does not move, dash or shoot; aim still updates.
var movement_locked := false
var layer_base_y := 0.0
## Multiplier on walk speed (1B thorns slow the explorer).
var speed_scale := 1.0
## Phase 4L-II: riding a creature mount (CompanionController sets it; 1 = on foot).
var mount_scale := 1.0

## Phase 3 traverse. "walk" | "swim" | "climb".
## Swim: inside a water area the explorer floats at `float_y` (feet level with
## the banks) and moves at swim_speed; no dash, no shooting, no click orders.
## Climb: start_climb() moves the explorer along a fixed path over climb_s;
## input, dash, shooting and click orders are ignored until it ends.
var traverse := "walk"
## [{"rect": Rect2 (x, z), "float_y": float}] set by the level.
var water_areas: Array = []
var swim_speed := 2.35
var climb_s := 1.45
var _climb_points: Array[Vector3] = []
var _climb_lengths: Array[float] = []
var _climb_t := 0.0
## Sprint 6 freeform climbing ("free_climb" traverse): hold Shift (handbrake key) and walk into a steep climbable cliff to grab it;
## W / S climb up / down, A / D move along the face, Space lets go; stamina (ClimbRulesS6) drains while hanging, the top edge mantles
## onto the ledge. The Phase 3 fixed-path start_climb() ("climb" traverse) is unchanged.
const FREE_CLIMB := "free_climb"
var climb6 := ClimbRulesS6.new()
var sim_climb_hold := false
var _wall_n := Vector3.ZERO

## Phase 4A: aboard the rover. The body is hidden, not simulated and not
## collidable; the level keeps its position on the rover seat.
var in_vehicle := false
## After leaving the rover a held shoot button must be released first.
var _shoot_needs_release := false
## Phase 4W-05A: true while an LMB press was consumed by a UI control (prevents click-through firing).
var _mouse_shoot_blocked_by_ui := false
## Phase 4B: flying the survey drone. The explorer stands still at the launch
## point (visible, physics on) and takes no input; the drone reads WASD.
var remote_control := false
var build_mode_active := false
var ui_modal_open := false
## Phase 4W-01B: external water current (Neravoss Current Surge). Added to the move_and_slide step only (walls and floors
## still collide), never stored in velocity, capped in speed and duration, and it never takes input away.
const CURRENT_MAX_SPEED := 3.5
const CURRENT_MAX_S := 0.25
var current_push := Vector3.ZERO
var _current_left := 0.0
var frontier_water_check: Callable
## After the drone returns, held movement keys must be released first.
var _move_needs_release := false
var use_sim_input := false
var sim_move := Vector2.ZERO
var sim_shoot := false
var use_sim_aim := false
var sim_aim_point := Vector3.ZERO

var dash := DashController.new()
var fire_cooldown := CooldownTimer.new()

var _hit_left := 0.0
var _shoot_anim_left := 0.0
var _wish := Vector3.ZERO
var _sim_dash_request := false

@onready var aim_pivot: Node3D = $AimPivot
@onready var muzzle_socket: Marker3D = $AimPivot/MuzzleSocket
@onready var flashlight_socket: Node3D = $AimPivot/FlashlightSocket
@onready var flashlight: SpotLight3D = $AimPivot/FlashlightSocket/Flashlight
@onready var beam: MeshInstance3D = $AimPivot/FlashlightSocket/Beam
@onready var visual: PlayerVisual = $Visual


func _ready() -> void:
	InputSetup.ensure_actions()
	add_to_group("player")
	dash.duration = dash_duration
	dash.cooldown = dash_cooldown
	dash.buffer_window = dash_buffer
	dash.started.connect(_on_dash_started)
	fire_cooldown.interval = fire_interval
	hp = max_hp
	spawn_transform = global_transform
	if not camera_path.is_empty():
		camera = get_node_or_null(camera_path) as Camera3D
	_layout_beam()
	_set_aim_direction(Vector3.RIGHT)
	set_flashlight(flashlight_on)
	_bind_visual.call_deferred()


func _bind_visual() -> void:
	if camera == null:
		camera = get_viewport().get_camera_3d()
	visual.setup(camera, muzzle_socket)


func set_camera(p_camera: Camera3D) -> void:
	camera = p_camera
	if visual:
		visual.setup(camera, muzzle_socket)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_sim_dash_request = false
		_pending_click = null
		_mouse_shoot_blocked_by_ui = false
		velocity = Vector3.ZERO
		dash.clear_buffer()
		if click_orders:
			click_orders.cancel()
		_move_needs_release = true
		_shoot_needs_release = true


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_action(&"shoot"):
		# Block world firing if GUI handles this click; _unhandled_input clears the flag when the click reaches the world.
		_mouse_shoot_blocked_by_ui = event.pressed


static func _dash_modifiers_blocked() -> bool:
	return (Input.is_key_pressed(KEY_CTRL)
		or Input.is_key_pressed(KEY_ALT)
		or Input.is_key_pressed(KEY_META)
		or Input.is_key_pressed(KEY_PRINT))


static func dash_event_allowed(event: InputEvent) -> bool:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.ctrl_pressed or k.alt_pressed or k.meta_pressed:
			return false
		if k.keycode == KEY_PRINT or k.physical_keycode == KEY_PRINT:
			return false
	return event.is_action(&"dash")


func _unhandled_input(event: InputEvent) -> void:
	if build_mode_active or ui_modal_open or movement_locked or is_down or remote_control or in_vehicle:
		return
	if event is InputEventMouseButton and event.is_action_pressed(&"shoot"):
		_mouse_shoot_blocked_by_ui = false
	if click_orders and event is InputEventMouseButton and event.is_action_pressed(&"click_order"):
		_pending_click = event.position
		get_viewport().set_input_as_handled()


# --- Per-frame -----------------------------------------------------------

## Phase 4U: keep the held weapon sprite on the equipped primary weapon.
func _sync_held_weapon() -> void:
	if visual == null:
		return
	var par := get_parent()
	if par == null or not ("state" in par) or par.state == null or par.state.s4s == null:
		return
	var s4s: SandboxState4S = par.state.s4s
	if s4s.primary_weapon == visual.weapon_id:
		return
	var wdef := s4s.weapon_def(s4s.primary_weapon)
	var ca: Array = wdef.get("color", [1.0, 0.78, 0.35])
	visual.set_weapon(s4s.primary_weapon, Color(float(ca[0]), float(ca[1]), float(ca[2])))


func _physics_process(delta: float) -> void:
	_sync_held_weapon()
	dash.tick(delta)
	fire_cooldown.tick(delta)
	_hit_left = maxf(0.0, _hit_left - delta)
	_shoot_anim_left = maxf(0.0, _shoot_anim_left - delta)

	if _pending_click != null:
		if not build_mode_active and not ui_modal_open and traverse != "climb" and click_orders and camera and not is_down and not movement_locked and not remote_control and not use_sim_input:
			var hit := _resolve_click_hit(_pending_click)
			click_orders.clear_move()
			click_orders.clear_target()
			if hit.get("kind") == "enemy" and hit.get("collider") is Node3D:
				click_orders.lock_target(hit.collider as Node3D)
			else:
				var mineral := _pick_mineral(_pending_click, hit)
				if mineral != null:
					click_orders.lock_target(mineral)
		_pending_click = null
	_update_aim()

	if traverse == "climb":
		# Requests made mid-climb are dropped, not replayed when it ends.
		_sim_dash_request = false
		_pending_click = null
		_step_climb(delta)
		_update_visual()
		return
	if traverse == FREE_CLIMB:
		_pending_click = null
		_step_free_climb(delta)
		_sim_dash_request = false
		_update_visual()
		return
	var float_y := water_float_y(global_position)
	if diving:
		traverse = "dive"
	else:
		traverse = "swim" if not is_nan(float_y) and global_position.y < float_y + 0.8 else "walk"
	var swimming := traverse == "swim"
	var is_diving := traverse == "dive"
	if swimming:
		dash.reset()

	var move_input := Vector2.ZERO
	var want_dash := false
	var want_shoot := false
	if not is_down and not movement_locked and not remote_control and not ui_modal_open:
		if use_sim_input:
			move_input = sim_move
			want_dash = _sim_dash_request
			want_shoot = sim_shoot
		else:
			move_input = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
			want_dash = Input.is_action_just_pressed(&"dash") and not _dash_modifiers_blocked()
			want_shoot = false if (build_mode_active or _mouse_shoot_blocked_by_ui) else Input.is_action_pressed(&"shoot")
	_sim_dash_request = false
	if remote_control:
		_sim_dash_request = false
	if _move_needs_release:
		if move_input != Vector2.ZERO:
			move_input = Vector2.ZERO
			want_dash = false
		else:
			_move_needs_release = false
	if swimming:
		want_dash = false
		want_shoot = false

	var move_basis := Basis.from_euler(Vector3(deg_to_rad(-45.0), 0.0, 0.0)) if use_sim_input else _camera_basis()
	_wish = MovementMath.camera_relative(move_input, move_basis)
	if click_orders and click_orders.has_move_order and not use_sim_input and not is_down and not movement_locked and not remote_control and not ui_modal_open:
		if _wish != Vector3.ZERO or want_dash:
			click_orders.clear_move()
		else:
			_wish = click_orders.desired_direction(global_position, delta, _aim_hits_click_target)
	if _shoot_needs_release:
		if want_shoot:
			want_shoot = false
		else:
			_shoot_needs_release = false
	if traverse == "walk":
		if is_on_floor():
			climb6.rest(int(roundf(delta * 1000.0)))
		if not want_dash and _try_free_climb():
			_update_visual()
			return
	if is_diving:
		# Underwater diving allows waterproof energy pulse firing (LMB vs Neravoss) & sprint swim (Space).
		var hold_sprint := false
		if not use_sim_input and not is_down and not movement_locked and not remote_control and not ui_modal_open:
			hold_sprint = Input.is_action_pressed(&"dash") and not _dash_modifiers_blocked()
		dive_sprinting = hold_sprint and _wish.length_squared() > 0.01
		want_dash = false
	else:
		dive_sprinting = false
	if want_dash:
		var dir := _wish if _wish.length_squared() > 0.01 else aim_dir
		dash.request(dir)

	if is_diving:
		var dspeed := dive_sprint_speed if dive_sprinting else dive_speed
		var target_vx := _wish.x * dspeed * speed_scale * mount_scale
		var target_vz := _wish.z * dspeed * speed_scale * mount_scale
		var drag_t := 1.0 - exp(-7.5 * delta)
		velocity.x = lerpf(velocity.x, target_vx, drag_t)
		velocity.z = lerpf(velocity.z, target_vz, drag_t)
	elif dash.is_active():
		velocity.x = dash.direction.x * dash_speed
		velocity.z = dash.direction.z * dash_speed
	else:
		var speed := swim_speed if swimming else walk_speed
		velocity.x = _wish.x * speed * speed_scale * mount_scale
		velocity.z = _wish.z * speed * speed_scale * mount_scale

	if swimming:
		# Hold the explorer at the layer's water surface: feet level with the banks.
		velocity.y = clampf(((layer_base_y + float_y) - global_position.y) * 9.0, -2.0, 3.0)
	elif is_on_floor():
		velocity.y = minf(velocity.y, 0.0)
	else:
		velocity.y = maxf(velocity.y - gravity * delta, -max_fall_speed)

	# Streamed/edge floors: guard each XZ axis independently so diagonal movement slides smoothly
	# along seams & ledges while preventing walking or dashing off into unloaded voids.
	if click_orders and is_on_floor() and traverse == "walk" and Vector2(velocity.x, velocity.z).length_squared() > 0.001:
		var step_v := Vector3(velocity.x, 0.0, velocity.z) * delta
		var lead := Vector3(velocity.x, 0.0, velocity.z).normalized() * 0.18
		if not _has_ground_support(global_position + step_v + lead):
			var ok_x := absf(velocity.x) > 0.001 and _has_ground_support(global_position + Vector3(step_v.x + signf(velocity.x) * 0.18, 0.0, 0.0))
			var ok_z := absf(velocity.z) > 0.001 and _has_ground_support(global_position + Vector3(0.0, 0.0, step_v.z + signf(velocity.z) * 0.18))
			if not ok_x:
				velocity.x = 0.0
			if not ok_z:
				velocity.z = 0.0
	var push := Vector3.ZERO
	if _current_left > 0.0 and not is_down and not in_vehicle:
		push = Vector3(current_push.x, 0.0, current_push.z)
		_current_left = maxf(0.0, _current_left - delta)
	if _current_left <= 0.0:
		current_push = Vector3.ZERO   # the push ends with its window; nothing lingers
	velocity += push
	move_and_slide()
	if visual and traverse == "walk" and not dash.is_active() and not in_vehicle and not movement_locked and not _wish.is_zero_approx():
		visual.track_step(get_position_delta(), _camera_basis())
	elif visual and traverse in ["swim", "dive"]:
		visual.face_travel(get_position_delta(), _camera_basis())
	velocity -= push

	if global_position.y < layer_base_y + kill_height:
		push_warning("Player fell below kill height at %s; respawning." % global_position)
		respawn()
		return

	var locked_ore: Interactable = click_orders.target as Interactable if (click_orders and click_orders.has_locked_target() and click_orders.target is Interactable) else null
	if locked_ore != null:
		if want_shoot and not use_sim_input and Input.is_action_just_pressed(&"shoot"):
			mine_requested.emit(locked_ore)
	elif want_shoot and fire_cooldown.is_ready():
		fire_at(aim_point)

	if (swimming or is_diving) and Vector2(velocity.x, velocity.z).length() > 0.35:
		_swim_splash_t += delta
		var iv := 0.16 if dive_sprinting else 0.26
		if _swim_splash_t >= iv:
			_swim_splash_t = 0.0
			if is_inside_tree():
				var sp_parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
				var col := Color(0.58, 0.96, 1.0, 0.78) if is_diving else Color(0.32, 0.94, 0.88, 0.78)
				ActionJuiceScript.spawn_burst(sp_parent, global_position + Vector3(0.0, 0.32 if is_diving else 0.12, 0.0), col, 5, 1.5, 0.08, 0.38)
	else:
		_swim_splash_t = 0.0

	_update_visual()


func _has_ground_support(foot_pos: Vector3) -> bool:
	if not is_nan(water_float_y(foot_pos)):
		return true
	var space := get_world_3d().direct_space_state
	var support := PhysicsRayQueryParameters3D.create(foot_pos + Vector3.UP * 0.48,
		foot_pos + Vector3.DOWN * 1.85, ShotResolver.LAYER_WORLD, [get_rid()])
	if not space.intersect_ray(support).is_empty():
		return true
	# Sprint 8 / 12A: riding a Canopy Titan, the loaded ground ~7.5 m below the deck is real support (dash off its back);
	# this used to work only where a pond or a tall prop happened to lie under the deck edge. Voids still stop the explorer.
	if _on_megafauna_deck():
		var far := PhysicsRayQueryParameters3D.create(foot_pos + Vector3.UP * 0.48, foot_pos + Vector3.DOWN * 9.5,
			ShotResolver.LAYER_WORLD, [get_rid()])
		return not space.intersect_ray(far).is_empty()
	return false


func _on_megafauna_deck() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.4,
		ShotResolver.LAYER_WORLD, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var col: Variant = hit.get("collider")
	return col is Node and (col as Node).is_in_group("megafauna_deck")


const LOCKABLE_RESOURCE_KINDS := ["ore", "frontier_ore", "cave_vein", "uw_resource", "frontier_gather", "wetland_pollen", "route_fruit", "harvest_node", "creature_loot", "destructible_wall", "destructible_s5"]

func _pick_mineral(screen_pos: Vector2, hit: Dictionary) -> Interactable:
	var hit_col = hit.get("collider")
	if hit_col is Node:
		for node in get_tree().get_nodes_in_group("interactables"):
			var dw := node as Interactable
			if dw and dw.kind == "destructible_wall" and dw.enabled and dw.can_process() and dw.is_visible_in_tree():
				if dw.is_ancestor_of(hit_col as Node) and absf(dw.global_position.y - global_position.y) <= 5.0:
					return dw
	var nearest: Interactable
	var best := INF
	for node in get_tree().get_nodes_in_group("interactables"):
		var ore := node as Interactable
		if not ore or not (ore.kind in LOCKABLE_RESOURCE_KINDS) or not ore.enabled or not ore.can_process() or not ore.is_visible_in_tree():
			continue
		var center := ore.global_position + Vector3.UP * (1.0 if ore.kind == "destructible_wall" else 0.55)
		if camera.is_position_behind(center) or absf(center.y - global_position.y) > 4.0:
			continue
		if hit.get("kind") == "wall" and ore.kind != "destructible_wall" and camera.global_position.distance_to(hit.surface) + 0.6 < camera.global_position.distance_to(center):
			continue
		var pick_w := 1.35 if ore.kind == "destructible_wall" else 0.85
		var radius := maxf(24.0, camera.unproject_position(center + camera.global_basis.x * pick_w).distance_to(camera.unproject_position(center)))
		var distance := camera.unproject_position(center).distance_to(screen_pos)
		if distance <= radius and distance < best:
			best = distance
			nearest = ore
	return nearest


func _resolve_click_hit(screen_pos: Vector2) -> Dictionary:
	var exclude: Array[RID] = [get_rid()]
	var space := get_world_3d().direct_space_state
	var hit := AimResolver.from_camera(camera, screen_pos, space, exclude, aim_height, global_position.y)
	if hit.get("kind", "") == "enemy":
		return hit
	# Check swimmable water surface plane (River Glade, Wetlands, Frontier curved ponds, Cave pool)
	# so clicking water targets the surface at layer_base_y + 0.035 instead of RiverBed (y=-1.2) or void!
	var ray_o := camera.project_ray_origin(screen_pos)
	var ray_n := camera.project_ray_normal(screen_pos)
	var water_plane := Plane(Vector3.UP, layer_base_y + 0.035)
	var wp = water_plane.intersects_ray(ray_o, ray_n)
	if wp != null:
		var wp3: Vector3 = wp
		if not is_nan(water_float_y(wp3)):
			var blocked_by_wall: bool = bool(hit.get("valid", false)) and String(hit.get("kind", "")) == "wall" \
				and ray_o.distance_to(hit.surface as Vector3) + 0.25 < ray_o.distance_to(wp3)
			var high_surface: bool = bool(hit.get("valid", false)) and String(hit.get("kind", "")) == "floor" \
				and (hit.surface as Vector3).y > wp3.y + 0.25
			if not blocked_by_wall and not high_surface:
				return {
					"valid": true,
					"kind": "water",
					"surface": wp3,
					"point": wp3 + Vector3.UP * aim_height,
					"normal": Vector3.UP,
					"collider": null,
				}
	return hit


func clear_orders() -> void:
	# 4W-05A: cancel pending click/move/buffered dash requests without resetting dash cooldown
	# (opening Esc or a menu must never grant a free dash cooldown reset).
	_pending_click = null
	if click_orders:
		click_orders.cancel()
	_sim_dash_request = false
	dash.clear_buffer()
	_wish = Vector3.ZERO
	_shoot_needs_release = true


func require_shoot_release() -> void:
	_shoot_needs_release = true
	_pending_click = null
	_sim_dash_request = false
	dash.clear_buffer()


func _update_aim() -> void:
	if click_orders and click_orders.has_locked_target():
		var tpos := click_orders.target.global_position
		if absf(tpos.y - global_position.y) > 8.0:
			click_orders.clear_target()
		elif click_orders.target is Interactable and Vector2(tpos.x - global_position.x, tpos.z - global_position.z).length() > 14.0:
			click_orders.clear_target()
	if use_sim_aim:
		_apply_aim_point(sim_aim_point, sim_aim_point, "sim")
	elif click_orders and click_orders.has_locked_target():
		var point := click_orders.aim_target()
		var locked_kind := "ore" if click_orders.target is Interactable else "enemy"
		_apply_aim_point(point, point, locked_kind)
	elif camera and is_inside_tree():
		var vp := get_viewport()
		var mouse := vp.get_mouse_position()
		var exclude: Array[RID] = [get_rid()]
		var a := AimResolver.from_camera(camera, mouse, get_world_3d().direct_space_state,
			exclude, aim_height, global_position.y)
		if a.valid:
			_apply_aim_point(a.point, a.surface, a.kind)
		else:
			aim_valid = false
	_update_aim_preview()


func _apply_aim_point(point: Vector3, surface: Vector3, kind: String) -> void:
	aim_point = point
	aim_surface = surface
	aim_kind = kind
	aim_valid = true
	var d := MovementMath.flat_direction(global_position, point, 0.25)
	if d != Vector3.ZERO:
		_set_aim_direction(d)
	_point_flashlight(surface)


func _set_aim_direction(d: Vector3) -> void:
	aim_dir = d
	if aim_pivot:
		aim_pivot.basis = Basis.looking_at(d, Vector3.UP)
	if visual:
		visual.set_aim_screen_x(d.dot(_camera_right()))
		visual.track_aim(d, _camera_basis(), click_orders != null and click_orders.has_locked_target())


func _point_flashlight(target: Vector3) -> void:
	if flashlight_socket == null:
		return
	var from := flashlight_socket.global_position
	var flat := Vector2(target.x - from.x, target.z - from.z).length()
	var pitch := atan2(target.y - from.y, maxf(flat, 0.5))
	pitch = clampf(pitch, deg_to_rad(flashlight_min_pitch_deg), deg_to_rad(flashlight_max_pitch_deg))
	flashlight_socket.rotation = Vector3(pitch, 0.0, 0.0)


func _update_aim_preview() -> void:
	_aim_hits_click_target = false
	if not is_inside_tree() or muzzle_socket == null:
		return
	var exclude: Array[RID] = [get_rid()]
	var body_center := _body_center()
	var res := ShotResolver.resolve(get_world_3d().direct_space_state, body_center,
		muzzle_socket.global_position, aim_point, exclude, shot_range)
	aim_blocked = ShotResolver.is_blocked_before(res, muzzle_socket.global_position, aim_point)
	_aim_hits_click_target = click_orders != null and is_instance_valid(click_orders.target) and res.collider == click_orders.target


func _update_visual() -> void:
	if visual == null:
		return
	var moving := Vector2(velocity.x, velocity.z).length() > 0.2
	visual.track_aim(aim_dir, _camera_basis(), click_orders != null and click_orders.has_locked_target())
	visual.set_traverse("climb" if traverse == FREE_CLIMB else traverse)
	visual.update_state(_hit_left > 0.0, dash.is_active(), _shoot_anim_left > 0.0, moving)


# --- Actions -------------------------------------------------------------

## Fire one attack of the equipped weapon toward target. Respects the fire cooldown unless `force` is true (tests).
## Returns the ShotResolver result of the aim ray, plus (4W-01A) weapon_id, interval_s, deliveries (targets damaged) and pellets_hit.
##
## Phase 4W-01A pipeline (docs/WEAPON-SYSTEM-4W-01A.md):
##   cooldown  = attack_interval_ms / Guardian fire_rate_mult of THIS weapon (SandboxState4S.weapon_interval_s)
##   raw hit   = SandboxState4S.effective_damage(weapon, distance, false, diving, hop)  (all weapons, the rifle included)
##   delivery  = one apply_shot per target per attack: shotgun pellets that hit the same target are summed, never dropped
##   Guardians / AETHRON convert raw themselves (take_hit); ordinary creatures get WeaponCombat4W.creature_units (carry)
func fire_at(target: Vector3, force := false) -> Dictionary:
	if is_down:
		return {}
	if not force and not fire_cooldown.is_ready():
		return {}
	var d := MovementMath.flat_direction(global_position, target, 0.25)
	if d != Vector3.ZERO:
		_set_aim_direction(d)
	var exclude: Array[RID] = [get_rid()]
	var muzzle := muzzle_socket.global_position
	var s4s: SandboxState4S = null
	var par := get_parent()
	if par != null and "state" in par and par.state != null and par.state.s4s != null:
		s4s = par.state.s4s
	var wdef: Dictionary = s4s.active_weapon_def() if s4s != null else {}
	var wid := String(wdef.get("weapon_id", "pulse_rifle"))
	var interval_s := s4s.weapon_interval_s(wid) if s4s != null else fire_interval
	fire_cooldown.trigger(interval_s)
	var pattern := String(wdef.get("attack_pattern", "hitscan"))
	var eff_range := float(wdef.get("range", shot_range)) if not wdef.is_empty() else shot_range
	var res := ShotResolver.resolve(get_world_3d().direct_space_state, _body_center(),
		muzzle, target, exclude, eff_range)
	res["weapon_id"] = wid
	res["interval_s"] = interval_s
	last_shot = res
	_shoot_anim_left = visual.manifest.total_duration_sec("player_shoot") if visual and visual.manifest else 0.2
	if visual:
		visual.update_state(_hit_left > 0.0, dash.is_active(), true, false)
		visual.on_shot(res.direction)
	var fx_parent := get_tree().current_scene if get_tree().current_scene else get_parent()
	# Phase 4U: each weapon family has its own sound.
	SfxSynth.play_tone(self, SfxSynth.WEAPON_KINDS.get(wid, &"wpn_pulse"), -10.0)
	var wcol_arr: Array = wdef.get("color", [0.35, 0.92, 1.0])
	var wcol := Color(float(wcol_arr[0]), float(wcol_arr[1]), float(wcol_arr[2]), 0.92)
	var hits := {}   # instance id -> {node, raw, pellets, res}
	if pattern == "melee_arc":
		# S1 Plasma Blade: 120-degree melee arc sweep (zero energy). 4W-01A: needs a clear line from the explorer to the target
		# (no hits through walls), a similar height (no hits across cave layers) and a living target.
		var fwd: Vector3 = res.direction
		fwd.y = 0.0
		if fwd.length_squared() < 0.001:
			fwd = Vector3.FORWARD
		fwd = fwd.normalized()
		ActionJuice.spawn_burst(fx_parent, global_position + fwd * 1.4 + Vector3.UP * 0.8, wcol, 10, 3.0, 0.12, 0.24)
		for node in get_tree().get_nodes_in_group("enemy"):
			if node is Node3D and node.has_method("apply_shot") and ClickOrders.is_target_alive(node) and _secondary_eligible(node):
				var delta_v := (node as Node3D).global_position - global_position
				if absf(delta_v.y) > MELEE_MAX_DY:
					continue
				delta_v.y = 0.0
				var dist := delta_v.length()
				if dist <= eff_range and (dist < 0.2 or fwd.dot(delta_v.normalized()) >= 0.5) and _clear_line_to(node as Node3D, exclude):
					_queue_hit(hits, node, _raw_damage(s4s, wid, dist, 0), res)
					res["hit"] = true
	elif pattern == "cone_spread":
		# S1 Plasma Shotgun: independent rays (pellets) across a 32-degree fan, each with its own falloff and its own cover.
		var pellets := maxi(3, int(wdef.get("pellets", 5)))
		var base_dir: Vector3 = res.direction
		var pellets_fired := 0
		for pi in pellets:
			var ang := deg_to_rad(-SHOTGUN_HALF_SPREAD_DEG + (2.0 * SHOTGUN_HALF_SPREAD_DEG * float(pi) / float(pellets - 1)))
			var rdir: Vector3 = base_dir.rotated(Vector3.UP, ang)
			var pres := ShotResolver.resolve(get_world_3d().direct_space_state, _body_center(),
				muzzle, muzzle + rdir * eff_range, exclude, eff_range)
			pellets_fired += 1
			if pres.hit:
				var pc = pres.collider
				if pc is Node and (pc as Object).has_method("apply_shot"):
					var dist_p := global_position.distance_to(pres.position)
					_queue_hit(hits, pc, _raw_damage(s4s, wid, dist_p, 0), pres)
				ActionJuice.spawn_burst(fx_parent, pres.position, wcol, 4, 2.0, 0.09, 0.22)
		res["pellets_fired"] = pellets_fired
	else:
		if res.hit:
			var c = res.collider
			if c is Node and (c as Object).has_method("apply_shot"):
				var dist_h := global_position.distance_to(res.position)
				_queue_hit(hits, c, _raw_damage(s4s, wid, dist_h, 0), res)
				# S1 Arc Blaster: chain lightning to up to 2 nearby hostile enemies (never hits allies/companions/NPCs).
				# 4W-01A: hops skip dead targets and need a clear line from the previous target.
				if pattern == "chain_arc" and s4s != null:
					var hops := int(wdef.get("chain_hops", 2))
					var hit_nodes := [c]
					var prev_pos: Vector3 = res.position
					for h in range(1, hops + 1):
						var best_n: Node3D = null
						var best_d := 6.5
						var cands: Array = []
						for en in get_tree().get_nodes_in_group("enemy"):
							if en is Node3D and not hit_nodes.has(en) and en.has_method("apply_shot") and _secondary_eligible(en):
								var d_en := (en as Node3D).global_position.distance_to(prev_pos)
								if d_en < best_d:
									cands.append([d_en, en])
						cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
						for cd in cands:   # nearest first; one line-of-sight ray per candidate until one is clear
							if ClickOrders.is_target_alive(cd[1]) and _clear_line_between(prev_pos, cd[1] as Node3D, exclude):
								best_d = float(cd[0])
								best_n = cd[1] as Node3D
								break
						if best_n == null:
							break
						hit_nodes.append(best_n)
						_queue_hit(hits, best_n, _raw_damage(s4s, wid, best_d, h), res)
						prev_pos = best_n.global_position + Vector3.UP * 0.8
						ActionJuice.spawn_burst(fx_parent, prev_pos, wcol, 8, 2.4, 0.10, 0.28)
			SpriteFx.spawn_impact(fx_parent, res.position, res.normal)
			if wid != "pulse_rifle":
				ActionJuice.spawn_burst(fx_parent, res.position, wcol, 7, 2.2, 0.10, 0.25)
	var delivered := _deliver_hits(hits, wid, s4s, fx_parent)
	res["deliveries"] = delivered.size()
	var pellets_on_targets := 0
	for e in hits.values():
		pellets_on_targets += int(e.pellets)
	res["pellets_hit"] = pellets_on_targets
	last_deliveries = delivered
	_attack_feedback(res, fx_parent)
	shot_fired.emit(res)
	return res


const MELEE_MAX_DY := 1.6
const SHOTGUN_HALF_SPREAD_DEG := 16.0
## Phase 4W-01A diagnostics (not saved): what the last attack delivered, per target.
var last_deliveries: Array = []
var _feedback_cd := 0.0


func _raw_damage(s4s: SandboxState4S, wid: String, dist: float, hop: int) -> float:
	if s4s == null:
		return float(WeaponCombat4W.REFERENCE_DAMAGE_FALLBACK) * float(shot_damage)
	return s4s.effective_damage(wid, dist, false, diving, hop)


func _queue_hit(hits: Dictionary, node: Object, raw: float, hit_res: Dictionary) -> void:
	var key := node.get_instance_id()
	if hits.has(key):
		hits[key].raw = float(hits[key].raw) + raw
		hits[key].pellets = int(hits[key].pellets) + 1
	else:
		hits[key] = {"node": node, "raw": raw, "pellets": 1, "res": hit_res}


## One apply_shot per target. Guardians / AETHRON receive the raw weapon damage and the weapon id; ordinary creatures receive
## integer creature units (Pulse Rifle shot = shot_damage = 1) with the fraction carried on the creature.
func _deliver_hits(hits: Dictionary, wid: String, s4s: SandboxState4S, fx_parent: Node) -> Array:
	var out: Array = []
	var ref := WeaponCombat4W.reference_damage(s4s)
	for key in hits:
		var e: Dictionary = hits[key]
		var node: Object = e.node
		if not is_instance_valid(node) or not ClickOrders.is_target_alive(node):
			continue
		var raw := float(e.raw)
		var hres: Dictionary = (e.res as Dictionary).duplicate()
		hres["weapon_id"] = wid
		hres["raw_damage"] = raw
		hres["pellets_hit"] = int(e.pellets)
		if node is GuardianBoss or node is AethronBoss:
			node.apply_shot(int(round(raw)), hres)
			out.append({"target": node, "raw": raw, "pellets": int(e.pellets), "units": -1})
			continue
		var carry := float(node.get_meta(WeaponCombat4W.CARRY_META, 0.0))
		var cu := WeaponCombat4W.creature_units(raw, ref, float(shot_damage), carry)
		node.set_meta(WeaponCombat4W.CARRY_META, float(cu[1]))
		var dealt := int(cu[0])
		if dealt > 0:
			node.apply_shot(dealt, hres)
		elif node is Node3D and fx_parent != null and (node as Node3D).is_inside_tree():
			# below one unit: the hit counts (carried) but takes no HP yet; show a small graze so the hit still reads
			ActionJuice.spawn_burst(fx_parent, (node as Node3D).global_position + Vector3.UP * 0.8, Color(1.0, 0.9, 0.6, 0.7), 3, 1.2, 0.06, 0.18)
		out.append({"target": node, "raw": raw, "pellets": int(e.pellets), "units": dealt})
		# 4W-05B: the Venom burn reaches hostile creatures too (same rate / duration / refresh rule as on Guardians).
		var rate := _venom_rate(wid)
		if rate > 0.0 and node is Node3D:
			CreatureVenom.apply_to(node as Node3D, rate, ref, float(shot_damage))
	return out


## 4W-05B: dot_dps of the crafted Guardian equipment of the weapon that fired (0 for every other weapon).
func _venom_rate(wid: String) -> float:
	var par := get_parent()
	if par == null or not ("state" in par) or par.state == null or par.state.guardian4r == null:
		return 0.0
	return float(WeaponCombat4W.guardian_weapon_effects(par.state.guardian4r, wid).get("dot_dps", 0.0))


## 4W-05B: a secondary target of an Arc hop or a Blade sweep. Passive wildlife (a plain WildlifeBody) and a sleeping Guardian
## are only hit when the explorer locked them on purpose; hostile creatures, engaged Guardians and AETHRON are always eligible.
func _secondary_eligible(node: Object) -> bool:
	var locked: bool = click_orders != null and click_orders.has_locked_target() and click_orders.target == node
	if node is WildlifeBody and not CreatureVenom.is_hostile_creature(node):
		return locked
	# a hop or a sweep never starts a Guardian encounter: a sleeping Guardian is only hit on purpose (locked)
	if node is GuardianBoss and not (node as GuardianBoss).is_engaged():
		return locked
	return true


## Clear world line from the explorer's body to `node` (melee).
func _clear_line_to(node: Node3D, exclude: Array[RID]) -> bool:
	return _clear_line_between(_body_center(), node, exclude)


func _clear_line_between(from: Vector3, node: Node3D, exclude: Array[RID]) -> bool:
	var to := (node.call("aim_center") as Vector3) if node.has_method("aim_center") else node.global_position + Vector3.UP * 0.8
	var q := PhysicsRayQueryParameters3D.create(from, to, ShotResolver.LAYER_WORLD, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider == node


## 4W-01A feedback for a locked target the attack could not reach: "BLOCKED" (cover) or "OUT OF RANGE". Rate-limited.
func _attack_feedback(res: Dictionary, fx_parent: Node) -> void:
	if click_orders == null or not click_orders.has_locked_target() or click_orders.target is Interactable:
		return
	var tgt: Node3D = click_orders.target as Node3D
	if tgt == null or int(res.get("deliveries", 0)) > 0:
		return
	# game time (physics frames), not the wall clock: the same in a slow frame, a pause or a fixed-fps test run
	var now := float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)
	if now < _feedback_cd:
		return
	var tdist := global_position.distance_to(tgt.global_position)
	var wrange := shot_range
	var par := get_parent()
	if par != null and "state" in par and par.state != null and par.state.s4s != null:
		wrange = float(par.state.s4s.weapon_def(String(res.get("weapon_id", "pulse_rifle"))).get("range", shot_range))
	var txt := ""
	if tdist > wrange + 0.5:
		txt = "OUT OF RANGE"
	elif bool(res.get("hit", false)) and res.get("collider") != tgt:
		txt = "BLOCKED"
	if txt == "":
		return
	_feedback_cd = now + 1.2
	last_feedback = txt
	if fx_parent != null:
		ActionJuice.spawn_floating_text(fx_parent, (res.get("position", global_position) as Vector3) + Vector3.UP * 0.4 if txt == "BLOCKED" else global_position + Vector3.UP * 2.2,
			txt, Color(0.75, 0.85, 1.0) if txt == "BLOCKED" else Color(1.0, 0.72, 0.45), 22, 0.7)


var last_feedback := ""


## Water float height under `p`, or NAN when not over a water area.
func water_float_y(p: Vector3) -> float:
	if layer_base_y > -10.0:
		for w in water_areas:
			var r: Rect2 = w.rect
			if r.has_point(Vector2(p.x, p.z)):
				return float(w.float_y)
	if frontier_water_check.is_valid() and frontier_water_check.call(p):
		return 0.03
	return NAN


## Climb along `points` (world space; first point is where the climb starts).
## Returns false when not walking or the path is too short.
func start_climb(points: Array) -> bool:
	if traverse != "walk" or is_down or points.size() < 2:
		return false
	_climb_points.clear()
	_climb_lengths.clear()
	for p in points:
		_climb_points.append(p)
	for i in range(1, _climb_points.size()):
		_climb_lengths.append(_climb_points[i - 1].distance_to(_climb_points[i]))
	_climb_t = 0.0
	traverse = "climb"
	if visual: visual.face_travel(_climb_points[-1] - _climb_points[0], _camera_basis())
	velocity = Vector3.ZERO
	dash.reset()
	if click_orders:
		click_orders.cancel()
	global_position = _climb_points[0]
	return true


func is_climbing() -> bool:
	return traverse == "climb"


func _step_climb(delta: float) -> void:
	_climb_t = minf(1.0, _climb_t + delta / maxf(climb_s, 0.05))
	var total := 0.0
	for l in _climb_lengths:
		total += l
	var along := _climb_t * total
	var pos := _climb_points[-1]
	for i in _climb_lengths.size():
		if along <= _climb_lengths[i] or i == _climb_lengths.size() - 1:
			var f := clampf(along / maxf(_climb_lengths[i], 0.001), 0.0, 1.0)
			pos = _climb_points[i].lerp(_climb_points[i + 1], f)
			break
		along -= _climb_lengths[i]
	global_position = pos
	velocity = Vector3.ZERO
	if _climb_t >= 1.0:
		traverse = "walk"
		reset_physics_interpolation()


# --- Sprint 6 freeform climbing ----------------------------------------------------------------------------------------

func is_free_climbing() -> bool:
	return traverse == FREE_CLIMB


func _climb_held() -> bool:
	if use_sim_input:
		return sim_climb_hold
	return Input.is_action_pressed(&"handbrake") and not ui_modal_open


func _is_climbable_collider(col: Object) -> bool:
	var n := col as Node
	var depth := 0
	while n != null and depth < 5:
		if n.is_in_group("climbable"):
			return true
		n = n.get_parent()
		depth += 1
	return false


## Chest-height probe for a climbable wall in flat direction `dir`: {normal (flat, unit), top_y, collider} or {} when none.
func probe_climb_wall(dir: Vector3) -> Dictionary:
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length_squared() < 0.0001 or not is_inside_tree():
		return {}
	d = d.normalized()
	var space := get_world_3d().direct_space_state
	var excl: Array[RID] = [get_rid()]
	var from := global_position + Vector3(0.0, 0.9, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, from + d * 0.85, ShotResolver.LAYER_WORLD, excl)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return {}
	var n: Vector3 = hit.normal
	var hp: Vector3 = hit.position
	var nf := Vector3(n.x, 0.0, n.z)
	if nf.length_squared() < 0.0001:
		return {}
	nf = nf.normalized()
	var top_from := hp - nf * 0.3 + Vector3(0.0, ClimbRulesS6.MAX_WALL_H + 0.5, 0.0)
	var tq := PhysicsRayQueryParameters3D.create(top_from, Vector3(top_from.x, global_position.y - 0.2, top_from.z), ShotResolver.LAYER_WORLD, excl)
	tq.collide_with_areas = false
	var top := space.intersect_ray(tq)
	if top.is_empty():
		return {}
	var top_y := float((top.position as Vector3).y)
	if not ClimbRulesS6.is_climbable(n, _is_climbable_collider(hit.collider), top_y - global_position.y):
		return {}
	return {"normal": nf, "top_y": top_y, "collider": hit.collider}


func _try_free_climb() -> bool:
	if not _climb_held() or _wish.length_squared() < 0.01 or not is_on_floor():
		return false
	var chk := climb6.can_start({"modal": ui_modal_open, "down": is_down, "locked": movement_locked, "vehicle": in_vehicle,
		"remote": remote_control, "swimming": traverse != "walk", "fixed_climb": false})
	if not bool(chk.ok):
		return false
	var probe := probe_climb_wall(_wish)
	if probe.is_empty():
		return false
	_wall_n = probe.normal
	traverse = FREE_CLIMB
	climb6.on_start()
	velocity = Vector3.ZERO
	dash.reset()
	if click_orders:
		click_orders.cancel()
	if visual:
		visual.face_travel(-_wall_n, _camera_basis())
	return true


func _step_free_climb(delta: float) -> void:
	var ms := int(roundf(delta * 1000.0))
	if ui_modal_open or is_down or movement_locked or in_vehicle or remote_control:
		end_free_climb(false)
		return
	var mi := Vector2.ZERO
	var let_go := _sim_dash_request
	if use_sim_input:
		mi = sim_move
	else:
		mi = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		let_go = let_go or Input.is_action_just_pressed(&"dash")
	if let_go:
		end_free_climb(true)
		return
	var n := _wall_n
	var tangent := Vector3(-n.z, 0.0, n.x)
	var cam_right := Vector3.RIGHT if use_sim_input else _camera_basis().x
	if tangent.dot(Vector3(cam_right.x, 0.0, cam_right.z)) < 0.0:
		tangent = -tangent
	var up_in := -mi.y
	velocity = Vector3.UP * up_in * ClimbRulesS6.CLIMB_SPEED + tangent * mi.x * ClimbRulesS6.SIDE_SPEED - n * 0.8
	move_and_slide()
	if not climb6.step(ms, mi.length() > 0.2, _climb_held()):
		end_free_climb(false)
		return
	var probe := probe_climb_wall(-n)
	if probe.is_empty():
		if up_in > 0.1 and try_mantle(n):
			return
		end_free_climb(false)
		return
	_wall_n = probe.normal
	if up_in < -0.1 and is_on_floor():
		end_free_climb(false)


## Top of the cliff: step onto the ledge behind the face when the explorer's body fits there (no clipping into Layer-1).
func try_mantle(n: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var excl: Array[RID] = [get_rid()]
	var over := global_position - n * 0.6
	var q := PhysicsRayQueryParameters3D.create(over + Vector3(0.0, 2.2, 0.0), over + Vector3(0.0, -0.4, 0.0), ShotResolver.LAYER_WORLD, excl)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if hit.is_empty() or not ClimbRulesS6.is_floor_normal(hit.normal as Vector3):
		return false
	var land: Vector3 = (hit.position as Vector3) + Vector3(0.0, 0.03, 0.0)
	var cs := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if cs != null and cs.shape != null:
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = cs.shape
		sq.transform = Transform3D(cs.global_basis, land + (cs.global_position - global_position) + Vector3(0.0, 0.02, 0.0))
		sq.collision_mask = ShotResolver.LAYER_WORLD
		sq.exclude = excl
		if not space.intersect_shape(sq, 1).is_empty():
			return false
	global_position = land
	velocity = Vector3.ZERO
	traverse = "walk"
	climb6.on_mantle()
	reset_physics_interpolation()
	return true


## Let go of the wall: normal gravity takes over, pushed a little off the face (a hop with Space).
func end_free_climb(hop: bool) -> void:
	if traverse != FREE_CLIMB:
		return
	traverse = "walk"
	velocity = _wall_n * (2.4 if hop else 0.8) + (Vector3.UP * 1.6 if hop else Vector3.ZERO)


func request_dash() -> void:
	_sim_dash_request = true


## Healing from items and abilities (the one place HP goes up outside a respawn). Capped at max HP; nothing happens while down.
func heal(amount: int) -> void:
	if is_down or amount <= 0:
		return
	hp = mini(max_hp, hp + amount)
	health_changed.emit(hp, max_hp)


## Phase 4W-01B: a short horizontal push (m/s) for up to CURRENT_MAX_S seconds; re-applied each frame while the current lasts.
func apply_current(v: Vector3, duration := 0.1) -> void:
	current_push = Vector3(v.x, 0.0, v.z).limit_length(CURRENT_MAX_SPEED)
	_current_left = clampf(duration, 0.0, CURRENT_MAX_S)


## Diagnostics (not saved): where the last damage came from (QA reads it to tell Guardian hits from other sources).
var last_hit_from := Vector3.ZERO


func take_hit(amount: int, _from: Vector3 = Vector3.ZERO, bio := false) -> void:
	if is_down or amount <= 0 or in_vehicle:
		return
	last_hit_from = _from
	var dealt := amount
	var cut := 1.0 - (1.0 - damage_reduction) * (1.0 - (bio_resist if bio else 0.0))
	if cut > 0.0:
		_dmg_carry += float(amount) * (1.0 - cut)
		dealt = int(floor(_dmg_carry + 0.0001))
		_dmg_carry -= float(dealt)
	hp = maxi(0, hp - dealt)
	_hit_left = hit_stun
	if visual:
		visual.update_state(true, false, false, false)
		visual.on_hit()
	health_changed.emit(hp, max_hp)
	if hp == 0:
		is_down = true
		velocity = Vector3.ZERO
		downed.emit()


func toggle_flashlight() -> void:
	set_flashlight(not flashlight_on)


func set_flashlight(on: bool) -> void:
	flashlight_on = on
	if flashlight:
		flashlight.visible = on
	if beam:
		beam.visible = on
	flashlight_toggled.emit(on)


func respawn() -> void:
	reset_to(spawn_transform.origin)


## Full restore: HP to Max HP, downed state cleared, timers and position reset. Only for a NEW game, a legitimate respawn
## (the Clone Bay), a save restore (the scene then writes the saved HP back) and the R key / test fixtures. Scene transitions
## (caves, layers, dungeons, Beacon travel) use `teleport_to`, which never heals (4W-04).
func reset_to(position_: Vector3) -> void:
	_move_to(position_)
	hp = max_hp
	is_down = false
	health_changed.emit(hp, max_hp)


## Phase 4W-04: an ordinary scene transition. Same motion / order / timer reset as `reset_to` but HP, Max HP and the downed
## state are left exactly as they are: entering or leaving a cave, changing layer, entering a dungeon or travelling by Beacon
## must never heal and must never revive a downed explorer.
func teleport_to(position_: Vector3) -> void:
	_move_to(position_)
	health_changed.emit(hp, max_hp)


## Sprint 2 toroidal overworld: carried across a seam by a whole lattice vector. Unlike
## `teleport_to` nothing else changes (velocity, dash, traverse state, orders keep running):
## every stored world point moves by the same vector and the physics interpolation restarts
## from the new spot, so the camera never sees a 2 km interpolated sweep.
func wrap_shift(shift: Vector3) -> void:
	global_position += shift
	aim_point += shift
	aim_surface += shift
	sim_aim_point += shift
	for i in _climb_points.size():
		_climb_points[i] += shift
	if click_orders:
		click_orders.wrap_shift(shift)
	reset_physics_interpolation()


func _move_to(position_: Vector3) -> void:
	_pending_click = null
	_dmg_carry = 0.0
	current_push = Vector3.ZERO
	_current_left = 0.0
	if click_orders:
		click_orders.cancel()
	_set_in_vehicle(false)
	remote_control = false
	_move_needs_release = false
	global_position = position_
	velocity = Vector3.ZERO
	traverse = "walk"
	_hit_left = 0.0
	_shoot_anim_left = 0.0
	dash.reset()
	fire_cooldown.reset()
	reset_physics_interpolation()


# --- Helpers -------------------------------------------------------------

func is_hit_active() -> bool:
	return _hit_left > 0.0


func is_shoot_anim_active() -> bool:
	return _shoot_anim_left > 0.0


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func _body_center() -> Vector3:
	return global_position + Vector3.UP * muzzle_socket.position.y


func _camera_basis() -> Basis:
	if camera:
		return camera.global_basis
	return Basis.from_euler(Vector3(deg_to_rad(-45.0), 0.0, 0.0))


func _camera_right() -> Vector3:
	var r := _camera_basis().x
	r.y = 0.0
	return r.normalized() if r.length_squared() > 1e-6 else Vector3.RIGHT


func _on_dash_started(direction: Vector3) -> void:
	if visual:
		visual.update_state(_hit_left > 0.0, true, false, true)
		visual.on_dash_start(direction)
	dash_started.emit(direction)


## Fit the visual cone to the SpotLight3D range/angle. Purely cosmetic: the
## beam never decides hits.
func _layout_beam() -> void:
	if beam == null or flashlight == null:
		return
	var length := minf(flashlight.spot_range, 7.2)
	var mesh := beam.mesh as CylinderMesh
	if mesh:
		mesh.height = length
		mesh.top_radius = 0.04
		mesh.bottom_radius = length * tan(deg_to_rad(flashlight.spot_angle)) * 0.85
	beam.transform = Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0)), Vector3(0.0, 0.0, -length * 0.5))
	var mat := beam.get_surface_override_material(0) as ShaderMaterial
	if mat:
		mat.set_shader_parameter(&"beam_length", length)


# --- Rover (Phase 4A) -------------------------------------------------------

## Board: drop every queued order (click move/attack, dash buffer, pending click).
func enter_vehicle() -> void:
	_drop_orders()
	_set_in_vehicle(true)


## Leave at a checked walkable spot. Orders given before boarding are gone and
## a shoot button still held from the drive does nothing until released.
func leave_vehicle(at: Vector3) -> void:
	_drop_orders()
	_set_in_vehicle(false)
	global_position = at
	traverse = "walk"
	reset_physics_interpolation()
	_shoot_needs_release = true


func _drop_orders() -> void:
	_pending_click = null
	if click_orders:
		click_orders.cancel()
	_sim_dash_request = false
	dash.reset()
	velocity = Vector3.ZERO
	_wish = Vector3.ZERO


func _set_in_vehicle(on: bool) -> void:
	in_vehicle = on
	visible = not on
	set_physics_process(not on)
	($CollisionShape3D as CollisionShape3D).disabled = on


# --- Survey drone (Phase 4B) -----------------------------------------------------

## Hand control to the drone: queued orders are dropped and the explorer stops.
func begin_remote() -> void:
	_drop_orders()
	remote_control = true


## Control comes back: nothing queued fires, and held movement or shoot keys
## do nothing until released.
func end_remote() -> void:
	_drop_orders()
	remote_control = false
	_move_needs_release = true
	_shoot_needs_release = true
