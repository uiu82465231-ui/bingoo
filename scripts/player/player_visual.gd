class_name PlayerVisual
extends Node3D
## Single controller for every player sprite. Gameplay code sends state; this
## node only decides what to show. Priority: Hit > Dash > Shoot > Walk > Idle.
## Timing of dash/shot/hit is owned by gameplay; frames only communicate it.

const PLAYER_ANIMS := ["player_idle", "player_walk", "player_dash", "player_shoot", "player_hit"]
const LOOPING := [&"idle", &"walk"]
# Combat poses come from CharacterArt (new painted art, else the placeholder).
var TEX_PLAYER_IDLE: Texture2D = CharacterArt.texture("explorer", "idle")
var TEX_PLAYER_RUN: Texture2D = CharacterArt.texture("explorer", "run")
var TEX_PLAYER_RUN_2: Texture2D = CharacterArt.texture("explorer", "run_2")
var TEX_PLAYER_DASH: Texture2D = CharacterArt.texture("explorer", "dash")
var TEX_PLAYER_HIT: Texture2D = CharacterArt.texture("explorer", "hit")
var TEX_PLAYER_MINE: Texture2D = CharacterArt.texture("explorer", "mine")
var TEX_PLAYER_SHOOT: Texture2D = CharacterArt.texture("explorer", "shoot")
var TEX_PLAYER_INTERACT: Texture2D = CharacterArt.texture("explorer", "interact")
const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")

@export var pixel_size := SpriteFx.DEFAULT_PIXEL_SIZE
@export var flip_dead_zone := 0.12
## Swap dash_02 for the optional dash_alt pose from the start pack.
@export var use_dash_alt := false
## Height of the body centre used to place the dash streak.
@export var streak_height := 0.75

var manifest: SpriteManifest
var current: StringName = &""
## Activity pose that outranks the combat states (1B: mine, recover, down,
## revive). Set/cleared by gameplay; empty = normal priority rules.
var override_anim: StringName = &""
var flipped := false
var camera: Camera3D

@onready var body: AnimatedSprite3D = $Body
@onready var dash_streak: AnimatedSprite3D = $DashStreak
@onready var muzzle_flash: AnimatedSprite3D = $MuzzleFlash

var _muzzle_anchor: Node3D
var _muzzle_dir := Vector3.RIGHT
var _streak_dir := Vector3.RIGHT
var _combat_pivot: Node3D
var weapon_id := ""
## Phase 4V: where the explorer frames come from ("slot:player.explorer" or "4d") and their scale.
var anim_source := "4d"
var anim_pixel_size := ANIM4D_PIXEL_SIZE
## Phase 4V: the tool in hand while mining / cutting / harvesting (shown only with the Batch A sheet, whose hands
## are empty; the 4D mine frames already paint a pick).
var tool_id := ""
var tool_family := "mining"
var tool_visible := false
var _tool_sprite: Sprite3D
var weapon_color := Color(1.0, 0.78, 0.35, 0.85)
var weapon_visible := false
var _weapon_sprite: Sprite3D
var _weapon_glow: Sprite3D
var _combat_sprite: Sprite3D
var _moving := false
var _anim_t := 0.0
var _flash_left := 0.0
var _run_frame_t := 0.0
var _run_step_t := 0.0
var _shoot_pose_left := 0.0
var _traverse_mode := "walk"
var _anim4d_frames := {}
var _anim4d_state := "idle"
var _anim4d_loaded := false

