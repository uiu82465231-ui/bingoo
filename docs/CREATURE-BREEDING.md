# Creature Breeding & Genetics (Phase 4L + 4L-II)

- Needs a breeding place: the 4L workbench **Breeding Habitat Kit** (installed at the ship) **or** the
  4L-II **Breeding Habitat** outpost module (Build Mode). Either one enables breeding
  (`CompanionState.breeding_ready()`).
- Where to start it: at the ship, or within 4 m of a built Breeding Habitat module on the same level
  (`CompanionController.can_breed_here()`). Anywhere else the reason is "Breed at the ship or beside a
  Breeding Habitat".
- Two compatible creatures (`breeding_rules.compatible`), both at the maturity level, alive, not downed or
  already breeding, plus the breeding food from the bag. Both parents go to BREEDING for `breeding_s` (120 s).
- Decided at the start and saved (reload cannot re-roll): offspring species (either parent), inherited
  traits (each parent trait 50 %, 15 % mutation, max 3).
- The egg keeps `parentage` (both ids) and a `variant` 0–3 fixed when the egg is created.
- Hatching (incubator with battery energy; aquatic/thermal eggs need the module — the Advanced Incubator
  carries both) creates the instance with `generation = max(parent generation) + 1` (wild-born = 0,
  capped by `breeding_generation_max`), the egg's variant and traits.
- Breeding tab: pair buttons show generation `a -> b`, inheritable traits in the tooltip and the reasons a
  pair cannot breed yet.
