# STARLiT — Bug Register (Phase 4V-II)

Status words: OBSERVED (seen once, not isolated) · SUSPECTED (reading code only) · CONFIRMED (reproduced + root cause).
Severity: P0 crash / save destruction / unrecoverable; P1 cannot damage required enemy, fall through map, permanent stuck,
duplication, loss, Guardian progression blocked; P2 friction / UI overlap / balance / unclear feedback; P3 cosmetic.

No bug is CONFIRMED yet. Rows are added when reproduced, with SHA, seed, coordinates, regression test and before / after.

| ID | Sev | State | SHA | Seed | Coordinates | Finding | Root cause | Fix | Regression test | Model |
|---|---|---|---|---|---|---|---|---|---|---|
| 4V2-01 | P3 | CONFIRMED, fixed | 4cc6506 | n/a | n/a | `tests/qa/test_overhaul_qa.gd` failed 1 of 31 ("HUD Bag row updated with item icon & count"); it was 31/31 in TESTING-4E/4F/4G | 4V-06 made the bag row one cell per stack (icon or chip + "xN"); the check still counted >= 2 row children. The game is right, the test was stale. The suite is not in CI or in `run_tests.gd`, so nobody saw it for 4V-I | assertion rewritten with the same meaning: a bag cell holds an icon/chip and the label "x1" for the ore just mined. before: 30 / 1, after: 31 / 0 | the test itself (negative: an empty bag row fails it) | Hydrogen |
| 4V2-02 | P2 | CONFIRMED (grep), open | 4cc6506 | n/a | n/a | movement evidence in several QA suites is not a player input path: `ClickOrders.place_order()` (click-to-walk) is never called by game code; RMB only locks a target (`PlayerController._physics_process`). 4N QA, floor/minimap hotfix QA, route, rover and drone scene tests drive walking with it. Real input traversal exists in 4T QA (`Input.action_press`) and the Web suites | historical click-order test driver | none yet: 4V-II adds real-input traversal checks (see GAMEPLAY-AUDIT-4V-II movement rows); the old checks keep their meaning as route / geometry checks | real-input suite (U1) | Sonnet |
| 4V2-03 | P3 | CONFIRMED, open | 4cc6506 | n/a | n/a | `ClickOrders.place_order` and the click-move code (destination, path, stuck repath) are dead in the shipped game (test-only) | see 4V2-02 | not removed: tests use it; removing it is a refactor outside this audit | n/a | Sonnet |
| 4V2-04 | P3 | CONFIRMED, open | 4cc6506 | n/a | n/a | AGENTS.md (phase scope) names the difficulties "Critical / Standard / Hardcore"; code (`Phase2AState.DIFFICULTIES`) and the menu use explorer / standard / hardcore | docs not updated since 2A | not changed: AGENTS.md is an owner file; one-word fix recommended | n/a | Hydrogen |

## Escalations (Opus / Neon)

None yet.
