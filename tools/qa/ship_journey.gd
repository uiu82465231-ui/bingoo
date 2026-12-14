extends SceneTree
## Same spawn, inputs, physics time and unmodified gameplay camera in both builds.
var world: ForestLanding
var p: PlayerController
var dir: String
var film := false
var recording := false
var tick := 0
var passed := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, msg: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print("PASS " if value else "FAIL ",msg)

func capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png(dir.path_join(label+".png"))

func frames(n: int) -> void:
	for i in n:
		await process_frame
		if recording and film and tick % 2 == 0:
			capture("frame%04d"%int(tick/2.0))
		if recording:
			tick += 1

func spot(label: String) -> void:
	print(label," ",tick," pos=",p.global_position," camera=",p.camera.global_position," ",world._interact_diag()," ",world.hud.toast_text())
	if not film:
		capture(label)

func walk(x: float,z: float) -> void:
	for i in 100:
		var delta := Vector2(x-p.global_position.x,z-p.global_position.z)
		if delta.length() < .105:
			break
		p.sim_move = delta.normalized()
		await frames(1)
	p.sim_move = Vector2.ZERO
	await frames(3)
	check(Vector2(x-p.global_position.x,z-p.global_position.z).length()<.21 and p.is_on_floor(),"ground at %s"%p.global_position)

func action(id: String, key: StringName) -> void:
	check(world._interact_diag().selected==id,"selected "+id)
	world.sim_press(key)
	await frames(5)

func run() -> void:
	if OS.get_cmdline_user_args().is_empty():
		printerr("Supply a separate capture directory after --")
		quit(2)
		return
	dir = OS.get_cmdline_user_args()[0]
	film = OS.get_cmdline_user_args().has("movie")
	DirAccess.make_dir_recursive_absolute(dir)
	root.size = Vector2i(1280,720) if film else Vector2i(1920,1080)
	InputSetup.ensure_actions()
	world = preload("res://scenes/world/forest_landing.tscn").instantiate()
	world.save_path = "user://test_saves/ship_gallery.json"
	world.autosave = false
	world.load_save_on_start = false
	world.enemy_ai_enabled = false
	root.add_child(world)
	current_scene = world
	p = world.player
	await frames(12)
	p.use_sim_input = true
	p.use_sim_aim = true
	p.sim_aim_point = Vector3(0,0,16)
	spot("spawn")
	world.state.exp4q.skip_opening()
	world.state.bag.add("ore_cyan",2)
	p.reset_to(Vector3(0,.04,8.6))
	world.camera_rig.snap_to_target()
	await frames(20)
	recording = true
	spot("approach")
	await frames(17)
	await walk(0,12.25)
	spot("ramp")
	check(world.interior.roof_alpha < .25,"canopy fade")
	await walk(0,14.95)
	spot("entry")
	check(not world.interior.roof.visible,"cutaway")
	await walk(1.35,16.1)
	await action("pet_pad",&"interact")
	check(world.state.pet_status=="following","follow")
	spot("pet")
	await frames(28)
	await walk(2.05,14.78)
	await action("cargo_locker",&"interact")
	check(world.state.locker.count("ore_cyan")==2 and world.state.bag.count("ore_cyan")==0,"deposit")
	spot("cargo")
	await frames(29)
	await walk(-2.05,14.78)
	await action("battery_station",&"craft")
	check(world.state.bag.count("battery")==1 and world.state.locker.count("ore_cyan")==0,"craft from locker")
	spot("battery")
	await frames(32)
	recording = false
	if not film:
		for side in [-1,1]:
			await walk(-2.32 if side < 0 else 2.76,15.05 if side < 0 else 15.23)
			spot("wall"+str(side))
		await walk(.1,15.25)
		# Menu is the existing global workbench, no invented interaction point.
		world.sim_press(&"toggle_crafting")
		await frames(3)
		check(world.is_gameplay_input_blocked(),"workbench modal")
		spot("menu")
		world.sim_press(&"toggle_crafting")
		await frames(6)
		check(not world.is_gameplay_input_blocked(),"return to field")
		await walk(.2,14.5)
		spot("resume")
		if OS.get_cmdline_user_args().has("base"):
			await base_samples()
	print("JOURNEY ",passed," passed ",failed," failed ticks=",tick)
	world.queue_free()
	await frames(3)
	quit(1 if failed else 0)

## Render-only fixture, never placed in the saved structure dictionary.
func base_samples() -> void:
	var ctl := world.outpost_ctl
	p.reset_to(Vector3(0,.05,7.1))
	world.camera_rig.snap_to_target()
	await frames(18)
	var ids := ["material_processor","alloy_furnace","bio_reactor","field_storage","power_unit","water_condenser","grow_bed"]
	var samples := []
	for i in ids.size():
		var pos := Vector3(-4.5+3.*(i%4),0,9.5)
		if i<3:
			pos = Vector3((i-1)*3.6,0,4.5)
		var s := world.state.outpost._make_structure("display"+str(i),ids[i],pos,0)
		samples.append([s,ctl._spawn_structure_node(s)])
	for mode in ["idle","working","ready","no_power"]:
		for item in samples:
			var s: Dictionary = item[0]
			match s.module_id:
				"field_storage":
					if mode=="ready": s.storage.add("ore_cyan",1)
				"power_unit":
					s.power_ms = 3000 if mode=="working" else 0
				"water_condenser":
					s.powered = mode=="working"
					s.water_units = 4 if mode=="ready" else 0
				"grow_bed":
					s.grow_stage = 4 if mode=="ready" else (2 if mode=="working" else 0)
					s.produce_pending = 2 if mode=="ready" else 0
				_:
					s.status = mode
					s.output_units = int(mode=="ready")
			ctl._update_structure_visual(s,item[1])
		await frames(2)
		capture("base_"+mode)
