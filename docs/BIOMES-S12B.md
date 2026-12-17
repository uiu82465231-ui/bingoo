# Sprint 12B — Shallow Sea & Islands, 3D Impact Craters, Biome Palettes

| Part | Where |
| --- | --- |
| Sea rules | `scripts/game/sea_islands_s12.gd` (`SeaIslandsS12`; pure, deterministic per world seed, cached) |
| Crater rules | `scripts/game/craters_s12.gd` (`CratersS12`; pure, planned inside `FrontierState.generate_chunk_spec`) |
| Meshes / materials / shapes | `scripts/world/biome_mesh_s12.gd` (`BiomeMeshS12`; shared, cached) |
| Sea shader | `shaders/sea_water_s12.gdshader` (one shared material) |
| Ground palettes | `shaders/frontier_ground.gdshader` (`biome_weights`), `BiomeMeshS12.floor_mesh` / `weights_around` |
| Wiring | `FrontierState` (`water_at`, `pond_rect`, `water_blocks_footprint`, `crater_blocks_footprint`, chunk spec `sea` / `sea_layout` / `craters`), `FrontierController._load_chunk`, `DestructibleWorldS5._spot_ok`, `FrontierFeatures._footprint_ok`, `FaunaS3.plan_chunk`, `SurvivalS3.find_shore`, `OutpostState.validate_placement` |
| Tests | `tests/integration/test_biomes_s12b.gd` |

No new save data: the sea and the craters are pure functions of the world seed and the chunk. SaveV3 is unchanged and older saves
load as before.

## 1. Shallow Sea & Islands

### Which chunks are sea
A chunk is **open sea** (`SeaIslandsS12.is_sea_chunk`) when all of these hold:
* its macro biome is Shallow Sea (`BiomeMapS12.SEA`);
* it is outside the protected starter valley (cx −1..2, cz −2..2), so chunk (1,0) keeps its pond;
* it is not a main-road chunk (cz == 0, cx ≥ 0) and not a partial (reserved) chunk;
* its rect grown by 8 m does not touch a settlement or dungeon-gate clearing (towns keep a land ring).

Every other wetland chunk keeps the pre-S12B pond. On the default seed, 3554 of the 3575 Shallow Sea chunks are open sea.

### Layout of a sea chunk
The whole chunk is swim water (`FrontierState.water_at` → the existing swim: `PlayerController.water_float_y`, no drowning)
except its dry land:

| Land | Shape | Play |
| --- | --- | --- |
| Islands | 1 island (r 4.0..5.3 m, 45 %) or 2 islands on a diagonal (r 2.7..3.3 m). Wobbly outline `island_edge(angle, variant)`, 4 outline variants. The skirt stays inside the chunk. | walk |
| Crags | 2..3 low limestone crags on each island rim (< 0.9 m), kept 0.75 rad away from sandbar directions | solid (Layer-1 cylinder r 0.42 m) |
| Sandbars | 2.1 m wide strips: island ↔ island, and island ↔ the midpoint of a chunk edge. Each edge link is decided once per edge (60 %), so both chunks agree and chains of islands cross many chunks. A round pad fills the bend where two chunks' sandbars meet. | walk (wade through the shallows) |
| Beaches | a band along every edge that faces a non-sea chunk. Depth 1.5 m ± a symmetric wobble (`beach_depth`), so one strip mesh fits all four edges and adjacent chunks meet. | walk |
| Corner patches | quarter discs (r 2.15 m = the beach depth at a corner) where the diagonal neighbour is land and both side neighbours are sea | walk |

All shapes are in canonical coordinates. Neighbours are looked up with `WorldWrap.wrap_chunk`, so chunk 64 and chunk −64 agree
across the world seam.

### Content on the islands
* **Resource nodes, props, harvest nodes:** placed with `SeaIslandsS12.island_spot` (≥ 0.8..1.0 m inside an island, clear of
  the crags). Node ids stay `fn_* / fh_*`. A sea chunk has 3..4 legacy props instead of 6..8.
* **S5 scatter:** `_spot_ok` accepts only island spots (`on_island(p, clear_r * 0.6 + 0.4)`). Beaches and sandbars stay open.
* **4T features:** a feature in a sea chunk must stand wholly on one island, or the chunk has none.
* **S10 waystone and S8 monolith:** both use `_spot_ok`, so they stand on dry ground.
* **Wildlife:**
  * wetland moths hover over the first island;
  * S3 fauna (`FaunaS3.plan_chunk`): a sea chunk hosts at most one lone animal, at the centre of an island with
    r ≥ 3.6 m (`SEA_ISLAND_MIN_R`), never a pack. The Spore Spitter lives only in Shallow Sea chunks, so it still spawns;
    the spawn chance and species pool are unchanged;
  * megafauna are unchanged (the Leviathan flies).
