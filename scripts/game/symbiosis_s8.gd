class_name SymbiosisS8
extends RefCounted
## Sprint 8 megafauna symbiosis rules (no nodes, integer-ms timers, canonical coordinates). Three linked loops:
##   1. Canopy Titan back: glowing canopy mushroom clusters on a Titan's back pay rare rewards with E and regrow (per-cluster ms timer).
##   2. Campfire bait: a cooked meal dropped on the ground (Shift+R) lures a Basalt Behemoth; its charge shatters a Sealed Basalt
##      Monolith in its path (breach is permanent: bonus drops and a hidden shaft down to L-1).
##   3. Living L-1: while the explorer is in L-1, giants walking above the shaft it came down make the ceiling rumble; now and then a
##      tremor shakes loose 1-2 Fallen Crystal Shards near the explorer (rate-limited, capped per shaft).
## Optional strict SaveV3 block "symbiosis_s8" ({version: 1, canopy, breached, baits, bait_seq, tremor_cd_ms, shard_cd_ms, shards,
## stats}); older saves have no block = nothing harvested / breached, no baits.

const VERSION := 1
const SAVE_KEY := "symbiosis_s8"

# --- Canopy harvest ----------------------------------------------------------------------------------------------------
const CANOPY_KIND := "s8_canopy"
const CANOPY_CLUSTERS := 2
const CANOPY_REGROW_MS := 600000                  # 10 min gameplay time
const CANOPY_ITEMS := [["lumina_sap", 2], ["spore_dust", 2], ["bio_filament", 1]]
const MAX_CANOPY := 512

# --- Bait ---------------------------------------------------------------------------------------------------------------
## Cooked campfire meals that can be dropped as bait (Sprint 3 cooking outputs; drinks and water are not bait). First found wins.
const BAIT_ITEMS := ["mossback_roast", "grilled_skewer", "hearty_broth", "glowroot_stew", "emberpepper_curry"]
const BAIT_MS := 90000
const MAX_BAITS := 2
const BAIT_PLACE_M := 1.6                         # in front of the explorer

# --- Sealed Basalt Monoliths ------------------------------------------------------------------------------------------
const MONOLITH_KIND := "s8_monolith"
const MONOLITH_BIOME := "crystal_highlands"       # Basalt Behemoth country
const MONOLITH_RARITY := 2                        # 1 in 2 eligible chunks
const MONOLITH_SALT := 8803
const MONOLITH_CLEAR_R := 2.4                     # body radius 1.4 + walking room
const MONOLITH_CORE_CLEAR_M := 20.0               # from the landing / ship core, the Frontier Gate, caves, settlements, dungeon gates
const MONOLITH_GRID := 9
const BREACH_ITEMS := [["crystal_fragment", 4], ["basalt_core", 3], ["ore_violet", 1]]
const MAX_BREACHED := 4096

## The keep-out shape the chunk's S5 scatter honours around a monolith ({x, z, r}: DestructibleWorldS5 avoid format).
static func avoid_shape(m: Dictionary) -> Dictionary:
	var p: Vector3 = m.pos
	return {"x": p.x, "z": p.z, "r": MONOLITH_CLEAR_R}


# --- L-1 tremors ------------------------------------------------------------------------------------------------------
const TREMOR_LAYER := "underground_l1"
const TREMOR_RANGE_M := 28.0                      # a giant this close to the shaft above is "overhead"
const TREMOR_CD_MS := 2600                        # one rumble per giant footfall cadence
const SHARD_CD_MS := 30000
const SHARDS_PER_TREMOR := 2
const MAX_SHARDS_PER_SHAFT := 6
const MAX_SHAFTS := 1024
const SHARD_KIND := "s8_shard"
const SHARD_ITEMS := [["crystal_fragment", 1]]
const TREMOR_SPECIES := ["basalt_behemoth", "canopy_titan"]

