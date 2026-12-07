# STARLiT — Terrain & Vertical Traversal (Phase 4T)

- **Walkable tops and ramps** (`FeatureBuilder4T`): plateaus (1.4 m), terraces (1.0 m) and the root bridge deck
  (0.8 m) are boxes in the `frontier_floor` group, ramps are boxes tilted 22-34 deg (player `floor_max_angle` is
  46 deg, snap 0.5 m). Checkpoints on them are accepted (`FrontierController.is_supported_floor`).
- **Walls**: root walls (1.4 m), ravine walls (2 m), ruin walls (1.8 m) are world colliders (layer 1).
- **Ledges**: walking off a plateau is a normal drop onto the Frontier floor (tested); the world boundary cliffs
  and the edge guard for unloaded floor are unchanged.
- **Shortcuts**: cut root (Cutting Tool), mine rubble (Mining Tool), open ancient door (by hand), repair bridge
  (2 Alien wood, rule available). Opening removes the collider, saves the id, and the chunk rebuilds without it.
  Shortcuts never gate Guardian access: every feature is open on at least one side.
- **Rover**: feature ramps are 1.4-1.6 m wide (narrower than safe for the rover); rover routes stay on the
  road and open floor. Ramps for the rover are Phase 4U work.

Tests: `tests/integration/test_world_4t_scene.gd` (root bridge both ways, plateau ramp, ledge drop, save on
the plateau, shortcut persistence, ancient door) and `tests/qa/test_phase4t_qa.gd` (Frontier Gate, the
(40, 0, 1) -> z -3 seam both ways, the z -18 wetland gap with Dash, a feature wall blocks real WASD).
Earlier traversal QA (ship ramp, survey ramp, marsh, caves, drone floor pinning) stays in the 4I / 4O / wave
suites that CI runs.
