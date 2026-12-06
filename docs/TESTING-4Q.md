# STARLiT Phase 4Q — Verification & Regression Matrix

## Phase 4Q Suites
| Suite | File | Scope | Result |
|---|---|---|---|
| **Phase 4Q Core Systems & 4P Gap Closure** | [`tests/unit/test_phase4q_systems.gd`](../tests/unit/test_phase4q_systems.gd) | Opening, Contextual Tips, Discoveries, Explorer/Standard/Hardcore, Inventory QOL, Raid Construction Damage/Repair, Bio-Fuel & Crystal Resonance Power, 30m Analytics Rollover, 7-Chapter Story & Planet Completion, Settings, Save Export/Import, WeakRef GC | **28 / 28 PASS** |
| **Phase 4Q Integrated 3D QA & 100-Load Soak** | [`tests/qa/test_phase4q_qa.gd`](../tests/qa/test_phase4q_qa.gd) | Fresh New Game boot, 5 critical world seams, all 7 Menu screens across 4 resolutions, Notification Queue, Inventory QOL, Save Export/Import, 5 legacy saves, 100-load memory soak | **12 / 12 PASS** |
| **Phase 4Q Real-Input Web QA** | [`tests/web/web_playthrough_4q.mjs`](../tests/web/web_playthrough_4q.mjs) | Real Edge WebGL: `[Esc]` Main Menu, Story, Settings toggle + reload persistence, WASD, `[I]` Inventory, `[K]` Save, `[F3]` SHA, 0 console/page errors | **PASS (0 errors)** |
| **Full Headless Regression** | [`tests/run_tests.gd`](../tests/run_tests.gd) | All 49 unit & integration suites (Phase 1A–4Q) | **2,883 / 2,883 PASS** |

## Visual Evidence (`docs/screenshots/4q/` + `docs/screenshots/4p/`)
- `docs/screenshots/4q/01..10`: Real RTX 3050 1280×720 screenshots of Opening Sequence, Main Menu, New Game Setup (3 difficulties), Save Export/Import, Settings, Controls, 7/7 Planet Completion Summary, Inventory QOL, Star Map Planet Complete Banner, and Contextual Tips.
- Combined with `docs/screenshots/4p/01..29` (29 RTX 3050 shots) + live GitHub Pages Web F3 shot (`30+` verified live-engine screenshots total).
