# STARLiT Phase 4Q — Playthrough & Verification Log

## 1. Fresh-Save Integrated 3D Playthrough (`tests/qa/test_phase4q_qa.gd`)
- **Mode**: Fresh New Game (`load_save_on_start = false`, Standard difficulty, Seed `4201`, zero debug shortcuts for boot/opening/traversal).
- **Verified Sequence**:
  - Boot inside Ship Hub at Opening Step 0 (`opening_done = false`, `ExperienceState` & `MainMenuOverlay` active).
  - Real traversal across 5 critical world seams (`Ship Landing Yard`, `Frontier Gate East`, `Frontier North Seam (40,0,1 -> z=-4)`, `Wetland Entry z=-18`, `River Glade Bank`) -> **0 fall-throughs**.
  - Main Menu `[Esc]` across all 7 screens + 4 resolutions (`800×600`, `960×540`, `1280×720`, `1920×1080`).
  - Notification Queue deduplication, Inventory Sort + Deposit All -> Locker (100% item conservation), Save Export/Import JSON round-trip.
  - All 5 legacy SaveV1/V2/V3 fixtures load cleanly with `ExperienceState` defaults.
  - 100-Load Memory Soak: **`0` old `GameState1B` alive at 10/50/100**, **`nodes 2795->2795`**, **`orphans 0`**, **`static_mb 205.4->205.5 MB`**.

## 2. Real-Input Web Playthrough (`tests/web/web_playthrough_4q.mjs`)
- Runs in headless Edge/Chromium with real keyboard (`[Esc]`, `WASD`, `[I]`, `[K]`, `[F3]`) and real canvas mouse clicks on `MainMenuOverlay` (`Story & Completion`, `Settings` -> toggle `Reduced Flash` -> persist across reload).
- Verified **0 console errors** and **0 page errors**.

## 3. Automated Fixture Playthroughs (CI Matrix)
- All prior phase Web playthroughs (`web_boot`, `save_qa_1b`, `4i`, `floor_minimap`, `cave_frontier`, `camera_rmb_boss`, `4j`, `4k`, `4l`, `4l_advanced`, `4m`, `4e`, `4n`, `4o`, `4p`) remain **100% PASS** in CI alongside the new `web_playthrough_4q.mjs`.

## 4. Known Scope Note (Honest Audit)
- Automated fresh-save playthroughs and fixture playthroughs cover Milestones A–H deterministically in headless + WebGL environments; an unassisted multi-hour human couch playthrough (30/60/120-minute wall-clock session) is ready for the owner on `https://uiu82465231-ui.github.io/bingoo/` and is tracked as owner playtest verification.
