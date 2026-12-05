extends SceneTree
## Prints a free-space map (explorer capsule r=0.35) around the marsh gap at z≈-18.
## Usage: godot --headless --path . -s res://tools/qa/probe_marsh_gap.gd [-- x0 x1 z0 z1 radius]
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var x0 := float(a[0]) if a.size() > 0 else 38.0
	var x1 := float(a[1]) if a.size() > 1 else 50.0
	var z0 := float(a[2]) if a.size() > 2 else -24.0
	var z1 := float(a[3]) if a.size() > 3 else -10.0
	var rad := float(a[4]) if a.size() > 4 else 0.35
	var sc := (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate()
	sc.load_save_on_start = false
	root.add_child(sc)
	for i in 6: await physics_frame
	var st = sc.state
	st.frontier.world_seed = 40291
	for k in ["0,0", "0,-1", "1,0", "1,-1", "-1,-1", "0,-2"]: st.frontier.discovered[k] = true
	sc.player.reset_to(Vector3((x0 + x1) * 0.5, 0.3, (z0 + z1) * 0.5))
	for i in 60: await physics_frame
	var space: PhysicsDirectSpaceState3D = sc.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = rad; cap.height = 1.2
	q.shape = cap; q.collision_mask = 1
	var line := "      "
	var x := x0
	while x <= x1 + 0.01:
		line += ("|" if is_equal_approx(fmod(x, 1.0), 0.0) else " ")
		x += 0.25
	print(line)
	var z := z0
	while z <= z1 + 0.01:
		var row := "%6.2f" % z
		x = x0
		while x <= x1 + 0.01:
			q.transform = Transform3D(Basis.IDENTITY, Vector3(x, 0.75, z))
			var hit := not space.intersect_shape(q, 1).is_empty()
			var rq := PhysicsRayQueryParameters3D.create(Vector3(x, 2.0, z), Vector3(x, -1.0, z), 1)
			var fl := space.intersect_ray(rq)
			row += "#" if hit else ("." if not fl.is_empty() and absf(float(fl.position.y)) < 0.3 else "~")
			x += 0.25
		print(row)
		z += 0.25
	quit()
