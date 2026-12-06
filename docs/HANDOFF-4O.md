# STARLiT Phase 4O — Handoff (Alien Civilization, Economy, Dungeons, Base Defense)

Branch `feature/starlit-phase-4o-alien-civilization` from `origin/playtest` `8ed44e2` (Phase 4N).
Godot 4.7.2, GL Compatibility, Jolt. The checkpoint log below is updated at every checkpoint (O0–O10).
Base SHA `8ed44e2` · current head: see `git log -1` on the branch (last entry below).

## Checkpoint log

| Checkpoint | Commit | State |
|---|---|---|
| O0 Stabilization | `689359f` | Marsh gap widened; controls audit; 10-loop memory check; Phase 4O QA suite + CI step |
| O1–O4 rules | `22fdae4` | Factions, reputation, economy, quests (rules + data + SaveV3 blocks, 71 unit checks) |
| O1–O4 scene | `27010da` | 4 settlements + 16 NPCs (routines), dialogue/trade window, Journal [F2] / Factions [F4] / Atlas, HUD tracker, minimap markers (66 integration checks) |
| O5–O7 | `e329a76` | 4 dungeons (5 puzzle types), 6 enemy kinds (telegraphed attacks), 10 defense buildings in Build Mode, raids, turrets, patrols; dungeons_4o / defense_4o (101 unit + 56 integration checks) |
| O8 art / UI / audio | `dbe7845` | Semi-Pixel civ art (buildings, NPCs, emblems), settlement ambient loop + raid/hostile alerts, save-compat suite, 8 system docs |
| O9 QA | `f08da23`, `a0756ba`, `7bc145a` | QA-A..QA-I (130 checks), barricade gate open/close, dungeon minimap, fixes below; Web QA-J + fixtures; benchmark; 24 screenshots; TESTING-4O |
| O10 docs / deploy | `935679f`, `64e424a`, `1aba864` (deployed), this docs commit | HANDOFF, AGENTS.md, QA-J fixes, merge to `playtest` (fast-forward), deploy verified |

## O0 — Stabilization

### Baseline (clean worktree of `8ed44e2`)

- Main suite: **2215 / 2215**, 0 failed (same as the 4N report).
- QA suites: see the table in [TESTING-4O](TESTING-4O.md) once O10 lands; O0 re-ran the suites that touch the
  marsh, the frontier and RMB on this branch (`test_phase4n_qa`, `test_wetland_ecology`,
  `test_frontier_wildlife_cave_qa`, `test_frontier_floor_minimap_qa`, `test_camera_rmb_boss_qa`).

### 1.1 Marsh gap (explorer stuck at (43.5, 0, -18))

Root cause: three wall boxes left a single 0.25 m capsule-centre row free at z = -18.0:

| Wall | Was | Now |
|---|---|---|
| `CrystalHighlands/WallWest` | x 43..44, z -17.5..-4.5 | z -16.6..-4.5 (`Vector3(43.5, 1.1, -10.55)`, size `(1, 2.2, 12.1)`) |
| `GiantRootForest/WallSouthEast` | x 34.8..44.0, z -19.2..-18.4 | x 34.8..41.6 (`Vector3(38.2, 0.7, -18.8)`, size `(6.8, 1.4, 0.8)`) |
| `GiantRootForest/WallEastSouth` | x 43.8..44.6, z -22.1..-18.9 | z -22.1..-20.1 (`Vector3(44.2, 0.7, -21.1)`, size `(0.8, 1.4, 2)`) |

- The free capsule-centre band is now ≥ 2 m (actual clear width ≈ 2.6 m) between the south Frontier, the
  Bioluminescent Wetlands and the Giant Root Forest. A circle of the rover's half width (r 0.85) also has a
  connected path (`tools/qa/probe_marsh_gap.gd -- 36 48 -22 -14 0.85`).
- Edited in `tools/build_forest_landing.gd` and, by hand, in `crystal_highlands.tscn` /
  `giant_root_forest.tscn` (transform, BoxShape3D, BoxMesh size and subdivision only). The generator is not
  deterministic (it re-rolls `unique_id`s and auto-names in ~17 scenes), so a full regenerate would bury the
  change in noise; the hand edit matches what the generator writes for the new sizes.
