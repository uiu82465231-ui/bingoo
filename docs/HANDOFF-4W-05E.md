# HANDOFF 4W-05E · QA Integrity & Gameplay Bug Closure

Branch `claude/starlit-4w05e-qa-integrity` from `claude/starlit-4w05d-gameplay-polish` @ `99ee23dbf065266fea70e5b2e530d9c074ea909d`
(remote HEAD re-verified; `ea397ddd430d768f0fc8eb03328a7c09257848d4..99ee23d` = `docs/HANDOFF-4W-05D.md` only; accepted CI 48929859106 attempt 2, Web QA 10/10, deploy skipped).
Preparation backlog read through `git show 7412e8d:docs/parallel/GAMEPLAY-CLOSURE-REGISTER-4W05D.md` (section 2). `main` / `playtest` untouched, no merge, no deploy, no PR.
The "Astra D1 review" and its review criteria were not available in this session; the gaps below come from the 7412e8d backlog and from the evidence gathered here.

Legend: **[M]** measured in the running scene / process · **[C]** negative control (controlled failure that must exit nonzero) · **[P]** pending owner / human.

## E1 QA integrity
Reproduced **[M]** on the 05D code (plain `godot -s`, how CI ran standalone QA): a script that dies with a runtime script error in one section but still prints `RESULT 3/0` exits **0**; a script that quits before any marker exits **0**; a marker with zero checks exits **0**; a marker reporting a failure with `quit(0)` exits **0**. In `tests/run_tests.gd` a script error before the suite loop aborted `_run` and left the SceneTree idle (no exit code at all), and an error raised between / after suites was never counted.

Fixes (smallest shared paths):
- `tests/run_tests.gd`: the logger is installed in `_initialize` (not in the deferred `_run`); errors outside any suite window (before the loop, between suites, after the last one) fail the run; a suite that makes zero `check()` calls fails; a 20 s watchdog ends a runner whose `_run` never reached the loop (exit 1 + the logged errors); prints `RUNNER COMPLETE suites=N`.
- `tools/qa/qa_guard.sh`: wraps every standalone QA / soak step and `run_tests.gd` in CI. Passes only if exit 0, no `SCRIPT ERROR` / `Parse Error` / `Failed to load script` / `ERROR:` line, at least one completion marker (`PASSED n FAILED m`, `n passed, m failed`, `MEMORY LOOP PASS`), no failing marker, and a positive check total. No fixed count is required (variable-count suites unchanged).
- CI (`deploy-playtest.yml`): all 31 standalone QA steps go through the guard; a self-test step runs the controls first; the four new 05D/05E QA suites were added.

Negative controls **[C]** (`tools/qa/qa_guard_selftest.sh`, `tools/qa/runner_controls_selftest.sh`, controls under `tests/support/qa_controls/` and `tests/support/runner_controls/`): complete suite -> exit 0; mid-script runtime error, early exit without marker, zero checks, failed marker with exit 0, parse error, failed assert, missing method, null call, zero-check suite, late error after the suite, error before the loop (`STARLIT_RUNNER_CONTROL=preloop_error`) and error before any logger exists (`preinstall_error`, `_init`, seen through the guard) -> all exit nonzero.

Strict-guard side effect **[M]**: the `ERROR:` rule immediately flagged a pre-existing engine error in the D2 scene QA (a companion `engaged` target detached from the tree after its zone unloaded, `companion_controller.gd` `_valid_enemy` -> `get_global_transform` on a node outside the tree, every frame). Fixed (`_valid_enemy` rejects nodes outside the tree); the D2 QA is now guard-clean. The only change to companion code.

