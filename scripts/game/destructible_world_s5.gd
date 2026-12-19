class_name DestructibleWorldS5
extends RefCounted
## Sprint 5 "everything is choppable / minable" rules (no nodes). Every 3D overworld tree, bush, boulder, rock and ore outcrop on a
## Frontier chunk is keyed "cx:cz:prop_idx" (canonical chunk coordinates, so the same object is the same key on every side of the
## WorldWrap seam). A prop takes `hits` swings (each E / LMB swing is one hit); the last swing fells it, pays its drops into the bag
## (overflow to the ship locker, never lost) and records it as cleared with an integer-ms regrowth timer. Felled trees leave a stump
## until it is cleared or the tree regrows. Hit progress is transient (like a mining swing); cleared props, stumps and timers persist in
## the optional strict SaveV3 block "destructible_s5" ({version, fells, cleared: {key: {kind, regrow_ms, stump}}}). Older saves have
## no block = nothing cleared. Also: the deterministic Sprint 5 density scatter for a Frontier chunk spec (`scatter`).

const VERSION := 1
const SAVE_KEY := "destructible_s5"
const MAX_ENTRIES := 60000
const SCATTER_BASE_IDX := 100
## Candidate spots tried per plan slot before the slot is skipped (deterministic hash sequence).
const SCATTER_ATTEMPTS := 32
## Pieces placed by their real footprint (`_place_footprint`): body disc radius `r` centred `back` m behind the origin (the mouth),
## and the open ground the explorer needs `front` m before the mouth (the E point). Sizes at scale 1 (cave_mouth mesh + MouthHill boxes).
const FOOTPRINTS := {"cave_hill": {"r": 3.6, "back": 2.2, "front": 1.5}}
## Body-centre grid (per axis) searched for a footprint piece.
const FOOTPRINT_GRID := 9
## Open ground kept in front of every settlement entrance (CivDB `entrance`), plus the piece's clearance: the way in stays walkable
## and [E] there reaches the explorer's mount / companion, never a tree on the doorstep.
const SETTLEMENT_GATE_CLEAR_M := 4.0
static var _settlement_gates: Array[Vector2] = []
static var _settlement_gates_loaded := false
## Frontier Gate approach + the owner's first steps north: x 28..42.5, z -20..14 (plus the kind's clearance on the east side).
const GATE_ZONE := Rect2(28.0, -20.0, 14.5, 34.0)

## Destructible kinds. drops: guaranteed [item, count]; bonus: [item, count, permille]; seed_src: Sprint 3 wild-seed table source.
const KINDS := {
	"tree_root": {"class": "tree", "name": "Root Forest Tree", "hits": 4, "drops": [["alien_wood", 2], ["bio_filament", 1]],
		"bonus": ["lumina_sap", 1, 400], "seed_src": "lumina_sap", "regrow_ms": 900000, "solid_r": 0.34, "solid_h": 2.2},
	"tree_giant": {"class": "tree", "name": "Giant Root Tree", "hits": 4, "drops": [["alien_wood", 3], ["lumina_sap", 1]],
		"bonus": ["bio_filament", 1, 500], "seed_src": "lumina_sap", "regrow_ms": 1200000, "solid_r": 0.48, "solid_h": 2.6},
	"tree_wetland": {"class": "tree", "name": "Glowcap Tree", "hits": 3, "drops": [["alien_wood", 1], ["bio_filament", 2]],
		"bonus": ["lumina_sap", 1, 500], "seed_src": "bio_filament", "regrow_ms": 900000, "solid_r": 0.28, "solid_h": 2.0},
	"tree_crystal": {"class": "tree", "name": "Shardpine", "hits": 3, "drops": [["alien_wood", 2]],
		"bonus": ["crystal_fragment", 1, 450], "seed_src": "lumina_sap", "regrow_ms": 900000, "solid_r": 0.30, "solid_h": 2.2},
	"bush": {"class": "bush", "name": "Glowberry Bush", "hits": 2, "drops": [["bio_filament", 1]],
		"bonus": ["spore_dust", 1, 500], "seed_src": "bio_filament", "regrow_ms": 300000, "solid_r": 0.0, "solid_h": 0.0},
	"rock": {"class": "rock", "name": "Basalt Rock", "hits": 3, "drops": [["basalt_core", 1]],
		"bonus": ["crystal_fragment", 1, 250], "seed_src": "", "regrow_ms": 1500000, "solid_r": 0.38, "solid_h": 0.9},
	"boulder": {"class": "rock", "name": "Mossy Boulder", "hits": 4, "drops": [["basalt_core", 2]],
		"bonus": ["ore_cyan", 1, 200], "seed_src": "", "regrow_ms": 1800000, "solid_r": 0.62, "solid_h": 1.3},
	"rock_outcrop": {"class": "rock", "name": "Basalt Outcrop", "hits": 5, "drops": [["basalt_core", 2]],
		"bonus": ["ore_violet", 1, 300], "seed_src": "", "regrow_ms": 1800000, "solid_r": 0.50, "solid_h": 1.8},
	"ore_cyan": {"class": "ore", "name": "Cyan Ore Outcrop", "hits": 4, "drops": [["ore_cyan", 2], ["basalt_core", 1]],
		"bonus": ["crystal_fragment", 1, 300], "seed_src": "", "regrow_ms": 1200000, "solid_r": 0.46, "solid_h": 1.3},
	"ore_violet": {"class": "ore", "name": "Violet Ore Outcrop", "hits": 5, "drops": [["ore_violet", 1], ["basalt_core", 1]],
		"bonus": ["ore_violet", 1, 400], "seed_src": "", "regrow_ms": 1500000, "solid_r": 0.46, "solid_h": 1.3},
	"crystal": {"class": "ore", "name": "Crystal Outcrop", "hits": 4, "drops": [["crystal_fragment", 2]],
		"bonus": ["crystal_fragment", 1, 350], "seed_src": "", "regrow_ms": 1200000, "solid_r": 0.44, "solid_h": 1.6},
}

