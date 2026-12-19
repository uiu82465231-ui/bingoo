# STARLiT 4Y — Pre-Art Lock, Continuous E2E Proof & Art Manifest — handoff

Branch `claude/starlit-4y-pre-art-lock`, cut from the 4X-fix head `4725de9` (`main`, `playtest`, the original build and every save are untouched; no merge, PR or deploy).

## 1. Issue M — one modal pause policy for creatures
- **Rule:** any blocking modal ([I] [O] [H] [J], dialogue, civ window, Beacon panel; plus the Esc menu and Star Map, which are true pauses) freezes
  every creature exactly like it already froze the Guardians, AETHRON and 4O enemies: position, state, timers and attacks hold, no delta is spent.
- **Where:** `scripts/world/modal_freeze.gd` (`ModalFreeze.frozen(node)` / `frozen_host(host)` = `ForestLanding.combat_paused()`), used by
  `frontier_controller.tick` (wildlife clock + `_tick_chunk_wildlife`), `cave_controller.tick`, `underground_controller.tick`, `underwater_zone`,
  `wetland_ecology`, `prototype_enemy` (1B enemy, Brood Mother bugs), `crystal_guardian`, `enemy_4o` (as well as its own `paused`), and the
  companion follower (`CompanionController._actor_tick`). Scenes without `combat_paused` (the 1A greybox) never freeze.
- **Clean resume:** the wildlife clock (`_elapsed`) does not advance while frozen, so patrol/flock targets do not jump; flee/cool timers (floats in
  chunk records, never saved) hold; nothing saved changes (planet `world_ms` and every saved timer stay whole milliseconds).
- **Tests:** `tests/qa/test_modal_creatures_4y_qa.gd` (53 checks): six modal sources x (positions, states, flee/cool timers and clock identical for
  90 frames; resume steps < 0.2 m/frame), 1B enemy windup/lunge frozen and no damage under [I], save under a modal -> reload (no stale owner, clean
  wildlife, whole-ms), helper edge cases. Negative control: with the helper disabled 12 of the freeze checks fail.
- **Behaviour change vs 4W-04/05D (flagged on purpose):** the policy "field enemies and wildlife keep running under ordinary modals" is gone. No existing
  assertion encoded the old behaviour (full regression unchanged except the new suites); `docs/HANDOFF-4W-05D.md` line 13 describes the old policy and is now historical.

## 2. Layered Esc
- Order (unchanged, now documented and tested): dialogue (trade -> talk -> closed) > Beacon panel > civ window > [I]/[O]/[H] panels > Build Mode / Star Map;
  with **zero** modals open Esc opens the Pause Menu.
- **New:** inside the Pause Menu one Esc goes back one layer: overwrite confirmation > sub-screen (Settings, Controls, Guardian Arsenal, Sandbox, Save, New Game,
  Story, Credits, Diagnostics) > main menu > closed (`MainMenuOverlay.escape_layer()`, called from `ForestLanding._handle_input`). Before 4Y one Esc closed
  the whole menu from any sub-screen.
- **Focus:** after each close focus either returns to the next modal (`sync_ui_focus`) or is released; no owner is left behind.
- **Tests:** `tests/qa/test_esc_layers_4y_qa.gd` (114 checks, real Esc key events): zero-modal toggle, nine sub-screens x (in, back, close, focus), overwrite
  confirm layer, Beacon + dialogue + [I] stack, menu over [I], dialogue trade/talk, Star Map, Build Mode, keyboard-only play afterwards, no leftover owner.
- Existing `test_keyboard_camera_4w05d_qa` (63) and `test_modal_policy_4w05d_qa` (83) still pass unchanged.

