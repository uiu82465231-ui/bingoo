# STARLiT — Phase 4W-01A Progress

Branch `claude/starlit-phase-4w-weapon-foundation`, created from `claude/starlit-gameplay-quality-audit` @ `95243c2`
(the CI-verified line: `212b4ca` run 48276288663, main 3449 / 0, audit QA 40 / 0). Not merged, not deployed, no force-push.

## Checkpoints (commits)

| Commit | Content |
|---|---|
| `d449648` | A0 / A6a: measurement tool and baseline (pre-fix) data |
| `088bf8f` | A2–A5: damage pipeline, per-weapon cooldown, shotgun pellets, Guardian weapon effects, tests, CI step |
| `b882ab0` | Arc nearest-first LOS, perf / compare tools, after data, audio test race fix, `.uid` files |
| `655da0b` | docs, final perf, results (CI-tested SHA) |
| (next) | CI result recorded in this file (docs only) |

## A0–A7 status

| Step | Status |
|---|---|
| A0 branch / baseline | done (baseline worktree at `95243c2`, measured before changing code) |
| A1 registry audit | done (WEAPON-SYSTEM §1) |
| A2 damage pipeline | done; raw 10 / 30 / 50 tested; rounding documented; no damage to defeated targets |
| A3 cooldown | done; 30 / 60 / 120 Hz measured; swap / target / menu / focus / reload / frame-spike bypasses tested |
| A4 shotgun | done; per pellet, summed per target; 9 cases (S1–S9) |
| A5 Venom / Crystal / Tidal | done |
| Feedback | done (rate-limited); cooldown HUD ring not drawn (API only) |
| A6 measurement | done; before / after JSON + CSV |
| A7 Guardian real fights | done: starter × 3, shotgun × 2, Venom, Lance, Arc; rematches; rewards. One real-input claim walk UNVERIFIED (Kryolith + Venom) |
| Save safety | done (QA R1–R8) |
| Performance | CPU / headless only (below) |
| Docs | WEAPON-SYSTEM, WEAPON-BALANCE, TESTING, PROGRESS, HANDOFF |

## Results

| Suite | Result |
|---|---|
| Main headless suite (`tests/run_tests.gd`, includes new unit `test_weapon_combat_4w1` 37 checks) | **3488 passed / 0 failed** (`212b4ca` CI: 3449 / 0; +37 new unit checks, +2 dash checks) |
| Phase 4W-01A weapon QA (`test_weapon_4w1_qa.gd`) | 40 / 0 |
| 4V3 audit QA | 40 / 0 |
| 4G QA / 4R QA / 4S QA | 24 / 0, 22 / 0, 13 / 0 |
| 4K underground QA (AETHRON) | 235 / 0 |
| Camera / RMB / 3-boss QA | 42 / 0 |
| 4U QA | 27 / 0 |
| `test_dash_controller` (changed fire-limiter checks, see TESTING §2) | 17 / 0 |
| Guardian real-input fights | 8 weapon / Guardian combinations won, with rematches (WEAPON-BALANCE §A7) |
| Web QA | run by the feature CI dispatch (below); not run locally (no export templates in this container) |

One flaky test found and fixed in the harness only: `test_audio_4v` "an engaged Guardian switches to Guardian Combat" failed
1 in 8 runs on untouched `95243c2` as well (TESTING §2). 10 / 10 after the fix, and the full suite above includes it.

### Feature CI

Dispatched once: **run 48305781349** (`workflow_dispatch` on `claude/starlit-phase-4w-weapon-foundation`), tested SHA
**`655da0bc9306977bc7544d4e2ea337869b2438f5`**, conclusion **success**.

- build-and-headless: success. Main headless suite **3488 / 0**; Phase 4W-01A weapon QA **40 / 0**; 4V-II audit QA 26 / 0, 31 / 0 and 40 / 0; every other phase QA step green.
- Web QA: all 10 groups success (boot-save-frontier, cave-camera-resources, core-gameplay-4r, world-4t, underground-companions,
  industry-living-planet, engineering-4p, civilization-4o, commercial-4u, alpha-4v) on the single Web export of that SHA.
- deploy: **skipped** (gated to `playtest`; nothing deployed).

The commit that adds this paragraph changes docs only and was not re-dispatched.

## Performance (CPU / headless only, dummy renderer; no GPU or RTX 3050 claim)

Measured with `tools/qa/perf_weapons_4w1.gd`, `--fixed-fps 60`, before and after run back to back on the same container.
Six-enemy packs per weapon, 600 frames each; a Guardian fight with the rifle and with Venom; 10 reload cycles.

| Metric | Before (95243c2) | After |
|---|---:|---:|
| arc_blaster_pack6 physics ms mean / p95 | 7.67 / 9.27 | 9.26 / 15.18 |
| plasma_blade_pack6 physics ms mean / p95 | 5.57 / 6.05 | 9.51 / 15.18 |
| plasma_shotgun_pack6 physics ms mean / p95 | 6.66 / 7.36 | 6.47 / 8.55 |
| rifle_guardian physics ms mean / p95 | 18.04 / 85.22 | 19.11 / 61.58 |
| venom_guardian physics ms mean / p95 | 6.49 / 7.98 | 5.52 / 6.15 |
| fire_at median µs, Pulse Rifle | 120 | 190 |
| fire_at median µs, Plasma Shotgun | 499 | 588 |
| fire_at median µs, Plasma Blade | 259 | 456 |
| fire_at median µs, Arc Blaster | 504 | 626 |
| fire_at median µs, Venom | 472 | 458 |
| start: nodes / objects / orphans / static MB | 2894 / 7458 / 0 / 207.4 | 2894 / 7459 / 0 / 207.6 |
| after combat: nodes / objects / orphans / static MB | 2905 / 7498 / 0 / 245.5 | 2905 / 7502 / 0 / 247.6 |
| 10 reloads: objects first → last, orphans | 7555 → 7568, 0 | 7559 → 7572, 0 |

Reading: the physics-ms means are noisy on this shared container (the same scenario moved by ±50 % between earlier runs in
both directions), so they show no reliable trend. `fire_at` costs 70–200 µs more per trigger, because of the line-of-sight ray
per melee / chain target and the per-target delivery. At most one trigger fires per ≥ 208 ms, so the extra cost is about 1 % of a 16.7 ms frame,
and only on the frames that fire. No orphans; reload drift +13 objects over 10 reloads, identical before and after. CPU / headless only: nothing here
says anything about GPU cost or the RTX 3050.