const ANIM4D_ROOT := "res://assets/sprites/animations_4d/explorer/"
const ANIM4D_COUNTS := {
	"idle": 4,
	"walk": 6,
	"dash": 4,
	"mine": 6,
	"shoot": 4,
	"swim": 6,
	"climb": 6,
	"hit": 2,
	"down": 2,
	"revive": 3,
}
const ANIM4D_FPS := {
	"idle": 4.0,
	"walk": 10.0,
	"dash": 14.0,
	"mine": 11.0,
	"shoot": 12.0,
	"swim": 8.0,
	"climb": 8.0,
	"hit": 8.0,
	"down": 3.0,
	"revive": 6.0,
}
const ANIM4D_PIXEL_SIZE := 0.0084
## Phase 4U held weapon (tools/art/paint_weapons_4u.py): 40x16 px side views, grip pivot at px (9, 10).
const WEAPON_DIR := "res://assets/sprites/weapons_4u/"
const WEAPON_PIXEL := 0.012
const WEAPON_HELD_STATES := ["idle", "walk", "shoot", "dash"]
## Grip position per pose, measured on the rendered 45-degree view (hand height of the painted 4D frames).
const WEAPON_HAND := {"idle": Vector2(0.27, 0.94), "walk": Vector2(0.27, 0.96), "shoot": Vector2(0.34, 1.06), "dash": Vector2(0.20, 1.00)}


# The old 4D boot line is 12 texels from the bottom, its silhouette 156
# texels high. The new 80px tiles use 4 and 52 respectively at triple pitch.
const FIELD_PIXEL := ANIM4D_PIXEL_SIZE * 3.0
const STRIDE_METRES := 64.0 * FIELD_PIXEL
const HEADINGS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
var travel_heading := 4
var aim_heading := 4
var shown_heading := 4
var walk_phase := 0.0
var field_active := false
var _field := {}
var _targeting := false
var _ore_heading := -1
var _swing := 0.0
var _override_time := 0.0


## Undo yaw, retaining the eight equal ground sectors even with foreshortening.
static func heading(direction: Vector3, view: Basis, previous: int) -> int:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 0.0000001:
		return previous
	var right := Vector3(view.x.x, 0, view.x.z).normalized()
	var north := Vector3.UP.cross(right)
	return posmod(roundi(atan2(flat.dot(right), flat.dot(north)) * 4.0 / PI), 8)


func track_step(step: Vector3, view: Basis) -> void:
	var flat := Vector3(step.x, 0.0, step.z)
	if flat.length_squared() < 0.0000001:
		return
	travel_heading = heading(flat, view, travel_heading)
	walk_phase = fposmod(walk_phase + flat.length() / STRIDE_METRES, 1.0)


func face_travel(direction: Vector3, view: Basis) -> void:
	travel_heading = heading(direction, view, travel_heading)


func track_aim(direction: Vector3, view: Basis, locked: bool) -> void:
	aim_heading = heading(direction, view, aim_heading)
	_targeting = locked


func ore_pose(direction: Vector3, swing: MiningAction) -> void:
	_ore_heading = heading(direction, camera.global_basis if camera else Basis.IDENTITY, travel_heading)
	# The action owns the strike, including upgraded tools and interrupted swings.
	_swing = (1.0 - (swing.elapsed_ms - swing.hit_ms) / maxf(1, swing.total_ms - swing.hit_ms)
		if swing.has_hit else swing.elapsed_ms / swing.hit_ms)
	_swing = clampf(_swing, 0, 1)


