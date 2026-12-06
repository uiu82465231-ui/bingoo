# STARLiT Phase 4Q — Combat, Bosses & Base Defense Balance

## Control & Targeting Integrity
- **WASD**: Movement / Swim / Drive / Fly
- **RMB**: Target Lock (enemy, creature, resource node); clicking empty ground unlocks without ordering movement.
- **LMB**: Attack / Mine / Fire; **Space**: Dash; **E**: Contextual Interact / Harvest.
- **Input Safety (`BUG-4Q-02`)**: System modifier chords (`Alt`, `Ctrl`, `Meta` — including `Win+Shift+S`, `Alt+Shift`, `Alt+Tab`) are gated out of gameplay input, and window focus loss (`NOTIFICATION_APPLICATION_FOCUS_OUT`) clears active orders immediately.

## Boss Progression (4 First Planet Encounters)
1. **Vespara, The Brood Sovereign** (West Forest Brood Sanctuary) -> `vespara_core`
2. **Kryolith, The Crystal Titan** (Crystal Highlands) -> `kryolith_core`
3. **Neravoss, The Abyssal Leviathan** (Crystal Abyss Underwater) -> `neravoss_core`
4. **AETHRON, The Forgotten Sentinel** (Underground L-5) -> `aethron_core` (Ancient Technology Core — non-consumed milestone)

All 4 bosses feature telegraph warnings, phase transitions, exposed weak-point windows (`1.75x` damage), and HUD boss bar status readouts (`Hud1B.refresh_boss`).

## Base Defense & Raid Structural Integrity
- Preserves all 7 Raid phases (`IDLE` -> `WARNING` -> `APPROACH` -> `ASSAULT` -> `RETREAT` -> `RECOVERY` -> `COMPLETED`) and Hotfix 4O strict reload validation.
- Phase 4Q connects `DefenseState.damage_construction()` (with Shield Generator 50% absorption) and `defense_repair_station` auto-repair to Phase 4P structural construction (`ConstructionState`).
