# Testing — Phase 4W-01B

All runs: Godot 4.7.2, headless, CPU only (no GPU / RTX 3050 measurement). Saves only under `user://test_saves/`.

## New tests

| Test | What | Result |
|---|---|---|
| `tests/unit/test_guardian_attacks_4w1b.gd` (in `tests/run_tests.gd`) | data (3 x 3 attacks, telegraph >= 0.75 s, recoveries, heavy -> weak point), shape hit tests, tracking, deterministic scheduling, difficulty profiles, zone layouts always escapable, no attack covers >= 50 % of an arena, walkability grid / lane length / path checks | 63 / 0 |
| `tests/qa/test_guardian_combat_4w1b_qa.gd` (scene, deterministic) | every attack of the three Guardians: marker before damage, telegraph / recovery time = data, inside -> one hit of the attack's damage, edge in / edge out / moved after commit / behind the Guardian / ran out -> geometry = damage, quake ring (2 waves, one hit max, back-in safe), zones: standing in one for its life = 1 hit, escape spot exists; Current Surge: bounded pull, no damage, no lock, ends on free floor, swimming away works; Kryolith: beam stops at a spire, Lance weak point x1.25 once, no multiplier outside the window, Highlands stalker stays out; pause on menu / focus loss; leaving the arena mid-attack; defeat mid-telegraph with hazards; reload (L) during recovery; difficulty values; save before / after claim with a full bag (overflow to locker, one Core); rematch confirmation (charging, same-burst press, walk-away / menu / time-out cancel, confirm, rematch materials once); hazard cap; 10 cleanup cycles (no node growth, 0 orphans) | 308 / 0 |
| `tests/qa/test_guardian_real_4v3_qa.gd` (real input, extended) | see below | all checks pass for the 3 Guardians (19 / 19 / 23) |
| `tools/qa/perf_guardians_4w1b.gd` | CPU perf before / after | `docs/data/perf_guardians_4w1b_{before,after}.json` |
| `tools/qa/save_compat_4w1b_make.gd` + `_load.gd` | a 0cdb173 save (Vespara pending, Kryolith claimed) loaded on this branch | load OK, pedestal at the new home, claim OK, Kryolith Core and items kept |

### Real-input fight (`test_guardian_real_4v3_qa.gd -- <gid> [nododge] [weapon=<id>] [diff=<d>] [trace]`)

Controls: WASD, dash (sprint-swim underwater), RMB lock, held shoot, E, V, K, L. Not used during a fight: HP edits, Guardian
HP edits, debug kill, invulnerability, oxygen edits, cooldown reset, teleport.
FIXTURES (labelled in the output): start position outside the arena; crafted dive gear (materials granted, real
recipes); crafted weapon for `weapon=` runs; 3 Restorative Broths granted and used from the Quickbar only between the
fight and the rematch.
Flow: walk / swim in -> fight -> E at the pedestal (planned path) -> 4 repeated E (no fight starts) -> walk away (cancel) ->
K / L -> broth -> E, E (confirm) -> rematch -> E (materials) -> E (only asks).
4W-01B agent changes: reads `danger_zones()`, escapes to the nearest free point (walkability grid), stuck detection,
line-of-sight strafe after 1.5 s without damage, `last_hit_from` diagnostics, oxygen refill wait after surfacing.

## Changed expectations in existing tests (nothing deleted, no assertion weakened)

| Test | Change | Why |
|---|---|---|
| `test_phase4g_qa` | HP assertion 600 / 900 / 1200 -> 5400 / 6000 / 10200 | HP retune (GUARDIAN-BALANCE) |
| `test_phase4r_qa`, `test_phase4s_qa`, `tools/qa/capture_4r_shots.gd` | kill-loop caps 40 / 60 -> 400 / 500; altar start = wait 1.5 s, E, E (helper `_altar_rematch`) | HP; rematch confirmation |
| `test_camera_rmb_boss_qa` | burn-down cap 600 -> 4800 frames; Vespara stand spot home +4.2 m east instead of west | HP; west of the new home is the WestForest wall |
| `test_phase4e_qa` | new check: stalker stays out during the Kryolith encounter; then (Kryolith defeated, fixture) the 4E WARN / retreat checks as before | stand-down rule |
| `test_guardian_real_4v3_qa` | repeated-E check is now real E presses (was a direct claim call); altar needs a confirm; oxygen refill waits for the 25/s rate | B6; longer fights |

