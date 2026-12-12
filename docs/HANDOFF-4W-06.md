# HANDOFF 4W-06 · Final Integration & Owner Playtest Build (candidate, isolated)

Candidate branch `claude/starlit-4w06-final-integration` from `claude/starlit-4w05e-qa-integrity` @ `8e6f66d772081274379f44898a42f8f773ae9b73`
(re-verified on the remote). Not merged anywhere: `main` and `playtest` untouched, no PR, no deploy. The candidate stays isolated until the owner decides.

**Status: READY FOR OWNER PLAYTEST WITH CI RELIABILITY LIMITATIONS.** CI finished green after a failed-jobs-only rerun. The Windows package is available. Windows/GPU launch and the continuous Guardian-to-Capsule playthrough are pending in 4X.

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
Run **48958082875**, attempt 1, on **CI_TESTED_SHA `0599791188b1f34dbef4c4f7829de3e0638f31c3`** (no earlier run existed on this branch; dispatched once after the local validation above). Deploy skipped, as required.

| Job | Result |
|---|---|
| build-and-headless (full suite incl. the new suite, all guarded standalone QA, Web export) | success |
| windows-export (new job: export + PE verification + package + upload) | success |
| Web QA: alpha-4v, cave-camera-resources, core-gameplay-4r, engineering-4p, industry-living-planet, underground-companions, world-4t | success (7) |
| Web QA **commercial-4u** | **failure** |
| Web QA **boot-save-frontier** | **failure** |
| Web QA **civilization-4o** | **failure** |
| deploy | skipped |

**Attempt 1: 7 of 10 Web QA groups passed (3 failed). Attempt 2 (owner-approved re-run of the three failed jobs only, same SHA, no code change): all three passed. Run 48958082875 attempt 2 = success: build-and-headless, windows-export and all 10 Web QA groups green, deploy skipped.** The attempt-1 first failures below are kept because the same two groups also failed in 05D attempt 1 and passed on re-run: The failures did not recur on attempt 2. Slow runner performance is a hypothesis and the root cause remains unverified. First failures of attempt 1 (captured by the 4W-05E diagnostics), with what is established and what is hypothesis:
- `boot-save-frontier` (`save_qa_1b`): `step="Lumen pad prompt shows in tab B"` exceeded its 240 s wait at t+327 s. DIAG: both tabs `"fps":1`; tab B stood on the pad (2.25, 15.58) but its prompt read `[E] Deposit ore in cargo ...`, not `Set Lumen`. **Established:** the page ran at 1 fps; the guard reported exit 1 with the labelled step and snapshot (it did not hang). **Hypothesis:** at 1 fps the hover that selects the Lumen pad is not processed in time; nothing in the candidate touches that path.
- `commercial-4u` step 13: walk deadline (184 s, 79 steps, moved 0.74 m, 15 stalls), page `"fps":2`; steps 14, 15, 17, 18 reported `NOT RUN` (prerequisite), step 16 failed. **Established:** fps 2 at failure, nothing blocking input at the moment of the walk (`modal_owners` empty in the walk DIAG). **Hypothesis:** CPU starvation of the SwiftShader page.
- `civilization-4o`: first failure is the Ancient Defender fight (`explorer died`, `locked:false`, `hits:0`), then the dungeon steps cascaded and the new 55 min per-suite wall clock ended the script (exit 124). The same suite took about 27 min in the previous green runs. **Established:** wall-clock kill at 3300 s (exit 124); runner health line `load=5.31 5.00 4.94` on 4 cores. **Hypothesis:** the same slow runner made the real-time fight unwinnable for the input agent. No fps value was in this suite's diagnostic.
- These two groups (`boot-save-frontier`, `commercial-4u`) also failed on the first attempt of the 05D run (fps 1) and passed on re-run and in 05E; `civilization-4o` passed in both 05E runs on game code identical to the candidate's. Game code did not change between 05E and the candidate (only CI tooling, tests, docs); that is the evidence for "runner, not game", it is **not a proof**. The re-run was refused once by the permission classifier and then approved by the owner for exactly one run; no code was changed and no second dispatch was made to chase green. The packaged Windows artifact and the Web artifact belong to attempt 1 of the same run and SHA (unchanged by the re-run).

## 5. Owner playtest build
**Package (built by the `windows-export` job from the same commit, NOT hand-built):**
- Source SHA `0599791188b1f34dbef4c4f7829de3e0638f31c3` (`build-info.json` inside carries it; `branch` now reads the real ref instead of the hard-coded `playtest`).
- Artifact **`starlit-windows-playtest-0599791188b1f34dbef4c4f7829de3e0638f31c3`** ([download from GitHub Actions](https://github.com/uiu82465231-ui/bingoo/actions/runs/48958082875/artifacts/16610877218), artifact ID 16610877218, expires 2026-12-26 17:05 ICT). Contains `STARLiT-0599791-windows-x64.zip` (53,185,500 bytes, sha256 `693a9f2175a200a21cc7aa404d169f5cc0ca93089c049e7d80137586b0dd1572`) + `SHA256SUMS.txt`. The zip holds `STARLiT.exe`, `README.txt` (launch instructions), `build-info.json` and `OWNER-PLAYTEST-CHECKLIST-4X.md`. The exe is 126,099,928 bytes, a single file with the data pack embedded.
- Web build of the same commit: artifact `web-build-0599791188b1f34dbef4c4f7829de3e0638f31c3` (the one the Web QA groups ran on; not deployed).
- Launch: unzip, double-click `STARLiT.exe` (SmartScreen: More info -> Run anyway, the exe is unsigned). Saves in `%APPDATA%\Godot\app_userdata\STARLiT\`; Esc -> Diagnostics gives the reviewed feedback block.
- Checks performed **[M]**: `package_playtest.sh` verified the PE header (`MZ`), size > 50 MB and that `build_info.json` carries the SHA; a local export of the previous commit showed `PE32+ executable (GUI) x86-64`, no export warnings, and the same data pack (`--export-pack`) booted headless on Linux with no errors. The artifact itself could **not** be downloaded in this session (the sandbox proxy blocks the artifact storage host), so its content was checked only through the CI log lines above.
- **Pending [P]:** the exe has never been started on Windows or a real GPU (no Windows host, no wine here); the checklist item 10 asks the owner to do that first. Other platforms were not exported. The playtest checklist used is `docs/OWNER-PLAYTEST-CHECKLIST-4X.md`, copied from commit 7412e8d and changed only at the lines marked **(4W-06)** (mod_mining ore speed, keyboard focus behaviour, AETHRON under modals, the Windows start check, status / build header).

## Blockers / decisions for the owner
1. CI reliability: `boot-save-frontier`, `commercial-4u` and `civilization-4o` failed on attempt 1 and passed on attempt 2. The first two reported 1–2 fps. `civilization-4o` exceeded its wall-clock budget and its diagnostic did not record fps. Keep the original failures as release evidence. The owner will decide whether this evidence is sufficient for a public release.
2. Release path (130-commit fast-forward of `playtest`, which also deploys the Web build) is not decided and was not touched.

## Not in this phase
Gameplay tuning, commercial art, Tripo. Pending owner: balance, real-GPU / Windows execution, the playtest itself, how and when to release the candidate.
