class_name MegafaunaS7
extends RefCounted
## Sprint 7 colossal alien megafauna: species data, deterministic territories and drops (no nodes). Three species, each far larger
## than the 1.8 m explorer:
##   canopy_titan     peaceful / defensive colossal herbivore (Giant Root Forest, Wetlands): sheds glowing pods, stomps when attacked
##   sky_leviathan    peaceful sky manta gliding 9-14 m above the canopy (all biomes): never touches the ground, never hittable
##   basalt_behemoth  hostile territorial armoured quadruped (Crystal Highlands): ground-slam shockwave + charge lunge
## A territory is a Frontier chunk picked by a seeded hash; its home must stay MIN_CLEAR_M from the landing / ship / SafeSpawn core,
## the Frontier Gate, cave entrances, settlements and dungeon gates. They are NOT companion species (CreatureRegistry lists them with
## `megafauna_ids()`), and their bodies live in the group "megafauna_s7", never "enemy" / "wildlife".

const PLAYER_HEIGHT_M := 1.8
const MIN_CLEAR_M := 35.0
const TERRITORY_RADIUS_CHUNKS := 4
## Sprint 11 "Calm Planet": one giant at a time (was 3), scaled by the global life_density (LifeDensityS11), and each species lives
## only in its home biome (`home_biome`; `biomes` lists just that one).
const MAX_ACTIVE := 1
const RESPAWN_MS := 1200000
const GROUP := "megafauna_s7"
const FRONTIER_GATE := Vector3(36.0, 0.0, 5.0)

const SPECIES := {
	"canopy_titan": {
		"name": "Canopy Titan", "class": "ground", "temperament": "defensive", "height_m": 9.5, "length_m": 12.0, "width_m": 4.8,
		"hp": 60, "speed": 1.0, "provoked_speed": 1.7, "wander_m": 10.0, "leash_m": 40.0, "aggro_m": 0.0, "calm_ms": 20000,
		"step_ms": 1300, "footstep_shake_m": 18.0, "pod_ms": 45000, "max_pods": 3, "rarity": 6, "salt": 7101,
		"biomes": ["giant_root_forest"], "home_biome": "giant_root_forest",
		"slam": {"range": 5.5, "radius": 6.5, "telegraph_ms": 1400, "damage": 3, "knockback": 6.0, "cooldown_ms": 5000, "recover_ms": 1200},
		"drops": [["bio_core", 2], ["luminous_tissue", 3], ["alien_hide", 2]], "bonus": ["bio_core", 1, 400],
		"hit_box": [Vector3(0.0, 5.6, 0.0), Vector3(4.6, 3.4, 8.2)],
	},
	"sky_leviathan": {
		"name": "Sky Leviathan", "class": "sky", "temperament": "peaceful", "height_m": 2.6, "length_m": 10.0, "wingspan_m": 13.2,
		"hp": 0, "speed": 3.2, "orbit_m": 26.0, "altitude_min": 9.0, "altitude_max": 14.0, "rarity": 5, "salt": 7207,
		"biomes": ["biolum_wetlands"], "home_biome": "biolum_wetlands", "drops": [],
	},
	"basalt_behemoth": {
		"name": "Basalt Behemoth", "class": "ground", "temperament": "hostile", "height_m": 5.8, "length_m": 7.5, "width_m": 3.8,
		"hp": 45, "speed": 1.3, "provoked_speed": 2.2, "wander_m": 8.0, "leash_m": 30.0, "aggro_m": 16.0, "calm_ms": 15000,
		"step_ms": 1000, "footstep_shake_m": 14.0, "pod_ms": 0, "max_pods": 0, "rarity": 6, "salt": 7309,
		"biomes": ["crystal_highlands"], "home_biome": "crystal_highlands",
		"slam": {"range": 5.0, "radius": 7.0, "telegraph_ms": 1200, "damage": 3, "knockback": 7.0, "cooldown_ms": 4200, "recover_ms": 1000},
		"charge": {"min_m": 7.0, "max_m": 13.0, "telegraph_ms": 800, "charge_ms": 900, "speed": 9.0, "hit_m": 2.4, "damage": 2,
			"knockback": 5.0, "cooldown_ms": 6000},
		# Sprint 8: a cooked meal dropped as bait lures it into a charge that shatters Sealed Basalt Monoliths in its path.
		"lure": {"range_m": 30.0, "telegraph_ms": 900, "max_ms": 6000, "speed": 8.0, "eat_m": 1.4, "monolith_hit_m": 2.6,
			"recover_ms": 1500},
		"drops": [["bio_core", 1], ["chitin_plate", 3], ["alien_meat_raw", 2], ["basalt_core", 3], ["alien_hide", 2]],
		"bonus": ["bio_core", 1, 350],
		"hit_box": [Vector3(0.0, 3.3, 0.2), Vector3(3.8, 3.2, 7.0)],
	},
}

