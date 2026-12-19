extends RefCounted
## Phase 4V-II audit rules (no scene, deterministic).
##   A. Surface features on 10 seeds over a 28 x 19 chunk window (Sprint 12B: widened from 20 x 17, since Shallow Sea
##      chunks only carry a feature when it fits on an island): no discovery or gather node stands inside a
##      solid wall (box >= 0.5 m tall, not a walkable top), and each stays inside its own chunk, so it is loaded
##      whenever the player is close enough to use it.
##   The ancient_inscription of a ruin pocket sits 0.6 m south of the pocket on purpose (outside the footprint,
##      on open ground); it is allowed to lie outside the footprint but not outside the chunk.

const SEEDS := [40291, 4242, 777, 12345, 1, 99, 2024, 31337, 8080, 555]

var t


func run(runner) -> void:
	t = runner
	_points_reachable()


func _points_reachable() -> void:
	var features := 0
	var points := 0
	var in_wall: Array = []
	var off_chunk: Array = []
	for s in SEEDS:
		var gs := GameState1B.new(ContentDB.load_default())
		gs.frontier.ensure_seed(s)
		for cx in range(-10, 18):
			for cz in range(-9, 10):
				var f := gs.exp4t.feature_at(cx, cz)
				if f.is_empty():
					continue
				features += 1
				var chunk: Rect2 = FrontierState.chunk_rect(cx, cz)
				var walls: Array = []
				for e in f.elements:
					if String(e.t) == "box" and not bool(e.walk_top) and float(e.size.y) >= 0.5:
						walls.append({"name": String(e.name), "r": Rect2(e.pos.x - e.size.x * 0.5, e.pos.z - e.size.z * 0.5, e.size.x, e.size.z)})
				var pts: Array = []
				for d in f.discoveries:
					pts.append({"id": String(d.id), "p": Vector2(d.position.x, d.position.z)})
				for n in f.nodes:
					pts.append({"id": String(n.id), "p": Vector2(n.position.x, n.position.z)})
				for pt in pts:
					points += 1
					if not chunk.has_point(pt.p):
						off_chunk.append("seed %d %s" % [s, pt.id])
					for w in walls:
						if (w.r as Rect2).grow(0.3).has_point(pt.p):
							in_wall.append("seed %d %s in %s" % [s, pt.id, w.name])
	# Negative control: the wall test must catch a point placed in the middle of a wall.
	var control_hit := false
	var gs0 := GameState1B.new(ContentDB.load_default())
	gs0.frontier.ensure_seed(SEEDS[0])
	for cx in range(-6, 14):
		for cz in range(-8, 9):
			var f0 := gs0.exp4t.feature_at(cx, cz)
			for e in f0.get("elements", []):
				if not control_hit and String(e.t) == "box" and not bool(e.walk_top) and float(e.size.y) >= 0.5:
					var r := Rect2(e.pos.x - e.size.x * 0.5, e.pos.z - e.size.z * 0.5, e.size.x, e.size.z)
					control_hit = r.grow(0.3).has_point(Vector2(e.pos.x, e.pos.z))
	t.check(control_hit, "4V-II A control: a point in the middle of a wall is detected as inside it")
	t.check(features > 1000 and points > 3000, "4V-II A: the window holds enough features to mean something (%d features, %d points)" % [features, points])
	t.check(in_wall.is_empty(), "4V-II A: no discovery / gather node inside a solid wall on 10 seeds %s" % str(in_wall.slice(0, 3)))
	t.check(off_chunk.is_empty(), "4V-II A: every discovery / gather node stays inside its own chunk %s" % str(off_chunk.slice(0, 3)))
