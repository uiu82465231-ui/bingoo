# Sprint 5 — 3D stylized world models, richer density, everything choppable / minable

## 3D models (`scripts/world/world_mesh_builder_s5.gd`, `WorldMeshBuilderS5`)
Procedural faceted low-poly meshes built with `SurfaceTool` (no `.glb`): flat-shaded per-face vertex colours, one shared lit
vertex-colour material and one shared unshaded glow material, every variant built once and cached (shared `ArrayMesh`).
All models stand on y = 0 with their base sunk `GROUND_SINK` (0.12 m) into the terrain, so nothing floats.

| Id | Model |
| --- | --- |
| `tree_root` | tapered 3-segment bark trunk, 5 flared roots, 3 faceted teal canopy clusters, mint glow tips, amber fruit pods |
| `tree_giant` | thick 4-segment trunk, 6 roots, wide layered canopy, lavender tips, amber pods |
| `tree_wetland` | thin curved trunk, flat lavender glowcap canopy, ice-blue tips, pink spore pods |
| `tree_crystal` | short trunk, 3 stacked slate cones (shardpine), amber crystal tips |
| `rock`, `boulder` (mossy), `rock_outcrop` (4 basalt columns) | angular basalt |
| `ore_cyan`, `ore_violet`, `crystal` | basalt mound with glowing crystal / mineral veins |
| `bush` | faceted undergrowth with glowing berries |
| `mushroom_ring` | 7 glowing alien mushrooms in a ring (walk-through) |
| `hill_ridge` | 3-tier terraced hill with moss tops (convex Layer-1 collider) |
| `arch_stone` | natural stone cave arch: 2 pillars (Layer-1) + mossy lintel with glow drips |
| `stump`, `rubble` | what a felled tree / mined rock leaves |

Trees are two meshes (`Trunk`, `Canopy`) so the occlusion fade can treat them separately; the Layer-1 trunk collider never fades.

## Where they appear
* Frontier chunks (`FrontierController._load_chunk`): the legacy sprite kinds `giant_tree`, `root_arch`, `tree`, `rock_low`,
  `shore_rock`, `rock_outcrop`, `crystal_spire`, `spore_crystal` are now `DestructiblePropS5` 3D models (same positions). Flora,
  reeds, lilies, springs and trail lamps stay painted sprites.
* Phase 4J `HarvestNode` trees, rocks and veins (landing, Frontier, cave layers) render a 3D model (stump / rubble when depleted);
  flora nodes keep their sprite.
* The handcrafted landing clearing (`forest_landing.tscn`, generated) keeps its painted ForestProp forest (art pass + tests pin it).

## Density (`DestructibleWorldS5.scatter`)
Deterministic per chunk and seed, keys from the plan slot (`idx` 100+). Per biome:
* Giant Root Forest: 4–6 trees (every 3rd a giant), 3 bushes, 1–2 mossy boulders, mushroom ring (50%), hill ridge (25%).
* Bioluminescent Wetlands: 3–4 glowcap trees, 3 bushes, 1 rock, mushroom ring (70%).
* Crystal Highlands: 2 shardpines, 2 rocks, 1 boulder, 1 ore outcrop (cyan / violet / crystal), hill ridge (40%), stone arch (25%).
Placement: largest clearance first (hills / arches / cave hills, then trees, then undergrowth), up to 32 hashed candidate spots per
slot drawn only from ground outside the trail band and the Frontier Gate approach; output stays ordered by slot index.
Kept clear: the main trail corridor (z 1.4..8.6 on road chunks), ponds, the cave mouth, the Frontier Gate approach and the first
steps north (x 28..42.5, z -20..14), civilization clearings (+ margin), partial core-edge chunks, every legacy prop / node /
harvest node / wildlife anchor, the 4T feature footprint and the explorer's own structures and utilities. Shared meshes and
materials keep memory flat; bushes, rubble and mushrooms cast no shadow; models cull past 80–90 m.

## Chopping / mining (`scripts/game/destructible_world_s5.gd`, `state.dest5`)
E or LMB (lock) starts one swing (`HarvestController.start_chop`, `MiningAction`); each landed swing is one hit with shake, chips,
impact sound and a floating `Chop 2/4`. Trees 3–4 hits (Alien Wood, Bio Filament, Lumina Sap bonus, Sprint 3 wild seed), bushes 2,
rocks 3, boulders 4, outcrops 5, ores 4–5 (Basalt Core, Cyan / Violet Ore, Crystal Fragment). Tool gate = the starter tier-1 tools.
The last hit pays the drops (bag, overflow to the ship locker), removes the Layer-1 collider and leaves a stump (trees) or rubble.
A stump can be cleared with E (+1 Alien Wood). Everything regrows on integer-ms timers (5–30 min) on the home planet.
Keys are `cx:cz:idx` in canonical chunk coordinates, so the same object keeps its state on every side of the WorldWrap seam.

SaveV3 optional strict block `destructible_s5`: `{version: 1, fells, cleared: {key: {kind, regrow_ms, stump}}}`; written only when
something was felled; older saves have no block (nothing cleared). Refused: unknown fields / kinds, bad keys, fractional, negative
or over-long timers, a stump on a rock.

## Occlusion fade
`OcclusionFadeController` already fades any tall `MeshInstance3D` to `TARGET_ALPHA` 0.28; the 3D trunks, canopies, rocks, hills and
arches are picked up automatically. Its fade material is now made lazily on the first fade (dense chunks register many meshes).

Tests: `tests/integration/test_sprint5_3d_destructible.gd`. Updated: `tests/qa/test_phase4n_qa.gd`, `tests/qa/test_explorer_field.gd`
(Frontier `PropSolid` trunks now live under their 3D prop node).