`player_controller._attack_feedback` rate limit now uses game time instead of the wall clock (it made
`test_weapon_4w1_qa` S6b depend on machine speed).

## Results (final code)

| Suite | Result |
|---|---|
| Main (`tests/run_tests.gd`) | 3551 / 0 (baseline 3488 + 63 new unit checks) |
| Weapon QA `test_weapon_4w1_qa` | 40 / 0 |
| Guardian combat QA | 308 / 0 |
| 4G / 4R / 4S / 4U / 4V QA | 24 / 22 / 13 / 27 / 29, 0 failed |
| Camera / RMB / boss QA | 42 / 0 |
| Audit 4V-II / 4V-III (healing, max-HP save/load, controls) | 26 / 0, 40 / 0 |
| Fresh progression 4V-III | 13 / 0 |
| 4E QA | 37 / 0 |
| Real-input fights (Standard, starter, x3) | all checks pass |
| Web QA (CI run 48365027739 on `14cf9a7`) | 9 / 10 groups green; `civilization-4o` 21 / 26 (see below) |
| Web QA 4O part A, local Web export of `14cf9a7` | 17 / 17 in 3 of 3 runs (Ancient Defender down, explorer 5 / 5 / 3 HP) |

## CI run 48365027739 (`14cf9a7`, dispatched once)

- build-and-headless: success. Web QA: 9 of 10 groups success.
- `web-qa (civilization-4o)`: `web_playthrough_4o.mjs` 21 / 26. First failure: "RMB lock + LMB fire: the Ancient
  Defender falls ... explorer alive" -> `{"locked":true,"hits":6,"dead":false,"died":true}` (the explorer went down
  after 6 hit bursts in ~50 s). The other four failures (Seed Vault plates, chest [E], portal return, [K] + reload
  persistence) follow from it: the run continues in the dungeon with a downed explorer.
- Investigation:
  - No file this branch changes touches the dungeon, the 4O enemies, weapons or the 4O fixture. The Guardian code that
    runs everywhere (wake, `encounter_near`, pause) cannot reach a room at y -200 (no Guardian arena overlaps the
    Sanctuary rooms in XZ; Guardian damage also has a 3 m vertical check).
  - The fight is wall-clock driven (Playwright polls every 250-400 ms; the game runs freely). In the 11 earlier
    green CI runs the explorer ended this fight at 3 or 5 HP of 5, i.e. one more hit loses it.
  - Local Web export (Godot 4.7.2 web templates), `QAJ_PART=A`: `14cf9a7` 3 / 3 runs pass (17, 17, 16 hit bursts;
    explorer 5, 5, 3 HP); baseline `655da0b` passes 2 / 2 (16-17 hit bursts; explorer 3, 5 HP).
  - Verdict: timing-sensitive test, not a regression from this branch. Not re-dispatched (same code; the brief allows
    one dispatch). The assertion was not changed. Needs a CI re-run by a human, or a later phase can give that fight
    a margin (it is not a Guardian test).

## Not tested here / limits

- Rendering: headless only; no screenshots were produced (none fabricated). Marker visibility at Low graphics is by
  construction (unshaded mesh, render priority 2), not by a captured image.
- Human feel, readability for a person, audio mix: NEEDS HUMAN REVIEW.
- Companion during a Guardian fight: not exercised by these tests.
- Death mid-attack: the no-dodge runs end with the explorer down mid-fight; the code path (explorer down -> RESETTING,
  attack and hazards cleared) is not separately asserted. The respawn flow itself is the existing one.
