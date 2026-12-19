# Sprint 14 · QA and bug register

| Coverage | Entry point | Method |
| --- | --- | --- |
| Legacy headless | `STARLIT_RULES=legacy godot --headless --path . -s res://tests/run_tests.gd` | Existing assertions and SaveV1–V3 fixtures |
| Legacy Web | Existing 10 matrix groups, 21 scripts | The workflow serves the same release build with `rules=legacy` explicitly selected |
| Space survival models | `res://tests/qa/test_s14_rules.gd` | Focused fixtures for all crop families, interruption, harvest overflow, oxygen and battery ownership, crafting and recovery |
| Production Standard | `res://tests/qa/test_s14_survival_qa.gd` | Walk, mine, repair, charge, fabricate, plant, grow, harvest, consume a capsule, save, reload and open the console via the game scene |
| Save compatibility | Production route and model tests | Historical SaveV3 fixture, malformed JSON, unsupported version, invalid habitat energy, growing plot, repeated load, post-harvest state |
| Exports | GitHub branch workflow | WebGL2 and Windows x64 export. Verify SHA-256 manifests and compare the build revision with the feature branch. |

Run the standalone suites through `tools/qa/qa_guard.sh`. The Web workflow retains its pre-existing completion and timeout checks. The production suite uses an isolated save path. It recorded 47 successful checks, including four biome profiles at matching wrapped positions, a real airlock passage and a solid wall with the roof cut away. The model suite recorded 36 successful checks, including relay and capsule transactions and saved recovery binding. The run ended at 3,638 scene-tree nodes and 9,948 Godot objects in headless mode. That sample measures a three-planter scene and does not establish a rendered FPS or large-farm scaling result.

## Bug register

| Finding | Resolution |
| --- | --- |
| Surface diving and subterranean exploration maintained separate oxygen pools. Surfacing regenerated dive air unconditionally. | Use one tank under the space survival rules. Existing pressure, harvesting and toxic gas state continue to run. |
| Oxygen depletion during a blocked UI could penalize a player who could not reach shelter. | Use existing modal ownership to suspend the suit and exposure clocks. |
| Power loss without recovery could strand a player outside or at a dead generator. | Clone Bay air, isolated dome air, a relay cell and solar recovery provide a path back into the loop. |
| The initial Web release interpreted the browser bridge boolean as a legacy selection. | Normalize the bridge value before selecting the rules. |
| The landing banner still asked new players to fetch Lumen before explaining EVA. | Advance the existing opening banner from S14 milestones including the console visit. |
| The legacy hazard guard matched a fragment of the source expression and failed when the oxygen owner switched. | Verify actual injury classification for four hazards in legacy mode and separately check oxygen ownership under space rules. |
| At 800×600 the shared panel header truncated the ship installation count. | Put the count and the three assembly states in the panel body. |
| The first gameplay test hit ordinary solid props by walking to the centre of ore and through the trader. | The mining route stops within interaction range and the habitat route approaches the airlock around the existing props. |

Windows runtime and hardware GPU verification require their own measurements. A Windows export checks packaging and checksum only.
