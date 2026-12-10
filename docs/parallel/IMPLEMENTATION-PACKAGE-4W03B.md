# STARLiT — Phase 4W-03B Focused Implementation Package

- **Prepared By**: Parallel Audit Session `4W-03A` (`gemini/carbon-starlit-4w03a-progression-audit`)
- **Base Reference SHA**: `0cdb173021ca451f89e5d38eaa81918a0f0763d3` (`claude/starlit-phase-4w-weapon-foundation`, gameplay CI `655da0b`)
- **Target Executor**: Subsequent Claude Sonnet or Gemini Carbon `4W-03B` implementation session
- **Parallel Conflict Baseline (`4W-01B`)**: Checked directly against `git diff --name-status 0cdb173..origin/claude/starlit-phase-4w-guardian-combat` (`9efe6c0`). Claude's paused Guardian Combat Overhaul modifies **only**:
  - `data/definitions/guardians_4g.json` (+ new `data/definitions/guardian_combat_4w.json`)
  - `scripts/player/player_controller.gd`
  - `scripts/world/forest_landing.gd`
  - `scripts/world/guardian_boss.gd`
  - `scripts/world/guardian_controller.gd`
  - `tests/run_tests.gd`, `tests/qa/test_guardian_real_4v3_qa.gd` (+ new `guardian_attacks_4w.gd`, `guardian_telegraph_4w.gd`, `test_guardian_attacks_4w1b.gd`)

> [!IMPORTANT]
> **Merge Ordering Rule for `4W-03B`**: Either branch `4W-03B` **after** `4W-01B` merges into the shared integration branch, **or** execute Waves 1–3 (`data/definitions/*` except `guardians_4g.json`, `scripts/game/*` pure rules, `scripts/ui/*`) first with **zero file overlap**, and confine Wave 4 (`scripts/world/forest_landing.gd` + `tests/run_tests.gd`) to a single isolated commit touching only `craft_at_station()`, `_tick_thorns()`, and flashlight-empty toast dispatch.

---

## 1. Ranked Recommendations (All Required Fields Specified)

### Tier A — P0 / P1 Defects (Data Integrity, Silent Material Loss, Inert Purchased Healing)

#### R-01 [`P0/P1 defect`] — Make `medpatch` a Functional `+3 HP` Healing Consumable
- **Current behavior**: `medpatch` (`data/definitions/civilization_4o.json:1669-1673`, `content_1b.json:712`) is sold at Verdari Grove Market for `14 Star Credits` (`"Restores 3 HP when used (sold by healers)"`) and dropped by Frontier Tier 2/3 caches, **but has zero consume code anywhere in `scripts/`**. Buying it wastes credits and a bag slot.
- **Proposed behavior**: Register `medpatch` as a consumable supply (`heal_hp: 3`) in `SandboxState4S` Quickbar / `[I]` Inventory `"Use"` button (blocking use when `hp >= max_hp` or `dying == true`, closing `4W0-05` simultaneously!), queuing `+3` into `state.pending_heal`.
- **Player benefit**: Purchased healer medpatches and scavenged Frontier cache medpatches actually heal `+3 HP` as promised, giving non-crafting Explorers and Combat players an immediate trade/loot healing path (**F3**).
- **Relevant code or data files**: `scripts/game/sandbox_state_4s.gd` (`consume_supply()`, `use_quickbar_slot()`), `scripts/ui/phase4j_ui.gd` (`_render_inventory()` `"Use"` button on consumables `restorative_broth`, `medpatch`, `mineral_drink`, `abyssal_supply_pack`, `trail_ration`), `scripts/world/forest_landing.gd` (guard `_apply_pending_heal()` when `dying`).
- **Implementation complexity**: **S (Small)** (~35 lines + unit tests).
- **Potential conflict with Guardian work (`4W-01B`)**: **NONE** in `sandbox_state_4s.gd` and `phase4j_ui.gd`; **LOW** in `forest_landing.gd` (1-line `if dying: return` in `_apply_pending_heal()`).
- **Required tests**: Unit test in `tests/unit/test_early_progression_4w03b.gd` verifying `medpatch` heals `+3 HP` (capped at `max_hp`), refuses at full HP without consuming the item, refuses while `dying`, and works from both `[I]` Inventory and Quickbar.