func _field_pose(st: String) -> bool:
	var digging := st == "mine" and _ore_heading >= 0 and _tool_sprite.texture != null
	var aiming := st == "shoot" or (_targeting and st == "idle")
	var clip := "aim" if aiming or digging else st
	if st == "shoot" and not _field.get("shoot", []).is_empty():
		clip = "shoot"
	elif st == "mine" and not _field.get("mine", []).is_empty():
		clip = "mine"
	elif st in ["idle", "walk"] and not aiming and get_parent() is PlayerController and get_parent().mount_scale != 1.0:
		if not _field.get("mount", []).is_empty():
			clip = "mount"
	if not _field.has(clip) or _field[clip].is_empty():
		return false
	shown_heading = _ore_heading if digging else (aim_heading if aiming else travel_heading)
	var row: Array = _field[clip][shown_heading]
	var index := int(_anim_t * float(ANIM4D_FPS.get(clip, 5))) % row.size()
	match clip:
		"walk": index = floori(walk_phase * row.size())
		"mine":
			if digging: index = roundi(_swing * (row.size() - 1))
		"shoot": index = clampi(int((0.14 - _shoot_pose_left) * row.size() / 0.14), 0, row.size() - 1)
		"revive": index = mini(int(_override_time * 6), row.size() - 1)
	_combat_sprite.pixel_size = FIELD_PIXEL
	_combat_sprite.flip_h = false
	_set_combat_texture(row[index])
	_combat_sprite.offset.y = 32.0
	_combat_sprite.shaded = false
	_sync_weapon(st)
	if digging:
		tool_visible = true
		_tool_sprite.visible = true
		var sx := -1.0 if shown_heading > 4 else 1.0
		_tool_sprite.flip_h = sx < 0
		_tool_sprite.offset = Vector2(11.0 * sx, 2.0)
		_tool_sprite.position = _grip(0.30 * sx, 0.92 - 0.12 * _swing)
		var swing_angle := sx * lerpf(1.05, -0.62, _swing)
		if camera and SpriteManifest.study_id() == "B":
			# Fixed-Y billboard ignores local roll. Rotate in the camera plane around the painted grip.
			_tool_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			_tool_sprite.global_basis = camera.global_basis * Basis(Vector3.BACK, swing_angle)
		else:
			_tool_sprite.rotation.z = swing_angle
	return true


static func select_state(hit_active: bool, dash_active: bool, shoot_active: bool, moving: bool) -> StringName:
	if hit_active:
		return &"hit"
	if dash_active:
		return &"dash"
	if shoot_active:
		return &"shoot"
	if moving:
		return &"walk"
	return &"idle"


func _ready() -> void:
	manifest = SpriteManifest.load_default()
	if not manifest.is_valid():
		push_error("PlayerVisual: manifest invalid: %s" % ", ".join(manifest.errors))
		return
	SpriteFx.configure_character(body, 1.0, pixel_size)
	body.sprite_frames = manifest.build_sprite_frames(PLAYER_ANIMS, "player_")
	if use_dash_alt and manifest.has_asset("player/dash_alt"):
		var frames := body.sprite_frames
		frames.set_frame(&"dash", 1, manifest.texture("player/dash_alt"), frames.get_frame_duration(&"dash", 1))
	body.offset = manifest.sprite_offset("player/idle_01")
	body.visible = false

	_load_anim4d()
	if anim_source == "4d":
		for clip in ["idle", "walk", "aim", "dash", "mine", "shoot", "swim", "climb", "hit", "down", "revive", "mount"]:
			_field[clip] = SpriteManifest.field_sheet(clip)
	_combat_pivot = Node3D.new()
	_combat_pivot.name = "CombatPivot"
	add_child(_combat_pivot)
	_combat_sprite = Sprite3D.new()
	_combat_sprite.name = "CombatSprite"
	SpriteFx.configure_character(_combat_sprite, 1.0, anim_pixel_size if _anim4d_loaded else 0.0040)
	_combat_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_combat_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_combat_pivot.add_child(_combat_sprite)
	_set_combat_texture(_anim4d_frame("idle", 0) if _anim4d_loaded else TEX_PLAYER_IDLE)
	_weapon_sprite = Sprite3D.new()
	_weapon_sprite.name = "HeldWeapon"
	SpriteFx.configure_character(_weapon_sprite, 1.0, WEAPON_PIXEL)
	_weapon_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_weapon_sprite.visible = false
	_combat_pivot.add_child(_weapon_sprite)
	_weapon_glow = Sprite3D.new()
	_weapon_glow.name = "HeldWeaponGlow"
	SpriteFx.configure_character(_weapon_glow, 1.0, WEAPON_PIXEL)
	_weapon_glow.shaded = false
	_weapon_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_weapon_glow.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_weapon_sprite.add_child(_weapon_glow)
	_tool_sprite = Sprite3D.new()
	_tool_sprite.name = "HeldTool"
	SpriteFx.configure_character(_tool_sprite, 1.0, WEAPON_PIXEL)
	_tool_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tool_sprite.visible = false
	_combat_pivot.add_child(_tool_sprite)
	add_child(ClickFeedbackScript.make_contact_shadow(0.45, 0.32))

	SpriteFx.configure_fx(dash_streak, false, 0.008)
	dash_streak.sprite_frames = manifest.build_sprite_frames(["vfx_dash"], "vfx_")
	dash_streak.offset = manifest.sprite_offset("fx/dash_01")
	dash_streak.visible = false
	dash_streak.top_level = true
	# Placed every rendered frame in _process, so not physics-interpolated.
	dash_streak.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	dash_streak.animation_finished.connect(func() -> void: dash_streak.visible = false)

	SpriteFx.configure_fx(muzzle_flash, false, 0.0045)
	muzzle_flash.sprite_frames = manifest.build_sprite_frames(["vfx_muzzle"], "vfx_")
	muzzle_flash.offset = manifest.sprite_offset("fx/muzzle_01")
	muzzle_flash.visible = false
	muzzle_flash.top_level = true
	muzzle_flash.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Drawn over the body so the flash still reads when aiming away from camera.
	muzzle_flash.no_depth_test = true
	muzzle_flash.render_priority = 10
	muzzle_flash.animation_finished.connect(func() -> void: muzzle_flash.visible = false)

	_play(&"idle")


