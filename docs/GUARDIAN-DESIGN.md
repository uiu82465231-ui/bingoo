# STARLiT — Phase 4G: Planet Guardian Design Document

## 1. Architecture Overview

Phase 4G introduces **3 Planet Guardians** on Verdant Moon (`forest_planet`) built on a shared, reusable combat architecture wired directly into the F5 main scene (`scenes/world/forest_landing.tscn`):

| Layer | File | Responsibility |
| --- | --- | --- |
| **Definitions** | `data/definitions/guardians_4g.json` | Boss HP, phase thresholds, attack patterns, telegraphs, weak-point multipliers (`1.75x`), weapon tiers (`30 / 52 / 85`), armor tiers (`+2 / +4 Max HP`), and Next Sector (`cinder_spire`) |
| **Content & Crafting** | `data/definitions/content_1b.json` | 6 boss materials (`chitin_plate`, `venom_sac`, `titan_shard`, `crystal_plate`, `leviathan_scale`, `deepwater_crystal`), 4 upgrade tools (`weapon_t2`, `weapon_t3`, `armor_t1`, `armor_t2`), and 4 Ship Cargo Locker crafting recipes |
| **Pure Rules & SaveV3** | `scripts/game/guardian_state.gd` | Progression tracking (`discovered`, `scanned`, `defeated`, `reward_claimed`), unique Guardian Core collection, Codex BBCode rendering, Weapon/Armor tier math, Ship Navigation Core activation, strict SaveV3 validation & pre-4G migration |
| **Reusable Boss Controller** | `scripts/world/guardian_boss.gd` | 10-state FSM (`DORMANT`, `AWAKENING`, `PATROL`, `COMBAT`, `TELEGRAPH`, `ATTACKING`, `RECOVERING`, `ENRAGED`, `DEFEATED`, `RESETTING`), 3 combat phases (`100–70%`, `70–35%`, `35–0%`), telegraphed attack warnings, weak-point damage window (`1.75x`), arena boundary leashing, clean reset & defeat lifecycle |
| **World Manager** | `scripts/world/guardian_controller.gd` | Spawns/syncs all 3 Guardians across base & streamed chunks, manages unique Core reward pedestals, Drone scanning of Kryolith, Crystal Abyss Oxygen Vent (`35 O2/s`), and closest-engaged Boss HUD feed |
| **UI & Star Map** | `scripts/ui/hud_1b.gd`, `scripts/world/phase2b_controller.gd` | `BossPanel` (title, phase, HP bar, telegraph / weak-point banner with zero-overlap Toast offset) + Star Map **Guardian Codex** (`0/3` → `3/3 Cores`) and `[C]` Ship Navigation Core activation |

---

## 2. The 3 Planet Guardians

### 2.1 Vespara, The Brood Sovereign
- **Arena**: Brood Sanctuary — West Forest (`(-14.5, 0.0, -10.2)`, leash rect `(-18.5, -13.5, 9.0, 7.5)`)
- **HP**: `600` (Recommended Weapon Tier 1+)
- **3 Combat Phases**:
  1. **Phase 1 — Territorial Defense** (`100%–70%`): Venom Lunge & acid arc bursts.
  2. **Phase 2 — Swarm Awakening** (`70%–35%`): Faster lunge cadence + brood pressure.
  3. **Phase 3 — Brood Frenzy** (`35%–0%`): Enraged multi-lunge & high-speed pursuit.
- **Weak Point**: Exposed venom abdomen during `RECOVERING` window after lunge/burst (`1.75x` damage). Emberling clears nearby thorns; Lumen illuminates dark telegraphs.
- **Unique Rewards**: `brood_core` (Guardian Core 1/3), `chitin_plate ×2`, `venom_sac ×2`.

### 2.2 Kryolith, The Crystal Titan
- **Arena**: Crystal Highlands Overlook (`(53.0, 0.0, -10.5)`, streamed chunk `CrystalHighlands`, leash rect `(44.5, -16.5, 15.0, 11.0)`)
- **HP**: `900` (Recommended Weapon Tier 2 + Armor Tier 1)
- **3 Combat Phases**:
  1. **Phase 1 — Armored Titan** (`100%–70%`): Heavy Crystal Slam & shockwave charges.
  2. **Phase 2 — Shattered Core** (`70%–35%`): Exposed dorsal core windows after ground slams.
  3. **Phase 3 — Resonant Overload** (`35%–0%`): Enraged prism surge + rapid slam recovery loops.
- **Weak Point & Drone Synergy**: Flying the Survey Drone (`[G]`) within `9.0 m` of Kryolith scans its crystal carapace, unlocking its weakness entry in the Guardian Codex and breaking armor resistance.
- **Unique Rewards**: `crystal_core` (Guardian Core 2/3), `titan_shard ×2`, `crystal_plate ×2`.

