class_name ExperienceState
extends RefCounted
## Phase 4Q New Player Experience, Contextual Tips, 7-Chapter First Planet Story,
## Exploration Discoveries & Planet Completion Summary (no scene nodes).
##
## Held by GameState1B as state.exp4q; holds WeakRef back to GameState1B (zero RefCounted cycles).
## Persisted in optional strict SaveV3 block "experience_4q" (version 1).

const VERSION := 1
const SAVE_KEYS := [
	"version", "player_name", "world_name", "world_seed", "playtime_ms",
	"opening_step", "opening_done", "opening_skipped",
	"completed_tips", "discoveries", "completion_acknowledged"
]
const TIP_COOLDOWN_MS := 12000

const OPENING_STEPS := [
	{"id": "ship_landed", "title": "Emergency Touchdown", "hint": "[WASD] Walk to the glowing Pet Pad on the right. Press [E] to call Lumen."},
	{"id": "tools_ready", "title": "Check Lumen", "hint": "[E] at the Pet Pad switches jobs. Follow opens the shortcut. Work charges cells."},
	{"id": "lumen_ready", "title": "Step Outside", "hint": "Walk down the boarding ramp onto the landing clearing to begin exploring Verdant Moon."},
	{"id": "first_harvest", "title": "Gather Resources", "hint": "Aim with [RMB] to lock a tree or ore node, then press [E] or [LMB] to harvest."},
	{"id": "first_craft", "title": "Craft & Build", "hint": "Press [I] for Inventory, [O] for Crafting, or [B] outside the ship to enter Build Mode."},
]

const SPACE_OPENING_STEPS := [
	{"title": "Emergency Touchdown", "hint": "Check EVA oxygen and power. Walk down the boarding ramp [WASD]."},
	{"title": "Find Repair Materials", "hint": "Aim at the cyan deposits and mine two ore [E]. The starter tank lasts about three minutes."},
	{"title": "Restore Life Support", "hint": "Enter the Habitat airlock and repair the O2 Generator [E]. Use [C] at the generator for Raw Water."},
	{"title": "Start Hydroponics", "hint": "Open the Fabricator [E]. Commission the planters and craft an O2 Algae Culture."},
	{"title": "Plant an Oxygen Supply", "hint": "Plant your culture [E], then feed the planter Raw Water [E]."},
	{"title": "Find the Missing Ship Parts", "hint": "Check the Ship Repair Console inside the dome [E]. Harvest and process cultures to prepare for exploration."},
]

const CONTEXTUAL_TIPS := {
	"first_ore": "Tip: Mined ores go into your Bag [I]; [E] at the Ship Locker stores them. [C] crafts at a station, and the Workbench [O] shows what each recipe needs.",
	"first_damage": "Tip: Health does not come back by itself. Craft Restorative Broth in the Workbench [O] > Survival, then use it from the Quickbar.",
	"lamp_power": "Tip: The flashlight drains while on. Carry a Battery Cell ([C] at the Battery Station) and insert it with [Q] before dark thorn paths.",
	"companion_optional": "Tip: Companions are optional help: Follow lights shortcuts, Work makes battery cells.",
	"guardians_goal": "Tip: Three Planet Guardians (top right) can power the ship. Explore to find their lairs; there is no deadline.",
	"bag_full": "Tip: Your Bag is full! Open [I] to Sort/Deposit All to Locker or build a Field Storage [B].",
	"tier_locked": "Tip: This node requires a higher-tier tool. Craft upgrades at the Workbench [O].",
	"first_dive": "Tip: Watch your Oxygen gauge underwater! Press [N] for O2 canister or [V] to surface.",
	"first_egg": "Tip: Bring creature eggs to the Ship Incubator or a Breeding Habitat to hatch a companion.",
	"build_mode": "Tip: Build Mode [B]: [9] Category, [0] Search, [Z] Rotate, [ ] / [ ] Elevation Lv0-Lv3.",
	"first_machine": "Tip: Industrial machines need power! Link a Power Unit, Solar Collector or Generator nearby.",
	"open_research": "Tip: Load materials into a Research Station [E], then start nodes in [8] Industry -> Research.",
	"open_shipyard": "Tip: Build all 11 ship rooms & 10 components and reach 9/9 Departure Readiness to prepare for launch!",
	"first_npc": "Tip: Talk to Settlement NPCs [E] to accept quests, raise Faction reputation, and trade Star Credits.",
	"first_raid": "Tip: Base Raid incoming! Build Turrets, Walls & assign Companion Guards to defend your outpost.",
	"guardians_intro": "Tip: Planet Guardians: defeat Vespara, Kryolith and Neravoss to power the ship's Energy Capsule. Progress is shown top-right.",
	"planet_ready": "Milestone: Verdant Moon is complete! Visit the Cockpit Star Map [E] to view your Planet Completion Summary.",
}

