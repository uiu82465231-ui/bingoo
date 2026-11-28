extends RefCounted
## Runs the real greybox_1a.tscn with real physics frames (Jolt) and checks the
## Phase 1A acceptance cases that can be measured without a GPU or a human.

const MAIN_SCENE := "res://scenes/prototype/greybox_1a.tscn"
const DT := 1.0 / 60.0

var t
var scene: Greybox1A
var player: PlayerController
var enemy: PrototypeEnemy


func run(runner) -> void:
	t = runner
	var packed := load(MAIN_SCENE) as PackedScene
	if not t.check(packed != null, "main scene loads"):
		return
	scene = packed.instantiate() as Greybox1A
	t.root.add_child(scene)
	t.current_scene = scene
	await t.physics_frames(5)
	player = scene.player
	enemy = scene.enemy
	player.use_sim_input = true
	# Boot framing is checked first, on the untouched opening state.
	await _test_boot_framing()
	player.use_sim_aim = true
	player.sim_aim_point = player.global_position + Vector3(3, 0.9, 0)
	scene.set_enemy_ai(false)

	await _test_level_geometry()
	await _test_spawn()
	await _test_walk_speed()
	await _test_ramp_walk()
	await _test_ramp_dash()
	await _test_dash_wall()
	await _test_dash_cooldown_in_scene()
	await _test_camera_aim_levels()
	await _test_aim_360()
	await _test_shots_and_occlusion()
	await _test_flashlight()
	await _test_player_animation_states()
	await _test_enemy_lunge_single_hit()
	await _test_enemy_hit_and_down()
	await _test_reset()

	scene.queue_free()
	await t.process_frame


# --- helpers ---------------------------------------------------------------

func _place(pos: Vector3, settle := 4) -> void:
	player.sim_move = Vector2.ZERO
	player.reset_to(pos)
	await t.physics_frames(settle)


## Ground height of the level along the ramp's centre line (x in [-1, 3]).
func _ramp_surface(z: float) -> float:
	if z >= 2.0:
		return 0.0
	if z <= -4.0:
		return 2.0
	return (2.0 - z) / 3.0


func _press_action(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await t.process_frame
	await t.process_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await t.process_frame


## Opaque pixel bounds of a set of frames (union), from the source PNGs.
func _art_rect(paths: Array) -> Rect2:
	var out := Rect2()
	for p: String in paths:
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(p)) != OK:
			continue
		var r := Rect2(img.get_used_rect())
		out = r if out.size == Vector2.ZERO else out.merge(r)
	return out


## Screen rectangle of a character sprite's opaque art when its feet stand at
## `feet` (Y-billboard, pivot [128,232], sprite flip mirrored on both sides).
func _sprite_screen_rect(sprite: SpriteBase3D, cam: Camera3D, art: Rect2, feet: Vector3) -> Rect2:
	var ps := sprite.pixel_size
	var sy := sprite.scale.y
	var rect := Rect2(cam.unproject_position(feet), Vector2.ZERO)
	for px: float in [art.position.x, art.end.x]:
		for py: float in [art.position.y, art.end.y]:
			var y := (232.0 - py) * ps * sy
			for x: float in [(px - 128.0) * ps, (128.0 - px) * ps]:
				rect = rect.expand(cam.unproject_position(feet + Vector3(x, y, 0.0)))
	return rect


# --- tests -----------------------------------------------------------------

