class_name CompanionState
extends RefCounted
## Phase 4L creature collection, taming, eggs, incubation, levels, evolution,
## breeding, environmental gear and companion needs (no nodes). Saved as the
## SaveV3 "companions_4l" block; a save without it starts empty.
##
## Species data: CreatureRegistry (creatures_4l.json). Every owned creature is
## an instance with its own unique_creature_id ("cr_N", never reused), so two
## creatures of one species keep their own name, level, gear and progress.
## Lumen (glow_pet) and Emberling (ember_beetle) stay on their own systems
## (GameState1B.pet_* and Phase2AState); one-follower rule: a Phase 4L
## companion cannot be active while Lumen or Emberling follows, and the
## other way round (see GameState1B.assign_role / Phase2AState).
##
## Randomness (capture rolls, traits) comes from rng_state, which is saved:
## reloading does not change an outcome that was already decided.
## Saved timers are whole milliseconds.

const DISCOVERY := ["unknown", "observed", "scanned", "captured", "bonded", "evolved"]
const STATUS_ACTIVE := "active"          # ACTIVE COMPANION (follows the explorer)
const STATUS_WORKER := "worker"          # BASE WORKER
const STATUS_RESTING := "resting"        # RESTING (at the ship)
const STATUS_STORAGE := "storage"        # IN STORAGE
const STATUS_BREEDING := "breeding"      # in the Breeding Habitat
const STATUS_DOWNED := "downed"          # DOWNED (recoverable)
const STATUS_DEAD := "dead"              # DECEASED (permanent; Hardcore)
const STATUSES := [STATUS_ACTIVE, STATUS_WORKER, STATUS_RESTING, STATUS_STORAGE, STATUS_BREEDING, STATUS_DOWNED, STATUS_DEAD]
const WORK_ROLES := ["mining", "logging", "farming", "energy_production"]
## Phase 4L-II base jobs (CompanionAdvanced); stored in `job`, not `assigned_role`.
const BASE_JOBS := ["miner", "harvester", "lumber_worker", "transporter", "processor_assistant", "farmer",
	"water_carrier", "guard", "research_assistant"]
const BRANCHES := ["combat", "worker", "exploration"]
## Phase 4L-II instance fields. Optional in saves (4L saves lack them); filled
## with these defaults on load and written by this build.
const OPT_INSTANCE_DEFAULTS := {"evolution_branch": "", "generation": 0, "saddle": "", "job": "", "variant": 0, "history": []}
## Traits a new wild/nest creature can be born with (Phase 4L-II).
const NATURE_TRAITS := ["brave", "gentle", "industrious", "nimble", "hardy", "curious", "adaptable", "efficient", "luminous", "territorial"]
const RARITY_SCORE := {"common": 0, "uncommon": 1, "rare": 2, "epic": 3, "legendary": 4}
const INSTANCE_KEYS := ["unique_creature_id", "species_id", "nickname", "level", "experience", "evolution_stage",
	"health", "hunger", "stamina", "morale", "bond", "traits", "equipped_gear", "active_status", "assigned_role",
	"assigned_habitat", "discovered_at", "current_planet", "current_layer", "permanent_death_status",
	"parentage", "source", "exposure_ms", "regions_seen", "work_ms", "downed_ms"]

var reg: CreatureRegistry
var db: ContentDB
var next_uid := 1
var rng_state := 0x5EED4C
var discovery: Dictionary = {}       # species_id -> discovery state
var roster: Array = []               # creature instances
var active_uid := ""
var roster_modules := 0
var eggs: Array = []                 # egg records waiting (not in the incubator)
var incubator: Dictionary = {}       # {slots: [egg|null], energy_ms, modules: []}
var nests: Dictionary = {}           # nest_id -> {eggs, regen_ms}
var trust: Dictionary = {}           # wild key -> trust 0..100 (taming)
var wary: Dictionary = {}            # wild key -> ms left (after a failed capture)
var captured_wild: Dictionary = {}   # wild key -> unique_creature_id (never twice)
var xp_claims: Dictionary = {}       # source key -> true (no repeat XP)
var breeding: Dictionary = {}        # {} or {parents, species_id, remaining_ms, seed}
var has_breeding_habitat := false
var outpost_modules: Array = []      # runtime only (4L-II): built habitat modules (CompanionAdvanced.apply_module_effects)
var next_egg := 1
var _hunger_acc: Dictionary = {}    # runtime only: fractional hunger per creature
## 4W-02C: crafted Guardian companion items are read live from here (weak: no cycle); nothing about them is saved.
var _g4r_ref: WeakRef = null
var _damage_acc: Dictionary = {}    # runtime only: hundredths of outgoing damage still owed, per creature
var _armor_acc: Dictionary = {}     # runtime only: hundredths of incoming damage not yet applied, per creature
var ridden_uid := ""                # runtime only: the mount under the explorer, set by the scene
var _stamina_acc: Dictionary = {}   # runtime only: thousandths of a stamina point not yet granted, per creature
var _morale_acc: Dictionary = {}    # runtime only: signed millionths of a morale point not yet applied, per creature
var _work_acc: Dictionary = {}      # runtime only: ten-thousandths of a work millisecond not yet counted, per task


func _init(p_db: ContentDB = null, p_reg: CreatureRegistry = null) -> void:
	db = p_db
	reg = p_reg if p_reg != null else CreatureRegistry.load_default()
	reset()


func reset() -> void:
	_clear_carries()
	next_uid = 1
	next_egg = 1
	rng_state = 0x5EED4C
	discovery = {}
	roster = []
	active_uid = ""
	roster_modules = 0
	eggs = []
	incubator = {"slots": [], "energy_ms": 0, "modules": []}
	for i in int(reg.tune("incubator_base_slots", 2)):
		incubator.slots.append(null)
	nests = {}
	for n in reg.nests():
		nests[String(n.nest_id)] = {"eggs": int(n.get("eggs_max", 1)), "regen_ms": 0}
	trust = {}
	wary = {}
	captured_wild = {}
	xp_claims = {}
	breeding = {}
	has_breeding_habitat = false


# --- Random (saved state: outcomes survive reloads) --------------------------------

func _rand() -> float:
	# xorshift32 on the saved state.
	var x := rng_state & 0xFFFFFFFF
	x ^= (x << 13) & 0xFFFFFFFF
	x ^= x >> 17
	x ^= (x << 5) & 0xFFFFFFFF
	rng_state = x & 0xFFFFFFFF
	if rng_state == 0:
		rng_state = 0x5EED4C
	return float(rng_state % 1000000) / 1000000.0


# --- Discovery (Stage 3) ----------------------------------------------------------

func discovery_of(sid: String) -> String:
	return String(discovery.get(sid, "unknown"))


func discovery_rank(sid: String) -> int:
	return DISCOVERY.find(discovery_of(sid))


## Raise (never lower) a species' discovery state. Returns true when it rose.
func discover(sid: String, state: String) -> bool:
	if not reg.has_species(sid) or not DISCOVERY.has(state):
		return false
	if DISCOVERY.find(state) <= discovery_rank(sid):
		return false
	discovery[sid] = state
	return true


## What the scanner may show for a species at its current discovery state.
func scan_card(sid: String, level := 1) -> Dictionary:
	var s := reg.species(sid)
	var rank := discovery_rank(sid)
	if rank <= 0 or s.is_empty():
		return {"known": false, "name": "Unknown creature", "level": level}
	var card := {"known": true, "name": String(s.display_name), "level": level, "temperament": String(s.temperament),
		"family": String(s.family), "rarity": String(s.rarity)}
	if rank >= DISCOVERY.find("scanned"):
		card["roles"] = s.get("companion_roles", [])
		card["habitat"] = String(s.habitat)
		card["capturable"] = bool(s.get("capturable", false))
		card["tameable"] = bool(s.get("tameable", false))
		card["preferred_food"] = String(s.get("preferred_food", ""))
		card["skill"] = (s.get("skill") as Dictionary).get("name", "") if s.get("skill") is Dictionary else ""
		card["environment"] = s.get("environment_tolerance", {})
	return card


# --- Roster ------------------------------------------------------------------------

func capacity() -> int:
	return int(reg.tune("roster_base_capacity", 6)) + roster_modules * int(reg.tune("roster_per_module", 2))


func living_count() -> int:
	var n := 0
	for c in roster:
		if not bool(c.permanent_death_status):
			n += 1
	return n


func has_room() -> bool:
	return living_count() < capacity()


func find(uid: String) -> Dictionary:
	for c in roster:
		if String(c.unique_creature_id) == uid:
			return c
	return {}


func active() -> Dictionary:
	return find(active_uid) if active_uid != "" else {}


