# STARLiT — Phase 4R End-to-End Playthrough Report (`PLAYTHROUGH-4R.md`)

## 1. Playthrough Scope
Verified both in **Headless/Real-GPU Godot 4.7.2 (`tests/qa/test_phase4r_qa.gd` + `tools/qa/capture_4r_shots.gd`)** and **Real-Input WebGL (`tests/web/web_playthrough_4r.mjs`)**:

1. **Opening & Survival Exploration**:
   - Fresh New Game boots cleanly inside the Ship Landing Hub with Opening Sequence prompts, WASD movement, RMB target-lock, and floating `+N <Resource>` harvest feedback text + colored impact bursts (`01_ship_hub_opening.png`, `02_forest_mining_juice_floating_text.png`).
2. **Guardian Encounters & Telegraph Readability**:
   - **Vespara (Spore Jungle / Brood Sanctuary)**: Crimson ground telegraph ring (`! INCOMING: VENOM LUNGE`), phase transitions, weak-point recovery windows, First-Clear Core Pedestal (`Brood Core` + `3 Brood Shard` + secondary bio materials) (`06_vespara_boss_telegraph_ring.png`, `07_vespara_core_pedestal.png`).
   - **Kryolith (Crystal Highlands)**: Violet harmonic telegraph ring, drone scan armor break, First-Clear Core Pedestal (`Crystal Core` + `3 Titan Shard` + tectonic crystals) (`10_kryolith_crystal_boss_arena.png`).
   - **Neravoss (Crystal Abyss — Underwater)**: Cyan hydrodynamic telegraph ring, underwater Oxygen Vent refills, First-Clear Core Pedestal (`Abyssal Core` + `3 Abyssal Shard` + abyssal scales/membranes) (`11_neravoss_abyssal_underwater_boss.png`).
3. **Resonance Altar & Repeatable Rematch Loop**:
   - After claiming Vespara's first-clear pedestal, the glowing **Resonance Altar** spawns cleanly at the arena center (`08_vespara_resonance_altar_rematch.png`).
   - Pressing `[E]` awakens **Rematch Vespara** (`is_rematch = true`).
   - Forging **Venom Pulse Rifle** from first-clear materials immediately raises live boss damage to `46.0` per shot and applies ticking `-4 VENOM` damage-over-time every `0.5s` (`09_vespara_rematch_venom_rifle.png`).
   - Defeating Rematch Vespara and claiming at the Altar awards repeatable Guardian Materials (with bag-full overflow into Ship Cargo Locker) and **0 duplicate unique Cores**.
4. **Guardian Arsenal, 6 Suit Modules & 15 Recipes**:
   - Opened **`[Esc] -> Guardian Arsenal, Suit Modules & Ship Energy Capsule`** (`03_main_menu_phase4r.png`, `04_guardian_arsenal_0of3.png`, `14_guardian_arsenal_3of3_online.png`).
   - Crafted all 6 Swappable Suit Modules, equipped 2 (`mod_damage` + `mod_mobility`), verified 3rd slot rejection, and verified exact 1:1 item conservation on unequip.
   - Forged all 15 real-effect Guardian recipes and verified semi-pixel material icons + biome metadata in Inventory (`15_inventory_guardian_materials_icons.png`).
5. **Ship Tri-Chamber Guardian Energy Capsule (`+120 kW`)**:
   - Assembled the **Guardian Energy Capsule** inside Ship Hub (`12_ship_energy_capsule_building.png` -> `13_ship_tri_chamber_capsule_active.png`) with glowing magenta (Brood), violet (Crystal), and cyan (Abyssal) chambers standing prominently on the Ship Hub deck (`(0.75, 0.45, 14.15)`).
   - Activation boosted `SpaceshipState.metrics().power_gen_kw` by exact **`+120 kW`** (`0 -> 120 kW`) and `+500 kJ` reserve while leaving the world 100% open for ongoing exploration, rematches, and modular shipbuilding (`16_shipyard_industry_capsule_power.png`..`20_sandbox_freedom_ship_story.png`).
6. **Player Freedom & Raid Frequency Modes**:
   - Cycled **Settings -> Base Raid Frequency** (`Peaceful / Relaxed / Standard / High`) (`05_settings_raid_frequency_mode.png`) and confirmed persistence across SaveV3 reload on both PC and WebGL.

## 2. Bugs Found & Fixed During Phase 4R Playtesting
1. **Inventory Detail Panel String vs Array Crash (`phase4j_ui.gd:548`)**: Caught during RTX 3050 visual capture (`15_inventory_guardian_materials_icons.png`) when inspecting new Phase 4R Guardian Materials whose `"biome"` field was authored as a String instead of an Array -> fixed both data generator (`make_guardians_4r.py` + `resources_4j.json`) AND added defensive coercion in `phase4j_ui.gd`.
2. **Ship Guardian Energy Capsule Placement (`spaceship_controller.gd`)**: Caught during visual review of `13_ship_tri_chamber_capsule_active.png` — initial position `(1.9, 0.25, 13.3)` sat tucked behind the `CargoLocker` wall (`y = 0.25` vs deck `y = 0.45`) -> relocated to `(0.75, 0.45, 14.15)` on the main deck with taller glowing chambers (`1.40 m`) and floating `ENERGY CAPSULE +120 kW` sign, re-verified visually.
3. **Null Interactable Guard (`guardian_controller.gd:235`)**: Added defensive `if it == null: return false` guard in `GuardianController.interact()`.