var canopy: Dictionary = {}       # "<titan loot id>#<cluster>" -> regrow ms left
var breached: Dictionary = {}     # monolith key "cx:cz:m8" -> true
var baits: Array = []             # [{id, item, x, z, left_ms}] canonical positions
var bait_seq := 0
var tremor_cd_ms := 0
var shard_cd_ms := 0
var shards: Dictionary = {}       # shaft key -> shards dropped there
var harvests := 0
var breaches := 0
var lures := 0
var tremors := 0
var rev := 0                      # bumps on every visible change (scene resync)


func is_default() -> bool:
	return canopy.is_empty() and breached.is_empty() and baits.is_empty() and bait_seq == 0 and tremor_cd_ms == 0 \
		and shard_cd_ms == 0 and shards.is_empty() and harvests == 0 and breaches == 0 and lures == 0 and tremors == 0


## Gameplay time passes (home planet). Canopy clusters regrow, baits spoil, tremor / shard cooldowns run down.
func tick_ms(dt_ms: int) -> void:
	if dt_ms <= 0:
		return
	var changed := false
	for k in canopy.keys():
		var left := int(canopy[k]) - dt_ms
		if left <= 0:
			canopy.erase(k)
			changed = true
		else:
			canopy[k] = left
	var keep: Array = []
	for b in baits:
		var e: Dictionary = b
		e.left_ms = int(e.left_ms) - dt_ms
		if int(e.left_ms) > 0:
			keep.append(e)
		else:
			changed = true
	baits = keep
	tremor_cd_ms = maxi(0, tremor_cd_ms - dt_ms)
	shard_cd_ms = maxi(0, shard_cd_ms - dt_ms)
	if changed:
		rev += 1


static func _pay(items: Array, bag: Inventory, locker: Inventory) -> Dictionary:
	var paid: Array = []
	var to_locker: Array = []
	for e in items:
		var iid := String((e as Array)[0])
		var n := int((e as Array)[1])
		var left := bag.add(iid, n) if bag != null else n
		if n - left > 0:
			paid.append([iid, n - left])
		if left > 0:
			if locker != null:
				locker.add(iid, left)
			to_locker.append([iid, left])
	return {"items": paid, "to_locker": to_locker}


# --- canopy ---------------------------------------------------------------------------------------------------------------

static func canopy_key(titan_loot_id: String, cluster: int) -> String:
	return "%s#%d" % [titan_loot_id, cluster]


func canopy_ready(key: String) -> bool:
	return not canopy.has(key)


func canopy_left_ms(key: String) -> int:
	return int(canopy.get(key, 0))