func add_roster_module(bag: Inventory) -> String:
	if roster_modules >= int(reg.tune("roster_max_modules", 3)):
		return "Companion habitat is fully expanded"
	if bag.count("companion_habitat_module") < 1:
		return "Need a Companion Habitat Module (craft it at the workbench)"
	bag.remove({"companion_habitat_module": 1})
	roster_modules += 1
	return ""


## New instance. Returns "" when the roster is full (nothing created).
func create_instance(sid: String, source: String, traits: Array = [], parentage: Array = [], at_ms := 0, layer := "surface") -> String:
	if not reg.has_species(sid) or not has_room():
		return ""
	var s := reg.species(sid)
	var uid := "cr_%d" % next_uid
	next_uid += 1
	var inst := {
		"unique_creature_id": uid, "species_id": sid, "nickname": String(s.display_name),
		"level": 1, "experience": 0, "evolution_stage": 0,
		"health": 0, "hunger": 80, "stamina": int(reg.tune("stamina_max", 100)), "morale": 60, "bond": 10,
		"traits": traits.duplicate(), "equipped_gear": "", "active_status": STATUS_RESTING, "assigned_role": "",
		"assigned_habitat": "ship", "discovered_at": int(at_ms), "current_planet": "forest_planet", "current_layer": layer,
		"permanent_death_status": false, "parentage": parentage.duplicate(), "source": source,
		"exposure_ms": {}, "regions_seen": [], "work_ms": 0, "downed_ms": 0,
	}
	for k: String in OPT_INSTANCE_DEFAULTS:
		inst[k] = OPT_INSTANCE_DEFAULTS[k].duplicate() if OPT_INSTANCE_DEFAULTS[k] is Array else OPT_INSTANCE_DEFAULTS[k]
	# Wild-born creatures get one nature trait from their own id (no RNG draw,
	# so capture odds and seeded sequences are unchanged; reload-stable).
	if parentage.is_empty() and traits.is_empty() and source in ["captured", "tamed", "nest", "hatched"]:
		var h := absi(("%s|%s" % [uid, sid]).hash())
		if h % 10 < 7:
			inst.traits = [NATURE_TRAITS[(h / 10) % NATURE_TRAITS.size()]]
	if not parentage.is_empty():
		var gen := 0
		for pid in parentage:
			var par := find(String(pid))
			if not par.is_empty():
				gen = maxi(gen, int(par.get("generation", 0)) + 1)
		inst.generation = maxi(1, gen)
	note_history(inst, "%s (%s)" % [source.capitalize(), layer])
	inst.health = max_health(inst)
	roster.append(inst)
	discover(sid, "captured")
	return uid


func rename(uid: String, name: String) -> String:
	var c := find(uid)
	if c.is_empty():
		return "No such creature"
	var clean := name.strip_edges().left(18)
	var ok := RegEx.create_from_string("^[A-Za-z0-9 '\\-]+$")
	if clean == "" or ok.search(clean) == null:
		return "Names use letters, numbers, spaces, ' and -"
	c.nickname = clean
	return ""


# --- Stats / levels (Stage 9) --------------------------------------------------------

func xp_to_next(level: int) -> int:
	return int(round(float(reg.tune("xp_base", 40)) * pow(float(level), float(reg.tune("xp_exponent", 1.35)))))


func _trait_sum(c: Dictionary, key: String) -> float:
	var total := 0.0
	for t in c.get("traits", []):
		total += float(reg.trait_effect(String(t)).get(key, 0.0)) if not (reg.trait_effect(String(t)).get(key) is bool) else 0.0
	var cap := float(reg.tune("max_trait_bonus", 0.35))
	return clampf(total, -cap, cap)


## Short event log per creature (Creature History), newest last, capped.
func note_history(c: Dictionary, text: String) -> void:
	if not c.has("history"):
		c["history"] = []
	(c.history as Array).append(text.left(48))
	while (c.history as Array).size() > 12:
		(c.history as Array).pop_front()


# --- Branching evolution (Phase 4L-II) ------------------------------------------------

func tree_of(sid: String) -> Dictionary:
	var t = reg.species(sid).get("evolution_tree")
	return t if t is Dictionary else {}


## The branch tier this creature is in now ({} = base form or legacy linear).
func branch_tier(c: Dictionary) -> Dictionary:
	var br := String(c.get("evolution_branch", ""))
	var st := int(c.get("evolution_stage", 0))
	if br == "" or st <= 0:
		return {}
	var tiers = tree_of(String(c.species_id)).get(br, [])
	return tiers[st - 1] if tiers is Array and st - 1 < tiers.size() else {}


## World position of a nest: its data position, or (underground) a spot in the layer's
## entry/main/descent room from the seeded CaveGenerator layout. null when the layer has no room.
static func nest_world_position(n: Dictionary, world_seed: int) -> Variant:
	if n.get("position") is Array:
		var a: Array = n.position
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	var lid := String(n.get("layer_id", ""))
	var spec := CaveGenerator.generate_layer(world_seed, lid)
	var y := CaveGenerator.layer_y(lid)
	var rooms: Array = spec.get("rooms", [])
	for want_kind in ["entry", "main", "descent"]:
		for r in rooms:
			if String(r.kind) == want_kind:
				var rect: Rect2 = r.rect
				return Vector3(rect.get_center().x + 2.5, y, rect.get_center().y + 2.0)
	return null


func form_name(c: Dictionary) -> String:
	var t := branch_tier(c)
	if not t.is_empty():
		return String(t.display_name)
	return reg.form_name(String(c.species_id), int(c.get("evolution_stage", 0)))


## Active skill: the branch tier's skill, else the species skill.
func skill_of(c: Dictionary) -> Variant:
	var t := branch_tier(c)
	if not t.is_empty() and t.get("skill") is Dictionary:
		return t.skill
	return reg.species(String(c.species_id)).get("skill")


## Base jobs this creature can take: species roles plus every tier reached.
func jobs_of(c: Dictionary) -> Array:
	var out: Array = (reg.species(String(c.species_id)).get("work_roles", []) as Array).duplicate()
	var br := String(c.get("evolution_branch", ""))
	if br != "":
		var tiers = tree_of(String(c.species_id)).get(br, [])
		for i in mini(int(c.evolution_stage), (tiers as Array).size()):
			for r in tiers[i].get("work_roles", []):
				if not out.has(r):
					out.append(r)
	return out


func perks_of(c: Dictionary) -> Array:
	var t := branch_tier(c)
	return (t.get("perks", []) as Array).duplicate() if not t.is_empty() else []


## Mount ability of the current form ({} = cannot be ridden).
func mount_of(c: Dictionary) -> Dictionary:
	var t := branch_tier(c)
	if not t.is_empty() and t.get("mount") is Dictionary:
		return t.mount
	return {}


func role_of(c: Dictionary) -> String:
	var t := branch_tier(c)
	return String(t.get("role", "")) if not t.is_empty() else ""


func _stage_bonus(c: Dictionary) -> float:
	var st := int(c.get("evolution_stage", 0))
	if st <= 0 or String(c.get("evolution_branch", "")) != "":
		return 0.0
	return float(reg.evolution_to_stage(String(c.species_id), st).get("stat_bonus", 0.0))


func _grow(c: Dictionary, base: float, key: String, trait_key: String) -> float:
	var g: Dictionary = reg.tune("growth_per_level", {})
	var lvl_mult := 1.0 + float(g.get(key, 0.0)) * float(int(c.level) - 1)
	var t := branch_tier(c)
	var form_mult := float((t.get("stat_mult", {}) as Dictionary).get(key, 1.0)) if not t.is_empty() else 1.0 + _stage_bonus(c)
	return base * lvl_mult * form_mult * (1.0 + _trait_sum(c, trait_key))


func max_health(c: Dictionary) -> int:
	return maxi(1, int(round(_grow(c, float(reg.species(String(c.species_id)).get("base_health", 5)), "health", "health"))))


func attack(c: Dictionary) -> int:
	return maxi(1, int(round(_grow(c, float(reg.species(String(c.species_id)).get("base_attack", 1)), "attack", "attack"))))


func defense(c: Dictionary) -> int:
	return maxi(0, int(round(_grow(c, float(reg.species(String(c.species_id)).get("base_defense", 0)), "defense", "defense"))))


func speed(c: Dictionary) -> float:
	return _grow(c, float(reg.species(String(c.species_id)).get("movement_speed", 4.0)), "speed", "speed")


func work_efficiency(c: Dictionary) -> float:
	return _grow(c, 1.0, "work", "work")


func stamina_max(c: Dictionary) -> int:
	# 4W-02C: one capacity pool (labour, skills, riding); the harness enlarges it, recovery and costs stay as they are.
	var g := _g4r()
	var pct := g.companion_stamina_bonus_pct() if g != null else 0
	return int(round(_grow(c, float(reg.tune("stamina_max", 100)), "stamina", "stamina") * float(100 + pct) / 100.0))


