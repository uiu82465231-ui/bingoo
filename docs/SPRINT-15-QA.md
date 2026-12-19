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
