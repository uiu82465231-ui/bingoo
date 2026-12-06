# STARLiT Phase 4Q — World & Environment Quality Audit

## Systematic Traversal & Seam Audit
Verified via [`tests/qa/test_phase4q_qa.gd`](../tests/qa/test_phase4q_qa.gd) and [`tests/qa/test_frontier_floor_minimap_qa.gd`](../tests/qa/test_frontier_floor_minimap_qa.gd):
- **Ship Landing Yard (`-5.9, 0.0, -1.8`)**: Solid floor, smooth boarding ramp, zero snags.
- **Frontier Gate East (`36.0, 0.0, 1.0`)**: Continuous ground mesh across chunk boundary.
- **Frontier North Seam (`40.0, 0.0, 1.0 -> z = -4.0`)**: Verified `0` fall-through after dynamic `ensure_floor_for()`.
- **Bioluminescent Wetlands Entry (`16.0, 0.0, -18.0`)**: Continuous ground + swim transition.
- **River Glade Bank (`-12.0, 0.0, 8.0`)**: Safe bank collision + water transition.
- **Multi-Level Construction (`Lv0`–`Lv3`)**: Walk on top (`y = 2.5 m`) and underneath (`y = 0.0 m`) verified with Save/Reload deck recovery.

## Deterministic Exploration Discoveries (`ExperienceState.DISCOVERY_DEFS`)
Added 6 deterministic world discovery points with stable IDs persisted in `experience_4q.discoveries` (reload-safe, zero duplicate claims):
- `cache_glade_supply` (River Glade Supply Cache)
- `specimen_wetland_spore` (Bioluminescent Research Specimen)
- `inscription_ridge_tablet` (Ancient Ridge Inscription)
- `crystal_quarry_geode` (Quarry Crystal Formation)
- `cache_frontier_explorer` (Lost Explorer Equipment)
- `inscription_l2_archive` (Root Network Relic Log)
