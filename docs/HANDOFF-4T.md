# STARLiT Phase 4T — Handoff (World Exploration, Environmental Depth, Procedural Variety, Navigation & Discovery)

| | |
|---|---|
| Base SHA | `39cb5ac4136ab150fc48e9a00d900056abd8b19e` (`origin/playtest`, Phase 4S merge, CI 47784659720) |
| Feature branch | `claude/starlit-phase-4t-world-exploration` |
| Latest code SHA | `b4f0987` (docs commits follow; see `git log -1 origin/playtest`) |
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
| T10 Resources | DONE | `482a9c4` | 10-seed required-resource check passes (`RESOURCE-DISTRIBUTION-4T`); timings in PLAYTHROUGH-4T |
| T11 Visual quality | PARTIAL | `482a9c4` | Contact shadows, navy rims on features; `ASSET-REGISTER-4T` with image prompts (no new painted art: reuses existing sprites + primitives) |
| T12 QA | DONE | `b4f0987` | rules 46 / 0, scene 21 / 0, `test_phase4t_qa` 24 / 0, Web QA-J 16 / 0, full regression green (TESTING-4T); regression 4T-D5 fixed |
| T13 Fresh-save playtest | PARTIAL | `cb67085` | Agent run on a New Game (`QAJ_FRESH=1`): 16 / 16, 7.8 min real time, 0 deaths, 0 console errors; not a 30-minute human session (PLAYTHROUGH-4T) |
| T14 Performance & release | PARTIAL | `cb67085` | Headless benchmark 10 scenarios + 10-round transit PASS (nodes / objects / orphans +0); RTX 3050 GPU numbers UNVERIFIED (no GPU in the container); screenshots 01–23 in `docs/screenshots/4t` at `b4f0987` |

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

## Known limits / not done

- Exploration Beacon fast travel (4S data) not added: waypoints cover navigation (4T-04 PARTIAL).
- No cavern waterfall cave template (cave generator v1 kept so saved caves do not move).
- Rover has no new ramps onto feature tops (features are on foot).
- GPU performance UNVERIFIED; T13 is an agent playtest, not a human one.

## Deployment status

- `playtest` fast-forwarded `39cb5ac..c831f89` (no merge commit, no force-push).
- CI run 47860882498 on `c831f89`: all 9 jobs success (build-and-headless incl. Phase 4T QA; Web groups boot-save-frontier,
  cave-camera-resources, underground-companions, industry-living-planet, civilization-4o, engineering-4p,
  core-gameplay-4r, world-4t; deploy).
- `gh-pages` `build-info.json`: sha `c831f8992aacf0352e6702ef0c0f04f1afc54386`, built 2026-12-07T16:00:02Z.
- Live check: the public github.io host is not reachable from the agent container (proxy), so the deployed
  `gh-pages` tree was served locally and checked with `tools/qa/capture_4o_live.mjs`: build-info and in-game F3 SHA
  match, WASD moves, 0 console / page errors -> `docs/screenshots/4t/24_live_f3_sha.jpg`. Opening
  https://uiu82465231-ui.github.io/bingoo/ in a real browser is still recommended (UNVERIFIED from here).
- This docs commit follows on `playtest`; game code is unchanged from `c831f89`.