#### R-02 [`P0/P1 defect`] — Resolve Phantom 4S Base Utilities & Missing Dismantle Refund UI
- **Current behavior**: Clicking `"Build Here"` on `expedition_supply_station`, `equipment_rack`, `repair_terminal`, or `guardian_trophy_display` in `Esc -> Sandbox Armory -> Base & Supplies` (`scripts/ui/main_menu_overlay.gd:1136-1156`, `sandbox_state_4s.gd:557-575`) consumes `steel_plate`, `refined_alloy`, `ore_cyan`, `alien_wood`, and `battery`, spawns **zero 3D nodes or `[E]` interactables** (only `exploration_beacon` has a 3D controller), performs **zero rest recovery or structure repair**, and offers **no Dismantle button in `MainMenuOverlay`** to recover spent materials.
- **Proposed behavior**:
  1. Add a **`"Dismantle (100% Refund)"`** list/button for all placed utilities in `MainMenuOverlay._render_sandbox_4s()` (`_s4s_tab == "base"`), calling `s4s.dismantle_utility(uid, bag, locker)`.
  2. Spawn lightweight 3D `Interactable` props in `BeaconController` (or a dedicated `UtilityController4S`) for placed `expedition_supply_station` (`[E]` restores Explorer HP to `max_hp` on a `45 s` cooldown + opens local storage deposit/withdraw), `equipment_rack` (`[E]` cycles/applies Loadout Presets 1–3), `repair_terminal` (`[E]` repairs damaged structures within `10 m` & refills `weapon_energy`), and `guardian_trophy_display` (`[E]` shows attuned Guardian holograms).
  3. Change `expedition_supply_station` cost from `{"alien_wood": 3, "steel_plate": 1}` to `{"alien_wood": 4, "basalt_core": 2}` so Nomad/Explorer players can build a genuine field camp in the first 10 minutes without needing industrial `steel_plate`!
- **Player benefit**: Eliminates permanent silent loss of rare early `steel_plate`/`refined_alloy` and delivers real field-camp rest healing (**F3**) and Nomad playability.
- **Relevant code or data files**: `data/definitions/sandbox_4s.json`, `scripts/ui/main_menu_overlay.gd`, `scripts/game/sandbox_state_4s.gd`, `scripts/world/beacon_controller_4u.gd` (or new `scripts/world/utility_controller_4s.gd`).
- **Implementation complexity**: **M (Medium)**.
- **Potential conflict with Guardian work (`4W-01B`)**: **NONE** (`sandbox_4s.json`, `main_menu_overlay.gd`, `sandbox_state_4s.gd` are untouched by `4W-01B`; only 2 lines in `forest_landing.gd` if adding a new controller node, or **zero** lines in `forest_landing.gd` if hosted inside existing `beacon_ctl`).
- **Required tests**: Unit + scene test placing each utility, verifying 3D interactable `[E]` effect (`expedition_supply_station` heals HP, `dismantle_utility` refunds 100% materials), and SaveV3 round-trip conservation.

---

### Tier B — P2 Gameplay Issues (Station Misfires, Hidden Costs, Misfiled Recipes, Flashlight Overwrite)

#### R-03 [`P2 gameplay issue`] — Fix Recipe Category ID Typos Hiding Underwater Gear in `[O]` Workbench (`D3`)
- **Current behavior**: `data/definitions/resources_4j.json:2492,2498` lists `"craft_underwater_mining_tool": "tools"` and `"craft_advanced_oxygen_tank": "equipment"`, whereas `content_1b.json:1086,1124` defines `"craft_uw_mining_tool"` and `"craft_oxygen_tank"`. Both fall back to `"components"` (`resource_registry.gd:112`), hiding `Underwater Mining Tool` (mandatory for `pressure_suit` -> Neravoss!) from the `Tools` tab.
- **Proposed behavior**: Map `"craft_uw_mining_tool": "tools"` and `"craft_oxygen_tank": "equipment"` in `resources_4j.json` (keeping legacy keys as aliases if any test checks them), and add a `ResourceRegistry.validate_against_db()` check ensuring every `db.recipe_ids()` entry has an explicit `recipe_categories` mapping (and vice versa).
- **Player benefit**: Players preparing for underwater exploration and Neravoss find `Underwater Mining Tool` under `[O] -> Tools` and `Advanced Oxygen Tank` under `[O] -> Equipment` where expected.
- **Relevant code or data files**: `data/definitions/resources_4j.json`, `scripts/game/resource_registry.gd`.
- **Implementation complexity**: **S (Small)** (~10 lines).
- **Potential conflict with Guardian work (`4W-01B`)**: **NONE**.
- **Required tests**: Registry validation test asserting `db.recipe_ids()` and `recipe_categories` have zero orphan/unmapped recipe IDs.

