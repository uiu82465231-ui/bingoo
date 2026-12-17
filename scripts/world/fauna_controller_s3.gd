class_name FaunaControllerS3
extends RefCounted
## Sprint 3 alien fauna spawner (scene side). Owned by FrontierController, which calls `rebalance(centre_chunk)` whenever the resident
## chunk set changes and `tick(delta)` every frame. Uses its OWN spawn list and cap (SurvivalS3Data `fauna_tuning.max_total`), so the
## original wildlife counts (MAX_WILDLIFE_TOTAL) are untouched.
##
## Which animals exist is a pure function of (world seed, resident chunks, stream centre): FaunaS3.plan_chunk per chunk, the nearest
## chunks first (WorldWrap.chunk_dist2, so a seam does not hide the animals on the far side), whole packs only. Bodies are children of
## their chunk root (canonical chunk frame; the root carries the image offset), so they unload with their chunk and never need the
## world-wrap shift. A kill is a HarvestState capture: the animal stays hidden until its respawn timer ends and is never duplicated.

const RECHECK_S := 2.0

var host: Node = null
var frontier: Node = null
var sdata: SurvivalS3Data
var _recheck := 0.0
var spawned_total := 0
var last_plan: Array = []         # diagnostics: [{id, species, chunk}] currently wanted


func _init(p_host: Node = null, p_frontier: Node = null, p_data: SurvivalS3Data = null) -> void:
	host = p_host
	frontier = p_frontier
	sdata = p_data if p_data != null else SurvivalS3Data.load_default()


func tick(delta: float) -> void:
	if host == null or frontier == null or ModalFreeze.frozen_host(host):
		return
	_recheck += delta
	if _recheck < RECHECK_S:
		return
	_recheck = 0.0
	var centre := Vector2i.ZERO
	if host.get("player") != null:
		centre = FrontierState.world_to_chunk(WorldWrap.wrap_pos((host.player as Node3D).global_position))
	rebalance(centre)


## Spawns the wanted animals and frees the ones that lost their place (or whose kill record has expired, so they come back).
func rebalance(centre: Vector2i) -> void:
	if host == null or frontier == null or host.get("state") == null:
		return
	var gs = host.state
	var seed_v: int = int(gs.frontier.world_seed)
	var cap := LifeDensityS11.scale_count(int(sdata.fauna_tune("max_total", 3)))   # Sprint 11: global life_density
	var respawn := int(sdata.fauna_tune("respawn_ms", 900000))
	var cand: Array = []
	for k: String in frontier.resident:
		var rec: Dictionary = frontier.resident[k]
		var spec: Dictionary = rec.spec
		var c := Vector2i(int(spec.get("cx", 0)), int(spec.get("cz", 0)))
		var plan := FaunaS3.plan_chunk(spec, seed_v, sdata)
		if plan.is_empty():
			continue
		cand.append([WorldWrap.chunk_dist2(centre, c), k, plan])
	cand.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else String(a[1]) < String(b[1]))
	var want := {}
	var total := 0
	last_plan = []
	for row in cand:
		var plan: Array = row[2]
		if total + plan.size() > cap:
			continue
		total += plan.size()
		for sp: Dictionary in plan:
			want[String(sp.id)] = [String(row[1]), sp]
			last_plan.append({"id": String(sp.id), "species": String(sp.species), "chunk": String(row[1])})
	# free what is no longer wanted, or what has respawned (dead body whose kill record is gone)
	for k: String in frontier.resident:
		var rec: Dictionary = frontier.resident[k]
		var keep: Array = []
		for b in rec.get("fauna_s3", []):
			if not is_instance_valid(b):
				continue
			var body := b as FaunaBodyS3
			var dead: bool = body.hp <= 0
			var recorded: bool = gs.res4j.is_creature_defeated(body.stable_loot_id)
			if want.has(body.spawn_id) and not (dead and not recorded):
				keep.append(body)
			else:
				body.queue_free()
		rec["fauna_s3"] = keep
	for sid in want:
		var k: String = want[sid][0]
		var rec: Dictionary = frontier.resident[k]
		var have := false
		for b in rec.get("fauna_s3", []):
			if (b as FaunaBodyS3).spawn_id == sid:
				have = true
		if have:
			continue
		var sp: Dictionary = want[sid][1]
		if gs.res4j.is_creature_defeated("loot_fs3_" + String(sp.id)):
			continue
		var body := spawn_body(rec.root, sp, respawn)
		if body != null:
			(rec["fauna_s3"] as Array).append(body)


## One animal under `parent` (a chunk root, or a test node). Returns null for an unknown species.
func spawn_body(parent: Node3D, sp: Dictionary, respawn_ms := 120000) -> FaunaBodyS3:
	var sid := String(sp.species)
	if not sdata.has_fauna(sid):
		return null
	var body := FaunaBodyS3.new()
	body.respawn_ms = respawn_ms
	body.setup(host, sp, sdata.fauna(sid), sid)
	parent.add_child(body)
	body._snap_ground()
	spawned_total += 1
	return body


func bodies() -> Array:
	var out: Array = []
	if frontier == null:
		return out
	for k: String in frontier.resident:
		for b in frontier.resident[k].get("fauna_s3", []):
			if is_instance_valid(b):
				out.append(b)
	return out


func debug() -> Dictionary:
	var rows: Array = []
	for b: FaunaBodyS3 in bodies():
		rows.append({"id": b.spawn_id, "species": b.fauna_id, "hp": b.hp, "state": b.brain.state_name(), "pos": b.position})
	return {"alive": rows.size(), "spawned_total": spawned_total, "plan": last_plan.size(), "bodies": rows}
