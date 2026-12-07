# STARLiT — Phase 4S Weapon System (`WEAPON-SYSTEM.md`)

## 1. Seven Distinct Weapon Families (`data/definitions/sandbox_4s.json`)
Every weapon family has a real, distinct combat pattern executed live in `PlayerController.fire_at()` and `SandboxState4S`:

| Weapon ID | Name | Pattern | Base DMG | Interval (ms) | Range (m) | Energy | Armor Pen | Weak-Point | Special Mechanic |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| `pulse_rifle` | Pulse Rifle | `hitscan` | 24 | 240 | 14.0 | 1 | 0% | 1.25x | Balanced starter rifle |
| `plasma_shotgun` | Plasma Shotgun | `cone_spread` | 11 × 5 | 580 | 7.5 | 2 | 10% | 1.15x | 5-pellet 32° spread + falloff past 4.2m |
| `crystal_resonance_weapon` | Crystal Resonance Lance | `beam` | 48 | 460 | 19.0 | 3 | 40% | 1.65x | Long-range Guardian weak-point beam |
| `venom_pulse_weapon` | Venom Pulse Rifle | `venom_dot` | 38 | 220 | 14.5 | 2 | 15% | 1.25x | Corrosive `8/s` Venom DoT (3s refresh) |
| `arc_blaster` | Arc Blaster | `chain_arc` | 26 | 340 | 13.0 | 2 | 20% | 1.15x | Chains to up to 2 hostile targets (`-25%`/hop), never hits allies |
| `plasma_blade` | Plasma Blade | `melee_arc` | 36 | 280 | 3.4 | **0** | 30% | 1.40x | 120° melee sweep, pairs with Dash |
| `tidal_pulse_weapon` | Tidal Pulse Cannon | `hydro_pulse` | 42 | 210 | 15.0 | 2 | 25% | 1.30x | `+35%` underwater damage bonus |

## 2. Primary / Secondary Slots & Swapping
- Players equip a **Primary** and **Secondary** weapon via `SandboxState4S.equip_primary()`, `equip_secondary()`, and swap anytime via `swap_weapons()` (or Quickbar `Swap` button).
- Crafting or selecting a Guardian weapon automatically syncs with `GuardianProgression4R.active_weapon` for 100% backward compatibility.
