# STARLiT — Phase 4W-01A: Testing

Engine: Godot 4.7.2-stable, headless, CPU only. Saves go to isolated test directories (`user://` test paths set by each
suite); no real player save is touched.

## 1. New tests

### `tests/unit/test_weapon_combat_4w1.gd` (in `tests/run_tests.gd`, 37 checks)

- Effective interval for all seven weapons, with `fire_rate_mult` (Venom 218.2 ms, Tidal 208.7 ms), 0 / negative / missing data → safe defaults, floor 0.10 s.
- `CooldownTimer` held fire at 30 / 60 / 120 Hz: mean gap equals the interval; the minimum gap is never below interval − one tick;
  no banking after idle time; `trigger(interval)` per weapon; `fraction_left()`.
- Exploits: weapon swap, target swap, many calls in one frame, a long frame spike (the carry is capped at 1/30 s).
- `guardian_hit` for raw 10 / 30 / 50 (tier scale, weak point, armour, armour penetration, scanned, floor 1).
- `creature_units` carry: 100 × 0.53 units deals exactly 53; the carry is always in [0, 1).
- Effects follow the firing weapon only (`weapon_effects_for`); underwater bonus applied once; shotgun per-pellet semantics.

### `tests/qa/test_weapon_4w1_qa.gd` (CI step "Phase 4W-01A weapon QA", 40 checks, real scene, real `fire_at`)

| Group | Checks |
|---|---|
| I1–I8 cooldown / input | per-weapon intervals while held (mean within half a tick); Venom ×1.10; swap does not reset; rapid swaps fire nothing extra; target switching inside 460 ms fires once; modal open → 0 shots, closed → no queued burst; focus loss stops the held trigger; 5 calls in one frame fire at most once |
| S1–S9 shotgun / patterns | pellet sum per target at 1.5 / 4 / 7.4 m; `pellets_hit` recorded; Guardian popup "×N"; one `apply_shot` per enemy per trigger (S7); Blade and Arc cannot hit through a wall ("BLOCKED", S6b–d); "OUT OF RANGE"; locked rifle tracks a 2 m/s target (S8); no hits on dead targets |
| E1–E8 Guardian effects | Venom hit 47.5 and DoT applied; one application = 6 ticks × 4 = 24; refresh never stacks; rifle with Venom selected = 30 and no DoT; DoT cleared at defeat / reset, no reward from leftover ticks; Lance weak point; Tidal underwater once; Neravoss surfaced still ignores hits |
| R1–R8 save / reload | save with Venom equipped, no transient field (`w4_dmg_carry`, DoT, cooldown) in the save; claim then save; load restores weapons / attunement; no Venom carried into the loaded world; cooldown clear after load (a load is a full world reset) |

## 2. Changed existing assertions (and why)

The brief says old hardcoded expectations may change only with the exact reason recorded. Each change is also commented in the file.

| File | Old | New | Reason |
|---|---|---|---|
| `tests/unit/test_dash_controller.gd` | holding fire 1 s = 4 shots; every gap ≥ 0.24 s | 5 shots in the first second; min gap ≥ 0.24 − one tick; mean over 10 s = 0.24 s (±3 ms); no window holds more shots than `floor((span + tick) / 0.24)` | The old numbers pinned the tick-rounding error (every 240 ms interval became 250 ms = 15 ticks), not the configured rate. The new checks are stricter on the rate (mean) and on bursts (window invariant). |
| `tests/qa/test_phase4g_qa.gd`, `test_phase4r_qa.gd`, `test_phase4s_qa.gd`, `tools/qa/capture_4r_shots.gd` | fixture kills `take_hit(1)` | `take_hit(24.0)` | `take_hit` now uses the damage it is given (4W0-03). 24 = one Pulse Rifle shot = the same 30 per call at tier 1 the old code charged for any value, so the kill counts are unchanged. Venom check uses `take_hit(38.0, pos, "venom_pulse_weapon")` (a real Venom shot). |
| `tests/qa/test_phase4k_qa.gd` | AETHRON `apply_shot(1, {position})` | `apply_shot(24, {position, raw_damage: 24.0, weapon_id: "pulse_rifle"})` | same reason (AETHRON uses the same pipeline) |
| `tests/integration/test_audio_4v.gd` | set `active_boss`, wait 2 frames, check | set `active_boss`, `m.tick(1/60)`, check (same assertion) | **Pre-existing flake**, not caused by 4W-01A: `GuardianController.tick` (physics) re-picks `active_boss` from its registered bosses every step, and the test's hand-made boss is not registered, so a physics step between the assignment and the music tick cleared it. Reproduced on untouched `95243c2` (1 failure in 8 runs); 10 / 10 after the fix. Diagnostic detail added to the check. |

No assertion was deleted; no Guardian HP was changed.

## 3. Harnesses and tools

- `tests/qa/test_guardian_real_4v3_qa.gd weapon=<id>`: real-input Guardian fights with any weapon (fixtures labelled, section A7 of the balance doc), plus reward-walk diagnostics.
- `tools/qa/measure_weapons_4w1.gd`: before / after measurement (JSON). `tools/qa/compare_weapons_4w1.py`: tables + CSV.
- `tools/qa/perf_weapons_4w1.gd`: CPU / headless performance (physics ms per scenario, node / object / orphan counts, 10 reload
  cycles, `fire_at` microbenchmark).

Commands:

```
godot --headless --path . -s tests/run_tests.gd                                   # main regression
godot --headless --path . --fixed-fps 60 -s tests/qa/test_weapon_4w1_qa.gd         # weapon QA
godot --headless --path . --fixed-fps 60 -s tests/qa/test_guardian_real_4v3_qa.gd -- kryolith weapon=plasma_shotgun   # args: <guardian> [nododge] [weapon=<id>]
godot --headless --path . --fixed-fps 60 -s tools/qa/measure_weapons_4w1.gd -- label=after out=docs/data/weapon_measure_4w1_after.json
```

## 4. Results

See PROGRESS-4W-01A.md for the final numbers and the CI run.