## Non-destructible 3D scenery placed by the density scatter (solid hills / arches, walk-through mushroom rings).
const DECOR_KINDS := ["mushroom_ring", "hill_ridge", "arch_stone", "cave_hill"]

## Ground clearance radius each scatter kind keeps from everything else (m).
const CLEARANCE := {
	"tree_root": 1.8, "tree_giant": 2.1, "tree_wetland": 1.6, "tree_crystal": 1.7, "bush": 1.2, "rock": 1.4, "boulder": 1.7,
	"rock_outcrop": 1.8, "ore_cyan": 1.7, "ore_violet": 1.7, "crystal": 1.7, "mushroom_ring": 2.0, "hill_ridge": 4.6,
	"arch_stone": 3.6, "cave_hill": 5.2,
}

## Legacy Frontier prop kinds (FrontierState.generate_chunk_spec) that are now 3D destructible models.
const LEGACY_TO_S5 := {
	"giant_tree": "tree_giant", "root_arch": "tree_root", "tree": "tree_root", "rock_low": "rock", "shore_rock": "rock",
	"rock_outcrop": "rock_outcrop", "crystal_spire": "crystal", "spore_crystal": "crystal",
}

var cleared: Dictionary = {}   # key -> {"kind": String, "regrow_ms": int, "stump": bool}
var hits: Dictionary = {}      # key -> swings landed so far (transient, never saved)
var fells := 0                 # props felled ever (varies the bonus roll; saved)
var rev := 0                   # bumps on every visible change (scene resync)


# --- keys & kinds --------------------------------------------------------------------------------------------------

static func make_key(cx: int, cz: int, idx: int) -> String:
	return "%d:%d:%d" % [cx, cz, idx]


## [ok, cx, cz, idx].
static func parse_key(k: String) -> Array:
	var parts := k.split(":")
	if parts.size() != 3:
		return [false, 0, 0, 0]
	for i in 3:
		var p: String = parts[i]
		if not p.is_valid_int() or (i == 2 and p.begins_with("-")):
			return [false, 0, 0, 0]
	return [true, int(parts[0]), int(parts[1]), int(parts[2])]


static func is_destructible(kind: String) -> bool:
	return KINDS.has(kind)


static func def(kind: String) -> Dictionary:
	return KINDS.get(kind, {})


static func prop_class(kind: String) -> String:
	return String(def(kind).get("class", ""))


static func hits_needed(kind: String) -> int:
	return int(def(kind).get("hits", 1))


## The item the tool gate is checked against (first guaranteed drop).
static func primary_item(kind: String) -> String:
	var drops: Array = def(kind).get("drops", [])
	return String((drops[0] as Array)[0]) if not drops.is_empty() else ""


