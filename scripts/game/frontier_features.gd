class_name FrontierFeatures
extends RefCounted
## Phase 4T: deterministic terrain features for Seeded Frontier chunks (no scene nodes).
##
## The legacy chunk spec (FrontierState.generate_chunk_spec, GENERATOR_VERSION 1) is left exactly
## as it was: resource nodes, harvest nodes, wildlife, ponds, roads and landmarks keep their IDs and
## positions. Features are an extra layer (FEATURE_VERSION 1) placed only where that legacy content
## leaves room, keyed by (world seed, cx, cz):
##   moss_clearing, root_corridor, crystal_ridge, shallow_stream, rocky_ravine,
##   elevated_plateau, biolum_grove, ruin_pocket
## Each feature carries collider boxes and ramps (walkable geometry), shallow water strips,
## waterfalls, decorative sprites, extra resource nodes ("fxn_*"), discovery points ("dsc_*") and
## optional shortcuts ("sc_*", opened by a tool or by hand). Decorative legacy props (flora, plain
## trees, low rocks) inside a feature footprint are hidden; landmarks never are.
## A feature whose footprint overlaps a player structure is suppressed (see ExplorationState4T).

const FEATURE_VERSION := 1
const VARIANTS := ["moss_clearing", "root_corridor", "crystal_ridge", "shallow_stream",
	"rocky_ravine", "elevated_plateau", "biolum_grove", "ruin_pocket"]
## Variant weights per biome (a chunk with no fitting footprint gets no feature).
const BIOME_VARIANTS := {
	"giant_root_forest": [["root_corridor", 4], ["moss_clearing", 3], ["elevated_plateau", 2], ["biolum_grove", 2], ["ruin_pocket", 1]],
	"biolum_wetlands": [["shallow_stream", 4], ["biolum_grove", 3], ["moss_clearing", 2], ["ruin_pocket", 1]],
	"crystal_highlands": [["crystal_ridge", 4], ["rocky_ravine", 3], ["elevated_plateau", 2], ["ruin_pocket", 1]],
	# Sprint 12A Crater Plains: open regolith shapes only (no groves, streams or root corridors).
	# (no plateau: it carries a tree and a waterfall). Only 1 Crater Plains chunk in 3 gets a feature (CRATER_FEATURE_ONE_IN).
	"crater_plains": [["rocky_ravine", 3], ["ruin_pocket", 2]],
}
const CRATER_FEATURE_ONE_IN := 3
## Footprint size (x, z) in metres per variant.
const FOOTPRINT := {
	"moss_clearing": Vector2(4.6, 3.6), "root_corridor": Vector2(7.0, 3.4), "crystal_ridge": Vector2(5.4, 3.6),
	"shallow_stream": Vector2(7.0, 3.0), "rocky_ravine": Vector2(6.4, 3.6), "elevated_plateau": Vector2(6.0, 3.6),
	"biolum_grove": Vector2(4.4, 3.4), "ruin_pocket": Vector2(5.0, 3.6),
}
## Legacy prop kinds that are landmarks: never hidden, footprints keep clear of them.
const LANDMARK_PROPS := ["giant_tree", "root_arch", "spring_landmark", "crystal_spire", "trail_lamp"]

