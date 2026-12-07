# STARLiT — Phase 4S Creature Utility & Persistent Companion Cargo (`CREATURE-UTILITY.md`)

## 1. Six Species Active Abilities (`SandboxState4S.use_companion_ability`)
Each Phase 4L/4L-II species carries a distinct active utility with cooldown, range, same-layer validation, and persistent cargo capacity:

| Species | Active Ability | Cooldown | Range | Cargo Slots | Live Gameplay Effect |
| --- | --- | ---: | ---: | ---: | --- |
| **Moss Shellback** | Shell Bulwark | 18 s | 6 m | **6** | Grants `+25%` damage reduction shield for `8 s` |
| **Prism Crawler** | Crystal Ore Sonar | 14 s | 22 m | 4 | Detects unharvested mineral/crystal nodes on same layer |
| **Root Weaver** | Root Flora Pulse | 15 s | 18 m | 4 | Detects harvestable alien flora & boosts gathering |
| **Lantern Stalker** | Lantern Cave Flare | 16 s | 20 m | 4 | Illuminates caves & reveals nearby hostile targets |
| **Hollow Grazer** | Expedition Pack Surge | 16 s | 8 m | **8** | High-capacity pack mount + `10 s` movement surge |
| **Shard Strider** | Strider Hunter Mark | 14 s | 24 m | 4 | Tracks enemies/Guardians & grants `+25%` damage mark (`8 s`) |

## 2. Persistent Companion Cargo (`companion_cargo`)
- Stored per `unique_creature_id` in SaveV3 `"sandbox_4s"`.
- `deposit_to_companion()` and `withdraw_from_companion()` enforce exact **1:1 item conservation** and species slot limits; cargo persists cleanly when switching Active Companions, recalling, or reloading SaveV3.
