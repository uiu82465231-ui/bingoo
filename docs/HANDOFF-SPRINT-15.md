# Handoff · Sprint 15

Sprint 14 adds an optional SaveV3 `habitat_s14` block. Its `installed` array is the handoff for ship repair. The console displays the state of `thruster_core`, `life_support_regulator`, and `quantum_nav_core`. The S13 crashed starship already has matching dorsal bay markers under the space-art controller. Keep part installation atomic with the inventory transaction when connecting the visuals and finale.

The production route runs through `ForestLanding`, `HabitatControllerS14`, the existing phase 4J panel, and the S3 farm. `UnderwaterState.oxygen` owns all S14 air and `GameState1B.flashlight_charge` owns suit power. Keep these fields authoritative when adding boss and finale effects. SaveV3 without `habitat_s14` continues under the legacy rules.

Use the tested feature branch and its verified SHA for the next worktree. The existing Guardian and capsule progression remains in V1. The S15 implementation owns three boss-part reward paths, one installation path, anchored bay visuals and the actual ship repair finale. Add tests for repeat wins, full inventory, reload between award and installation, and the last installation triggering the ending exactly once.
