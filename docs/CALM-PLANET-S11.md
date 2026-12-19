# Sprint 11 — Calm Planet

Owner playtest:
* the camera was hard to play with;
* the camp could not be entered;
* there was far too much wildlife and loot.

The vision is a quiet alien planet with minimal life. This sprint makes the planet calm and readable without removing any system,
id or save field.

| Part | Where |
| --- | --- |
| Camera | `scripts/world/camera_control_s11.gd` (`ForestLanding.cam_ctl`), `CameraRig.view_yaw_offset` |
| Canopy fade | `OcclusionFadeController.model_box` |
| HUD | `Hud1B.set_explore_hud`, `CivPanel.set_tracker_collapsed`, `ForestLanding.set_explore_hud` |
| Density | `scripts/game/life_density_s11.gd` (`LifeDensityS11`), `tools/data/make_survival_s3.py` → `survival_s3.json`, `MegafaunaS7`, `MegafaunaControllerS7.rescan`, `FrontierController.wildlife_cap` |
| Home | `scripts/world/home_controller_s11.gd` (`ForestLanding.home_ctl`), `ShipRest.refusal` |
| Tests | `tests/qa/test_calm_planet_s11_qa.gd` (CI step "Sprint 11 Calm Planet QA"), `tests/unit/test_calm_planet_s11.gd` (main suite) |