## The 12 discovery types (Phase 4T): display name, codex line and claim condition.
## cond: "" | "flashlight" (light on), "rain" (alien rain or spore wind active), "cutting"/"mining"
## (tool tier >= 1), "dive" (explorer diving).
const DISCOVERY_TYPES := {
	"expedition_cache": {"name": "Abandoned Expedition Cache", "cond": "", "codex": "Supplies left by an earlier survey team."},
	"ancient_inscription": {"name": "Ancient Inscription", "cond": "flashlight", "codex": "Glyphs that only show under a lamp."},
	"rare_mineral": {"name": "Rare Mineral Deposit", "cond": "mining", "codex": "A crystal seam that needs a mining tool."},
	"hidden_cave": {"name": "Hidden Cave Entrance", "cond": "", "codex": "A fissure that marks a cave route on the map."},
	"guardian_trace": {"name": "Guardian Trace", "cond": "", "codex": "Marks left by one of the three Planet Guardians."},
	"creature_habitat": {"name": "Creature Habitat", "cond": "", "codex": "Where local wildlife feeds and shelters."},
	"lost_equipment": {"name": "Lost Equipment", "cond": "", "codex": "Gear dropped on an old expedition route."},
	"ancient_tech": {"name": "Ancient Technology Fragment", "cond": "", "codex": "A relic of the Forgotten Civilization."},
	"waterfall_passage": {"name": "Waterfall Passage", "cond": "", "codex": "A curtain of falling water over a ledge."},
	"scenic_landmark": {"name": "Scenic Overlook", "cond": "", "codex": "A high point with a view across the Frontier."},
	"weather_resource": {"name": "Weather Bloom", "cond": "rain", "codex": "Spores that only open in rain or spore wind."},
	"research_specimen": {"name": "Research Specimen", "cond": "", "codex": "A living sample worth cataloguing."},
}
## Rewards per tier (tier 1 near the gate, 3 far out). Never a Guardian Core or Guardian material.
const REWARDS := {
	"expedition_cache": [{"trail_ration": 1, "water_clean": 1}, {"trail_ration": 2, "battery": 1}, {"trail_ration": 2, "battery": 2, "medpatch": 1}],
	"ancient_inscription": [{"crystal_fragment": 1}, {"crystal_fragment": 2}, {"crystal_fragment": 2, "ancient_circuit": 1}],
	"rare_mineral": [{"ore_violet": 2}, {"ore_violet": 3, "crystal_fragment": 1}, {"ore_violet": 4, "crystal_fragment": 2}],
	"hidden_cave": [{"battery": 1}, {"battery": 1}, {"battery": 2}],
	"guardian_trace": [{}, {}, {}],
	"creature_habitat": [{"creature_feed_pellet": 2}, {"creature_feed_pellet": 3}, {"creature_feed_pellet": 4}],
	"lost_equipment": [{"repair_kit": 1}, {"repair_kit": 1, "medpatch": 1}, {"steel_plate": 2, "medpatch": 1}],
	"ancient_tech": [{"proto_tech_fragment": 1}, {"proto_tech_fragment": 1, "ancient_circuit": 1}, {"proto_tech_fragment": 2, "ancient_circuit": 1}],
	"waterfall_passage": [{"water_clean": 2}, {"water_clean": 2, "lumina_sap": 1}, {"water_clean": 3, "lumina_sap": 2}],
	"scenic_landmark": [{"fruit_forest": 1}, {"fruit_forest": 2}, {"fruit_forest": 2, "battery": 1}],
	"weather_resource": [{"wetland_pollen": 1, "spore_dust": 1}, {"wetland_pollen": 2, "spore_dust": 1}, {"wetland_pollen": 2, "spore_dust": 2}],
	"research_specimen": [{"bio_filament": 1}, {"bio_filament": 2}, {"bio_filament": 2, "luminous_tissue": 1}],
}
## Guardian trace target by biome (the clue tells where to prepare).
const TRACE_GUARDIAN := {"giant_root_forest": "vespara", "crystal_highlands": "kryolith", "biolum_wetlands": "neravoss"}
const TRACE_TEXT := {
	"vespara": "Brood-silk on the roots: Vespara hunts in the Giant Root Forest nest. Bring fire and antidote.",
	"kryolith": "Shattered crystal plates: Kryolith walks the Crystal Highlands. Bring a mining tool and resonance gear.",
	"neravoss": "Scale marks at the water line: Neravoss waits in the Crystal Abyss. Bring oxygen and pressure gear.",
}


static func _h(cx: int, cz: int, s: int, salt: int) -> int:
	return FrontierState._hash_i(cx, cz, s, salt)


static func _hf(cx: int, cz: int, s: int, salt: int) -> float:
	return FrontierState._hash_f(cx, cz, s, salt)


## Reward tier from the chunk's distance to the Frontier gate (chunks).
static func tier_for(cx: int, cz: int) -> int:
	var d := maxi(absi(cx), absi(cz))
	return clampi(1 + d / 3, 1, 3)


