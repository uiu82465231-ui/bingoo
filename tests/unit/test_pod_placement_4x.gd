extends RefCounted
## 4X-fix P1-A · PodPlacement rules (no nodes): a pod never stands on a hazard footprint, keeps clearance, stays deterministic,
## and falls back to the last supported spot when nothing nearby is valid.

var t


func run(runner) -> void:
	t = runner
	var patch := PodPlacement.hazard(Transform3D(Basis.IDENTITY, Vector3(13.2, 0, -7.5)), Vector3(2.4, 1, 4.0))
	var flat := func(q: Vector3) -> Variant: return Vector3(q.x, 0.0, q.z)
	t.check(PodPlacement.in_hazard(Vector3(13.2, 0, -7.5), [patch], 0.0), "centre is in the hazard")
	t.check(PodPlacement.in_hazard(Vector3(14.4, 0, -7.5), [patch], 0.0), "edge counts as in the hazard")
	t.check(not PodPlacement.in_hazard(Vector3(14.5, 0, -7.5), [patch], 0.0), "just outside is clear with no margin")
	t.check(PodPlacement.in_hazard(Vector3(14.5, 0, -7.5), [patch], 0.4), "just outside is inside a 0.4 m margin")
	# a rotated patch uses its own axes
	var rot := PodPlacement.hazard(Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(0, 0, 0)), Vector3(1.0, 1, 6.0))
	t.check(PodPlacement.in_hazard(Vector3(2.5, 0, 0), [rot], 0.0) and not PodPlacement.in_hazard(Vector3(0, 0, 2.5), [rot], 0.0), "rotated footprint follows its yaw")

	var clear: Dictionary = PodPlacement.choose(Vector3(20, 0, -7.5), Vector3(18, 0, -7.5), [patch], flat)
	t.check(not clear.relocated and clear.found and (clear.position as Vector3).is_equal_approx(Vector3(20, 0, -7.5)), "a clear candidate is kept as is")
	var moved: Dictionary = PodPlacement.choose(Vector3(13.6, 0, -7.4), Vector3(16.2, 0, -7.5), [patch], flat)
	var mp: Vector3 = moved.position
	t.check(moved.relocated and moved.found and not PodPlacement.in_hazard(mp, [patch], PodPlacement.CLEARANCE_M - 0.001), "a candidate in the hazard moves to a spot with full clearance (%s)" % str(mp))
	t.check(mp.distance_to(Vector3(13.6, 0, -7.4)) <= 4.0, "the new spot stays near the fall point (%.2f m)" % mp.distance_to(Vector3(13.6, 0, -7.4)))
	t.check(mp.x > 13.2, "ties inside a ring resolve toward the explorer's last supported spot")
	var again: Dictionary = PodPlacement.choose(Vector3(13.6, 0, -7.4), Vector3(16.2, 0, -7.5), [patch], flat)
	t.check((again.position as Vector3).is_equal_approx(mp), "same inputs, same spot (deterministic)")
	# unsupported ground around the hazard: only a ledge east is valid
	var ledge := func(q: Vector3) -> Variant: return Vector3(q.x, 0.0, q.z) if q.x >= 16.0 else null
	var on_ledge: Dictionary = PodPlacement.choose(Vector3(13.2, 0, -7.5), Vector3(17.0, 0, -7.5), [patch], ledge)
	t.check(on_ledge.found and (on_ledge.position as Vector3).x >= 16.0, "unsupported spots are skipped (only the ledge is valid)")
	# nothing valid at all: the last supported spot, flagged as a fallback
	var none := func(q: Vector3) -> Variant: return null
	var fb: Dictionary = PodPlacement.choose(Vector3(13.2, 0, -7.5), Vector3(17.0, 0, -7.5), [patch], none)
	t.check(not fb.found and (fb.position as Vector3).is_equal_approx(Vector3(17.0, 0, -7.5)), "nothing valid: the last supported spot is used")
	# the resolver may change the height (layer snap); the result keeps it
	var raised := func(q: Vector3) -> Variant: return Vector3(q.x, 0.45, q.z)
	var r2: Dictionary = PodPlacement.choose(Vector3(20, 0.3, -7.5), Vector3(18, 0.45, -7.5), [patch], raised)
	t.check(absf((r2.position as Vector3).y - 0.45) < 0.001, "the supported height is kept")
	# no hazards at all: untouched
	var r3: Dictionary = PodPlacement.choose(Vector3(1, 0, 1), Vector3(0, 0, 0), [], flat)
	t.check(not r3.relocated, "no hazards: no change")