static func legacy_kind(legacy: String) -> String:
	return String(LEGACY_TO_S5.get(legacy, ""))


func is_cleared(key: String) -> bool:
	return cleared.has(key)


func has_stump(key: String) -> bool:
	return cleared.has(key) and bool((cleared[key] as Dictionary).get("stump", false))


func hits_done(key: String) -> int:
	return int(hits.get(key, 0))


func regrow_left_ms(key: String) -> int:
	return int((cleared.get(key, {}) as Dictionary).get("regrow_ms", 0))


## {ok, reason}: the tool gate of the kind's primary drop (HarvestState, may be null in pure tests).
static func can_hit(kind: String, res4j) -> Dictionary:
	if not is_destructible(kind):
		return {"ok": false, "reason": "Nothing to harvest here"}
	if res4j == null:
		return {"ok": true, "reason": ""}
	var chk: Dictionary = res4j.check_tool_requirement(primary_item(kind))
	return {"ok": bool(chk.get("ok", true)), "reason": String(chk.get("reason", ""))}


# --- actions -------------------------------------------------------------------------------------------------------

## One swing at prop `key` of `kind`. {ok, reason, broke, hits, need, gave {item: n}, to_locker {item: n}, seed_src, class}.
func hit(key: String, kind: String, bag: Inventory, locker: Inventory, res4j = null) -> Dictionary:
	if not parse_key(key)[0]:
		return {"ok": false, "reason": "Bad prop key"}
	var chk := can_hit(kind, res4j)
	if not bool(chk.ok):
		return {"ok": false, "reason": String(chk.reason)}
	if cleared.has(key):
		return {"ok": false, "reason": "Already cleared"}
	var need := hits_needed(kind)
	var done := hits_done(key) + 1
	if done < need:
		hits[key] = done
		return {"ok": true, "broke": false, "hits": done, "need": need, "gave": {}, "to_locker": {}, "class": prop_class(kind)}
	hits.erase(key)
	var d := def(kind)
	var rewards := {}
	for dr in d.get("drops", []):
		var a: Array = dr
		rewards[String(a[0])] = int(rewards.get(String(a[0]), 0)) + int(a[1])
	var bonus: Array = d.get("bonus", [])
	if bonus.size() == 3 and bonus_roll(key, fells) < int(bonus[2]):
		rewards[String(bonus[0])] = int(rewards.get(String(bonus[0]), 0)) + int(bonus[1])
	var gave := {}
	var to_locker := {}
	var keys := rewards.keys()
	keys.sort()
	for iid in keys:
		var n: int = rewards[iid]
		var left := bag.add(String(iid), n) if bag != null else n
		if n - left > 0:
			gave[String(iid)] = n - left
		if left > 0:
			if locker != null:
				locker.add(String(iid), left)
			to_locker[String(iid)] = left
	var cls := prop_class(kind)
	cleared[key] = {"kind": kind, "regrow_ms": int(d.get("regrow_ms", 900000)), "stump": cls == "tree"}
	fells += 1
	rev += 1
	return {"ok": true, "broke": true, "hits": need, "need": need, "gave": gave, "to_locker": to_locker,
		"seed_src": String(d.get("seed_src", "")), "class": cls}


## Deterministic 0..999 roll for the bonus drop of the n-th fell of `key`.
static func bonus_roll(key: String, n: int) -> int:
	return absi(("%s|%d|s5" % [key, n]).hash()) % 1000


