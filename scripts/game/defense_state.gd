class_name DefenseState
extends RefCounted
## Phase 4O base defense, raids and Ashen patrols (no nodes).
## SaveV3 optional block "defense_4o" (strict: all or nothing).
##
## Defense buildings are outpost modules (placed, paid and dismantled through Build Mode, saved
## in the outpost block); this state keeps what the outpost does not: structure HP, turret ammo,
## the depot's ammo store, turret target filters, the raid and patrol respawn timers.
##
## Raid lifecycle (civilization_4o.json "raids"):
##   IDLE -> WARNING (warning_ms + Sensor Mast bonus) -> APPROACH (raiders walk in) ->
##   ASSAULT (until every raider is down = won, or assault_max_ms = lost) -> RETREAT ->
##   RECOVERY (no new raid; Repair Stations heal) -> COMPLETED -> IDLE.
## A raid is scheduled once the base has a target (any surface outpost structure) and either
## "Ashen Threat" is active with a turret built, or the Archive quest is claimed and the Ashen
## Syndicate is Distrusted or worse; raids are at least min_interval_ms of game time apart.
## Raiders are saved as kinds + HP, so a reload mid-raid restores the same raid.

const SAVE_KEYS := ["version", "hp", "ammo", "filters", "raid", "history", "patrols", "cooldown_ms", "rng"]
const RAID_KEYS := ["phase", "ms", "wave", "raiders", "anchor", "number", "result"]
const PHASES := ["IDLE", "WARNING", "APPROACH", "ASSAULT", "RETREAT", "RECOVERY", "COMPLETED"]
const ACTIVE_PHASES := ["WARNING", "APPROACH", "ASSAULT"]
const FILTERS := ["hostile", "all"]
const GATE_STATES := ["closed", "open"]
## Ashen patrol squads in the Frontier (fight targets for the Ashen bounty quests).
const PATROLS := {
	"burnt_road": {"pos": [62.0, 6.0], "kinds": ["ashen_scout", "ashen_scout"], "respawn_ms": 300000},
	"slag_ridge": {"pos": [96.0, -10.0], "kinds": ["ashen_marksman", "ashen_scout"], "respawn_ms": 300000},
	"ash_wallow": {"pos": [58.0, 30.0], "kinds": ["ashen_heavy", "ashen_scout"], "respawn_ms": 420000},
}

var cdb: CivDB
var outpost: OutpostState
var _const_ref: WeakRef          # Phase 4Q: weak ref to ConstructionState for Raid damage/repair
var hp: Dictionary = {}        # outpost sid -> int (defense modules only)
var ammo: Dictionary = {}      # sid -> int shots (turrets) / packs (ammo depot)
var filters: Dictionary = {}   # turret sid -> "hostile" | "all"
var raid: Dictionary = {}
var history: Array = []        # [{number, result}] newest last (max 10)
var patrols: Dictionary = {}   # patrol id -> {alive: Array[bool], respawn_ms: int}
var cooldown_ms := 0           # game ms until another raid may start
var rng := 4049
var _events: Array = []


func _init(p_outpost: OutpostState = null, p_cdb: CivDB = null) -> void:
	cdb = p_cdb if p_cdb != null else CivDB.load_default()
	outpost = p_outpost
	reset()


func bind_construction(c: ConstructionState) -> void:
	_const_ref = weakref(c) if c != null else null


func _construction() -> ConstructionState:
	return _const_ref.get_ref() as ConstructionState if _const_ref != null else null


func reset() -> void:
	hp.clear()
	ammo.clear()
	filters.clear()
	raid = _idle_raid()
	history.clear()
	patrols.clear()
	for pid in PATROLS:
		patrols[pid] = _fresh_patrol(pid)
	cooldown_ms = 0
	rng = 4049
	_events.clear()


static func _idle_raid() -> Dictionary:
	return {"phase": "IDLE", "ms": 0, "wave": 0, "raiders": [], "anchor": [0.0, 0.0], "number": 0, "result": ""}


