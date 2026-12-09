# STARLiT — Fresh-save playtest (Phase 4V-II)

**Who played:** the agent, through `tests/web/web_playthrough_4t.mjs` in `QAJ_FRESH=1` mode: real keys and mouse in the Web export
(Chromium + SwiftShader), a New Game from an empty browser profile, Standard, no debug items, no save edit, no test hook that acts.
**This is an agent run, not a human playtest.** No human feedback exists for this phase (PENDING HUMAN REVIEW).

| Field | Value |
|---|---|
| Build | local Web export of branch SHA `7e580e9` (game code identical to the deployed `ee9aada`); `sha` field in the run prints `local` |
| Seed | 40291 (default Frontier seed of a New Game) |
| Real elapsed | **445 s (7.4 min)** — not 30 minutes |
| In-game time | 119 s (software rendering runs the game far slower than real time) |
| Distance walked | 168.6 m |
| Start state | in the ship, bag empty, nothing granted |
| End state | bag: Root fiber 1, Trail ration 1, Clean water 1, Crystal fragment 3, Violet ore 2 (8 items, 5 stacks) |
| Discoveries | claimed `dsc_1_1_0` (cache) and `cdsc_l1` (cave Prism Seam); 3 seen |
| Deaths | 0 |
| Checks | 16 / 16 passed, 0 console or page errors |

## Route (all by real input)

Ramp down with WASD -> forest and quarry road -> Frontier Gate -> across the z = -3 seam on foot at (40, 0, 1) -> [M] map -> click drops a
waypoint -> follow it to the moss clearing -> RMB lock + E harvest Root fiber -> E claim the Expedition Cache -> wade into the wetland pond (SWIM)
and out -> Esc menu -> companion ability (6 ore nodes pinged) -> E into the Luminous Cavern, claim the Prism Seam, E climb out -> back through the
gate -> K save -> page reload -> everything persists.

## What the 5-15 and 15-30 minute questions can and cannot say

| Question | Evidence | Answer |
|---|---|---|
| Can the player control the character from the first second? | WASD down the ramp, dash and seam crossing in this run and in `test_audit_4v2_qa` | yes, no stuck spot, no fall |
| Is a first resource reachable without going back to the ship? | the bag carried 5 stacks over the whole route (4V-I made it 5; the 4T run with 3 slots had a "reward did not fit" friction) | yes on this route |
| Is there a reason to leave the start? | the waypoint and the minimap arrow lead to a cache and a cave | yes (one route only) |
| Does the player see a medium-term goal? | the HUD Guardian tracker x/3 from 4V-I; not read by this script | UNVERIFIED in this run |
| Crafting, combat, Guardians, building | **not on this route** | NOT PLAYED |
| 30 minutes of free play | **not done** | NOT PLAYED; the longest agent run is 7.4 min real |

## Four playstyles (A explorer, B combat, C companion, D builder)

No agent walked four full paths. The evidence for "no softlock" is rule-level: `test_phase4s_qa` (4 playstyle route validation, 13/0),
the resource graph audit (every recipe input has a source, no cycle: `tools/qa/audit_resources_4v2.py`), Guardian rewards that overflow to the
unlimited locker (`test_phase4r_guardians`), and the 4O / 4M / 4L-II suites for builder, industry and companion paths. A Guardian can be reached and
defeated without a companion (the real-shot QA uses the player's weapon only). Status: PARTIAL.

## Friction log (only what was observed)

| Time | Location | Action | Expected | Actual | Problem | Severity | Recommendation |
|---|---|---|---|---|---|---|---|
| - | - | - | - | - | the run logged no friction of its own | - | a human run is needed: the script cannot feel confusion |

Observed from reading code, not from play (SUSPECTED, not CONFIRMED): hunger and thirst only slow the walk by 20 % and never hurt, so a
player may never learn what a ration is for (see survival section of GAMEPLAY-AUDIT-4V-II).
