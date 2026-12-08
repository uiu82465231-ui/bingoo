# STARLiT — Bug Register (Phase 4V)

Baseline: `aa0e86b` (4U release). All findings below were reproduced before they were fixed. Severity:
- **P1:** blocks or seriously misleads a player;
- **P2:** visible problem with a workaround;
- **P3:** minor or tooling-only.

| ID | Sev | Area | Finding | Cause | Fix | Evidence |
|---|---|---|---|---|---|---|
| 4V-01 | P2 | QA tooling | 4U benchmark "Neravoss combat" measured an arena with no boss | `apply_world()` ran before the Crystal Abyss chunk streamed in, so no boss spawned | `benchmark_4v.gd`: wait up to 180 frames for the boss, shoot until `is_engaged()`, print INVALID otherwise | benchmark line `11_neravoss_combat … engaged=true` |
| 4V-02 | P3 | memory | 4U benchmark reported +2.6 MB RAM drift over transit rounds | measured from a cold start (first-load caches), not a leak | `tools/qa/memory_audit_4v.gd`: 300 loads with a 10-load warm-up give static RAM +0.00 / +0.04 / +0.04 MB per 100 loads, nodes / orphans / resources +0, replaced states alive 0 | PERFORMANCE-4V §2 |
| 4V-03 | **P1** | onboarding | 11 of 12 contextual tips (first ore, bag full, dive, egg, machine, NPC, raid, research, shipyard, planet ready, tier locked) never appeared | only `build_mode` was ever passed to `trigger_tip` | `ExperienceState.auto_tips()` (state tips every 0.5 s) + event hooks; new `guardians_intro` tip | `test_ux_4v` tips checks, `test_phase4v_qa` QA-I |
| 4V-04 | P2 | audio | Settings stored Music / Ambient / SFX / UI volumes but they changed nothing | no bus layout: every sound played on Master | `AudioBuses4V` (8 buses, routing), per-bus volume rows, applied + saved at once | `test_audio_4v`, Web 4V steps 10–11 |
| 4V-05 | P2 | audio | no music at all | no music system | `MusicDirector4V` (9 contexts, crossfade, victory hold, focus pause) with labelled placeholder loops | `test_audio_4v`, Web 4V steps 1–4, 13, 17 |
| 4V-06 | P2 | HUD | with 4+ bag stacks the bag panel ran under the `Menu [Esc]` button and kept growing sideways | right column started at y 12; bag row was an HBox | column starts at y 48, bag row wraps (`HFlowContainer`) | `ui_resolution_4v` (0 issues at 4 sizes) |
| 4V-07 | P2 | HUD | fruit, water, ration, survey part, Ember egg, egg shard, spore ore showed an empty bag slot ("x1" only) | no icon art for them; 4R / 4S icons not loaded by the HUD | 7 painted icons (`icons_4v`), 4R / 4S packs loaded, initials chip for anything else | `test_ux_4v`, Web 4V step 9 |
| 4V-08 | P2 | balance | 3-slot starter bag forced 22 extra walks back to the ship on the early route | bag size | starter 5, Cargo Expansion 5 → 8 (derived, save-compatible) | `bag_eval_4v`, ONBOARDING-4V §1 |
| 4V-09 | P2 | UX | the first planet's goal (3 Guardians → capsule) was only visible in the Story screen | no HUD element | PLANET GUARDIANS x/3 tracker + next step | `test_ux_4v`, screenshot x1 |
| 4V-10 | P3 | UI text | Esc menu subtitle read "Phase 4S" | not updated since 4S | "Closed Alpha (4V)" | screenshot 27 |
| 4V-11 | P3 | art pipeline | evolution art slots were per species/branch, but the game loads per form id | slot table design | 36 per-form slots; `form_texture` reads the slot first | `test_phase4v_qa` QA-C |
| 4V-12 | P3 | QA tooling | after a Guardian scenario, benchmark beacon rounds were refused ("Guardian fight under way") | the engaged boss stayed damaged | benchmark resets the boss (full HP, dormant) after measuring | benchmark transit line |
| 4V-13 | P3 | UI | Diagnostics text could change between reading and saving (re-render rebuilt it) | rebuilt on every render | text fixed while on the screen, explicit Refresh | `test_ux_4v` "saved file = the text the player reviewed" |
| 4V-16 | P2 | Web performance | in CI the two-tab Web save test (`save_qa_1b`) timed out twice on the 4V build. It passes locally and passed on `bbc6cf4`; each tab built placeholder music at a fixed 5 000 samples per pending loop per frame, a likely cause of slow frames on software-rendered runners | loop building is time-budgeted: ≤ 1.5 ms per frame, one loop at a time | CI run on the fix commit (HANDOFF-4V deployment status) |
| 4V-15 | P2 | Web | Diagnostics **Copy** threw a console error on Web ("Setting OS clipboard is only possible from an input callback") | browsers allow clipboard writes only inside the input event; Godot handles the press later | on Web, Copy selects the whole summary and asks for Ctrl+C; native keeps the direct copy | Web 4V run 1 (step 22 FAIL) → fixed, re-run |
| 4V-14 | P3 | UI hint | the capsule hint pointed at the Shipyard; the build button is in Esc → Guardian Arsenal | wrong label | text corrected | `GuardianState.progress_summary` |

## Regressions checked

- **Full main suite:** at the baseline, 3272 passed / 0 failed. After the bag change, 21 checks in 7 suites
  assumed a 3-slot bag. Those 1B / 2A / route / survey / rover full-bag scenarios now pin the original 3-slot bag;
  the lookout survey fills its bag to the real capacity.
- **4H QA:** now expects 8 slots after Cargo Expansion.
- **4E / 4J QA:** their 1B-era full-bag pod / harvest / loot checks fill exactly 3 stacks; they now pin the
  original 3-slot bag (36 / 0 and 25 / 0).
- **4N QA:** its full-bag pod test filled slots 3+ with batteries, which merge into one stack. With 5 slots the bag
  was never full. It now fills one distinct item per slot (62 / 0).
- Final numbers are in TESTING-4V.

## Open (not fixed in 4V)

| ID | Sev | Finding | Status |
|---|---|---|---|
| 4V-O1 | P2 | Explorer has no back-facing frames (walking away shows the side sprite) | PENDING ART (`player.explorer_back`) |
| 4V-O2 | P2 | Final music, ambience recordings and creature voices | PENDING AUDIO (AUDIO-ASSET-MANIFEST) |
| 4V-O3 | P2 | Performance on the RTX 3050 target | PENDING HARDWARE |
| 4V-O4 | P3 | 800×600: bottom controls hint line is dense | polish item (UI-POLISH-4V) |
| 4V-O5 | P3 | Web Diagnostics cannot read the engine log (browser sandbox) | documented; console F12 |
