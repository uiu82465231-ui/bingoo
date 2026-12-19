class_name FaunaS3
extends RefCounted
## Sprint 3 alien fauna rules that need no nodes: where the hostile / neutral species spawn (deterministic per chunk), which of
## them are allowed to be alive at once, and what a kill drops. The animals themselves are FaunaBodyS3 (scene side) driven by
## FaunaBrainS3; the species roster lives in survival_s3.json and is exposed through CreatureRegistry (`s3_species_*`).
##
## Spawning is a pure function of (world seed, chunk spec): nothing is saved but the existing kill record (HarvestState
## loot_drops, so a defeated animal stays gone until its respawn timer ends and never duplicates on reload).
## Canonical coordinates only: a spawn position is inside its own chunk rectangle, the wrap is the scene's job.

const SALT := 3100
const SEA_ISLAND_MIN_R := 3.6   # Sprint 12B: only a big Shallow Sea island hosts a (single) S3 animal


static func _hash(x: int, z: int, seed_val: int, salt: int) -> int:
	return FrontierState._hash_i(x, z, seed_val, salt)


## Fauna spawns of one Frontier chunk spec: [{id, species, pos: Vector3, pack: String}]. At most one slot per chunk
## (a pack of 2..3 for pack species). Partial / reserved chunks, the safe radius around the landing chunk and civilisation
## clearings never spawn anything.
static func plan_chunk(spec: Dictionary, world_seed: int, sdata: SurvivalS3Data) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if spec.is_empty() or bool(spec.get("is_partial", false)):
		return out
	# Sprint 12B Shallow Sea: one lone animal on the chunk's big island (r >= SEA_ISLAND_MIN_R), never on small ones.
	var sea_isl := {}
	if bool(spec.get("sea", false)):
		for isl in (spec.get("sea_layout", {}) as Dictionary).get("islands", []):
			if float(isl.r) >= SEA_ISLAND_MIN_R and (sea_isl.is_empty() or float(isl.r) > float(sea_isl.r)):
				sea_isl = isl
		if sea_isl.is_empty():
			return out
	var cx := int(spec.cx)
	var cz := int(spec.cz)
	var safe := int(sdata.fauna_tune("safe_chunk_radius", 2))
	if absi(cx) <= safe and absi(cz) <= safe:
		return out
	var rect: Rect2 = spec.rect
	if FrontierState.overlaps_civ_clearing(rect):
		return out
	# Sprint 11: the global life_density multiplier scales the spawn chance (Calm Planet baseline 120 permille).
	if _hash(cx, cz, world_seed, SALT + 1) % 1000 >= LifeDensityS11.scale_permille(int(sdata.fauna_tune("spawn_chunk_permille", 120))):
		return out
	var biome := String(spec.biome)
	var pool: Array[String] = []
	var total := 0
	for sid: String in sdata.fauna_ids():
		var f := sdata.fauna(sid)
		if (f.get("biomes", []) as Array).has(biome):
			pool.append(sid)
			total += int(f.get("weight", 1))
	if pool.is_empty() or total <= 0:
		return out
	var pick := _hash(cx, cz, world_seed, SALT + 2) % total
	var species := pool[0]
	for sid in pool:
		var w := int(sdata.fauna(sid).get("weight", 1))
		if pick < w:
			species = sid
			break
		pick -= w
	var f := sdata.fauna(species)
	var water: Rect2 = spec.get("water_rect", Rect2())
	var count := 1
	var pack = f.get("pack")
	if pack is Dictionary:
		count = int(pack["min"]) + _hash(cx, cz, world_seed, SALT + 3) % (int(pack["max"]) - int(pack["min"]) + 1)
	# anchor of the group: inside the chunk, off the road band and away from the pond
	var ax := 0.0
	var az := 0.0
	for attempt in 12:
		ax = rect.position.x + 3.0 + float(_hash(cx, cz, world_seed, SALT + 10 + attempt) % 1000) / 1000.0 * (rect.size.x - 6.0)
		az = rect.position.y + 3.0 + float(_hash(cx, cz, world_seed, SALT + 40 + attempt) % 1000) / 1000.0 * (rect.size.y - 6.0)
		var on_road: bool = bool(spec.get("has_road", false)) and az > 2.3 and az < 7.7
		var in_water: bool = water.size.x > 0.0 and water.grow(2.5).has_point(Vector2(ax, az))
		if not on_road and not in_water:
			break
	if not sea_isl.is_empty():
		count = 1
		ax = (sea_isl.c as Vector2).x
		az = (sea_isl.c as Vector2).y
	var spread := float(sdata.fauna_tune("pack_spread_m", 1.6))
	var pack_id := "fp3_%d_%d" % [cx, cz] if count > 1 else ""
	for i in count:
		var ang := float(i) / float(maxi(1, count)) * TAU + float(_hash(cx, cz, world_seed, SALT + 70) % 628) / 100.0
		var p := Vector3(ax, 0.0, az)
		if count > 1:
			p += Vector3(cos(ang), 0.0, sin(ang)) * spread
		p.x = clampf(p.x, rect.position.x + 1.2, rect.end.x - 1.2)
		p.z = clampf(p.z, rect.position.y + 1.2, rect.end.y - 1.2)
		out.append({"id": "fs3_%d_%d_%d" % [cx, cz, i], "species": species, "pos": p, "pack": pack_id})
	return out


## Loot for one kill: each entry rolls once against its chance (deterministic from `seed_v`).
## Returns {items: [[item_id, count]], seed}.
static func roll_drops(fdef: Dictionary, seed_v: int) -> Dictionary:
	var s := seed_v
	var items: Array = []
	for row in fdef.get("drops", []):
		var r := EnemyRules.roll(s)
		s = int(r.seed)
		if int(r.value) < int(round(float((row as Dictionary).get("chance", 1.0)) * 10000.0)):
			items.append([String(row.item_id), int(row.get("count", 1))])
	return {"items": items, "seed": s}


## Gives a kill's drops to the explorer: the bag first, whatever does not fit goes to the ship locker (never lost, never
## duplicated). Returns {items, to_locker, seed}.
static func award(gs, fdef: Dictionary, seed_v: int) -> Dictionary:
	var r := roll_drops(fdef, seed_v)
	var got: Array = []
	var to_locker: Array = []
	for it in r.items:
		var left: int = gs.bag.add(String(it[0]), int(it[1]))
		if int(it[1]) - left > 0:
			got.append([String(it[0]), int(it[1]) - left])
		if left > 0:
			gs.locker.add(String(it[0]), left)
			to_locker.append([String(it[0]), left])
		gs.res4j.discover_resource(String(it[0]))
	if gs.get("surv3") != null:
		gs.surv3.kills += 1
	if gs.get("quests") != null:
		gs.quests.event("defeat", String(fdef.get("id", "")), 1)
	return {"items": got, "to_locker": to_locker, "seed": int(r.seed)}


## Stable RNG seed for the next kill (changes with the kill counter so repeated kills of one spawn point differ).
static func kill_seed(spawn_id: String, kills: int) -> int:
	return absi(spawn_id.hash() ^ (kills * 2654435761)) % EnemyRules.RNG_MOD + 1


static func is_night(gs) -> bool:
	return gs != null and gs.get("planet") != null and gs.planet.light_phase() == PlanetState.LIGHT_NIGHT