## Clear the stump a felled tree left (one Root Wood). The tree still regrows on its timer.
func clear_stump(key: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not has_stump(key):
		return {"ok": false, "reason": "No stump here"}
	var e: Dictionary = cleared[key]
	e["stump"] = false
	var left := bag.add("alien_wood", 1) if bag != null else 1
	if left > 0 and locker != null:
		locker.add("alien_wood", left)
	rev += 1
	return {"ok": true, "gave": {"alien_wood": 1 - left}, "to_locker": {"alien_wood": left} if left > 0 else {}}


## Regrowth on gameplay time (integer ms; the caller ticks only on the home planet).
func tick_ms(dt_ms: int) -> void:
	if dt_ms <= 0 or cleared.is_empty():
		return
	var grown: Array[String] = []
	for k in cleared:
		var e: Dictionary = cleared[k]
		e["regrow_ms"] = maxi(0, int(e.regrow_ms) - dt_ms)
		if int(e.regrow_ms) <= 0:
			grown.append(String(k))
	for k in grown:
		cleared.erase(k)
		hits.erase(k)
	if not grown.is_empty():
		rev += 1


func forget_hits() -> void:
	hits.clear()


# --- save ----------------------------------------------------------------------------------------------------------

func is_default() -> bool:
	return cleared.is_empty() and fells == 0


func to_dict() -> Dictionary:
	var out := {}
	var keys := cleared.keys()
	keys.sort()
	for k in keys:
		var e: Dictionary = cleared[k]
		out[String(k)] = {"kind": String(e.kind), "regrow_ms": int(e.regrow_ms), "stump": bool(e.stump)}
	return {"version": VERSION, "fells": fells, "cleared": out}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floorf(float(v))


## "" when valid; never changes state.
static func validate_dict(d: Variant) -> String:
	if not (d is Dictionary):
		return "destructible_s5: not an object"
	var dd: Dictionary = d
	for k in dd:
		if not (String(k) in ["version", "fells", "cleared"]):
			return "destructible_s5: unknown field %s" % String(k)
	if not dd.has("version") or not _whole(dd.version) or int(dd.version) != VERSION:
		return "destructible_s5: bad version"
	if not dd.has("fells") or not _whole(dd.fells) or int(dd.fells) < 0:
		return "destructible_s5: bad fells"
	if not dd.has("cleared") or not (dd.cleared is Dictionary):
		return "destructible_s5: bad cleared"
	var cl: Dictionary = dd.cleared
	if cl.size() > MAX_ENTRIES:
		return "destructible_s5: too many entries"
	for k in cl:
		if not (k is String) or not parse_key(String(k))[0]:
			return "destructible_s5: bad key %s" % str(k)
		var e: Variant = cl[k]
		if not (e is Dictionary):
			return "destructible_s5: bad entry %s" % String(k)
		var ed: Dictionary = e
		if ed.size() != 3 or not ed.has("kind") or not ed.has("regrow_ms") or not ed.has("stump"):
			return "destructible_s5: bad entry fields %s" % String(k)
		if not (ed.kind is String) or not is_destructible(String(ed.kind)):
			return "destructible_s5: unknown kind at %s" % String(k)
		if not _whole(ed.regrow_ms) or int(ed.regrow_ms) < 0 or int(ed.regrow_ms) > int(def(String(ed.kind)).regrow_ms):
			return "destructible_s5: bad regrow_ms at %s" % String(k)
		if not (ed.stump is bool) or (bool(ed.stump) and prop_class(String(ed.kind)) != "tree"):
			return "destructible_s5: bad stump at %s" % String(k)
	return ""


## Loads a block that passed validate_dict.
func load_dict(d: Dictionary) -> void:
	cleared.clear()
	hits.clear()
	fells = int(d.fells)
	var cl: Dictionary = d.cleared
	for k in cl:
		var e: Dictionary = cl[k]
		cleared[String(k)] = {"kind": String(e.kind), "regrow_ms": int(e.regrow_ms), "stump": bool(e.stump)}
	rev += 1


# --- Sprint 5 density scatter (deterministic, pure) -----------------------------------------------------------------

## Extra 3D scenery for a Frontier chunk spec: [{kind, idx, position: Vector3 (chunk-local = world canonical), yaw, scale}].
## `idx` comes from the plan slot (SCATTER_BASE_IDX + slot), so a skipped slot never renumbers the others. `avoid` holds
## extra keep-out shapes: Rect2 or {x, z, r}. Keeps the main trail corridor, ponds, the cave mouth, the Frontier Gate,
## civilization clearings, partial-chunk core edges and every existing prop / node / wildlife anchor clear.
static func scatter(spec: Dictionary, world_seed: int, avoid: Array = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if spec.is_empty():
		return out
	var cx := int(spec.get("cx", 0))
	var cz := int(spec.get("cz", 0))
	var s := world_seed if world_seed > 0 else FrontierState.DEFAULT_SEED
	var rect: Rect2 = spec.rect
	var biome := String(spec.get("biome", ""))
	var has_road := bool(spec.get("has_road", false))
	var taken: Array = []   # [Vector2, radius]
	for pr in spec.get("props", []):
		var pp: Vector3 = pr.position
		taken.append([Vector2(pp.x, pp.z), 1.2])
	for nd in spec.get("nodes", []):
		var np: Vector3 = nd.position
		taken.append([Vector2(np.x, np.z), 1.4])
	for hn in spec.get("harvest_nodes", []):
		var hp: Vector3 = hn.position
		taken.append([Vector2(hp.x, hp.z), 1.4])
	for w in spec.get("wildlife", []):
		for fld in ["home", "anchor"]:
			var wp: Variant = (w as Dictionary).get(fld)
			if wp is Vector3:
				taken.append([Vector2((wp as Vector3).x, (wp as Vector3).z), 1.6])
	var plan := _plan(biome, cx, cz, s)
	# Largest footprint first (hills, arches, cave hills, then groves, then undergrowth): a big piece appended late in the plan
	# would otherwise never find room once the small ones filled the chunk. The slot index (and so the key) stays the plan slot.
	var order: Array = range(plan.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var ca := float(CLEARANCE.get(plan[a], 1.5))
		var cb := float(CLEARANCE.get(plan[b], 1.5))
		return ca > cb if ca != cb else a < b)
	for slot: int in order:
		var kind: String = plan[slot]
		if FOOTPRINTS.has(kind):
			var placed := _place_footprint(spec, kind, slot, s, taken, avoid)
			if not placed.is_empty():
				out.append(placed)
			continue
		var clear_r := float(CLEARANCE.get(kind, 1.5))
		var margin := minf(clear_r, 3.2)
		var x_lo := rect.position.x + margin
		var x_hi := rect.end.x - margin
		var z_lo := rect.position.y + margin
		var z_hi := rect.end.y - margin
		# Candidates are drawn only from ground that can hold this kind: the trail band (and the Frontier Gate approach) are
		# cut out of the sampled range up front, so a trail chunk does not burn every attempt on the trail.
		var z_gap := Vector2.ZERO
		if has_road:
			z_gap = Vector2(1.4 - clear_r * 0.3, 8.6 + clear_r * 0.3)
		var x_gap := Vector2.ZERO
		if rect.position.y > GATE_ZONE.position.y and rect.end.y < GATE_ZONE.end.y:
			x_gap = Vector2(GATE_ZONE.position.x, GATE_ZONE.end.x + clear_r)
		for attempt in SCATTER_ATTEMPTS:
			var u := _hash01(cx * 31 + slot, cz * 17 + attempt, s, 1301 + slot * 7 + attempt * 13)
			var v := _hash01(cx * 13 + attempt, cz * 29 + slot, s, 1709 + slot * 11 + attempt * 5)
			var p := Vector2(_span_pick(u, x_lo, x_hi, x_gap), _span_pick(v, z_lo, z_hi, z_gap))
			p = Vector2(snappedf(p.x, 0.1), snappedf(p.y, 0.1))
			if not _spot_ok(spec, p, clear_r, taken, avoid):
				continue
			taken.append([p, clear_r])
			var yaw := _hash01(cx + slot, cz - slot, s, 2203 + slot) * TAU
			var scl := 0.86 + _hash01(cx - slot, cz + slot, s, 2311 + slot) * 0.30
			out.append({"kind": kind, "idx": SCATTER_BASE_IDX + slot, "position": Vector3(p.x, 0.0, p.y), "yaw": yaw, "scale": scl})
			break
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.idx) < int(b.idx))
	return out