## E on a ripe cluster: rewards into the bag (overflow to the locker), then the cluster regrows for CANOPY_REGROW_MS.
func harvest_canopy(key: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if key == "" or canopy.has(key):
		return {"ok": false, "reason": "Regrowing", "left_ms": canopy_left_ms(key)}
	if canopy.size() >= MAX_CANOPY:
		return {"ok": false, "reason": "Too many regrowing clusters"}
	var r := _pay(CANOPY_ITEMS, bag, locker)
	canopy[key] = CANOPY_REGROW_MS
	harvests += 1
	rev += 1
	r["ok"] = true
	return r


# --- bait -----------------------------------------------------------------------------------------------------------------

## The first cooked meal in the bag that can be bait, or "".
static func bait_item_in(bag: Inventory) -> String:
	for iid in BAIT_ITEMS:
		if bag != null and bag.count(String(iid)) > 0:
			return String(iid)
	return ""


## Drops one cooked meal from the bag at canonical (x, z). {ok, reason, id, item}.
func place_bait(bag: Inventory, at: Vector3) -> Dictionary:
	if baits.size() >= MAX_BAITS:
		return {"ok": false, "reason": "%d baits are already out" % MAX_BAITS}
	var iid := bait_item_in(bag)
	if iid == "":
		return {"ok": false, "reason": "No cooked meal to use as bait (cook one at a campfire)"}
	if not bag.remove({iid: 1}):
		return {"ok": false, "reason": "No cooked meal to use as bait"}
	bait_seq += 1
	var c := WorldWrap.wrap_pos(at)
	var e := {"id": bait_seq, "item": iid, "x": snappedf(c.x, 0.01), "z": snappedf(c.z, 0.01), "left_ms": BAIT_MS}
	baits.append(e)
	rev += 1
	return {"ok": true, "reason": "", "id": bait_seq, "item": iid}


func bait_pos(b: Dictionary) -> Vector3:
	return Vector3(float(b.x), 0.0, float(b.z))


func bait_by_id(id: int) -> Dictionary:
	for b in baits:
		if int((b as Dictionary).id) == id:
			return b
	return {}


## The nearest bait to canonical `from` within `range_m` (wrapped distance), or {}.
func nearest_bait(from: Vector3, range_m: float) -> Dictionary:
	var best := {}
	var bd := range_m
	for b in baits:
		var d := Vector2(WorldWrap.wrapped_delta(from, bait_pos(b)).x, WorldWrap.wrapped_delta(from, bait_pos(b)).z).length()
		if d <= bd:
			bd = d
			best = b
	return best


## A lured giant reached the bait: it is eaten (gone).
func consume_bait(id: int) -> bool:
	for i in baits.size():
		if int((baits[i] as Dictionary).id) == id:
			baits.remove_at(i)
			rev += 1
			return true
	return false


func note_lure() -> void:
	lures += 1


# --- monoliths ------------------------------------------------------------------------------------------------------------

static func monolith_key(cx: int, cz: int) -> String:
	return "%d:%d:m8" % [cx, cz]


func is_breached(key: String) -> bool:
	return breached.has(key)


## A charging Behemoth hit an intact monolith: shattered for good, bonus drops paid. {ok, items, to_locker}.
func breach(key: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if key == "" or breached.has(key) or breached.size() >= MAX_BREACHED:
		return {"ok": false}
	breached[key] = true
	breaches += 1
	rev += 1
	var r := _pay(BREACH_ITEMS, bag, locker)
	r["ok"] = true
	return r


## Deterministic Sealed Basalt Monolith of a Frontier chunk spec: {key, cx, cz, pos (canonical), yaw} or {}. Only full (non-partial),
## trail-free Crystal Highlands chunks off the trail band, 1 in MONOLITH_RARITY by seeded hash, at least MONOLITH_CORE_CLEAR_M from
## the landing / ship / SafeSpawn core, the Frontier Gate, cave entrances, settlements and dungeon gates, on a spot the Sprint 5
## scatter rules accept (trail band, pond, gate approach, settlement doorsteps, clearings, legacy props / nodes / wildlife anchors)
## and outside the chunk's Phase 4T terrain feature footprint.
## The monolith is placed before the chunk's S5 scatter, which then keeps clear of it (`avoid_shape`).
static func monolith_for(spec: Dictionary, world_seed: int) -> Dictionary:
	if spec.is_empty() or bool(spec.get("is_partial", false)) or bool(spec.get("has_road", false)):
		return {}
	var cx := int(spec.get("cx", 0))
	var cz := int(spec.get("cz", 0))
	if cz == 0 or String(spec.get("biome", "")) != MONOLITH_BIOME:
		return {}
	var s := world_seed if world_seed > 0 else FrontierState.DEFAULT_SEED
	if absi(FrontierState._hash_i(cx, cz, s, MONOLITH_SALT)) % MONOLITH_RARITY != 0:
		return {}
	var rect: Rect2 = spec.rect
	var inner := rect.grow(-3.0)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return {}
	var taken: Array = []
	for pr in spec.get("props", []):
		taken.append([Vector2((pr.position as Vector3).x, (pr.position as Vector3).z), 1.2])
	for grp in ["nodes", "harvest_nodes"]:
		for nd in spec.get(grp, []):
			taken.append([Vector2((nd.position as Vector3).x, (nd.position as Vector3).z), 1.4])
	for w in spec.get("wildlife", []):
		for fld in ["home", "anchor"]:
			var wp: Variant = (w as Dictionary).get(fld)
			if wp is Vector3:
				taken.append([Vector2((wp as Vector3).x, (wp as Vector3).z), 1.6])
	var avoid: Array = []
	var feat := FrontierFeatures.feature_for(spec, s)   # the chunk's Phase 4T terrain feature footprint
	if not feat.is_empty():
		avoid.append((feat.rect as Rect2).grow(0.6))
	var n := MONOLITH_GRID
	var start := absi(FrontierState._hash_i(cx, cz, s, MONOLITH_SALT + 1)) % (n * n)
	for k in n * n:
		var cell := (start + k * 7) % (n * n)   # 7 is coprime with 81: every cell once, seed-dependent order
		var p := inner.position + Vector2(inner.size.x * (float(cell % n) + 0.5) / float(n), inner.size.y * (floorf(float(cell) / float(n)) + 0.5) / float(n))
		p = Vector2(snappedf(p.x, 0.1), snappedf(p.y, 0.1))
		if not MegafaunaS7.home_clear(p, MONOLITH_CORE_CLEAR_M - MegafaunaS7.MIN_CLEAR_M):
			continue
		if not DestructibleWorldS5._spot_ok(spec, p, MONOLITH_CLEAR_R, taken, avoid):
			continue
		var yaw := float(absi(FrontierState._hash_i(cx, cz, s, MONOLITH_SALT + 2)) % 628) / 100.0
		return {"key": monolith_key(cx, cz), "cx": cx, "cz": cz, "pos": Vector3(p.x, 0.0, p.y), "yaw": yaw}
	return {}


# --- L-1 tremors ----------------------------------------------------------------------------------------------------------

## Where a ground giant of territory `terr` stands at gameplay time t_ms while nobody watches it (the S7 brain's idle wander
## goal around its home; the same phase as MegafaunaBodyS7). Canonical.
static func idle_pos(terr: Dictionary, t_ms: int) -> Vector3:
	var d := MegafaunaS7.def(String(terr.get("sid", "")))
	var key := "%d,%d" % [int(terr.get("cx", 0)), int(terr.get("cz", 0))]
	var phase := float(absi(key.hash()) % 628) / 100.0
	var wr := float(d.get("wander_m", 8.0))
	var home: Vector3 = terr.get("home", Vector3.ZERO)
	return WorldWrap.wrap_pos(home + Vector3(cos(float(t_ms) * 0.00011 + phase) * wr, 0.0, sin(float(t_ms) * 0.00008 + phase) * wr * 0.7))


## Giants walking within TREMOR_RANGE_M of the surface point `anchor` (above the shaft) at t_ms: [{sid, loot_id, pos, dist}],
## nearest first. `defeated` (Callable(loot_id) -> bool, optional) drops giants that are dead and waiting to respawn.
static func overhead_giants(fs: FrontierState, anchor: Vector3, t_ms: int, defeated := Callable()) -> Array:
	var out: Array = []
	if fs == null or not anchor.is_finite():
		return out
	var a := WorldWrap.wrap_pos(anchor)
	var c := FrontierState.world_to_chunk(a)
	var center := WorldWrap.wrap_chunk(c.x, c.y)
	for sid in TREMOR_SPECIES:
		var terr := MegafaunaS7.nearest_territory(fs, String(sid), center, 3)
		if terr.is_empty():
			continue
		if defeated.is_valid() and bool(defeated.call(String(terr.loot_id))):
			continue
		var gp := idle_pos(terr, t_ms)
		var dv := WorldWrap.wrapped_delta(a, gp)
		var dist := Vector2(dv.x, dv.z).length()
		if dist <= TREMOR_RANGE_M:
			out.append({"sid": String(sid), "loot_id": String(terr.loot_id), "pos": gp, "dist": dist})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.dist) < float(y.dist))
	return out


