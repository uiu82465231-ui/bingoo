# STARLiT — Phase 4S Equipment & Loadout Presets (`EQUIPMENT-LOADOUT.md`)

## 1. Three Customizable Loadout Presets (`SandboxState4S.loadouts`)
- Ships with 3 named presets (**Exploration**, **Combat**, **Underwater**) editable via `save_loadout(idx, label)` and applied via `apply_loadout(idx, bag, locker, busy)`.
- **Reference-Only Ownership**: Presets store references (`primary`, `secondary`, `armor`, `modules`), never duplicate items.
- **Safety & Conservation Guards**:
  - Rejects switching while `busy` (attacking, mining, or crafting).
  - Pre-validates that every referenced weapon, armor, and Suit Module is still owned/available in storage before mutating state; reports exact missing item if unavailable.
  - Swaps up to 2 Suit Modules atomically via `GuardianProgression4R.unequip_module()` / `equip_module()` with exact **1:1 item conservation** (0 dupes, 0 loss).

## 2. Live Equipment Comparison
- `SandboxState4S.compare_weapons(current_id, selected_id)` computes real-time `dps_delta`, `range_delta`, `energy_delta`, `armor_pen_delta`, and `special` directly from `sandbox_4s.json` and displays them inline on the **Weapons (7)** tab of `MainMenuOverlay`.
