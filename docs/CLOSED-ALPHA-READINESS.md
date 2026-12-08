# STARLiT — Closed Alpha Readiness (first planet)

## For testers

**Play:** https://uiu82465231-ui.github.io/bingoo/ (Chromium-based browser recommended: Edge / Chrome; WebGL 2).
The page boots straight into the game; your save stays in that browser (localStorage).

**Controls**

| Key | Action |
|---|---|
| WASD | move · Space dash |
| RMB | target lock only (RMB on empty ground clears the lock; in Build Mode it cancels) |
| LMB | attack / harvest (hold to fire) |
| E | interact (doors, stations, NPCs, beacons, discoveries, ore) |
| F | flashlight · V dive / surface |
| B | Build Mode · 8 Industry · H Companions · I Inventory · O Crafting · J Codex · M Map |
| K / L | save / load · Esc menu |
| F3 | debug overlay (shows the build SHA) |

**Recommended settings:** Esc → Settings → Graphics: *High* on a dedicated GPU, *Medium* on a laptop iGPU,
*Low* if the frame rate drops in big factories (Low turns sun shadows off and cuts particles; gameplay is identical).
Reduced Flash and Screen Shake switches are in the same screen.

**Main objective (first planet):** explore, gather and craft; defeat the three Planet Guardians (Vespara,
Kryolith, Neravoss); craft Guardian gear from their materials; build the 3-chamber Guardian Energy Capsule in the
ship. AETHRON (cave L-5) is optional. You can keep playing on the planet afterwards.

**Save export / import:** Esc → Save → *Export* copies the save as JSON; *Import* loads a JSON save (bad files
are refused and your current game is kept).

**Report a bug:** Esc → Diagnostics (read it, then Copy or Save), or press F3 and note the SHA; take a screenshot and write: what you did, what you expected, what
happened, the SHA, browser + GPU. Attach the exported save if it is a progression or save bug.

**Check the build:** F3 SHA must equal `sha` in https://uiu82465231-ui.github.io/bingoo/build-info.json.

## Known issues (Phase 4V)

- Characters, creatures, Guardians and props still use the earlier sprite packs. 131 production slots are ready
  for painted replacements (IMAGE-PRODUCTION-4V, ASSET-IMPORT-4V), and 0 are delivered: PENDING ART. The explorer
  has no back-facing frames yet.
- Music and ambience are **synthesised placeholder loops** (Music Director, 9 contexts, 6 beds). Final tracks
  and creature voices are PENDING AUDIO (AUDIO-ASSET-MANIFEST).
- Real-GPU performance (RTX 3050 target) is not measured: PENDING HARDWARE. CI and agent numbers are CPU or
  software rendering.
- Beacon fast travel: same layer, home planet only. Not during combat, Guardian encounters or raids, while
  swimming or in a vehicle.
- The Windows build is unsigned (SmartScreen warning).

## Readiness assessment (evidence-based, 4V)

| Area | State | Evidence |
|---|---|---|
| Functional loop (explore, craft, Guardians, capsule) | READY for testers | main suite + 4H–4V QA, Web QA groups |
| Onboarding (tips, Guardian goal, starter bag) | READY (agent-verified) | ONBOARDING-4V, `test_ux_4v`, Web 4V |
| Saves (V1 / V2 / V3, 4O–4U fixtures, malformed refusal, 100-load soak) | READY | `test_phase4v_qa` QA-J, 4U QA-J |
| Audio system (buses, volumes, music contexts) | READY (system) · music **PENDING AUDIO** | `test_audio_4v`, Web 4V |
| Art integration pipeline | **ART INTEGRATION READY** | `test_asset_pipeline_4v`, importer self-test |
| Visual quality vs. the Art Bible | **NOT READY**: PENDING ART | ASSET-REGISTER-4V (0 / 131 delivered) |
| Performance on target GPU | **UNVERIFIED**: PENDING HARDWARE | `benchmark_4v.gd` ready |
| Human playtest (30 min, fresh save) | **PENDING HUMAN REVIEW** | agent runs only (PLAYTHROUGH-4V) |
| Feedback + diagnostics | READY | ALPHA-FEEDBACK-TEMPLATE, Esc → Diagnostics |

## Release status labels (4V)

| Label | Status |
|---|---|
| FUNCTIONAL PLAYTEST READY | **yes** |
| ART INTEGRATION READY | **yes**: slots, importer and fallbacks tested; no art delivered |
| PENDING ART | **yes**: 131 / 131 slots |
| PENDING HARDWARE | **yes**: RTX 3050 benchmark not run |
| PENDING HUMAN REVIEW | **yes**: human playtest, art and audio sign-off |
| CLOSED ALPHA READY | **friends-and-family functional alpha: yes**; commercial-quality closed alpha: **not yet** (art, music, GPU and human sign-off) |

Player-facing guide: `ALPHA-PLAYER-GUIDE.md`. Feedback form: `ALPHA-FEEDBACK-TEMPLATE.md`.
