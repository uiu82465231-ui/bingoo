# STARLiT — Phase 4S Inventory QOL & 6-Slot Quickbar (`INVENTORY-QUICKBAR.md`)

## 1. Six-Slot Reference-Only Quickbar (`QuickbarPanel`)
- Rendered cleanly at bottom-center above the control hint strip (`QuickbarSlot_0..5` + `QuickbarSwap`), automatically hidden whenever modal menus/maps open and refreshed ONLY on `s4s.rev` changes (zero per-frame overhead, zero HUD overlap across `800×600..1920×1080`).
- **Strict Reference Ownership**: Quickbar slots store only `item_id` references — never duplicate or own stacks! Consuming, moving, or selling an item immediately reflects on the Quickbar.
- Clicking a weapon slot equips it as Primary; clicking a supply slot consumes 1 unit from Bag/Locker; clicking `Swap` swaps Primary/Secondary weapons.

## 2. Favorites & Protected Items (`protected_items`)
- Players can mark items as Favorite (`toggle_favorite`) or Protected (`toggle_protected`).
- `deposit_unprotected_to_locker()` preserves all protected items in the player's Bag during bulk transfers while cleanly moving unprotected loot to the Ship Cargo Locker.
