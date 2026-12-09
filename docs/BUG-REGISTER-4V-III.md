# STARLiT — Bug Register (Phase 4V-III)

Continues BUG-REGISTER-4V-II (IDs 4V2-xx). New IDs here are 4V3-xx. States: OBSERVED / SUSPECTED / CONFIRMED.

## Status of the 4V-II rows

| ID | Now |
|---|---|
| 4V2-01 | CONFIRMED, fixed in 4V-II; the negative control claimed there was **run in 4V-III** and holds (empty row -> false, one ore -> true) |
| 4V2-02 | **fixed in 4V-III** for the player-input claims: floor / minimap QA, 4N QA, forest route test and camera / RMB / boss QA now use the real actions or a real mouse event (TESTING-4V-III) |
| 4V2-03 | resolved by documentation: `ClickOrders.place_order` kept, marked "not a player input path"; still called by two scene tests and the ClickOrders rule tests |
| 4V2-04 | fixed: AGENTS.md phase scope now says Explorer / Standard / Hardcore |

## New findings

| ID | Sev | State | SHA | Seed | Coordinates | Finding | Root cause | Fix | Regression test | Model |
|---|---|---|---|---|---|---|---|---|---|---|

None yet. Rows are added only when reproduced.