func _test_boot_framing() -> void:
	# Opening frame at the 1280x720 reference size: the default fixture bug
	# must be fully on screen at every point of its patrol, below the HUD toast
	# and away from the status panel, and the explorer must be fully visible.
	var vp: Vector2 = t.root.get_visible_rect().size
	t.check(vp == Vector2(1280, 720), "boot framing measured at 1280x720", str(vp))
	t.check(scene.fixture == "upper", "game opens on the upper-floor fixture", scene.fixture)
	var cam := scene.camera_rig.camera
	var enemy_frames := []
	for a in ["idle_01", "walk_01", "walk_02", "walk_03", "windup_01", "lunge_01", "hit_01", "down_01"]:
		enemy_frames.append("res://assets/frames/enemy/%s.png" % a)
	var player_frames := []
	for a in ["idle_01", "idle_02", "walk_01", "walk_02", "walk_03", "walk_04", "shoot_02", "hit_01", "dash_02"]:
		player_frames.append("res://assets/frames/player/%s.png" % a)
	var enemy_art := _art_rect(enemy_frames)
	var player_art := _art_rect(player_frames)
	var hud := scene.hud
	var panel := (hud.get_node("Root/StatusPanel") as Control).get_global_rect()
	var toast := hud.toast_label.get_global_rect()
	var debug := hud.debug_label.get_global_rect()
	var margin := 8.0
	var safe := Rect2(Vector2(margin, toast.end.y + margin), vp - Vector2(margin * 2.0, toast.end.y + margin * 2.0))
	var feet_points: Array[Vector3] = [enemy.global_position]
	for m in scene.get_node("Markers/EnemyFixtures/upper").get_children():
		feet_points.append((m as Node3D).global_position)
	var worst_top := INF
	for feet in feet_points:
		var r := _sprite_screen_rect(enemy.body_sprite, cam, enemy_art, feet)
		worst_top = minf(worst_top, r.position.y)
		t.check(safe.encloses(r), "boot: whole bug on screen at %s" % feet,
			"bug rect %s, safe area %s" % [r, safe])
		t.check(not r.intersects(panel) and not r.intersects(debug), "boot: bug clear of HUD panels at %s" % feet,
			"bug %s panel %s debug %s" % [r, panel, debug])
	print("       bug top edge at boot: %.0f px (toast bottom %.0f px)" % [worst_top, toast.end.y])
	var pr := _sprite_screen_rect(scene.player.visual.body, cam, player_art, scene.player.global_position)
	t.check(Rect2(Vector2.ZERO, vp).encloses(pr) and not pr.intersects(panel), "boot: whole explorer on screen", str(pr))
	t.check(scene.camera_rig.camera.unproject_position(Vector3(1, 0, 2)).y < vp.y - margin,
		"boot: ramp foot visible from spawn")
	# Spawn keeps room for a full dash before the ramp foot.
	var to_ramp := Vector2(1.0 - scene.player_spawn.global_position.x, 2.0 - scene.player_spawn.global_position.z).length()
	t.check(to_ramp > player.dash_speed * player.dash_duration + 0.5, "spawn leaves room to dash before the ramp",
		"%.2f m" % to_ramp)


func _test_level_geometry() -> void:
	var ramp_mesh := scene.get_node("Level/Ramp/Mesh") as MeshInstance3D
	var arrays := ramp_mesh.mesh.surface_get_arrays(0)
	var top_z := -INF
	var top_y := -INF
	for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		var w := ramp_mesh.global_transform * v
		if w.y > top_y + 1e-3:
			top_y = w.y
			top_z = w.z
	t.near(top_y, 2.0, 0.01, "ramp mesh top edge at platform height (y=2)")
	t.near(top_z, -4.0, 0.01, "ramp mesh rises toward the platform (-Z)")
	var plat := scene.get_node("Level/Platform") as Node3D
	t.near(plat.global_position.y + 1.0, 2.0, 1e-4, "upper floor is 2 m high")


func _test_spawn() -> void:
	await _place(scene.player_spawn.global_position, 20)
	t.check(player.is_on_floor(), "player rests on floor at spawn")
	t.near(player.global_position.y, 0.0, 0.05, "spawn height on lower floor")


func _test_walk_speed() -> void:
	var speeds := {}
	for input: Vector2 in [Vector2(1, 0), Vector2(1, -1), Vector2(0, -1)]:
		await _place(Vector3(-9, 0, 7))
		player.sim_move = input
		await t.physics_frames(4)
		var p0 := player.global_position
		await t.physics_frames(30)
		var p1 := player.global_position
		player.sim_move = Vector2.ZERO
		var flat := Vector2(p1.x - p0.x, p1.z - p0.z)
		speeds[input] = flat.length() / (30 * DT)
		if input == Vector2(0, -1):
			t.check(flat.normalized().dot(Vector2(0, -1)) > 0.99, "W walks away from camera on screen-up")
	t.near(speeds[Vector2(1, 0)], player.walk_speed, 0.1, "straight walk speed = 4.5 m/s")
	t.near(speeds[Vector2(1, -1)], player.walk_speed, 0.1, "diagonal walk speed = 4.5 m/s (normalized)")
	t.near(speeds[Vector2(1, -1)] / speeds[Vector2(1, 0)], 1.0, 0.02, "diagonal / straight speed ratio = 1")