* **Water source:** `SurvivalS3.find_shore` also counts the sea, so Raw Water can be drawn from any shore. The shore-water E
  point (`FarmingController.water_node`) follows the explorer along the coast, and while swimming it sits at their feet.
* **Build Mode:** `water_blocks_footprint` refuses any footprint whose centre, corners or edge midpoints are sea water
  ("Cannot build on Frontier wetland water"). Islands, beaches and sandbars can be built on.

**Older saves:** a structure built in a wetland chunk that is now sea stays where it was. Nothing is moved or deleted. It stands
in the shallows.

### Visuals (`BiomeMeshS12.build_sea`)
* **Sea sheet:** one shared 16 × 16 m `PlaneMesh` at y 0.04 per chunk, with ONE shared `ShaderMaterial` (`sea_water_s12`):
  * unshaded, alpha, luminous turquoise;
  * deeper channels and drifting ripples / glints.
  The pattern is periodic over 48 m. The torus is 2064 m = 43 × 48 m, so the world seam needs no per-image material, and every
  sheet sits at the same height: no water cracks.
* **Islands:** a unit-radius faceted island per outline variant (4 shared meshes), scaled by the radius:
  * pale sand top with a limestone shelf, wet-sand rim;
  * a skirt that dips under the sheet, so the waterline matches the rules outline.
* **Crags, sandbars, pads, beaches, corner patches:** shared meshes too. Sandbars sit just under the sheet (y 0.022), so they
  read as wadeable shallows.
* **Floor:** the pale sand palette, so the translucent sheet reads as turquoise shallows.

The sea's `PondGlow` OmniLight3D is gone (a sea chunk has no pond). The pre-existing pond chunks keep theirs.

## 2. 3D impact craters (Crater Plains)
Every full, off-road Crater Plains chunk gets **1..2 craters** (`CratersS12.plan`). They are planned first in the chunk; its ore
node, rocks and harvest outcrops then keep off the rim band (they may stand on the flat crater floor).

| Size | Rim crest Ø | Foot Ø | Floor Ø | Rim height | Steepest rim slope (rules / collider) |
| --- | --- | --- | --- | --- | --- |
| small | 3.5 m | 5.2 m | 2.0 m | 0.42 m | 29.2° |
| medium | 6.0 m | 8.4 m | 3.8 m | 0.66 m | 31.0° |
| large | 9.0 m | 12.0 m | 6.0 m | 0.90 m | 31.0° / 33.8° (jitter) |

Every rim slope is walkable: the explorer's `floor_max_angle` is 46°. On the default seed, the 49 × 49 test window has 711 craters
of all three sizes in 602 chunks.

* **Shape:**
  * a faceted regolith rim ring (pale crest, darker flanks) round a recessed dusty floor;
  * ejecta pebbles on the outer flank;
  * a random yaw per crater.
* **Central shard:** crystal (violet / cyan glow) 35 %, basalt 25 %, none 40 %. Each has a cylinder collider.
* **Collision:** a shared double-sided `ConcavePolygonShape3D` per size, built from the rim rings only (no pebbles), on a Layer-1
  `StaticBody3D` named `CraterS12_<id>` (group `crater_s12`).
* **Keep-outs:**
  * a crater stays inside its chunk (`rect.grow(-outer)`, size-guarded);
  * craters stay off road chunks, partial chunks and settlement / dungeon-gate clearings;
  * their whole disc is kept clear by the S5 scatter (`_spot_ok`), 4T features (`_footprint_ok`) and the S10 waystone;
  * Build Mode refuses it ("Cannot build on an impact crater"). The check is in `validate_placement` only, not in
    `protected_areas`, so older saves are never relocated.
* **Starter plains:** (3,−1) and (3,1) carry craters. The road chunks (3,0) and (4,0) never do.

## 3. Biome surface palettes
The Frontier floor is now a flat vertex-coloured grid mesh per walkable sub-rect (`BiomeMeshS12.floor_mesh`). Its colour carries
the palette weights: r Crater Plains, g Glow Forest, b Shallow Sea, a Crystal Highlands. All zero means the legacy noise blend.