#### R-04 [`P2 gameplay issue`] — Surface Recipe Costs & Missing-Material Source Locations Across `[O]`, `[C]`, and `[Esc]` (**F2, F4**)
- **Current behavior**:
  1. `[Esc] -> Sandbox Armory` (`Weapons`, `Base & Supplies`, `Batch Craft`) and `Guardian Arsenal` (`Suit Modules`, `Guardian Equipment Forge`) hide recipe costs completely; failed crafts say only `"Insufficient crafting materials"`.
  2. `[O] Crafting Workbench` and Ship `[C]` stations say `"Need 3 Cyan ore"` or `"Refined Alloy 0/1"` without telling the player **where** to obtain missing items, while `[J] Resource Codex` masks unharvested entries as `"??? (Undiscovered)"`.
- **Proposed behavior**:
  1. Add a helper `ResourceRegistry.short_source_hint(item_id: String) -> String` returning a concise hint from `resources_4j.json` (e.g., `ore_cyan` -> `"Landing Clearing, Quarry Road east, or Frontier"`, `refined_alloy` -> `"Alloy Furnace [B], Workbench Components, or Kharuun Forgehold"`, `steel_plate` -> `"Frontier Cache east of gate, Kharuun Forgehold, or Industrial Smelter"`).
  2. Display explicit `Cost: <Item> have/need` lines on **every** recipe row in `MainMenuOverlay` (`Weapons`, `Base & Supplies`, `Batch Craft`, `Suit Modules`, `Guardian Equipment Forge`) and list exact missing items + `short_source_hint()` in failure messages (`SandboxState4S`, `GuardianProgression4R`, `GameState1B.craft()`).
  3. In `Phase4JUI._render_crafting()` (`[O]`), append a second muted hint line `"Where to find: <Item> -> <Source/Biome>"` for up to 2 missing ingredients on unaffordable cards, and add `restorative_broth` / `abyssal_supply_pack` cross-links (or surface survival supplies directly inside `[O] -> Survival`!).
- **Player benefit**: Completely resolves **F4** and defuses **F2** without hand-holding quests: whenever a craft is short on Cyan Ore, Refined Alloy, Steel Plate, or Cavern Prism, the player immediately learns which biome or station produces it.
- **Relevant code or data files**: `scripts/game/resource_registry.gd`, `scripts/game/game_state_1b.gd`, `scripts/game/sandbox_state_4s.gd`, `scripts/game/guardian_progression_4r.gd`, `scripts/ui/phase4j_ui.gd`, `scripts/ui/main_menu_overlay.gd`, `data/definitions/resources_4j.json`.
- **Implementation complexity**: **M (Medium)**.
- **Potential conflict with Guardian work (`4W-01B`)**: **NONE** (none of these 7 files are touched by `4W-01B`).
- **Required tests**: Unit tests verifying `short_source_hint()` is non-empty for all crafting inputs and that failed crafts in `GameState1B`, `SandboxState4S`, and `GuardianProgression4R` include the missing item name, count, and source hint.

