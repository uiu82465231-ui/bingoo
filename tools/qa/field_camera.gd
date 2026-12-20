extends SceneTree
## Run at --fixed-fps 30. Without a directory after --, this is a headless
## simulation. The movie uses the same keyboard events in the shipped scene.
const SAVE := "user://test_saves/field_camera.json"
const KEYS := [[KEY_W],[KEY_W,KEY_D],[KEY_D],[KEY_S,KEY_D],[KEY_S],[KEY_S,KEY_A],[KEY_A],[KEY_W,KEY_A]]
var scene: ForestLanding
var p: PlayerController
var folder := ""
var frame := 0
var count := 0
var failed := 0
var record := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failed += 1
	print("ok " if ok else "FAIL ", label)

func keys(codes: Array, down: bool) -> void:
	for code in codes:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()

func frames(n: int) -> void:
	for i in n:
		await process_frame
		if not folder.is_empty() and record:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("frame%04d.png" % frame))
		frame += 1

func place(point: Vector3, aim: Vector3) -> void:
	p.reset_to(point)
	p.sim_aim_point = aim
	scene.camera_rig.snap_to_target()
	await frames(6)

func run() -> void:
	InputSetup.ensure_actions()
	root.size = Vector2i(1280,720)
	if not OS.get_cmdline_user_args().is_empty() and not OS.get_cmdline_user_args()[0].begins_with("--"):
		folder = OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(folder)
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE
	scene.autosave = false
	scene.load_save_on_start = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	current_scene = scene
	p = scene.player
	p.use_sim_aim = true
	await frames(8)
	var v := p.visual
	for clip in ["idle","walk","aim"]:
		var sheets := SpriteManifest.field_sheet(clip)
		check(sheets.size()==8 and sheets.all(func(row): return row.size()==SpriteManifest.FIELD_SHEETS[clip].y),clip+" 8 rows")
	check(SpriteManifest.field_sheet("missing").is_empty(),"unknown sheet uses fallback")
	var help := scene.hud.get_node("Root/Help") as Label
	var qb := scene.menu_ui._qb_panel
	check(qb.get_global_rect().end.y <= help.get_global_rect().position.y, "quickbar above keys %s %s"%[qb.get_global_rect(),help.get_global_rect()])
	var pad := scene.pet_pad.global_position
	await place(pad+Vector3(-.3,.05,-.9),pad)
	scene.sim_press(&"interact")
	await frames(3)
	check(scene.state.pet_status=="following","E at pet pad")
	scene.sim_press(&"interact")
	await frames(3)
	check(scene.state.pet_status=="working","E work")
	scene.sim_press(&"interact")
	await frames(3)
	scene.state.exp4q.skip_opening()
	var home := Vector3(0,.04,7.0)
	await place(home, home+Vector3(4,0,1))
	record = true
	# Opposing pairs return to the original clearing without teleporting.
	for i in [0,4,1,5,2,6,3,7]:
		var start := p.global_position
		var phase := v.walk_phase
		var begin := frame
		keys(KEYS[i],true)
		await frames(15)
		var delta := p.global_position-start
		var meters := Vector2(delta.x,delta.z).length()
		var speed := meters/.5
		var detail := "%s frame %d speed %.4f m/s  heading %d"%[v.HEADINGS[i],begin,speed,v.shown_heading]
		check(absf(speed-p.walk_speed)<.05,detail)
		check(v.field_active and v.shown_heading==i and v.current_anim_state()=="walk" and not v._combat_sprite.flip_h,"walk facing")
		check(absf(wrapf(v.walk_phase-phase-meters/v.STRIDE_METRES,-.5,.5))<.01,"phase tracks actual ground distance")
		keys(KEYS[i],false)
		await frames(7)
		check(v.current_anim_state()=="idle" and v.shown_heading==i,"retain "+v.HEADINGS[i])
	for side in [1,-1]:
		p.sim_aim_point = p.global_position+p.camera.global_basis.x*(side*4.0)+Vector3.UP
		await frames(2)
		var face := v.travel_heading
		p.fire_at(p.sim_aim_point)
		await frames(2)
		check(v.shown_heading==(2 if side>0 else 6) and v.travel_heading==face and v.current_anim_state()=="shoot","aim independent at %d"%frame)
		await frames(13)
		check(v.shown_heading==face,"return to rest")
	record = false
	var ore := (scene.get_node("Level/Ores/cyan_landing_a") as OreNode).global_position
	await place(ore+Vector3(0,0,1.2),ore)
	record = true
	await frames(8)
	var old := scene.state.bag.count("ore_cyan")
	scene.sim_press(&"interact")
	await frames(4)
	check(scene.mining!=null and v.current_anim_state()=="mine" and v.field_active and v.tool_visible,"mine tool in sync %d"%frame)
	check(scene.state.bag.count("ore_cyan")==old,"no award during windup")
	await frames(23)
	check(scene.state.bag.count("ore_cyan")==old+1 and scene.mining==null,"one ore after strike")
	record = false
	var path := "res://tests/fixtures/saves/save_v3_4o_loop.json"
	var raw := FileAccess.get_file_as_string(path)
	var original: Dictionary = JSON.parse_string(raw)
	var copy := FileAccess.open(SAVE,FileAccess.WRITE)
	copy.store_string(raw)
	copy.close()
	check(scene.load_game()==SaveService.Status.OK,"copy of legacy SaveV3")
	var actual := scene.saver.snapshot(scene.state)
	for k in ["bag","locker","planet_id","pet","guardians","civilization_4o"]:
		if original[k]!=JSON.parse_string(JSON.stringify(actual[k])): print("MISMATCH ",original[k]," vs ",actual[k])
		check(original[k]==JSON.parse_string(JSON.stringify(actual[k])),"retained "+k)
	check(p.global_position.distance_to(Vector3(34.5,0,5))<.2,"restored "+str(p.global_position))
	check(FileAccess.get_file_as_string(SAVE)==raw,"load kept file intact")
	print("FIELD ",count-failed,"/",count)
	quit(int(failed>0))
