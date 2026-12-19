# Beacon panel during Web step 13 (commercial-4u): root cause and changes

Runs: 49059436587 (branch 4Y) and 49084351105 (Ship HUD candidate 005aab0). Both failed `web_playthrough_4u.mjs` step 13 with the explorer stuck beside
active Beacon A (moved 0.9 m in 186 s, page fps 1-2) and `modal_owners:["beacon_panel"]` in the "step13 first failure" snapshot.

## Evidence
- Only production path that opens the panel: `ForestLanding.interact()` -> `BeaconController4U.interact()` -> `open_panel()` (E at an ACTIVE beacon). Nothing else adds `beacon_panel`.
- The walk uses only W/A/S/D (`tests/wasd_step.mjs`). The mid-walk snapshot (`DIAG[walkpath waypoint 0]`) shows `panel:false, modal_owners:[]`.
- Between that snapshot and the failure snapshot the script calls `pressE(page, 'Activate')`. The old `pressE` waited up to 6 s for the prompt and then pressed E
  EVEN WHEN THE WAIT TIMED OUT. The prompt beside an active beacon is "Fast travel", never "Activate", so the stray E opened the panel. Log timestamps in both runs:
  walk-fail snapshot, +~21 s (6 s wait + press + 8 s activation wait), `FAIL 13`, then the snapshot with the panel open.
- So the panel was a consequence of the harness's own E, not the cause. The real failure is that the explorer did not walk at 1-2 fps (key taps shorter than a frame).
- Native timing emulation (NOT a Web reproduction, `tests/integration/test_beacon_panel_events_4y.gd`, 27 checks): held E across a close, repeated E (sim + real), Esc and E in
  the same physics tick, walking away: the panel never reopens without a fresh E and the modal owner is never stale. One stray E at an active beacon reproduces the CI snapshot.

## Changes
- Production (diagnostics only, no behaviour change): `BeaconTravelPanel` keeps a bounded ring (24) of open/close events {source, uid, physics/process frame, game time ms,
  position, interact target, modal owners before/after, pause, E held / just pressed, sim E}. Sources: `interact_key`, `esc`, `cancel_button`, `travel_done`, `dismantle`,
  `world_reset`. Exposed as `window.__starlit.beacons_4u.events` / `event_total`.
- Web script `web_playthrough_4u.mjs`: `pressE` presses only when the prompt is showing (logs `PRESS-E skipped` otherwise); step 13 does not press E after a failed walk;
  `walkTo` fails immediately with `UNEXPECTED-MODAL` + a diagnostic (including the Beacon event trail) when any modal / menu / panel appears while walking, and never closes it.
- Not changed (same latent pattern, those scripts pass): `pressE` in `web_playthrough_4t.mjs` and `4v.mjs`.

## Limits
The slow-runner walk stall itself (fps 1-2) is not fixed; with this change the run fails fast and honestly about it instead of hiding behind a self-made panel.