func stats(uid: String) -> Dictionary:
	var c := find(uid)
	if c.is_empty():
		return {}
	return {"max_hp": max_health(c), "attack": attack(c), "defense": defense(c), "speed": snappedf(speed(c), 0.01),
		"work": snappedf(work_efficiency(c), 0.01), "stamina_max": stamina_max(c), "level": int(c.level),
		"xp": int(c.experience), "xp_next": xp_to_next(int(c.level))}


## Grants XP once per source key (a defeated wild body, a finished work cycle,
## a region). Returns the number of levels gained, or -1 when refused.
func add_xp(uid: String, amount: int, source_key: String) -> int:
	var c := find(uid)
	if c.is_empty() or amount <= 0 or bool(c.permanent_death_status):
		return -1
	if source_key != "":
		var k := "%s|%s" % [uid, source_key]
		if xp_claims.has(k):
			return -1
		xp_claims[k] = true
	var max_lvl := int(reg.tune("max_level", 30))
	if int(c.level) >= max_lvl:
		return 0
	var old_max := max_health(c)
	amount = int(round(float(amount) * (1.0 + _trait_sum(c, "xp_gain"))))
	c.experience = int(c.experience) + amount
	var gained := 0
	while int(c.level) < max_lvl and int(c.experience) >= xp_to_next(int(c.level)):
		c.experience = int(c.experience) - xp_to_next(int(c.level))
		c.level = int(c.level) + 1
		gained += 1
	if int(c.level) >= max_lvl:
		c.experience = 0
	if gained > 0:
		c.health = mini(max_health(c), int(c.health) + (max_health(c) - old_max))
	return gained


func add_bond(uid: String, amount: int) -> int:
	var c := find(uid)
	if c.is_empty() or bool(c.permanent_death_status):
		return 0
	var mult := 1.0 + _trait_sum(c, "bond_gain")
	var before := int(c.bond)
	c.bond = clampi(int(c.bond) + int(round(float(amount) * mult)), 0, 100)
	if int(c.bond) >= 60:
		discover(String(c.species_id), "bonded")
	return int(c.bond) - before


# --- Capture (Stage 4) ----------------------------------------------------------------

## Estimated chance shown before a capture attempt.
func capture_chance(sid: String, device_id: String, hp: int, max_hp: int, wild_key: String, underwater := false) -> Dictionary:
	var s := reg.species(sid)
	var dev := reg.capture_device(device_id)
	if s.is_empty():
		return {"ok": false, "chance": 0.0, "reason": "Unknown creature"}
	if bool(s.get("guardian", false)) or bool(s.get("boss_summon", false)):
		return {"ok": false, "chance": 0.0, "reason": "%s cannot be captured" % String(s.display_name)}
	if not bool(s.get("capturable", false)):
		return {"ok": false, "chance": 0.0, "reason": "%s can only be observed for now" % String(s.display_name)}
	if dev.is_empty():
		return {"ok": false, "chance": 0.0, "reason": "No capture device"}
	if (bool(s.get("aquatic_only", false)) or underwater) and not bool(dev.get("aquatic", false)):
		return {"ok": false, "chance": 0.0, "reason": "Use an Aquatic Capture Module on aquatic creatures"}
	if captured_wild.has(wild_key):
		return {"ok": false, "chance": 0.0, "reason": "Already captured"}
	if hp <= 0:
		return {"ok": false, "chance": 0.0, "reason": "It is not alive"}
	var diff := float(s.get("capture_difficulty", 0.5))
	var hp_frac := clampf(float(hp) / maxf(1.0, float(max_hp)), 0.0, 1.0)
	var c := float(dev.get("base_chance", 0.4)) - diff * 0.6
	c += (1.0 - hp_frac) * float(reg.tune("capture_hp_weight", 0.45))
	c += float(trust.get(wild_key, 0)) / 100.0 * float(reg.tune("capture_bond_weight", 0.2))
	match String(s.temperament):
		"docile":
			c += 0.10
		"hostile":
			c -= 0.08
	if diff > float(dev.get("max_difficulty", 1.0)):
		c -= 0.25
	if int(wary.get(wild_key, 0)) > 0:
		c -= float(reg.tune("capture_wary_penalty", 0.15))
	c = clampf(c, 0.05, 0.95)
	return {"ok": true, "chance": snappedf(c, 0.01), "reason": ""}


## One attempt: uses one device whether it works or not. On success the wild
## creature becomes an owned instance (never twice for one wild key).
## Returns {ok, captured, uid, chance, reason}.
func attempt_capture(wild_key: String, sid: String, device_id: String, hp: int, max_hp: int, bag: Inventory,
		layer := "surface", underwater := false, at_ms := 0) -> Dictionary:
	var est := capture_chance(sid, device_id, hp, max_hp, wild_key, underwater)
	if not bool(est.ok):
		return {"ok": false, "captured": false, "uid": "", "chance": 0.0, "reason": String(est.reason)}
	if bag.count(device_id) < 1:
		return {"ok": false, "captured": false, "uid": "", "chance": est.chance, "reason": "No %s in your bag" % String(db.item(device_id).get("name", device_id)) if db else "No device"}
	if not has_room():
		return {"ok": false, "captured": false, "uid": "", "chance": est.chance, "reason": "Companion roster full (%d/%d)" % [living_count(), capacity()]}
	bag.remove({device_id: 1})
	var roll := _rand()
	if roll >= float(est.chance):
		wary[wild_key] = int(reg.tune("capture_wary_s", 20)) * 1000
		return {"ok": true, "captured": false, "uid": "", "chance": est.chance, "reason": "It broke free"}
	var uid := create_instance(sid, "captured", [], [], at_ms, layer)
	captured_wild[wild_key] = uid
	trust.erase(wild_key)
	wary.erase(wild_key)
	var c := find(uid)
	c.health = maxi(1, int(round(float(max_health(c)) * clampf(float(hp) / maxf(1.0, float(max_hp)), 0.25, 1.0))))
	return {"ok": true, "captured": true, "uid": uid, "chance": est.chance, "reason": ""}


# --- Taming (Stage 5) -------------------------------------------------------------------

## Feed a wild creature. Preferred food builds trust; at the species' trust
## threshold it becomes an owned instance. Returns {ok, trust, tamed, uid, reason}.
func feed_wild(wild_key: String, sid: String, item_id: String, bag: Inventory, at_ms := 0, layer := "surface") -> Dictionary:
	var s := reg.species(sid)
	if s.is_empty() or not bool(s.get("tameable", false)):
		return {"ok": false, "trust": 0, "tamed": false, "uid": "", "reason": "%s will not take food" % String(s.get("display_name", "It"))}
	if captured_wild.has(wild_key):
		return {"ok": false, "trust": 0, "tamed": false, "uid": "", "reason": "Already with you"}
	if item_id == "" or bag.count(item_id) < 1:
		return {"ok": false, "trust": int(trust.get(wild_key, 0)), "tamed": false, "uid": "", "reason": "No food in your bag"}
	var preferred := String(s.get("preferred_food", ""))
	var gain := int(reg.tune("trust_per_feed", 10)) if item_id == preferred else int(reg.tune("trust_per_feed", 10)) / 3
	var need := int(s.get("tame_trust_needed", reg.tune("tame_trust_default", 30)))
	var t := int(trust.get(wild_key, 0))
	if t + gain >= need and not has_room():
		return {"ok": false, "trust": t, "tamed": false, "uid": "", "reason": "Companion roster full (%d/%d)" % [living_count(), capacity()]}
	bag.remove({item_id: 1})
	discover(sid, "observed")
	t = mini(100, t + gain)
	trust[wild_key] = t
	if t < need:
		return {"ok": true, "trust": t, "tamed": false, "uid": "", "reason": ""}
	var uid := create_instance(sid, "tamed", [], [], at_ms, layer)
	captured_wild[wild_key] = uid
	trust.erase(wild_key)
	add_bond(uid, 20)
	return {"ok": true, "trust": need, "tamed": true, "uid": uid, "reason": ""}


# --- Companion actions (Stage 7) ----------------------------------------------------------

## Make a creature the one active companion. `legacy_following` = Lumen or
## Emberling currently follows (one follower at a time).
func set_active(uid: String, legacy_following: bool, region := "surface") -> String:
	var c := find(uid)
	if c.is_empty():
		return "No such creature"
	if bool(c.permanent_death_status):
		return "%s has died" % String(c.nickname)
	if String(c.active_status) == STATUS_DOWNED:
		return "%s is downed: let it recover first" % String(c.nickname)
	if String(c.active_status) == STATUS_BREEDING:
		return "%s is in the Breeding Habitat" % String(c.nickname)
	if legacy_following:
		return "Lumen or Emberling is following: send it to the ship first (one companion at a time)"
	var env := env_check(uid, region)
	if not bool(env.ok):
		return "%s cannot go out here: needs %s" % [String(c.nickname), ", ".join(env.missing_names)]
	if active_uid != "" and active_uid != uid:
		var prev := find(active_uid)
		if not prev.is_empty() and String(prev.active_status) == STATUS_ACTIVE:
			prev.active_status = STATUS_RESTING
	c.active_status = STATUS_ACTIVE
	c.assigned_role = ""
	active_uid = uid
	return ""


