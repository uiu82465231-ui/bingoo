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

**Report a bug:** press F3, note the SHA shown, take a screenshot, and write: what you did, what you expected, what
happened, the SHA, browser + GPU. Attach the exported save if it is a progression or save bug.

**Check the build:** F3 SHA must equal `sha` in https://uiu82465231-ui.github.io/bingoo/build-info.json.

## Known issues (Phase 4U)

- Most character, creature, Guardian and environment sprites are still the earlier packs; the painted replacements
  are specified but not produced (`IMAGE-PROMPTS-4U.md`, PENDING ART).
- No music yet (brief in `AUDIO-DESIGN-4U.md`); sound is synthesised effects + one settlement ambience.
- Real-GPU performance (RTX 3050 target) not measured yet; Web numbers in CI are software rendering.
- Beacon fast travel links beacons on the same layer only, home planet only, never during combat / Guardian
  encounters / raids, never while swimming or in a vehicle.
- The opening is long for new players on a 3-slot bag (Cargo Expansion helps; partial pickup keeps rewards).

## Readiness assessment (evidence-based)

| Area | State | Evidence |
|---|---|---|
| Functional loop (explore, craft, Guardians, capsule) | READY for testers | all regression suites green, 4R–4U QA, Web QA groups |
| Saves (v1 / v2 / v3, 4O–4U fixtures, malformed refusal, 100-load soak) | READY | `test_phase4u_qa` QA-J, 4O soak |
| Input rules (RMB lock only, E priority) | READY | `test_interact_priority_4u`, camera / RMB QA |
| Web build stability (console errors) | READY | Web QA groups (0 console / page errors) |
| Visual quality vs. the Art Bible | **NOT READY** — PENDING ART | asset register / image prompts |
| Audio / music | **PARTIAL** | synth SFX; no music |
| Performance on target GPU | **UNVERIFIED** — PENDING HARDWARE | `benchmark_4u.gd` ready for Neon |
| Human playtest (30 min, fresh save) | **PENDING HUMAN REVIEW** | agent fresh-save runs only |

Verdict: **functional Closed Alpha (friends & family) — yes; commercial-quality Closed Alpha — not yet**, blocked
on the art pass, music and a real-GPU + human playtest sign-off.
