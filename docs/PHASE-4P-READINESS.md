# STARLiT — Phase 4P Readiness (after the Phase 4O P1 hotfix)

What Phase 4P starts from: the deployed build, what Phase 4O delivered, what was fixed, what is still
open, and the contracts (SaveV3, tests, CI) that 4P has to keep.

## 1. Final deployed build

| | |
|---|---|
| Branch | `playtest` (fast-forward from `neon/starlit-phase-4o-qa-fixes`) |
| Phase 4O base | `066142f` (4O deployed, before the hotfix) |
| Hotfix commits | `56ef885` (P1 fixes) + the verification commit listed in [HANDOFF-4O](HANDOFF-4O.md#p1-hotfix-final-verification) |
| Verified deployed game build | `0f09691` — CI run 47620713987, every job green; gh-pages `87f1932`; F3 "sha 0f09691" |
| Docs after it | `cddb24a` + a doc-fix commit on top of `0f09691` (docs only; their CI run redeploys the same game code) |
| Site | https://uiu82465231-ui.github.io/bingoo/ |

## 2. Phase 4O systems (done)

- **Factions and reputation**: 4 factions (Verdari, Kharuun, Nymari, Ashen Syndicate), 5 tiers
  (Hostile → Allied), reputation from quests, kills and trade (`scripts/game/civilization_state.gd`).
- **Settlements**: 4 settlements on Frontier chunks with 16 buildings and 16 NPCs on daily routines (work,
  trade, walk, shelter in rain, defend), ambient audio, alerts (`settlement_controller.gd`).
- **Dialogue and trade**: E talks; Trade view with Buy/Sell lists; 5 shops with stock, restock and
  dynamic prices clamped so no buy/sell loop exists (`dialogue_panel.gd`, `economy_state.gd`).
- **Quests**: 46 (12 main, 20 faction, 8 repeatable, 6 exploration), journal F2, tracker, predicates that
  credit earlier progress (`quest_state.gd`, `civ_panel.gd`).
- **Dungeons**: 4 instanced sites at y -200, 5 puzzle types, 6 enemy kinds with telegraphed attacks,
  chest once, save inside, zone minimap (`dungeon_state.gd`, `dungeon_controller.gd`, `enemy_4o.gd`).
- **Base defense**: 10 defense modules in Build Mode, turrets (power, ammo, line of sight, filters),
  gates, traps, repair, raids WARNING → APPROACH → ASSAULT → RETREAT → RECOVERY → COMPLETED, Ashen patrols
  (`defense_state.gd`, `defense_controller.gd`).

## 3. Bugs fixed

| Bug | Root cause | Fix |
|---|---|---|
| P1: every load kept the old GameState1B alive | `QuestState.gs` held its owner strongly: state.quests ↔ state was a RefCounted cycle | `QuestState.gs` is a WeakRef (like `Phase2AState.host`) |
| P1: SaveV3 with raid ASSAULT and no raiders loaded and was counted as won | `DefenseState.restore` checked each raider row but not the raid as a whole | Active phases need exactly their wave's raiders and no result; IDLE no result; after the assault the result must be the last history row; lanes in range; history numbers strictly increasing and never ahead of the raid |
| Earlier 4O fixes | marsh gap, crystal lane, patrol kill, moths, 4I chunk, gate, dungeon minimap | see [HANDOFF-4O § O9](HANDOFF-4O.md) |

## 4. Tests before and after the hotfix

| Suite | Before (`066142f`) | After |
|---|---|---|
| Main headless (`tests/run_tests.gd`) | 2545 / 0 | 2603 / 0 |
| `test_reload_raid_4o` (new) | 22 / 7 on the old code (10/10 old states alive; forged raids loaded) | 54 / 0 |
| `test_save_compat_4o` | 23 / 0 | 27 / 0 |
| `test_phase4o_qa` | 130 / 0 | 130 / 0 |
| `test_reload_soak_4o` (new, 100 loads) | — | 20 / 0 (nodes, orphans, objects, RAM flat at 10/50/100) |
| Web QA-J `web_playthrough_4o.mjs` | 25 checks | 26 / 26 locally and in CI run 47620713987 |

## 5. Open limits

- 4 NPCs per settlement (the brief asked 15–25); scenario A measures all 16 at ~6.6 µs each.
- Performance numbers are headless (CPU frame cost); no real-GPU run yet
  (`godot --path . -s res://tools/qa/benchmark_4o.gd -- 22 2` on a GPU machine).
- Web QA covers the first raid wave; waves 2–3 and the Heavy raider are covered headless only.
- github.io is not reachable from the QA container; the live check runs on the gh-pages tree
  (byte-identical) — repeat `tools/qa/capture_4o_live.mjs` against the public URL from a browser machine.
- Two Web checks are timing-sensitive on slow CI runners (`save_qa_1b.mjs` two-tab toast,
  `web_playthrough_4m.mjs` production toggle); a re-run of the failed job on the same SHA has passed each time.

## 6. Industry ready to build on (Phase 4M + 4N + 4O)

- `scripts/game/industry_state.gd` (`state.ind`): fixed 100 ms integer steps, power grid, machines, belts,
  splitters/mergers, inserters, storage with reserve and priority, research, creature labor
  (`industry_labor.gd`), cargo drones and the layer lift (`industry_drones.gd`), `stats` of produced and
  consumed items. Deterministic and save-strict (`industry_4m` block).
- 4N feeds it: weather → grow rate, rain waters Grow Beds, factory noise grid draws wildlife.
- 4O consumes it: shops buy factory output (steel plate, circuits…), defense modules cost factory parts,
  turrets draw from Power Units.

## 7. SaveV3 schema Phase 4P must keep

`save_version` 3, `scene_id`, `planet_id`, and the SaveV1 body (`player`, `bag`, `locker`, `pet`, `station`,
`ore_nodes`, `beacon`, `checkpoint_position`, `location`, `trip(s)`, `deaths`, `shortcut_open`,
`game_time_ms`) plus the phase blocks:
`phase2a`, `phase2b`, `forest_camp`, `forest_route`, `lookout_survey`, `rover`, `drone`, `outpost`,
`frontier`, `cave`, `underground_4k`, `underwater`, `resources_4j`, `guardians`, `ecosystem`,
`companions_4l`, `companions_4l2`, `industry_4m`, `planet_4n`, and the 4O blocks:

| Block | Keys (exact) |
|---|---|
| `civilization_4o` | `version, rep, settlements, met, kills` |
| `economy_4o` | `version, credits, shops, earned, spent` |
| `quests_4o` | `version, records, tracked` |
| `dungeons_4o` | `version, discovered, cleared, inside, rooms, rng` |
| `defense_4o` | `version, hp, ammo, filters, raid{phase, ms, wave, raiders[{kind,hp,lane}], anchor, number, result}, history[{number,result}], patrols, cooldown_ms, rng` |

Rules: every optional block is strict and all-or-nothing (a bad block → INVALID, running game and file
untouched); whole milliseconds only; older saves (V1, V2, V3 without a block) start that system fresh.
A new 4P block must be optional, versioned, exact-keyed and covered by a `test_save_compat_*` case,
and the fixtures in `tests/fixtures/saves/` must keep loading (`test_reload_raid_4o` loads five of them).
Back-references from a sub-state to `GameState1B` must be weak (see `QuestState.gs`, `Phase2AState.host`);
`test_reload_raid_4o` / `test_reload_soak_4o` fail if a replaced state survives a load.

## 8. Blueprints and advanced logistics (direction)

- **Blueprints**: copy a rectangle of industrial entities (module id, grid cell, rotation, recipe, filters,
  priority) into a saved blueprint list; paste shows a multi-ghost using the existing `validate_placement`,
  `IndustryState.snap` and 90° rotation; cost is the sum of the modules, paid from bag + locker as now.
  Save under a new optional `blueprints_4p` block (exact keys, max count, whole numbers).
- **Advanced logistics**: drone routes across layers through the lift (the lift already moves items), request
  / provider chests on top of the reserve + priority storage, train-like conveyor buses with belt heights,
  and a statistics tab drawing `stats` over time. Keep the 100 ms integer step and the no-negative /
  no-creation invariants that QA-H checks.

## 9. Ship upgrades and interplanetary preparation (direction)

- The ship hub already has Star Map travel (2B, Spore moon zone), cargo locker, Battery Station and Clone Bay.
  Ship upgrades fit as outpost-style modules on the ship deck or a new `ship_4p` block: hull, cargo, fuel cell
  capacity, life-support gear for hostile atmospheres (the 2B rebreather rule generalises).
- Interplanetary prep: a second planet as another temporary zone (pattern `Phase2BController.FOREST_NODES`),
  trade routes that sell 4M output to off-world factions through the 4O economy (prices, stock, reputation),
  and quests of a new `interplanetary` category in `civilization_4o.json`'s generator.
- Forest-only logic must keep checking `state.planet_id == Phase2BState.HOME`; 4O settlements, dungeons,
  patrols and raids already do.
