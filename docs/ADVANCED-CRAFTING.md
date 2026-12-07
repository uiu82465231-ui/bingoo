# STARLiT — Phase 4S Batch Crafting, Nearby Storage & Recipe Pinning (`ADVANCED-CRAFTING.md`)

## 1. Atomic Batch Crafting (`1 / 5 / 10 / Max`)
- `max_craftable_supply(sid, bag, locker, nearby_storages, reserved)` computes the exact atomic batch limit.
- `craft_batch_supply(sid, qty, ...)` validates total ingredient availability and output storage space BEFORE mutating any inventory, then deducts atomically in order: **Bag -> Ship Locker -> Nearby Storage**.

## 2. Nearby Storage Crafting (`18.0 m` Radius, Layer-Safe, Reservation-Safe)
- `nearby_storages(player_pos, layer, 18.0)` includes only placed utility storages on the **same underground/surface layer** within `18.0 m`.
- **Reserved Item Exclusion**: Any items reserved by Cargo Drones or Companion labor (`reserved: Dictionary`) are strictly excluded from craftable counts and atomic deduction.

## 3. Recipe Pinning & Bounded History
- Players can pin up to 4 recipes (`pin_recipe` / `unpin_recipe`) tracked live by `pinned_tracker()` showing required, owned, and missing materials.
- `craft_history` stores the most recent 12 batch crafts (`CRAFT_HISTORY_MAX = 12`) to keep SaveV3 compact.