static func _pick_variant(biome: String, cx: int, cz: int, s: int) -> String:
	var table: Array = BIOME_VARIANTS.get(biome, BIOME_VARIANTS.giant_root_forest)
	var total := 0
	for row in table:
		total += int(row[1])
	var roll := _h(cx, cz, s, 1301) % total
	for row in table:
		roll -= int(row[1])
		if roll < 0:
			return String(row[0])
	return String(table[0][0])


## Things the footprint must stay clear of (legacy content that must not move).
static func _blockers(spec: Dictionary) -> Array:
	var out: Array = []
	for n in spec.get("nodes", []):
		out.append(Vector2((n.position as Vector3).x, (n.position as Vector3).z))
	for n in spec.get("harvest_nodes", []):
		out.append(Vector2((n.position as Vector3).x, (n.position as Vector3).z))
	for w in spec.get("wildlife", []):
		out.append(Vector2((w.home as Vector3).x, (w.home as Vector3).z))
		out.append(Vector2((w.anchor as Vector3).x, (w.anchor as Vector3).z))
	for p in spec.get("props", []):
		if String(p.kind) in LANDMARK_PROPS:
			out.append(Vector2((p.position as Vector3).x, (p.position as Vector3).z))
	return out


static func _footprint_ok(fp: Rect2, spec: Dictionary, blockers: Array) -> bool:
	var rect: Rect2 = spec.rect
	var inner := rect.grow(-1.3)
	if not inner.encloses(fp):
		return false
	if bool(spec.get("has_road", false)) and fp.position.y < 8.0 and fp.end.y > 2.0:
		return false
	var wr: Rect2 = spec.get("water_rect", Rect2())
	if wr.size.x > 0.0 and fp.grow(1.4).intersects(wr):
		return false
	# Sprint 12B: a sea-chunk feature stands wholly on one island; craters keep their disc.
	if bool(spec.get("sea", false)):
		var lay: Dictionary = spec.get("sea_layout", {})
		for q in [fp.position, Vector2(fp.end.x, fp.position.y), fp.end, Vector2(fp.position.x, fp.end.y), fp.get_center()]:
			if not SeaIslandsS12.on_island(q, lay, 0.3) or SeaIslandsS12.on_crag(q, lay, 0.6):
				return false
	for cr in spec.get("craters", []):
		var cc: Vector2 = cr.c
		var near := Vector2(clampf(cc.x, fp.position.x, fp.end.x), clampf(cc.y, fp.position.y, fp.end.y))
		if near.distance_to(cc) < CratersS12.outer_r(cr) + 0.6:
			return false
	var cave := Vector2(FrontierState.CAVE_ENTRANCE_POS.x, FrontierState.CAVE_ENTRANCE_POS.z)
	if fp.grow(3.0).has_point(cave):
		return false
	var gate := Vector2(FrontierState.GATE_POS.x, FrontierState.GATE_POS.z)
	if fp.grow(3.0).has_point(gate):
		return false
	var grown := fp.grow(0.7)
	for b in blockers:
		if grown.has_point(b):
			return false
	if FrontierState.overlaps_civ_clearing(fp.grow(1.0)):
		return false
	return true