static func _fresh_patrol(pid: String) -> Dictionary:
	var alive: Array = []
	for _k in (PATROLS[pid].kinds as Array):
		alive.append(true)
	return {"alive": alive, "respawn_ms": 0}


func take_events() -> Array:
	var out := _events.duplicate()
	_events.clear()
	return out


func rdef() -> Dictionary:
	return cdb.raids()


func ddef(mid: String) -> Dictionary:
	return cdb.defense(mid)


static func is_defense(mid: String) -> bool:
	return mid.begins_with("defense_")


# --- Structures ----------------------------------------------------------------

func defense_sids() -> Array:
	var out: Array = []
	if outpost == null:
		return out
	for sid in outpost.structures:
		var s: Dictionary = outpost.structures[sid]
		if is_defense(String(s.module_id)) and String(s.get("layer_id", "surface")) == "surface":
			out.append(String(sid))
	out.sort()
	return out


func count_built(mid: String) -> int:
	var n := 0
	for sid in defense_sids():
		if String(outpost.structures[sid].module_id) == mid:
			n += 1
	return n


func structure(sid: String) -> Dictionary:
	return outpost.structures.get(sid, {}) if outpost != null else {}


func max_hp(sid: String) -> int:
	return int(ddef(String(structure(sid).get("module_id", ""))).get("hp", 1))


## Adds HP/ammo records for new defense modules and drops records of dismantled ones.
func sync_structures() -> void:
	var live := {}
	for sid in defense_sids():
		live[sid] = true
		var mid := String(structure(sid).module_id)
		if not hp.has(sid):
			hp[sid] = max_hp(sid)
		var d := ddef(mid)
		if String(d.get("role")) == "turret" and not ammo.has(sid):
			ammo[sid] = int(d.get("ammo_per_pack", 10))     # one pack loaded on build
		if String(d.get("role")) == "turret" and not filters.has(sid):
			filters[sid] = "hostile"
		if String(d.get("role")) == "gate" and not filters.has(sid):
			filters[sid] = "closed"                     # Barricade Gate state rides in filters
		if String(d.get("role")) == "ammo" and not ammo.has(sid):
			ammo[sid] = 0
	for dict in [hp, ammo, filters]:
		for sid in (dict as Dictionary).keys():
			if not live.has(sid):
				(dict as Dictionary).erase(sid)


func is_broken(sid: String) -> bool:
	return int(hp.get(sid, 0)) <= 0


## Damage to a defense structure (absorbed by Shield Pylons in range). Returns dealt.
func damage_structure(sid: String, amount: int) -> int:
	if not hp.has(sid) or amount <= 0 or is_broken(sid):
		return 0
	var pos := _pos(sid)
	var dealt := amount
	for pid in defense_sids():
		if pid == sid:
			continue
		var d := ddef(String(structure(pid).module_id))
		if String(d.get("role")) == "shield" and not is_broken(pid) and is_powered(pid) and pos.distance_to(_pos(pid)) <= float(d.get("radius", 4.0)):
			dealt = maxi(1, int(floor(float(amount) * (1.0 - float(d.get("absorb", 0.5))))))
			break
	hp[sid] = maxi(0, int(hp[sid]) - dealt)
	if int(hp[sid]) == 0:
		_events.append({"kind": "broken", "sid": sid})
	return dealt


## Phase 4Q: Raids can also damage Phase 4P structural walls/pillars (shielded by nearby Shield Generators).
func damage_construction(sid: String, amount: int) -> int:
	var cs := _construction()
	if cs == null or amount <= 0 or not cs.hp.has(sid):
		return 0
	var pos := _pos(sid)
	var dealt := amount
	for pid in defense_sids():
		var d := ddef(String(structure(pid).module_id))
		if String(d.get("role")) == "shield" and not is_broken(pid) and is_powered(pid) and pos.distance_to(_pos(pid)) <= float(d.get("radius", 4.0)):
			dealt = maxi(1, int(floor(float(amount) * (1.0 - float(d.get("absorb", 0.5))))))
			break
	var actual := cs.damage_structure(sid, dealt)
	if actual > 0:
		_events.append({"kind": "construction_damaged", "sid": sid, "dealt": actual})
	return actual