static func shaft_key(anchor: Vector3) -> String:
	var a := WorldWrap.wrap_pos(anchor)
	return DigWorldS6.cell_key(a.x, a.z)


## One tremor check (call while in L-1 with the giants overhead). {rumble: bool, shards: int, sid}: a rumble when a giant is
## overhead and the rumble cooldown is over; 1..SHARDS_PER_TREMOR shards when the shard cooldown is over and the shaft has room.
func tremor_check(giants: Array, shaft: String) -> Dictionary:
	if giants.is_empty() or tremor_cd_ms > 0:
		return {"rumble": false, "shards": 0, "sid": ""}
	tremor_cd_ms = TREMOR_CD_MS
	tremors += 1
	var n := 0
	var dropped := int(shards.get(shaft, 0))
	if shard_cd_ms == 0 and dropped < MAX_SHARDS_PER_SHAFT and (shards.has(shaft) or shards.size() < MAX_SHAFTS):
		n = mini(SHARDS_PER_TREMOR, MAX_SHARDS_PER_SHAFT - dropped)
	return {"rumble": true, "shards": n, "sid": String((giants[0] as Dictionary).sid)}


## The scene actually placed `n` shards (fewer when the floor had no room): they count against the shaft cap and start the cooldown.
func note_shards(shaft: String, n: int) -> void:
	if n <= 0:
		return
	shards[shaft] = mini(MAX_SHARDS_PER_SHAFT, int(shards.get(shaft, 0)) + n)
	shard_cd_ms = SHARD_CD_MS
	rev += 1


