# STARLiT — Underground Survival, Hazards & Equipment (Phase 4K)

## 1. Environmental Hazards by Layer

Underground survival simulation runs inside `UndergroundState.tick()` on gameplay delta and **pauses automatically** whenever a modal UI panel (`[I]`, `[O]`, `[J]`, `[M]`) is open.

| Layer | Hazard Type | Meter & Threshold | Mitigation Options |
|---|---|---|---|
| **L-1 Luminous Caverns** | Darkness | Flashlight battery drain | `flashlight` (`[F]`), `enhanced_explorer_lamp` (50% slower drain), `portable_light_beacon` |
| **L-2 Ancient Root Network** | Toxic Spore Gas (`spore_gas`) | `gas_exposure` (`0..100`, damage above `100`) | `portable_air_filter` / `advanced_air_filter`, `air_purifier`, `underground_shelter`, safe alcoves |
| **L-3 Subterranean Wetlands** | Submerged Oxygen Depletion | `ug_oxygen` (`100..0` while diving `[V]`) | Glowing `O2 Vents` (rapid refill), `[N]` `emergency_oxygen_canister` (instant 100% refill), `underground_shelter` |
| **L-4 Abyssal Mineral Depths** | Extreme Thermal Heat (`thermal_heat`) & Volcanic Gas (`volcanic_gas`) | `heat_exposure` & `gas_exposure` (`0..100`) | `thermal_protection_module`, `advanced_air_filter`, `underground_shelter`, `air_purifier`, Cooled Miner Refuge |
| **L-5 Forgotten Civilization** | Thin Deep Atmosphere | Slow ambient O2 drift (`0.25/s`) | `emergency_oxygen_canister` (`[N]`), `underground_shelter`, return via Elevator/Shaft |

## 2. Underground Exploration Equipment (6 Craftable Items)

Craftable in the `[O]` Crafting Workbench (Equipment / Survival / Tools categories) using atomic Bag + Ship Locker material deduction:

| Equipment ID | Recipe ID | Key Inputs | Gameplay Effect |
|---|---|---|---|
| `portable_air_filter` | `craft_portable_air_filter` | 2 Bio Filament, 2 Spore Dust, 1 Alien Wood | Neutralizes L-2 Toxic Spore Gas buildup |
| `enhanced_explorer_lamp` | `craft_enhanced_explorer_lamp` | 2 Lumina Sap, 2 Cyan Ore, 1 Basalt Core | Reduces flashlight battery drain by **50%** underground & surface |
| `thermal_protection_module` | `craft_thermal_protection_module` | 2 Refined Alloy, 1 Abyssal Resin, 2 Shed Shell | Protects against L-4 Extreme Thermal Heat |
| `advanced_air_filter` | `craft_advanced_air_filter` | 1 Fiber Weave, 2 Luminous Tissue, 1 Cavern Prism | Full protection against both L-2 Spore Gas and L-4 Volcanic Gas |
| `emergency_oxygen_canister` | `craft_emergency_oxygen_canister` | 1 Bio Filament, 1 Cyan Ore | Consumable item — press `[N]` anytime underground to refill `ug_oxygen` to `100%` |
| `deep_mining_upgrade` | `craft_deep_mining_upgrade` | 2 Refined Alloy, 2 Cavern Prism, 2 Basalt Core | Accelerates destructible wall excavation speed by **`1.35x`** |

## 3. Contextual HUD & Multilayer Navigation

- **Contextual `UndergroundPanel` (`Hud1B`)**: Automatically appears on the left HUD stack **only while underground**, displaying:
  - Current Layer & Depth (`L-4 · Abyssal Mineral Depths · -160m`)
  - Underground Oxygen bar (`0..100%`)
  - Live Atmosphere / Hazard alert (`Clear`, `TOXIC GAS %`, `EXTREME HEAT %`, or `LOW O2`)
  - Equipped Underground Gear badges + `[N]` Canister count + `[M]` Map hint
- **Tactical Minimap (`MinimapWidget`)**:
  - Renders Fog-of-War explored rooms (`explored_rooms`), corridors, water pools, intact destructible walls (amber), Surface/Up Exit (mint + guide arrow), Next Layer shaft (violet), Vertical Shortcut (cyan), and Underground Outpost markers.
  - Footer displays `[Cave L-X] -XXm · Exit XXm`.
- **Multilayer Underground Map Modal (`[M]` in `Phase4JUI`)**:
  - Dedicated 4th tab alongside `[I]` Inventory, `[O]` Crafting, and `[J]` Codex.
  - Select any layer `L-1..L-5` to inspect explored vs `???` Fog-of-War rooms, intact vs broken walls, outposts, elevator network count, and L-5 Ruins / Aethron / Core progression.
