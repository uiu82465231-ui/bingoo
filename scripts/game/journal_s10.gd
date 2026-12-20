class_name JournalS10
extends RefCounted
## Sprint 10 Cozy Field Journal + Planet Loop (no nodes, integer-ms timers, canonical / wrapped coordinates).
##   1. Field catalog: three categories built from the live data tables, so the journal can never drift from the game:
##        megafauna      MegafaunaS7.SPECIES (size, habitat, symbiosis hints, drops)
##        wildlife       survival_s3.json fauna (day / night habits, drops)
##        flora_geology  DestructibleWorldS5.KINDS (trees, Glowberry Bush, outcrops; the three basalt rocks share one entry),
##                       the Sprint 6 Cave Hill and the Sprint 8 Sealed Basalt Monolith
##   2. Scanning: Scan Pulse records the target's entry (count per entry), a short cooldown, and the first scan of an entry pays a
##      small bonus of existing items (bag, overflow to the ship locker). No new item ids.
##   3. Planet Loop: the toroidal surface (WorldWrap) is split into SECTORS bands along x and along z, centred on the landing
##      (sector 0 = the landing band, SECTORS / 2 = the antipodal band). Visiting every band along one axis and coming back to the
##      landing sector completes the circumnavigation. The Antipodal Waystone stands near the point opposite the landing site.
## Optional strict SaveV3 block "journal_s10": {version: 1, scanned: {entry_id: count}, sectors_x, sectors_z, antipode_reached,
## circumnav_complete}; written only once something was scanned or visited. Older saves: empty journal.

const VERSION := 1
const SAVE_KEY := "journal_s10"
const SAVE_KEYS := ["version", "scanned", "sectors_x", "sectors_z", "antipode_reached", "circumnav_complete"]

const CAT_MEGAFAUNA := "megafauna"
const CAT_WILDLIFE := "wildlife"
const CAT_FLORA := "flora_geology"
const CATEGORIES := [CAT_MEGAFAUNA, CAT_WILDLIFE, CAT_FLORA]
const CATEGORY_NAMES := {CAT_MEGAFAUNA: "Megafauna", CAT_WILDLIFE: "Wildlife", CAT_FLORA: "Flora & Geology"}

const SCAN_CD_MS := 1200
const MAX_SCAN_COUNT := 999999
## Scan range on the ground plane (wrapped), per category: the giants are seen from afar.
const SCAN_RANGE := {CAT_MEGAFAUNA: 32.0, CAT_WILDLIFE: 16.0, CAT_FLORA: 10.0}
## Priority among targets in range (after "not scanned yet"): rarer finds first.
const CATEGORY_RANK := {CAT_MEGAFAUNA: 0, CAT_WILDLIFE: 1, CAT_FLORA: 2}
## First-scan bonus per category (existing items only).
const FIRST_SCAN_BONUS := {CAT_MEGAFAUNA: [["luminous_tissue", 1]], CAT_WILDLIFE: [["bio_filament", 1]], CAT_FLORA: [["spore_dust", 1]]}
const SURVEY_POINTS := {CAT_MEGAFAUNA: 30, CAT_WILDLIFE: 15, CAT_FLORA: 10}

# --- Planet Loop ------------------------------------------------------------------------------------------------------
const LANDING := Vector3(0.0, 0.0, 9.0)
const SECTORS := 8
const FULL_MASK := 255                              # (1 << SECTORS) - 1
const SECTOR_M := WorldWrap.WIDTH / 8.0             # 258 m bands (WIDTH == HEIGHT; 8 == SECTORS)
const ANTIPODE_SECTOR := 4                          # SECTORS / 2
const WAYSTONE_KIND := "s10_waystone"
const WAYSTONE_REACH_M := 6.0
const WAYSTONE_CLEAR_R := 2.6
const WAYSTONE_SEARCH_RINGS := 6
const WAYSTONE_GRID := 7
const WAYSTONE_SALT := 10013

