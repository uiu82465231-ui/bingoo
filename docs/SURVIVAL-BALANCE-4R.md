# STARLiT — Phase 4R Survival Balance & Pacing (`SURVIVAL-BALANCE-4R.md`)

## 1. Survival Pressure vs. Player Agency
Phase 4R aligns survival mechanics with the official **5% Farming / 25% Exploration / 20% Combat / 20% Resource & Crafting** priority balance:
- **Food & Hydration**: Supportive pacing that rewards preparing simple rations before deep expeditions without turning exploration into constant hunger micromanagement.
- **Underwater Oxygen & Pressure**:
  - Baseline `UnderwaterState` O2 drain (`1.0/s`) and safe depth (`12 m` unsuited -> `26 m` rebreather -> `45 m` pressure suit) now integrate smoothly with Phase 4R gear:
  - **Abyssal Rebreather** cuts underwater & subterranean O2 drain by **50%** (`oxygen_drain_mult = 0.50`).
  - **Flux Efficiency Module** (`-25%`) and **Bio-Environment Module** (`-15%` O2 factor) stack cleanly down to a balanced floor of `0.25x` O2 drain.
  - **Abyssal Pressure Suit** grants **full deep-pressure immunity** (`pressure_immune = true`) and `+25%` swim speed.
- **Health & Armor Scaling**:
  - Starter HP (`5`) + legacy Guardian Heart boosts + Phase 4R Guardian Armor (`+3` to `+5` Max HP, `22%–32%` damage reduction, capped cleanly at `60%` total DR with Kinetic Shield Module).

## 2. Combat Time-to-Kill & Boss Pacing
- Starter Pulse Rifle deals steady baseline damage while rewarding weak-point timing (`RECOVERING` windows) and Kryolith drone scans.
- Forging Guardian weapons creates tangible power jumps without trivializing fights:
  - **Venom Pulse Rifle** (`+16` dmg + `8/s` Venom DoT for 3 s): melts Vespara rematches and high-HP targets (`~46` live hit dmg + `24` DoT per burst).
  - **Crystal Resonance Lance** (`+24` dmg + `+25%` weak-point): rewards disciplined telegraph dodging and punish windows.
  - **Tidal Pulse Cannon** (`+20` dmg + `+35%` underwater bonus): dominates Crystal Abyss and Neravoss rematches.

## 3. Raid Frequency Customization
Players control base pressure directly via **Settings -> Base Raid Frequency**:
- `peaceful` (no automatic raids), `relaxed` (`2.0x` interval), `standard` (`1.0x`), `high` (`0.6x`).