- Visual = collision (same box). The minimap and streaming read the chunk scenes, so nothing else changes.
  Wildlife homes are not near the gap.
- Test: `tests/qa/test_phase4o_qa.gd` holds real WASD (and Dash) both ways south ↔ wetlands and south ↔ Giant
  Root. On the old walls 3 of 5 walks stall at x ≈ 44.3, z ≈ -17.6; on the new walls all pass.

### 1.2 Controls audit

- RMB (`click_order`) never issues a walk order any more: `PlayerController._physics_process` clears the move
  and the lock, then locks an enemy/mineral under the cursor. `ClickOrders.place_order` has no live caller
  (only tests). RMB on empty ground therefore clears the lock and does not move the explorer (tested).
- A modal panel (`ui_modal_open`) swallows RMB: no lock, no walk (tested with the Inventory open).
- Build Mode reads RMB as an action and still cancels on RMB (tested).
- I / O / J / H / 8 / M open their tabs, Esc closes them (tested). F, K tested. All letter keys A–Z and 0–9
  are bound; Phase 4O UI keys must use free keys (F1, F2, F4–F7, `,` `.` `/` `;` `'` `[` `]` `-` `=` `` ` ``).

### 1.3 Memory (10 loops Surface → Frontier → Wetlands → Underground → Surface)

`godot --headless --path . -s res://tools/qa/memory_loop_4o.gd -- 10` (headless, no 4M factory loaded):

| Sample | Nodes | Orphans | Objects | Resources | Static MB |
|---|---|---|---|---|---|
| After warm-up loop | 2396 | 0 | 6185 | 1238 | 183.9 |
| Loops 1–10 | 2396 (every loop) | 0 | 6185 | 1238 | 184.0 |
| Growth | +0 | +0 | +0 | +0 | +0.1 |

The 4N figure (4786 nodes) includes a 242-building factory; this loop measures the base world. CI runs it.

## O1–O4 — Factions, settlements, NPCs, economy, quests

| Piece | File |
|---|---|
| Data (generated) | `data/definitions/civilization_4o.json` ← `python3 tools/data/make_civilization_4o.py .` (also appends the 10 Phase 4O items to `content_1b.json`, idempotent) |
| Data access | `scripts/game/civ_db.gd` (`CivDB.load_default()`) |
| Factions / reputation / settlements / NPC routine | `scripts/game/civilization_state.gd` (`state.civ`, SaveV3 `civilization_4o`) |
| Star Credits, shops, dynamic prices | `scripts/game/economy_state.gd` (`state.market`, SaveV3 `economy_4o`) |
| Quest Manager | `scripts/game/quest_state.gd` (`state.quests`, SaveV3 `quests_4o`) |
| Settlements + NPC actors (scene) | `scripts/world/settlement_controller.gd` (`ForestLanding.settlement_ctl`, node `Level/Settlements`) |
| Dialogue + trade window | `scripts/ui/dialogue_panel.gd` (`ForestLanding.dialogue_ui`) |
| Journal / Factions / Atlas / Defense window + HUD tracker | `scripts/ui/civ_panel.gd` (`ForestLanding.civ_ui`) |
| Frontier clearings | `FrontierState.in_civ_clearing()` drops procedural nodes/props/wildlife inside settlements and round dungeon gates |

Settlements (all on full Frontier chunks, away from core floors):

| Id | Faction | Rect (x, z, w, d) | Entrance |
|---|---|---|---|
| `verdari_grove` | Verdari | 38, 15, 12, 12 (south of the road, chunk 0,1) | (44, 14.6) |
| `kharuun_forgehold` | Kharuun | 70, -17, 12, 12 (highlands, chunk 2,-1) | (76, -4.6) |
| `nymari_haven` | Nymari | 68.5, 13.5, 15, 15 around the glow pool (chunk 2,1) | (70, 13) |
| `ashen_outpost` | Ashen Syndicate | 86, -1, 12, 12 astride the road (chunk 3,0) | (86.4, 5) |

Keys: **F2** Quest Journal, **F4** Faction Directory (every letter and digit was already bound). E on an NPC
talks. Esc closes / goes back from Trade. The Nomad Micro-Camp trader is untouched.

Economy invariant (tested over every shop × item × pressure × tier): buy multiplier is clamped to 0.60–1.80
after reputation, sell multiplier to 0.20–0.55, buy rounds up and sell rounds down, so no sell price anywhere
reaches any buy price anywhere.

Old saves: no 4O blocks → fresh standing (start reputations), 40 Star Credits, empty journal. Predicate
objectives (guardian bosses, AETHRON, nav core, dungeons, settlements, scans, items) credit the moment the
quest unlocks, so earlier progress counts. The nav core / Cinder Spire unlock is not gated by quests.

## O5–O7 — Dungeons, enemies, base defense

| Piece | File |
|---|---|
| Dungeon rules (puzzles, doors, fights, reward, inside) | `scripts/game/dungeon_state.gd` (`state.dungeons`, SaveV3 `dungeons_4o`) |
| Enemy loot RNG + kill awards | `scripts/game/enemy_rules.gd` (`EnemyRules`) |
| Defense HP / ammo / power / filters, raids, patrols | `scripts/game/defense_state.gd` (`state.defense`, SaveV3 `defense_4o`) |
| Enemy actor (6 kinds) | `scripts/world/enemy_4o.gd` (`Enemy4O extends WildlifeBody`) |
| Gates + instanced zones | `scripts/world/dungeon_controller.gd` (`ForestLanding.dungeon_ctl`, `Level/DungeonGates`, `DungeonCtl/Dungeon_<id>`) |
| Defense buildings, turrets, traps, raiders, patrols, Defense tab | `scripts/world/defense_controller.gd` (`ForestLanding.defense_ctl`, `Level/Defense`) |

- Dungeons are zones at y -200 (x 0 / 80 / 160 / 240), rooms 12 × 10 m along +x. While inside,
  `GameState1B.in_dungeon()` is true: Frontier chunks, settlements, weather, Build Mode and the drone are off,
  the floor base is the zone floor, and a save made inside reloads inside (`DungeonController.safe_load_point`
  checks the spot against the room layout). Death inside drops the Beacon at the gate.
- Puzzles: light (turn mirrors until the beam passes), crystal (turning one turns its right neighbour),
  power (a switch flips its neighbours), pressure (walk the plates in the mural's glyph order), repair (pick up
  the spare parts; a Repair Kit replaces one). Start states are hashed from the ids, never solved, always solvable
  (tested by solving every room through the public moves).
- Enemies: melee / ranged / slam, each telegraphed on the floor (ring or line) and resolved where the explorer
  stands when it ends. Scout falls back below 30 %, Defender guards after 3 hits, Warden takes half damage
  except while recovering, Drone hovers. Kills: civ counter, reputation (Ashen −2 / rivals +1), quest `defeat`
  event, Star Credits, loot on the saved RNG.
- Defense buildings are outpost modules (Build Mode [B] → [9] → Defense; surface only; X dismantles). E loads
  ammo / changes a turret's target filter / repairs with a Repair Kit. Turrets need power (a charged Power Unit
  in range), ammo and line of sight on the world layer; Ammo Depots refill empty turrets in 8 m.
