# Creature Evolution (branching, Phase 4L-II)

Six species have a branching tree: **Moss Shellback, Shard Strider, Lantern Stalker, Prism Crawler,
Root Weaver, Hollow Grazer**. Every other species keeps the 4L linear 3-stage path.

Each tree has three branches, two tiers each:

| Branch | Role | Typical gains |
|---|---|---|
| Combat | fighter / guard | HP, ATK, DEF, a combat skill, perks such as `taunt`, `guard_player`, `knockback` |
| Worker | base labor | work efficiency, stamina, extra jobs (Miner, Processor Assistant…), `carry_plus`, ground mounts on Shellback/Grazer |
| Exploration | scouting / travel | speed, light, aquatic/cave mounts, Research Assistant |

Moss Shellback example: **Armored Shellback → Bastion Shellback** (combat), **Terra Shellback → Titan
Excavator** (worker), **Aquatic Shellback → Tideback** (exploration; Tideback can dive with a rider).

## Rules (`CompanionState.evolution_status / evolve`)

- Tier 1 needs level 8–10 and bond 30–35; tier 2 needs level 16–18, bond 55–60 **and a built Creature
  Habitat** (`requires_module`). Costs are materials from the bag.
- Evolution happens at the ship (Evolution Chamber). The first evolution picks the branch; it is permanent
  (other branches show LOCKED in the Evolution Tree tab).
- Atomic: a refused attempt (level, bond, habitat, missing material, away from the ship) changes nothing and
  keeps the materials. Success removes exactly the chosen branch's cost.
- Identity is preserved: same `unique_creature_id`, nickname, XP, bond, parentage, traits. HP refills to
  the new maximum. History records the evolution; the species becomes EVOLVED in the codex.
- Stats: a branch tier sets `stat_mult` per stat (replaces the linear stage bonus). Skill, perks, jobs and
  mount come from the tier reached (`skill_of`, `perks_of`, `jobs_of`, `mount_of`).
- The active actor switches sprite to `assets/sprites/companions_4l2/<form_id>.png` with a burst.

## Traits

19 traits, nature traits (brave, gentle, industrious, nimble, hardy, curious, adaptable, efficient,
luminous, territorial) plus the 4L ones. Wild-born creatures get one nature trait 70 % of the time,
chosen from a hash of their id (no RNG draw: capture odds and seeded sequences are unchanged). The sum of
trait bonuses per stat is capped at ±`max_trait_bonus` (0.35). `adaptable` lowers hunger, `efficient`
lowers work stamina, `industrious` raises work.