## What a shed Canopy Titan pod gives with E.
const POD_ITEMS := [["luminous_tissue", 1], ["bio_filament", 1]]


static func ids() -> Array[String]:
	var out: Array[String] = []
	for k in SPECIES:
		out.append(String(k))
	out.sort()
	return out


static func has(sid: String) -> bool:
	return SPECIES.has(sid)


static func def(sid: String) -> Dictionary:
	return SPECIES.get(sid, {})


## Sprint 11: the one biome a species lives in.
static func home_biome(sid: String) -> String:
	return String(def(sid).get("home_biome", ""))


static func is_hostile(sid: String) -> bool:
	return String(def(sid).get("temperament", "")) == "hostile"


static func is_damageable(sid: String) -> bool:
	return int(def(sid).get("hp", 0)) > 0


## How many explorer heights tall / long a species is (registry metadata).
static func scale_vs_player(sid: String) -> float:
	var d := def(sid)
	var big := maxf(float(d.get("height_m", 0.0)), maxf(float(d.get("length_m", 0.0)), float(d.get("wingspan_m", 0.0))))
	return big / PLAYER_HEIGHT_M


# --- territories ---------------------------------------------------------------------------------------------------

## Keep-out points (x, z) the home must stay MIN_CLEAR_M from: the Frontier Gate, cave entrances, dungeon gates.
static func keepout_points() -> Array[Vector2]:
	var out: Array[Vector2] = [Vector2(FRONTIER_GATE.x, FRONTIER_GATE.z), Vector2(CaveState.SURFACE_ENTRANCE.x, CaveState.SURFACE_ENTRANCE.z)]
	FrontierState._load_civ()
	for g in FrontierState._civ_gates:
		out.append(g as Vector2)
	return out


## Keep-out rectangles: the landing / ship / SafeSpawn core areas and every settlement clearing.
static func keepout_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r in FrontierState.RESERVED_RECTS:
		out.append(r as Rect2)
	for r in SafeSpawn.SAFE_RECTS:
		out.append(r as Rect2)
	FrontierState._load_civ()
	for r in FrontierState._civ_rects:
		out.append(r as Rect2)
	return out


static func _rect_distance(r: Rect2, p: Vector2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dz := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dz).length()


## True when a canonical home (x, z) keeps MIN_CLEAR_M (plus `extra`) from every keep-out (wrapped distances).
static func home_clear(p: Vector2, extra := 0.0) -> bool:
	var need := MIN_CLEAR_M + extra
	for q in keepout_points():
		if WorldWrap.wrapped_delta_xz(p, q).length() < need:
			return false
	for r in keepout_rects():
		# measure to the copy of the rect nearest to p
		var near := r.get_center() - WorldWrap.wrapped_delta_xz(p, r.get_center())
		if _rect_distance(r, near) < need:
			return false
	return true