## Flora & Geology entries (S5 kinds map onto these; cave_hill / monolith come from Sprint 6 / 8).
const FLORA := {
	"tree_giant": {"name": "Giant Root Tree", "kinds": ["tree_giant"], "habitat": "Glow Forest",
		"desc": "Towering root-buttressed trees whose canopy shelters the forest floor.",
		"tips": "Fell with a cutting tool for plenty of Alien Wood and Lumina Sap; it regrows from its stump."},
	"tree_root": {"name": "Root Forest Tree", "kinds": ["tree_root"], "habitat": "Glow Forest",
		"desc": "The common tree of the root forest, its bark threaded with pale filaments.",
		"tips": "A quick source of Alien Wood and Bio Filament."},
	"tree_wetland": {"name": "Glowcap Tree", "kinds": ["tree_wetland"], "habitat": "Shallow Sea & Islands",
		"desc": "A soft wetland tree crowned with glowing caps that brighten in spore rain.",
		"tips": "Rich in Bio Filament; its caps glow brightest at deep night."},
	"tree_crystal": {"name": "Shardpine", "kinds": ["tree_crystal"], "habitat": "Crystal Highlands",
		"desc": "A stiff highland pine whose needles grow tiny amber crystals.",
		"tips": "Felling it sometimes shakes loose a Crystal Fragment."},
	"bush": {"name": "Glowberry Bush", "kinds": ["bush"], "habitat": "Everywhere off the trails",
		"desc": "Low glowing undergrowth that grazers love.",
		"tips": "Harvest for Bio Filament and Spore Dust; it regrows quickly."},
	"basalt_rock": {"name": "Basalt Rocks", "kinds": ["rock", "boulder", "rock_outcrop"], "habitat": "All biomes, scattered across the Crater Plains",
		"desc": "Dark volcanic stone: loose rocks, mossy boulders and tall outcrops.",
		"tips": "Mine for Basalt Core; outcrops can hide Violet Ore."},
	"ore_cyan": {"name": "Cyan Ore Outcrop", "kinds": ["ore_cyan"], "habitat": "Glow Forest, Crystal Highlands and the Crater Plains",
		"desc": "Cyan ore veins pushing through the soil.",
		"tips": "Mine for Cyan Ore, the backbone of early crafting."},
	"ore_violet": {"name": "Violet Ore Outcrop", "kinds": ["ore_violet"], "habitat": "Crystal Highlands",
		"desc": "A dense violet ore seam, harder than cyan.",
		"tips": "Bring a stronger mining tool."},
	"crystal": {"name": "Crystal Outcrop", "kinds": ["crystal"], "habitat": "Crystal Highlands and the Crater Plains",
		"desc": "Singing crystal clusters that glow through the spore mist.",
		"tips": "Mine for Crystal Fragments."},
	"cave_hill": {"name": "Cave Hill", "kinds": ["cave_hill"], "habitat": "Frontier hills",
		"desc": "A grassy hill with a natural cave mouth leading down to L-1.",
		"tips": "Press E at the mouth to climb down; the way back leads here."},
	"sealed_monolith": {"name": "Sealed Basalt Monolith", "kinds": ["s8_monolith"], "habitat": "Crystal Highlands",
		"desc": "An ancient basalt pillar sealed with crystal. Far too hard for hand tools.",
		"tips": "Lure a Basalt Behemoth with a cooked meal (Shift+R): its charge breaches the monolith and opens a hidden shaft."},
}
const MEGA_HINTS := {
	"canopy_titan": "Peaceful unless attacked. Climb a leg (Shift + walk) to ride its back and harvest the glowing canopy mushrooms.",
	"sky_leviathan": "Glides high above the canopy and never lands. Its wing rims glow brightest at night and in starfall.",
	"basalt_behemoth": "Territorial and hostile. Drop a cooked meal as bait: its lure charge shatters Sealed Basalt Monoliths.",
}
## Sprint 12A: the biome display names come from BiomeMapS12 (Glow Forest, Shallow Sea & Islands, Crystal Highlands, Crater Plains).
const BIOME_NAMES := {"giant_root_forest": "Glow Forest", "biolum_wetlands": "Shallow Sea & Islands",
	"crystal_highlands": "Crystal Highlands", "crater_plains": "Crater Plains"}