- Raids: WARNING → APPROACH → ASSAULT → RETREAT → RECOVERY → COMPLETED → IDLE (8 min cooldown). Scheduled when
  "Ashen Threat" is active with a turret built, or after the Archive quest while the Ashen are Distrusted or worse.
  Raider HP is saved, so a reload mid-raid restores the same raid. Won → `defend` objective; lost → defend quests fail.
- Ashen patrols: Burnt Road (62, 6), Slag Ridge (96, −10), Ash Wallow (58, 30); a wiped squad returns after 5–7 min.

## O8 — Art, UI, audio

- Semi-Pixel civilization art painted by `tools/art/paint_civ_4o.py` (buildings per faction, 16 NPC portraits,
  faction emblems in the Factions tab), settlement ambient loop (`AudioStreamPlayer3D` per settlement, plays only
  while the settlement is streamed in), alerts: a toast when the explorer is Hostile inside, or a raid is active
  within 70 m of a settlement.
- `tests/integration/test_save_compat_4o.gd`: SaveV3 with / without every 4O block, the 1B / 2A / 4N fixtures,
  strict rejection of malformed blocks.

## O9 — Integration QA, bugs found and root causes

| Bug | Root cause | Fix |
|---|---|---|
| Explorer stuck at the marsh gap (43.5, -18) | three wall boxes left a 0.25 m free row | walls shortened (O0, see 1.1) |
| Sanctuary crystals blocked the door lane | crystal row at z 0.5 sat on the walk lane between doors | crystals moved to z 1.6 (`dungeon_controller.gd`) |
| 4N QA explorer killed on the Burnt Road | Ashen patrols spawned for a fresh explorer who never met the Ashen | patrols only after `ashen_outpost` is discovered (`DefenseState.patrols_active`) |
| 4N QA moth hunt found no moths | the settlement clearing filter also removed `wetland_moth` | moths (harmless fliers, strider prey) stay in clearings |
| 4I QA seed-difference check failed | chunk (3,0) became the fixed Ashen outpost clearing | the check uses chunk (5,0) + a road check on (3,0) |
| Barricade Gate could not be opened | gate had no open state | `GATE_STATES` closed/open, E toggles, collider disabled while open, saved |
| Dungeon minimap showed the surface | the widget had no zone mode | `minimap_spec()` + `MinimapWidget.update_dungeon` (visited rooms, corridors, exit) |
| QA-J defense fixture raided on load | Distrusted Ashen + Archive claimed is itself a raid trigger | fixture keeps the Ashen Neutral; the built turret starts the raid |

