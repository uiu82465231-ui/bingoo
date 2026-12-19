# STARLiT V1 · Sprint 15 architecture

The implementation starts on `feat/starlit-s14-space-farm-and-habitat` at `3db0b050f450f9d8ca7892c341bb3a9f8f26c581`. The baseline [CI run](https://github.com/uiu82465231-ui/bingoo/actions/runs/50462674058) completed successfully on attempt 1. The audited protected refs were `main` at `67c1347af75591c8d36c49586d99f99b60c093dd` and `playtest` at `ee9aadab65c32c88eb7111256e127cb797e7a30c`.

| Guardian identity | Standard encounter | Existing world region | Ship bay |
| --- | --- | --- | --- |
| `neravoss` | Tidal Conduit | Alien Sea, Shallow Glow Reef | `thruster_core` |
| `vespara` | Spore Sovereign | Xenogrove clearing | `life_support_regulator` |
| `kryolith` | Rift Monolith | Crystal Highlands | `quantum_nav_core` |

`GuardianController` owns scenes, pedestals, discovery and rematch interactions. `GuardianBoss` owns encounter timing and invokes the shared 4W geometry for visual warnings and damage. Standard supplies alternate encounter data and presentation at these boundaries. Guardian identity, the Legacy version of encounter data, and Legacy Core and Energy Capsule handling remain attached to the existing IDs.

The three assemblies use the existing ship locker, which has unlimited capacity and is outside field-loot recovery. Guardian defeat comes from `GuardianState`. The available state is derived from a defeat and an unclaimed assembly. The claim and installation operations run synchronously against existing `Inventory` and `HabitatStateS14`. The SaveV3 optional `habitat_s14` block stores claims, installed bays and completed expedition. `UnderwaterState.oxygen` and `GameState1B.flashlight_charge` retain authority over suit resources.

`HabitatControllerS14` scopes installation and launch to the physical console. The existing S13 wreck owns the matching bay markers. Launch uses a temporary camera and a copy of the wreck presentation. Continue World restores the camera and console checkpoint in the same expedition. Legacy saves without `habitat_s14` retain their mode, and saved Standard defeats can unlock an assembly claim on upgrade.

## Checkpoint log

- S15-A audited the repository, base CI, required handoff documents, SaveV3, Guardians, Inventory, scene and modal life cycles, the existing test harnesses and export workflow. Clean Godot import completed on the locked base.
- S15-B through S15-F integrated the Standard Guardian definitions, ship assembly transactions, physical console and bay updates, and the engine finale. The focused suite passed 132 checks and clean import completed. Full expedition QA proceeds separately.
- Release QA added the production Standard Web matrix group and a native New World-to-ending suite. The arena-route probe passed 39 checks, including the three live claims, all installed bays, explicit launch, Continue World and a fresh-process reload. The probe started with a fresh world and omitted the farm opening. The full native and Web suites report separately.
- The first candidate CI succeeded in the native, Windows export and ten Legacy Web jobs. Standard Web identified an airlock input route failure. The next checkpoint adds a dedicated airlock approach, observes oxygen drain away from the relay before using a capsule, and retains the complete Standard Web log as an artifact. The focused suite passed 132 checks.