## E with a Repair Kit: +40 HP (one kit).
func repair_with_kit(sid: String, bag: Inventory) -> Dictionary:
	if not hp.has(sid):
		return {"ok": false, "reason": "Nothing to repair"}
	if int(hp[sid]) >= max_hp(sid):
		return {"ok": false, "reason": "Already at full strength"}
	if bag == null or bag.count("repair_kit") <= 0:
		return {"ok": false, "reason": "Needs a Repair Kit"}
	bag.remove({"repair_kit": 1})
	hp[sid] = mini(max_hp(sid), int(hp[sid]) + 40)
	return {"ok": true, "hp": int(hp[sid])}


func _pos(sid: String) -> Vector2:
	var s := structure(sid)
	if s.is_empty():
		return Vector2.ZERO
	var p: Vector3 = s.position
	return Vector2(p.x, p.z)


## Powered = a charged Power Unit covers it (power_w 0 buildings never need power).
func is_powered(sid: String) -> bool:
	var d := ddef(String(structure(sid).get("module_id", "")))
	if int(d.get("power_w", 0)) <= 0:
		return true
	return _power_unit_for(sid) != ""


func _power_unit_for(sid: String) -> String:
	if outpost == null:
		return ""
	var pos := _pos(sid)
	var ids: Array = outpost.structures.keys()
	ids.sort()
	for pid in ids:
		var pu: Dictionary = outpost.structures[pid]
		if String(pu.module_id) != "power_unit" or String(pu.get("layer_id", "surface")) != "surface":
			continue
		if int(pu.get("power_ms", 0)) <= 0:
			continue
		var rad := float(outpost.module_def("power_unit").get("radius_m", 7.5))
		if pos.distance_to(Vector2((pu.position as Vector3).x, (pu.position as Vector3).z)) <= rad + 0.01:
			return String(pid)
	return ""


# --- Turrets -----------------------------------------------------------------------

func ammo_of(sid: String) -> int:
	return int(ammo.get(sid, 0))


func max_ammo(sid: String) -> int:
	return int(ddef(String(structure(sid).get("module_id", ""))).get("max_ammo", 0))


## E with Turret Ammo Packs: loads whole packs up to max ammo. Depots take packs up to capacity.
func load_ammo(sid: String, bag: Inventory) -> Dictionary:
	var d := ddef(String(structure(sid).get("module_id", "")))
	var role := String(d.get("role", ""))
	if role != "turret" and role != "ammo":
		return {"ok": false, "reason": "Takes no ammo"}
	var have := bag.count("turret_ammo") if bag != null else 0
	if have <= 0:
		return {"ok": false, "reason": "Needs Turret Ammo Packs"}
	var packs := 0
	if role == "turret":
		var per := int(d.get("ammo_per_pack", 10))
		packs = mini(have, (max_ammo(sid) - ammo_of(sid)) / per)
		if packs <= 0:
			return {"ok": false, "reason": "Magazine full"}
		ammo[sid] = ammo_of(sid) + packs * per
	else:
		packs = mini(have, int(d.get("capacity", 60)) - ammo_of(sid))
		if packs <= 0:
			return {"ok": false, "reason": "Depot full"}
		ammo[sid] = ammo_of(sid) + packs
	bag.remove({"turret_ammo": packs})
	return {"ok": true, "packs": packs, "ammo": ammo_of(sid)}


## Barricade Gate: E opens / closes it (closed = solid, open = walk through).
func gate_open(sid: String) -> bool:
	return String(filters.get(sid, "")) == "open"


func toggle_gate(sid: String) -> bool:
	if not filters.has(sid) or not GATE_STATES.has(String(filters[sid])):
		return false
	filters[sid] = "closed" if gate_open(sid) else "open"
	return true


func cycle_filter(sid: String) -> String:
	if not filters.has(sid) or GATE_STATES.has(String(filters[sid])):
		return ""
	filters[sid] = FILTERS[(FILTERS.find(String(filters[sid])) + 1) % FILTERS.size()]
	return String(filters[sid])


