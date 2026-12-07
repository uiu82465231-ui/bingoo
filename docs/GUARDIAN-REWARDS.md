# STARLiT — Phase 4R Guardian Rewards & Repeatable Rematch System (`GUARDIAN-REWARDS.md`)

## 1. Two-Layer Reward Architecture
Phase 4R separates **Unique First-Clear Milestones** from **Repeatable Crafting Materials** so players can farm all 15 Guardian recipes without ever duplicating unique Cores or breaking progression:

### Layer A — First-Clear Victory (One-Time Unique + Starter Materials)
Claiming a Guardian's First-Clear Core Pedestal (`[E]`):
1. Awards the unique **Guardian Core** (`brood_core`, `crystal_core`, or `abyssal_core`).
2. Permanently sets `guardian4r.attuned[gid] = true` (automatically migrated for legacy saves via `sync_legacy_attunement()` without double-dropping Cores).
3. Awards deterministic **First-Clear Material Bundle** (3 Shards + 2 of each secondary material).

### Layer B — Resonance Altar Rematch (Repeatable Farming, Zero Core Duplication)
Once a Guardian's first-clear pedestal is claimed, a glowing biome-tinted **Resonance Altar** (`kind = "guardian_altar"`) manifests at the arena center:
- Press **`[E]`** at the Altar to awaken a **Rematch Guardian** (`is_rematch = true`).
- Defeating the Rematch Guardian increments `rematch_clears[gid]`, despawns the boss, and arms `rematch_pending[gid]` on the Altar.
- Press **`[E]`** at the Altar to claim the deterministic **Rematch Material Bundle** (2 Shards + 1 of each secondary material).
- **Bag-Full Overflow Safety**: `_grant_items()` fills bag slots first and automatically routes any overflow directly to the Ship Cargo Locker so rewards are **never lost**.
- **Anti-Duplication Guarantee**: Rematch encounters NEVER award duplicate unique Guardian Cores.

## 2. The 12 Guardian Materials
| Guardian | Primary Shard | Secondary Materials |
| --- | --- | --- |
| **Vespara** (Spore Jungle) | `brood_shard` | `sovereign_carapace`, `resonant_bio_tissue`, `venom_gland` |
| **Kryolith** (Crystal Highlands) | `titan_shard` | `resonant_crystal`, `titan_heart_fragment`, `reinforced_mineral_plate` |
| **Neravoss** (Crystal Abyss) | `abyssal_shard` | `leviathan_scale`, `pressure_membrane`, `abyssal_resonance_tissue` |
