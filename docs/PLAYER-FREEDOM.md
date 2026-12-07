# STARLiT — Phase 4R Player Freedom & Playstyles (`PLAYER-FREEDOM.md`)

## 1. Official Game Identity & Priority Weights
STARLiT is a **Single-Player Open-World Space Survival Sandbox** built around player agency:
| Pillar | Target Weight | Role in Player Progression |
| --- | --- | --- |
| Exploration & Discovery | **25%** | Biomes, clues, landmarks, caves, underwater abyss |
| Resource Gathering & Crafting | **20%** | Multi-tier tools, 6 swappable modules, 15 Guardian recipes |
| Combat & Planet Guardians | **20%** | 3 Planet Guardians (`Vespara`, `Kryolith`, `Neravoss`) + repeatable Rematches |
| Base Building & Industry | **15%** | Supportive crafting, power grid, optional automation |
| Creatures & Companions | **15%** | Exploration allies, combat buffs, aquatic harnesses, optional labor |
| Farming & Food | **5%** | Supportive stamina/food rations without mandatory grind |

## 2. Four Valid, Unforced Playstyles
1. **Explorer-First**: Follow 3 **Guardian Exploration Clues** (`clue_vespara_web`, `clue_kryolith_fault`, `clue_neravoss_scale`), chart biomes, clear all 3 Planet Guardians, and activate the Ship Guardian Energy Capsule **without ever building a large automated factory**.
2. **Combat / Hunter-First**: Focus on Guardian boss fights, Resonance Altar Rematches, and forging high-tier weapons/armor (**Venom Pulse Rifle**, **Crystal Resonance Lance**, **Titan Guard Armor**, **Overclocked Damage Module**).
3. **Companion-Focused**: Tame and empower alien companions with **Companion Bio Harness** (`+30%` combat damage, `+25%` stamina) and **Abyssal Companion Suit** (full aquatic & pressure safety so companions follow underwater).
4. **Builder / Industry-First**: Build vertical factories, power grids, and modular ship rooms at your own pace using **Peaceful** or **Relaxed** raid modes, then leverage **Advanced Bio Reactor Core**, **Crystal Grid Amplifier**, **Resonant Capacitor Array**, and **Cryo-Abyssal Machine Cooler** when ready.

## 3. Base Raid Frequency Modes (Settings -> `Menu_set_raid_mode`)
Controlled via `GuardianProgression4R.raid_mode` and persisted in SaveV3 `"guardians_4r"`:
- **`peaceful`**: `DefenseState` skips automatic raids (`raid_interval_mult = 0.0`). Ideal for pure exploration, cozy building, and boss hunting without base interruption.
- **`relaxed`**: `2.0x` raid cooldown interval for occasional light defense tests.
- **`standard`** *(default)*: `1.0x` baseline balanced raid pacing.
- **`high`**: `0.6x` cooldown interval for players seeking frequent turret/defense action.

> **Important Invariant**: Changing `raid_mode` NEVER corrupts an already-active raid or invalidates SaveV3 raid history.

## 4. Open Sandbox After Main Goal
Activating the **Ship Guardian Energy Capsule** (`+120 kW` / `+500 kJ`) marks the planet's central power milestone while keeping the entire world, Guardian Rematches, modular ship building, companion breeding, and optional `AETHRON` L-5 ancient miniboss completely open for endless play.