#### R-05 [`P2 gameplay issue`] — Route `[C]` Station Crafting Through `interact_target` & Prefix Station Name (**F6**)
- **Current behavior**: `ForestLanding._update_interaction()` (`scripts/world/forest_landing.gd:1317-1360`) picks one `interact_target` for the HUD prompt, while `craft_at_station()` (`lines 1269-1304`) ignores `interact_target` and checks `Incubator` and `PetPad` before `CargoLocker` and `BatteryStation`. Aiming near `CargoLocker` can trigger `PetPad` (`"Need 2 Spore crystal"`), and pressing `[C]` out of range always says `"Craft at the battery station"`.
- **Proposed behavior**:
  1. In `craft_at_station()`, **dispatch on `interact_target.kind` first** whenever `interact_target != null` (`"locker"` -> `outpost_ctl.craft_selected_at_locker()`, `"station"` -> `craft_battery`, `"pet_pad"` -> `phase2b.craft_at_pet_pad()`, `"incubator"` -> `phase2a.craft_at_incubator()`, `"camp_trader"` -> `_use_camp("camp_trade")`, `"route_camp"` -> `forest_route.craft_at_camp()`, `"outpost_*"` -> `outpost_ctl.secondary_action()`, etc.), falling back to the legacy proximity scan only when `interact_target == null`.
  2. Prefix station craft refusal toasts with the station name (`"Cargo Locker: Need 3 Cyan ore..."`, `"Pet Pad: Need 2 Spore crystal..."`, `"Battery Station: Need 2 Cyan ore..."`), and change the out-of-range fallback toast to `"Move closer to a crafting station ([C]) or open Workbench ([O])"`.
- **Player benefit**: `[C]` is 100% guaranteed to execute the exact `[C]` action currently displayed on the bottom HUD prompt (**F6** eliminated).
- **Relevant code or data files**: `scripts/world/forest_landing.gd` (`craft_at_station()`), `scripts/world/outpost_controller.gd`, `scripts/world/phase2a_controller.gd`, `scripts/world/phase2b_controller.gd`.
- **Implementation complexity**: **S (Small)** (~28 lines).
- **Potential conflict with Guardian work (`4W-01B`)**: **LOW** (`forest_landing.gd` is modified by `4W-01B`, though in combat/boss hooks rather than `craft_at_station()` at lines 1269–1304; isolate in Wave 4 commit).
- **Required tests**: Integration test standing at `(1.1, 0.45, 14.9)` where both `CargoLocker` and `PetPad` are within raw radius, verifying `_prompt_text()` and `[C]` always target the same station and include the station prefix on refusal.

#### R-06 [`P2 gameplay issue`] — Flashlight Preparation Tuning, Low-Charge Warning & Same-Frame Thorn Toast Fix (**F1, D5**)
- **Current behavior**:
  1. Flashlight starts at `12.0 s` (`30%` of `40.0 s` cap).
  2. On the frame `flashlight_charge` hits `0` inside thorns, `_tick_thorns()` (`forest_landing.gd:808`) immediately overwrites `ev.flashlight_empty`'s toast (`line 587`) with `"Thorns! Shine the flashlight on them to make them curl back."` — instructing the player to shine an empty lamp!
  3. `mod_efficiency` (`"-25% flashlight & O2 drain"`) is ignored by flashlight drain in `game_state_1b.gd:257` (**D5**), and Clone Bay respawn after death leaves `flashlight_charge` at `0.0 s` (`game_state_1b.gd:673-677`), trapping players whose Beacon dropped in thorns.
- **Proposed behavior**:
  1. Raise starting `flashlight.start_s` from `12.0` to **`18.0`** in `tuning_1b.json` (enough for one cautious thorn scout without trivializing Battery Cells, which still add `+25.0 s` up to `40.0 s`) and restore at least **`10.0 s`** emergency reserve (`maxf(flashlight_charge, 10.0)`) on Clone Bay respawn in `GameState1B.die()`.
  2. Fire a one-time low-charge warning toast (`hud.queue_notification("Flashlight low (4s left) — craft Battery Cells [C] at the Ship Station", 2.8)`) when `flashlight_on` crosses below `4.0 s` with `0` cells in bag.
  3. In `_tick_thorns()` (`forest_landing.gd:808`), when `state.flashlight_charge <= 0.0 and state.bag.count("battery") == 0`, show `"Thorns! Flashlight empty — retreat and craft a Battery Cell [C] (2 Cyan Ore)!"` instead of overwriting the empty-lamp message.
  4. Apply `(1.0 - guardian4r.energy_save_fraction())` to flashlight drain in `GameState1B.tick()` (`line 257`) so `mod_efficiency` delivers its promised `-25%` flashlight drain.
