class_name WorldWrapController
extends Node
## Sprint 2: seamless toroidal overworld (scene side). Rules / math live in `WorldWrap`.
##
## Once per physics frame (ForestLanding, right after the rover and drone moved and before the
## Frontier streamer runs), the wrap anchor (the explorer, or the rover while driving) is checked
## against the wrap rectangle. When it has crossed a seam it is moved by the whole lattice vector
## `WorldWrap.seam_shift` and, in the same frame:
##   - the CameraRig moves by exactly the same vector (its smoothing keeps running unchanged:
##     goal and position move together, so there is no whip, snap or 1-frame jump);
##   - everything travelling with the explorer moves by the same vector: following companion,
##     Lumen, Emberling, rover (driven or parked close by), flying drone (+ its launch point),
##     hostile "enemy" bodies near the explorer, click-move path, last safe position;
##   - the Frontier streamer re-places the 3x3 chunk window (images across the seam), so the
##     floor under every moved body exists before the physics step.
## Frontier wildlife lives inside its chunk root and moves with the chunk image (never twice).
##
## Never wraps: ship interior, caves / underground layers, dungeons, the Spore moon.

## Bodies within this ground distance of the anchor travel across the seam with it.
const FOLLOW_RADIUS := 64.0

var host   # ForestLanding
var enabled := true
var wraps := 0
var last_shift := Vector3.ZERO
var last_camera_delta := Vector3.ZERO
var last_moved: Array[String] = []


func setup(p_host) -> void:
	host = p_host


## True only on the home planet overworld (the bounded rooms never wrap).
func surface_active() -> bool:
	if not enabled or host == null or host.state == null or host.player == null:
		return false
	var st = host.state
	if st.planet_id != Phase2BState.HOME:
		return false
	if st.cave.in_cave or st.in_dungeon():
		return false
	if st.ug != null and st.ug.is_underground():
		return false
	var p: Vector3 = anchor().global_position
	if p.y < WorldWrap.MIN_SURFACE_Y:
		return false
	if host.interior != null and host.interior.on_ship(p):
		return false
	return true


## The body that defines "where the explorer is": the rover while driving, else the explorer.
func anchor() -> Node3D:
	if host.rover_ctl != null and host.rover_ctl.driving and host.rover_ctl.body != null:
		return host.rover_ctl.body
	return host.player


## Per physics frame. Returns the lattice shift applied this frame (ZERO when none).
func tick() -> Vector3:
	if not surface_active():
		return Vector3.ZERO
	var a := anchor()
	var shift := WorldWrap.seam_shift(a.global_position)
	if shift == Vector3.ZERO:
		_keep_parked_rover_near()
		return Vector3.ZERO
	apply_shift(shift)
	return shift