## A piece whose body sits off its origin (the cave hill rises behind its mouth): placed by its real footprint. The body disc
## (radius FOOTPRINTS.r x scale, `back` m behind the mouth along its facing) keeps the usual clearances; the mouth and the spot in
## front of it, where the explorer presses E, stay on open chunk ground. Searched over a deterministic grid of body centres
## (hash-offset start) and four facings, so the piece lands wherever the chunk has room for it. Returns {} when nothing fits.
static func _place_footprint(spec: Dictionary, kind: String, slot: int, s: int, taken: Array, avoid: Array) -> Dictionary:
	var fp: Dictionary = FOOTPRINTS[kind]
	var cx := int(spec.get("cx", 0))
	var cz := int(spec.get("cz", 0))
	var rect: Rect2 = spec.rect
	var yaw0 := _hash01(cx + slot, cz - slot, s, 2203 + slot) * TAU
	var scl := 0.86 + _hash01(cx - slot, cz + slot, s, 2311 + slot) * 0.30
	var r := float(fp.r) * scl
	var back := float(fp.back) * scl
	var front := float(fp.front) * scl
	var n := FOOTPRINT_GRID
	var lo := rect.position + Vector2.ONE * minf(r, 3.2)
	var span := rect.size - Vector2.ONE * minf(r, 3.2) * 2.0
	if span.x <= 0.0 or span.y <= 0.0:
		return {}
	var start := int(_hash01(cx, cz, s, 2417 + slot) * float(n * n))
	for k in n * n:
		var cell := (start + k * 7) % (n * n)   # 7 is coprime with FOOTPRINT_GRID^2: every cell once, in a seed-dependent order
		var c := lo + Vector2(span.x * (float(cell % n) + 0.5) / float(n), span.y * (floorf(float(cell) / float(n)) + 0.5) / float(n))
		c = Vector2(snappedf(c.x, 0.1), snappedf(c.y, 0.1))
		if not _spot_ok(spec, c, r, taken, avoid):
			continue
		for turn in 4:
			var yaw := fposmod(yaw0 + float(turn) * PI * 0.5, TAU)
			var fwd := Vector2(sin(yaw), cos(yaw))   # Basis(UP, yaw) * (0, 0, 1): the way the mouth faces
			var mouth := c + fwd * back
			var stand := mouth + fwd * front
			if not rect.grow(-0.6).has_point(mouth) or not _spot_ok(spec, stand, 0.6, taken, avoid):
				continue
			mouth = Vector2(snappedf(mouth.x, 0.1), snappedf(mouth.y, 0.1))
			taken.append([c, r])
			return {"kind": kind, "idx": SCATTER_BASE_IDX + slot, "position": Vector3(mouth.x, 0.0, mouth.y), "yaw": yaw, "scale": scl}
	return {}