func setup(p_camera: Camera3D, muzzle_anchor: Node3D) -> void:
	camera = p_camera
	_muzzle_anchor = muzzle_anchor
	var pitch := deg_to_rad(45.0)
	if camera:
		pitch = absf(camera.global_basis.get_euler().x)
	# Upright sprite is foreshortened by cos(pitch) under an orthographic camera.
	var vertical := 1.0 / maxf(cos(pitch), 0.2)
	if body:
		body.scale = Vector3(1.0, vertical, 1.0)
	if _combat_sprite:
		_combat_sprite.scale = Vector3(1.0, vertical, 1.0)


## Append clips from another manifest (e.g. the 1B pack) to the body sprite.
## Clips share the same feet pivot; names lose `strip_prefix`.
func add_animations(extra: SpriteManifest, anims: Array, strip_prefix := "player_") -> void:
	if body == null or body.sprite_frames == null or not extra.is_valid():
		return
	var extra_frames := extra.build_sprite_frames(anims, strip_prefix)
	for anim in extra_frames.get_animation_names():
		if body.sprite_frames.has_animation(anim):
			body.sprite_frames.remove_animation(anim)
		body.sprite_frames.add_animation(anim)
		body.sprite_frames.set_animation_loop(anim, extra_frames.get_animation_loop(anim))
		body.sprite_frames.set_animation_speed(anim, extra_frames.get_animation_speed(anim))
		for i in extra_frames.get_frame_count(anim):
			body.sprite_frames.add_frame(anim, extra_frames.get_frame_texture(anim, i), extra_frames.get_frame_duration(anim, i))
	_apply_body_art()


## Down/revive poses play on the Body clips; new painted frames (same 256
## canvas and feet pivot as the manifest frames) replace frame 0 in place,
## keeping the clip's duration and loop flag.
func _apply_body_art() -> void:
	for anim: StringName in [&"down", &"revive"]:
		if body.sprite_frames.has_animation(anim) and CharacterArt.has_art("explorer", String(anim)):
			var dur := body.sprite_frames.get_frame_duration(anim, 0)
			body.sprite_frames.set_frame(anim, 0, CharacterArt.texture("explorer", String(anim)), dur)


## Show an activity pose (restarts it). Pass &"" to return to normal rules.
func set_override(anim: StringName) -> void:
	if anim != &"mine":
		_ore_heading = -1
		_swing = 0.0
	if override_anim != anim:
		_override_time = 0.0
	override_anim = anim
	_sync_combat_visibility()
	if anim != &"":
		current = anim
		if body and body.sprite_frames and body.sprite_frames.has_animation(anim):
			body.stop()
			body.play(anim)
	_sync_combat_pose()