func _walk_ramp(direction: int, use_dash: bool, max_frames: int) -> Dictionary:
	# direction -1 = up (toward -Z), +1 = down
	var worst_below := INF
	var worst_above_on_floor := -INF
	var frames := 0
	var floor_frames := 0
	var dashes := 0
	player.sim_move = Vector2(0, direction)
	while frames < max_frames:
		if use_dash and player.dash.is_ready():
			player.request_dash()
			dashes += 1
		await t.physics_frame
		frames += 1
		var p := player.global_position
		var surface := _ramp_surface(p.z)
		worst_below = minf(worst_below, p.y - surface)
		if player.is_on_floor():
			floor_frames += 1
			worst_above_on_floor = maxf(worst_above_on_floor, p.y - surface)
		if direction < 0 and p.z < -6.0:
			break
		if direction > 0 and p.z > 4.5:
			break
	player.sim_move = Vector2.ZERO
	return {
		"frames": frames, "worst_below": worst_below, "worst_above": worst_above_on_floor,
		"floor_ratio": float(floor_frames) / maxf(frames, 1), "dashes": dashes,
		"end": player.global_position,
	}


func _test_ramp_walk() -> void:
	await _place(Vector3(1, 0, 4.5))
	var up := await _walk_ramp(-1, false, 300)
	t.check(up.end.z < -6.0, "walk up ramp reaches upper floor (no snag at seams)", "end %s after %d frames" % [up.end, up.frames])
	t.near(up.end.y, 2.0, 0.08, "walk up ends on upper floor height")
	t.check(up.worst_below > -0.05, "walking up never sinks below ramp surface", "worst %.3f" % up.worst_below)
	t.check(up.floor_ratio > 0.97, "on floor while walking up", "ratio %.2f" % up.floor_ratio)
	var down := await _walk_ramp(1, false, 300)
	t.check(down.end.z > 4.5, "walk down ramp reaches lower floor", "end %s" % down.end)
	t.near(down.end.y, 0.0, 0.08, "walk down ends on lower floor height")
	t.check(down.worst_below > -0.05, "walking down never sinks below ramp surface", "worst %.3f" % down.worst_below)
	t.check(down.worst_above < 0.3, "walking down stays glued to ramp (no launch)", "worst above %.3f" % down.worst_above)


func _test_ramp_dash() -> void:
	await _place(Vector3(1, 0, 4.5))
	var ok_cycles := 0
	var worst_below := INF
	var worst_above := -INF
	for cycle in 3:
		var up := await _walk_ramp(-1, true, 240)
		var down := await _walk_ramp(1, true, 240)
		worst_below = minf(worst_below, minf(up.worst_below, down.worst_below))
		worst_above = maxf(worst_above, down.worst_above)
		if up.end.z < -6.0 and absf(up.end.y - 2.0) < 0.1 and down.end.z > 4.5 and absf(down.end.y) < 0.1:
			ok_cycles += 1
		t.check(up.dashes >= 2 and down.dashes >= 2, "cycle %d used repeated dashes" % cycle,
			"up %d down %d" % [up.dashes, down.dashes])
	t.check(ok_cycles == 3, "3 dash cycles up/down ramp complete", "%d/3" % ok_cycles)
	t.check(worst_below > -0.05, "dashing never falls through ramp/floor", "worst %.3f" % worst_below)
	t.check(worst_above < 0.35, "dashing down the ramp stays grounded", "worst above %.3f" % worst_above)


func _test_dash_wall() -> void:
	# Test wall: x [-7,-3], z [-1.25,-0.75]. Player radius 0.35.
	await _place(Vector3(-5, 0, 0.8))
	player.sim_move = Vector2(0, -1)
	var min_z := INF
	for i in 90:
		if player.dash.is_ready():
			player.request_dash()
		await t.physics_frame
		min_z = minf(min_z, player.global_position.z)
	player.sim_move = Vector2.ZERO
	t.check(min_z >= -0.75 + 0.35 - 0.03, "dash into test wall is blocked by collider", "min z %.3f" % min_z)
	t.check(player.global_position.z > -0.75, "player stays on the near side of the wall")


