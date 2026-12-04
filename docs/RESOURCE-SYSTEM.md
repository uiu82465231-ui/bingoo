# STARLiT — Phase 4J Resource System Architecture (`RESOURCE-SYSTEM.md`)

> Unified data-driven resource registry, biome/depth/seed world distribution, harvesting mechanics, tool tiers 1–3, and persistent creature loot for **STARLiT (Godot 4.7.2, GL Compatibility)**.

---

## 1. Architecture Overview

Phase 4J introduces a single data-driven source of truth for all gatherable, looted, and processed resources so future planets and tiers can add resources purely through JSON definitions:

| Layer | File | Responsibility |
| --- | --- | --- |
| **Registry Data** | `data/definitions/resources_4j.json` | Defines all 19 registered resources (12 new Phase 4J raw/loot/alloy resources + 3 processed components + 4 core resources), 7 tools (Tiers 1–3), 10 creature loot tables, and recipe categories. |
| **Registry Loader & Validator** | `scripts/game/resource_registry.gd` (`ResourceRegistry`) | Parses, validates duplicate IDs / missing fields / ContentDB item & PNG icon existence, and provides biome, tool, and loot lookups. |
| **Pure Rules & Persistence** | `scripts/game/harvest_state.gd` (`HarvestState`) | Owns `owned_tools`, `node_deltas` (charges + integer-ms respawn timers), `loot_drops` (stable `loot_id`, claimed flag, integer-ms respawn), `codex_discovered`, tool tier checks, speed multipliers, and SaveV3 `"resources_4j"` serialization. |
| **World Node** | `scripts/forest/harvest_node.gd` (`HarvestNode`) | Unified `Interactable` for cuttable trees, mineable basalt rocks, glowing flora/mushrooms, and crystal/prism veins. Renders intact vs stump/rubble states and updates solid `StaticBody3D` colliders dynamically on deplete/respawn. |
| **World Controller** | `scripts/world/harvest_controller.gd` (`HarvestController`) | Spawns handcrafted biome resource clusters & landmarks across Surface, Luminous Cavern (`y = -40`), and Underwater zones; runs timed harvesting loop (with WASD/damage cancellation); manages persistent Creature Loot pods. |
| **Seeded Frontier** | `scripts/game/frontier_state.gd` + `scripts/world/frontier_controller.gd` | Generates deterministic `fh_<cx>_<cz>_<i>` `HarvestNode`s per biome chunk strictly clear of roads, curved ponds, Cave Mouth, and Rover corridors; freed automatically on chunk unload. |

---

## 2. Complete Resource Catalog (Phase 4J)

### 2.1 The 12 New Phase 4J Resources

| `item_id` | Display Name | Category | Rarity | Stack | Source | Biomes | Required Tool | Base Time | Respawn |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `alien_wood` | Alien Wood | Botanical | Common | 6 | Cuttable Alien Trees | Giant Root Forest, Landing Clearing | Tier 1 Cutting | 650 ms | 60 s |
| `basalt_core` | Basalt Core | Raw Mineral | Common | 4 | Basalt Rock Outcrops | Crystal Highlands, Luminous Cavern, Landing Clearing | Tier 1 Mining | 720 ms | 70 s |
| `bio_filament` | Bio Filament | Botanical | Common | 6 | Glowing Flora & Glowfin | Bioluminescent Wetlands, Giant Root Forest, Shallow Glow Reef | Tier 1 Harvester | 450 ms | 45 s |
| `lumina_sap` | Lumina Sap | Botanical | Uncommon | 4 | Glowing Lumina Trees | Giant Root Forest, Bioluminescent Wetlands | Tier 1 Cutting | 780 ms | 65 s |
| `cavern_prism` | Cavern Prism | Raw Mineral | Rare | 3 | Luminous Cavern Prism Veins | Luminous Cavern (`y = -40`) | **Tier 2 Mining** | 900 ms | 90 s |
| `shed_shell` | Shed Shell | Xenobiology | Uncommon | 4 | Moss Shellback & Underwater Shellback | Bioluminescent Wetlands, Shallow Glow Reef, Abyssal Root Caverns | Tier 1 Harvester | 500 ms | 55 s |
| `chitin_plate` | Chitin Plate | Xenobiology | Uncommon | 4 | Cave Lantern Stalkers, Cavern Relics & Vespara | Luminous Cavern, Landing Clearing | Tier 1 Harvester | 550 ms | 75 s |
| `spore_dust` | Spore Dust | Botanical | Common | 6 | Alien Mushroom Clusters | Giant Root Forest, Landing Clearing | Tier 1 Harvester | 420 ms | 40 s |
| `luminous_tissue` | Luminous Tissue | Xenobiology | Uncommon | 4 | Wetland Moth, Cavern Moth & Abyss Manta | Bioluminescent Wetlands, Luminous Cavern, Crystal Abyss | Tier 1 Harvester | 480 ms | 50 s |
| `crystal_fragment` | Crystal Fragment | Raw Mineral | Uncommon | 6 | Crystal Clusters, Shard Striders & Crystal Guardian | Crystal Highlands | Tier 1 Mining | 680 ms | 60 s |
| `abyssal_resin` | Abyssal Resin | Xenobiology | Rare | 4 | Deep Underwater Pods & Abyssal Lantern Stalker | Shallow Glow Reef, Abyssal Root Caverns, Crystal Abyss | Tier 1 Harvester | 750 ms | 80 s |
| `refined_alloy` | Refined Alloy | Processed | Rare | 4 | Alloy Furnace (Smelted) | Base Outpost | None (Machine) | 15 s / ingot | — |

