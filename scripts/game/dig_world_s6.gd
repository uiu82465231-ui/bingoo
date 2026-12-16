class_name DigWorldS6
extends RefCounted
## Sprint 6 ground digging rules (no nodes). Soft overworld ground is dug on a 1.5 m grid of canonical cells (WorldWrap): the 1st and
## 2nd dig of a cell carve a deeper pit and pay one buried find each (Basalt Core, Crystal Fragment, Cyan Ore, Bio Filament or a wild
## Sprint 3 seed, or nothing); the 3rd dig breaches the cavern roof and opens a wooden mine shaft there. E at an open shaft descends to
## the real underground L-1; the shaft used is remembered (`return_key`) so the L-1 return ladder brings the explorer back to it.
## Optional strict SaveV3 block "dig_s6": {version, digs, return_key, pits: [{key, pos: [x, z], depth, opened}]} (older saves: none).

const VERSION := 1
const SAVE_KEY := "dig_s6"
const CELL_M := 1.5
const OPEN_DEPTH := 3
const MAX_PITS := 4000
const RETURN_LAYER := "underground_l1"
## Buried finds: [item ("" = nothing), weight]; weights sum to 1000.
const LOOT := [["basalt_core", 330], ["crystal_fragment", 190], ["ore_cyan", 150], ["bio_filament", 90],
	["seed_glowroot", 70], ["seed_starleaf", 50], ["seed_sungrain", 40], ["", 80]]
## Keep-out rectangles (landing ship hull, deck and ramp apron).
const NO_DIG_RECTS := [Rect2(-4.6, 11.8, 9.2, 7.2)]

var pits: Dictionary = {}     # key -> {"x": float, "z": float, "depth": int}
var digs := 0                 # digs ever (varies the loot roll; saved)
var return_key := ""          # the shaft the explorer went down ("" = none)
var rev := 0


# --- cells ---------------------------------------------------------------------------------------------------------

## Cells tile the wrap rectangle exactly (2064 / 1.5 = 1376), counted from its min corner, so a cell never straddles the seam.
static func cell_of(x: float, z: float) -> Vector2i:
	var p := WorldWrap.wrap_xz(Vector2(x, z))
	var cols := roundi(WorldWrap.WIDTH / CELL_M)
	var rows := roundi(WorldWrap.HEIGHT / CELL_M)
	return Vector2i(clampi(floori((p.x - WorldWrap.MIN_X) / CELL_M), 0, cols - 1), clampi(floori((p.y - WorldWrap.MIN_Z) / CELL_M), 0, rows - 1))


static func cell_key(x: float, z: float) -> String:
	var c := cell_of(x, z)
	return "%d:%d" % [c.x, c.y]


## Canonical centre of the cell `x, z` falls in (always inside the wrap rectangle).
static func cell_center(x: float, z: float) -> Vector2:
	var c := cell_of(x, z)
	return Vector2(WorldWrap.MIN_X + (float(c.x) + 0.5) * CELL_M, WorldWrap.MIN_Z + (float(c.y) + 0.5) * CELL_M)


static func in_no_dig_rect(x: float, z: float) -> bool:
	for r in NO_DIG_RECTS:
		if (r as Rect2).has_point(Vector2(x, z)):
			return true
	return false


## The first reason digging is refused from a context the scene fills, or "". Keys (all bool): home, underground, ship, vehicle,
## swimming, water, busy, structure, no_floor; plus x / z for the hull keep-out.
static func block_reason(ctx: Dictionary) -> String:
	if not bool(ctx.get("home", false)):
		return "You can only dig on the home planet"
	if bool(ctx.get("underground", false)):
		return "The cave floor here is solid rock"
	if bool(ctx.get("ship", false)) or in_no_dig_rect(float(ctx.get("x", 0.0)), float(ctx.get("z", 0.0))):
		return "Not on the ship's hull or deck"
	if bool(ctx.get("vehicle", false)):
		return "Get out of the rover to dig"
	if bool(ctx.get("swimming", false)) or bool(ctx.get("water", false)):
		return "Too wet to dig here"
	if bool(ctx.get("busy", false)):
		return "Finish what you are doing first"
	if bool(ctx.get("structure", false)):
		return "Too close to a building or a point you use"
	if bool(ctx.get("no_floor", false)):
		return "No soft ground here"
	return ""


# --- queries -------------------------------------------------------------------------------------------------------

func depth_at(key: String) -> int:
	return int((pits.get(key, {}) as Dictionary).get("depth", 0))


func is_open(key: String) -> bool:
	return depth_at(key) >= OPEN_DEPTH


## Canonical ground position of a pit / shaft (y = 0), or Vector3.INF when there is none.
func pit_pos(key: String) -> Vector3:
	if not pits.has(key):
		return Vector3.INF
	var e: Dictionary = pits[key]
	return Vector3(float(e.x), 0.0, float(e.z))


func open_keys() -> Array[String]:
	var out: Array[String] = []
	for k in pits:
		if is_open(String(k)):
			out.append(String(k))
	out.sort()
	return out


## 0..999 deterministic roll for the n-th dig of a cell.
static func loot_roll(key: String, depth: int, n: int) -> int:
	return absi(("%s|%d|%d|s6dig" % [key, depth, n]).hash()) % 1000