func update_state(hit_active: bool, dash_active: bool, shoot_active: bool, moving: bool) -> void:
	_moving = moving
	if override_anim != &"":
		return
	var want := select_state(hit_active, dash_active, shoot_active, moving)
	if want != current:
		_play(want)
	_sync_combat_pose()


## Facing from aim, not from movement. screen_x = aim · camera right.
func set_aim_screen_x(screen_x: float) -> void:
	flipped = MovementMath.resolve_flip(flipped, screen_x, flip_dead_zone)
	if body:
		body.flip_h = flipped
	if _combat_sprite and not field_active:
		_combat_sprite.flip_h = flipped


## Restart the shoot pose and muzzle flash. Called only for a real shot.
func on_shot(direction: Vector3) -> void:
	if current == &"shoot":
		body.stop()
		body.play(&"shoot")
	_shoot_pose_left = 0.14
	if _combat_pivot:
		_combat_pivot.scale = Vector3(0.90, 1.08, 1.0)
	_sync_combat_pose()
	if is_inside_tree():
		var burst_parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
		var spark_pos := _muzzle_anchor.global_position if _muzzle_anchor else global_position + Vector3(0.0, 0.9, 0.0)
		ActionJuiceScript.spawn_burst(burst_parent, spark_pos, weapon_color, 6, 2.2, 0.10, 0.22, 1)
	_muzzle_dir = direction
	if muzzle_flash.sprite_frames:
		muzzle_flash.modulate = Color(weapon_color.r, weapon_color.g, weapon_color.b, 1.0).lightened(0.35)
		muzzle_flash.visible = true
		muzzle_flash.stop()
		muzzle_flash.play(&"muzzle")
		_place_muzzle()


func on_dash_start(direction: Vector3) -> void:
	if camera: face_travel(direction, camera.global_basis)
	if current == &"dash":
		body.stop()
		body.play(&"dash")
	if _combat_pivot:
		_combat_pivot.scale = Vector3(1.18, 0.86, 1.0)
	if is_inside_tree():
		var burst_parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
		ActionJuiceScript.spawn_burst(burst_parent, global_position + Vector3(0.0, 0.4, 0.0), Color(0.28, 0.96, 1.0, 0.85), 10, 2.8, 0.14, 0.30)
	_streak_dir = direction
	if dash_streak.sprite_frames:
		dash_streak.visible = true
		dash_streak.stop()
		dash_streak.play(&"dash")
		_place_streak()


func on_hit() -> void:
	_flash_left = 0.20
	if current == &"hit":
		body.stop()
		body.play(&"hit")


func _process(delta: float) -> void:
	_anim_t += delta
	_override_time += delta
	_flash_left = maxf(0.0, _flash_left - delta)
	_shoot_pose_left = maxf(0.0, _shoot_pose_left - delta)
	if override_anim == &"" and (current == &"walk" or (current == &"shoot" and _moving)):
		_run_frame_t += delta
		_run_step_t += delta
		if _run_step_t >= 0.28:
			_run_step_t -= 0.28
			if is_inside_tree():
				var step_parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
				ActionJuiceScript.spawn_burst(step_parent, global_position, Color(0.55, 0.85, 0.80, 0.55), 4, 1.1, 0.08, 0.25)
	else:
		_run_frame_t = 0.0
		_run_step_t = 0.0
	if muzzle_flash.visible:
		_place_muzzle()
	if dash_streak.visible:
		_place_streak()
	_sync_combat_pose()
	_update_combat_motion(delta)