func recall(uid: String) -> String:
	var c := find(uid)
	if c.is_empty():
		return "No such creature"
	if String(c.active_status) in [STATUS_DEAD, STATUS_BREEDING]:
		return "%s cannot be recalled now" % String(c.nickname)
	if String(c.active_status) != STATUS_DOWNED:
		c.active_status = STATUS_RESTING
	c.assigned_role = ""
	if active_uid == uid:
		active_uid = ""
	return ""


func to_storage(uid: String) -> String:
	var c := find(uid)
	if c.is_empty() or String(c.active_status) in [STATUS_DEAD, STATUS_BREEDING, STATUS_DOWNED]:
		return "Not possible now"
	recall(uid)
	c.active_status = STATUS_STORAGE
	return ""


## Base work (one job at a time; the active companion cannot also work).
func assign_role(uid: String, role: String) -> String:
	var c := find(uid)
	if c.is_empty():
		return "No such creature"
	if not WORK_ROLES.has(role):
		return "Unknown job"
	if String(c.active_status) in [STATUS_DEAD, STATUS_DOWNED, STATUS_BREEDING]:
		return "%s cannot work now" % String(c.nickname)
	var roles: Array = reg.species(String(c.species_id)).get("companion_roles", [])
	if not roles.has(role):
		return "%s cannot do %s work" % [String(c.nickname), role.replace("_", " ")]
	if active_uid == uid:
		active_uid = ""
	c.active_status = STATUS_WORKER
	c.assigned_role = role
	c.work_ms = 0
	return ""


func feed_companion(uid: String, item_id: String, bag: Inventory) -> Dictionary:
	var c := find(uid)
	if c.is_empty() or bool(c.permanent_death_status):
		return {"ok": false, "reason": "No such creature"}
	if bag.count(item_id) < 1:
		return {"ok": false, "reason": "No %s in your bag" % item_id}
	bag.remove({item_id: 1})
	var preferred := String(reg.species(String(c.species_id)).get("preferred_food", ""))
	var t: Dictionary = reg.tune("bond", {})
	c.hunger = mini(100, int(c.hunger) + (45 if item_id == preferred else 20))
	c.morale = mini(100, int(c.morale) + (10 if item_id == preferred else 4))
	add_bond(uid, int(t.get("feed_preferred", 8)) if item_id == preferred else int(t.get("feed_other", 3)))
	return {"ok": true, "reason": "", "preferred": item_id == preferred}


# --- Environmental gear (Stage 12) --------------------------------------------------------

func profile(c: Dictionary) -> Dictionary:
	var base: Dictionary = reg.species(String(c.species_id)).get("environment_tolerance", {}).duplicate()
	for t in c.get("traits", []):
		var e := reg.trait_effect(String(t))
		for k in ["heat", "cold", "pressure", "toxic"]:
			if e.has(k):
				base[k] = int(base.get(k, 0)) + int(e[k])
		if bool(e.get("aquatic", false)):
			base["aquatic"] = true
	var gear := String(c.get("equipped_gear", ""))
	if gear != "":
		var g := reg.env_gear(gear)
		for k in ["heat", "cold", "pressure", "toxic"]:
			if g.has(k):
				base[k] = int(base.get(k, 0)) + int(g[k])
		if bool(g.get("aquatic", false)):
			base["aquatic"] = true
	return base


## Can this creature be out in `region`? Lists the gear that would fix it.
func env_check(uid: String, region_id: String) -> Dictionary:
	var c := find(uid)
	if c.is_empty():
		return {"ok": false, "missing": [], "missing_names": [], "hazards": []}
	var r := reg.region(region_id)
	if r.is_empty():
		return {"ok": true, "missing": [], "missing_names": [], "hazards": []}
	var p := profile(c)
	var missing: Array = []
	var hazards: Array = []
	if int(r.get("heat", 0)) > int(p.get("heat", 0)):
		hazards.append("heat")
		missing.append("companion_thermal_suit")
	if int(r.get("toxic", 0)) > int(p.get("toxic", 0)):
		hazards.append("toxic")
		missing.append("companion_toxic_filter" if int(r.get("toxic", 0)) >= 3 else "companion_rebreather")
	# 4W-02E: the Abyssal Companion Suit covers water pressure for whichever creature wears it out; it does not
	# teach swimming (the "water" check below is unchanged) and does nothing against heat, gas or cold.
	var g4r := _g4r()
	var sealed := g4r != null and g4r.companion_aquatic_safe()
	if int(r.get("pressure", 0)) > int(p.get("pressure", 0)) and not sealed:
		hazards.append("pressure")
		missing.append("pressure_pet_armor")
	if int(r.get("cold", 0)) > int(p.get("cold", 0)) + 1:
		hazards.append("cold")
		missing.append("adaptive_harness")
	if bool(r.get("aquatic", false)) and not bool(p.get("aquatic", false)):
		hazards.append("water")
		missing.append("companion_aquatic_harness")
	var names: Array = []
	for g in missing:
		names.append(String(db.item(String(g)).get("name", g)) if db else String(g))
	return {"ok": missing.is_empty(), "missing": missing, "missing_names": names, "hazards": hazards}


func equip_gear(uid: String, gear_id: String, bag: Inventory) -> String:
	var c := find(uid)
	if c.is_empty() or bool(c.permanent_death_status):
		return "No such creature"
	if not reg.is_env_gear(gear_id):
		return "That is not companion gear"
	if bag.count(gear_id) < 1:
		return "No %s in your bag" % String(db.item(gear_id).get("name", gear_id)) if db else "Not in bag"
	var old := String(c.equipped_gear)
	if old != "" and bag.space_for(old) < 1 and not (old == gear_id):
		return "Bag full: no room to take off the current gear"
	bag.remove({gear_id: 1})
	if old != "":
		bag.add(old, 1)
	c.equipped_gear = gear_id
	return ""


func unequip_gear(uid: String, bag: Inventory) -> String:
	var c := find(uid)
	if c.is_empty() or String(c.equipped_gear) == "":
		return "No gear to take off"
	if bag.space_for(String(c.equipped_gear)) < 1:
		return "Bag full"
	bag.add(String(c.equipped_gear), 1)
	c.equipped_gear = ""
	return ""


# --- Evolution (Stage 10) -------------------------------------------------------------------

## Options for the next evolution. Species with a tree branch at stage 0
## ({"branching": true, "options": [...]}, one per branch) and continue in the
## chosen branch; others (and creatures evolved linearly by a 4L build) keep
## the linear path. ctx.modules = built outpost module ids (habitat needs).
func evolution_status(uid: String, ctx: Dictionary = {}) -> Dictionary:
	var c := find(uid)
	if c.is_empty():
		return {"available": false, "reasons": ["No such creature"]}
	var tree := tree_of(String(c.species_id))
	var br := String(c.get("evolution_branch", ""))
	if not tree.is_empty() and (br != "" or int(c.evolution_stage) == 0):
		var opts: Array = []
		var branches: Array = BRANCHES if br == "" else [br]
		for b in branches:
			var tiers: Array = tree.get(b, [])
			var idx := int(c.evolution_stage) if br != "" else 0
			if idx >= tiers.size():
				continue
			opts.append(_tier_option(c, String(b), idx + 1, tiers[idx], ctx))
		if opts.is_empty():
			return {"available": false, "final": true, "branching": true, "reasons": ["Final form"], "options": []}
		var ready_any := false
		for o in opts:
			ready_any = ready_any or bool(o.ready)
		return {"available": true, "branching": true, "choose": br == "", "options": opts, "ready": ready_any,
			"reasons": [] if ready_any else (opts[0].reasons as Array), "to_stage": int(c.evolution_stage) + 1,
			"to_name": String(opts[0].to_name), "cost": opts[0].cost}
	var nxt := int(c.evolution_stage) + 1
	var o := reg.evolution_to_stage(String(c.species_id), nxt)
	if o.is_empty():
		return {"available": false, "final": true, "reasons": ["Final form"]}
	var reasons: Array = []
	if bool(c.permanent_death_status):
		reasons.append("Must be alive")
	if int(c.level) < int(o.min_level):
		reasons.append("Level %d/%d" % [int(c.level), int(o.min_level)])
	if int(c.bond) < int(o.min_bond):
		reasons.append("Bond %d/%d" % [int(c.bond), int(o.min_bond)])
	var research := String(o.get("research", "scanned"))
	if DISCOVERY.find(research) > discovery_rank(String(c.species_id)):
		reasons.append("Research: species must be %s" % research.to_upper())
	var ex = o.get("exposure")
	if ex is Dictionary:
		var have := int((c.exposure_ms as Dictionary).get(String(ex.region), 0))
		var need := int(ex.seconds) * 1000
		if have < need:
			reasons.append("Time in %s %ds/%ds" % [String(reg.region(String(ex.region)).get("label", ex.region)), have / 1000, int(ex.seconds)])
	return {"available": true, "ready": reasons.is_empty(), "reasons": reasons, "to_stage": nxt,
		"to_name": String(o.display_name), "cost": o.get("cost", [])}


