class_name PodPlacement
extends RefCounted
## 4X-fix P1-A · where a stasis pod may stand. No nodes: the scene supplies the hazard footprints (thorn patches) and a `resolve`
## callable that answers "is this a supported, reachable spot on the explorer's layer?" (returns the snapped point or null).
##
## A pod is opened with E from `Interactable.range_m` (1.8 m). It must therefore not stand on a hazard, and it must leave room to
## stand outside the hazard: CLEARANCE_M keeps the opener's feet >= 0.8 m outside a patch while the pod is still in reach.
## Pure rules, no randomness: the same inputs give the same spot (tests and saves stay stable).

const CLEARANCE_M := 1.0        # new pods: distance kept from every hazard footprint
const REPAIR_MARGIN_M := 0.4    # saved pods: only a pod actually on / touching a hazard is moved
const STEP_M := 0.75
const MAX_RADIUS_M := 9.0
const DIRECTIONS := 16


## One hazard footprint: a world-space rectangle (centre transform + XZ size).
static func hazard(world_xform: Transform3D, size: Vector3) -> Dictionary:
	return {"inv": world_xform.affine_inverse(), "half": Vector2(size.x * 0.5, size.z * 0.5)}


static func in_hazard(p: Vector3, hazards: Array, margin: float) -> bool:
	for h in hazards:
		var l: Vector3 = (h.inv as Transform3D) * p
		if absf(l.x) <= (h.half as Vector2).x + margin and absf(l.z) <= (h.half as Vector2).y + margin:
			return true
	return false


## Returns {"position": Vector3, "relocated": bool, "found": bool}.
## candidate: where Lumen stood. fallback: the last supported spot the explorer stood on (never inside a hazard).
## margin: CLEARANCE_M for new pods, REPAIR_MARGIN_M for saved ones. resolve(p) -> Vector3 or null.
static func choose(candidate: Vector3, fallback: Vector3, hazards: Array, resolve: Callable, margin := CLEARANCE_M) -> Dictionary:
	var first: Variant = resolve.call(candidate)
	if first != null and not in_hazard(first, hazards, margin):
		return {"position": first, "relocated": false, "found": true}
	var steps := int(MAX_RADIUS_M / STEP_M)
	for i in range(1, steps + 1):
		var best: Variant = null
		var best_d := INF
		for k in DIRECTIONS:
			var a := TAU * float(k) / float(DIRECTIONS)
			var p := candidate + Vector3(cos(a), 0.0, sin(a)) * (STEP_M * i)
			var r: Variant = resolve.call(p)
			if r == null or in_hazard(r, hazards, margin):
				continue
			var d := Vector2(r.x - fallback.x, r.z - fallback.z).length()
			if d < best_d - 0.0001:
				best_d = d
				best = r
		if best != null:
			return {"position": best, "relocated": true, "found": true}
	var back: Variant = resolve.call(fallback)
	if back != null and not in_hazard(back, hazards, 0.0):
		return {"position": back, "relocated": true, "found": true}
	return {"position": fallback, "relocated": true, "found": false}