const DISCOVERY_DEFS := {
	"cache_glade_supply": {"name": "River Glade Supply Cache", "pos": [-14.0, 0.0, 8.5], "reward": {"trail_ration": 2, "battery": 2}},
	"specimen_wetland_spore": {"name": "Bioluminescent Research Specimen", "pos": [18.0, 0.0, -14.0], "reward": {"lumina_sap": 3, "bio_filament": 2}},
	"inscription_ridge_tablet": {"name": "Ancient Ridge Inscription", "pos": [-18.0, 2.0, -2.0], "reward": {"crystal_fragment": 4}},
	"crystal_quarry_geode": {"name": "Quarry Crystal Formation", "pos": [30.0, 0.0, 5.0], "reward": {"ore_cyan": 4, "ore_violet": 2}},
	"cache_frontier_explorer": {"name": "Lost Explorer Equipment", "pos": [44.0, 0.0, 2.0], "reward": {"steel_plate": 3, "battery": 2}},
	"inscription_l2_archive": {"name": "Root Network Relic Log", "pos": [12.0, -80.0, 12.0], "reward": {"crystal_fragment": 5}},
}

var _gs_ref: WeakRef
var player_name := "Explorer"
var world_name := "Verdant Moon"
var world_seed := 4201
var playtime_ms := 0
var opening_step := 0
var opening_done := false
var opening_skipped := false
var completed_tips: Array[String] = []
var discoveries: Dictionary = {}   # id -> true
var completion_acknowledged := false

var _tip_cooldown_ms := 0
var _active_tip_id := ""
var _active_tip_text := ""
var _active_tip_ms := 0
var _auto_tip_acc_ms := 0
## Phase 4V: tips that fire from game state (checked every 0.5 s, in this order). Event tips (tier_locked,
## first_raid, open_research, open_shipyard, build_mode) are triggered by the scene where the event happens.
const AUTO_TIP_ORDER := ["first_damage", "first_ore", "bag_full", "guardians_intro", "first_dive", "first_egg", "first_machine", "first_npc", "planet_ready",
	"lamp_power", "companion_optional", "guardians_goal"]

## 4W-03B guidance tips are background advice: their cooldown paces each other but never swallows a tip for
## something that just happened (build mode, tier lock, raid ...), which would not be retried.
const GUIDANCE_TIPS := ["first_damage", "lamp_power", "companion_optional", "guardians_goal"]
var _guidance_cooldown := false

## 4W-03B: set by the scene each frame (the live HP is on the player node). Not saved.
var live_hurt := false
var live_in_combat := false


func _init(p_gs = null) -> void:
	if p_gs != null:
		_gs_ref = weakref(p_gs)
	reset()


func _gs():
	return _gs_ref.get_ref() if _gs_ref != null else null


func reset() -> void:
	player_name = "Explorer"
	world_name = "Verdant Moon"
	world_seed = 4201
	playtime_ms = 0
	opening_step = 0
	opening_done = false
	opening_skipped = false
	completed_tips.clear()
	discoveries.clear()
	completion_acknowledged = false
	_tip_cooldown_ms = 0
	_active_tip_id = ""
	_active_tip_text = ""
	_active_tip_ms = 0


func tick(delta: float) -> void:
	var dt_ms := int(roundf(maxf(0.0, delta) * 1000.0))
	if dt_ms <= 0:
		return
	playtime_ms += dt_ms
	if _tip_cooldown_ms > 0:
		_tip_cooldown_ms = maxi(0, _tip_cooldown_ms - dt_ms)
	if _active_tip_ms > 0:
		_active_tip_ms = maxi(0, _active_tip_ms - dt_ms)
		if _active_tip_ms == 0:
			_active_tip_id = ""
			_active_tip_text = ""
	_advance_opening_from_state()
	_auto_tip_acc_ms += dt_ms
	if _auto_tip_acc_ms >= 500:
		_auto_tip_acc_ms = 0
		auto_tips()


