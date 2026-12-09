# Handoff — Phase 4W-01B (Guardian Combat Overhaul) -> 4W-02

Branch `claude/starlit-phase-4w-guardian-combat` (base `0cdb173` on `claude/starlit-phase-4w-weapon-foundation`).
Not merged, not deployed; `main` and `playtest` untouched. Docs: GUARDIAN-COMBAT-4W-01B, GUARDIAN-BALANCE-4W-01B,
TESTING-4W-01B, PROGRESS-4W-01B. Data: `docs/data/guardian_combat_4w1b_*.json`, `docs/data/perf_guardians_4w1b_*.json`.

## State

- Shared Guardian lifecycle, 9 data-driven attacks (`data/definitions/guardian_combat_4w.json`), ground markers equal
  to hit shapes, arena walkability grid, bounded hazards, pause on menu / focus loss, rematch confirmation, wildlife
  stand-down, Guardian HP 5400 / 6000 / 10200.
- Tuning lives in `guardian_combat_4w.json` (times, shapes, patterns, gaps, difficulty profiles) and `guardians_4g.json`
  (HP, armour, phase thresholds). No code change is needed to tune.

## NEEDS HUMAN REVIEW (blocking any "release ready" claim)

1. Combat feel and readability for a person (markers, cue sound, timing, recovery windows); the automated agent reacts
   in one frame.
2. Vespara first clear is 41 s for the agent (target 45–90 s); a person is expected to be slower.
3. The menu pauses the encounter and holds the Quickbar, so healing mid-fight has no time cost (limited by broth count).
4. **Phase 2A nest boss and Vespara share the nest clearing.** Making the 2A boss stand down would block the 2A fight
   while Vespara lives, so both can still attack at once there (since 4G). Decide: move one of the two, or sequence them.
5. Vespara home moved 2.9 m (old spot was against the WestForest wall). Check the arena framing in the real build.

## Open items for 4W-02 (not done here, by the brief)

- Weapons: Tidal Pulse Cannon ~2x the rifle on land; Venom ~2x the rifle on Kryolith (DoT ignores crystal armour);
  Arc Blaster has no Guardian niche. Needs measurements on ordinary enemies before any `base_damage` change.
- Optional Neravoss reposition move (not added; four spires + a narrow passage make safe navigation non-trivial).
- Companion behaviour during Guardian fights was not exercised.
- CI 48365027739: `civilization-4o` Web QA failed once at the Ancient Defender fight (wall-clock test with a 1-hit
  margin; passes 3 / 3 locally on the same SHA). Re-run that job before merging; consider giving that fight more
  margin in the test (not a Guardian test, so not changed here).
- Deferred by the brief and untouched: 4W0-04/05/06/08, 4W-02 items, 4W-03/04/05, 4Y, Phase 5.

## How to run

```
godot --headless --path . -s res://tests/run_tests.gd
godot --headless --path . --fixed-fps 60 -s res://tests/qa/test_guardian_combat_4w1b_qa.gd
godot --headless --path . --fixed-fps 60 -s res://tests/qa/test_guardian_real_4v3_qa.gd -- vespara|kryolith|neravoss [nododge] [weapon=<id>] [diff=explorer|standard|hardcore] [trace]
godot --headless --path . --fixed-fps 60 -s res://tools/qa/perf_guardians_4w1b.gd -- label=x out=user://perf.json
```
