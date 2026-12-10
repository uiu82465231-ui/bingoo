# STARLiT — Phase 4S Functional Base Building (`FUNCTIONAL-BASE-BUILDING.md`)

## 1. Five Functional Base Utility Stations (`SandboxState4S.placed_utilities`)
Supports Expedition Camps, Creature Outposts, Industrial Bases, Defensive Bases, and Research Outposts without forcing large factory footprints:
Since 4W-03B the four non-beacon stations appear in the world (placeholder boxes, `utility_controller_4s.gd`):
[E] use, [C] take stored materials back (supply station), [U] dismantle with a full refund. No station restores HP
and `power_w` is not drawn from any grid.

1. **`expedition_supply_station`** (Expedition Camp, 8 storage slots): compact field hub & nearby-crafting storage.
2. **`equipment_rack`** (Expedition Camp, 6 storage slots): opens the Loadout Presets in the field (weapons are not stored items).
3. **`repair_terminal`** (Industrial Base, 5 W): recharges weapon energy; spends a Repair Kit on a damaged defense within 10 m.
4. **`exploration_beacon`** (Expedition Camp): persistent compass/minimap return waypoint.
5. **`guardian_trophy_display`** (Research Outpost): showcases attuned Planet Guardian holograms (`0/3`–`3/3` via `trophy_display_summary()`) **without duplicating Unique Cores**.

## 2. Five Visual Style Themes & Safe Demolition
- Themes (`set_base_theme()`): `industrial_metal`, `reinforced_alloy`, `dark_composite`, `biolum_crystal`, `warm_nav` (preserves colliders & footprints).
- `dismantle_utility()` atomically refunds **100% of build cost + every item stored inside** back to Bag/Ship Locker with zero item loss.
