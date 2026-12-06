# STARLiT Phase 4Q — Companion & Creature Balance

## Verified Companion Ecosystem (Phase 4E / 4L / 4L-II / 4M)
- **Taming & Bonding Loop**: RMB Scan -> Feed -> Tame (`[Y]`) -> Set Active Companion (`[H]`) -> Bond & XP progression.
- **Evolution & Breeding**: 6 branching species trees (`evolution_tree` in `creatures_4l.json`), deterministic egg incubation & genetic inheritance across SaveV3 reloads (`companions_4l`, `companions_4l2`), stable creature UID preserved through evolution.
- **Creature Labor Roles**: Hauler (`Transporter`), Operator (`Processor Assistant`), Supplier (`Miner`), Researcher (`Research Assistant`), and Base Guard (`Defense`), with clear HUD/UI states (`Working`, `Transporting`, `Researching`, `Resting`, `Hungry`, `Downed`, `No Accessible Target`).
- **Environmental Compatibility**: Preserves STARLiT's core rule requiring environmental gear (Spore Rebreather, Aquatic/Oxygen support, Cave Light) for non-native habitats, surfaced clearly in Companion UI and Cockpit Star Map travel checks.
- **Difficulty Interaction**: Explorer & Standard use non-destructive pet recovery (Stasis Pod); Hardcore preserves permanent pet loss when left down.
