# STARLiT — Phase 4J Crafting, Inventory, Codex & Processing Machines (`CRAFTING-4J.md`)

> Complete guide to the Phase 4J Inventory (`[I]`), Crafting Workbench (`[O]`), Resource Codex (`[J]`), and 3 Outpost Processing Machines (`Material Processor`, `Alloy Furnace`, `Bio Reactor`).

---

## 1. Modal UI Suite (`scripts/ui/phase4j_ui.gd`)

All three panels share a single responsive `CanvasLayer` (`layer = 18`) anchored to `[6%..94%] x [7%..91%]`, tested cleanly at `960x540`, `1280x720`, and `1920x1080`:

- **Input Isolation**: Opening any panel sets `player.ui_modal_open = true`, cancels pending orders, blocks world LMB/RMB clicks & WASD movement, and restores cursor visibility. Pressing `Esc` or the active hotkey restores exploration cleanly.
- **Hotkeys**:
  - **`[I]` Inventory**: Displays Explorer Bag (`used / max slots`), Ship Locker stock, and Equipped Tools (`Tier 1–3` with speed multipliers). Supports **category filters** (`All`, `Minerals`, `Botanical`, `Xenobiology`, `Processed`, `Tools`), **sorting** (`Name`, `Rarity`, `Count`), crisp icons, and a full item detail pane.
  - **`[O]` Crafting Workbench**: Organizes all recipes into 6 categories (`Tools`, `Equipment`, `Survival`, `Construction`, `Components`, `Pet Gear`). Displays live `have / need` counts drawn across **Bag + Ship Locker**, `OWNED` badges on unlocked tools/upgrades, and atomic `Craft` buttons. The `Construction` tab lists all 7 Outpost modules and launches Build Mode `[B]` directly on the chosen machine.
  - **`[J]` Resource Codex**: Tracks `Discovered / 19` resources. Undiscovered resources display a darkened silhouette and biome habitat hint only; harvesting, looting, or collecting a processed resource unlocks its full Codex entry once (with a toast) and persists in SaveV3 `"resources_4j.codex_discovered"`.

---

## 2. Phase 4J Crafting Recipes

All crafting in `GameState1B.craft()` is **100% atomic**: if any ingredient is missing or the Explorer Bag has insufficient space for stackable outputs, zero items are deducted.

| Recipe ID | Category | Output | Ingredients (Bag + Ship Locker) | Effect |
| --- | --- | --- | --- | --- |
| `craft_cutting_tool` | Tools | Basic Cutting Tool (T1) | 2 Alien Wood + 1 Basalt Core | Tier 1 Cutting (`1.0x`) |
| `craft_basic_harvester` | Tools | Basic Bio Harvester (T1) | 2 Bio Filament + 1 Alien Wood | Tier 1 Harvester (`1.0x`) |
| `craft_reinforced_mining_tool` | Tools | Reinforced Mining Tool (T2) | 2 Refined Alloy + 2 Basalt Core + 2 Alien Wood | Tier 2 Mining (`1.45x`, unlocks **Cavern Prism**) |
| `craft_energy_cutter` | Tools | Energy Cutter (T2) | 2 Refined Alloy + 2 Lumina Sap + 2 Bio Filament | Tier 2 Cutting (`1.50x`) |
| `craft_plasma_extractor` | Tools | Plasma Extractor (T3) | 3 Refined Alloy + 2 Cavern Prism + 2 Crystal Fragment | Tier 3 Mining (`1.90x`) |
| `craft_advanced_bio_harvester` | Tools | Advanced Bio Harvester (T3) | 2 Refined Alloy + 2 Abyssal Resin + 2 Luminous Tissue | Tier 3 Harvester (`1.85x`) |
| `craft_treated_timber` | Components | Treated Timber | 3 Alien Wood | Workbench fallback milling |
| `craft_fiber_weave` | Components | Fiber Weave | 3 Bio Filament | Workbench fallback weaving |
| `craft_bio_fuel_cell` | Components | Bio-Fuel Cell | 2 Lumina Sap + 2 Spore Dust | Fuels Power Unit (`+90s`) |
| `craft_spore_ration` | Survival | Trail Ration | 2 Spore Dust + 1 Bio Filament | Restores Hunger & Thirst |

All Phase 1B–4H recipes (`Battery Cell`, `Trail Ration`, `Explorer Bag Expansion 3->5 slots`, `Diving Gear`, `Guardian Weapons/Armor`, `Pet Gear`) remain accessible inside their respective Crafting Workbench categories as well as their legacy Ship/Outpost stations.

---

## 3. Industrial Base Processing Machines (Outpost Expansion)

Phase 4J expands Phase 4H Outpost Building (`[B]`, keys `[1-7]` / `[Tab]`) with 3 industrial processing machines, integrated with OBB footprint validation, keep-out zones (including `cave_mouth` at `(46, -0.5)`), Power Unit 7.5m linkage, off-chunk integer-ms simulation, and SaveV3 persistence:

| Key | Machine | Build Cost | Power Requirement | Recipes (`[Tab]` to switch when empty) | Cycle Time |
| --- | --- | --- | --- | --- | --- |
| `[5]` | **Material Processor** | 3 Alien Wood + 2 Basalt Core | Requires `Power Unit` (`7.5m`) | `2 Alien Wood -> 1 Treated Timber`<br>`2 Bio Filament -> 1 Fiber Weave` | 12 s |
| `[6]` | **Alloy Furnace** | 4 Basalt Core + 2 Cyan Ore | Requires `Power Unit` (`7.5m`) | `2 Cyan Ore + 1 Basalt Core -> 1 Refined Alloy`<br>`1 Violet Ore + 1 Basalt Core -> 1 Refined Alloy` | 15 s |
| `[7]` | **Bio Reactor** | 2 Alien Wood + 2 Lumina Sap + 2 Bio Filament | **Autonomous** (`1.5x` speed boost when linked to `Power Unit`) | `1 Lumina Sap + 1 Spore Dust -> 1 Bio-Fuel Cell`<br>`1 Luminous Tissue + 1 Bio Filament -> 1 Bio-Fuel Cell` | 14 s |

### 3.1 Machine Operation & Safety Rules
- **Controls**:
  - **`[E]`**: Collects finished output if `output_units > 0`; otherwise loads 1 input batch (from Bag + Ship Locker, up to `4` queued batches).
  - **`[C]`**: Always loads 1 input batch even when finished output is waiting.
  - **`[Tab]`**: Cycles active recipe (blocked while input/output/progress is non-zero so no materials are ever lost).
  - **`[U]`**: Dismantles and refunds full build materials (blocked while input batches or output units remain inside).
- **Power Unit Synergy**:
  - `Power Unit` accepts `Battery Cell` (`+60s`) or **`Bio-Fuel Cell` (`+90s`)**.
  - Idle machines (0 input batches or full output `4/4`) consume **zero** power.
  - Powered machines pause cleanly (`status = "no_power"`) when power runs out and resume exact integer-ms progress when recharged.
  - `Bio Reactor` runs autonomously so players can synthesize `Bio-Fuel Cells` even from a depleted outpost without soft-locking power.
- **Off-Chunk & Save Persistence**:
  - `OutpostState.tick_ms()` runs identically whether the player stands beside the outpost, explores Seeded Frontier chunks, or dives in Luminous Cavern.
  - SaveV3 stores exact `recipe_idx`, `input_batches`, `output_units`, `output_item`, and integer `progress_ms`.