## Phase 4V: fires the first state tip whose condition holds and that was not shown yet (cooldown respected:
## a tip refused by the cooldown is retried later). Returns the tip text shown, or "".
func auto_tips() -> String:
	if _tip_cooldown_ms > 0 or _active_tip_ms > 0:
		return ""
	var gs = _gs()
	if gs == null or live_in_combat:
		return ""
	for tid in AUTO_TIP_ORDER:
		if completed_tips.has(tid):
			continue
		if _tip_condition(gs, tid):
			return trigger_tip(tid)
	return ""


func _tip_condition(gs, tid: String) -> bool:
	match tid:
		"first_damage":
			return live_hurt
		"lamp_power":
			return gs.flashlight_on
		"companion_optional":
			return gs.pet_status != "ship"
		"guardians_goal":
			return opening_done
		"first_ore":
			return gs.bag.count("ore_cyan") + gs.bag.count("ore_violet") > 0
		"bag_full":
			return gs.bag.slots > 0 and gs.bag.stacks.size() >= gs.bag.slots
		"guardians_intro":
			for gid in GuardianState.GUARDIAN_IDS:
				if gs.guardians.is_discovered(gid):
					return true
			return false
		"first_dive":
			return gs.uw != null and bool(gs.uw.diving)
		"first_egg":
			for s in gs.bag.stacks:
				var iid := String(s.item_id)
				if iid.begins_with("egg_") and iid != "egg_shard":
					return true
			return false
		"first_machine":
			return gs.ind != null and not gs.ind.ent.is_empty()
		"first_npc":
			return gs.civ != null and not gs.civ.met.is_empty()
		"planet_ready":
			return bool(completion_summary().get("planet_complete", false))
	return false


func _advance_opening_from_state() -> void:
	if opening_done:
		return
	var gs = _gs()
	if gs == null:
		return
	if gs.habitat.enabled:
		_advance_space_opening(gs)
		return
	if opening_step == 0 and (gs.location != "ship" or gs.pet_status != "ship" or gs.bag.total() > 0 or gs.game_time_ms > 4000.0):
		opening_step = 1
	if opening_step == 1 and (gs.pet_status != "ship" or gs.location != "ship"):
		opening_step = 2
	if opening_step == 2 and gs.location != "ship":
		opening_step = 3
	if opening_step == 3 and (gs.bag.total() > 0 or (gs.res4j != null and not gs.res4j.codex_discovered.is_empty())):
		opening_step = 4
	if opening_step == 4 and (gs.outpost.structures.size() > 0 or (gs.res4j != null and gs.res4j.owned_tools.size() > 2) or gs.trips.size() > 0):
		opening_step = 5
		opening_done = true


func _advance_space_opening(gs: GameState1B) -> void:
	if opening_step == 0 and gs.location != "ship":
		opening_step = 1
	if opening_step == 1 and (gs.bag.count("ore_cyan") >= 2 or gs.habitat.repaired):
		opening_step = 2
	if opening_step == 2 and gs.habitat.repaired:
		opening_step = 3
	if opening_step == 3 and gs.habitat.planters_online:
		opening_step = 4
	if opening_step == 4 and (gs.farm.planted_count() > 0 or gs.farm.harvests > 0):
		opening_step = 5
	if opening_step == 5 and gs.habitat.console_seen:
		opening_step = SPACE_OPENING_STEPS.size()
		opening_done = true


func opening_steps() -> Array:
	var gs = _gs()
	return SPACE_OPENING_STEPS if gs != null and gs.habitat.enabled else OPENING_STEPS


func skip_opening() -> void:
	opening_skipped = true
	opening_done = true
	opening_step = opening_steps().size()


func current_opening_prompt() -> Dictionary:
	var steps := opening_steps()
	if opening_done or opening_step >= steps.size():
		return {}
	return steps[opening_step]


func trigger_tip(tip_id: String) -> String:
	if not CONTEXTUAL_TIPS.has(tip_id):
		return ""
	if completed_tips.has(tip_id):
		return ""
	if _tip_cooldown_ms > 0 and not (_guidance_cooldown and not tip_id in GUIDANCE_TIPS):
		return ""
	_guidance_cooldown = tip_id in GUIDANCE_TIPS
	completed_tips.append(tip_id)
	_active_tip_id = tip_id
	_active_tip_text = String(CONTEXTUAL_TIPS[tip_id])
	_active_tip_ms = 8000
	_tip_cooldown_ms = TIP_COOLDOWN_MS
	return _active_tip_text


