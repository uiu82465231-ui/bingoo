# STARLiT Phase 4U — Handoff (Commercial Visual, Animation, Audio, Environmental Polish & Closed Alpha Readiness)

| | |
|---|---|
| Base SHA | `f0e7ec6` (`origin/playtest`, Phase 4T docs; gameplay `b4f0987`) |
| Feature branch | `neon/starlit-phase-4u-commercial-visuals` |
| Latest SHA | see `git log -1 origin/playtest` after the merge (deployment section) |
| Engine | Godot 4.7.2-stable, GL Compatibility, Jolt |

## Checkpoints

| Stage | State | Main commits | Notes |
|---|---|---|---|
| U0 Stabilization & 4T gaps | DONE | `80b0ed3` `53a9f67` `1d7ad37` `5565eaf` `accbbe7` `3408dbd` `8f7721d` | baseline 3081 / 0 at `f0e7ec6`; E priority (4U-01/02); Beacon fast travel; Mistfall Grotto; habitats (5 species); underwater clues; live site + RTX 3050: UNVERIFIED / PENDING HARDWARE |
| U1 Art Bible & pipeline | DONE (docs + tools) | `8109757` | ART-BIBLE-4U, asset audit (783 PNGs) + manifest + register, defringe (16 sprites fixed), image prompts (22 packs), production / import docs |
| U2 Player & equipment | PARTIAL | `8109757` `7697efe` | held weapon sprites for 7 families + tinted FX; new player animation states / armour layers PENDING ART |
| U3 Wildlife & companions | PARTIAL | `accbbe7` | habitat behaviour done; creature / evolution / mount art PENDING ART |
| U4 Guardian visuals | PARTIAL | `8109757` | shape-coded telegraphs + timing fill + warning cues; Guardian sheets PENDING ART |
| U5 Surface environment | PARTIAL | — | defringed set sprites; ground texture set + new prop sheets PENDING ART |
| U6 Underground & aquatic | PARTIAL | `5565eaf` `3408dbd` | grotto + underwater clue dressing; per-layer cave kits PENDING ART |
| U7 Ship & industry | UNCHANGED (verified) | — | 4P / 4R visuals kept, covered by their QA; painted sheets PENDING ART |
| U8 Lighting & VFX | PARTIAL | `8109757` | presets Low / Medium / High, weapon-coloured FX, telegraphs; rain wet surfaces / foliage sway PENDING |
| U9 Audio & music | PARTIAL | `8109757` | 7 weapon + 3 Guardian + 3 material synth kinds (firing was silent before); buses / ambience beds / music PENDING (brief in AUDIO-DESIGN-4U) |
| U10 UI & presentation | PARTIAL | `1d7ad37` `8109757` | beacon panel, map beacons, graphics setting; UI at 4 resolutions checked; typography / HUD regroup PENDING |
| U11 Visual QA & performance | PARTIAL | `e69b71a` | benchmark_4u (15 scenarios, headless) + transit / beacon PASS; before / after shots; GPU PENDING HARDWARE |
| U12 Playtest & alpha readiness | PARTIAL | — | fresh-save agent run 16 / 16; human 30-min run PENDING HUMAN REVIEW; CLOSED-ALPHA-READINESS |
| U13 CI/CD & deployment | see below | — | CI steps added (4U QA, asset audit, Web group commercial-4u) |

## Systems and files

| Piece | File |
|---|---|
| Beacon rules / save `beacons_4u` | `scripts/game/beacon_state_4u.gd` (`state.beacons4u`) |
| Beacon scene / panel | `scripts/world/beacon_controller_4u.gd`, `scripts/ui/beacon_travel_panel.gd` |
| Grotto | `CaveGenerator._waterfall_l1`, `UndergroundController._build_waterfall`, `shaders/waterfall_4u.gdshader` |
| Habitats | `scripts/game/habitat_rules_4u.gd` (+ hooks in frontier / underground / cave / underwater) |
| Weapons / FX / audio | `assets/sprites/weapons_4u/`, `PlayerVisual.set_weapon`, `ActionJuice.spawn_guardian_telegraph`, `SfxSynth` kinds |
| Presets | `SettingsState.graphics_preset`, `apply_graphics` |
| Asset tools | `tools/art/asset_audit_4u.py`, `defringe_4u.py`, `paint_weapons_4u.py`, `make_image_prompts_4u.py` |
| QA | see `TESTING-4U.md` |

## For Neon (owner's machine)

```bash
git fetch origin && git checkout playtest && git pull --ff-only origin playtest
godot --headless --path . --editor --import
# Real-GPU benchmark (RTX 3050), three presets, 1080p window:
godot --path . -s res://tools/qa/benchmark_4u.gd -- 10 high
godot --path . -s res://tools/qa/benchmark_4u.gd -- 10 medium
godot --path . -s res://tools/qa/benchmark_4u.gd -- 10 low
# Screenshots at 1080p on the GPU:
godot --path . -s res://tools/qa/capture_4u_screens.gd -- docs/screenshots/4u_gpu 1920x1080
```

Then: open https://uiu82465231-ui.github.io/bingoo/ in Edge / Chromium, press F3 and compare with
`build-info.json`; play a fresh save for 30 minutes (Standard) and log time, route, items, deaths, friction in
`PLAYTHROUGH-4U.md`; review `docs/screenshots/4u/` and mark assets VISUALLY VERIFIED in the register.

## Known limits

Painted art (characters, creatures, Guardians, environments, ship, UI) and music are specified but not produced
(`IMAGE-PROMPTS-4U.md`, `AUDIO-DESIGN-4U.md`). Beacons link only on the same layer of the home planet. Neravoss
combat benchmark ran without the boss spawned (PARTIAL).

## Deployment status

- `playtest` fast-forwarded `f0e7ec6..e2d65d5` (CI 48007599092: 9 / 10 jobs green; `web-qa (commercial-4u)` hit the
  60-minute job limit under CI software rendering at 19 / 22 - the cave step walked on the surface; deploy skipped), then
  `e2d65d5..7cc0f93` with the Web QA limit raised to 90 min and the cave step waiting for the cave prompt.
- **CI run 48021132289 on `7cc0f93`: all 11 jobs success** (build-and-headless incl. 4U QA + asset audit; Web groups
  boot-save-frontier, cave-camera-resources, underground-companions, industry-living-planet, civilization-4o,
  engineering-4p, core-gameplay-4r, world-4t, commercial-4u; deploy).
- `gh-pages` `build-info.json`: sha `7cc0f93abf53c4ef1ef414dfd49fb1ea0f5cec83`, built 2026-12-08T08:36:21Z.
- Live check on the deployed `gh-pages` tree (served locally; public github.io not reachable from the container):
  build-info and in-game F3 SHA match, WASD moves, 0 console / page errors -> `docs/screenshots/4u/45_live_web_f3_sha.jpg`.
  Opening https://uiu82465231-ui.github.io/bingoo/ in a real browser remains for Neon (UNVERIFIED here).
- Later docs commits on `playtest` (shot 45, this section) leave the game code unchanged from `7cc0f93`.