func _test_dash_cooldown_in_scene() -> void:
	await _place(Vector3(-9, 0, 7))
	var count := [0]
	var cb := func(_d: Vector3) -> void: count[0] += 1
	player.dash_started.connect(cb)
	player.sim_move = Vector2(1, 0)
	# Mash dash every frame for 0.6 s: only the first one may fire.
	for i in 36:
		player.request_dash()
		await t.physics_frame
	t.check(count[0] == 1, "mashing Shift during cooldown = 1 dash", "dashes %d" % count[0])
	await t.physics_frames(20)
	player.request_dash()
	await t.physics_frame
	t.check(count[0] == 2, "dash available again after 0.18 + 0.65 s", "dashes %d" % count[0])
	player.dash_started.disconnect(cb)
	player.sim_move = Vector2.ZERO
	await t.physics_frames(15)


func _test_camera_aim_levels() -> void:
	scene.set_fixture("upper")
	await _place(Vector3(-3, 0, 6))
	scene.camera_rig.snap_to_target()
	await t.process_frame
	await t.physics_frames(2)
	var cam := scene.camera_rig.camera
	var space := player.get_world_3d().direct_space_state
	var exclude: Array[RID] = [player.get_rid()]
	var cases := {
		"lower floor": Vector3(-8, 0, 5),
		"upper floor": Vector3(-1, 2, -7.6),
		"ramp middle": Vector3(1, _ramp_surface(-1.0), -1.0),
		"ramp foot": Vector3(1, _ramp_surface(1.5), 1.5),
	}
	for label: String in cases:
		var p: Vector3 = cases[label]
		var screen := cam.unproject_position(p)
		var a := AimResolver.from_camera(cam, screen, space, exclude, player.aim_height, 0.0)
		t.check(a.valid and a.kind == "floor" and a.surface.distance_to(p) < 0.1,
			"camera ray finds real surface: %s" % label, "kind %s surface %s want %s" % [a.kind, a.surface, p])
		t.near(a.point.y, p.y + player.aim_height, 0.1, "aim point lifted to chest height: %s" % label)
	var bug := enemy.global_position + Vector3(0, 0.65, 0)
	var ae := AimResolver.from_camera(cam, cam.unproject_position(bug), space, exclude, player.aim_height, 0.0)
	t.check(ae.kind == "enemy", "camera ray over the bug aims at the bug", "kind %s" % ae.kind)


func _test_aim_360() -> void:
	for start: Vector3 in [Vector3(-6, 0, 6), Vector3(-1, 2, -7.2)]:
		await _place(start)
		var level := "upper" if start.y > 1.0 else "lower"
		var bad_pivot := 0
		var bad_shot := 0
		var bad_flip := 0
		var bad_light := 0
		for i in 16:
			var ang := TAU * i / 16.0
			var dir := Vector3(cos(ang), 0, sin(ang))
			player.sim_aim_point = player.global_position + dir * 3.0 + Vector3.UP * player.aim_height
			await t.physics_frame
			var fwd := -player.aim_pivot.global_basis.z
			fwd.y = 0
			if fwd.normalized().dot(dir) < 0.99:
				bad_pivot += 1
			var light_fwd := -player.flashlight.global_basis.z
			light_fwd.y = 0
			if light_fwd.normalized().dot(dir) < 0.97:
				bad_light += 1
			if dir.x > 0.2 and player.visual.flipped:
				bad_flip += 1
			if dir.x < -0.2 and not player.visual.flipped:
				bad_flip += 1
			var res := player.fire_at(player.sim_aim_point, true)
			var sd: Vector3 = res.direction
			sd.y = 0
			if sd.normalized().dot(dir) < 0.98 or res.collider == player:
				bad_shot += 1
		t.check(bad_pivot == 0, "%s floor: aim pivot follows 16 directions (360°)" % level, "%d off" % bad_pivot)
		t.check(bad_shot == 0, "%s floor: shot direction follows aim in 360°" % level, "%d off" % bad_shot)
		t.check(bad_light == 0, "%s floor: flashlight follows aim" % level, "%d off" % bad_light)
		t.check(bad_flip == 0, "%s floor: sprite flip follows screen side" % level, "%d off" % bad_flip)
	# Dead zone: aiming straight up the screen keeps the previous flip.
	player.sim_aim_point = player.global_position + Vector3(-3, 0.9, 0)
	await t.physics_frame
	var before: bool = player.visual.flipped
	player.sim_aim_point = player.global_position + Vector3(0.1, 0.9, -3)
	await t.physics_frame
	t.check(player.visual.flipped == before, "flip holds inside dead zone (aiming screen-up)")