func _tier_option(c: Dictionary, b: String, to_stage: int, t: Dictionary, ctx: Dictionary) -> Dictionary:
	var reasons: Array = []
	if bool(c.permanent_death_status):
		reasons.append("Must be alive")
	if int(c.level) < int(t.min_level):
		reasons.append("Level %d/%d" % [int(c.level), int(t.min_level)])
	if int(c.bond) < int(t.min_bond):
		reasons.append("Bond %d/%d" % [int(c.bond), int(t.min_bond)])
	var need_mod := String(t.get("requires_module", ""))
	if need_mod != "" and not (ctx.get("modules", outpost_modules) as Array).has(need_mod):
		reasons.append("Build a %s" % need_mod.replace("_", " ").capitalize())
	return {"branch": b, "role": String(t.role), "to_stage": to_stage, "form_id": String(t.form_id), "to_name": String(t.display_name),
		"cost": t.get("cost", []), "ready": reasons.is_empty(), "reasons": reasons, "stat_mult": t.get("stat_mult", {}),
		"skill": (t.skill as Dictionary).get("name", "") if t.get("skill") is Dictionary else "", "perks": t.get("perks", []),
		"work_roles": t.get("work_roles", []), "mount": t.get("mount")}


## Atomic: checks everything, removes the cost, then updates the same instance
## (same id, nickname, bond, XP, parentage). HP is restored to the new maximum.
## `branch` picks the branch on a branching species (required at stage 0;
## must match the chosen branch afterwards).
func evolve(uid: String, bag: Inventory, at_station: bool, branch := "", ctx: Dictionary = {}) -> String:
	var c := find(uid)
	var st := evolution_status(uid, ctx)
	if bool(st.get("branching", false)) and bool(st.get("available", false)):
		var opt: Dictionary = {}
		for o in st.options:
			if String(o.branch) == branch or (branch == "" and not bool(st.choose)):
				opt = o
		if opt.is_empty():
			return "Choose a branch: Combat, Worker or Exploration" if bool(st.choose) else "This creature is on the %s branch" % String(c.evolution_branch).capitalize()
		if not at_station:
			return "Evolve at the ship's Evolution Chamber (incubator bay)"
		if not bool(opt.ready):
			return "Not ready: " + ", ".join(opt.reasons)
		var needb := {}
		for cst in opt.cost:
			needb[String(cst.item_id)] = int(needb.get(String(cst.item_id), 0)) + int(cst.count)
		if not bag.can_remove(needb):
			var partsb := PackedStringArray()
			for k: String in needb:
				partsb.append("%d %s (have %d)" % [needb[k], String(db.item(k).get("name", k)) if db else k, bag.count(k)])
			return "Need " + ", ".join(partsb)
		bag.remove(needb)
		c.evolution_branch = String(opt.branch)
		c.evolution_stage = int(opt.to_stage)
		c.health = max_health(c)
		note_history(c, "Evolved: %s" % String(opt.to_name))
		discover(String(c.species_id), "evolved")
		return ""
	if not bool(st.get("available", false)):
		return String((st.get("reasons", ["Cannot evolve"]) as Array)[0])
	if not at_station:
		return "Evolve at the ship's Evolution Chamber (incubator bay)"
	if not bool(st.ready):
		return "Not ready: " + ", ".join(st.reasons)
	var need := {}
	for cst in st.cost:
		need[String(cst.item_id)] = int(need.get(String(cst.item_id), 0)) + int(cst.count)
	if not bag.can_remove(need):
		var parts := PackedStringArray()
		for k: String in need:
			parts.append("%d %s (have %d)" % [need[k], String(db.item(k).get("name", k)) if db else k, bag.count(k)])
		return "Need " + ", ".join(parts)
	bag.remove(need)
	c.evolution_stage = int(st.to_stage)
	c.health = max_health(c)
	note_history(c, "Evolved: %s" % String(st.to_name))
	discover(String(c.species_id), "evolved")
	return ""


# --- Eggs, nests, incubator (Stage 6) ----------------------------------------------------

func _new_egg(sid: String, source: String, parentage: Array = [], traits: Array = []) -> Dictionary:
	var s := reg.species(sid)
	var inc: Dictionary = s.get("incubation_requirements", {})
	var egg := {"egg_id": "egg4l_%d" % next_egg, "species_id": sid, "rarity": String(s.get("rarity", "common")),
		"parentage": parentage.duplicate(), "traits": traits.duplicate(), "habitat": String(inc.get("habitat", "standard")),
		"hatch_ms": int(inc.get("hatch_s", 90)) * 1000, "progress_ms": 0, "source": source,
		# Phase 4L-II: fixed at laying (reload cannot re-roll).
		"variant": absi(("egg4l_%d|%s" % [next_egg, sid]).hash()) % 4}
	next_egg += 1
	return egg


func nest_eggs(nest_id: String) -> int:
	return int((nests.get(nest_id, {}) as Dictionary).get("eggs", 0))


func take_nest_egg(nest_id: String) -> Dictionary:
	var n := reg.nest(nest_id)
	if n.is_empty() or not nests.has(nest_id):
		return {"ok": false, "reason": "Unknown nest"}
	var rec: Dictionary = nests[nest_id]
	if int(rec.eggs) <= 0:
		return {"ok": false, "reason": "The nest is empty (regrows in %ds)" % (int(rec.regen_ms) / 1000)}
	rec.eggs = int(rec.eggs) - 1
	if int(rec.regen_ms) <= 0:
		rec.regen_ms = int(n.get("regen_s", 300)) * 1000
	var egg := _new_egg(String(n.species_id), "nest:" + nest_id)
	eggs.append(egg)
	discover(String(n.species_id), "observed")
	return {"ok": true, "egg": egg, "reason": ""}


func has_module(m: String) -> bool:
	# An Advanced Incubator (outpost module) carries the aquatic and thermal modules.
	return (incubator.modules as Array).has(m) or (outpost_modules.has("advanced_incubator") and m in ["aquatic", "thermal"])


func breeding_ready() -> bool:
	return has_breeding_habitat or outpost_modules.has("breeding_habitat")


func install_incubator_module(item_id: String, bag: Inventory) -> String:
	var map := {"aquatic_incubator_module": "aquatic", "thermal_incubator_module": "thermal"}
	if not map.has(item_id):
		return "Not an incubator module"
	if has_module(map[item_id]):
		return "Already installed"
	if bag.count(item_id) < 1:
		return "No module in your bag"
	bag.remove({item_id: 1})
	(incubator.modules as Array).append(map[item_id])
	return ""


func insert_egg(egg_id: String) -> String:
	var idx := -1
	for i in eggs.size():
		if String(eggs[i].egg_id) == egg_id:
			idx = i
	if idx < 0:
		return "No such egg"
	var egg: Dictionary = eggs[idx]
	if String(egg.habitat) != "standard" and not has_module(String(egg.habitat)):
		return "Needs the %s incubator module" % String(egg.habitat).capitalize()
	var slots: Array = incubator.slots
	for i in slots.size():
		if slots[i] == null:
			slots[i] = egg
			eggs.remove_at(idx)
			return ""
	return "Incubator full"


func add_incubator_energy(bag: Inventory) -> String:
	if bag.count("battery") < 1:
		return "Needs a battery cell"
	bag.remove({"battery": 1})
	incubator.energy_ms = int(incubator.energy_ms) + int(reg.tune("incubator_energy_per_cell_s", 180)) * 1000
	return ""


func incubator_view() -> Array:
	var out: Array = []
	for e in incubator.slots:
		if e == null:
			out.append({})
		else:
			out.append({"egg_id": String(e.egg_id), "species_id": String(e.species_id),
				"remaining_s": maxi(0, (int(e.hatch_ms) - int(e.progress_ms)) / 1000), "ready": int(e.progress_ms) >= int(e.hatch_ms)})
	return out