Balance check (`tools/qa/probe_defender_fight.gd`): standing still and firing, the explorer (5 HP) loses to the
Ancient Defender (18 HP, 2 dmg, 0.7 s telegraph) in 7.7 s; stepping out of each telegraph wins in 11.8 s at full HP.
The telegraph is the intended counter, so no stat change.

## O9 / O10 results

Headless (this branch, Linux, Godot 4.7.2):

| Check | Result |
|---|---|
| Main suite `tests/run_tests.gd` | **2545 passed, 0 failed** |
| `test_phase4o_qa` (O0 + QA-A..QA-I) | **130 / 0** |
| 4N / 4M / 4L-II / 4E QA | 62 / 0 · 302 / 0 · 312 / 0 · 36 / 0 |
| 4I, floor/minimap, wildlife/cave, camera/RMB/boss, explorer field, 4J, 4K QA | all exit 0 (CI runs each) |
| Memory loop (10 × Surface → Frontier → Wetlands → Underground) | nodes +0, orphans +0, objects +0, static +0.0 MB |

Web QA-J (`tests/web/web_playthrough_4o.mjs`, real keys and mouse, Chromium + SwiftShader): local export
Part A **17 / 17**, Part B **8 / 8**, zero console errors; CI job `web-qa (civilization-4o)` green on `1aba864`.

Performance (`tools/qa/benchmark_4o.gd -- 22 2`, **headless, CPU frame cost only — NOT a GPU benchmark**;
draw calls read 0 headless). Run without `--headless` on the owner's machine for GPU numbers:

| Scenario | avg FPS | mean ms | p95 ms | p99 ms | 1% low FPS | physics ms | nodes | static MB | extra |
|---|---|---|---|---|---|---|---|---|---|
| A settlement (16 NPCs, rain, wildlife 10) | 144.9 | 6.90 | 11.03 | 11.58 | 79.6 | 6.1 | 3111 | 195.6 | NPC tick 105 µs (6.6 µs / NPC) |
| B factory (242 buildings) | 143.7 | 6.96 | 16.37 | 21.17 | 44.2 | 15.1 | 5169 | 230.4 | industry 100 ms step 3.6 ms, market 25 µs |
| C raid (ASSAULT, turret, 2 raiders) | 143.5 | 6.97 | 16.46 | 20.72 | 43.9 | 17.1 | 5203 | 230.9 | raid tick 219 µs |
| D travel (surface → dungeon → cave → surface ×2) | 143.7 | 6.96 | 15.59 | 19.46 | 44.4 | 26.1 | 5279 | 234.7 | 2 dungeon trips |

Mean frame time is capped by the headless loop; p95/p99 and 1% lows show the real spikes (factory steps and chunk
streaming). The game has 4 NPCs per settlement (16 total), below the brief's 15–25 per settlement; scenario A
measures all 16 and the per-NPC cost scales linearly.