func _test_shots_and_occlusion() -> void:
	scene.set_fixture("behind_wall")
	scene.set_enemy_ai(false)
	await t.physics_frames(3)
	var bug := enemy.global_position + Vector3(0, 0.9, 0)
	var wall := scene.get_node("Level/TestWall")

	await _place(Vector3(-5, 0, 2.5))
	player.sim_aim_point = bug
	await t.physics_frames(2)
	t.check(player.aim_blocked, "reticle reports blocked when wall is in the way")
	var res := player.fire_at(bug, true)
	t.check(res.hit and res.collider == wall, "shot at bug behind wall hits the wall", "collider %s" % res.collider)
	t.check(enemy.hp == enemy.max_hp, "bug HP unchanged when shot is blocked", "hp %d" % enemy.hp)
	t.near(res.position.z, -0.75, 0.05, "impact sits on the wall face")

	await _place(Vector3(-10.5, 0, -2.8))
	player.sim_aim_point = bug
	await t.physics_frames(2)
	t.check(not player.aim_blocked, "reticle clear with open line of fire")
	res = player.fire_at(bug, true)
	t.check(res.hit and res.collider == enemy, "clear shot hits the bug", "collider %s" % res.collider)
	t.check(enemy.hp == enemy.max_hp - 1, "bug loses 1 HP on clear hit", "hp %d" % enemy.hp)
	var flat := Vector2(res.position.x - enemy.global_position.x, res.position.z - enemy.global_position.z)
	t.check(flat.length() <= 0.65, "impact point is on the bug's collider", "dist %.2f" % flat.length())

	# Upper floor: same level, and from the lower floor.
	scene.set_fixture("upper")
	scene.set_enemy_ai(false)
	await t.physics_frames(3)
	var bug_up := enemy.global_position + Vector3(0, 0.9, 0)
	await _place(Vector3(-2, 2, -6.8))
	res = player.fire_at(bug_up, true)
	t.check(res.collider == enemy, "upper floor: shot hits bug on same level", "collider %s" % res.collider)
	await _place(Vector3(3, 0, 6))
	res = player.fire_at(bug_up, true)
	t.check(res.collider == enemy, "lower floor -> upper floor shot clears the ledge", "collider %s" % res.collider)
	await _place(Vector3(3, 0, -3.3))
	res = player.fire_at(bug_up, true)
	t.check(res.collider == scene.get_node("Level/Platform"), "shot from under the ledge is blocked by platform",
		"collider %s" % res.collider)