func _load_anim4d() -> void:
	_anim4d_frames.clear()
	# Phase 4V: the delivered Batch A explorer sheet (slot player.explorer) replaces the 4D frames when present.
	var lib := AssetLibrary4V.sheet_frames("player.explorer")
	if lib.has("idle") and lib.has("walk"):
		_anim4d_frames = lib
		_anim4d_loaded = true
		anim_source = "slot:player.explorer"
		anim_pixel_size = AssetLibrary4V.pixel_size("player.explorer", ANIM4D_PIXEL_SIZE)
		return
	anim_source = "4d"
	anim_pixel_size = ANIM4D_PIXEL_SIZE
	var ok := true
	for k in ANIM4D_COUNTS.keys():
		var count: int = ANIM4D_COUNTS[k]
		var arr: Array = []
		for i in range(1, count + 1):
			var p := "%s%s_%02d.png" % [ANIM4D_ROOT, k, i]
			if ResourceLoader.exists(p):
				var tex := load(p) as Texture2D
				if tex != null:
					arr.append(tex)
		if arr.size() == count:
			_anim4d_frames[k] = arr
		else:
			ok = false
	_anim4d_loaded = ok and _anim4d_frames.has("idle")


func _anim4d_frame(state_name: String, idx: int) -> Texture2D:
	if not _anim4d_frames.has(state_name):
		return null
	var arr: Array = _anim4d_frames[state_name]
	if arr.is_empty():
		return null
	return arr[posmod(idx, arr.size())] as Texture2D


func set_traverse(mode: String) -> void:
	_traverse_mode = mode


func current_anim_state() -> String:
	return _anim4d_state


func anim_4d_frame_count(state_name: String) -> int:
	if not _anim4d_frames.has(state_name):
		return 0
	return (_anim4d_frames[state_name] as Array).size()


func _sync_combat_visibility() -> void:
	var use_combat := _anim4d_loaded or override_anim == &"" or override_anim == &"mine" or override_anim == &"recover"
	if _combat_pivot:
		_combat_pivot.visible = use_combat
	if body:
		body.visible = not use_combat


func _sync_combat_pose() -> void:
	if _anim4d_loaded:
		var st := "idle"
		if override_anim == &"down":
			st = "down"
		elif override_anim == &"revive":
			st = "revive"
		elif override_anim == &"mine":
			st = "mine"
		elif override_anim == &"recover":
			st = "mine"
		elif current == &"hit":
			st = "hit"
		elif current == &"dash":
			st = "dash"
		elif _shoot_pose_left > 0.0:
			st = "shoot"
		elif _traverse_mode == "dive":
			st = "dash" if (get_parent() != null and bool(get_parent().get("dive_sprinting"))) else "swim"
		elif _traverse_mode == "swim":
			st = "swim"
		elif _traverse_mode == "climb":
			st = "climb"
		elif current == &"walk" or (current == &"shoot" and _moving):
			st = "walk"
		if st == "mine" and tool_family != "mining" and _anim4d_frames.has({"cutting": "cut", "harvester": "harvest"}.get(tool_family, "mine")):
			st = {"cutting": "cut", "harvester": "harvest"}[tool_family]
		_anim4d_state = st
		field_active = _field_pose(st)
		if field_active:
			return
		_combat_sprite.pixel_size = anim_pixel_size
		_combat_sprite.flip_h = flipped
		_combat_sprite.shaded = true
		var fps: float = float(ANIM4D_FPS.get(st, 6.0 if st not in ["cut", "harvest", "melee", "mount"] else 10.0))
		var t_src := _run_frame_t if st == "walk" else _anim_t
		var idx := int(floor(t_src * fps))
		var tex := _anim4d_frame(st, idx)
		_sync_weapon(st)
		if tex != null:
			_set_combat_texture(tex)
			return
	if override_anim == &"mine":
		_set_combat_texture(TEX_PLAYER_MINE)
		return
	if override_anim == &"recover":
		_set_combat_texture(TEX_PLAYER_INTERACT)
		return
	if current == &"hit":
		_set_combat_texture(TEX_PLAYER_HIT)
		return
	if current == &"dash":
		_set_combat_texture(TEX_PLAYER_DASH)
		return
	if _shoot_pose_left > 0.0:
		_sync_weapon("shoot")
		_set_combat_texture(TEX_PLAYER_SHOOT)
		return
	_sync_weapon("idle" if override_anim == &"" and current != &"hit" and current != &"dash" else "none")
	if current == &"walk" or (current == &"shoot" and _moving):
		var frame_a := int(floor(_run_frame_t / 0.16)) % 2 == 0
		_set_combat_texture(TEX_PLAYER_RUN if frame_a else TEX_PLAYER_RUN_2)
		return
	_set_combat_texture(TEX_PLAYER_IDLE)