## 3. Emberling pod old-save relocation
- `ForestLanding._repair_unsafe_pod` now also repairs the Emberling's stasis pod (`state.p2` `incident.position`) through the same rules as Lumen's
  (`PodPlacement`, `_pod_spot`, `REPAIR_MARGIN_M`, 1.0 m clearance from live thorns, solid ground, the pod's own elevation, unobstructed lane); only the
  position moves (`Phase2AState.relocate_ember_pod`); burned patches and other planets are left alone; the marker follows; a second load is stable.
- Counter `ember_pods_repaired` (tests). `tests/qa/test_ember_pod_4y_qa.gd` (39 checks, synthetic old save written through SaveService).
- The refactor of the Lumen repair into `_relocated_pod_spot` keeps its behaviour (`test_pod_placement_4x_qa`, 45/45, unchanged).

## 4. Continuous E2E
`tests/integration/test_e2e_planet1_loop.gd` (108 checks, in the main runner): ONE `GameState1B`, Standard New Game -> Opening Sequence (live, completes by
itself) -> Lumen follow/field death/Beacon/pod/recovery/work -> real ore mining, deposit, trip, crafting -> Emberling egg/incubator/hatch/follow -> Vespara,
Kryolith (2/3), optional AETHRON (still 2/3, Capsule locked), Neravoss (3/3, three Cores) -> Guardian weapon, armour and module -> Rematches for Capsule materials
-> 3-chamber Capsule (15 s, exact cost, +120 kW / +500 kJ) -> atomic SaveV3 write -> `reset_new_game()` (proven empty) -> reload in place -> reload into a fresh
state: the whole SaveV3 snapshot (every block) and the observable fingerprint are identical, and the replaced state is freed (weakref).
Labelled fixtures: chitin plates / fibre / egg shards / base materials as drops; the Guardian defeat is recorded the way `GuardianBoss` does it (fights are covered by
the scene QA). **Gap found in 4Y (fixed afterwards, see `docs/HANDOFF-4Y-CAPSULE-CHARGE.md`):** `SpaceshipState.energy_stored_kj` (the live charge inside the +500 kJ reserve) was not saved; capacity and +120 kW were exact,
the charge restarts at 0 and refills (nothing consumes it yet). Not changed in 4Y (save-format change); decide before a consumer exists.

## 5. Art manifest and wave plan
`docs/art_slots_manifest.json` (131 slots) and `docs/ART-WAVE-PLAN.md`, generated by `tools/art/make_art_manifest_4y.py` (`--check` in CI); read-only on slots and art.
Wave 1 = 24, Wave 2 = 55, Wave 3 = 52. Findings: only 71/131 slots have a consumer that already calls `AssetLibrary4V`; 16 subjects named in the brief (ground, ores,
thorns, stasis pod, Brood Mother, Emberling, incubator, camp, lanterns, AETHRON, rover, drone, NPCs, dungeons, weather ...) have no slot; `env.cave.*` and `vfx.*` are described
as strips but laid out 1x1. `tests/unit/test_art_manifest_4y.gd` (16 checks).

## 6. Verification (local)
Full headless regression: **86 suites, 4749 passed, 0 failed, 0 engine errors/warnings** (4X-fix head: 84 suites / 4625). Focused QA (23 scripts incl. the 3 new ones, modal policy, keyboard, core integrity, runtime coverage, wildlife/cave, 4K/4L-II/4N/4O/4U/4E, pod/occlusion/work 4X, aftermath, companion unload, survival, combat balance, explorer field, camera/boss) all green.
Known benign: the three standalone 4Y QA scripts can print an engine exit-time `ObjectDB ... leaked` line for one cached SFX stream (timing dependent; `qa_guard` does not treat it as a failure, other suites show the same).

## 7. CI
New guarded steps: three 4Y QA scripts and the manifest `--check`. See the final report for the run id and artifact.

## 8. Web QA assertions changed by the layered Esc (flagged)
The layered Esc (section 2) means one [Esc] on a menu sub-screen (Settings, Guardians, Sandbox...) returns to the main menu instead of closing everything.
`tests/web/web_playthrough_4q.mjs`, `4r.mjs` and `4s.mjs` pressed [Esc] once after using Settings/sub-screens and expected `menu_open === false`; they now press [Esc]
until the menu is closed (max 4). The assertion text and the expected end state are unchanged. `4u`/`4v`/`4t` already used multi-press close loops.
Headless tests: no assertion changed. Web run on the first 4Y CI run (`a0cb050`): `core-gameplay-4r` and `engineering-4p` failed for exactly this reason (fixed above, not re-run yet);
`commercial-4u` (step 13, fps 2 on the runner, the beacon panel was open when the walk started) and `industry-living-planet` (Research tab click, runner load > 4) showed
slow-runner symptoms and are unconfirmed; they need a re-run to tell a flake from a real defect.