func shards_left(shaft: String) -> int:
	return MAX_SHARDS_PER_SHAFT - int(shards.get(shaft, 0))


# --- SaveV3 ---------------------------------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var c := {}
	for k in canopy:
		c[String(k)] = int(canopy[k])
	var br: Array = breached.keys()
	br.sort()
	var bs: Array = []
	for b in baits:
		var e: Dictionary = b
		bs.append({"id": int(e.id), "item": String(e.item), "pos": [float(e.x), float(e.z)], "left_ms": int(e.left_ms)})
	var sh := {}
	for k in shards:
		sh[String(k)] = int(shards[k])
	return {"version": VERSION, "canopy": c, "breached": br, "baits": bs, "bait_seq": bait_seq, "tremor_cd_ms": tremor_cd_ms,
		"shard_cd_ms": shard_cd_ms, "shards": sh, "stats": {"harvests": harvests, "breaches": breaches, "lures": lures, "tremors": tremors}}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floorf(float(v))


static func _num(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))


static func _monolith_key_ok(k: String) -> bool:
	var parts := k.split(":")
	return parts.size() == 3 and parts[2] == "m8" and parts[0].is_valid_int() and parts[1].is_valid_int()


## "" when valid; never changes state.
static func validate_dict(d: Variant) -> String:
	if not (d is Dictionary):
		return "symbiosis_s8: not an object"
	var dd: Dictionary = d
	var fields := ["version", "canopy", "breached", "baits", "bait_seq", "tremor_cd_ms", "shard_cd_ms", "shards", "stats"]
	for k in dd:
		if not (String(k) in fields):
			return "symbiosis_s8: unknown field %s" % String(k)
	for k in fields:
		if not dd.has(k):
			return "symbiosis_s8: missing %s" % k
	if not _whole(dd.version) or int(dd.version) != VERSION:
		return "symbiosis_s8: bad version"
	if not (dd.canopy is Dictionary) or (dd.canopy as Dictionary).size() > MAX_CANOPY:
		return "symbiosis_s8: bad canopy"
	for k in dd.canopy:
		var v: Variant = dd.canopy[k]
		if not (k is String) or String(k).find("#") < 0 or not _whole(v) or int(v) <= 0 or int(v) > CANOPY_REGROW_MS:
			return "symbiosis_s8: bad canopy timer %s" % str(k)
	if not (dd.breached is Array) or (dd.breached as Array).size() > MAX_BREACHED:
		return "symbiosis_s8: bad breached"
	var seen := {}
	for k in dd.breached:
		if not (k is String) or not _monolith_key_ok(String(k)) or seen.has(String(k)):
			return "symbiosis_s8: bad breached key %s" % str(k)
		seen[String(k)] = true
	if not _whole(dd.bait_seq) or int(dd.bait_seq) < 0:
		return "symbiosis_s8: bad bait_seq"
	if not (dd.baits is Array) or (dd.baits as Array).size() > MAX_BAITS:
		return "symbiosis_s8: bad baits"
	var ids := {}
	for row in dd.baits:
		if not (row is Dictionary) or (row as Dictionary).size() != 4:
			return "symbiosis_s8: bad bait row"
		var r: Dictionary = row
		if not r.has("id") or not r.has("item") or not r.has("pos") or not r.has("left_ms"):
			return "symbiosis_s8: bad bait fields"
		if not _whole(r.id) or int(r.id) < 1 or int(r.id) > int(dd.bait_seq) or ids.has(int(r.id)):
			return "symbiosis_s8: bad bait id"
		ids[int(r.id)] = true
		if not (r.item is String) or not (String(r.item) in BAIT_ITEMS):
			return "symbiosis_s8: bad bait item"
		if not (r.pos is Array) or (r.pos as Array).size() != 2 or not _num(r.pos[0]) or not _num(r.pos[1]):
			return "symbiosis_s8: bad bait pos"
		if not WorldWrap.rect().has_point(Vector2(float(r.pos[0]), float(r.pos[1]))):
			return "symbiosis_s8: bait outside the world"
		if not _whole(r.left_ms) or int(r.left_ms) <= 0 or int(r.left_ms) > BAIT_MS:
			return "symbiosis_s8: bad bait timer"
	for k in ["tremor_cd_ms", "shard_cd_ms"]:
		var lim := TREMOR_CD_MS if k == "tremor_cd_ms" else SHARD_CD_MS
		if not _whole(dd[k]) or int(dd[k]) < 0 or int(dd[k]) > lim:
			return "symbiosis_s8: bad %s" % k
	if not (dd.shards is Dictionary) or (dd.shards as Dictionary).size() > MAX_SHAFTS:
		return "symbiosis_s8: bad shards"
	for k in dd.shards:
		var v2: Variant = dd.shards[k]
		if not (k is String) or not _whole(v2) or int(v2) < 1 or int(v2) > MAX_SHARDS_PER_SHAFT:
			return "symbiosis_s8: bad shard count %s" % str(k)
	if not (dd.stats is Dictionary) or (dd.stats as Dictionary).size() != 4:
		return "symbiosis_s8: bad stats"
	for k in ["harvests", "breaches", "lures", "tremors"]:
		if not (dd.stats as Dictionary).has(k) or not _whole(dd.stats[k]) or int(dd.stats[k]) < 0:
			return "symbiosis_s8: bad stat %s" % k
	if int(dd.stats.breaches) < (dd.breached as Array).size():
		return "symbiosis_s8: fewer breaches than breached monoliths"
	return ""


## Loads a block that passed validate_dict.
func load_dict(d: Dictionary) -> void:
	canopy.clear()
	for k in d.canopy:
		canopy[String(k)] = int(d.canopy[k])
	breached.clear()
	for k in d.breached:
		breached[String(k)] = true
	baits.clear()
	for row in d.baits:
		var r: Dictionary = row
		baits.append({"id": int(r.id), "item": String(r.item), "x": float(r.pos[0]), "z": float(r.pos[1]), "left_ms": int(r.left_ms)})
	bait_seq = int(d.bait_seq)
	tremor_cd_ms = int(d.tremor_cd_ms)
	shard_cd_ms = int(d.shard_cd_ms)
	shards.clear()
	for k in d.shards:
		shards[String(k)] = int(d.shards[k])
	harvests = int(d.stats.harvests)
	breaches = int(d.stats.breaches)
	lures = int(d.stats.lures)
	tremors = int(d.stats.tremors)
	rev += 1