static func loot_for(roll: int) -> String:
	var acc := 0
	for e in LOOT:
		acc += int((e as Array)[1])
		if roll < acc:
			return String((e as Array)[0])
	return ""


# --- actions -------------------------------------------------------------------------------------------------------

## One dig at canonical ground point (x, z). {ok, reason, key, depth, opened, item, gave {item: n}, to_locker {item: n}, pos: Vector3}.
func dig(x: float, z: float, bag: Inventory, locker: Inventory) -> Dictionary:
	var key := cell_key(x, z)
	if is_open(key):
		return {"ok": false, "reason": "The mine shaft here is already open: [E] to climb down", "key": key}
	if not pits.has(key) and pits.size() >= MAX_PITS:
		return {"ok": false, "reason": "Too many pits: fill some in first", "key": key}
	if not pits.has(key):
		var c := cell_center(x, z)
		pits[key] = {"x": c.x, "z": c.y, "depth": 0}
	var e: Dictionary = pits[key]
	e["depth"] = int(e.depth) + 1
	digs += 1
	var depth := int(e.depth)
	var item := loot_for(loot_roll(key, depth, digs))
	var gave := {}
	var to_locker := {}
	if item != "":
		var left := bag.add(item, 1) if bag != null else 1
		if left == 0:
			gave[item] = 1
		else:
			if locker != null:
				locker.add(item, left)
			to_locker[item] = left
	rev += 1
	return {"ok": true, "reason": "", "key": key, "depth": depth, "opened": depth >= OPEN_DEPTH, "item": item, "gave": gave,
		"to_locker": to_locker, "pos": pit_pos(key)}


## Going down an open shaft: remember it for the return ladder.
func go_down(key: String) -> bool:
	if not is_open(key):
		return false
	return_key = key
	rev += 1
	return true


## Climbing back up: the shaft position to arrive at (canonical, y = 0) and the memory is cleared. INF when none.
func come_up() -> Vector3:
	var p := pit_pos(return_key)
	return_key = ""
	rev += 1
	return p


# --- save ----------------------------------------------------------------------------------------------------------

func is_default() -> bool:
	return pits.is_empty() and digs == 0 and return_key == ""


func to_dict() -> Dictionary:
	var rows: Array = []
	var keys := pits.keys()
	keys.sort()
	for k in keys:
		var e: Dictionary = pits[k]
		rows.append({"key": String(k), "pos": [float(e.x), float(e.z)], "depth": int(e.depth), "opened": int(e.depth) >= OPEN_DEPTH})
	return {"version": VERSION, "digs": digs, "return_key": return_key, "pits": rows}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floorf(float(v))


static func _num(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))


## "" when valid; never changes state.
static func validate_dict(d: Variant) -> String:
	if not (d is Dictionary):
		return "dig_s6: not an object"
	var dd: Dictionary = d
	for k in dd:
		if not (String(k) in ["version", "digs", "return_key", "pits"]):
			return "dig_s6: unknown field %s" % String(k)
	if not dd.has("version") or not _whole(dd.version) or int(dd.version) != VERSION:
		return "dig_s6: bad version"
	if not dd.has("digs") or not _whole(dd.digs) or int(dd.digs) < 0:
		return "dig_s6: bad digs"
	if not dd.has("return_key") or not (dd.return_key is String):
		return "dig_s6: bad return_key"
	if not dd.has("pits") or not (dd.pits is Array) or (dd.pits as Array).size() > MAX_PITS:
		return "dig_s6: bad pits"
	var seen := {}
	var opened := {}
	for row in dd.pits:
		if not (row is Dictionary):
			return "dig_s6: bad pit row"
		var r: Dictionary = row
		if r.size() != 4 or not r.has("key") or not r.has("pos") or not r.has("depth") or not r.has("opened"):
			return "dig_s6: bad pit fields"
		if not (r.key is String) or not (r.pos is Array) or (r.pos as Array).size() != 2 or not _num(r.pos[0]) or not _num(r.pos[1]):
			return "dig_s6: bad pit key / pos"
		var x := float(r.pos[0])
		var z := float(r.pos[1])
		if not WorldWrap.rect().has_point(Vector2(x, z)) or cell_key(x, z) != String(r.key):
			return "dig_s6: pit %s is not at its canonical cell" % String(r.key)
		if not _whole(r.depth) or int(r.depth) < 1 or int(r.depth) > OPEN_DEPTH:
			return "dig_s6: bad depth at %s" % String(r.key)
		if not (r.opened is bool) or bool(r.opened) != (int(r.depth) >= OPEN_DEPTH):
			return "dig_s6: bad opened flag at %s" % String(r.key)
		if seen.has(String(r.key)):
			return "dig_s6: duplicate pit %s" % String(r.key)
		seen[String(r.key)] = true
		if bool(r.opened):
			opened[String(r.key)] = true
	if String(dd.return_key) != "" and not opened.has(String(dd.return_key)):
		return "dig_s6: return_key is not an open shaft"
	return ""


## Loads a block that passed validate_dict.
func load_dict(d: Dictionary) -> void:
	pits.clear()
	digs = int(d.digs)
	return_key = String(d.return_key)
	for row in d.pits:
		var r: Dictionary = row
		pits[String(r.key)] = {"x": float(r.pos[0]), "z": float(r.pos[1]), "depth": int(r.depth)}
	rev += 1