### 2.3 Neravoss, The Abyssal Leviathan
- **Arena**: Crystal Abyss — Underwater (`(54.0, 0.0, -72.0)`, streamed chunk `CrystalAbyss`, `underwater_only: true`, leash rect `(44.5, -80.5, 19.0, 15.0)`)
- **HP**: `1200` (Recommended Weapon Tier 3 + Pressure-Resistant Suit + Advanced Oxygen Tank)
- **3 Combat Phases**:
  1. **Phase 1 — Abyss Patrol** (`100%–70%`): Bioluminescent rush & deepwater sweep.
  2. **Phase 2 — Deepwater Vortex** (`70%–35%`): High-speed underwater vortex lunges.
  3. **Phase 3 — Leviathan Surge** (`35%–0%`): Enraged abyssal charge cycles with exposed gill core recovery windows.
- **Underwater Survival Integration**:
  - **Crystal Abyss Oxygen Vent** at `(48.0, 0.0, -68.5)` refills player oxygen at `+35 O2/s` with rising cyan bubble bursts while standing within `2.8 m`.
  - If the player surfaces or goes down, Neravoss cleanly transitions to `RESETTING`.
- **Unique Rewards**: `abyssal_core` (Guardian Core 3/3), `leviathan_scale ×2`, `deepwater_crystal ×2`.

---

## 3. Gear & Planet Progression Loop

1. **Weapon Tiers** (crafted at Ship Cargo Locker):
   - **Tier 1 (Starter)**: `30` base damage (`52.5` on weak point).
   - **Tier 2 (`craft_weapon_t2`)**: `52` base damage (`91.0` on weak point) — requires `chitin_plate ×2`, `venom_sac ×1`, `ore_cyan ×2`.
   - **Tier 3 (`craft_weapon_t3`)**: `85` base damage (`148.75` on weak point) — requires `titan_shard ×2`, `crystal_plate ×1`, `aqua_crystal ×2`.
2. **Armor Tiers** (crafted at Ship Cargo Locker):
   - **Tier 1 (`craft_armor_t1`)**: `+2` Max HP — requires `chitin_plate ×2`, `ore_violet ×2`.
   - **Tier 2 (`craft_armor_t2`)**: `+4` Max HP — requires `crystal_plate ×2`, `leviathan_scale ×1`.
3. **Planet Completion**:
   - Defeating all 3 Guardians and claiming their unique pedestals (`brood_core`, `crystal_core`, `abyssal_core`) unlocks `[C] Activate Nav Core` in the Ship Cockpit Star Map (`[E]`).
   - Activating the Ship Navigation Core sets `nav_core_activated = true` and unlocks **Next Sector: Cinder Spire** (`cinder_spire`), persisted in SaveV3.

---

## 4. Visual Asset Production

Generated via `tools/art/paint_phase4g_guardians.py` in Semi-Pixel HD-2D with true alpha transparency and additive glow maps (`assets/sprites/guardians/`, 38 PNGs):
- 6 animation poses × 2 maps (base + `_glow`) for each Guardian (`idle_01`, `idle_02`, `telegraph`, `attack`, `enraged`, `defeated`) = 36 sprites.
- `guardian_core_pedestal.png` + `guardian_core_pedestal_glow.png` = 2 sprites.


---

## Phase 4R Enhancements — Telegraph Rings, Weapon Synergies & Repeatable Rematch

1. **Readable Ground Attack Telegraph Rings**:
   - `GuardianBoss._enter_state(BossState.TELEGRAPH)` now spawns biome-colored expanding ground telegraph rings (`ActionJuice.spawn_telegraph_ring`): crimson-magenta for **Vespara**, violet for **Kryolith**, and cyan for **Neravoss**.
2. **Real-Effect Guardian Weapon Synergies**:
   - `GuardianBoss.take_hit()` integrates `GuardianProgression4R` weapon damage bonuses, Suit Module damage multipliers (`mod_damage`), Crystal Resonance weak-point multipliers, Tidal Pulse underwater damage multipliers, and live **Venom Pulse Rifle DoT ticks** (`-N VENOM` 3D popups every `0.5s` for `3.0s`).
3. **Resonance Altar & Repeatable Rematch Loop**:
   - After a Guardian's First-Clear Core Pedestal is claimed, `GuardianController` spawns a glowing **Resonance Altar** (`kind = "guardian_altar"`) at the arena center.
   - Interacting (`[E]`) starts a live **Rematch Encounter** (`is_rematch = true`). Defeating the Rematch boss arms repeatable Guardian Materials at the Altar with **bag-first -> locker overflow** recovery and **strict zero unique-Core duplication**.
4. **Role Separation with AETHRON**:
   - Verdant Moon's 3 core **Planet Guardians** are **Vespara**, **Kryolith**, and **Neravoss**. **AETHRON** (L-5 Forgotten Civilization) remains an optional ancient underground miniboss.