Screenshots: `docs/screenshots/4o/` (24 in-game shots + `captions.json`, each with seed 40291, area, position and
SHA); `4o_24_live_f3_sha.jpg` is the deployed build with F3 (SHA 1aba864).

## Deployment

- `playtest` fast-forwarded `8ed44e2` → `1aba864` (no force; `main` untouched).
- CI run 47536845199 on `1aba864`: build-and-headless (main suite, every QA suite incl. 4O / 4N / 4M, memory loop,
  one Web export) ✅; web-qa boot-save-frontier ❌ on the first attempt (`save_qa_1b.mjs` line 62, a two-tab toast
  wait timed out after 240 s on the runner; the same suite passes 4/4 locally on this code and passed on
  `8ed44e2`) → re-run of that job on the same SHA and artifact ✅; cave-camera-resources ✅;
  underground-companions ✅; industry-living-planet ✅; **civilization-4o ✅**; deploy ✅.
- gh-pages commit `2465246` "Deploy STARLiT playtest (1aba864…)"; its `build-info.json` = `1aba8647d1223ea41bd2585b7bad7648aff05928`.
- Live check (`tools/qa/capture_4o_live.mjs`): build-info and `window.__starlit.build_sha` = `1aba864…`, F3 overlay
  "sha 1aba864", real WASD moves, 4O state present, zero console errors. github.io is blocked by this container's
  proxy, so the check ran on the gh-pages tree served locally (byte-identical to the deployed site); run the same
  script against https://uiu82465231-ui.github.io/bingoo/index.html from any browser-capable machine to repeat it.
- QA-J fixes found on the way (test/fixture only, no rule weakened): fight from the Thorn Court doorway and step out
  of telegraphs (a standing explorer loses, see Balance check); RMB leads moving raiders; the loop fixture carries the
  Cargo Expansion (with 3 slots the game correctly refuses the chest: "Bag full: make room for the reward").

## Known issues / limits

- Benchmark scenario A reports `trade_view=false` (the Trade button is looked up before the window refreshes);
  the window itself is covered by QA-C and QA-J.
- Benchmark scenario C measures the first wave (2 scouts) shortly after ASSAULT starts; the follower is not
  summoned in that scene, and turret shots were 0 within the 8 s window (raiders still out of range).
- NPC count per settlement is 4 (data), lower than the brief's 15–25.
- Headless/SwiftShader numbers only; no real-GPU measurement was possible in this container.

## Next steps

1. Run `godot --path . -s res://tools/qa/benchmark_4o.gd -- 22 2` on a GPU machine and add the numbers here.
2. More NPCs per settlement (data in `tools/data/make_civilization_4o.py`) if the 15–25 target is kept.
3. Later raid waves (2–3) and the heavy raider in real-input Web QA.

## P1 hotfix (final verification)

Branch `neon/starlit-phase-4o-qa-fixes` from `066142f` (playtest had no newer commits): `56ef885` (fixes),
`d422941`, `c0959f0`, `cea2145`, and the QA-J / docs commits after it; merged into `playtest` by fast-forward.

| P1 | Root cause | Fix |
|---|---|---|
| Ten loads kept ten old `GameState1B` alive | `QuestState.gs` was a strong back-reference: `state.quests` ↔ `state` formed a RefCounted cycle | `QuestState.gs` is a WeakRef (getter/setter, like `Phase2AState.host`) |
| SaveV3 with raid ASSAULT and no raiders loaded and counted as won | `DefenseState.restore` validated raider rows one by one, never the raid as a whole | Active phase (WARNING/APPROACH/ASSAULT) = exactly its wave's raiders and no result; IDLE no result; RETREAT/RECOVERY/COMPLETED result = last history row; lanes inside the spawn offsets; history numbers strictly increasing, ≤ the raid number. Rejected files are INVALID with the running game and the file unchanged |

All raiders at 0 HP in ASSAULT is still accepted: the game writes it when a save lands between the last kill
and the next state tick, and the loaded raid is then won (once) on the next tick.

Results (local, Linux headless + Chromium/SwiftShader Web export of this tree):