## Phase 4U: the equipped primary weapon in the explorer's hand (its family colour tints flash and sparks).
func set_weapon(wid: String, col: Color) -> void:
	weapon_color = Color(col.r, col.g, col.b, 0.9)
	if wid == weapon_id or _weapon_sprite == null:
		return
	weapon_id = wid
	# Phase 4V slot weapon.<id>: the delivered 80x32 art when present, else the 4U 40x16 sprite.
	var sid := "weapon." + wid
	_weapon_sprite.texture = AssetLibrary4V.texture(sid)
	_weapon_glow.texture = AssetLibrary4V.glow_for(sid)
	if not AssetLibrary4V.is_filled(sid):
		var hand := SpriteManifest.study_texture("hand_" + wid)
		var glow := SpriteManifest.study_texture("hand_" + wid + "_glow")
		if hand and glow:
			_weapon_sprite.texture = hand
			_weapon_glow.texture = glow
	var wpx := AssetLibrary4V.pixel_size(sid, WEAPON_PIXEL)
	if _weapon_sprite.texture and _weapon_sprite.texture.resource_path.contains("/studies/B/"):
		wpx = .015
	_weapon_sprite.pixel_size = wpx
	_weapon_glow.pixel_size = wpx


## Phase 4V: the tool shown in hand for the current gathering action (slot tool.<id>, fallback tools_4u).
func set_tool(tid: String, family := "mining") -> void:
	tool_family = family
	if _tool_sprite == null or tid == tool_id:
		return
	tool_id = tid
	var sid := "tool." + tid
	_tool_sprite.texture = AssetLibrary4V.texture(sid) if tid != "" else null
	if tid != "" and not AssetLibrary4V.is_filled(sid):
		var hand := SpriteManifest.study_texture("hand_" + tid)
		if hand: _tool_sprite.texture = hand
	_tool_sprite.pixel_size = AssetLibrary4V.pixel_size(sid, WEAPON_PIXEL)
	if _tool_sprite.texture and _tool_sprite.texture.resource_path.contains("/studies/B/"):
		_tool_sprite.pixel_size = .016


# The character is a Y-billboard. Its hand moves on camera right, not world X.
# A slight forward offset keeps the hand above the suit on both sides.
func _grip(x: float, y: float) -> Vector3:
	if not camera or SpriteManifest.study_id() != "B":
		return Vector3(x, y, 0.03)
	var right := camera.global_basis.x.slide(Vector3.UP).normalized()
	return _combat_pivot.global_basis.inverse() * (right * x + right.cross(Vector3.UP) * .066) + Vector3.UP * y


func _sync_tool(st: String) -> void:
	if _tool_sprite == null:
		return
	if _tool_sprite.billboard == BaseMaterial3D.BILLBOARD_DISABLED:
		_tool_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_tool_sprite.basis = Basis.IDENTITY
	_tool_sprite.rotation.z = 0.0
	tool_visible = anim_source != "4d" and _tool_sprite.texture != null and st in ["mine", "cut", "harvest"]
	_tool_sprite.visible = tool_visible
	if tool_visible:
		var sx := -1.0 if flipped else 1.0
		_tool_sprite.position = _grip(0.30 * sx, 0.92)
		_tool_sprite.flip_h = flipped
		_tool_sprite.offset = Vector2(11.0 * sx, 2.0)


