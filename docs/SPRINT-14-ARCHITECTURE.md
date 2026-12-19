# Sprint 14 · STARLiT V1 architecture

The Sprint 13 branch and clean checkout resolved to `da6bbd384858f3ccd5f9d550811653aef78f422c`. Its [GitHub run](https://github.com/uiu82465231-ui/bingoo/actions/runs/50218703126) passed 12 jobs and skipped deployment. GitHub's default branch points to the original setup branch. The named Sprint 13 ref is the sprint baseline.

| System audited | Ownership and integration |
| --- | --- |
| GameState1B, SaveService, SaveV3 | Keep the owning state and atomic loader. Use one optional, strictly validated extension to identify active space survival and hold habitat data. Old saves retain the legacy rules and all item/biome identities. |
| Inventory, content, crafting | Reuse bag, ship locker, definitions and atomic crafting. Gate the new recipes at the Habitat Fabricator and preserve the existing recipe paths. |
| Oxygen, diving, underground | Use the existing underwater tank and equipment capacity as the suit tank. Run existing dive pressure and resource recovery independently of oxygen. Adapt underground shelter/vent signals to the suit tank and preserve gas/heat processing. |
| Headlamp, player, recovery | Use existing headlamp charge as suit power and preserve the cell transaction. Route damage and recovery through the player and existing Clone Bay/Beacon rules. Ship atmosphere and a local reserve supply a way back after failure. |
| S3 farms | Reuse the placed `farm_plot` utility, crop IDs, state, harvest transaction, stages, and cached S13 crop meshes. Connect growth to a powered, watered plot under space survival rules. |
| Power and habitat | Reuse the existing solar light calculation and the S11/S13 dome, wall colliders, airlock and cutaway. The fixed habitat has a small local energy reserve. Its repair, charger, fabricator, crops and life support draw from that reserve. |
| Position, biomes, weather, occlusion | Resolve surface hazards through the existing wrapped macro-biome lookup. Preserve dedicated dive and underground hazard zones. Keep the S11 roof cutaway separate from the static-world occlusion scan. |
| Pause and input | Keep global pause and Esc ownership. Ordinary gameplay modals keep the wider simulation policy. EVA resource and hazard timers wait while the player is input-blocked by a modal. |
| QA Guard and Web QA | The workflow has 10 Web matrix groups covering 21 browser scripts. Legacy QA uses an explicit rules selection. Production coverage starts a Standard game and verifies survival and persistence through scene entry points. |

## Compatibility and verification

Legacy Web scripts mix fresh boot and gameplay with optional prebuilt SaveV3 fixtures, localStorage save/reload, and phase-specific prompts. The boot/save, cave, industry, companion, civilization, engineering, world, and commercial groups depend on pre-S14 behaviour, including unattended panels, long travel, or underwater refill. Keep their original conditions and completion checks, including fixture-based checks. Record the Standard run separately.

Key checks cover one oxygen drain per game tick, no charge or item gains on repeat loads, drain stopped during modal use, pressure while diving, safe recovery, habitat station reachability, blocked and resumed crop growth, harvest overflow, and toroidal hazard detection. The pre-S14 cave tank and surface tank were independent, and surfaced dive oxygen regenerated unconditionally. Unifying those rules requires retaining the legacy interfaces for old saves.

The recovery thresholds and rate targets are provisional until playthrough measurements. Save files store a single suit oxygen quantity in the existing underwater block, suit power in the existing player block, and crop progress in the existing S3 block.
