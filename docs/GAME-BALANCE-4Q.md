# STARLiT Phase 4Q — Game Balance & Tuning Summary

## Difficulty Profiles (`Phase2AState.DIFFICULTIES`)
Implemented 3 unified difficulty profiles using a single central multiplier (`Phase2AState.survival_drain_mult()`):

| Profile | Survival Drain Mult | Pet Death Rule | Target Audience | Verified 60s Hunger (from 80.0) |
|---|---:|---|---|---:|
| **Explorer** | `0.5x` | Standard recovery | Exploration & base-building focus | `74.0` |
| **Standard** | `1.0x` | Standard recovery | Balanced core experience (default) | `68.0` |
| **Hardcore** | `1.5x` | Permanent pet loss if left down | High-stakes survival challenge | `62.0` |

## Key Balance Adjustments (Before vs After)
1. **Spaceship Power Room**: Maintained at `+180 kW` (`+38 kW` surplus across full 11-room + 10-component vessel) so full modular ships never brown out.
2. **Research UI Ergonomics**: Moved all ready-to-start research nodes into a top `READY TO START` group so players never scroll past 21 locked aerospace nodes to launch ready research.
3. **Inventory Management**: Added exact-conservation `sort_stacks()`, `merge_stacks()`, `split_stack()`, `transfer_item_to()`, and `deposit_all_to()` to reduce late-game bag micromanagement.
4. **Raid Structural Damage & Repair**: Wired `DefenseState.damage_construction()` and powered `defense_repair_station` auto-healing (`+4 HP/s` within `6 m`) to cover Phase 4P structural walls/pillars alongside Phase 4O defense turrets.
