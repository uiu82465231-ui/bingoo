# STARLiT — Claude Code handoff

Resume on `codex/starlit-river-glade-climb-chunks` in
`uiu82465231-ui/bingoo`. The tested gameplay commit is
`306e5831a4563117620658b083d615d9e801f4e9`. The QA commit is
`229ec02ca4858df15991136c9a3e1ffea8057a9d`.

```sh
git fetch origin codex/starlit-river-glade-climb-chunks
git switch codex/starlit-river-glade-climb-chunks
git pull --ff-only
git merge-base --is-ancestor 229ec02ca4858df15991136c9a3e1ffea8057a9d HEAD
```

Read `AGENTS.md` and the Lookout Camp section of
`docs/TESTING-3-FOREST-ROUTE.md` before editing. Open the project in Godot
4.7.2-stable and press F5. Walk west from the ship, pick fruit, cross the
river, fill water at the spring and press E at the Lookout ladder.

The ladder crosses the cliff face at x = -16.5. The two streamed scenes
are in `scenes/world/lookout_{foot,deck}.tscn`. The generator is
`tools/build_forest_landing.gd`; chunk residency is managed by
`scripts/world/forest_route_controller.gd`. The existing fixed climb path
and checkpoint support remain in the main scene. Keep the Compatibility
renderer and preserve SaveV3 behavior.

Local release QA passed 992/992 main headless, 21/21 Traverse Lab and
41/41 Chromium route checks with zero browser errors. For deployment,
`gh-pages` holds the exported files, and `BUILD_SHA.txt` identifies the
gameplay source used for export. Open https://uiu82465231-ui.github.io/bingoo/
to play the published build with keyboard and mouse. The next gameplay task
is pending direction.
