# STARLiT Phase 4T — Handoff (World Exploration, Environmental Depth, Procedural Variety, Navigation & Discovery)

| | |
|---|---|
| Base SHA | `39cb5ac4136ab150fc48e9a00d900056abd8b19e` (`origin/playtest`, Phase 4S merge, CI 47784659720) |
| Feature branch | `claude/starlit-phase-4t-world-exploration` |
| Latest pushed SHA | see `git log -1 origin/claude/starlit-phase-4t-world-exploration` (each checkpoint below lists its commit) |
| Engine | Godot 4.7.2-stable, GL Compatibility, Jolt |
| Deployment | not yet merged into `playtest` (see "Deployment status") |

## Checkpoints

| Checkpoint | State | Commit | Notes |
|---|---|---|---|
| T0 Stabilization & baseline | DONE | this doc | Clean worktree of `39cb5ac`: main suite 3014 / 0, 4S QA 13 / 0, the other CI QA suites listed in TESTING-4T; bug register `BUG-REGISTER-4T.md` |
| T1 World generation | DONE | `5677bcc` | `FrontierFeatures` 8 variants (feature_version 1) over generator v1; stable ids `fx_/fxn_/dsc_/sc_`; legacy migration |
| T2 Terrain & traversal | DONE | `5e63c63` | Root bridge (walk both ways), ramps, plateaus, terraces, ravine walls, ruin walls; checkpoints accepted on walkable tops |
| T3 Biome identity | PARTIAL | `5677bcc` | Variants weighted per biome (forest / wetlands / highlands); new props use existing painted sprites + primitives |
| T4 Caves | PARTIAL | `482a9c4` | Generator v1 kept (saved cave layouts must not move); 10 seeds x 5 layers connectivity, nothing buried; 5 cave discoveries; no cavern waterfall template |
| T5 Aquatic | PARTIAL | `482a9c4` | 3 underwater discoveries (dive), existing reef/caverns/abyss unchanged |
| T6 Discoveries | DONE | `5677bcc`, `482a9c4` | 12 types, rewards tiered, partial pickup, never a Guardian Core, map + journal registration; 4Q caches now in the world |
| T7 Wildlife habitats | PARTIAL | `482a9c4` | Shellbacks shelter in feature habitats in rain (moths, striders keep their 4N behaviour) |
| T8 Exploration tools | DONE | `482a9c4` | Cutting / mining shortcuts, Tier-2 mining seams, flashlight inscriptions, drone scan + 6 companion abilities reveal discoveries |
| T9 Map & waypoints | DONE | `482a9c4` | Surface World Map tab, waypoints (24, saved), minimap guidance; beacon fast travel not added |
| T10 Resources | IN PROGRESS | — | 10-seed required-resource check passes; timing measurements in PLAYTHROUGH-4T |
| T11 Visual quality | IN PROGRESS | — | contact shadows, navy rims on features; asset register + image prompts pending |
| T12 QA | IN PROGRESS | — | rules 46 / 0, scene 21 / 0; `test_phase4t_qa` + `web_playthrough_4t.mjs` pending |
| T13 Fresh-save playtest | PENDING | — | |
| T14 Performance & release | PENDING | — | |

## Systems and files

| Piece | File |
|---|---|
| Feature generator (pure) | `scripts/game/frontier_features.gd` (`FrontierFeatures`) |
| Exploration state (SaveV3 `exploration_4t`, strict, WeakRef owner) | `scripts/game/exploration_state_4t.gd` (`ExplorationState4T`, `state.exp4t`) |
| Feature scene builder | `scripts/world/feature_builder_4t.gd` (`FeatureBuilder4T`, called from `FrontierController._load_chunk`) |
| Discoveries / shortcuts / reveals / minimap feed | `scripts/world/exploration_controller_4t.gd` (`ForestLanding.exploration_ctl`) |
| Surface World Map | `scripts/ui/world_map_4t.gd` (`WorldMap4T`, inside the [M] window of `phase4j_ui.gd`) |
| Tests | `tests/unit/test_world_4t_rules.gd`, `tests/integration/test_world_4t_scene.gd` |

Rules to keep: generator v1 content never moves (features only fill free space, decorative props inside a
footprint are hidden, landmarks never); features overlapping a structure in a pre-4T save are suppressed once
(`exploration_4t.suppressed`, saved); Build Mode keeps clear of features (`GameState1B.protected_areas`);
`QuestState`-style back-references stay weak.

## Next command

```bash
git fetch origin && git checkout claude/starlit-phase-4t-world-exploration
godot --headless --path . --editor --import
STARLIT_TEST_ONLY=world_4t godot --headless --path . -s res://tests/run_tests.gd
```

## Deployment status

Not deployed yet. Merge into `playtest` only after the full CI list (TESTING-4T) is green on the final SHA.
