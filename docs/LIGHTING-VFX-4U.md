# STARLiT — Lighting & VFX (Phase 4U)

## Light language (Art Bible §3)

Amber = safety / base · mint-cyan = discovery / resources · magenta-crimson = danger / Guardian · violet =
ancient technology. 4U content follows it: active beacons mint and inactive amber, grotto crystals and waterfall
cyan, sunken-ruin glyphs violet, reef vent cyan, Guardian telegraphs in each Guardian's colour.

## Added in 4U (in the game, tested)

| Effect | Where | Rules | Test |
|---|---|---|---|
| Guardian telegraph v2 | `ActionJuice.spawn_guardian_telegraph`, used by `GuardianBoss` | shape per Guardian (Vespara ring + 3 claw chevrons, Kryolith hexagon, Neravoss double wave ring), dashed border that turns, centre fill that reaches the border at the hit moment, frees itself after `duration` + 0.1 s | `test_presentation_4u` |
| Weapon-coloured muzzle flash + sparks | `PlayerVisual.on_shot` | colour from the weapon's `sandbox_4s.json` colour (same as its projectiles) | `test_presentation_4u` |
| Held weapon glow | `PlayerVisual` `HeldWeaponGlow` (unshaded) | only the emitter parts glow | `test_presentation_4u` |
| Waterfall + mist + foam | `UndergroundController._build_waterfall`, `shaders/waterfall_4u.gdshader` | stepped (pixel) streaks scrolled by time, CPU mist 42 (18 on Low) | `test_waterfall_cave_4u` |
| Underwater clue lights + bubbles | `ExplorationController4T._dress_underwater` | per discovery: cyan vent bubbles, violet ruin glyph light, deep cyan scale-mark light | `test_aquatic_4u` |
| Beacon prism light + contact shadow | `BeaconController4U._build` | 4 m omni, colour by activation | `test_beacon_travel_4u` |
| Graphics presets | `SettingsState.apply_graphics` | Low: sun shadows off, MSAA off, particles ×0.4 · Medium: shadows (2048 atlas), particles ×0.7 · High: shadows (4096), MSAA 2×, particles ×1.0 · gameplay never reads it | `test_presentation_4u` |

## Lifetime / cleanup

Every one-shot effect frees itself: bursts (`CPUParticles3D` one_shot + timer), telegraphs (tween callback), muzzle
flash (animation_finished → hidden). Persistent emitters (grotto mist, clue bubbles) belong to their chunk / layer
root and are freed with it (layer change, chunk unload). Transit / memory: `tools/qa/benchmark_4u.gd` and
`memory_loop_4o.gd` report node / orphan deltas.

## Accessibility

Screen shake, Reduced Flash and particle quality settings remain; the telegraph keeps shape + motion when flash is
reduced, so attacks stay readable without colour or bright flashes.

## PENDING

Rain wet-surface highlights, wind sway on foliage sprites, per-material impact sprite sheets (ore sparks /
wood chips / plant bits as textures), projectile trail ribbons per family and phase-transition / victory VFX
sheets are listed in `IMAGE-PROMPTS-4U.md` (VFX Pack) — PENDING ART.