## A turret may shoot an enemy of this faction ("" = ancient machines / no faction).
func turret_targets(sid: String, faction: String) -> bool:
	var f := String(filters.get(sid, "hostile"))
	if f == "all":
		return true
	if faction == "" or faction == "ashen":
		return true
	return false


## Why a turret cannot fire right now ("" = ready).
func turret_block(sid: String) -> String:
	if not hp.has(sid):
		return "missing"
	if is_broken(sid):
		return "broken"
	if not is_powered(sid):
		return "no power"
	if ammo_of(sid) <= 0:
		return "no ammo"
	return ""


## One shot: spends ammo; an Ammo Depot in range refills the magazine by a pack first.
func fire(sid: String) -> bool:
	if turret_block(sid) != "":
		_feed_from_depot(sid)
		if turret_block(sid) != "":
			return false
	ammo[sid] = ammo_of(sid) - 1
	if ammo_of(sid) <= 0:
		_feed_from_depot(sid)
	return true


func _feed_from_depot(sid: String) -> void:
	if not hp.has(sid) or is_broken(sid) or ammo_of(sid) > 0:
		return
	var per := int(ddef(String(structure(sid).module_id)).get("ammo_per_pack", 10))
	for did in defense_sids():
		var d := ddef(String(structure(did).module_id))
		if String(d.get("role")) != "ammo" or is_broken(did) or ammo_of(did) <= 0:
			continue
		if _pos(sid).distance_to(_pos(did)) <= float(d.get("feed_radius", 8.0)):
			ammo[did] = ammo_of(did) - 1
			ammo[sid] = mini(max_ammo(sid), ammo_of(sid) + per)
			return


# --- Raids -------------------------------------------------------------------------------

func phase() -> String:
	return String(raid.phase)


func raid_active() -> bool:
	return phase() in ["WARNING", "APPROACH", "ASSAULT"]


## The point raiders march on: Rally Beacon if built, else the centroid of surface structures.
func base_anchor() -> Variant:
	if outpost == null:
		return null
	var pts: Array[Vector2] = []
	for sid in outpost.structures:
		var s: Dictionary = outpost.structures[sid]
		if String(s.get("layer_id", "surface")) != "surface":
			continue
		if String(s.module_id) == "defense_beacon" and not is_broken(String(sid)):
			return Vector2((s.position as Vector3).x, (s.position as Vector3).z)
		pts.append(Vector2((s.position as Vector3).x, (s.position as Vector3).z))
	if pts.is_empty():
		return null
	var c := Vector2.ZERO
	for p in pts:
		c += p
	return c / float(pts.size())


func warning_ms() -> int:
	var bonus := 0
	for sid in defense_sids():
		var d := ddef(String(structure(sid).module_id))
		if String(d.get("role")) == "sensor" and not is_broken(sid) and is_powered(sid):
			bonus = maxi(bonus, int(d.get("warning_bonus_ms", 0)))
	return int(rdef().get("warning_ms", 30000)) + bonus


## Should a raid be scheduled now? gs = GameState1B (quests, civ).
## Ashen patrols roam only once the explorer has found the Ashen Trading Outpost (main
## step 3): a fresh explorer near the Frontier gate meets wildlife, not raiders.
static func patrols_active(gs) -> bool:
	return gs != null and gs.get("civ") != null and gs.civ.is_discovered("ashen_outpost")


func raid_due(gs) -> bool:
	if phase() != "IDLE" or cooldown_ms > 0 or base_anchor() == null:
		return false
	if gs == null or gs.get("quests") == null:
		return false
	var q: QuestState = gs.quests
	if q.is_active("main_11_ashen_threat") and count_built("defense_turret") + count_built("defense_heavy_turret") > 0:
		return true
	var after := String(rdef().get("first_raid_after_quest", ""))
	if after != "" and q.is_claimed(after) and gs.get("civ") != null:
		return CivilizationState.TIER_IDS.find(gs.civ.tier("ashen")) <= CivilizationState.TIER_IDS.find("distrusted")
	return false


