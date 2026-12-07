# STARLiT — Discovery System (Phase 4T)

Rules: `ExplorationState4T` (`state.exp4t`); scene: `ExplorationController4T`; per-chunk markers:
`FeatureBuilder4T.discovery_marker` (mint shard, dim when recorded).

## Types (12)

Abandoned Expedition Cache, Ancient Inscription (flashlight), Rare Mineral Deposit (Tier-2 mining from tier 2),
Hidden Cave Entrance, Guardian Trace (clue only), Creature Habitat, Lost Equipment, Ancient Technology Fragment,
Waterfall Passage, Scenic Overlook, Weather Bloom (rain or spore wind), Research Specimen.

## Flow

1. Within 6 m the point is **seen**: toast "Discovered: <name>", map + minimap pip, Field Journal line (codex text).
2. Tools and companions reveal from further away: Survey Drone scan (16 m, all types), Crystal Ore Sonar
   (minerals, caves, tech), Root Flora Pulse (specimens, blooms, habitats), Lantern Cave Flare (inscriptions,
   caves, lost gear), Strider Hunter Mark (traces, habitats), Expedition Pack Surge (caches, overlooks) - 24 m.
3. **E** claims: the reward goes to the bag; what does not fit stays **pending** at the point (partial pickup),
   claim again later. A discovery is recorded once; a second E gives nothing.
4. Rewards by tier (distance from the gate: 1 near, 3 far). Never a Guardian Core or Guardian material.

## Persistence (SaveV3 `exploration_4t`)

`claimed`, `pending`, `seen`, `shortcuts`, `waypoints`, `active_waypoint`, `suppressed`, `next_waypoint`,
`feature_version`, `migrated`, `version`. Strict validation: unknown keys, duplicate or foreign ids, pending
and claimed together, non-positive counts, bad waypoint coordinates / layers / styles, a feature version ahead of
the build all reject the whole save (running game and file untouched).

The six Phase 4Q caches now have world markers (`discovery_4q`) and claim through `ExperienceState`.
