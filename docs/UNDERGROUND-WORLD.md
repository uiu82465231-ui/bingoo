# STARLiT — Underground World Architecture (Phase 4K)

## 1. Vertical World Architecture (6 Isolated Elevation Layers)

STARLiT expands Verdant Moon downward into **5 playable Underground Layers** below the Surface (`y = 0.0`), separated by **40.0m vertical elevation bands** to guarantee strict physics, collision, water, raycast, navigation, lighting, and UI isolation.

| Layer ID | Short | Biome Name | Depth | Elevation (`y`) | Primary Theme & Role |
|---|---|---|---|---:|---|
| `surface` | Surface | Verdant Moon Surface | `0m` | `0.0` | Ship Hub, Landing Clearing, River Glade, Wetlands, Crystal Highlands, Seeded Frontier, Cave Mouth at `(46, 0, -0.5)` |
| `underground_l1` | `L-1` | Luminous Caverns | `-40m` | `-40.0` | Entry cavern preserving exact legacy `CaveState.CHAMBER_RECT` (`[-10..14, -14..6]`) plus 3 procedural wings behind destructible walls |
| `underground_l2` | `L-2` | Ancient Root Network | `-80m` | `-80.0` | Giant subterranean root halls, bioluminescent spore chambers (`spore_gas` hazard), cuttable root barriers, Lumina Sap sanctuary |
| `underground_l3` | `L-3` | Subterranean Wetlands | `-120m` | `-120.0` | Underground emerald lakes with local `[V]` swimming/diving, glowing O2 vents, aquatic fauna, shortcut shaft back up to L-1 |
| `underground_l4` | `L-4` | Abyssal Mineral Depths | `-160m` | `-160.0` | Extreme thermal magma vein halls (`thermal_heat` & `volcanic_gas`), Tier-3 Reinforced Alien Wall vaults, Cooled Miner Refuge & Express Surface Shortcut |
| `underground_l5` | `L-5` | Forgotten Civilization | `-200m` | `-200.0` | Ancient alien builder complex (6 signature rooms: Ancient Archive, Power Switches, Energy Conduit, Sealed Vault, Guardian Hall, Relic Sanctum) + **AETHRON — The Forgotten Sentinel** miniboss |

## 2. Single-Active-Layer Streaming & Isolation

- `UndergroundController` (`scripts/world/underground_controller.gd`) instantiates **only the currently active underground layer** under `layer_root`.
- Switching layers or returning to Surface frees the previous `layer_root` immediately (`queue_free()`), keeping GPU draw calls, active physics bodies, and static RAM strictly bounded (verified across 3 full `Surface -> L-1..L-5 -> Surface` loops: `2,846 -> 2,854` nodes, `+0.3 MB` RAM).
- `CaveController.cavern_root` and `HarvestController.cave_root` are active **only** on `underground_l1`, ensuring legacy Wave 2 & Phase 4J L-1 content works unchanged without bleeding into `L-2..L-5`.
- `OutpostController` filters placed structures strictly by `layer_id == active_layer()`, and `HarvestController.sync_loot_nodes()` filters world loot pods by elevation (`absf(drop.y - active_y) < 12.0`).
- `PlayerController.water_float_y()` checks surface `water_areas` only when `layer_base_y > -10.0`, preventing surface rivers/ponds from bleeding into underground layers.
- `PlayerController._update_aim()` and `ClickOrders` clear any target whose elevation differs by `> 8.0m`.

## 3. Destructible Terrain & Excavation (5 Wall Types)

| Wall Type | Hardness (Hits) | Required Tool | Yield | Behavior |
|---|---:|---|---|---|
| `soft_sediment` | 2 | Tier 1 Mining | `basalt_core` x1 | Starter excavation wall opening L-1 East Crystal Alcove |
| `basalt_wall` | 3 | Tier 1 Mining | `basalt_core` x1 | Dense volcanic rock guarding L-1 West Secret, L-3 & L-4 side passages |
| `crystalline_barrier` | 4 | Tier 2 Mining | `cavern_prism` x1 | Heavy crystal seam gating L-1->L-2 descent & L-3/L-4 deep vaults |
| `ancient_root_barrier` | 3 | Tier 2 Cutting | `root_fiber` x2 | Interwoven subterranean root barrier in L-2 Ancient Root Network |
| `reinforced_alien_wall` | 5 | Tier 3 Mining | `obsidian_alloy` x1 | Ancient reinforced alloy bulkhead guarding L-4 Deep Prism Fault & L-5 passages |

