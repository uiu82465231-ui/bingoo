# Sprint 15 QA

The focused fixture suite `tests/qa/test_s15_rules.gd` covers single claim, full bag, secure inventory transfer, death, persistence, all six installation orders, malformed saves and Sprint 14 Standard migration. These checks are reported separately from real play.

The native expedition suite `tests/qa/test_s15_release.gd` builds on the live S14 scene route. The production browser suite `tests/web/web_space_survival_release.mjs` uses mouse and keyboard controls against the exported SHA in the `space-survival-release` CI group. Its URL has no gameplay switches. Browser observations read the existing publication, where they can see position, arena warnings and button coordinates. All claims and installs in the expedition suites must come through production interactions.

| Coverage | Fixture | Native scene | Production Web | Windows |
| --- | --- | --- | --- | --- |
| Attack definition and geometry | Assertions in S15 rules | Per-arena timing, pause, recovery and real shots | Per-arena live shots and visual state | NOT RUN |
| Three unique assemblies | Transaction and migration cases | Real defeat, pedestal and SaveV3 reload | Real claim and browser reload | NOT RUN |
| Installation and matching bays | All six orders | Live buttons, bay changes and partial reload | Live buttons and visible bay state | NOT RUN |
| Launch and completion | Invalid incomplete save rejected | Confirmation, engine sequence, save and reload | Same with browser screenshots | NOT RUN |
| Legacy | Existing regression and old SaveV3 | Existing CLI suites | Existing ten groups | NOT RUN |

Local exploratory failures and fixes are recorded in the handoff together with final verification status. The same-SHA GitHub run supplies the final result for every CI job.

## First CI attempt

At [c77da6e](https://github.com/uiu82465231-ui/bingoo/actions/runs/50481438198), the native and export jobs and all ten Legacy Web groups succeeded. Standard Web stopped before the first habitat repair after its input route missed the narrow airlock. The local browser separately played through hydroponics and Oxygen Capsule fabrication. It stopped while attempting to consume the capsule from within the relay's supply radius. The suite now routes through a measured airlock approach and waits for actual EVA oxygen drain before using the capsule.

The next exact local run confirmed 69 native expedition checks, the Web SHA check and browser habitat repair. From the prior browser waypoint, the refuge interaction was closer than the charger. Standard Web now verifies station selection at the fixture's physical position before sending E. Standard also hides the optional Legacy civilization tracker so the expedition objective owns the HUD space. A separate native performance fixture rendered 24 planter nodes and ran 12 save/reload cycles with zero orphan nodes and zero net scene node growth.

The published logs for the locked S14 run and the first S15 integration both report 6,833 Legacy Headless checks passed with zero failures. The 6,836 count in the sprint brief differs from those logs. The Legacy test sources remain in place.

## Bug register

| Area | Evidence | Status |
| --- | --- | --- |
| Alien Sea save point | The diving suit reloaded at the last dry checkpoint | Fixed and verified in the native expedition before and after the assembly claim |
| Habitat airlock and charger | Browser steering missed the entrance or selected the refill station beside the charger | Fixed and verified on the exported `659ffca` build |
| Oxygen Capsule | Passive station refill supplied the difference before the capsule could be used | Fixed in Web QA. The browser used a farm-crafted capsule during EVA on `659ffca` |
| Xenogrove approach | A browser attempt lost the astronaut during the longer thorn route after leaving the habitat | Web QA exercises the existing Lumen gate route and logs suit state when traversing |
| Web software rendering | Cloud Chromium reported about 2–3 FPS when rendering the landing and farm with SwiftShader | Record measurements separately from hardware GPU acceptance |
| Windows runtime | This workspace has no Windows host or target GPU | NOT RUN |

## Hydroponics input reliability

The first local production run of `0d959fc` passed the New World menu, habitat repair and suit recharge, then waited at a planter with no usable culture. The Web driver now observes the inventory after fabrication and the planter prompt after planting and watering. It retries physical input only while the expected action is absent. On the same production export the updated driver crafted a culture, planted and fed it, and harvested O2 Algae at 3 FPS with zero orphan nodes observed in the farm snapshot.

The `0d959fc` native expedition passed 70 checks headless and again in a rendered Linux capture. The run secured all three real rewards, restored all three ship systems, played the finale, continued the world, and reopened the completed SaveV3 in a fresh process. The rendered capture also confirms that the quickbar and menu button are hidden during the finale and ending. The Linux OpenGL Compatibility driver was Mesa llvmpipe.

## Highlands recovery and independent exports

The browser played through the complete Standard expedition on the `0d959fc` export using the revised input driver. The `3e0c286` CI run reached the Rift Monolith and secured its assembly, then lost the astronaut after the encounter. The old Crystal Stalker's patrol overlaps the reward approach. Its attack suppression was limited to the active boss fight. Standard now keeps this stalker calm when approaching, fighting and leaving the arena. Legacy retains the territorial patrol and lunge.

The browser driver now waits for the visible warning geometry and recovery before firing. Its route checks fail on a death even if the astronaut has already revived before the next waypoint. Web and Windows export jobs can run alongside native regression. Every Web group still uses one production artifact for its exact SHA. The deploy gate still requires native regression and the full browser matrix.

The `ecb141d` CI Standard Web run passed all 30 checks. Legacy headless identified a duplicate hostility assignment in the initial stalker fix. The actor now uses one assignment when entering the world or changing rules. The Legacy Web animation check samples while an actual movement key is held. The Sanctuary exit check still requires every doorway and the real portal interaction, and uses the displayed Leave prompt to confirm the portal approach. Phase 4E runs its existing assertions with a fixed simulation clock to keep warning and retreat observations independent of runner rendering speed.