func active_tip() -> String:
	return _active_tip_text


func claim_discovery(disc_id: String) -> Dictionary:
	if not DISCOVERY_DEFS.has(disc_id):
		return {"ok": false, "reason": "Unknown discovery"}
	if discoveries.has(disc_id):
		return {"ok": false, "reason": "Already discovered"}
	var gs = _gs()
	if gs == null:
		return {"ok": false, "reason": "No game state"}
	var def: Dictionary = DISCOVERY_DEFS[disc_id]
	var reward: Dictionary = def.get("reward", {})
	var granted := {}
	for iid in reward:
		var qty := int(reward[iid])
		var left: int = gs.bag.add(String(iid), qty)
		if left > 0:
			gs.locker.add(String(iid), left)
		granted[String(iid)] = qty
	discoveries[disc_id] = true
	return {"ok": true, "id": disc_id, "name": String(def.name), "reward": granted}


## 7-Chapter First Planet Story Arc (with automatic retroactive credit for existing saves).
func story_chapters() -> Array[Dictionary]:
	var gs = _gs()
	var ch1 := false
	var ch2 := false
	var ch3 := false
	var ch4 := false
	var ch5 := false
	var ch6 := false
	var ch7 := false
	if gs != null:
		ch1 = gs.pet_status != "ship" or gs.trips.size() > 0 or gs.outpost.structures.size() > 0
		var any_q_done := false
		if gs.quests != null:
			for qrec in (gs.quests.records as Dictionary).values():
				if String((qrec as Dictionary).get("status", "")) in ["COMPLETED", "CLAIMED"]:
					any_q_done = true
					break
		ch2 = (gs.civ != null and (gs.civ.settlements.size() > 0 or gs.civ.met.size() > 0)) or any_q_done
		ch3 = (gs.res4j != null and gs.res4j.codex_discovered.size() >= 5) \
			or (gs.comp != null and gs.comp.roster.size() > 0)
		ch4 = (gs.ug != null and (gs.ug.explored_rooms.size() > 0 or gs.ug.current_layer != "surface")) \
			or (gs.dungeons != null and gs.dungeons.cleared.size() > 0)
		ch5 = gs.guardians != null and gs.guardians.cores.size() >= 3
		ch6 = (gs.ug != null and gs.ug.aethron_defeated) or (gs.guardians != null and gs.guardians.cores.has("aethron_core"))
		ch7 = gs.ship != null and bool(gs.ship.departure_readiness().get("ready", false))
	return [
		{"num": 1, "id": "ch1_stranded", "title": "Ch.1 · Stranded Under the Stars", "desc": "Survive landing, rally Lumen, and establish your first camp.", "done": ch1},
		{"num": 2, "id": "ch2_contact", "title": "Ch.2 · First Contact", "desc": "Discover a Verdant Moon settlement and trade with local factions.", "done": ch2},
		{"num": 3, "id": "ch3_living", "title": "Ch.3 · Echoes of the Living World", "desc": "Catalog 5+ alien resources or bond with a wild creature companion.", "done": ch3},
		{"num": 4, "id": "ch4_beneath", "title": "Ch.4 · Beneath the Surface", "desc": "Descend into the subterranean caverns or clear an Ancient Dungeon.", "done": ch4},
		{"num": 5, "id": "ch5_guardians", "title": "Ch.5 · Planet Guardians", "desc": "Defeat Vespara, Kryolith, and Neravoss to recover 3 Guardian Cores.", "done": ch5},
		{"num": 6, "id": "ch6_forgotten", "title": "Ch.6 · Forgotten Technology", "desc": "Reach Abyssal L-5 and defeat AETHRON for the Ancient Technology Core.", "done": ch6},
		{"num": 7, "id": "ch7_stars", "title": "Ch.7 · Return to the Stars", "desc": "Complete modular spaceship construction and reach 9/9 Departure Readiness.", "done": ch7},
	]