## E2 Web QA reliability
- Attempt-1 evidence (run 48929859106, jobs 150499579922 / 150499579956): `commercial-4u` steps 3-8 each took 1-3 min (step 8 alone 3 min) and the first-failure DIAG shows `"fps":1`; `boot-save-frontier`: `web_boot` "no console errors" took 40 s, then `save_qa_1b.mjs:56` hit the default 240 s `waitForFunction`. Attempt 2 of the same SHA passed both. Slow runner is the best-supported explanation (CPU starvation on shared runner), **not proven**; no gameplay or harness defect was found in either script's path.
- `save_qa_1b.mjs`: unlabeled raw `TimeoutError` after 240 s and an unbounded `browser.close()` replaced by `tests/web/qa_guard.mjs` (labelled step, bounded waits with the same 240 s limits, 25 min script watchdog, snapshot of position / prompt / toast / fps for every tab, bounded close, `ok` lines). Assertions unchanged. Alpha-4V step 8 distance/readiness checks and `interact_diag` untouched (`web_playthrough_4v.mjs` not modified). `web_playthrough_4u.mjs` already had per-walk deadlines, a 50 min watchdog and `NOT RUN` dependent-step reporting (05C); unchanged.
- CI: every suite runs under `timeout --kill-after=30 3300`; `tools/qa/web_suite_check.sh` turns node exit codes 1, 2 (crash), 124 / 137 (timeout), exit 0 without a passing line, or a `FAIL` / `NOT RUN` line into a failed job, prints runner health (nproc, load, free memory) and a slow-runner hint when the diagnostic reports fps < 5. `set +e` around the pipeline keeps `bash -e` from skipping the diagnostic.
- Controls **[C]** (`tests/web/controls/ctl_guard.mjs`, `tools/qa/web_guard_selftest.sh`, also a CI step in every Web job): stuck bounded wait -> exit 1 in 2 s with step label + DIAG; unbounded await -> watchdog exit 1 in 2 s; thrown assertion -> exit 1; good run -> exit 0; verdict script: exit 0 + ok lines passes; exit 1, 2, 124, 137, silent exit 0, FAIL line all fail. Simulated CI loop with a node exit 2 fails the job.
- Not audited: the other ~34 Web scripts keep their own watchdog-less waits; the CI per-suite `timeout` bounds them all. Script-level labelled diagnostics exist only for `save_qa_1b` and `4u` / `4v`.
- **Not run locally:** the exported Web build is not available in this session, so the edited `save_qa_1b.mjs` was syntax-checked and exercised through the controls only; its real run happens in CI.

## E3 Gameplay issues
- **mod_mining on OreNode [M]** (`tests/qa/test_ore_mining_4w05e_qa.gd`, real [E]): before the fix the swing was 250 / 510 ms and 30 frames with and without the module (3 failed checks). `ForestLanding.start_mining` now divides the strike / swing by `guardian4r.mining_speed_mult()` (module +30 %, Resonance Mining Module +50 %), floors 100 ms / strike + 60 ms. After: 192 / 392 ms, 23 frames vs 30, ratio x1.300. Interrupt before the strike by real WASD: no ore, no charge consumed, nothing granted late; completed swings: exactly +1 ore and 1 charge each (also with the module), removal restores 510 ms. 20 checks.
- **AETHRON summons under a modal [M]** (`test_modal_policy_4w05d_qa`, section D1.6, 83 checks): the defense drones are passive `WildlifeBody` (no chase / bite code; `combat_hostile` only marks Venom eligibility). With a drone touching the explorer and [I] open for 4 s, HP unchanged and the drone did not move; none after closing either. No defect, no change. (The 05D remark that drones "keep running" referred to the flag, not to behaviour.)
- **Death at 1 HP after a Guardian victory [M]** (`tests/qa/test_guardian_aftermath_4w05e_qa.gd`, 21 checks): lethal `Player.take_hit` at 1 HP after Kryolith defeated + claimed: defeat, claim, unique Core (progression slots, once), attunement, first-clear flag unchanged; every item conserved across bag + locker + Recovery Beacon; Rematch still available; second claim refused; beacon recovery and save/reload keep everything. Death with Vespara defeated but unclaimed: the reward stays claimable exactly once after respawn (Core added once), reload keeps it, counter reads 2 of 3 and excludes AETHRON. No functional bug, balance untouched.
- Design note kept **[P]**: a 1 HP explorer next to a territorial CrystalGuardian can still be killed right after the fight.