## Starts the WARNING phase (also used by the debug/test hook). Returns false when not possible.
func start_raid() -> bool:
	if raid_active() or phase() == "RETREAT" or phase() == "RECOVERY":
		return false
	var a: Variant = base_anchor()
	if a == null:
		return false
	var waves: Array = rdef().get("waves", [])
	var number := int(raid.get("number", 0)) + 1
	var wave := mini(waves.size() - 1, maxi(0, history.size()))
	var raiders: Array = []
	var kinds: Dictionary = waves[wave] if not waves.is_empty() else {}
	var names: Array = kinds.keys()
	names.sort()
	for k in names:
		for _n in int(kinds[k]):
			raiders.append({"kind": String(k), "hp": int(cdb.enemy(String(k)).get("hp", 5)), "lane": raiders.size() % 3})
	raid = {"phase": "WARNING", "ms": warning_ms(), "wave": wave, "raiders": raiders,
		"anchor": [snappedf((a as Vector2).x, 0.01), snappedf((a as Vector2).y, 0.01)], "number": number, "result": ""}
	_events.append({"kind": "warning", "number": number, "ms": int(raid.ms)})
	return true


## The raider rows are exactly wave `wave` of the raid data (kind -> count), as start_raid() made them.
func _wave_matches(rows: Array, wave: int) -> bool:
	var waves: Array = rdef().get("waves", [])
	if wave < 0 or wave >= waves.size():
		return false
	var want: Dictionary = waves[wave]
	var got := {}
	for row in rows:
		got[String(row.kind)] = int(got.get(String(row.kind), 0)) + 1
	if got.size() != want.size():
		return false
	for k in want:
		if int(got.get(String(k), 0)) != int(want[k]):
			return false
	return true


func raiders_alive() -> int:
	var n := 0
	for r in raid.get("raiders", []):
		if int(r.hp) > 0:
			n += 1
	return n


func anchor() -> Vector2:
	var a: Array = raid.get("anchor", [0.0, 0.0])
	return Vector2(float(a[0]), float(a[1]))


## Spawn point of raider i (lanes from the data's spawn offsets around the anchor).
func spawn_point(i: int) -> Vector2:
	var offs: Array = rdef().get("spawn_offsets", [[14.0, 0.0]])
	var lane := int((raid.raiders as Array)[i].get("lane", i)) % offs.size()
	var o: Array = offs[lane]
	return anchor() + Vector2(float(o[0]), float(o[1])) + Vector2(float(i % 2) * 1.4, float(i / 2) * 0.9)


## Raider i took damage (scene side); records its HP so a reload keeps it.
func set_raider_hp(i: int, v: int) -> void:
	var rs: Array = raid.get("raiders", [])
	if i >= 0 and i < rs.size():
		rs[i].hp = clampi(v, 0, int(cdb.enemy(String(rs[i].kind)).get("hp", 5)))


func _set_phase(p: String, ms: int) -> void:
	raid.phase = p
	raid.ms = ms
	_events.append({"kind": "phase", "phase": p, "number": int(raid.number)})


func _end_assault(won: bool, gs = null) -> void:
	raid.result = "won" if won else "lost"
	history.append({"number": int(raid.number), "result": String(raid.result)})
	while history.size() > 10:
		history.pop_front()
	_events.append({"kind": "raid_won" if won else "raid_lost", "number": int(raid.number)})
	if gs != null and gs.get("quests") != null:
		if won:
			gs.quests.event("defend", "raid", 1)
		else:
			gs.quests.defend_lost()
	if gs != null and gs.get("civ") != null:
		gs.civ.add_rep("ashen", -3 if won else 2)
	_set_phase("RETREAT", int(rdef().get("retreat_ms", 8000)))