## Hatched egg -> new instance. Stays in the slot (nothing lost) when the roster is full.
func claim_hatch(slot: int, at_ms := 0) -> Dictionary:
	var slots: Array = incubator.slots
	if slot < 0 or slot >= slots.size() or slots[slot] == null:
		return {"ok": false, "reason": "Empty slot"}
	var egg: Dictionary = slots[slot]
	if int(egg.progress_ms) < int(egg.hatch_ms):
		return {"ok": false, "reason": "Still incubating (%ds)" % ((int(egg.hatch_ms) - int(egg.progress_ms)) / 1000)}
	if not has_room():
		return {"ok": false, "reason": "Companion roster full (%d/%d): the hatchling waits in the incubator" % [living_count(), capacity()]}
	var uid := create_instance(String(egg.species_id), "hatched", egg.traits, egg.parentage, at_ms)
	find(uid)["variant"] = int(egg.get("variant", 0))
	slots[slot] = null
	add_bond(uid, 25)
	return {"ok": true, "uid": uid, "reason": ""}


# --- Breeding (Stage 11) -------------------------------------------------------------------

func install_breeding_habitat(bag: Inventory) -> String:
	if has_breeding_habitat:
		return "Breeding Habitat already built"
	if bag.count("breeding_habitat_kit") < 1:
		return "Need a Breeding Habitat Kit (craft it at the workbench)"
	bag.remove({"breeding_habitat_kit": 1})
	has_breeding_habitat = true
	return ""


func breeding_check(a_uid: String, b_uid: String, bag: Inventory, at_ship: bool) -> Dictionary:
	var a := find(a_uid)
	var b := find(b_uid)
	var reasons: Array = []
	if a.is_empty() or b.is_empty() or a_uid == b_uid:
		return {"ok": false, "reasons": ["Pick two different creatures"]}
	if not breeding.is_empty():
		reasons.append("The Breeding Habitat is busy")
	if not breeding_ready():
		reasons.append("Build a Breeding Habitat (workbench kit or outpost module)")
	if not at_ship:
		reasons.append("Breed at the ship or beside a Breeding Habitat")
	var ra = reg.species(String(a.species_id)).get("breeding_rules")
	if not (ra is Dictionary) or not (ra.compatible as Array).has(String(b.species_id)):
		reasons.append("%s and %s are not compatible" % [String(a.nickname), String(b.nickname)])
	else:
		for c in [a, b]:
			if bool(c.permanent_death_status) or String(c.active_status) in [STATUS_DOWNED, STATUS_BREEDING]:
				reasons.append("%s is not ready" % String(c.nickname))
			elif int(c.level) < int(ra.maturity_level):
				reasons.append("%s must reach level %d" % [String(c.nickname), int(ra.maturity_level)])
		var need := {}
		for f in ra.food:
			need[String(f.item_id)] = int(need.get(String(f.item_id), 0)) + int(f.count)
		if not bag.can_remove(need):
			reasons.append("Needs food: " + ", ".join(need.keys()))
	return {"ok": reasons.is_empty(), "reasons": reasons}


func start_breeding(a_uid: String, b_uid: String, bag: Inventory, at_ship: bool) -> String:
	var chk := breeding_check(a_uid, b_uid, bag, at_ship)
	if not bool(chk.ok):
		return String(chk.reasons[0])
	var a := find(a_uid)
	var b := find(b_uid)
	var ra: Dictionary = reg.species(String(a.species_id)).breeding_rules
	var need := {}
	for f in ra.food:
		need[String(f.item_id)] = int(need.get(String(f.item_id), 0)) + int(f.count)
	bag.remove(need)
	for c in [a, b]:
		if active_uid == String(c.unique_creature_id):
			active_uid = ""
		c.active_status = STATUS_BREEDING
		c.assigned_role = ""
	# The offspring is decided now (saved): reloading cannot re-roll it.
	var species_pick := String(a.species_id) if _rand() < 0.5 else String(b.species_id)
	breeding = {"parents": [a_uid, b_uid], "species_id": species_pick, "remaining_ms": int(reg.tune("breeding_s", 120)) * 1000,
		"traits": _inherit_traits(a, b)}
	return ""


func _inherit_traits(a: Dictionary, b: Dictionary) -> Array:
	var pool: Array = []
	for t in a.get("traits", []) + b.get("traits", []):
		if not pool.has(t):
			pool.append(t)
	var out: Array = []
	for t in pool:
		if _rand() < 0.5:
			out.append(t)
	if _rand() < float(reg.tune("trait_mutation_chance", 0.15)):
		var ids := reg.trait_ids()
		ids.sort()
		var pick := String(ids[int(_rand() * ids.size()) % ids.size()])
		if not out.has(pick):
			out.append(pick)
	return out.slice(0, int(reg.tune("max_traits", 3)))


## Remove the pair before the end: no egg, food is not returned.
func cancel_breeding() -> String:
	if breeding.is_empty():
		return "Nothing is breeding"
	for uid in breeding.parents:
		var c := find(String(uid))
		if not c.is_empty() and String(c.active_status) == STATUS_BREEDING:
			c.active_status = STATUS_RESTING
	breeding = {}
	return ""


# --- Needs, work, recovery (Stage 13 and the time base) ------------------------------------

## Advance time. ctx: {region, hardcore, at_ship}. Returns events.
func tick_ms(dt_ms: int, ctx: Dictionary = {}) -> Dictionary:
	var ev := {"hatch_ready": [], "egg_laid": "", "work": [], "downed_lost": [], "recovered": []}
	if dt_ms <= 0:
		return ev
	var region := String(ctx.get("region", "surface"))
	var t: Dictionary = reg.data.get("tuning", {})
	# Nests regrow.
	for nid: String in nests:
		var rec: Dictionary = nests[nid]
		if int(rec.regen_ms) > 0:
			rec.regen_ms = maxi(0, int(rec.regen_ms) - dt_ms)
			if int(rec.regen_ms) == 0:
				rec.eggs = mini(int(reg.nest(nid).get("eggs_max", 1)), int(rec.eggs) + 1)
				if int(rec.eggs) < int(reg.nest(nid).get("eggs_max", 1)):
					rec.regen_ms = int(reg.nest(nid).get("regen_s", 300)) * 1000
	# Wary timers.
	for k: String in wary.keys():
		wary[k] = int(wary[k]) - dt_ms
		if int(wary[k]) <= 0:
			wary.erase(k)
	# Incubator: progress only while it has energy.
	var has_egg := false
	for e in incubator.slots:
		if e != null and int(e.progress_ms) < int(e.hatch_ms):
			has_egg = true
	if has_egg and int(incubator.energy_ms) > 0:
		var run := mini(dt_ms, int(incubator.energy_ms))
		incubator.energy_ms = int(incubator.energy_ms) - run
		for e in incubator.slots:
			if e != null and int(e.progress_ms) < int(e.hatch_ms):
				e.progress_ms = mini(int(e.hatch_ms), int(e.progress_ms) + run)
				if int(e.progress_ms) >= int(e.hatch_ms):
					ev.hatch_ready.append(String(e.egg_id))
	# Breeding.
	if not breeding.is_empty():
		breeding.remaining_ms = int(breeding.remaining_ms) - dt_ms
		if int(breeding.remaining_ms) <= 0:
			var egg := _new_egg(String(breeding.species_id), "bred", breeding.parents, breeding.traits)
			eggs.append(egg)
			ev.egg_laid = String(egg.egg_id)
			for uid in breeding.parents:
				var p := find(String(uid))
				if not p.is_empty():
					p.active_status = STATUS_RESTING
			breeding = {}
	# Creatures.
	var minutes := float(dt_ms) / 60000.0
	for c in roster:
		if bool(c.permanent_death_status):
			continue
		var status := String(c.active_status)
		var rate := float(t.get("hunger_per_min_resting", 1.5))
		if status == STATUS_ACTIVE:
			rate = float(t.get("hunger_per_min_active", 6.0))
		elif status == STATUS_WORKER:
			rate = float(t.get("hunger_per_min_worker", 4.0))
		elif status == STATUS_STORAGE:
			rate = 0.0
		rate *= 1.0 + _trait_sum(c, "hunger_rate")
		# Whole hunger points; the fraction carries over in memory (not saved).
		var uidk := String(c.unique_creature_id)
		var acc := float(_hunger_acc.get(uidk, 0.0)) + rate * minutes
		var whole := int(floor(acc))
		_hunger_acc[uidk] = acc - float(whole)
		c.hunger = clampi(int(c.hunger) - whole, 0, 100)
		_recover_stamina(c, dt_ms, float(t.get("stamina_regen_per_s", 4.0)))
		_tick_morale(c, dt_ms)
		if status == STATUS_ACTIVE:
			var ex: Dictionary = c.exposure_ms
			ex[region] = int(ex.get(region, 0)) + dt_ms
			if not (c.regions_seen as Array).has(region):
				(c.regions_seen as Array).append(region)
				add_xp(String(c.unique_creature_id), int((t.get("xp", {}) as Dictionary).get("new_region", 30)), "region:" + region)
		elif status == STATUS_WORKER and String(c.assigned_role) != "" and int(c.hunger) > 0:
			var role := reg.work_role(String(c.assigned_role))
			var cycle := int(role.get("cycle_s", 0)) * 1000
			if cycle > 0:
				c.work_ms = int(c.work_ms) + work_units("role:" + String(c.unique_creature_id), dt_ms, work_efficiency(c))
				while int(c.work_ms) >= cycle:
					c.work_ms = int(c.work_ms) - cycle
					ev.work.append({"uid": String(c.unique_creature_id), "item_id": String(role.item_id)})
		elif status == STATUS_DOWNED:
			c.downed_ms = int(c.downed_ms) + dt_ms
			if int(c.downed_ms) >= int(t.get("downed_recover_s", 45)) * 1000:
				if bool(ctx.get("hardcore", false)):
					_kill(c)
					ev.downed_lost.append(String(c.unique_creature_id))
				else:
					c.active_status = STATUS_RESTING
					c.health = maxi(1, int(float(max_health(c)) * float(t.get("downed_revive_hp_fraction", 0.4))))
					c.downed_ms = 0
					ev.recovered.append(String(c.unique_creature_id))
	return ev