- **Player benefit**: Eliminates silent empty-lamp thorn deaths, prevents repeated Clone-Bay-to-thorn corpse-run death spirals, and honors `mod_efficiency`'s description.
- **Relevant code or data files**: `data/definitions/tuning_1b.json`, `scripts/game/game_state_1b.gd`, `scripts/world/forest_landing.gd`, `scripts/ui/hud_1b.gd`.
- **Implementation complexity**: **S (Small)**.
- **Potential conflict with Guardian work (`4W-01B`)**: **LOW** (`forest_landing.gd` lines 586 & 808 only; verify whether any legacy 1B unit test hardcodes `flashlight_charge == 12.0` — if so, update or keep `12.0` in unit-test fixture while checking `db.tune("flashlight.start_s")`).
- **Required tests**: Unit tests for low-lamp warning, Clone Bay `10.0 s` emergency charge, `mod_efficiency` `-25%` flashlight drain, and thorn empty-lamp toast text.

#### R-07 [`P2 gameplay issue`] — Restore Intended Non-Factory Alloy & Early Weapon Paths (`D4` + `steel_plate` Gate)
- **Current behavior**:
  1. `resources_4j.json:2509` lists `"craft_refined_alloy_bench": "components"`, but the recipe is missing from `content_1b.json`, forcing Explorer/Combat/Companion players to build a powered Outpost (`Power Unit + Battery + Alloy Furnace`) or find Kharuun Forgehold before crafting Tier 2 `reinforced_mining_tool`, `energy_cutter`, or `plasma_blade`.
  2. `plasma_shotgun` and `mod_shield` require `2 steel_plate` (a Phase 4M `Industrial Smelter` output).