### 2.2 Processed Intermediates & Core Resources in Codex

- **Processed Components**: `treated_timber` (Material Processor), `fiber_weave` (Material Processor), `bio_fuel_cell` (Bio Reactor, fuels Power Unit `+90s`).
- **Core Planetary Resources**: `ore_cyan`, `ore_violet`, `wetland_pollen`, `ancient_alloy`.

---

## 3. Biome Distribution & Environmental Landmarks

Every starter resource (`alien_wood`, `basalt_core`, `bio_filament`, `spore_dust`, `lumina_sap`) is placed around the Landing Clearing so players can harvest from minute 1 with starter Tier 1 tools, while higher-tier materials incentivize exploration across biomes, underground layers, and deep underwater zones:

1. **Landing Clearing / Starter Woods**: 7 handcrafted nodes strictly clear of Ship Hull/Ramp, Rover Bay, Drone Cradle, Lookout Return Ramp, and Forest Pond.
2. **Giant Root Forest — *"Root Hollow Grove"***: Alien Wood, Lumina Sap, Spore Dust, Bio Filament.
3. **Bioluminescent Wetlands — *"Glow-Moss Pool"***: Bio Filament, Lumina Sap, Shed Shell, Wetland Moths (`luminous_tissue`).
4. **Crystal Highlands — *"Crystal Spire Outcrop"***: Basalt Core, Crystal Fragment, Crystal Guardian (`crystal_fragment`).
5. **Luminous Cavern (`y = -40`) — *"Prism Cavern Shelf"***: Tier-2 `cavern_prism` veins, Basalt Core, Chitin Plate, Cave Lantern Stalkers (`chitin_plate`), Cavern Moths (`luminous_tissue`).
6. **Underwater Regions (Shallow Glow Reef / Abyssal Root Caverns / Crystal Abyss)**: Shed Shell, Abyssal Resin, Luminous Tissue, plus aquatic species drops (`Glowfin`, `Shellback`, `Lantern Stalker`, `Abyss Manta`).
7. **Seeded Frontier (Procedural Chunks)**: Each full chunk generates 2–3 deterministic biome-specific `HarvestNode`s (`fh_<cx>_<cz>_<i>`), guaranteed clear of the main Rover road (`z ∈ [2.0..8.0]`), Cave Mouth (`46, -0.5`), Rover north-lane (`x ∈ [38.5..43.5]`), and curved wetland ponds (`pond_radial > 1.18`).

---

## 4. Harvesting Rules & Tool Progression (Tiers 1–3)

