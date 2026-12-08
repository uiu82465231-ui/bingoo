# STARLiT — Playthrough (Phase 4V)

Two kinds of evidence, kept apart: **agent playtests** (scripted real input in a real browser, measured by the
agent) and **human playtests** (none yet).

## 1. Agent fresh-save playtest (Web, real input)

| Field | Value |
|---|---|
| Build | local Web export of `0a47a30` (Chromium + SwiftShader software WebGL, 1280×720) |
| Start | real **New Game** in an empty browser profile, Standard difficulty, default seed **40291**, no fixture, no debug items, no save edits |
| Script | `QAJ_FRESH=1 node tests/web/web_playthrough_4t.mjs` (keyboard + mouse only) |
| Real elapsed time | **504 s (8.4 min)**, with two other heavy jobs (regression, screenshots) running on the same machine |
| In-game time | 123 s |
| Distance walked | 175 m |
| Deaths | 0 |
| Result | **16 / 16 checks, 0 console / page errors** |

**Route:**
1. ship;
2. down the ramp (WASD);
3. forest + quarry road;
4. Frontier Gate;
5. z = −3 seam;
6. [M] World Map, click a waypoint and follow it;
7. moss clearing: RMB lock + [E] harvest root fibre;
8. [E] Abandoned Expedition Cache;
9. wade the wetland pond (swim) and climb out;
10. [Esc] Sandbox → Companions → ability (6 ore nodes pinged);
11. [E] Luminous Cavern: Prism Seam claimed in full, then climb out;
12. back to the quarry;
13. [K] save, page reload; everything persisted.

**End resources:** root fibre 1, trail ration 1, clean water 1, crystal fragment 3, violet ore 2 (8 items,
5 stacks of the 5-slot bag).

**Friction recorded:** none.
- In the 4T run of the same route, the 3-slot bag could not take the cave seam reward (partial pickup).
- With the 4V 5-slot bag it fits in full.

**Not covered by this route:** crafting gear, the Quickbar, choosing a weapon, building a base. The Web 4V run
covers weapon fire, Settings and Diagnostics, and the integration suites cover crafting, Build Mode and the
Quickbar, all on fixtures rather than this fresh save.

**30-minute requirement:**
- The environment can run longer scripted sessions, but this route completes in 8.4 min of real time.
- An agent "playing" longer would only repeat scripted inputs. That is not evidence of fun or clarity.
- The fresh-save run is reported at its **actual length: 8.4 min**.

## 2. Agent Web 4V playthrough (fixture, real input)

`tests/web/web_playthrough_4v.mjs` on the 4U start fixture: **22 / 22, 0 console / page errors** after two fixes
(BUG-REGISTER-4V 4V-15 and the step 13/16 chunk expectation). It covered:
- audio contexts on the ship, in the menu, forest, wetlands and cave;
- the 8 buses, the Guardian tracker and the 8-slot bag;
- firing, mining and bag icons;
- the Music −10 % and Master +10 % clicks;
- the Diagnostics review;
- beacon activation and travel;
- the voice cap;
- save, reload and persistence of volumes, tips and bag.

Screenshots: `docs/screenshots/4v/web/`.

## 3. Rendered capture walk

The 31-shot set (`docs/screenshots/4v/`) was rendered from the real main scene at the 4V commit, covering player,
weapons, companions, biomes, caves, underwater, Guardians, ship, capsule, factory and menus. No visual errors
were found beyond the PENDING ART gaps listed in ART-QUALITY-4V; the back view uses the side sprite.

## 4. Human playtest

**PENDING HUMAN REVIEW.** No human has played the 4V build yet.

A 30-minute fresh-save session with the feedback form (ALPHA-FEEDBACK-TEMPLATE) is the first task for the
closed alpha. Questions an agent cannot answer:
- Is the goal clear?
- Is the bag size right in practice?
- Is the placeholder music pleasant, or should it be off by default?
- Is the tip pace right?
