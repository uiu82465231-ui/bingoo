# STARLiT — Phase 4R Gameplay Feel & Action Juice (`GAMEPLAY-FEEL-4R.md`)

## 1. Design Philosophy
STARLiT is a **Single-Player Open-World Space Survival Sandbox** where every core action — movement, harvesting, combat, telegraph reading, companion support, and base/ship upgrades — must feel immediate, crisp, and readable in **Oblique 2.5D Semi-Pixel HD-2D** on both PC and WebGL.

## 2. Combat & Telegraph Readability
- **Ground Attack Telegraph Rings** (`ActionJuice.spawn_telegraph_ring` in `scripts/forest/action_juice.gd`, triggered in `GuardianBoss._enter_state(BossState.TELEGRAPH)`):
  - **Vespara (Spore Jungle)**: Crimson-magenta ring (`Color(1.0, 0.22, 0.56)`) expanding across the impact zone before charge/swipe attacks.
  - **Kryolith (Crystal Highlands)**: Harmonic violet ring (`Color(0.68, 0.36, 1.0)`) warning of seismic crystal shockwaves.
  - **Neravoss (Crystal Abyss)**: Bioluminescent cyan ring (`Color(0.24, 0.90, 1.0)`) telegraphing abyssal vortex rushes.
- **Floating Combat & Status Feedback** (`ActionJuice.spawn_floating_text` & `GuardianBoss._spawn_status_popup`):
  - Hit damage numbers clearly distinguish normal hits, `WEAK!` critical windows, `ARMOR` mitigation, and live `-N VENOM` damage-over-time ticks from the **Venom Pulse Rifle**.
- **Hit Sparks & Recovery Windows**:
  - Weak-point hits emit golden impact bursts; every boss telegraph resolves into a readable `RECOVERING` punish window (`weak_point_open = true`).

## 3. Harvesting & Resource Feedback
- **Floating `+N <Resource>` Popups**: `HarvestController._tick_harvest()` spawns rising 3D floating text directly above harvested trees, flora, rocks, and mineral veins alongside element-colored particle bursts and synthesized SFX.
- **Real Tool Speed & Yield Feel**:
  - Equipping **Resonance Mining Drill** (`+50%` mining speed) or **Harmonic Mining Module** (`+30%`) visibly shortens `MiningAction` duration down to a snappy floor of `180 ms`.
  - Equipping **Bio Harvester Upgrade** (`+35%` flora speed, `+1` bio yield) immediately increases both harvest tempo and floating `+N` quantities.

## 4. Controls & Input Responsiveness
- **WASD / Arrow Keys**: Direct responsive movement across surface, wetlands, caves, underwater diving, rover, and scout drone.
- **RMB Target Lock**: Cleanly locks onto creatures, bosses, and harvestable ore/flora nodes; clicking empty ground releases lock.
- **Zero Movement Soft-Locks**: Closing `MainMenuOverlay` or cancelling harvest actions always restores `player.movement_locked = false` (except while down/respawning).