## Feature spec for a legacy chunk spec, or {} when the chunk has none.
static func feature_for(spec: Dictionary, seed_val: int) -> Dictionary:
	if bool(spec.get("is_partial", true)):
		return {}
	var cx := int(spec.cx)
	var cz := int(spec.cz)
	var s := seed_val if seed_val > 0 else FrontierState.DEFAULT_SEED
	var biome := String(spec.biome)
	if biome == "crater_plains" and _h(cx, cz, s, 1307) % CRATER_FEATURE_ONE_IN != 0:
		return {}   # Sprint 12A: the plains stay open: most chunks carry no feature at all
	var first_variant := _pick_variant(biome, cx, cz, s)
	var rect: Rect2 = spec.rect
	var blockers := _blockers(spec)
	# The seeded variant first; if no spot fits, the biome's compact variants (deterministic order).
	var tries: Array = [first_variant]
	for row in BIOME_VARIANTS.get(biome, BIOME_VARIANTS.giant_root_forest):
		var v_id := String(row[0])
		if v_id != first_variant and (FOOTPRINT[v_id] as Vector2).x <= 5.0:
			tries.append(v_id)
	var variant := ""
	var fp := Rect2()
	for v_try in tries:
		var size: Vector2 = FOOTPRINT[v_try]
		for attempt in 40:
			var u := _hf(cx * 3 + attempt, cz * 5 - attempt, s, 1401 + attempt * 7)
			var v := _hf(cx * 7 - attempt, cz * 3 + attempt, s, 1501 + attempt * 11)
			var px := rect.position.x + 1.4 + u * (rect.size.x - 2.8 - size.x)
			var pz := rect.position.y + 1.4 + v * (rect.size.y - 2.8 - size.y)
			var cand := Rect2(snappedf(px, 0.1), snappedf(pz, 0.1), size.x, size.y)
			if _footprint_ok(cand, spec, blockers):
				fp = cand
				variant = String(v_try)
				break
		if variant != "":
			break
	if variant == "":
		return {}
	var f := {"id": "fx_%d_%d" % [cx, cz], "variant": variant, "biome": biome, "cx": cx, "cz": cz,
		"rect": fp, "tier": tier_for(cx, cz), "elements": [], "nodes": [], "discoveries": [], "shortcuts": [],
		"shelter": Vector3.INF, "version": FEATURE_VERSION}
	_build(f, s)
	return f


## Discovery entry helper.
static func _disc(f: Dictionary, k: int, type: String, pos: Vector3) -> void:
	var tier := int(f.tier)
	var d := {"id": "dsc_%d_%d_%d" % [int(f.cx), int(f.cz), k], "type": type,
		"name": String(DISCOVERY_TYPES[type].name), "cond": String(DISCOVERY_TYPES[type].cond),
		"biome": String(f.biome), "layer": "surface", "position": pos, "tier": tier,
		"reward": (REWARDS[type][tier - 1] as Dictionary).duplicate(), "info": String(DISCOVERY_TYPES[type].codex)}
	if type == "rare_mineral" and tier >= 2:
		d.cond = "mining2"
		d.info = "A deep crystal seam: needs a Reinforced Mining Tool (Tier 2)."
	if type == "guardian_trace":
		var g := String(TRACE_GUARDIAN.get(String(f.biome), "vespara"))
		d["guardian"] = g
		d["info"] = String(TRACE_TEXT[g])
	(f.discoveries as Array).append(d)


static func _box(f: Dictionary, name: String, center: Vector3, size: Vector3, look: String, walk_top := false) -> void:
	(f.elements as Array).append({"t": "box", "name": name, "pos": center, "size": size, "look": look, "walk_top": walk_top})


## A ramp from `bottom` (ground) up to `top` (deck height) of width `w`.
static func _ramp(f: Dictionary, name: String, bottom: Vector3, top: Vector3, w: float, look: String) -> void:
	(f.elements as Array).append({"t": "ramp", "name": name, "from": bottom, "to": top, "width": w, "look": look})


static func _sprite(f: Dictionary, kind: String, pos: Vector3) -> void:
	(f.elements as Array).append({"t": "sprite", "kind": kind, "pos": pos})


static func _node(f: Dictionary, k: int, item: String, kind: String, pos: Vector3, charges := 2) -> void:
	(f.nodes as Array).append({"id": "fxn_%d_%d_%d" % [int(f.cx), int(f.cz), k], "item_id": item, "kind": kind,
		"position": pos, "max_charges": charges})


static func _shortcut(f: Dictionary, k: int, type: String, center: Vector3, size: Vector3, need: String) -> void:
	(f.shortcuts as Array).append({"id": "sc_%d_%d_%d" % [int(f.cx), int(f.cz), k], "type": type,
		"pos": center, "size": size, "need": need})


