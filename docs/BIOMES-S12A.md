# Sprint 12A — Macro-Biome World Gen & Crater Plains

| Part | Where |
| --- | --- |
| Rules | `scripts/game/biome_map_s12.gd` (`BiomeMapS12`; pure, deterministic per world seed) |
| Wiring | `FrontierState.biome_at` / `generate_chunk_spec`, `DestructibleWorldS5._plan`, `FrontierFeatures.BIOME_VARIANTS` |
| Ground | `shaders/frontier_ground.gdshader` (`regolith`), `FrontierController._ground_mat_for` |
| Map labels | `WorldMap4T`, `MinimapWidget` |
| Audio | `MusicDirector4V.ambience_for` |
| Journal text | `JournalS10` |
| Tests | `tests/unit/test_biomes_s12a.gd` |

## Biomes
| Internal id (kept for SaveV3 / tests) | Display name | Share (default seed) | Character |
| --- | --- | --- | --- |
| `crater_plains` (new) | **Crater Plains** | ~33 % | Vast, quiet, open regolith plains |
| `giant_root_forest` | **Glow Forest** | ~23 % | Root trees, glowing undergrowth, Canopy Titans |
| `biolum_wetlands` | **Shallow Sea & Islands** | ~22 % | Ponds, glowcap trees, Sky Leviathans |
| `crystal_highlands` | **Crystal Highlands** | ~22 % | Shardpines, ore and crystal, Basalt Behemoths, Sealed Monoliths |

## Macro field (`BiomeMapS12`)
* **Seed points:** a jittered grid of 16 × 16 points covers the 2064 m torus (one point per ~129 m cell, ~8 chunks). Each point
  carries a biome drawn with a seeded hash and weights crater 33 %, forest 25 %, sea 22 %, highlands 20 %.
* **Chunk biome:** a chunk takes the biome of the nearest point, measured with `WorldWrap.wrapped_delta_xz` after a periodic
  domain warp (integer wave numbers over the circumference, 38 m amplitude).
* **Seamless:** both steps are exactly periodic, so there is no seam where the world wraps. The test samples 200 points on each
  edge and finds 0 mismatches.
* **Region size:** neighbouring cells of one biome merge into large regions. On the default seed:
  * about 88 % of neighbouring chunks agree (a 1-chunk speckle would be ~30 %);
  * the mean region is more than 36 chunks (~100+ m across);
  * the biggest regions span hundreds of chunks.
* **Chunk-aligned:** `FrontierState.biome_at(x, z)` returns the biome of the chunk holding (x, z), so territories, the minimap,
  music and the chunk spec always agree. Results are cached per seed.

### Protected starter and QA corridor
* **Fixed chunks:** (0,0) Glow Forest, (1,0) Shallow Sea, (2,0) Crystal Highlands.
* **Starter valley:** chunks cx −1..2, cz −2..2 keep the pre-Sprint 12 noise biome (`FrontierState.legacy_biome_at`), so every
  4I / 4T / 4U / S5 / Web QA route keeps exactly the content it was written for:
  * the landing, the Frontier Gate and the cave mouth;
  * Beacon B (52, 5) and the (1,0) pond;
  * the 4T moss clearing in (1,1);
  * Verdari Grove, Kharuun's doorstep and the hollow (0,−2).
* **Crater Plains start:** chunks cx 3..4, cz −1..1 are always Crater Plains. The macro cell nearest chunk (4,0) is also forced to
  Crater Plains, so the plains open as one big region right east of the highlands, along the Frontier road. That is about 50 m
  from the gate on foot.
* **Kept clear:** Beacon A (6, 17), Beacon B (52, 5), the Frontier Gate, the road band (z 2.8..7.2) and Kharuun's doorstep are
  unchanged. Settlement and dungeon clearings still empty their chunks of procedural content.

## Crater Plains rules
| System | Crater Plains |
| --- | --- |
| `FrontierState.generate_chunk_spec` | no pond. 1 cyan ore node. 1..2 4J harvest outcrops (`basalt_core` rock, `crystal_fragment` vein). 1..2 legacy props (`rock_low` / `rock_outcrop`, now and then a `crystal_spire`), plus the road lamps on the road band. **No ambient wildlife.** |
| `DestructibleWorldS5._plan` | 1 rock or boulder, sometimes a second rock, now and then a cyan ore or crystal outcrop. No trees, bushes, mushroom rings, hills or cave hills. |
| S3 fauna (`FaunaS3.plan_chunk`) | 0: no species lists `crater_plains` in its biomes. |
| Megafauna | no home: Titan → Glow Forest, Leviathan → Shallow Sea, Behemoth → Crystal Highlands (Sprint 11 `home_biome`). |
| 4T features | only 1 Crater Plains chunk in 3 carries a feature (`FrontierFeatures.CRATER_FEATURE_ONE_IN`), and only `rocky_ravine` / `ruin_pocket`. The plateau is excluded because it carries a tree and a waterfall. |
| Ground | `frontier_ground.gdshader` `regolith = 1`: pale slate regolith with darker crater pits, no moss or lichen glints. Crater chunks share one material per stream image. No lights. |
| Ambience | the sparse, bright Crystal Highlands bed. |

Only existing item ids are used. The resource-graph audit is unchanged: 0 cycles and every recipe input has a source.

## Map, minimap, HUD
* **World Map (Surface):** discovered chunks are filled with their biome colour. A legend in the top-left corner names the four
  biomes.
* **Minimap:** discovered chunks are tinted by biome. The footer, which is the HUD region label, reads e.g.
  `Crater Plains (3,0) · Gate 50m` instead of `Frontier (3,0) · Gate 50m`.
* **First-visit toast:** reads `Discovered Frontier (x, z) · Crater Plains`.
* **Field Journal:** habitats use the new display names.

## Saves
No new save field. The world is regenerated from the seed, and SaveV3 / V2 / V1 files, including the legacy fixtures, load with 0
errors.
* **Ids stay valid:** node, wildlife and S5 ids are keyed by chunk and slot.
* **Moved content:** outside the starter valley, a chunk whose biome changed shows the new biome's content.
* **Harmless leftovers:** old charges or felled records keyed to slots that no longer exist are ignored.

## Fixes found by the new world
Changing the world outside the starter valley exposed two pre-existing bugs that had only passed because of whatever content
happened to lie near the world seam:

* **Load near the seam with the rover across it:** `ForestLanding.load_game` streamed the explorer's chunk window, then the
  rover's. When the rover's window held the explorer's chunk as an image on the far side of the seam, the explorer's checkpoint
  was tested on that moved copy, failed, and the explorer woke at the ship. Now the rover's window loads first and the explorer's
  last.
* **Dashing off a Canopy Titan:** the edge guard (`PlayerController._has_ground_support`, no walking into unloaded voids) only
  looks 1.85 m down. So a rider on the 7.5 m deck could only dash off where a pond or a tall prop lay under the edge. While the
  explorer stands on a megafauna deck (new group `megafauna_deck` on the Titan `ClimbFrame`), loaded ground up to 9.5 m below
  now counts as support. Voids still stop the explorer.

## Changed existing assertion
| Test | Change | Reason |
| --- | --- | --- |
| `tests/integration/test_sprint2_world_wrap.gd` | "zone line on the far edge still reads Frontier" now checks that the line names the chunk's biome, the chunk and the gate distance. | The minimap / HUD region label now names the macro biome (`Crater Plains (64,0) · Gate ...`). |