## E4 Final QA (code at CI_TESTED_SHA)
Local **[M]** (Godot 4.7.2, all through `tools/qa/qa_guard.sh`; Godot code unchanged since the last full run):
- Import: 0 SCRIPT ERROR. Full `tests/run_tests.gd` (run on the final code): `RUNNER COMPLETE suites=82`, **PASSED 4549 FAILED 0**, exit 0, `QA_GUARD OK` (so no suite ran zero checks, no out-of-window script error). The same result was obtained once before the companion fix.
- Focused scene QA, completion marker + exit 0 + no engine error: runtime coverage 105, modal policy 83, keyboard 63, ore mining 20, Guardian aftermath 21, core integrity 4W-05A 108, phase 4K 235, camera/RMB/boss 42.
- Soak **[M]**: `test_reload_soak_4o` 100 loads: 0 old states alive, 0 orphans, nodes/objects/resources/static memory flat from load 10 to 100 (20/0). `memory_loop_4o` 10 loops: growth nodes/orphans/objects/resources +0, static +0.0 MB, `MEMORY LOOP PASS`. `memory_audit_4v` **300 loads** (4U fixture): old_states_alive 0, orphans 0, nodes 2939 flat, static RAM +0.04 MB per 100 loads, audio players 8 flat; objects +100 per 100 loads is the audit's own one WeakRef per load. Measured on the 05E code before the companion `_valid_enemy` fix (unrelated to state / save paths).
- Controls: `qa_guard_selftest.sh`, `runner_controls_selftest.sh`, `web_guard_selftest.sh` all OK (listed under E1 / E2).

CI (dispatch on the feature branch, deploy skipped in every run):
| Run | Tested SHA | Result |
|---|---|---|
| 48943739274 | 420db71d067540a88ce41761e53b96f0f8dc2771 | headless OK; Web 8/10. **First failure:** `core-gameplay-4r` and `engineering-4p` failed my new `web_suite_check.sh` ("no passing check was printed") although both suites reported PASSED 11/0 and PASSED 18/0: they print their `ok` lines indented and the check anchored on column 0. Defect of the new 05E CI tooling, not of the game. Fixed (indent tolerant, 2 selftest cases; re-verified against the logs of both failed jobs and of all ten jobs of run 48929859106: 0 FAIL lines). |
| **48949084940** | **d8ee41aad6a2f21b42b91f41bcef979f669c6eb1** | **attempt 1: success. build-and-headless + all 10 Web QA groups green, deploy skipped.** |

The second dispatch was on a changed SHA (a fix to the new tooling), not an unchanged rerun for a green result.

**CI_TESTED_SHA = d8ee41aad6a2f21b42b91f41bcef979f669c6eb1** (run 48949084940, attempt 1). `HANDOFF_SHA` = the commit that adds this block; it differs from the tested SHA by this file only (`git diff --name-only d8ee41a..HEAD` = `docs/HANDOFF-4W-05E.md`). Code at CI_TESTED_SHA equals the code of the local full run, plus only CI tooling (`tools/qa`, workflow) after the companion fix.

Limitations: the edited `save_qa_1b.mjs` ran for real only in CI (green); the 05D soak numbers were taken on the code before the last two commits (companion guard, CI tooling), none of which touches saves; Web scripts other than `save_qa_1b` / 4u / 4v still have no script-level labelled diagnostic (the CI timeout and verdict cover them).

## Pending owner / human **[P]**
Balance (HP, morale effects, Crystal Warden / industry rounding, altar repeat-E timing, AETHRON retune, underwater Tidal vs Pulse 169-174 %), real-GPU visual review of camera occlusion, owner playtest (`docs/parallel/OWNER-PLAYTEST-CHECKLIST-4X.md`), field enemies / wildlife running under ordinary modals (Issue M), Esc closing the whole menu instead of one sub-screen.