static func _build(f: Dictionary, s: int) -> void:
	var r: Rect2 = f.rect
	var x0 := r.position.x
	var z0 := r.position.y
	var w := r.size.x
	var d := r.size.y
	var c := r.get_center()
	var cx := int(f.cx)
	var cz := int(f.cz)
	var flip := _h(cx, cz, s, 1601) % 2 == 1
	match String(f.variant):
		"moss_clearing":
			(f.elements as Array).append({"t": "ground", "rect": r, "look": "moss"})
			_sprite(f, "flora_fibers", Vector3(x0 + 0.5, 0.0, z0 + 0.5))
			_sprite(f, "flora_cups", Vector3(x0 + w - 0.5, 0.0, z0 + d - 0.5))
			_box(f, "RestStone", Vector3(c.x, 0.25, c.y - 0.9), Vector3(1.0, 0.5, 0.6), "stone")
			_node(f, 0, "root_fiber" if String(f.biome) != "biolum_wetlands" else "bio_filament", "frontier_gather", Vector3(x0 + w - 0.8, 0.0, z0 + 0.7))
			_disc(f, 0, "expedition_cache", Vector3(c.x + 0.9, 0.0, c.y + 0.6))
			_disc(f, 1, "creature_habitat", Vector3(x0 + 0.8, 0.0, z0 + d - 0.7))
			f.shelter = Vector3(c.x, 0.0, c.y)
		"root_corridor":
			# Two long root walls; a root mass across the middle with a walkable root bridge over it.
			_box(f, "RootWallN", Vector3(c.x, 0.7, z0 + 0.3), Vector3(w, 1.4, 0.6), "root")
			_box(f, "RootWallS", Vector3(c.x, 0.7, z0 + d - 0.3), Vector3(w, 1.4, 0.6), "root")
			_box(f, "RootMass", Vector3(c.x, 0.35, c.y), Vector3(1.2, 0.7, d - 1.2), "root")
			_box(f, "BridgeDeck", Vector3(c.x, 0.75, c.y), Vector3(1.4, 0.1, d - 1.2), "bridge", true)
			_ramp(f, "BridgeRampW", Vector3(c.x - 2.3, 0.0, c.y), Vector3(c.x - 0.7, 0.8, c.y), d - 1.4, "bridge")
			_ramp(f, "BridgeRampE", Vector3(c.x + 2.3, 0.0, c.y), Vector3(c.x + 0.7, 0.8, c.y), d - 1.4, "bridge")
			_sprite(f, "root_arch", Vector3(x0 + 0.6, 0.0, z0 + 0.3))
			_shortcut(f, 0, "cut_root", Vector3(x0 + w * 0.3, 0.7, z0 + 0.3), Vector3(1.2, 1.4, 0.7), "cutting")
			_node(f, 0, "alien_wood", "frontier_gather", Vector3(x0 + w - 1.0, 0.0, c.y), 3)
			_disc(f, 0, "guardian_trace", Vector3(x0 + 1.0, 0.0, c.y))
			f.shelter = Vector3(x0 + w - 1.6, 0.0, c.y)
		"crystal_ridge":
			# A terrace 1.0 m high with a natural ramp; a crystal seam on top.
			var tw := w - 1.8
			var tx := x0 + (1.8 if not flip else 0.0)
			_box(f, "Terrace", Vector3(tx + tw * 0.5, 0.5, c.y), Vector3(tw, 1.0, d), "crystal_rock", true)
			var rx := x0 + 1.8 if not flip else x0 + w - 1.8
			_ramp(f, "TerraceRamp", Vector3(rx + (-1.7 if not flip else 1.7), 0.0, c.y), Vector3(rx, 1.0, c.y), 1.6, "crystal_rock")
			_sprite(f, "crystal_spire", Vector3(tx + tw * 0.5, 1.0, z0 + 0.4))
			_sprite(f, "spore_crystal", Vector3(tx + 0.6, 1.0, z0 + d - 0.5))
			_node(f, 0, "ore_violet", "frontier_ore", Vector3(tx + tw - 0.7, 1.0, c.y + 0.6))
			_disc(f, 0, "rare_mineral", Vector3(tx + tw * 0.5, 1.0, c.y - 0.6))
			_disc(f, 1, "guardian_trace", Vector3(tx + tw - 0.8, 1.0, z0 + 0.6))
		"shallow_stream":
			# Shallow water you can wade through, stepping stones, glowing lilies.
			(f.elements as Array).append({"t": "water", "rect": Rect2(x0, c.y - 0.7, w, 1.4), "look": "stream"})
			for i in 4:
				_box(f, "Stone%d" % i, Vector3(x0 + 1.0 + i * (w - 2.0) / 3.0, 0.06, c.y + (0.3 if i % 2 == 0 else -0.3)), Vector3(0.6, 0.12, 0.5), "stone")
			_sprite(f, "pond_lily", Vector3(x0 + 1.6, 0.0, c.y - 0.2))
			_sprite(f, "reed", Vector3(x0 + w - 0.6, 0.0, c.y + 1.0))
			_node(f, 0, "lumina_sap", "frontier_gather", Vector3(x0 + 0.6, 0.0, z0 + 0.4))
			_disc(f, 0, "research_specimen", Vector3(c.x + 1.2, 0.0, z0 + 0.4))
			_disc(f, 1, "weather_resource", Vector3(c.x - 1.4, 0.0, z0 + d - 0.4))
			_disc(f, 2, "guardian_trace", Vector3(x0 + w - 0.7, 0.0, z0 + 0.4))
		"rocky_ravine":
			# Two rock walls with a 2.2 m passage; rubble seals one end (mine it for a shortcut).
			_box(f, "RavineWallN", Vector3(c.x, 1.0, z0 + 0.35), Vector3(w, 2.0, 0.7), "basalt")
			_box(f, "RavineWallS", Vector3(c.x, 1.0, z0 + d - 0.35), Vector3(w, 2.0, 0.7), "basalt")
			var end_x := x0 + w - 0.45 if not flip else x0 + 0.45
			_shortcut(f, 0, "mine_wall", Vector3(end_x, 0.8, c.y), Vector3(0.9, 1.6, d - 1.4), "mining")
			_node(f, 0, "ore_cyan", "frontier_ore", Vector3(c.x, 0.0, c.y + 0.3))
			_disc(f, 0, "lost_equipment", Vector3(c.x - 1.6, 0.0, c.y - 0.2))
			_disc(f, 1, "hidden_cave", Vector3(c.x + 1.6, 0.0, c.y))
		"elevated_plateau":
			# A 1.4 m plateau with a ramp; a waterfall pours off the far edge into a pool.
			var pw := w - 2.2
			var px0 := x0 + (2.2 if not flip else 0.0)
			_box(f, "Plateau", Vector3(px0 + pw * 0.5, 0.7, c.y), Vector3(pw, 1.4, d), "cliff", true)
			var rx2 := px0 if not flip else px0 + pw
			_ramp(f, "PlateauRamp", Vector3(rx2 + (-2.1 if not flip else 2.1), 0.0, c.y + 0.4), Vector3(rx2, 1.4, c.y + 0.4), 1.6, "cliff")
			var fall_x := px0 + pw if not flip else px0
			(f.elements as Array).append({"t": "falls", "pos": Vector3(fall_x, 1.4, c.y - 0.7), "h": 1.4})
			_sprite(f, "tree", Vector3(px0 + pw * 0.5, 1.4, z0 + 0.4))
			_disc(f, 0, "scenic_landmark", Vector3(px0 + pw * 0.5, 1.4, c.y + 0.6))
			_disc(f, 1, "waterfall_passage", Vector3(rx2 + (-1.2 if not flip else 1.2), 0.0, z0 + 0.4))
		"biolum_grove":
			(f.elements as Array).append({"t": "ground", "rect": r, "look": "glow"})
			_sprite(f, "flora_fins", Vector3(x0 + 0.5, 0.0, z0 + 0.5))
			_sprite(f, "flora_cups", Vector3(x0 + w - 0.5, 0.0, z0 + 0.6))
			_sprite(f, "flora_fibers", Vector3(c.x, 0.0, z0 + d - 0.4))
			(f.elements as Array).append({"t": "light", "pos": Vector3(c.x, 1.2, c.y), "color": Color(0.35, 0.95, 0.85)})
			_node(f, 0, "mycelium_cluster" if String(f.biome) != "biolum_wetlands" else "bio_filament", "frontier_gather", Vector3(x0 + 0.8, 0.0, z0 + d - 0.6))
			_disc(f, 0, "weather_resource", Vector3(c.x - 0.8, 0.0, c.y))
			_disc(f, 1, "research_specimen", Vector3(c.x + 1.0, 0.0, c.y - 0.4))
			f.shelter = Vector3(c.x, 0.0, c.y)
		"ruin_pocket":
			# Three ancient walls and a sealed door; the inner room holds a tech fragment.
			_box(f, "RuinWallN", Vector3(c.x, 0.9, z0 + 0.3), Vector3(w, 1.8, 0.5), "ruin")
			_box(f, "RuinWallW", Vector3(x0 + 0.25, 0.9, c.y), Vector3(0.5, 1.8, d), "ruin")
			_box(f, "RuinWallE", Vector3(x0 + w - 0.25, 0.9, c.y), Vector3(0.5, 1.8, d), "ruin")
			_box(f, "RuinWallS_W", Vector3(x0 + w * 0.2, 0.9, z0 + d - 0.25), Vector3(w * 0.4 - 0.25, 1.8, 0.5), "ruin")
			_box(f, "RuinWallS_E", Vector3(x0 + w * 0.8, 0.9, z0 + d - 0.25), Vector3(w * 0.4 - 0.25, 1.8, 0.5), "ruin")
			_shortcut(f, 0, "ancient_door", Vector3(c.x, 0.9, z0 + d - 0.25), Vector3(w * 0.2 + 0.5, 1.8, 0.5), "")
			_disc(f, 0, "ancient_tech", Vector3(c.x, 0.0, c.y - 0.3))
			_disc(f, 1, "ancient_inscription", Vector3(x0 + w - 0.9, 0.0, z0 + d + 0.6))
			(f.elements as Array).append({"t": "light", "pos": Vector3(c.x, 1.0, c.y), "color": Color(0.62, 0.42, 1.0)})


