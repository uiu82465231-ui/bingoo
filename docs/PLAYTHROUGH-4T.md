# STARLiT — Fresh-save Playtest (Phase 4T, T13)

**Who played:** the agent, through `tests/web/web_playthrough_4t.mjs` in `QAJ_FRESH=1` mode - real keys and
mouse in the Web export (Chromium + SwiftShader), a New Game from an empty browser profile, Standard, no debug
items, no save edits. This is an agent route, not human feedback; no human playtest was available.

| Field | Value |
|---|---|
| Seed | 40291 (default Frontier seed of a New Game) |
| Build | local Web export of the 4T branch (commit 0a995ab tree; build-info "local") |
| Real elapsed | 469 s (7.8 min) |
| In-game time | 121 s (SwiftShader runs the game far slower than real time) |
| Distance walked | 165 m |
| Items collected | 3 (start 0): [{"count": 1, "item_id": "root_fiber"}, {"count": 1, "item_id": "trail_ration"}, {"count": 1, "item_id": "water_clean"}] |
| Discoveries recorded | dsc_1_1_0 (+ the cave seam left pending) |
| Discoveries seen | 3 |
| Equipment crafted | 0 (crafting not on this route) |
| Deaths | 0 |
| Checks | 16 / 16 passed, 0 console errors |

## Route

Ship -> down the ramp -> landing clearing -> quarry road -> Frontier Gate -> (40, 0, 1) across the z -3 seam ->
[M] World Map, click a waypoint at the moss clearing -> follow it -> RMB + E harvest Root fiber -> E claim the
Abandoned Expedition Cache -> wade into the wetland pond (SWIM) and out -> Esc menu, companion ability (6-7 ore nodes
pinged) -> E into the Luminous Cavern -> E at the Prism Seam -> E climb out -> back through the gate -> K -> reload.

## Findings

- **Friction:** 3-slot starter bag: the cave seam reward did not fit (partial pickup, rest waits at the seam)
- Navigation: the waypoint + minimap arrow got the explorer from the seam to the clearing without detours; no
  stuck spots on the route; no falls at the seam, gate or pond edge.
- Not covered by this route (still to play): tutorial tips in depth, crafting at the bench (O), combat, the
  Giant Root Forest / Crystal Highlands interiors, Guardian clues on foot, a full 30-minute session. Checkpoint for
  the next agent: start `QAJ_FRESH=1` again and extend the route after the gate (crafting with O, a Guardian trace
  in the Giant Root Forest at (33, 0, -24)).

## Recommendation from the finding

The starter bag (3 slots) fills after one cache; partial pickup keeps the rest safe at the discovery, so nothing is
lost, but a first-time player may not know to come back. Phase 4U: show pending discoveries on the map in a third
colour and add a journal line "items waiting".