## The per-biome slot plan (deterministic; counts vary per chunk).
static func _plan(biome: String, cx: int, cz: int, s: int) -> Array[String]:
	var plan: Array[String] = []
	var h := absi(FrontierState._hash_i(cx, cz, s, 1103))
	match biome:
		"giant_root_forest":
			for i in 4 + h % 3:
				plan.append("tree_giant" if i % 3 == 2 else "tree_root")
			for i in 3:
				plan.append("bush")
			plan.append("boulder")
			if h % 2 == 0:
				plan.append("boulder")
			if (floori(h / 3.0)) % 2 == 0:
				plan.append("mushroom_ring")
			if (floori(h / 7.0)) % 4 == 0:
				plan.append("hill_ridge")
			plan.append("cave_hill")   # Sprint 6 (appended last: earlier slot keys never move); lands only where its footprint fits
		"crater_plains":
			# Sprint 12A: vast, quiet regolith: one or two rocks, now and then an ore / crystal outcrop; no trees, bushes or caves
			plan.append("rock" if h % 2 == 0 else "boulder")
			if (floori(h / 3.0)) % 2 == 0:
				plan.append("rock")
			if (floori(h / 5.0)) % 4 == 0:
				plan.append("ore_cyan" if (floori(h / 7.0)) % 2 == 0 else "crystal")
		"biolum_wetlands":
			for i in 3 + h % 2:
				plan.append("tree_wetland")
			for i in 3:
				plan.append("bush")
			plan.append("rock")
			if (floori(h / 3.0)) % 10 < 7:
				plan.append("mushroom_ring")
		_:
			plan.append("tree_crystal")
			plan.append("tree_crystal")
			plan.append("rock")
			plan.append("rock")
			plan.append("boulder")
			match h % 3:
				0: plan.append("ore_cyan")
				1: plan.append("ore_violet")
				_: plan.append("crystal")
			if (floori(h / 5.0)) % 5 < 2:
				plan.append("hill_ridge")
			if (floori(h / 11.0)) % 4 == 0:
				plan.append("arch_stone")
			plan.append("cave_hill")   # Sprint 6 (appended last: earlier slot keys never move); lands only where its footprint fits
	return plan


## Maps t in [0, 1] onto [lo, hi] with the open interval gap (x..y) cut out (an empty or non-overlapping gap is ignored).
static func _span_pick(t: float, lo: float, hi: float, gap: Vector2) -> float:
	var g0 := clampf(gap.x, lo, hi)
	var g1 := clampf(gap.y, lo, hi)
	var keep := (hi - lo) - (g1 - g0)
	if g1 <= g0 or keep <= 0.0:
		return lo + t * (hi - lo)
	var d := t * keep
	var left := g0 - lo
	return lo + d if d < left else g1 + (d - left)