func completion_summary() -> Dictionary:
	var gs = _gs()
	var chapters := story_chapters()
	var ch_done := 0
	for c in chapters:
		if bool(c.done):
			ch_done += 1
	var ship_rep: Dictionary = gs.ship.departure_readiness() if gs != null and gs.ship != null else {"passed": 0, "total": 9, "ready": false}
	var cores: int = gs.guardians.cores.size() if gs != null and gs.guardians != null else 0
	var aethron: bool = bool(gs.ug.aethron_defeated) if gs != null and gs.ug != null else false
	var codex: int = gs.res4j.codex_discovered.size() if gs != null and gs.res4j != null else 0
	var tech_done: int = gs.ind.research_done.size() if gs != null and gs.ind != null else 0
	var tech_total: int = gs.ind.research_nodes().size() if gs != null and gs.ind != null else 29
	var comps: int = gs.comp.roster.size() if gs != null and gs.comp != null else 0
	var frontier_n: int = gs.frontier.discovered.size() if gs != null and gs.frontier != null else 0
	var ready := bool(ship_rep.get("ready", false))
	var planet_complete := ready and ch_done >= 5
	var remaining: Array[String] = []
	if ch_done < 7:
		remaining.append("Complete remaining story chapters (%d/7)" % ch_done)
	if discoveries.size() < DISCOVERY_DEFS.size():
		remaining.append("Find hidden exploration caches (%d/%d)" % [discoveries.size(), DISCOVERY_DEFS.size()])
	if tech_done < tech_total:
		remaining.append("Unlock full aerospace & industrial research (%d/%d)" % [tech_done, tech_total])
	return {
		"player_name": player_name,
		"world_name": world_name,
		"world_seed": world_seed,
		"playtime_ms": playtime_ms,
		"chapters_done": ch_done,
		"chapters_total": chapters.size(),
		"chapters": chapters,
		"ship_passed": int(ship_rep.get("passed", 0)),
		"ship_total": int(ship_rep.get("total", 9)),
		"ship_ready": ready,
		"guardian_cores": cores,
		"aethron_defeated": aethron,
		"codex_count": codex,
		"research_done": tech_done,
		"research_total": tech_total,
		"companions_count": comps,
		"frontier_chunks": frontier_n,
		"discoveries_done": discoveries.size(),
		"discoveries_total": DISCOVERY_DEFS.size(),
		"planet_complete": planet_complete,
		"phase5_ready": ready,
		"remaining": remaining,
	}


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"player_name": player_name,
		"world_name": world_name,
		"world_seed": world_seed,
		"playtime_ms": playtime_ms,
		"opening_step": opening_step,
		"opening_done": opening_done,
		"opening_skipped": opening_skipped,
		"completed_tips": completed_tips.duplicate(),
		"discoveries": discoveries.duplicate(),
		"completion_acknowledged": completion_acknowledged,
	}


static func validate_dict(d: Variant) -> String:
	if not (d is Dictionary):
		return "experience_4q must be an object"
	var m: Dictionary = d
	for k in m:
		if not SAVE_KEYS.has(String(k)):
			return "unknown experience_4q key '%s'" % String(k)
	for k in SAVE_KEYS:
		if not m.has(k):
			return "missing experience_4q key '%s'" % k
	if typeof(m.version) != TYPE_INT and not (typeof(m.version) == TYPE_FLOAT and is_equal_approx(float(m.version), floorf(float(m.version)))):
		return "experience_4q.version must be int"
	if int(m.version) != VERSION:
		return "unsupported experience_4q version %s" % str(m.version)
	if not (m.player_name is String) or not (m.world_name is String):
		return "experience_4q names must be strings"
	if not (m.completed_tips is Array) or not (m.discoveries is Dictionary):
		return "experience_4q tips/discoveries invalid types"
	if int(m.playtime_ms) < 0 or int(m.opening_step) < 0:
		return "experience_4q negative counters invalid"
	return ""


func load_dict(d: Dictionary) -> void:
	reset()
	player_name = String(d.player_name)
	world_name = String(d.world_name)
	world_seed = int(d.world_seed)
	playtime_ms = int(d.playtime_ms)
	opening_step = int(d.opening_step)
	opening_done = bool(d.opening_done)
	opening_skipped = bool(d.opening_skipped)
	completed_tips.clear()
	for tid in (d.completed_tips as Array):
		completed_tips.append(String(tid))
	discoveries.clear()
	for dk in (d.discoveries as Dictionary):
		if bool((d.discoveries as Dictionary)[dk]):
			discoveries[String(dk)] = true
	completion_acknowledged = bool(d.completion_acknowledged)