func _sync_weapon(st: String) -> void:
	_sync_tool(st)
	if _weapon_sprite == null:
		return
	weapon_visible = _weapon_sprite.texture != null and st in WEAPON_HELD_STATES
	_weapon_sprite.visible = weapon_visible
	if not weapon_visible:
		return
	var hand: Vector2 = WEAPON_HAND.get(st, WEAPON_HAND.idle)
	var face_left := flipped
	if st in ["idle", "walk"] and not _targeting and _field.has(st) and not _field[st].is_empty():
		face_left = travel_heading > 4
	var sx := -1.0 if face_left else 1.0
	_weapon_sprite.position = _grip(hand.x * sx, hand.y)
	_weapon_sprite.flip_h = face_left
	_weapon_glow.flip_h = face_left
	_weapon_sprite.offset = Vector2(11.0 * sx, 2.0)
	_weapon_glow.offset = _weapon_sprite.offset


func _set_combat_texture(tex: Texture2D) -> void:
	if _combat_sprite == null or tex == null or _combat_sprite.texture == tex:
		return
	_combat_sprite.texture = tex
	_combat_sprite.offset = Vector2(0.0, float(tex.get_height()) * 0.5)


func _update_combat_motion(delta: float) -> void:
	if _combat_pivot == null or not _combat_pivot.visible:
		return
	var target_scale := Vector3.ONE
	var target_x := 0.0
	var target_y := 0.0
	var target_rot_z := 0.0
	if override_anim == &"mine":
		target_x = sin(_anim_t * 55.0) * 0.025
		target_scale = Vector3(1.02, 0.98, 1.0)
	elif override_anim == &"recover":
		target_scale = Vector3(1.04, 0.92, 1.0)
	elif not field_active and (current == &"walk" or (current == &"shoot" and _moving)):
		target_y = absf(sin(_anim_t * 11.0)) * 0.06
		target_scale = Vector3(1.0 - sin(_anim_t * 22.0) * 0.03, 1.0 + sin(_anim_t * 22.0) * 0.04, 1.0)
		target_rot_z = -0.05 if not flipped else 0.05
	elif current == &"dash":
		target_scale = Vector3(1.14, 0.88, 1.0)
	var pos_t := 1.0 - exp(-18.0 * delta)
	_combat_pivot.position.x = target_x if override_anim == &"mine" else lerpf(_combat_pivot.position.x, target_x, pos_t)
	_combat_pivot.position.y = lerpf(_combat_pivot.position.y, target_y, pos_t)
	_combat_pivot.rotation.z = lerpf(_combat_pivot.rotation.z, target_rot_z, pos_t)
	_combat_pivot.scale = _combat_pivot.scale.lerp(target_scale, 1.0 - exp(-16.0 * delta))
	if _combat_sprite:
		if _flash_left > 0.0:
			var pulse := sin(_anim_t * 48.0) > 0.0
			_combat_sprite.modulate = Color(1.4, 1.4, 1.4, 1.0) if pulse else Color(1.0, 0.35, 0.35, 1.0)
		elif current == &"hit":
			_combat_sprite.modulate = Color(1.0, 0.5, 0.5, 1.0)
		else:
			_combat_sprite.modulate = Color.WHITE


func _place_muzzle() -> void:
	if _muzzle_anchor == null or camera == null:
		return
	muzzle_flash.global_transform = Transform3D(
		MovementMath.camera_facing_basis(camera.global_basis, _muzzle_dir),
		_muzzle_anchor.global_position)


func _place_streak() -> void:
	if camera == null:
		return
	dash_streak.global_transform = Transform3D(
		MovementMath.camera_facing_basis(camera.global_basis, _streak_dir),
		global_position + Vector3.UP * streak_height)


func _play(anim: StringName) -> void:
	current = anim
	if body and body.sprite_frames and body.sprite_frames.has_animation(anim):
		body.play(anim)