| Suite | Before (`066142f`) | After |
|---|---|---|
| Main `tests/run_tests.gd` | 2545 / 0 | **2603 / 0** |
| `test_reload_raid_4o` (new) | 22 / 7 on the old game code (10/10 old states alive; 6 forged raids loaded) | **54 / 0** (A reload lifecycle, B forged blocks, C every raid phase saved by the game) |
| `test_save_compat_4o` | 23 / 0 | **27 / 0** (9b–9e) |
| `test_reload_soak_4o` (new, 100 loads) | — | **20 / 0**: old states 0 alive at 10/50/100; nodes 2720 → 2720, orphans 0, objects 6904 → 6904 (minus the soak's own WeakRefs), static 193.2 → 193.2 MB; Quest / NPC (16 actors, 16 talk points) / Trading / Raid work after |
| `test_phase4o_qa` | 130 / 0 | **130 / 0** |
| 4N / 4M / 4L-II / 4K / 4J / 4I / 4E QA | 62 · 302 · 312 · 235 · 25 · 23 · 36 | same, all 0 failed |
| floor/minimap · wildlife/cave · camera/RMB/boss · explorer field · wetland ecology | 19 · 21 · 42 · 23 · pass | same, all 0 failed |
| Memory loop (10) | +0 nodes / +0 orphans | +0 / +0 (static +0.1 MB) |
| Web QA-J `web_playthrough_4o.mjs` | 25 checks | **26 / 26**, 0 console errors (adds real K mid-raid + page reload: same phase, same raider HP, quest still active; quest progress after the win) |

Phase 4L has no separate QA script; it is covered by the main suite (`test_companion_scene`,
`test_companion_advanced_scene`) and Web `web_playthrough_4l.mjs` in CI. The soak's first draft showed
+1 object per load; that was the soak's own WeakRef per load (a scene probe without WeakRefs grew +0), so
the soak now subtracts them and says so in its output.

QA-J changes on the way (route / fixture only, no assertion loosened): NPC approach tries the open sides
(Thal stands against the Root Longhouse), leave the Hall of Light from the last mirror's spot, mid-raid save
in APPROACH or ASSAULT (the turret can finish the wave in APPROACH), quest status ACCEPTED or IN_PROGRESS.

### CI and deployment

| Run | SHA | Result |
|---|---|---|
| 47610436282 | `6b7744c` | build-and-headless ✅ (incl. new soak step), 4 Web groups ✅, civilization-4o ❌: Mira Buy read before the click landed; mid-raid K read localStorage before the save landed (slow runner) → test waits fixed (`9d9b519`) |
| 47616236887 | `9d9b519` | civilization-4o ❌ (Buy check still read too early) and industry-living-planet ❌ (known 4M tab-click flake: `7/8 research(clicked, tab=overview)`) → dialogue clicks wait for the window to change, Buy waits for the bag (`0f09691`) |
| **47620713987** | **`0f09691`** | **every job green on the first attempt**: build-and-headless, boot-save-frontier, cave-camera-resources, underground-companions, industry-living-planet, civilization-4o, deploy ✅ |

- One Web artifact per SHA: `web-build-0f0969189aca0c06799da75872f007c7909a8147` was uploaded once by
  build-and-headless; every web-qa job downloaded it (each checks `build-info.json` against `GITHUB_SHA`) and the
  deploy job published that same artifact.
- gh-pages commit `87f1932` "Deploy STARLiT playtest (0f09691…)"; gh-pages `build-info.json` sha `0f0969189aca0c06799da75872f007c7909a8147`, built 2026-12-06T07:00:55Z.
- Live check (`tools/qa/capture_4o_live.mjs` on the gh-pages tree): build-info and `build_sha` = `0f09691…`, F3 overlay
  "sha 0f09691" (`docs/screenshots/4o/4o_25_hotfix_live_f3_sha.jpg`), real WASD moves, 4O state present, zero console
  / page errors. https://uiu82465231-ui.github.io/bingoo/ answers 403 through this container's egress proxy, so the
  public URL itself was not opened from here; repeat the script against it from a browser machine.
- Follow-up suggested: harden the 4M Web QA tab / toggle clicks (wait for a stable point, retry on state) — two
  of the last four CI runs needed a re-run or a fix because of slow-runner click timing in `web_playthrough_4m.mjs`.
- This docs commit is pushed to `playtest` after `0f09691`; it changes docs only, and its own CI run redeploys the same
  game code (see git log for the final head).