## Game-time step (whole ms). Returns nothing; read take_events().
func tick_ms(dt: int, gs = null) -> void:
	if dt <= 0:
		return
	cooldown_ms = maxi(0, cooldown_ms - dt)
	_tick_patrols(dt)
	_tick_repair(dt)
	match phase():
		"IDLE":
			var peaceful: bool = gs != null and gs.guardian4r != null and String(gs.guardian4r.raid_mode) == "peaceful"
			if not peaceful and raid_due(gs):
				start_raid()
		"WARNING":
			raid.ms = int(raid.ms) - dt
			if int(raid.ms) <= 0:
				_set_phase("APPROACH", int(rdef().get("approach_ms", 20000)))
		"APPROACH":
			_drain_power(dt)
			raid.ms = int(raid.ms) - dt
			if raiders_alive() == 0:
				_end_assault(true, gs)
			elif int(raid.ms) <= 0:
				_set_phase("ASSAULT", int(rdef().get("assault_max_ms", 90000)))
		"ASSAULT":
			_drain_power(dt)
			raid.ms = int(raid.ms) - dt
			if raiders_alive() == 0:
				_end_assault(true, gs)
			elif int(raid.ms) <= 0:
				_end_assault(false, gs)
		"RETREAT":
			raid.ms = int(raid.ms) - dt
			if int(raid.ms) <= 0:
				for r in raid.raiders:
					r.hp = 0
				_set_phase("RECOVERY", int(rdef().get("recovery_ms", 60000)))
		"RECOVERY":
			raid.ms = int(raid.ms) - dt
			if int(raid.ms) <= 0:
				_set_phase("COMPLETED", 0)
		"COMPLETED":
			var rmul: float = gs.guardian4r.raid_interval_mult() if (gs != null and gs.guardian4r != null) else 1.0
			cooldown_ms = int(roundf(float(rdef().get("min_interval_ms", 480000)) * maxf(0.25, rmul)))
			var number := int(raid.number)
			raid = _idle_raid()
			raid.number = number
			_events.append({"kind": "phase", "phase": "IDLE", "number": number})


## Powered defenses draw from their Power Unit while raiders are on the field.
func _drain_power(dt: int) -> void:
	for sid in defense_sids():
		var w := int(ddef(String(structure(sid).module_id)).get("power_w", 0))
		if w <= 0 or is_broken(sid):
			continue
		var pid := _power_unit_for(sid)
		if pid != "":
			var pu: Dictionary = outpost.structures[pid]
			pu.power_ms = maxi(0, int(pu.power_ms) - dt * w / 16)


## Repair Stations heal broken or damaged defenses in 6 m, every whole second, when powered.
var _repair_acc := 0
func _tick_repair(dt: int) -> void:
	_repair_acc += dt
	if _repair_acc < 1000:
		return
	var secs := _repair_acc / 1000
	_repair_acc -= secs * 1000
	var cs := _construction()
	for rid in defense_sids():
		var d := ddef(String(structure(rid).module_id))
		if String(d.get("role")) != "repair" or is_broken(rid) or not is_powered(rid):
			continue
		if cs != null:
			var rpos := _pos(rid)
			var rad := float(d.get("radius", 6.0))
			var heal := int(d.get("repair_per_s", 4)) * secs
			for csid in cs.construction_sids():
				if rpos.distance_to(_pos(csid)) <= rad + 0.01:
					cs.repair_structure(csid, heal)
		for sid in defense_sids():
			if sid != rid and _pos(sid).distance_to(_pos(rid)) <= 6.0:
				hp[sid] = mini(max_hp(sid), int(hp[sid]) + int(d.get("heal_per_s", 2)) * secs)


# --- Patrols -------------------------------------------------------------------------------

func patrol_alive(pid: String, i: int) -> bool:
	var p: Dictionary = patrols.get(pid, {})
	return not p.is_empty() and i < (p.alive as Array).size() and bool(p.alive[i])


func defeat_patrol_member(pid: String, i: int) -> bool:
	if not patrol_alive(pid, i):
		return false
	patrols[pid].alive[i] = false
	var any := false
	for a in patrols[pid].alive:
		if bool(a):
			any = true
	if not any:
		patrols[pid].respawn_ms = int(PATROLS[pid].respawn_ms)
	return true