func _test_flashlight() -> void:
	player.set_flashlight(true)
	t.check(player.flashlight.visible and player.beam.visible, "flashlight on: SpotLight3D + beam visible")
	t.check(player.flashlight.shadow_enabled, "flashlight casts shadows")
	t.check(player.flashlight.get_parent().name == "FlashlightSocket", "light mounted on FlashlightSocket")
	await _press_action(&"flashlight")
	t.check(not player.flashlight_on and not player.flashlight.visible and not player.beam.visible,
		"F action turns flashlight off")
	await _press_action(&"flashlight")
	t.check(player.flashlight_on and player.flashlight.visible, "F action turns flashlight back on")
	var has_f := false
	for ev in InputMap.action_get_events(&"flashlight"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_F:
			has_f = true
	t.check(has_f, "flashlight bound to physical F key")


func _test_player_animation_states() -> void:
	await _place(Vector3(-8, 0, 7), 10)
	var vis := player.visual
	t.check(vis.current == &"idle" and vis.body.animation == &"idle", "idle when standing", str(vis.current))
	t.check(vis.body.offset == Vector2(0, 104), "body sprite offset puts feet on origin")
	player.sim_move = Vector2(1, 0)
	await t.physics_frames(3)
	t.check(vis.current == &"walk" and vis.body.is_playing(), "walk while moving", str(vis.current))
	player.fire_at(player.global_position + Vector3(3, 0.9, 0), true)
	await t.physics_frame
	t.check(vis.current == &"shoot", "shoot pose after a real shot", str(vis.current))
	t.check(vis.muzzle_flash.visible, "muzzle flash shown on real shot")
	player.request_dash()
	await t.physics_frame
	t.check(vis.current == &"dash", "dash beats shoot/walk", str(vis.current))
	t.check(vis.dash_streak.visible, "dash streak shown on dash start")
	player.take_hit(1)
	await t.physics_frame
	t.check(vis.current == &"hit", "hit beats dash", str(vis.current))
	player.sim_move = Vector2.ZERO
	await t.physics_frames(60)
	t.check(vis.current == &"idle", "returns to idle when states end", str(vis.current))
	player.reset_to(Vector3(-8, 0, 7))


func _test_enemy_lunge_single_hit() -> void:
	scene.set_fixture("open")
	await _place(Vector3(-8, 0, 5.0))
	player.sim_aim_point = player.global_position + Vector3(0, 0.9, -3)
	var lunges := [0]
	var strikes := [0]
	var damage_events := [0]
	var saw_windup_anim := [false]
	var on_lunge := func() -> void: lunges[0] += 1
	var on_strike := func() -> void: strikes[0] += 1
	var on_hp := func(_hp: int, _m: int) -> void: damage_events[0] += 1
	enemy.lunge_started.connect(on_lunge)
	enemy.struck_player.connect(on_strike)
	player.health_changed.connect(on_hp)
	scene.set_enemy_ai(true)
	for i in 170:
		await t.physics_frame
		if enemy.state == PrototypeEnemy.State.WINDUP and enemy.current_animation() == &"windup":
			saw_windup_anim[0] = true
	scene.set_enemy_ai(false)
	enemy.lunge_started.disconnect(on_lunge)
	enemy.struck_player.disconnect(on_strike)
	player.health_changed.disconnect(on_hp)
	t.check(saw_windup_anim[0], "bug telegraphs with windup pose before lunging")
	t.check(lunges[0] >= 1, "bug lunges when explorer is in range", "lunges %d" % lunges[0])
	t.check(strikes[0] >= 1 and strikes[0] <= lunges[0], "at most one hit per lunge",
		"lunges %d strikes %d" % [lunges[0], strikes[0]])
	t.check(damage_events[0] == strikes[0], "player damage events = lunge hits", "%d vs %d" % [damage_events[0], strikes[0]])
	t.check(player.hp == player.max_hp - strikes[0], "player HP reduced exactly once per hit", "hp %d" % player.hp)


func _test_enemy_hit_and_down() -> void:
	scene.set_fixture("open")
	scene.set_enemy_ai(false)
	await _place(Vector3(-8, 0, 7.5))
	var bug := enemy.global_position + Vector3(0, 0.9, 0)
	for i in enemy.max_hp:
		player.fire_at(bug, true)
		await t.physics_frame
		if i == 0:
			t.check(enemy.state == PrototypeEnemy.State.HIT and enemy.current_animation() == &"hit", "bug plays hit on damage")
	await t.physics_frames(30)
	t.check(enemy.hp == 0 and enemy.state == PrototypeEnemy.State.DOWN, "bug goes down at 0 HP", enemy.state_name())
	t.check(enemy.current_animation() == &"down", "down pose shown")
	var res := player.fire_at(bug, true)
	t.check(res.collider != enemy, "downed bug no longer absorbs shots")


func _test_reset() -> void:
	player.take_hit(2)
	player.reset_to(Vector3(5, 0, 5))
	player.take_hit(2)
	await _press_action(&"reset_test")
	await t.physics_frames(3)
	t.check(player.hp == player.max_hp, "R restores player HP")
	t.check(player.global_position.distance_to(scene.player_spawn.global_position) < 0.2, "R returns player to spawn")
	t.check(enemy.hp == enemy.max_hp and enemy.state != PrototypeEnemy.State.DOWN, "R restores bug HP/state")
	t.check(enemy.collision_layer == ShotResolver.LAYER_ENEMY, "R restores bug collider")
	player.take_hit(player.max_hp)
	t.check(player.is_down, "explorer is down at 0 HP")
	await _press_action(&"reset_test")
	t.check(not player.is_down and player.hp == player.max_hp, "R recovers a downed explorer")
	await _press_action(&"fixture_2")
	t.check(scene.fixture == "behind_wall", "key 2 selects the behind-wall enemy fixture")
	await _press_action(&"fixture_next")
	t.check(scene.fixture == "open", "T cycles to the next fixture")