static var _catalog: Array[Dictionary] = []
static var _index: Dictionary = {}
static var _kind_to_entry: Dictionary = {}

var scanned: Dictionary = {}          # entry id -> times scanned
var sectors_x := 0                    # bitmask of visited x bands
var sectors_z := 0                    # bitmask of visited z bands
var antipode_reached := false
var circumnav_complete := false
var scan_cd_ms := 0                   # runtime only
var cur_sector := Vector2i(-1, -1)    # runtime only (last band the explorer was in)
var rev := 0


# --- catalog -------------------------------------------------------------------------------------------------------------

static func _biomes_text(arr: Array) -> String:
	var parts := PackedStringArray()
	for b in arr:
		parts.append(String(BIOME_NAMES.get(String(b), String(b).capitalize())))
	return ", ".join(parts)


static func _build_catalog() -> void:
	if not _catalog.is_empty():
		return
	for sid: String in MegafaunaS7.ids():
		var d := MegafaunaS7.def(sid)
		var size := "%.1f m tall, %.1f m long" % [float(d.get("height_m", 0.0)), float(d.get("length_m", 0.0))]
		if d.has("wingspan_m"):
			size = "%.1f m wingspan, %.1f m long" % [float(d.wingspan_m), float(d.get("length_m", 0.0))]
		var drops: Array = []
		for e in d.get("drops", []):
			drops.append([String((e as Array)[0]), int((e as Array)[1])])
		_add({"id": sid, "cat": CAT_MEGAFAUNA, "name": String(d.get("name", sid)), "size": size,
			"habitat": _biomes_text(d.get("biomes", [])), "temper": String(d.get("temperament", "")),
			"desc": "A %s giant (%s)." % [String(d.get("temperament", "wandering")), size],
			"tips": String(MEGA_HINTS.get(sid, "")), "drops": drops, "sources": [sid]})
	var sd := SurvivalS3Data.load_default()
	var fids: Array[String] = []
	for k in sd.fauna_ids():
		fids.append(String(k))
	fids.sort()
	for sid: String in fids:
		var f := sd.fauna(sid)
		var night: Dictionary = f.get("night", {})
		var habit := "Active by day and night."
		if float(night.get("day_aggro_mult", 1.0)) < 1.0:
			habit = "Keeps its distance by day; hunts hard after dark."
		elif float(night.get("aggro_mult", 1.0)) > 1.0:
			habit = "Bolder after dark."
		var temper := String(f.get("temperament", "hostile"))
		var drops2: Array = []
		for e in f.get("drops", []):
			drops2.append([String((e as Dictionary).get("item_id", "")), int((e as Dictionary).get("count", 1))])
		_add({"id": sid, "cat": CAT_WILDLIFE, "name": String(f.get("name", sid)), "size": "",
			"habitat": _biomes_text(f.get("biomes", [])), "temper": temper, "desc": String(f.get("desc", "")),
			"tips": "%s %s" % [temper.capitalize() + ".", habit], "drops": drops2, "sources": [sid]})
	var fl_ids: Array[String] = []
	for k in FLORA:
		fl_ids.append(String(k))
	for fid: String in fl_ids:
		var fe: Dictionary = FLORA[fid]
		var drops3: Array = []
		var first_kind := String((fe.kinds as Array)[0])
		for e in DestructibleWorldS5.def(first_kind).get("drops", []):
			drops3.append([String((e as Array)[0]), int((e as Array)[1])])
		if fid == "sealed_monolith":
			for e in SymbiosisS8.BREACH_ITEMS:
				drops3.append([String((e as Array)[0]), int((e as Array)[1])])
		_add({"id": fid, "cat": CAT_FLORA, "name": String(fe.name), "size": "", "habitat": String(fe.habitat), "temper": "",
			"desc": String(fe.desc), "tips": String(fe.tips), "drops": drops3, "sources": (fe.kinds as Array).duplicate()})
		for k in fe.kinds:
			_kind_to_entry[String(k)] = fid


static func _add(e: Dictionary) -> void:
	_catalog.append(e)
	_index[String(e.id)] = e