`frontier_ground.gdshader` (`biome_weights = true`) mixes the palettes:

| Biome | Palette |
| --- | --- |
| Crater Plains | pale lunar slate regolith with darker pits (as S12A) |
| Glow Forest | deep moss-teal, lichen flecks |
| Shallow Sea | warm pale sand (turquoise under the sea sheet) |
| Crystal Highlands | dark volcanic basalt with sparse violet / cyan mineral glints |
| Starter valley | unchanged legacy noise blend |

**Blending:** weights blend over the outer 3 m of each chunk. An edge is a 50 / 50 mix and a corner is the 4-chunk average, so
there are no tile seams.

**Materials:** still one ground material per stream image. The S12A `regolith` material key is gone (the weights carry it). The
`regolith` uniform still works for other users of the shader, and `scripts/art/study.gd` is unchanged.

The S9 fog and glow boost work as before: the sea sheet is fog-affected, and crystal shards use the shared S5 glow material.

## 4. Performance guards
* **Shared resources:** every S12B mesh, material and collision shape is built once and shared:
  * 4 islands, 3 crags, 3 craters, 2 shards, plus the bar, pad, beach and corner meshes: 17 mesh builds in all;
  * one sea material and one sea plane;
  * the crag and shard cylinders and the crater trimeshes.
* **No lights, no scripts:** 0 `OmniLight3D` or other lights, 0 scripts, 0 `_process` / `_physics_process` on S12B nodes.
* **No occlusion rescans:** every S12B mesh is shorter than `OcclusionFadeController.MIN_OCCLUDER_HEIGHT` (1.05 m) and named with
  a skip prefix (`Water*`, `Top*`, `Edge*`). Streaming a sea or crater chunk never marks the occlusion list dirty (tested).
* **`water_at` is cheaper:**
  * a sea chunk answers from the cached layout;
  * a pond chunk uses the cached `FrontierState.pond_rect` instead of rebuilding the chunk spec on every physics tick.

## 5. Tests
`tests/integration/test_biomes_s12b.gd` (listed in `tests/run_tests.gd`):
* **Sea rules:**
  * classification on 49 × 49 chunks;
  * the starter valley, chunk (1,0) and every road chunk stay dry;
  * islands inside their chunk, ≥ 40 % open water per chunk;
  * all nodes, props, harvest nodes and S5 scatter on dry island land;
  * at most one S3 animal per sea chunk, on its island;
  * 4T features on an island;
  * coast beaches dry, sandbars gap-free and starting on an island;
  * symmetric edge links and no water steps between neighbouring sea chunks or across the world seam (chunk 64 | −64);
  * one sheet height.
* **Craters:**
  * 1..2 per chunk, inside the chunk, off clearings;
  * content off the rims, scatter and 4T features off the discs;
  * all 3 sizes and both shard kinds occur;
  * slopes walkable (rules and the collider's real faces);
  * the starter plains have craters and the road none;
  * an over-shrunk rect plans nothing;
  * the waystone stands on dry ground.
* **Meshes:** cache hits, the two shared S5 materials, every mesh under the occluder height, one shared sea material.
* **Scene:**
  * the sea chunk shows its sheet and islands, with no pond or light;
  * no light, script or `_process` on S12B nodes, and no occlusion rescan;
  * the explorer walks on the island, swims in the sea, swims back to land and wades a sandbar;
  * the explorer walks over a crater rim onto the floor;
  * Build Mode refuses sea water and a crater rim;
  * the main road stays dry.

## 6. Existing tests changed
| Test | Assertion | Change and reason |
| --- | --- | --- |
| `tests/unit/test_audit_4v2.gd` | "4V-II A: the window holds enough features to mean something" (> 1000 features, > 3000 points) | The thresholds are kept and the window is widened from 20 × 17 to 28 × 19 chunks. Shallow Sea chunks now carry a 4T feature only when it fits on an island, so the old window held 875 features. |
| `tests/integration/test_canopy_collision_fade.gd` | "<prop>: the explorer walking straight at it is stopped at the footprint" | Unchanged. The suite's synthetic arena at (−90, −60) now lies in the Shallow Sea. While the arena checks run, the suite turns off the frontier water check for the explorer and parks the S3 shore-water E point (`farm_ctl.water_node`), then restores both. Otherwise the explorer would swim, and the E point that follows it along the shore would prune the measured footprints (the r + 0.55 m anti-trap rule). |