## Passive recovery: everything but a downed companion, a quarter as fast when starving. A physics frame is worth a
## fraction of a point, so thousandths carry over in memory until they make a whole one; none are kept at the cap or
## across a load. A ridden mount is excluded: riding has its own drain and rest rule in the scene.
func _recover_stamina(c: Dictionary, dt_ms: int, per_s: float) -> void:
	var uid := String(c.unique_creature_id)
	if String(c.active_status) == STATUS_DOWNED or uid == ridden_uid:
		return
	var cap := stamina_max(c)
	if int(c.stamina) >= cap:
		c.stamina = cap
		_stamina_acc.erase(uid)
		return
	var rate := per_s * (0.25 if int(c.hunger) == 0 else 1.0)
	var acc := int(_stamina_acc.get(uid, 0)) + int(round(rate * float(dt_ms)))
	_stamina_acc[uid] = acc % 1000
	c.stamina = mini(cap, int(c.stamina) + acc / 1000)


## Fed well enough for care to lift morale.
func fed_for_care(c: Dictionary) -> bool:
	return int(c.hunger) > int(reg.tune("morale_care_hunger_min", 50))


## Morale over simulated time: a starving companion loses it, a fed and resting one gets it back. Storage and downed
## are suspended (nothing changes), the dead never reach here. Whole millionths carry over in memory; a load drops
## the carry (under one point either way).
func _tick_morale(c: Dictionary, dt_ms: int) -> void:
	var uid := String(c.unique_creature_id)
	var status := String(c.active_status)
	var per_s := 0.0
	if status != STATUS_STORAGE and status != STATUS_DOWNED:
		if int(c.hunger) == 0:
			per_s = -float(reg.tune("morale_decay_per_s", 0.1))
		elif status == STATUS_RESTING and fed_for_care(c):
			per_s = float(reg.tune("morale_recovery_per_s", 0.2))
	if per_s == 0.0:
		return
	if (per_s > 0.0 and int(c.morale) >= 100) or (per_s < 0.0 and int(c.morale) <= 0):
		_morale_acc.erase(uid)
		return
	var step := int(round(per_s * 1000.0)) * dt_ms
	var acc := int(_morale_acc.get(uid, 0))
	if (acc > 0) != (step > 0):
		acc = 0
	acc += step
	_morale_acc[uid] = acc % 1000000
	c.morale = clampi(int(c.morale) + acc / 1000000, 0, 100)


## Whole milliseconds of work done in `dt_ms` at `rate` (to 1/10000). The part millisecond carries to the next frame,
## so the total does not depend on the frame rate. Runtime only: a load loses under 1 ms per task, never gains.
func work_units(key: String, dt_ms: int, rate: float) -> int:
	var total := int(_work_acc.get(key, 0)) + dt_ms * int(round(rate * 10000.0))
	_work_acc[key] = total % 10000
	return total / 10000


func _clear_carries() -> void:
	_stamina_acc.clear()
	_morale_acc.clear()
	_work_acc.clear()


## Work output lands in `into` (the ship locker); XP per finished cycle only.
func deliver_work(events: Array, into: Inventory) -> Array:
	var done: Array = []
	for w in events:
		var item := String(w.item_id)
		if item == "" or into.space_for(item) < 1:
			continue
		into.add(item, 1)
		var c := find(String(w.uid))
		if not c.is_empty():
			var xpv := int((reg.tune("xp", {}) as Dictionary).get("work_cycle", 20))
			add_xp(String(c.unique_creature_id), xpv, "")
		done.append(w)
	return done


func damage(uid: String, amount: int) -> String:
	var c := find(uid)
	if c.is_empty() or bool(c.permanent_death_status) or String(c.active_status) == STATUS_DOWNED:
		return ""
	var dmg := _after_suit(uid, maxi(1, amount - defense(c) / 2))
	c.health = maxi(0, int(c.health) - dmg)
	if int(c.health) == 0:
		c.active_status = STATUS_DOWNED
		c.downed_ms = 0
		if active_uid == uid:
			active_uid = ""
		return "downed"
	return "hit"


## The Abyssal Companion Suit, applied once after defence, to the companion that is out. Hundredths carry over like the
## harness, but start at 99 (round up): the first hit always lands and a load can only cost the player, never shield.
func _after_suit(uid: String, amount: int) -> int:
	var g := _g4r()
	var pct := g.companion_armor_pct() if g != null else 0
	if pct <= 0 or not _is_out(uid):
		return amount
	var total := amount * (100 - pct) + int(_armor_acc.get(uid, 99))
	_armor_acc[uid] = total % 100
	return total / 100


## Revive a downed companion on the spot (E beside it).
func revive(uid: String) -> String:
	var c := find(uid)
	if c.is_empty() or String(c.active_status) != STATUS_DOWNED:
		return "Not downed"
	c.active_status = STATUS_RESTING
	c.downed_ms = 0
	c.health = maxi(1, int(float(max_health(c)) * float(reg.tune("downed_revive_hp_fraction", 0.4))))
	return ""


func _kill(c: Dictionary) -> void:
	c.permanent_death_status = true
	c.active_status = STATUS_DEAD
	c.assigned_role = ""
	c.health = 0
	if active_uid == String(c.unique_creature_id):
		active_uid = ""


func bind_guardian4r(g4r: GuardianProgression4R) -> void:
	_g4r_ref = weakref(g4r) if g4r != null else null


func _g4r() -> GuardianProgression4R:
	return _g4r_ref.get_ref() as GuardianProgression4R if _g4r_ref != null else null


## True for the one companion that is out: the "active companion" the Guardian items name.
func _is_out(uid: String) -> bool:
	return String(find(uid).get("active_status", "")) == STATUS_ACTIVE


## One attack of this companion, in the integer damage units of `apply_shot`. The harness percentage is kept in
## hundredths per creature and paid out when it reaches a whole point (floor with carry), so any run of hits stays at or
## below the exact bonus. The carry is not saved: a load can lose under one point, never gain one.
func outgoing_damage(uid: String, amount: int) -> int:
	var g := _g4r()
	var pct := g.companion_damage_bonus_pct() if g != null else 0
	if pct <= 0 or amount <= 0 or not _is_out(uid):
		return amount
	var total := amount * (100 + pct) + int(_damage_acc.get(uid, 0))
	_damage_acc[uid] = total % 100
	return total / 100


## Spend stamina on a skill; false when too tired.
func use_stamina(uid: String) -> bool:
	var c := find(uid)
	var cost := int(reg.tune("skill_stamina_cost", 20))
	if c.is_empty() or int(c.stamina) < cost:
		return false
	c.stamina = int(c.stamina) - cost
	add_bond(uid, int((reg.tune("bond", {}) as Dictionary).get("skill_use", 1)))
	return true


# --- Save ------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"next_uid": next_uid, "next_egg": next_egg, "rng_state": rng_state, "discovery": discovery.duplicate(),
		"roster": roster.duplicate(true), "active_uid": active_uid, "roster_modules": roster_modules,
		"eggs": eggs.duplicate(true), "incubator": incubator.duplicate(true), "nests": nests.duplicate(true),
		"trust": trust.duplicate(), "wary": wary.duplicate(), "captured_wild": captured_wild.duplicate(),
		"xp_claims": xp_claims.keys(), "breeding": breeding.duplicate(true), "has_breeding_habitat": has_breeding_habitat}


static func _is_int(v) -> bool:
	return v is int or (v is float and is_finite(v) and float(int(v)) == v)