## Solid footprints of a feature (xz rects of every box / ramp / shortcut), for building checks.
static func solid_rects(f: Dictionary) -> Array:
	var out: Array = []
	for e in f.get("elements", []):
		match String(e.t):
			"box":
				out.append(Rect2(e.pos.x - e.size.x * 0.5, e.pos.z - e.size.z * 0.5, e.size.x, e.size.z))
			"ramp":
				var a: Vector3 = e.from
				var b: Vector3 = e.to
				var lo := Vector2(minf(a.x, b.x), minf(a.z, b.z))
				var hi := Vector2(maxf(a.x, b.x), maxf(a.z, b.z))
				var hw := float(e.width) * 0.5
				if absf(a.x - b.x) > absf(a.z - b.z):
					out.append(Rect2(lo.x, lo.y - hw, hi.x - lo.x, hw * 2.0))
				else:
					out.append(Rect2(lo.x - hw, lo.y, hw * 2.0, hi.y - lo.y))
	for sc in f.get("shortcuts", []):
		out.append(Rect2(sc.pos.x - sc.size.x * 0.5, sc.pos.z - sc.size.z * 0.5, sc.size.x, sc.size.z))
	return out


## Top height of walkable geometry at xz (0 when on the plain floor).
static func ground_height_at(f: Dictionary, p: Vector2) -> float:
	var h := 0.0
	for e in f.get("elements", []):
		if String(e.t) == "box" and bool(e.walk_top):
			var rr := Rect2(e.pos.x - e.size.x * 0.5, e.pos.z - e.size.z * 0.5, e.size.x, e.size.z)
			if rr.has_point(p):
				h = maxf(h, e.pos.y + e.size.y * 0.5)
	return h


## Is xz inside a shallow water strip of the feature?
static func in_stream(f: Dictionary, p: Vector2) -> bool:
	for e in f.get("elements", []):
		if String(e.t) == "water" and (e.rect as Rect2).has_point(p):
			return true
	return false
