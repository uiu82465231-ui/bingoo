# STARLiT — Playthrough (Phase 4U)

Four kinds of evidence, kept separate (U12):

| Kind | What ran | Result |
|---|---|---|
| Unit / integration (headless) | main suite (3272 checks incl. 191 new 4U) | 0 failed |
| Fixture-based QA | `test_phase4u_qa` (27), Web QA-K `web_playthrough_4u.mjs` on `save_v3_4u_start.json` | 27 / 0, **22 / 22** |
| Fresh-save agent playtest | `QAJ_FRESH=1 node tests/web/web_playthrough_4t.mjs` on the 4U Web export: New Game, empty browser profile, Standard, seed 40291, real keyboard / mouse only, no debug resources | 16 / 16, 372 s real (≈ 6.2 min), 117 s game time, 166 m walked, 0 deaths, 0 console errors |
| Human playtest (30 min) | — | **PENDING HUMAN REVIEW** (no person in this environment) |

## Fresh-save agent run (4U build)

Route: ship ramp → landing → quarry road → Frontier Gate → z −3 seam → World Map waypoint (real click) → moss
clearing (RMB lock + E fibre, E cache) → wetland pond swim and out → companion ability (menu clicks) → Luminous
Cavern (E in, Prism Seam, E out) → back to the quarry → K → page reload → persistence.
Items at the end: root fibre 1, trail ration 1, clean water 1. Discoveries: 1 claimed, 3 seen.

Friction (agent-observed, same as 4T): the 3-slot starter bag cannot take the cave seam reward after the clearing
cache, so it goes to partial pickup (nothing lost; the rest waits at the seam). Recommendation kept for 4V: show
the partial-pickup hint more clearly or make the first Cargo Expansion cheaper.

## 4U route (fixture, Web QA-K)

In the ship → Esc menu → ramp + dash → idle / walk with the Pulse Rifle → LMB fire (sound) → RMB lock + E mine
landing cyan → E activate Beacon 1 → I inventory → M map → Settings graphics click (High → Low) → capsule state →
Frontier road + E activate Beacon 2 → E + panel click: travel to Beacon 1 → back to Beacon 2 → companion ability →
cave → WASD into the Mistfall Grotto → E Mistfall Grotto Spring → K → reload → both beacons, travel count, grotto
claim, cave position and graphics preset kept.

Not covered by a full playthrough in this phase (covered by targeted suites instead): weapon switching via
Quickbar UI, creature capture, base building, factory, blueprint, Guardian kill + rewards + capsule build
(4R / 4S / 4P QA cover them on fixtures).