static func _hash01(x: int, z: int, s: int, salt: int) -> float:
	return float(absi(FrontierState._hash_i(x, z, s, salt)) % 100000) / 100000.0


static func _spot_ok(spec: Dictionary, p: Vector2, clear_r: float, taken: Array, avoid: Array) -> bool:
	var rect: Rect2 = spec.rect
	var inner: Rect2 = rect.grow(-0.6)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0 or not inner.has_point(p):   # an over-shrunk Rect2 is invalid for has_point
		return false
	if bool(spec.get("has_road", false)) and p.y > 1.4 - clear_r * 0.3 and p.y < 8.6 + clear_r * 0.3:
		return false
	var wr: Rect2 = spec.get("water_rect", Rect2())
	if wr.size.x > 0.0 and FrontierState.pond_radial(p, wr) <= 1.25 + clear_r * 0.15:
		return false
	var cave := Vector2(FrontierState.CAVE_ENTRANCE_POS.x, FrontierState.CAVE_ENTRANCE_POS.z)
	if p.distance_to(cave) < 4.5 + clear_r:
		return false
	# Sprint 12B: Shallow Sea chunks grow only on island land (beaches and sandbars stay open); craters keep their whole disc.
	if bool(spec.get("sea", false)):
		var lay: Dictionary = spec.get("sea_layout", {})
		if not SeaIslandsS12.on_island(p, lay, clear_r * 0.6 + 0.4) or SeaIslandsS12.on_crag(p, lay, clear_r * 0.6 + 0.3):
			return false
	if CratersS12.in_crater(p, spec, clear_r * 0.6 + 0.3):
		return false
	if p.x - clear_r < GATE_ZONE.end.x and p.x > GATE_ZONE.position.x and p.y > GATE_ZONE.position.y and p.y < GATE_ZONE.end.y:   # Frontier Gate approach + the owner's first steps north
		return false
	# (cheap spacing tests first; every test is independent, so the order only changes the cost, never the answer)
	if bool(spec.get("is_partial", false)):
		var inside := false
		for fr in spec.get("floor_rects", []):
			var shrunk: Rect2 = (fr as Rect2).grow(-(clear_r * 0.6 + 0.9))
			if shrunk.size.x > 0.0 and shrunk.size.y > 0.0 and shrunk.has_point(p):
				inside = true
				break
		if not inside:
			return false
	for t in taken:
		var tp: Vector2 = t[0]
		if p.distance_to(tp) < clear_r + float(t[1]) * 0.6:
			return false
	if in_avoid(p, clear_r, avoid):
		return false
	for g: Vector2 in settlement_gates():
		if p.distance_to(g) < SETTLEMENT_GATE_CLEAR_M + clear_r:
			return false
	for off in [Vector2.ZERO, Vector2(clear_r + 1.0, 0.0), Vector2(-clear_r - 1.0, 0.0), Vector2(0.0, clear_r + 1.0), Vector2(0.0, -clear_r - 1.0)]:
		var q: Vector2 = p + (off as Vector2)
		if FrontierState.in_civ_clearing(Vector3(q.x, 0.0, q.y)):
			return false
	return true


## Settlement entrances (x, z) from the civilization data, loaded once.
static func settlement_gates() -> Array[Vector2]:
	if not _settlement_gates_loaded:
		_settlement_gates_loaded = true
		var cdb := CivDB.load_default()
		for sid in cdb.settlements():
			var e: Variant = cdb.settlement(String(sid)).get("entrance")
			if e is Array and (e as Array).size() >= 2:
				_settlement_gates.append(Vector2(float(e[0]), float(e[1])))
	return _settlement_gates


## True when a piece of clearance `clear_r` at `p` (x, z) overlaps an extra keep-out shape (Rect2 or {x, z, r}).
static func in_avoid(p: Vector2, clear_r: float, avoid: Array) -> bool:
	for a in avoid:
		if a is Rect2:
			if (a as Rect2).grow(clear_r).has_point(p):
				return true
		elif a is Dictionary:
			var ad: Dictionary = a
			if p.distance_to(Vector2(float(ad.get("x", 0.0)), float(ad.get("z", 0.0)))) < float(ad.get("r", 1.0)) + clear_r:
				return true
	return false
