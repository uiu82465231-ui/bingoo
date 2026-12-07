# STARLiT — Phase 4T Bug Register

Baseline: `origin/playtest` `39cb5ac` (Phase 4S merge). Severity: **P0** game will not start / data loss ·
**P1** progression block, falling out of the map, duplicated items · **P2** gameplay or UI wrong ·
**P3** art, audio, polish.

| ID | Sev | Area | Reproduction | Expected | Actual (before 4T) | Root cause | Fix | Regression | Status |
|---|---|---|---|---|---|---|---|---|---|
| 4T-01 | P2 | 4Q discoveries (`experience_state.gd`) | Walk to any of the six 4Q cache positions (e.g. River Glade Supply Cache at (-14, 0, 8.5)) | A marker and an E prompt to search the cache | Nothing in the world; the caches could only be claimed from unit tests | `claim_discovery()` had no caller in the scene | `ExplorationController4T` builds a marker + `discovery_4q` Interactable for each 4Q cache; E calls `claim_discovery` | `test_world_4t_scene` (QA-C) | FIXED |
| 4T-02 | P2 | 4S companion abilities (`main_menu_overlay.gd`) | Trigger Crystal Ore Sonar / Root Flora Pulse next to ore and flora | Nearby nodes pinged | `detected` always empty | The button passed an empty candidate list to `use_companion_ability` | Candidates from resident Frontier nodes + harvest nodes; each effect also reveals matching discovery types (`ExplorationController4T.on_companion_ability`) | `test_phase4t_qa` QA-H/QA-C | FIXED |
| 4T-03 | P2 | [M] map | Press M on the surface | A world map of the surface | Only the Underground layer map (no surface view, no waypoints) | The map tab was built for 4K layers only | Surface layer (`WorldMap4T`) with waypoints, fog of war, journal; HUD minimap shows the active waypoint | `test_world_4t_rules` QA-G, Web QA-J | FIXED |
| 4T-04 | P2 | Exploration Beacon (4S data) | Look for the Exploration Waypoint Beacon effect | Waypoint marker for safe return | Defined in `sandbox_4s.json` only; no script reads it | 4S added data without a scene hook | Player waypoints (24, saved) cover the navigation need; beacon fast travel left for later (see HANDOFF-4T) | — | PARTIAL |
| 4T-05 | P3 | Seeded Frontier variety | Walk several Frontier chunks | Distinct terrain per area | Flat floor with the same mix of props / nodes per biome | Generator v1 places props only | Seeded terrain features (8 variants) layered on generator v1 without moving legacy content | `test_world_4t_rules` QA-A | FIXED |

During 4T development (caught by the new suites before commit):

| ID | Sev | Issue | Root cause | Fix |
|---|---|---|---|---|
| 4T-D1 | P2 | Feature coverage only ~17 % of chunks | Footprint candidates too few for chunks dense with legacy content | 40 candidates per variant + compact-variant fallback (33–63 % per seed) |
| 4T-D2 | P2 | Build Mode validation regenerating chunk specs every frame | `protected_circles()` uncached | Cached by (seed, discovered count, suppressed count) |
| 4T-D3 | P2 | Minimap pips regenerated per frame | Same as D2 for discovery defs | Cached by seen / claimed counts |
| 4T-D4 | P3 | Underwater discoveries placed below the reef floor | Depth is logical (by z); the reef floor is y = 0 | Moved to y = 0 inside the reef, caverns and abyss |
| 4T-D5 | P1 | Rover seat / cargo hatch, Beacon and survey points stopped answering E in the quarry and on the survey ridge (23 main-suite failures in `test_rover_scene` + `test_lookout_survey`) | The new 4Q cache markers (fix for 4T-01) sit at the 4Q positions, e.g. Crystal Quarry Geode (30, 0, 5) next to the rover pit. They joined the normal nearest-Interactable pick, so E claimed the cache instead of boarding / loading | `ForestLanding._update_interaction()`: a discovery marker competes by distance only with field resources (`FIELD_RESOURCE_KINDS`: ore, cave veins, flora...); any other usable point in range (seat, cargo hatch, station, door, NPC) wins. A first version that made markers lose to everything broke Web QA-J (a cave Basalt vein beat the Luminous Hall seam). `test_rover_scene` 106 / 0, `test_lookout_survey` 56 / 0 |