## New controls
Before choosing these keys I read the whole InputMap (`scripts/core/input_setup.gd`; `project.godot` defines no actions). Every
letter and digit is already bound, and [E] and [`] stay untouched. The mouse wheel was not bound to anything (scroll lists use it
only through the GUI), so the camera reads the wheel as unhandled input.

| Action | Key | Notes |
| --- | --- | --- |
| Zoom in / out | **mouse wheel**, **[=]** / **[-]** | Orthographic size 10..26 in steps of 1.6, eased. Saved in Settings (`camera_zoom`; 10.8 = the shipped framing). |
| Rotate view | **[,]** / **[.]** | 90° snaps with a smooth turn (`CameraRig.view_yaw_offset`). Not saved: every session starts at the shipped yaw −18°. |
| Explore HUD | **[\\]** | Minimal panels (saved, `explore_hud`). |
| Collapse quest tracker | the tracker's own **[-] / [+]** button | Saved (`quest_tracker_collapsed`). The button never takes keyboard focus. |

The new keys never act under a modal or menu (`is_gameplay_input_blocked` / `is_ui_input_blocked`). The wheel is ignored under
any blocking UI. A test asserts that no two actions share a key. The only pair allowed is the 1A test room's R reset, which shares
R with the 1B ration (pre-existing). The test also asserts that no action uses the mouse wheel.

## Workstream A — camera and readability
* **Zoom:** `CameraControlS11.tick` eases `ortho_size` toward the target and does nothing once settled. Beyond 15 the Frontier
  streams a 5×5 chunk window (`FrontierController.view_radius_chunks`) so the view edge never shows unloaded ground. The shipped
  zoom keeps 3×3, so the "≤ 9 resident chunks" checks are unchanged.
* **Rotate:** the rig turns by `view_yaw_offset`, and `look_offset` turns with it. `yaw_deg` stays −18, so every existing route,
  test and Web QA check sees the old camera. `window.__starlit.camera.yaw_deg` is the effective yaw (−18 at boot);
  `base_yaw_deg` and `view_yaw_offset` are published as well.
* **WASD:** real input was already camera-relative (`PlayerController` builds the move from the camera basis through
  `MovementMath.camera_relative`). The QA turns the view 90° and checks that W walks toward the top of the screen. Sim input keeps
  its fixed basis, so the tests are unchanged.
* **Canopy fade:** a ForestProp drawn as a Sprint 6 3D model (landing giant trees, basalt rocks) now fades when its real model box
  is between the camera and the explorer. This uses the segment test the 3D meshes already use. Before, it used the painted
  sprite's short zone, which was capped at 3.6 m deep and 1.85 m wide.
  * The local box is computed once and cached on the prop.
  * Only props within `MAX_QUERY_RADIUS` are tested.
  * A prop processes only while it is faded.
  * No rescan was added, and idle props gain no `_process`.

  Sprint 5 Frontier trees already faded through the mesh path; the QA checks one landing giant tree and that far props never process.
* **Explore HUD ([\\]):**
  * the bag strip and locker line become "Bag n/m";
  * the Guardian tracker keeps only its title;
  * the time / region / weather line hides;
  * the quest tracker collapses to its first line (Star Credits + stage).

  It is not a modal (nothing freezes) and does nothing while the Esc menu or a window is open, so the 4W-05D / 4Y layered-Esc
  rules are unchanged.

## Workstream B — minimal life and loot
One global multiplier, `life_density` in `data/definitions/tuning_1b.json` (1.0 = this calm baseline; `LifeDensityS11.mult()`,
clamped 0..3), scales:
* the S3 spawn chance and cap;
* the ambient Frontier wildlife cap;
* the megafauna cap.

Spawn plans stay deterministic, and ids, saves and loot tables keep their keys.

| Setting | Before | After |
| --- | --- | --- |
| S3 `fauna_tuning.spawn_chunk_permille` | 520 | **120** (× life_density) |
| S3 `fauna_tuning.max_total` | 8 | **3** (× life_density) |
| S3 `fauna_tuning.respawn_ms` | 120 000 | **900 000** |
| S3 `fauna_tuning.safe_chunk_radius` | 1 | **2** |
| 4L / Frontier ambient wildlife cap `FrontierController.MAX_WILDLIFE_TOTAL` | 10 | **3** (−70 %, × life_density) |
| `MegafaunaS7.MAX_ACTIVE` | 3 | **1** (× life_density) |
| Canopy Titan biomes | Giant Root Forest, Wetlands | **Giant Root Forest** (`home_biome`) |
| Sky Leviathan biomes | all three | **Bioluminescent Wetlands** |
| Basalt Behemoth biomes | Crystal Highlands | Crystal Highlands (unchanged) |
| `life_density` | — | **1.0** (new) |

### S3 drops
At most 1 guaranteed item per kill; every extra row has a chance of 25 % or less.

| Species | Before | After |
| --- | --- | --- |
| Razorback Hound | meat 1 ×1.0, hide 1 ×0.6 | meat 1 ×1.0, hide 1 ×**0.25** |
| Spore Spitter | venom gland 1 ×0.6, meat 1 ×0.4 | venom gland 1 ×**1.0**, meat 1 ×**0.25** |
| Carapace Charger | chitin **2** ×1.0, meat ×0.7, hide ×0.5 | chitin **1** ×1.0, meat ×**0.25**, hide ×**0.25** |
| Umbra Stalker | bio core 1 ×0.8, meat ×0.5 | bio core 1 ×**1.0**, meat ×**0.25** |
| Chitin Skitterer | chitin 1 ×0.6, meat ×0.3 | chitin 1 ×**1.0**, meat ×**0.25** |
| Mossback Strider | meat **2** ×1.0, hide **2** ×1.0 | meat **1** ×1.0, hide 1 ×**0.25** |

Each species' key material became guaranteed where it was a roll, because far fewer animals live now. Venom Gland, Bio Core and
Chitin stay obtainable. Step 50 (`audit_resources_4v2.py`) still reports 0 cycles and every input with a source.

### Ambient wildlife audit
* The surface ambient life is the Frontier wildlife (`moss_shellback`, `shard_strider`, `wetland_moth`). The chunk specs still
  plan them, so ids and saves are untouched; only the number shown at once is capped (3).
* The 8 fixed 4L creature nests near the landing keep their data. They are hand-placed capture points, not ambient spawns.
* The 1A / 1B prototype bug and the Phase 2A brood nest are scripted encounters and are left alone.

### Megafauna
`MegafaunaControllerS7.rescan` keeps at most `max_active()` (1) giants:
* It prefers the species whose home biome is the biome of the explorer's chunk, then the nearest territory.
* A giant from another biome makes way only when the home-biome giant is nearer.

So in the Crystal Highlands the one giant is the Basalt Behemoth, and the S8 bait / monolith loop works. In the Giant Root Forest it
is the Canopy Titan (riding, canopy harvest). All three species keep territories, so all 20 S10 journal entries stay scannable.

## Workstream C — the walk-in camp home
The camp's painted dome tent (`Level/Decor/CampArt/DomeTent`, a 0.8 m solid sprite) stood between the campfire, the trader and the
cache, with no room for a walk-in shell. It is retired: hidden, its footprint collider switched off, meta `retired_s11`.

`CampHomeS11` replaces it under `Level/ForestCamp`, in the free south-east corner of the camp (centre (16, 11.85)):
* **Shell:** a dome hut of radius 1.5 m. Its 16 Layer-1 wall segments leave a 1.1 m door gap facing the ground between the
  trader and the cache. Inside are an interior rug floor (render priority −1, flat) and a dome roof.
* **Inside:** an `Area3D` (`Inside`, player layer) hides the upper walls, the lintel and the roof while the explorer stands inside,
  and shows them again on the way out. A cheap per-frame distance check corrects missed signals after a teleport or load. There is
  no scene load and no camera change.
* **Purpose:**
  * **Bedroll [E]:** the existing `ShipRest` rules, which now also allow rest inside the home, plus a save (the same path as [K]).
  * **Storage chest [E]:** the [I] inventory (bag + ship locker, sort / deposit all).
  * **Cook pot [E]:** the existing Campfire Cooking window (galley recipes).

  No new item ids.
* **Light:** a warm interior from brightened unshaded albedo (rug, lantern globe). No `OmniLight3D` / `SpotLight3D`.
* **Kept clear:** the camp gate, trader, generator, cache and the Web QA cache spot (17, 8.85) stay free (the QA checks each with
  a shape query). Beacon A (6, 17), Beacon B (52, 5), the Frontier road and gate and Kharuun are 9 m or more away.
* Moving off the bedroll or leaving the home ends the rest.

## Changed existing assertions
| Test | Assertion | Change and reason |
| --- | --- | --- |
| `tests/integration/test_sprint3_survival_fauna.gd` | "Mossback gives rich meat and hide (2 + 2)" | Now checks for the guaranteed meat only (hide 25 %). Drop cap. |
| same | "Carapace Charger always drops 2 Chitin" | 2 → **1**. Drop cap (1 guaranteed item). |
| `tests/integration/test_sprint7_megafauna.gd` | scene set-up (stand 25 m east of a Behemoth home) | The explorer now stands about 25 m from the home inside the Crystal Highlands. Only one giant lives at a time, the one of the explorer's biome. Messages read "MAX_ACTIVE (Calm Planet: 1)". |
| `tests/integration/test_canopy_collision_fade.gd` | "camp_dome_tent: all audited props have a Layer-1 body" | The retired tent (meta `retired_s11`) is exempt. |
| same | "the camp tent blocks (Layer-1 body)" | Now: the tent is retired and the walk-in home's wall blocks at the same camp. |
| same | "all N footprint bodies are Layer 1 / mask 0" | The retired tent's switched-off footprint is not counted. |
| `tests/qa/test_phase4n_qa.gd` | set-up + "re-entry: same head count, unique ids, cap kept" | The suite tests wildlife behaviour (shelter, hunt, flee, RMB on a moving animal), not density. It runs with `LifeDensityS11.set_override(10/3)`, i.e. the pre-Sprint 11 crowd of 10. The cap check compares against `FrontierController.wildlife_cap()` (the cap after life_density) instead of the raw constant. |

## Guardrails
* New persisted state lives only in Settings (`camera_zoom`, `explore_hud`, `quest_tracker_collapsed`). Older settings files load
  with the shipped values. No SaveV3 change was needed: the life tuning is data, and rest at home reuses runtime-only `ShipRest`.
* No new light nodes. The home adds static nodes at boot only.
* The QA script writes its settings to `user://test_saves/...` and never to the shared settings file.
