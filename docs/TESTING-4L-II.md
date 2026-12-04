# Testing Phase 4L-II (Advanced Companions)

All automated tests use `user://test_saves/...` or a fixture copied into the Web page's localStorage of a fresh
browser profile. None of them touch the player's real save.

## Commands

```bash
godot --headless --path . --editor --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

```bash
godot --headless --path . -s res://tests/qa/test_phase4l_advanced_qa.gd
```

Web (after `touch build/.gdignore` and
`godot --headless --path . --export-release "Web" build/web/index.html`):

```bash
python3 -m http.server 8789 --bind 127.0.0.1 --directory build/web
```

```bash
node tests/web/web_playthrough_4l_advanced.mjs "http://127.0.0.1:8789/index.html?noenemy" /tmp/web_qa_out
```

CI (`.github/workflows/deploy-playtest.yml`) runs the headless 4L-II QA after the 4K QA step, and runs the Web
4L-II playthrough on port 8789 after the 4L Web step, before deploy.

## What each suite covers

| Suite | Covers |
|---|---|
| `tests/unit/test_companion_advanced.gd` (main suite) | Rules only: branch trees, branch requirements (habitat / research / materials), trait caps, generations, egg outcome fixed at creation, habitat capacity, feeding stock, the 9 jobs, Miner → Storage → Transporter → Alloy Furnace in game time, job statuses (the unit suite asserts Working, Hungry, Waiting for Materials and Storage Full; the rules also set Transporting, Resting, Guarding, No Habitat and No Accessible Target), saddles and mount checks, Medical Station and medkit, Hardcore permadeath, strict `companions_4l2` restore. |
| `tests/integration/test_companion_advanced_scene.gd` (main suite) | Real scene and input: Build Mode places all habitat modules; E stocks the Feeding Station; evolve through the UI; house + assign jobs; workers shown at the habitat; ride with E + WASD (faster than walking), safe dismount; Guard and Return modes; **breeding refused in the open field, allowed beside a Breeding Habitat module**; all 8 tabs fit at 960×540, 1280×720 and 1920×1080 with no click-through; save → reload. |
| `tests/qa/test_phase4l_advanced_qa.gd` | A. Data and art present for every branch form and habitat. B. Save compatibility: a pre-4L SaveV3 (`save_v3_from_2b.json`), the 4L save from 3a6356d (`save_v3_from_4l.json`), the 4L-II save (`save_v3_4l2_web.json`) and a 4L-II save → write → read round trip. A corrupt `companions_4l2` block is rejected as a whole. C. Gameplay loops A–E in game-time ticks. It also runs the unit and scene suites above. |
| `tests/web/web_playthrough_4l_advanced.mjs` | Exported Web build with real keys and mouse: the fixture save loads (roster 3, 2 jobs), workers visible, real clicks on the Evolution / Habitat / Work tabs without click-through, ride with E + WASD (mount_scale > 1.2), get off with E, E at the Feeding Station stocks sap from the bag, a work cycle finishes in game time, K save → reload keeps jobs / workers / branch form, and zero console errors. |

### Gameplay loops (QA section C)

- **A Combat:** capture a Moss Shellback → Armored Shellback → Bastion is refused until a Creature Habitat is built → then Bastion.
- **B Breeding:** a pair breeds at the Breeding Habitat → the egg has the species decided at the start → incubator → the hatchling is generation 1 with both parent ids and the egg's variant.
- **C Labor:** Miner + Transporter + Alloy Furnace → Refined Alloy reaches Field Storage after about 107 s of game time, with the job statuses visible.
- **D Medical:** the Medical Station revives a downed creature; on Hardcore, death is permanent.
- **E Mount:** a Tideback takes the Aquatic Saddle and can dive with the rider.

## Results on this branch

| Suite | Result |
|---|---|
| Main headless suite | 1833 passed, 0 failed (baseline 3a6356d: 1612) |
| Phase 4L-II QA | 312 passed, 0 failed |
| 14 earlier QA suites | 4K 235, 4J 25, Explorer 23, Camera/Boss 42, Wildlife/Cave 21, Floor/Minimap 19, 4I 23, 4H 29, 4G 24, 4F 37, 4E 35, 4D 44, Overhaul 31, Wetland ecology pass: all identical to the baseline |
| Web (10 suites incl. 4L and 4L-II) | all 10 pass on the local export (4L-II 13/0, 4L 12/0); per-suite counts in `docs/HANDOFF-4L-II.md` §4 |

## Changes to existing tests (on purpose)

- `web_playthrough_4l_advanced.mjs` is new, so no older assertion was weakened. While it was being written,
  two expectations were corrected to match the fixture: the roster is exactly 3 (it had asked for ≥ 4,
  which the fixture never had), and the Feeding Station moved from (6.4, 6.2) to (2.6, 5.6) because the
  first spot sat on the Shard Strider nest at (6.2, 6.4), whose E prompt won. The fixture generator now
  refuses any structure within 1.8 m of a surface nest.
- The labor wait is 160 s instead of 70 s: the miner cycle is 40 s of game time, and the SwiftShader
  software renderer can run game time at about half speed.
- The "Breed at the ship" refusal text is now "Breed at the ship or beside a Breeding Habitat", because the
  rule changed (breeding is now also allowed beside the outpost module). No test asserted the old text.

## Performance

`tools/qa/benchmark_4l2.gd` loads the 4L-II fixture (habitat full, 2 workers, active mount) and measures
frames/s, mean and p95 frame time, and physics time. It prints the adapter name and labels headless or
software adapters (llvmpipe, SwiftShader, Basic Render) as **NOT a GPU benchmark**. In this cloud container,
only the headless CPU frame cost could be measured. A Real-GPU run must be done on a desktop with a GPU:

```bash
godot --path . -s res://tools/qa/benchmark_4l2.gd -- 30
```

## Screenshots

`node tools/qa/capture_4l2_screens.mjs "<url>?noenemy" docs/screenshots` writes `docs/screenshots/4l2_01..18_*.jpg`
(SwiftShader rendering): habitat camp with workers, every tab at 1280×720, Evolution/Habitat/Work at
960×540 and 1920×1080, riding, the Feeding Station prompt, and Build Mode.