## The home of `sid` in chunk (cx, cz), or {} when this chunk is not one of its territories.
static func territory(fs: FrontierState, sid: String, cx: int, cz: int) -> Dictionary:
	var d := def(sid)
	if d.is_empty() or not FrontierState.has_frontier_floor(cx, cz) or FrontierState.is_reserved(cx, cz):
		return {}
	var s := fs.world_seed if fs.world_seed > 0 else FrontierState.DEFAULT_SEED
	if absi(FrontierState._hash_i(cx, cz, s, int(d.salt))) % int(d.rarity) != 0:
		return {}
	if String(d["class"]) == "ground" and cz == 0:
		return {}   # the main trail band stays clear of ground giants
	var rect := FrontierState.chunk_rect(cx, cz)
	var c := rect.get_center()
	if not (String(fs.biome_at(c.x, c.y)) in (d.biomes as Array)):
		return {}
	var home := Vector2(snappedf(c.x, 0.1), snappedf(c.y, 0.1))
	if not home_clear(home, float(d.get("wander_m", 0.0)) * 0.5):
		return {}
	return {"sid": sid, "cx": cx, "cz": cz, "home": Vector3(home.x, 0.0, home.y), "loot_id": loot_id(sid, cx, cz)}


static func loot_id(sid: String, cx: int, cz: int) -> String:
	return "loot_mf7_%s_%d_%d" % [sid, cx, cz]


## The nearest territory of `sid` within TERRITORY_RADIUS_CHUNKS of chunk `center` (wrapped), or {}. Ties: lowest key.
static func nearest_territory(fs: FrontierState, sid: String, center: Vector2i, radius := TERRITORY_RADIUS_CHUNKS) -> Dictionary:
	var best := {}
	var best_d := 1 << 30
	var best_k := ""
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var c := WorldWrap.wrap_chunk(center.x + dx, center.y + dz)
			var t := territory(fs, sid, c.x, c.y)
			if t.is_empty():
				continue
			var d2 := dx * dx + dz * dz
			var k := "%d,%d" % [c.x, c.y]
			if d2 < best_d or (d2 == best_d and k < best_k):
				best = t
				best_d = d2
				best_k = k
	return best


# --- drops ---------------------------------------------------------------------------------------------------------

static func kill_roll(loot: String, n: int) -> int:
	return absi(("%s|%d|mf7" % [loot, n]).hash()) % 1000


## Pays the defeat drops of `sid` into the bag (overflow to the locker, never lost). {items: [[id, n]], to_locker: [[id, n]]}.
static func award(sid: String, bag: Inventory, locker: Inventory, roll: int) -> Dictionary:
	var d := def(sid)
	var rewards := {}
	for e in d.get("drops", []):
		var a: Array = e
		rewards[String(a[0])] = int(rewards.get(String(a[0]), 0)) + int(a[1])
	var bonus: Array = d.get("bonus", [])
	if bonus.size() == 3 and roll < int(bonus[2]):
		rewards[String(bonus[0])] = int(rewards.get(String(bonus[0]), 0)) + int(bonus[1])
	var items: Array = []
	var to_locker: Array = []
	var keys := rewards.keys()
	keys.sort()
	for k in keys:
		var n: int = rewards[k]
		var left := bag.add(String(k), n) if bag != null else n
		if n - left > 0:
			items.append([String(k), n - left])
		if left > 0:
			if locker != null:
				locker.add(String(k), left)
			to_locker.append([String(k), left])
	return {"items": items, "to_locker": to_locker}


## Every item id the megafauna can drop (data validation).
static func drop_item_ids() -> Array[String]:
	var out: Array[String] = []
	for sid in SPECIES:
		for e in (SPECIES[sid] as Dictionary).get("drops", []):
			var iid := String((e as Array)[0])
			if not out.has(iid):
				out.append(iid)
	for e in POD_ITEMS:
		var pid := String((e as Array)[0])
		if not out.has(pid):
			out.append(pid)
	return out
