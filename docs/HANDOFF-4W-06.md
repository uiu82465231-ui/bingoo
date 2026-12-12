# HANDOFF 4W-06 · Final Integration & Owner Playtest Build (candidate, isolated)

Candidate branch `claude/starlit-4w06-final-integration` from `claude/starlit-4w05e-qa-integrity` @ `8e6f66d772081274379f44898a42f8f773ae9b73`
(re-verified on the remote). Not merged anywhere: `main` and `playtest` untouched, no PR, no deploy. The candidate stays isolated until the owner decides.

Legend: **[M]** measured in the running game / process · **[F]** fixture-provisioned (state set through the shipped API, labelled in the test) · **[X]** no end-to-end evidence · **[P]** pending owner / hardware.

## 1. Source verification
- `d8ee41a..8e6f66d` = `docs/HANDOFF-4W-05E.md` only (docs-only). Ancestry confirmed for `ada2db3` (05C base), `5772a52`, `ea397dd` (05D CI-tested), `99ee23d` (05D handoff), `d8ee41a` (05E CI-tested, accepted run 48949084940 attempt 1, 10/10 Web QA, deploy skipped).
- **Divergence check:** `origin/playtest` = `ee9aadab…`, `origin/main` = `67c1347a…`. Both are ancestors of the candidate: `playtest..candidate` = 130 commits, `candidate..playtest` = 0, `candidate..main` = 0. Nothing on playtest or main is missing from the candidate; a release would be a pure fast-forward of 130 commits (an owner decision: it also publishes the Web build, because pushing playtest deploys).
- Work done in isolated worktrees (`/home/user/bingoo-06`, scratch export copy `-06x`).

## 2. Critical gameplay path (existing QA on the candidate code, all through `tools/qa/qa_guard.sh`: exit 0, completion marker, no engine error)
| Segment | Evidence | Kind |
|---|---|---|
| Fresh save, opening, starter state | `test_fresh_progression_4v3_qa` 13, `test_progression_4w03b_qa` 51 | **[M]** scene |
| Crafting, harvest, survival, death / recovery | `test_phase4j_qa` 25, `test_survival_recovery_4w04_qa` 103, ore mining x mod_mining 20 (real [E]) | **[M]**; some materials granted **[F]** |
| Surface / cave / underground transitions | `test_phase4k_qa` 235 (cave L-1..L-5, vertical travel, no free heals), `test_frontier_wildlife_cave_qa` 21, runtime coverage 105 (seams, ramps, walls) | **[M]** |
| Underwater | `test_aquatic_4u` + weapon / O2 suites inside the full run; Neravoss real fight below | **[M]** |
| Three planetary Guardians, real input | `test_guardian_real_4v3_qa` Vespara first fight 37.2 s (deaths 0), Kryolith 66.8 s, Neravoss 97.2 s, then rematches 37.2 / 73.2 / 94.6 s: WASD / dash / RMB lock / LMB / E only, no HP or boss edits; starter loadout; broth grant between fights is a labelled **[F]** | **[M]** |
| Core claim + attunement | same suites: E claims the Core (`brood_core`, `crystal_core`, `abyssal_core`), 4 repeated E change nothing, second claim refused, Core count stays 1; K then L keeps defeat + claim + exactly one Core; item total unchanged (16) | **[M]** |
| Guardian Energy Capsule | `test_phase4r_qa` 22: assembly started, activated, 3D Tri-Chamber node present, exact +120 kW. **The three Guardians' materials are granted by the test [F]**; capsule activation after a real play-through is **[X]** (not run as one continuous session) | **[F]/[X]** |
| Save / reload | K / L inside the Guardian suites; death at 1 HP after victory (aftermath 21); reload soak below | **[M]** |
| AETHRON stays optional | modal policy 83 (tracker has exactly 3 ids, unchanged by AETHRON defeat and reload), aftermath (counter 2 of 3), AETHRON fight tool earlier (4.2 s, 0 damage) | **[M]** |
- **[X] No single continuous run** (new game -> three Guardians -> Capsule -> reload) exists; the path is stitched from the segments above. The owner playtest is the first full-length run.

## 3. Save compatibility, load order, rewards, unload, soaks
- New suite `tests/integration/test_save_candidate_4w06.gd` (registered in `run_tests.gd`, 60 checks): every shipped fixture (SaveV1, V2, V3; 19 files) loads through `SaveService`, the corrupt and unsupported ones are still rejected, a snapshot of every loaded fixture loads again with Cores, attunement and first-clear flags equal; a claimed Guardian reward / first-clear loot is not granted again after save + reload. **[F]** (fixtures were written by earlier builds).
- Guardian-before-Industry load order: `GameState1B.load_dict` reads `guardians_4r` before `industry_4m` (4W-02B); covered by `test_industry_effects_4w02b` inside the full run.
- Companion target removal during unload: `tests/qa/test_companion_unload_4w06_qa.gd` (7 checks): a detached engaged target is not valid and is dropped. Fails on the pre-05E code (3 failed), passes now; guard-clean (no engine error).
- Candidate-code soaks **[M]**: `test_reload_soak_4o` **100 loads** (0 old states alive, 0 orphans, nodes 2921 / objects 7542 / resources 1332 / static 213.3 MB identical at 10, 50 and 100 loads; quest, NPC, trade and raid still work after 100); `memory_loop_4o` **10 loops** (growth 0, MEMORY LOOP PASS); `memory_audit_4v` **300 loads** (nodes 2939 flat, orphans 0, old states alive 0, static RAM -0.01 / +0.04 / +0.04 MB per 100 loads; objects +100 per 100 is the audit's own WeakRef per load).
- Full headless regression on the candidate: `RUNNER COMPLETE suites=83`, **PASSED 4609 FAILED 0**, exit 0, `QA_GUARD OK` (4549 earlier + 60 new).

## 4. CI on the candidate
FILLED AFTER THE RUN (see bottom).

## 5. Owner playtest build
FILLED AFTER THE RUN (see bottom).

## Not in this phase
Gameplay tuning, commercial art, Tripo. Pending owner: balance, real-GPU / Windows execution, the playtest itself, how and when to release the candidate.