func _tick_patrols(dt: int) -> void:
	for pid in patrols:
		var p: Dictionary = patrols[pid]
		if int(p.respawn_ms) > 0:
			p.respawn_ms = maxi(0, int(p.respawn_ms) - dt)
			if int(p.respawn_ms) == 0:
				patrols[pid] = _fresh_patrol(pid)
				_events.append({"kind": "patrol_back", "pid": pid})


# --- Save ------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var h := {}
	for sid in hp:
		h[sid] = int(hp[sid])
	var a := {}
	for sid in ammo:
		a[sid] = int(ammo[sid])
	var f := {}
	for sid in filters:
		f[sid] = String(filters[sid])
	var rs: Array = []
	for r in raid.raiders:
		rs.append({"kind": String(r.kind), "hp": int(r.hp), "lane": int(r.lane)})
	var pt := {}
	for pid in patrols:
		var al: Array = []
		for v in patrols[pid].alive:
			al.append(bool(v))
		pt[pid] = {"alive": al, "respawn_ms": int(patrols[pid].respawn_ms)}
	return {"version": 1, "hp": h, "ammo": a, "filters": f,
		"raid": {"phase": String(raid.phase), "ms": int(raid.ms), "wave": int(raid.wave), "raiders": rs,
			"anchor": [float(raid.anchor[0]), float(raid.anchor[1])], "number": int(raid.number), "result": String(raid.result)},
		"history": history.duplicate(true), "patrols": pt, "cooldown_ms": cooldown_ms, "rng": rng}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(int(v)) == float(v)


static func _exact_keys(d: Dictionary, keys: Array) -> bool:
	if d.size() != keys.size():
		return false
	for k in keys:
		if not d.has(k):
			return false
	return true