## Strict: true and applied, or false and nothing changed.
func restore(d: Variant) -> bool:
	if not d is Dictionary:
		return false
	var keys := ["next_uid", "next_egg", "rng_state", "discovery", "roster", "active_uid", "roster_modules", "eggs",
		"incubator", "nests", "trust", "wary", "captured_wild", "xp_claims", "breeding", "has_breeding_habitat"]
	for k in d:
		if not keys.has(k):
			return false
	for k in keys:
		if not d.has(k):
			return false
	for k in ["next_uid", "next_egg", "rng_state", "roster_modules"]:
		if not _is_int(d[k]) or int(d[k]) < 0:
			return false
	if not (d.discovery is Dictionary and d.roster is Array and d.active_uid is String and d.eggs is Array
			and d.incubator is Dictionary and d.nests is Dictionary and d.trust is Dictionary and d.wary is Dictionary
			and d.captured_wild is Dictionary and d.xp_claims is Array and d.breeding is Dictionary and d.has_breeding_habitat is bool):
		return false
	for sid in d.discovery:
		if not reg.has_species(String(sid)) or not DISCOVERY.has(String(d.discovery[sid])):
			return false
	var seen := {}
	var max_n := 0
	for c in d.roster:
		if not c is Dictionary:
			return false
		for k in c:
			if not INSTANCE_KEYS.has(k) and not OPT_INSTANCE_DEFAULTS.has(k):
				return false
		if not _valid_opt_fields(c):
			return false
		for k in INSTANCE_KEYS:
			if not c.has(k):
				return false
		var uid := String(c.unique_creature_id)
		if not uid.begins_with("cr_") or seen.has(uid) or not reg.has_species(String(c.species_id)):
			return false
		seen[uid] = true
		max_n = maxi(max_n, int(uid.substr(3)))
		if not STATUSES.has(String(c.active_status)):
			return false
		for k in ["level", "experience", "evolution_stage", "health", "hunger", "stamina", "morale", "bond", "discovered_at", "work_ms", "downed_ms"]:
			if not _is_int(c[k]) or int(c[k]) < 0:
				return false
		if int(c.level) < 1 or int(c.level) > int(reg.tune("max_level", 30)) or int(c.bond) > 100 or int(c.hunger) > 100 or int(c.morale) > 100:
			return false
		if int(c.evolution_stage) > 0 and String(c.get("evolution_branch", "")) == "" \
				and reg.evolution_to_stage(String(c.species_id), int(c.evolution_stage)).is_empty():
			return false
		if not (c.traits is Array and c.parentage is Array and c.exposure_ms is Dictionary and c.regions_seen is Array
				and c.permanent_death_status is bool and c.equipped_gear is String and c.nickname is String):
			return false
		if String(c.equipped_gear) != "" and not reg.is_env_gear(String(c.equipped_gear)):
			return false
		for tr in c.traits:
			if not reg.trait_ids().has(String(tr)):
				return false
		if bool(c.permanent_death_status) != (String(c.active_status) == STATUS_DEAD):
			return false
		if String(c.assigned_role) != "" and not WORK_ROLES.has(String(c.assigned_role)):
			return false
	if int(d.next_uid) <= max_n:
		return false
	var active_count := 0
	for c in d.roster:
		if String(c.active_status) == STATUS_ACTIVE:
			active_count += 1
	if active_count > 1:
		return false
	if String(d.active_uid) != "":
		var found := false
		for c in d.roster:
			if String(c.unique_creature_id) == String(d.active_uid) and String(c.active_status) == STATUS_ACTIVE:
				found = true
		if not found:
			return false
	elif active_count > 0:
		return false
	if int(d.roster_modules) > int(reg.tune("roster_max_modules", 3)):
		return false
	for e in d.eggs:
		if not _valid_egg(e):
			return false
	var inc: Dictionary = d.incubator
	if not (inc.has("slots") and inc.slots is Array and inc.has("energy_ms") and _is_int(inc.energy_ms) and inc.has("modules") and inc.modules is Array):
		return false
	for e in inc.slots:
		if e != null and not _valid_egg(e):
			return false
	for nid in d.nests:
		if reg.nest(String(nid)).is_empty() or not d.nests[nid] is Dictionary:
			return false
	for k in d.captured_wild:
		if not seen.has(String(d.captured_wild[k])) and not String(d.captured_wild[k]).begins_with("cr_"):
			return false
	if not d.breeding.is_empty():
		var br: Dictionary = d.breeding
		if not (br.has("parents") and br.parents is Array and br.parents.size() == 2 and br.has("remaining_ms") and _is_int(br.remaining_ms)
				and br.has("species_id") and reg.has_species(String(br.species_id)) and br.has("traits") and br.traits is Array):
			return false
		for uid in br.parents:
			if not seen.has(String(uid)):
				return false
	# Commit.
	_clear_carries()
	next_uid = int(d.next_uid)
	next_egg = int(d.next_egg)
	rng_state = int(d.rng_state)
	discovery = d.discovery.duplicate()
	roster = d.roster.duplicate(true)
	for c in roster:
		for k: String in OPT_INSTANCE_DEFAULTS:
			if not c.has(k):
				c[k] = OPT_INSTANCE_DEFAULTS[k].duplicate() if OPT_INSTANCE_DEFAULTS[k] is Array else OPT_INSTANCE_DEFAULTS[k]
		c.generation = int(c.generation)
		c.variant = int(c.variant)
		for k in ["level", "experience", "evolution_stage", "health", "hunger", "stamina", "morale", "bond", "discovered_at", "work_ms", "downed_ms"]:
			c[k] = int(c[k])
		var ex := {}
		for r in c.exposure_ms:
			ex[String(r)] = int(c.exposure_ms[r])
		c.exposure_ms = ex
	active_uid = String(d.active_uid)
	roster_modules = int(d.roster_modules)
	eggs = d.eggs.duplicate(true)
	incubator = d.incubator.duplicate(true)
	incubator.energy_ms = int(incubator.energy_ms)
	for e in eggs + incubator.slots:
		if e != null:
			e.hatch_ms = int(e.hatch_ms)
			e.progress_ms = int(e.progress_ms)
	var base_slots := int(reg.tune("incubator_base_slots", 2))
	while (incubator.slots as Array).size() < base_slots:
		(incubator.slots as Array).append(null)
	nests = {}
	for n in reg.nests():
		nests[String(n.nest_id)] = {"eggs": int(n.get("eggs_max", 1)), "regen_ms": 0}
	for nid in d.nests:
		nests[String(nid)] = {"eggs": int(d.nests[nid].get("eggs", 0)), "regen_ms": int(d.nests[nid].get("regen_ms", 0))}
	trust = {}
	for k in d.trust:
		trust[String(k)] = int(d.trust[k])
	wary = {}
	for k in d.wary:
		wary[String(k)] = int(d.wary[k])
	captured_wild = d.captured_wild.duplicate()
	xp_claims = {}
	for k in d.xp_claims:
		xp_claims[String(k)] = true
	breeding = d.breeding.duplicate(true)
	if not breeding.is_empty():
		breeding.remaining_ms = int(breeding.remaining_ms)
	has_breeding_habitat = bool(d.has_breeding_habitat)
	return true


## Phase 4L-II optional instance fields: absent is fine (4L save), present
## must be well-formed.
func _valid_opt_fields(c: Dictionary) -> bool:
	if c.has("evolution_branch"):
		var br = c.evolution_branch
		if not br is String or (br != "" and not BRANCHES.has(br)):
			return false
		if br != "":
			var tiers = tree_of(String(c.species_id)).get(br, [])
			if not tiers is Array or int(c.evolution_stage) < 1 or int(c.evolution_stage) > (tiers as Array).size():
				return false
	if c.has("generation") and (not _is_int(c.generation) or int(c.generation) < 0 or int(c.generation) > int(reg.tune("breeding_generation_max", 99))):
		return false
	if c.has("variant") and (not _is_int(c.variant) or int(c.variant) < 0 or int(c.variant) > 3):
		return false
	if c.has("saddle") and (not c.saddle is String or (c.saddle != "" and not (reg.data.get("mount_gear", {}) as Dictionary).has(c.saddle))):
		return false
	if c.has("job") and (not c.job is String or (c.job != "" and not BASE_JOBS.has(c.job))):
		return false
	if c.has("history"):
		if not c.history is Array or (c.history as Array).size() > 12:
			return false
		for h in c.history:
			if not h is String:
				return false
	return true


func _valid_egg(e: Variant) -> bool:
	if not e is Dictionary:
		return false
	for k in ["egg_id", "species_id", "rarity", "parentage", "traits", "habitat", "hatch_ms", "progress_ms", "source"]:
		if not e.has(k):
			return false
	return reg.has_species(String(e.species_id)) and _is_int(e.hatch_ms) and _is_int(e.progress_ms) \
		and int(e.progress_ms) >= 0 and int(e.progress_ms) <= int(e.hatch_ms) and e.traits is Array and e.parentage is Array
