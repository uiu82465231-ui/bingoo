# STARLiT — World Generation (Phase 4T)

## Layers

| Layer | Version | Owner | What it decides |
|---|---|---|---|
| Frontier chunks | generator v1 (`FrontierState.GENERATOR_VERSION`) | `scripts/game/frontier_state.gd` | floor rects, road, wetland pond, resource nodes `fn_*`, harvest nodes `fh_*`, props, wildlife `fw_*` |
| Terrain features | feature v1 (`FrontierFeatures.FEATURE_VERSION`) | `scripts/game/frontier_features.gd` | one feature per full chunk where legacy content leaves room |
| Caves | generator v1 (`CaveGenerator`) | `scripts/game/cave_generator.gd` | rooms, corridors, walls, resources (unchanged in 4T) |

Everything is a pure function of `(world seed, cx, cz)` (or `(seed, layer)`); there are no scene nodes in the
rules. The default seed is 40291; a save keeps its seed in `frontier.world_seed`.

## Feature placement

1. Variant: weighted pick per biome (`BIOME_VARIANTS`) from `hash(cx, cz, seed, 1301)`.
2. Footprint: up to 40 seeded candidate spots inside the chunk (1.3 m from the edge). A spot is rejected when it
   touches the road band, a pond (+1.4 m), the cave entrance or the gate (3 m), a settlement or dungeon clearing,
   or any legacy resource node, harvest node, wildlife home / anchor or landmark prop (+0.7 m).
3. If the seeded variant does not fit, the biome's compact variants are tried in a fixed order.
4. Coverage: 33-63 % of full chunks per seed in the 11 x 11 window around the gate; all 8 variants appear across
   10 seeds (unit test).

Decorative legacy props (flora, plain trees, low rocks) inside a footprint are hidden when the chunk is built;
landmarks (`giant_tree`, `root_arch`, `spring_landmark`, `crystal_spire`, `trail_lamp`) never are.

## Stable ids

| Kind | Id | Note |
|---|---|---|
| Feature | `fx_<cx>_<cz>` | one per chunk |
| Extra resource node | `fxn_<cx>_<cz>_<k>` | same harvest rules and `node_deltas` as `fn_*` |
| Discovery | `dsc_<cx>_<cz>_<k>`, `wd_*` (world), `cdsc_l1..l5` (caves) | |
| Shortcut | `sc_<cx>_<cz>_<k>` | opened state saved |

## Legacy saves and bases

- A save without `exploration_4t` runs `ExplorationState4T.migrate_legacy` once: every feature whose footprint
  touches a structure the player already built is suppressed and the suppression is saved. Features never
  appear on top of an old base.
- New buildings: `GameState1B.protected_areas("surface")` adds a keep-out circle for each feature in discovered
  chunks (and their neighbours), so Build Mode refuses to place on terrain features.
- Reserved core rects, the world boundary cliffs at +-64 chunks and the Phase 4I chunk overlap rules are untouched
  (features are only generated for full, non-partial chunks).