## Every entry ({id, cat, name, size, habitat, temper, desc, tips, drops: [[item, n]], sources}), category order.
static func catalog() -> Array[Dictionary]:
	_build_catalog()
	return _catalog


static func entry(id: String) -> Dictionary:
	_build_catalog()
	return _index.get(id, {})


static func has_entry(id: String) -> bool:
	_build_catalog()
	return _index.has(id)


static func entries_in(cat: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in catalog():
		if String(e.cat) == cat:
			out.append(e)
	return out


static func category_of(id: String) -> String:
	return String(entry(id).get("cat", ""))


## Entry for a Sprint 5 prop kind / decor kind / "s8_monolith" ("" when it has none).
static func entry_for_kind(kind: String) -> String:
	_build_catalog()
	return String(_kind_to_entry.get(kind, ""))


# --- scanning ------------------------------------------------------------------------------------------------------------

func is_default() -> bool:
	return scanned.is_empty() and sectors_x == 0 and sectors_z == 0 and not antipode_reached and not circumnav_complete


func tick_ms(dt_ms: int) -> void:
	if dt_ms > 0 and scan_cd_ms > 0:
		scan_cd_ms = maxi(0, scan_cd_ms - dt_ms)


func can_scan() -> bool:
	return scan_cd_ms <= 0


func is_scanned(id: String) -> bool:
	return scanned.has(id)


func scan_count(id: String) -> int:
	return int(scanned.get(id, 0))


## True when `target` is within the category's scan range of `from` on the ground plane, across the world seam.
static func in_scan_range(from: Vector3, target: Vector3, cat: String) -> bool:
	var d := WorldWrap.wrapped_delta(from, target)
	return Vector2(d.x, d.z).length() <= float(SCAN_RANGE.get(cat, 0.0))


## The best target among candidates [{entry, pos: Vector3}] seen from `from`: in range, not scanned yet first, then the rarer
## category, then the nearest (wrapped). {} when none is in range.
func pick_target(from: Vector3, candidates: Array) -> Dictionary:
	var best := {}
	var best_key := Vector3(INF, INF, INF)
	for c in candidates:
		var cd: Dictionary = c
		var id := String(cd.get("entry", ""))
		var cat := category_of(id)
		if cat == "":
			continue
		var p: Vector3 = cd.get("pos", Vector3.INF)
		if not p.is_finite() or not in_scan_range(from, p, cat):
			continue
		var dv := WorldWrap.wrapped_delta(from, p)
		var key := Vector3(1.0 if is_scanned(id) else 0.0, float(CATEGORY_RANK.get(cat, 9)), Vector2(dv.x, dv.z).length())
		if key < best_key:
			best_key = key
			best = cd
	return best


## Records one scan of `id`. {ok, reason?, id, first, count, bonus: [[item, n]], to_locker: [[item, n]]}. Refused (nothing
## changes) for an unknown entry or during the cooldown.
func record_scan(id: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not has_entry(id):
		return {"ok": false, "reason": "Nothing to scan", "id": id}
	if not can_scan():
		return {"ok": false, "reason": "Scanner recharging", "id": id, "left_ms": scan_cd_ms}
	var first := not scanned.has(id)
	scanned[id] = mini(MAX_SCAN_COUNT, int(scanned.get(id, 0)) + 1)
	scan_cd_ms = SCAN_CD_MS
	rev += 1
	var out := {"ok": true, "id": id, "first": first, "count": int(scanned[id]), "bonus": [], "to_locker": []}
	if first:
		var paid := _pay(FIRST_SCAN_BONUS.get(category_of(id), []), bag, locker)
		out.bonus = paid.items
		out.to_locker = paid.to_locker
	return out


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


## [scanned, total] for a category.
func category_progress(cat: String) -> Array[int]:
	var done := 0
	var all := entries_in(cat)
	for e: Dictionary in all:
		if scanned.has(String(e.id)):
			done += 1
	return [done, all.size()]


func survey_points() -> int:
	var pts := 0
	for id in scanned:
		pts += int(SURVEY_POINTS.get(category_of(String(id)), 0))
	return pts


# --- Planet Loop --------------------------------------------------------------------------------------------------------

## Band index (0..SECTORS-1) along x and z of a surface position, measured from the landing with WorldWrap.wrapped_delta, so
## band 0 is centred on the landing and band SECTORS / 2 is the far side of the planet.
static func sector_of(pos: Vector3) -> Vector2i:
	var d := WorldWrap.wrapped_delta(LANDING, pos)
	var sx := posmod(floori((d.x + SECTOR_M * 0.5) / SECTOR_M), SECTORS)
	var sz := posmod(floori((d.z + SECTOR_M * 0.5) / SECTOR_M), SECTORS)
	return Vector2i(sx, sz)


static func bit_count(mask: int) -> int:
	var n := 0
	for i in SECTORS:
		if mask & (1 << i):
			n += 1
	return n


## The explorer stands at `pos` on the home surface. Returns the events (in order): "sector", "circumnav_complete".
func visit(pos: Vector3) -> Array[String]:
	var ev: Array[String] = []
	var s := sector_of(pos)
	if s == cur_sector:
		return ev
	cur_sector = s
	var nx := sectors_x | (1 << s.x)
	var nz := sectors_z | (1 << s.y)
	if nx != sectors_x or nz != sectors_z:
		sectors_x = nx
		sectors_z = nz
		rev += 1
		ev.append("sector")
	if not circumnav_complete and s == Vector2i.ZERO and (sectors_x == FULL_MASK or sectors_z == FULL_MASK):
		circumnav_complete = true
		rev += 1
		ev.append("circumnav_complete")
	return ev


## First visit of the Antipodal Waystone. True only the first time.
func reach_antipode() -> bool:
	if antipode_reached:
		return false
	antipode_reached = true
	rev += 1
	return true


## The point opposite the landing site on the torus (canonical).
static func antipode_point() -> Vector3:
	return WorldWrap.wrap_pos(LANDING + Vector3(WorldWrap.WIDTH * 0.5, 0.0, WorldWrap.HEIGHT * 0.5))


static var _site_cache: Dictionary = {}


## The Antipodal Waystone site {cx, cz, pos: Vector3 (canonical), yaw} for a world: the clear spot nearest the antipode, searched
## chunk ring by chunk ring around it. A spot keeps the Sprint 5 scatter rules (trail band, ponds, clearings, settlement doorsteps,
## the cave mouth, the gate approach, legacy props / nodes / wildlife anchors), the chunk's 4T feature footprint, and skips chunks
## that carry a Sealed Basalt Monolith, roads or partial floors. Deterministic (cached per seed).
static func waystone_site(fs: FrontierState) -> Dictionary:
	var s := fs.world_seed if fs.world_seed > 0 else FrontierState.DEFAULT_SEED
	if _site_cache.has(s):
		return _site_cache[s]
	var a := antipode_point()
	var ac := FrontierState.world_to_chunk(a)
	var best := {}
	var best_d := INF
	for ring in WAYSTONE_SEARCH_RINGS + 1:
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var wc := WorldWrap.wrap_chunk(ac.x + dx, ac.y + dz)
				var spot := _spot_in_chunk(fs, wc.x, wc.y, s, a)
				if spot.is_empty():
					continue
				var d := WorldWrap.wrapped_distance_xz(a, spot.pos)
				if d < best_d:
					best_d = d
					best = spot
		if not best.is_empty():
			break
	_site_cache[s] = best
	return best


static func _spot_in_chunk(fs: FrontierState, cx: int, cz: int, s: int, a: Vector3) -> Dictionary:
	if not FrontierState.has_frontier_floor(cx, cz):
		return {}
	var spec := fs.generate_chunk_spec(cx, cz)
	if spec.is_empty() or bool(spec.get("is_partial", false)) or bool(spec.get("has_road", false)):
		return {}
	if not SymbiosisS8.monolith_for(spec, s).is_empty():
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
	var feat := FrontierFeatures.feature_for(spec, s)
	if not feat.is_empty():
		avoid.append((feat.rect as Rect2).grow(0.6))
	var n := WAYSTONE_GRID
	var best := {}
	var best_d := INF
	for cell in n * n:
		var p := inner.position + Vector2(inner.size.x * (float(cell % n) + 0.5) / float(n), inner.size.y * (floorf(float(cell) / float(n)) + 0.5) / float(n))
		p = Vector2(snappedf(p.x, 0.1), snappedf(p.y, 0.1))
		if not DestructibleWorldS5._spot_ok(spec, p, WAYSTONE_CLEAR_R, taken, avoid):
			continue
		var d := WorldWrap.wrapped_distance_xz(a, Vector3(p.x, 0.0, p.y))
		if d < best_d:
			best_d = d
			best = {"cx": cx, "cz": cz, "pos": Vector3(p.x, 0.0, p.y),
				"yaw": float(absi(FrontierState._hash_i(cx, cz, s, WAYSTONE_SALT)) % 628) / 100.0}
	return best


## The keep-out shape the waystone's chunk scatter honours ({x, z, r}: DestructibleWorldS5 avoid format).
static func waystone_avoid(site: Dictionary) -> Dictionary:
	var p: Vector3 = site.pos
	return {"x": p.x, "z": p.z, "r": WAYSTONE_CLEAR_R}


# --- SaveV3 block --------------------------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var sc := {}
	var keys: Array = scanned.keys()
	keys.sort()
	for k in keys:
		sc[String(k)] = int(scanned[k])
	return {"version": VERSION, "scanned": sc, "sectors_x": sectors_x, "sectors_z": sectors_z,
		"antipode_reached": antipode_reached, "circumnav_complete": circumnav_complete}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floorf(float(v))


## "" when valid; never changes state.
static func validate_dict(d: Variant) -> String:
	if not (d is Dictionary):
		return "journal_s10: not an object"
	var dd: Dictionary = d
	for k in dd:
		if not (String(k) in SAVE_KEYS):
			return "journal_s10: unknown field %s" % String(k)
	for k in SAVE_KEYS:
		if not dd.has(k):
			return "journal_s10: missing %s" % k
	if not _whole(dd.version) or int(dd.version) != VERSION:
		return "journal_s10: bad version"
	if not (dd.scanned is Dictionary):
		return "journal_s10: bad scanned"
	for k in dd.scanned:
		var v: Variant = dd.scanned[k]
		if not (k is String) or not has_entry(String(k)):
			return "journal_s10: unknown entry %s" % str(k)
		if not _whole(v) or int(v) < 1 or int(v) > MAX_SCAN_COUNT:
			return "journal_s10: bad scan count %s" % str(k)
	for k in ["sectors_x", "sectors_z"]:
		if not _whole(dd[k]) or int(dd[k]) < 0 or int(dd[k]) > FULL_MASK:
			return "journal_s10: bad %s" % k
	for k in ["antipode_reached", "circumnav_complete"]:
		if not (dd[k] is bool):
			return "journal_s10: bad %s" % k
	if bool(dd.circumnav_complete) and int(dd.sectors_x) != FULL_MASK and int(dd.sectors_z) != FULL_MASK:
		return "journal_s10: circumnavigation without a full loop of sectors"
	return ""


## Loads a block that passed validate_dict.
func load_dict(d: Dictionary) -> void:
	scanned.clear()
	for k in d.scanned:
		scanned[String(k)] = int(d.scanned[k])
	sectors_x = int(d.sectors_x)
	sectors_z = int(d.sectors_z)
	antipode_reached = bool(d.antipode_reached)
	circumnav_complete = bool(d.circumnav_complete)
	scan_cd_ms = 0
	cur_sector = Vector2i(-1, -1)
	rev += 1


func debug() -> Dictionary:
	var prog := {}
	for c: String in CATEGORIES:
		prog[c] = category_progress(c)
	return {"scanned": scanned.duplicate(), "progress": prog, "points": survey_points(), "sectors_x": sectors_x, "sectors_z": sectors_z,
		"sector": [cur_sector.x, cur_sector.y], "antipode_reached": antipode_reached, "circumnav_complete": circumnav_complete,
		"scan_cd_ms": scan_cd_ms}