- **Proposed behavior**:
  1. Define **`craft_refined_alloy_bench`** in `content_1b.json` (`station_id: "cargo_locker"`, category `"components"`): **`3 ore_cyan + 2 basalt_core -> 1 refined_alloy`** (intentionally less efficient than the powered `Alloy Furnace`'s `2 ore_cyan + 1 basalt_core` or `1 ore_violet + 1 basalt_core`, preserving strong builder incentive while unlocking non-builder freedom!).
  2. Adjust **`plasma_shotgun`** `craft_cost` in `sandbox_4s.json` from `{"steel_plate": 2, "ore_cyan": 3, "battery": 1}` to **`{"refined_alloy": 2, "basalt_core": 2, "battery": 1}`** (keeping `mod_shield` on `steel_plate` or `refined_alloy + shed_shell` so early Combat-first players can craft all 3 pre-Guardian weapons — `arc_blaster`, `plasma_blade`, `plasma_shotgun` — without building a 10 kW 4M factory!).
- **Player benefit**: Restores full Player Freedom across Explorer-first and Combat-first playstyles while keeping Outpost `Alloy Furnace` (`33–50%` cheaper materials!) and 4M `Industrial Smelter` rewarding for Builders.
- **Relevant code or data files**: `data/definitions/content_1b.json`, `data/definitions/sandbox_4s.json`.
- **Implementation complexity**: **S (Small)** (pure JSON data + balance test check).
- **Potential conflict with Guardian work (`4W-01B`)**: **NONE**.
- **Required tests**: Unit test crafting `craft_refined_alloy_bench` -> `reinforced_mining_tool` and `plasma_shotgun` on a fresh save with zero Outpost/4M structures placed.

---

### Tier C — P3 Polish & Design Enhancements (Pacing, Healing Onboarding, Starter Woods & Needs Trigger)

#### R-08 [`Design enhancement`] — Smooth the Opening `6 vs 7` Cyan Ore Loop & Starter Woods Access (**F2, D7**)
- **Current behavior**:
  1. Landing Clearing holds `6 ore_cyan` (`2 + 2 + 2`) while `1 Battery + Cargo Expansion` costs `7 ore_cyan` (**F2**).
  2. All 7 starter 4J nodes (`hn_start_*`) sit north of the sealed `ShortcutGate` (`z < -1.8`), with zero wood/basalt/flora on the South Ship Landing (**D7**).
- **Proposed behavior**:
  1. Increase `cyan_landing_a` and `cyan_landing_b` in `tuning_1b.json` from `2` to **`3` charges each** (`3 + 3 + 2 = 8 ore_cyan` in the Landing & Detour zone — enough for `1 lamp battery [2] + Cargo Expansion [5] = 7`, with `1` spare, **only if** existing 1B tests do not hardcode `charges == 2`; if 1B tests hardcode `cyan_landing_a == 2`, instead add **one** 4J surface node `hn_start_cyan_south` or rely on R-04's explicit Quarry Road source hint + placing 2 starter 4J nodes `hn_south_tree_a` and `hn_south_flora_a` on the South Landing at `(-8.4, 0.0, 9.2)` and `(8.2, 0.0, 8.8)`!).
  2. Adding `hn_south_tree_a` (`alien_wood`, 3 charges) and `hn_south_flora_a` (`bio_filament`, 3 charges) on the South Landing (`z ~ 9.0`, clear of all keepout rects) lets players harvest timber, bio-filament, and craft `Restorative Broth` or `Basic Capture Capsule` from minute 1 even when Lumen is set to `WORK`!
- **Player benefit**: Smooths the first 10 minutes without removing the drive to push east into Quarry Pit and Seeded Frontier.
- **Relevant code or data files**: `scripts/world/harvest_controller.gd` (`WORLD_NODES`), optionally `data/definitions/tuning_1b.json` (verify `tests/unit/test_game_state_1b.gd` first!).
- **Implementation complexity**: **S (Small)**.
- **Potential conflict with Guardian work (`4W-01B`)**: **NONE**.
- **Required tests**: Verify all existing 1B/4J node & keepout tests pass and South Landing nodes are harvestable with `ShortcutGate` closed.

#### R-09 [`P3 polish`] — Early Healing Onboarding Tip, Ship Cabin Rest Option & `[O]` Survival Visibility (**F3**)
- **Current behavior**: No tip ever mentions healing or `restorative_broth`; Ship Cabin does not restore HP; `restorative_broth` is absent from `[O] -> Survival`.
- **Proposed behavior**:
  1. Add an auto-tip `"first_damage"` in `ExperienceState` (`hp < max_hp`): `"Tip: Hurt in the field? Craft Restorative Broth (1 Lumina Sap + 1 Bio Filament) in [O] Survival or [Esc] Sandbox Armory, or rest at the Ship Clone Bay [E]."`
  2. Expose the 4 survival supplies (`restorative_broth`, `mineral_drink`, `abyssal_supply_pack`, `companion_feed_pack`) inside `[O] Crafting Workbench -> Survival` (calling `s4s.craft_batch_supply(sid, 1, bag, locker)`) **in addition** to `[Esc] -> Sandbox Armory`, and auto-slot `restorative_broth` into the first empty Quickbar slot when crafted for the first time!
  3. *(Optional Owner Choice)* Add an `[E] Rest at Clone Bay (Restore HP)` interaction on `Level/Ship/CloneBay` when `player.hp < player.max_hp` inside the Ship Cabin (`15 s` cooldown, out of combat).
- **Player benefit**: Makes healing discoverable in 1 click inside the standard `[O]` crafting key instead of a hidden pause-menu sub-tab, and auto-binds the first crafted broth to the Quickbar.
- **Relevant code or data files**: `scripts/game/experience_state.gd`, `scripts/ui/phase4j_ui.gd`, `scripts/game/sandbox_state_4s.gd`.
- **Implementation complexity**: **S–M (Small–Medium)**.
- **Potential conflict with Guardian work (`4W-01B`)**: **NONE** (Clone Bay interactable optional in Wave 4).
- **Required tests**: Unit + UI test crafting `restorative_broth` from `[O] -> Survival`, verifying auto-Quickbar assignment and `"first_damage"` tip trigger.

#### R-10 [`Design enhancement`] — Consistent Survival Needs Activation & Clarity (**F5, F4-Altar**)
- **Current behavior**:
  1. `ForestRoute` hunger/thirst stay frozen forever unless the player harvests a legacy Phase 3 River Glade point or Wetlands pollen pod (**F5**).
  2. Claiming a defeated Guardian's reward pedestal spawns the `ResonanceAltar` at the identical coordinate on the same frame, so double-tapping `[E]` accidentally triggers a full-HP Guardian rematch (`guardian_controller.gd:106-118,154-178`).
- **Proposed behavior**:
  1. Start `ForestRoute.started = true` consistently once `opening_done == true` (or after `180 s` of planet exploration outside the ship, while keeping unit-test `ForestRoute.new(db)` `started = false` by default so zero Phase 1B/2/3 unit tests break!), and dim/badge the HUD `Food / H2O` bars as `"Suit Reserve"` until `started == true`.
  2. Offset `ResonanceAltar` by `+2.6 m` from the reward pedestal position and enforce a `1.5 s` post-claim cooldown before `guardian_altar` accepts `[E]` *(defer to post-`4W-01B` since `guardian_controller.gd` is actively edited by `4W-01B`!)*.
- **Player benefit**: Makes `Explorer / Standard / Hardcore` survival pacing coherent regardless of initial exploration direction and prevents accidental boss rematches.
- **Relevant code or data files**: `scripts/game/game_state_1b.gd`, `scripts/ui/hud_1b.gd` *(defer `scripts/world/guardian_controller.gd` until after `4W-01B` merges)*.
- **Implementation complexity**: **S (Small)**.
- **Potential conflict with Guardian work (`4W-01B`)**: **NONE** for `ForestRoute` trigger; **HIGH** if touching `guardian_controller.gd` before `4W-01B` merges (explicitly defer altar offset until post-`4W-01B`!).
- **Required tests**: Verify `test_game_state_1b.gd` and `test_forest_route.gd` remain 100% green while field exploration activates needs consistently after opening completion.

---

## 2. Recommended Tuning Values Summary

| Parameter / Recipe | Current Value (`0cdb173`) | Recommended `4W-03B` Value | Rationale |
|---|---|---|---|
| `tuning_1b.json` -> `flashlight.start_s` | `12.0` s | **`18.0` s** *(+ `4.0 s` low-battery warning)* | Prevents blind first-run thorn deaths while keeping Battery Cells (`+25.0 s`, `40.0 s` cap) essential. |
| `GameState1B.die()` -> respawn `flashlight_charge` | Unchanged (`0.0` s if died empty) | **`maxf(flashlight_charge, 10.0)` s** | Prevents Clone-Bay-to-thorn Beacon recovery death loops. |
| `content_1b.json` -> `craft_refined_alloy_bench` | *Missing* (orphan in `resources_4j.json`) | **`3 ore_cyan + 2 basalt_core -> 1 refined_alloy`** | Unlocks Tier 2 tools & `plasma_blade` without forcing Outpost construction; keeps `Alloy Furnace` (`2 cyan + 1 basalt`) 33% more efficient. |
| `sandbox_4s.json` -> `plasma_shotgun.craft_cost` | `2 steel_plate + 3 ore_cyan + 1 battery` | **`2 refined_alloy + 2 basalt_core + 1 battery`** | Removes hidden 10 kW 4M factory gate on early close-quarters weapon. |
| `sandbox_4s.json` -> `expedition_supply_station.cost` | `3 alien_wood + 1 steel_plate` | **`4 alien_wood + 2 basalt_core`** | Lets Nomad/Explorer players place a functional field camp in minutes 5–10 without `steel_plate`. |
| `civilization_4o.json` / `SandboxState4S` -> `medpatch` | Sold for `14 cr`, inert (`0` effect) | **Consumable: `+3 HP`** (`pending_heal += 3`) | Honors `"Restores 3 HP when used (sold by healers)"`. |
| `resources_4j.json` -> `recipe_categories` | `craft_underwater_mining_tool`, `craft_advanced_oxygen_tank` | **`craft_uw_mining_tool`: `"tools"`**, **`craft_oxygen_tank`: `"equipment"`** | Fixes misfiling of underwater gear into `Components`. |
| `HarvestController.WORLD_NODES` -> South Landing | `0` 4J nodes south of `ShortcutGate` | **Add `hn_south_tree_a` (`alien_wood`, 3) & `hn_south_flora_a` (`bio_filament`, 3)** at `z ~ 9.0` | Ensures starter timber, filament, and `Restorative Broth` ingredients are reachable even when Lumen is on `WORK`. |

---

## 3. Exact Conflict-Free Execution Plan for `4W-03B`

1. **Pre-Flight Sync**:
   - Check whether `claude/starlit-phase-4w-guardian-combat` (`4W-01B`) has merged. Branch `4W-03B` from the latest integrated weapon/guardian head (`git fetch origin --prune`).
2. **Wave 1 — Pure Data & Registry Fixes (Zero `4W-01B` Overlap)**:
   - Update `data/definitions/resources_4j.json` (`craft_uw_mining_tool`, `craft_oxygen_tank` categories).
   - Add `craft_refined_alloy_bench` to `data/definitions/content_1b.json`.
   - Update `plasma_shotgun` and `expedition_supply_station` costs in `data/definitions/sandbox_4s.json`, and `flashlight.start_s = 18.0` in `data/definitions/tuning_1b.json` (verifying `test_game_state_1b.gd` expectations).
   - Add `ResourceRegistry.short_source_hint(item_id)` and recipe-category completeness check in `scripts/game/resource_registry.gd`.
3. **Wave 2 — Pure Rules & Healing Fixes (Zero `4W-01B` Overlap)**:
   - Wire `medpatch` (`+3 HP`) and downed-state consumption guard (`4W0-05`) in `scripts/game/sandbox_state_4s.gd`.
   - Wire `(1.0 - guardian4r.energy_save_fraction())` into flashlight drain and `maxf(flashlight_charge, 10.0)` on respawn in `scripts/game/game_state_1b.gd`.
   - Include missing item names, quantities, and `short_source_hint()` in `GameState1B.craft()`, `SandboxState4S`, and `GuardianProgression4R` failure reasons.
   - Add `"first_damage"` contextual tip in `scripts/game/experience_state.gd`.
4. **Wave 3 — Crafting UI, Dismantle Refund & South Landing Nodes (Zero `4W-01B` Overlap)**:
   - Update `scripts/ui/main_menu_overlay.gd` to show explicit material `have/need` costs on all `Sandbox Armory` and `Guardian Arsenal` rows and add `"Dismantle (100% Refund)"` buttons for placed 4S utilities.
   - Update `scripts/ui/phase4j_ui.gd` to show `"Where to find:"` source hints on missing ingredients, expose survival supplies (`restorative_broth`, `medpatch`, etc.) in `[O] -> Survival` + `[I] -> Use`, and auto-slot first crafted healing supply onto the Quickbar.
   - Add `hn_south_tree_a` and `hn_south_flora_a` in `scripts/world/harvest_controller.gd`, and spawn 3D `[E]` interactables for the 4 placed 4S base utilities in `scripts/world/beacon_controller_4u.gd`.
5. **Wave 4 — Localized `ForestLanding` Integration (Post-`4W-01B` or Isolated Commit)**:
   - Update `scripts/world/forest_landing.gd` (`craft_at_station()` target-first dispatch + station prefix for **F6**, `_tick_thorns()` empty-lamp toast preservation + `4.0 s` low-lamp notification for **F1**, and live `player.max_hp` refresh on 4R armor equip for `4W0-08`).
   - *(Only after `4W-01B` merges)* Offset `ResonanceAltar` `+2.6 m` and add `1.5 s` post-claim guard in `scripts/world/guardian_controller.gd`.
6. **Wave 5 — Regression & Fresh-Save QA Suite**:
   - Add `tests/unit/test_early_progression_4w03b.gd` and run full `tests/run_tests.gd`, `tests/qa/test_fresh_progression_4v3_qa.gd`, and `tools/qa/parallel_4w03a/playtest_fresh_30m_4w03a.gd`.