- **Real Solid Blocking**: Every `DestructibleWall` owns a `StaticBody3D` on physics layer 1 until broken; on destruction its collider is disabled and hidden permanently (`SaveV3` `underground_4k.destroyed_walls`).
- **Full-Bag Safety**: If the Explorer's bag is full on the breaking strike, exact yield is persisted as a world `creature_loot` pod (`loot_wall_<id>`) at the wall's position so zero items are lost.
- **Speed Scaling**: Excavation duration scales with tool tier speed and accelerates an additional `1.35x` with the **Deep Mining Upgrade**.

## 4. L-5 Forgotten Civilization & AETHRON Miniboss

1. **Ruins Exploration & Puzzle Loop**:
   - Inspect ancient lore consoles (`ruins_log`) and artifacts (`ruins_artifact`).
   - Activate both **Ancient Power Switches** (`l5_switch_a`, `l5_switch_b`) and repair the **Ancient Energy Conduit** (`2 Proto-Tech Fragments`) to unseal the **Sealed Vault Door** (`ruins_vault_opened`).
2. **AETHRON — The Forgotten Sentinel** (`scripts/world/aethron_boss.gd`):
   - **780 HP** boss encounter in Guardian Hall (`y = -200.0`), compatible with RMB Target-Lock, LMB ShotResolver hitscan, and the HUD `BossPanel`.
   - **Mechanics**: Telegraphed **Energy Beam**, **Shockwave**, **Summon Defense Drones**, **Energy Shield Phase** (reduces incoming shot damage to ~25%), and **Core Weak-Point Exposure** (`1.75x` damage window).
   - **Permanent Reward**: Defeating Aethron persists `aethron_defeated = true` in SaveV3 (does not respawn after reload) and raises the glowing **Ancient Technology Core** pedestal (`ancient_technology_core`).

## 5. Underground Infrastructure & 2-Way Mining Elevator

Pressing `[B]` while underground switches Build Mode to the **7 Underground Infrastructure Modules** (`OutpostState.UG_MODULE_ORDER`):

1. `portable_light_beacon` — 13m cavern illumination & minimap/map waypoint.
2. `underground_shelter` — 10.5m hazard Safe Zone, `[E]` Rest (+100% HP/O2) & Deposit, `[C]` Withdraw (6 slots).
3. `air_purifier` — Neutralizes Toxic Gas & Extreme Heat within 10.5m (boosted to **15.0m** when linked to a powered `underground_power_relay`).
4. `reinforced_support` — Heavy mining strut for marking and bracing corridors.
5. `mining_elevator` — Unlocks fast 2-way vertical travel between Surface and every discovered Underground Layer (`[Tab]` cycle destination, `[E]` travel).
6. `emergency_supply_locker` — 6-slot subterranean staging locker (`[E]` Deposit, `[C]` Withdraw).
7. `underground_power_relay` — Subterranean power core (`+60s` Battery / `+90s` Bio-Fuel Cell) powering nearby machines on the same `layer_id`.

## 6. Underground Resources (13 New Items)

Registered across `data/definitions/content_1b.json` and `data/definitions/resources_4j.json` (with full 15-field metadata & Resource Codex `[J]` entries):
- **L-1/L-2**: `cave_crystal_dust`, `mycelium_cluster`, `root_fiber`, `deep_cavern_prism`
- **L-3/L-4**: `dense_mineral_core`, `thermal_crystal`, `obsidian_alloy`, `void_alloy`
- **L-5 & Ruins**: `relic_core`, `ancient_circuit`, `alien_memory_crystal`, `proto_tech_fragment`, `ancient_technology_core`