### 4.1 Interaction Contract
- **RMB** on any `HarvestNode` or `creature_loot` locks it cleanly without walking, displaying overhead tags such as `[ CUT · Alien Wood (3/3) ]`, `[ MINE · Cavern Prism · Needs T2 Mining ]`, or `[ LOOT · Shed Shell ]`.
- **LMB** (when locked & in range) or **[E]** begins timed harvesting (`MiningAction`), scaled by `harvest_time / tool_speed_multiplier`.
- **Safe Cancellation**: Pressing `WASD`, taking damage, or leaving range before the strike cancels immediately with zero charge loss.
- **Full-Bag Protection**: If the Explorer Bag lacks space for the output item, harvesting is refused upfront with a clear toast and zero charges are consumed.
- **Depletion & Collider Transitions**:
  - Alien/Lumina Trees switch to `harvest_tree_stump.png` and shrink their solid trunk collider (`0.40m -> 0.24m`).
  - Basalt Outcrops & Crystal/Prism veins switch to `harvest_rock_rubble.png` and lower/shrink their collider (`0.44m -> 0.16m`).
  - Flora dims & scales down.
  - All nodes regenerate deterministically via integer-ms timers in `HarvestState.tick_ms()`.

### 4.2 Tool Progression Matrix

| Tool ID | Name | Family | Tier | Speed Multiplier | Unlocks |
| --- | --- | --- | --- | --- | --- |
| `mining_tool` | Basic Mining Tool | `mining` | 1 | `1.00x` | Cyan/Violet Ore, Basalt Core, Crystal Fragment (Starter) |
| `cutting_tool` | Basic Cutting Tool | `cutting` | 1 | `1.00x` | Alien Wood, Lumina Sap (Starter) |
| `basic_harvester` | Basic Bio Harvester | `harvester` | 1 | `1.00x` | Bio Filament, Spore Dust, Xenobiology (Starter) |
| `reinforced_mining_tool` | Reinforced Mining Tool | `mining` | 2 | `1.45x` | **Cavern Prism** extraction + 45% faster mining |
| `energy_cutter` | Energy Cutter | `cutting` | 2 | `1.50x` | 50% faster timber & Lumina Sap cutting |
| `plasma_extractor` | Plasma Extractor | `mining` | 3 | `1.90x` | Rapid Tier 3 extraction on all mineral & prism veins |
| `advanced_bio_harvester` | Advanced Bio Harvester | `harvester` | 3 | `1.85x` | Rapid Tier 3 xenobiology & resin collection |

---

## 5. Creature Loot & Zero-Duplication Contract

1. Every `WildlifeBody` carries a deterministic `stable_loot_id` (e.g., `loot_fw_fw_0_0_0`, `loot_cave_cave_stalker_a`, `loot_uw_ShallowGlowReef_glowfin_0`).
2. When a creature reaches `0 HP`:
   - Collision layer is set to `0`, body hides, AI/damage stops immediately, and any RMB lock on it auto-clears.
   - `HarvestController.on_wildlife_defeated()` registers one record in `HarvestState.loot_drops[loot_id]` (`claimed = false`) and spawns a glowing `harvest_loot_pod.png` interactable (`kind = "creature_loot"`).
3. If the Explorer Bag is full, the loot pod remains in the world and in SaveV3 (`claimed = false`).
4. Collecting via `[E]` or `RMB + LMB` transfers the loot atomically, marks `claimed = true`, unlocks the Resource Codex entry, and removes the pod.
5. Reloading, chunk unloading/re-entering, or planet travel checks `is_creature_defeated(loot_id)` and `loot_drops.has(loot_id)` — preventing any respawn or duplicate loot until the integer-ms `respawn_ms` timer finishes.

---

## 6. Extending the Registry in Future Phases

To add a new resource in Phase 5+:
1. Add its item definition (`id`, `name`, `kind`, `max_stack`) to `data/definitions/content_1b.json`.
2. Add its full 15-field metadata entry to `data/definitions/resources_4j.json` (and optional `creature_loot` / `recipe_categories` entries).
3. Place a transparent Semi-Pixel HD-2D icon at `assets/sprites/resources_4j/icon_<item_id>.png`.
4. Place a `HarvestNode` in a biome or Frontier table. `ResourceRegistry.validate_against_db()` automatically verifies integrity in CI.
