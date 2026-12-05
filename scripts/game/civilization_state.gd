class_name CivilizationState
extends RefCounted
## Phase 4O factions, reputation, settlement discovery and NPC routines (no nodes).
## SaveV3 optional block "civilization_4o" (strict: all or nothing).
##   Reputation is an int per faction in -100..100. Tiers (data "tiers"):
##   Hostile (<= -50) / Distrusted / Neutral / Friendly (>= 20) / Allied (>= 60).
##   NPC routines are a pure function of the planet clock (day fraction), the weather
##   and the settlement alert, so they never need saving and never drift on reload.

const SAVE_KEYS := ["version", "rep", "settlements", "met", "kills"]
const TIER_IDS := ["hostile", "distrusted", "neutral", "friendly", "allied"]
const TIER_NAMES := {"hostile": "Hostile", "distrusted": "Distrusted", "neutral": "Neutral", "friendly": "Friendly", "allied": "Allied"}

var cdb: CivDB
var rep: Dictionary = {}            # faction -> int
var settlements: Dictionary = {}    # settlement id -> true (discovered)
var met: Dictionary = {}            # npc id -> true (talked to at least once)
var kills: Dictionary = {}          # enemy kind -> int (quest + codex counters)
## Runtime only: settlement id -> alert ms left (raid nearby / hostile explorer).
var alert_ms: Dictionary = {}


func _init(p_cdb: CivDB = null) -> void:
	cdb = p_cdb if p_cdb != null else CivDB.load_default()
	reset()


func reset() -> void:
	rep.clear()
	for fid in cdb.factions():
		rep[fid] = int(cdb.faction(fid).get("start_rep", 0))
	settlements.clear()
	met.clear()
	kills.clear()
	alert_ms.clear()


# --- Reputation ---------------------------------------------------------------

func reputation(fid: String) -> int:
	return int(rep.get(fid, 0))


func tier(fid: String) -> String:
	var r := reputation(fid)
	var out := "hostile"
	for row in cdb.data.get("tiers", []):
		if r >= int(row[0]):
			out = String(row[1])
	return out


func tier_name(fid: String) -> String:
	return String(TIER_NAMES.get(tier(fid), "Neutral"))


func tier_at_least(fid: String, min_tier: Variant) -> bool:
	if min_tier == null or String(min_tier) == "":
		return true
	return TIER_IDS.find(tier(fid)) >= TIER_IDS.find(String(min_tier))


## Buy/sell price factors for the explorer's standing with a faction.
func price_factors(fid: String) -> Vector2:
	var t := tier(fid)
	for row in cdb.data.get("tiers", []):
		if String(row[1]) == t:
			return Vector2(float(row[2]), float(row[3]))
	return Vector2.ONE


func can_trade(fid: String) -> bool:
	return tier(fid) != "hostile"


## Adds reputation (clamped to -100..100). Returns the applied change.
func add_rep(fid: String, delta: int) -> int:
	if not rep.has(fid) or delta == 0:
		return 0
	var before := reputation(fid)
	rep[fid] = clampi(before + delta, -100, 100)
	return reputation(fid) - before


## Defeating an enemy: count it; fighting a faction's people costs standing with it
## and earns a little with that faction's rivals.
func on_enemy_defeated(kind: String) -> Dictionary:
	kills[kind] = int(kills.get(kind, 0)) + 1
	var e := cdb.enemy(kind)
	var fac = e.get("faction")
	var changes := {}
	if fac != null and String(fac) != "":
		changes[String(fac)] = add_rep(String(fac), -2)
		for rv in cdb.faction(String(fac)).get("rivals", []):
			changes[String(rv)] = add_rep(String(rv), 1)
	return changes


# --- Settlements ----------------------------------------------------------------

func discover(sid: String) -> bool:
	if sid == "" or settlements.has(sid) or cdb.settlement(sid).is_empty():
		return false
	settlements[sid] = true
	return true


func is_discovered(sid: String) -> bool:
	return settlements.has(sid)


func meet(nid: String) -> bool:
	if met.has(nid) or cdb.npc(nid).is_empty():
		return false
	met[nid] = true
	return true


func raise_alert(sid: String, ms: int) -> void:
	alert_ms[sid] = maxi(int(alert_ms.get(sid, 0)), ms)


func tick_ms(dt_ms: int) -> void:
	for sid in alert_ms.keys():
		alert_ms[sid] = int(alert_ms[sid]) - dt_ms
		if int(alert_ms[sid]) <= 0:
			alert_ms.erase(sid)


# --- NPC routine (pure) -----------------------------------------------------------

## Routine for an NPC at a day fraction. Returns {state, spot} where state is one of
## IDLE / WORK / TRADE / TALK / REST / SHELTER / ALERT / DEFEND and spot is a key of
## npc.spots. (WALK and RETURN are the scene's moving states between spots.)
static func routine(npc: Dictionary, day_frac: float, raining: bool, alert: bool) -> Dictionary:
	if alert:
		var fighter := ["guard", "scout", "miner", "smith"].has(String(npc.get("role", "")))
		return {"state": "DEFEND" if fighter else "ALERT", "spot": "work" if fighter else "home"}
	var cur: Array = ["IDLE", "social"]
	for row in npc.get("schedule", []):
		if day_frac >= float(row[0]):
			cur = [String(row[1]), String(row[2])]
	if raining and cur[0] != "REST" and cur[0] != "TRADE":
		return {"state": "SHELTER", "spot": "home"}
	return {"state": cur[0], "spot": cur[1]}


static func spot_position(npc: Dictionary, spot: String) -> Vector3:
	var p: Array = (npc.get("spots", {}) as Dictionary).get(spot, [0.0, 0.0])
	return Vector3(float(p[0]), 0.0, float(p[1]))


# --- Save -------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var r := {}
	for fid in cdb.factions():
		r[fid] = reputation(fid)
	var s: Array = settlements.keys()
	s.sort()
	var m: Array = met.keys()
	m.sort()
	var k := {}
	for kind in kills:
		k[kind] = int(kills[kind])
	return {"version": 1, "rep": r, "settlements": s, "met": m, "kills": k}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(int(v)) == float(v)


func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var d: Dictionary = data
	for key in d:
		if not SAVE_KEYS.has(key):
			return false
	for key in SAVE_KEYS:
		if not d.has(key):
			return false
	if not _whole(d.version) or int(d.version) != 1:
		return false
	if not d.rep is Dictionary or not d.settlements is Array or not d.met is Array or not d.kills is Dictionary:
		return false
	var r := {}
	for fid in cdb.factions():
		if not (d.rep as Dictionary).has(fid) or not _whole(d.rep[fid]):
			return false
		var v := int(d.rep[fid])
		if v < -100 or v > 100:
			return false
		r[fid] = v
	if (d.rep as Dictionary).size() != r.size():
		return false
	var s := {}
	for sid in d.settlements:
		if not sid is String or cdb.settlement(sid).is_empty() or s.has(sid):
			return false
		s[sid] = true
	var m := {}
	for nid in d.met:
		if not nid is String or cdb.npc(nid).is_empty() or m.has(nid):
			return false
		m[nid] = true
	var k := {}
	for kind in d.kills:
		if not kind is String or cdb.enemy(kind).is_empty() or not _whole(d.kills[kind]) or int(d.kills[kind]) < 0:
			return false
		k[kind] = int(d.kills[kind])
	rep = r
	settlements = s
	met = m
	kills = k
	alert_ms.clear()
	return true