## Move the anchor and everything travelling with it by `shift` (a whole lattice vector).
func apply_shift(shift: Vector3) -> void:
	var a := anchor()
	var old_anchor := a.global_position
	last_moved.clear()
	# Collect followers first (positions before anything moves).
	var movers: Array[Node3D] = []
	if a != host.player:
		movers.append(host.player)
	var rv = host.rover_ctl
	if rv != null and rv.body != null and rv.body != a and _near(rv.body, old_anchor):
		movers.append(rv.body)
	if host.pet != null and _near(host.pet, old_anchor):
		movers.append(host.pet)
	if host.phase2a != null and host.phase2a.ember != null and is_instance_valid(host.phase2a.ember) and _near(host.phase2a.ember, old_anchor):
		movers.append(host.phase2a.ember)
	var cc = host.companion_ctl
	if cc != null and cc.actor != null and is_instance_valid(cc.actor) and _near(cc.actor, old_anchor):
		movers.append(cc.actor)
	var dr = host.drone_ctl
	var drone_moves: bool = dr != null and dr.flying() and dr.body != null and _near(dr.body, old_anchor)
	if drone_moves:
		movers.append(dr.body)
	var chunks_root: Node = host.frontier_ctl.chunks_root if host.frontier_ctl != null else null
	for n in host.get_tree().get_nodes_in_group("enemy"):
		var e := n as Node3D
		if e == null or not e.is_inside_tree() or movers.has(e):
			continue
		# Frontier wildlife moves with its chunk image; never shift it a second time.
		if chunks_root != null and chunks_root.is_ancestor_of(e):
			continue
		if _near(e, old_anchor):
			movers.append(e)

	# 1. The anchor itself.
	if a == host.player:
		host.player.wrap_shift(shift)
	else:
		_shift_node(a, shift)
	# 2. Camera: exactly the same vector, same frame.
	var cam_before: Vector3 = host.camera_rig.global_position
	host.camera_rig.global_position = cam_before + shift
	last_camera_delta = host.camera_rig.global_position - cam_before
	# 3. Followers.
	for m in movers:
		if m == host.player:
			host.player.wrap_shift(shift)
		else:
			_shift_node(m, shift)
		last_moved.append(String(m.name))
	# 4. Controller state that stores world positions.
	if cc != null and cc.actor != null and movers.has(cc.actor):
		cc.wrap_shift(shift)
	if drone_moves:
		dr.launch_point += shift
	if host.pet != null and movers.has(host.pet) and host.pet.hint_target.is_finite():
		# Lumen's pollen-pod hint: keep the copy nearest to the explorer.
		host.pet.hint_target = WorldWrap.nearest_image(a.global_position, host.pet.hint_target)
	if rv != null:
		rv.wrap_shift(shift, rv.body == a or movers.has(rv.body))
	if host.last_safe_position.distance_to(old_anchor) <= FOLLOW_RADIUS:
		host.last_safe_position += shift
	# 5. Floor: re-place the chunk window around the new position now (images across the seam).
	if host.frontier_ctl != null:
		host.frontier_ctl.ensure_floor_for(a.global_position)
	wraps += 1
	last_shift = shift


func _near(n: Node3D, p: Vector3) -> bool:
	var q := n.global_position
	return Vector2(q.x - p.x, q.z - p.z).length() <= FOLLOW_RADIUS


static func _shift_node(n: Node3D, shift: Vector3) -> void:
	n.global_position += shift
	var lp: Variant = n.get("_last_pos")
	if lp is Vector3:
		n.set("_last_pos", (lp as Vector3) + shift)
	n.reset_physics_interpolation()


## A parked rover near the explorer is shown on the explorer's side of a seam (nearest image);
## its saved position stays canonical (RoverState), and far away it goes back to canonical.
func _keep_parked_rover_near() -> void:
	var rv = host.rover_ctl
	if rv == null or rv.driving or rv.body == null or not rv.body.is_inside_tree():
		return
	var a := anchor().global_position
	var q: Vector3 = rv.body.global_position
	var want: Vector3 = WorldWrap.nearest_image(a, q) if WorldWrap.wrapped_distance_xz(a, q) <= FOLLOW_RADIUS else WorldWrap.wrap_pos(q)
	# Only ever move by a whole lattice vector (never by float noise).
	var kx := roundi((want.x - q.x) / WorldWrap.WIDTH)
	var kz := roundi((want.z - q.z) / WorldWrap.HEIGHT)
	if kx != 0 or kz != 0:
		_shift_node(rv.body, Vector3(float(kx) * WorldWrap.WIDTH, 0.0, float(kz) * WorldWrap.HEIGHT))


func debug() -> Dictionary:
	return {
		"enabled": enabled,
		"active": surface_active(),
		"wraps": wraps,
		"last_shift": [last_shift.x, last_shift.z],
		"last_camera_delta": [last_camera_delta.x, last_camera_delta.z],
		"rect": [WorldWrap.MIN_X, WorldWrap.MIN_Z, WorldWrap.WIDTH, WorldWrap.HEIGHT],
		"chunks": [WorldWrap.CHUNKS_X, WorldWrap.CHUNKS_Z],
	}
