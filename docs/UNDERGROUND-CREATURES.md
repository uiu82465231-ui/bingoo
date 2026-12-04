# STARLiT — Underground Creatures, Boss & Phase 4L Companion Metadata (Phase 4K)

## 1. Underground Bestiary (11 New Species + Defense Drone)

All 11 new underground creatures are defined in `data/definitions/underground_4k.json`, linked to Phase 4J loot drops in `data/definitions/resources_4j.json`, rendered with transparent Semi-Pixel HD-2D sprites in `assets/sprites/underground_4k/`, and spawned as target-lockable, shootable `WildlifeBody` actors in `UndergroundController`.

| Species ID | Layer | HP | AI Behavior | Primary Loot Drop | Phase 4L Companion Role | Tameable |
|---|---|---:|---|---|---|---|
| `prism_crawler` | L-1 | 4 | Patrol / territorial chase | `cave_crystal_dust` | `light_scout` | Yes |
| `spore_mite` | L-2 | 3 | Swarm forage / flee | `mycelium_cluster` | `forager` | Yes |
| `root_weaver` | L-2 | 5 | Ambush / chase | `root_fiber` | `harvester` | Yes |
| `hollow_grazer` | L-2 | 5 | Calm forage / flee | `lumina_sap` | `pack_carrier` | Yes |
| `cave_glowfin` | L-3 | 3 | Aquatic school / flee | `luminous_tissue` | `aquatic_guide` | Yes |
| `pale_shellback` | L-3 | 6 | Armored shore patrol | `shed_shell` | `shield_bearer` | Yes |
| `blind_stalker` | L-3 | 6 | Light-averse ambush hunt (flees flashlight!) | `abyssal_resin` | `tracker` | Yes |
| `subterranean_jelly` | L-3 | 4 | Drifting aquatic pulse | `luminescent_pearl` | `oxygen_support` | Yes |
| `magma_shellback` | L-4 | 8 | Heavy thermal patrol / charge | `thermal_crystal` | `thermal_guard` | Yes |
| `obsidian_crawler` | L-4 | 7 | Aggressive mineral stalker | `obsidian_alloy` | `miner_helper` | Yes |
| `crystal_burrower` | L-4 | 7 | Fast crystal tunnel ambush | `deep_cavern_prism` | `ore_finder` | Yes |
| `defense_drone` | L-5 | 4 | Summoned by Aethron (combat drone) | `ancient_circuit` | — (boss summon) | No |

## 2. Combat & Loot Integration

- **RMB Target-Lock + LMB Hitscan**: All 11 species inherit `WildlifeBody` (layer 2 hitbox, group `"enemy"`), supporting crisp RMB target-lock and LMB weapon damage scaling from Guardian weapon tiers.
- **Persistent Creature Loot Pods**: Defeating any underground creature drops a persistent `HarvestState.loot_drops` pod snapped cleanly to that layer's elevation (`-40`, `-80`, `-120`, `-160`, `-200`), visible only on that layer and preserved across SaveV3 reloads.
- **Light-Averse AI (`blind_stalker`)**: Shining the Explorer's flashlight (`[F]`) within `5.0m` forces `blind_stalker` to recoil and flee, rewarding active underground light management.

## 3. Miniboss: AETHRON — The Forgotten Sentinel (L-5)

- **Location**: L-5 Forgotten Civilization — Guardian Hall (`y = -200.0`).
- **Stats**: `780 HP`, 2 Combat Phases, dedicated 5-pose sprite set (`aethron_{idle,telegraph,attack,shield,defeated}.png`).
- **Combat Pattern**:
  1. **Energy Beam**: High-visibility telegraph followed by high-energy line attack.
  2. **Shockwave**: Expanding radial pulse forcing dash/reposition.
  3. **Summon Defense Drones**: Spawns autonomous `defense_drone` escorts.
  4. **Energy Shield Phase**: Reduces incoming damage to ~25% (`HUD` displays `ENERGY SHIELD ACTIVE`).
  5. **Core Weak-Point Exposure**: Post-attack vulnerability window granting **`1.75x` damage** (`HUD` displays `CORE EXPOSED (1.75x DMG)`).
- **Persistence & Reward**: Permanently defeated in SaveV3 (`aethron_defeated = true`); spawns the **Ancient Technology Core** pedestal (`ancient_technology_core`).

## 4. Phase 4L Companion Readiness Schema

Every one of the 11 underground creatures includes all 6 forward-compatible Phase 4L metadata fields in `data/definitions/underground_4k.json`:
- `tameable` (bool)
- `preferred_food` (item_id)
- `temperament` (`docile` | `cautious` | `territorial` | `hostile`)
- `habitat` (biome_id)
- `companion_role` (utility specialization)
- `evolution_requirements` (structured threshold dictionary)

Verified automatically by `tests/qa/test_phase4k_qa.gd` Section A (`11/11` creatures checked).
