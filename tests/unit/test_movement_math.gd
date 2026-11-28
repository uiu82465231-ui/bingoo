extends RefCounted
## Input normalisation, camera-relative mapping and facing flip.


func run(t) -> void:
	# Diagonal never faster than straight.
	var straight := MovementMath.clamp_input(Vector2(1, 0))
	var diagonal := MovementMath.clamp_input(Vector2(1, -1))
	t.near(straight.length(), 1.0, 1e-5, "straight input length = 1")
	t.near(diagonal.length(), 1.0, 1e-5, "diagonal input clamped to length 1")
	t.near(MovementMath.clamp_input(Vector2(0.3, 0.4)).length(), 0.5, 1e-5, "partial analog input kept")

	# Camera-relative mapping, game camera: pitch -45°, yaw 0 (looking -Z).
	var cam := Basis.from_euler(Vector3(deg_to_rad(-45.0), 0.0, 0.0))
	var w := MovementMath.camera_relative(Vector2(0, -1), cam)
	t.check(w.is_equal_approx(Vector3(0, 0, -1)), "W moves away from camera (-Z)", str(w))
	var d := MovementMath.camera_relative(Vector2(1, 0), cam)
	t.check(d.is_equal_approx(Vector3(1, 0, 0)), "D moves screen-right (+X)", str(d))
	var wd := MovementMath.camera_relative(Vector2(1, -1), cam)
	t.near(wd.length(), 1.0, 1e-5, "W+D world vector length = 1")
	t.near(wd.y, 0.0, 1e-6, "movement stays on XZ plane")

	# Rotated camera: W follows the camera's forward on the ground.
	var cam_yaw := Basis.from_euler(Vector3(deg_to_rad(-45.0), deg_to_rad(90.0), 0.0))
	var w2 := MovementMath.camera_relative(Vector2(0, -1), cam_yaw)
	t.check(w2.is_equal_approx(Vector3(-1, 0, 0)), "W follows yawed camera forward", str(w2))

	# Straight-down camera still maps W to screen-up.
	var top := Basis.from_euler(Vector3(deg_to_rad(-90.0), 0.0, 0.0))
	var w3 := MovementMath.camera_relative(Vector2(0, -1), top)
	t.near(w3.length(), 1.0, 1e-4, "top-down camera still produces movement")

	# Flip dead zone: hysteresis around screen vertical.
	t.check(MovementMath.resolve_flip(false, -0.5, 0.12) == true, "aim left flips sprite")
	t.check(MovementMath.resolve_flip(true, 0.5, 0.12) == false, "aim right unflips sprite")
	t.check(MovementMath.resolve_flip(true, 0.05, 0.12) == true, "inside dead zone keeps flipped")
	t.check(MovementMath.resolve_flip(false, -0.05, 0.12) == false, "inside dead zone keeps unflipped")

	# Camera-facing VFX basis is orthonormal and points along the shot.
	var b := MovementMath.camera_facing_basis(cam, Vector3(1, 0, 0))
	t.check(b.is_conformal() and b.determinant() > 0.99, "VFX basis orthonormal & right-handed", str(b))
	t.check(b.x.dot(Vector3(1, 0, 0)) > 0.99, "VFX +X follows shot direction")