## Strict load. Needs the outpost restored first (structure ids are checked against it).
func restore(data: Variant) -> bool:
	if not data is Dictionary or not _exact_keys(data, SAVE_KEYS):
		return false
	var d: Dictionary = data
	if not _whole(d.version) or int(d.version) != 1:
		return false
	if not d.hp is Dictionary or not d.ammo is Dictionary or not d.filters is Dictionary or not d.raid is Dictionary:
		return false
	if not d.history is Array or not d.patrols is Dictionary or not _whole(d.cooldown_ms) or int(d.cooldown_ms) < 0:
		return false
	if not _whole(d.rng) or int(d.rng) <= 0 or int(d.rng) >= EnemyRules.RNG_MOD:
		return false
	var live := {}
	for sid in defense_sids():
		live[sid] = true
	var h := {}
	for sid in d.hp:
		if not live.has(sid) or not _whole(d.hp[sid]):
			return false
		var mh := max_hp(sid)
		if int(d.hp[sid]) < 0 or int(d.hp[sid]) > mh:
			return false
		h[sid] = int(d.hp[sid])
	var a := {}
	for sid in d.ammo:
		if not live.has(sid) or not _whole(d.ammo[sid]) or int(d.ammo[sid]) < 0:
			return false
		var role := String(ddef(String(structure(sid).module_id)).get("role", ""))
		var cap := max_ammo(sid) if role == "turret" else (int(ddef(String(structure(sid).module_id)).get("capacity", 60)) if role == "ammo" else -1)
		if int(d.ammo[sid]) > cap:
			return false
		a[sid] = int(d.ammo[sid])
	var f := {}
	for sid in d.filters:
		if not live.has(sid) or not d.filters[sid] is String:
			return false
		var frole := String(ddef(String(structure(sid).module_id)).get("role", ""))
		if not (FILTERS if frole == "turret" else (GATE_STATES if frole == "gate" else [])).has(d.filters[sid]):
			return false
		f[sid] = String(d.filters[sid])
	var r: Dictionary = d.raid
	if not _exact_keys(r, RAID_KEYS) or not PHASES.has(r.phase) or not _whole(r.ms) or int(r.ms) < 0:
		return false
	if not _whole(r.wave) or int(r.wave) < 0 or int(r.wave) >= maxi(1, (rdef().get("waves", []) as Array).size()):
		return false
	if not _whole(r.number) or int(r.number) < 0 or not r.result is String or not ["", "won", "lost"].has(r.result):
		return false
	if not r.anchor is Array or (r.anchor as Array).size() != 2:
		return false
	for v in r.anchor:
		if not (v is int or v is float) or not is_finite(float(v)):
			return false
	if not r.raiders is Array:
		return false
	var rs: Array = []
	for row in r.raiders:
		if not row is Dictionary or not _exact_keys(row, ["kind", "hp", "lane"]):
			return false
		var e := cdb.enemy(String(row.kind)) if row.kind is String else {}
		if e.is_empty() or not _whole(row.hp) or int(row.hp) < 0 or int(row.hp) > int(e.get("hp", 0)):
			return false
		if not _whole(row.lane) or int(row.lane) < 0:
			return false
		rs.append({"kind": String(row.kind), "hp": int(row.hp), "lane": int(row.lane)})
	if String(r.phase) == "IDLE" and (not rs.is_empty() or String(r.result) != ""):
		return false
	# An active raid (WARNING / APPROACH / ASSAULT) always carries its wave's raiders and no result
	# yet: start_raid() builds them and _end_assault() writes the result. "ASSAULT with no raiders"
	# would otherwise be counted as won on the first tick after loading. All raiders at 0 HP is a
	# real state (saved between the last kill and the next tick), so HP is not checked here.
	if String(r.phase) in ACTIVE_PHASES:
		if rs.is_empty() or String(r.result) != "" or not _wave_matches(rs, int(r.wave)):
			return false
	var lanes := maxi(1, (rdef().get("spawn_offsets", []) as Array).size())
	for row in rs:
		if int(row.lane) >= lanes:
			return false
	var hist: Array = []
	for row in d.history:
		if not row is Dictionary or not _exact_keys(row, ["number", "result"]) or not _whole(row.number):
			return false
		if not ["won", "lost"].has(row.result):
			return false
		# One row per raid, in raid order, never a raid that has not happened yet: a repeated
		# number would be a second record (and reward) for the same raid.
		if int(row.number) <= 0 or int(row.number) > int(r.number):
			return false
		if not hist.is_empty() and int(row.number) <= int(hist[-1].number):
			return false
		hist.append({"number": int(row.number), "result": String(row.result)})
	if hist.size() > 10:
		return false
	# After the assault (RETREAT / RECOVERY / COMPLETED) the raid has its result, recorded once as
	# the last history row.
	if String(r.phase) in ["RETREAT", "RECOVERY", "COMPLETED"]:
		if String(r.result) == "" or hist.is_empty():
			return false
		if int(hist[-1].number) != int(r.number) or String(hist[-1].result) != String(r.result):
			return false
	var pt := {}
	for pid in PATROLS:
		if not (d.patrols as Dictionary).has(pid):
			return false
		var p: Variant = d.patrols[pid]
		if not p is Dictionary or not _exact_keys(p, ["alive", "respawn_ms"]) or not p.alive is Array:
			return false
		if (p.alive as Array).size() != (PATROLS[pid].kinds as Array).size() or not _whole(p.respawn_ms) or int(p.respawn_ms) < 0:
			return false
		var al: Array = []
		for v in p.alive:
			if not v is bool:
				return false
			al.append(v)
		pt[pid] = {"alive": al, "respawn_ms": int(p.respawn_ms)}
	if (d.patrols as Dictionary).size() != PATROLS.size():
		return false
	hp = h
	ammo = a
	filters = f
	raid = {"phase": String(r.phase), "ms": int(r.ms), "wave": int(r.wave), "raiders": rs,
		"anchor": [float(r.anchor[0]), float(r.anchor[1])], "number": int(r.number), "result": String(r.result)}
	history = hist
	patrols = pt
	cooldown_ms = int(d.cooldown_ms)
	rng = int(d.rng)
	_events.clear()
	sync_structures()
	return true
