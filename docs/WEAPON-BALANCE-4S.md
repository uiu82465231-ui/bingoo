# STARLiT — Phase 4S Weapon Balance Metrics (`WEAPON-BALANCE-4S.md`)

## 1. Comparative Effective DPS & Role Matrix
| Weapon | Theoretical DPS | Damage / Energy | Optimal Role | Trade-Off |
| --- | ---: | ---: | --- | --- |
| **Pulse Rifle** | `100.0` | `24.0` | Early exploration, general skirmish | No armor pen or AoE |
| **Plasma Shotgun** | `94.8` (close) | `27.5` | Close-range burst & cave corridors | Sharp falloff past `4.2 m` (`11.0 -> 4.9`/pellet) |
| **Crystal Resonance Lance** | `104.3` (`172.2` weak) | `16.0` | Boss weak-point & armored Kryolith | Slower cadence (`460 ms`), highest energy (`3`) |
| **Venom Pulse Rifle** | `172.7 + 8/s DoT` | `19.0` | Sustained single-target & Vespara rematches | Requires Vespara attunement |
| **Arc Blaster** | `76.5` (single) / `176.8` (3 targets) | `13.0` (`30.0` AoE) | Multi-target crowd control (`-25%`/hop) | Lower single-target DPS than Guardian rifles |
| **Plasma Blade** | `128.6` | **Infinite (`0` energy)** | Melee Dash-cancel & zero-energy fallback | Short `3.4 m` reach |
| **Tidal Pulse Cannon** | `200.0` (`270.0` UW) | `21.0` | Crystal Abyss & Neravoss rematches | Requires Neravoss attunement |

## 2. Verification
- Distance falloff, chain decay (`26.0 -> 19.5 -> 14.6`), weak-point scaling, underwater `+35%`, zero-energy melee, and live 3D firing through `PlayerController.fire_at()` are all automated in `tests/unit/test_phase4s_sandbox.gd` and `tests/qa/test_phase4s_qa.gd`.
