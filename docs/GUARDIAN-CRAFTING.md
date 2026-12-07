# STARLiT — Phase 4R Guardian Crafting & 15 Real-Effect Recipes (`GUARDIAN-CRAFTING.md`)

Every Guardian recipe in `data/definitions/guardians_4r.json` is gated by permanent Guardian Attunement (defeating that Guardian at least once) and applies a **verifiable live gameplay effect** — zero cosmetic-only placeholders.

## 1. Vespara Family (Brood / Biological — 5 Recipes)
| ID | Name | Slot | Cost | Live Gameplay Effect |
| --- | --- | --- | --- | --- |
| `brood_carapace_armor` | Brood Carapace Armor | Armor | 2 Brood Shard, 1 Sovereign Carapace, 1 Bio Tissue | `-22%` damage taken, `+3` Max HP, `+35%` bio resist |
| `venom_pulse_weapon` | Venom Pulse Rifle | Weapon | 2 Brood Shard, 2 Venom Gland | `+16` shot dmg, `+8/s` Venom DoT (3s), `+10%` fire rate |
| `bio_harvester_upgrade` | Bio Harvester Upgrade | Tool | 1 Brood Shard, 2 Bio Tissue | `+35%` flora/tree harvest speed, `+1` bonus bio yield |
| `companion_bio_harness` | Companion Bio Harness | Companion | 1 Brood Shard, 1 Carapace, 1 Bio Tissue | `+30%` companion combat dmg, `+25%` stamina |
| `advanced_bio_reactor` | Advanced Bio Reactor Core | Industry | 2 Brood Shard, 1 Venom Gland, 2 Bio Tissue | `+25%` power output on Bio-Fuel Generators |

## 2. Kryolith Family (Crystal / Tectonic — 5 Recipes)
| ID | Name | Slot | Cost | Live Gameplay Effect |
| --- | --- | --- | --- | --- |
| `crystal_resonance_weapon` | Crystal Resonance Lance | Weapon | 2 Titan Shard, 2 Resonant Crystal | `+24` shot dmg, `+25%` weak-point damage bonus |
| `titan_guard_armor` | Titan Guard Armor | Armor | 2 Titan Shard, 2 Mineral Plate, 1 Heart Frag | `-32%` damage taken, `+5` Max HP (`-5%` speed trade-off) |
| `resonance_mining_module` | Resonance Mining Drill | Tool | 2 Titan Shard, 1 Crystal, 1 Mineral Plate | `+50%` rock & ore mining speed |
| `crystal_power_upgrade` | Crystal Grid Amplifier | Industry | 2 Titan Shard, 1 Heart Frag, 1 Crystal | `+25%` power output on Crystal Resonance Generators |
| `advanced_energy_storage` | Resonant Capacitor Array | Industry | 2 Titan Shard, 2 Resonant Crystal | `+25%` industrial battery bank capacity |

## 3. Neravoss Family (Abyssal / Hydrodynamic — 5 Recipes)
| ID | Name | Slot | Cost | Live Gameplay Effect |
| --- | --- | --- | --- | --- |
| `abyssal_pressure_suit` | Abyssal Pressure Suit | Armor | 2 Abyssal Shard, 2 Leviathan Scale, 1 Membrane | `-25%` dmg, `+4` Max HP, full deep-pressure immunity, `+25%` swim speed |
| `tidal_pulse_weapon` | Tidal Pulse Cannon | Weapon | 2 Abyssal Shard, 1 Scale, 1 Resonance Tissue | `+20` shot dmg, `+35%` underwater dmg bonus, `+15%` fire rate |
| `abyssal_rebreather` | Abyssal Rebreather | Tool | 1 Abyssal Shard, 2 Pressure Membrane | `-50%` underwater & subterranean O2 drain |
| `pressure_companion_gear` | Abyssal Companion Suit | Companion | 1 Abyssal Shard, 1 Membrane, 1 Scale | Full underwater/pressure safety for active companions (`+20%` defense) |
| `industrial_cooling_module` | Cryo-Abyssal Machine Cooler | Industry | 2 Abyssal Shard, 2 Resonance Tissue | `+15%` processing speed on smelters & fabricators |

## 4. UI Access & Equipment Swapping
- Open **`[Esc] -> Guardian Arsenal, Suit Modules & Ship Energy Capsule`** (`MainMenuOverlay` screen `"guardians"`).
- Forged weapons and armors auto-equip on creation and can be freely swapped anytime (`select_guardian_equipment()`). Tool, Companion, and Industry upgrades apply permanent passive boosts immediately upon crafting.
