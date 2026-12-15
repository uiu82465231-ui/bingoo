# Canopy B · Guardian moves

Reference game revision `7bbc76b179bb4a2390fee2e4a4539fecc8838a49`.
Before this pass each Guardian had one generic telegraph and one attack pose.
In B each skill now has a strip of five 224 px frames, anchored at (112,176).
The first three follow elapsed warning time, the last two follow execution.
The renderer never advances combat. Landing a hit, interrupting the wind-up,
opening the weak point and starting hazards remain the boss controller's job.
Keep the six standard poses for other states, missing sheets and slot fallback.

## Register

All times below are Standard data seconds. Frame quantisation follows the
existing physics tick. The data source is `data/definitions/guardian_combat_4w.json`.
Each ID maps to `assets/sprites/studies/B/skill_<id>.png`.

| Guardian | ID | Warning / execute | Base damage | Pose and floor mark | Status |
|---|---|---|---|---|---|
| Vespara | claw_rush | 0.95 / 0.40 | 1 | Compress then reach with both talons, split forward claws | 5/5 |
| Vespara | spore_bloom | 1.10 / 0.10 | 1 | Lift spore clusters, petals between hazard spokes | 5/5 |
| Vespara | sweeping_claw | 0.75 / 0.15 | 1 | Load one side and rake across, three arcs inside the fan | 5/5 |
| Kryolith | crystal_quake | 1.20 / 0.15 | 1 | Raise fists then slam, fractured disk and second ring from phase 2 at +0.6 s | 5/5 |
| Kryolith | crystal_eruption | 1.20 / 0.15 | 1 | Raise shard fists, six pointed crystals on each zone | 5/5 |
| Kryolith | resonance_beam | 1.00 / 0.50 | 1 | Focus a prism between the fists, twin filaments along the lane | 5/5 |
| Neravoss | tidal_charge | 1.05 / 0.50 | 2 | Sweep fins back then forward, forward wave crests | 5/5 |
| Neravoss | pressure_pulse | 1.45 / 0.15 | 1 | Inflate concentric rings, paired pressure marks | 5/5 |
| Neravoss | current_surge | 1.00 / 1.40 | 0 | Draw hands in, reverse chevrons show pull toward the boss | 5/5 |

No missing warning or execution strip in the nine current skills. Recovery,
enrage, idle and defeat keep their existing shared poses per boss. No separate
eight-view turntable or extra recovery strip per skill. No Pod or vehicle edits.

## Reproduce

Run from the original project root with an isolated user profile.

```sh
python tools/art/paint_guardian_skills.py
godot --headless --editor --import
STARLIT_TEST_ONLY=test_canopy_guardians godot --headless --fixed-fps 60 -s tests/run_tests.gd
godot --headless --fixed-fps 60 -s tools/qa/canopy_guardians.gd
godot --headless --fixed-fps 60 -s tests/qa/test_guardian_combat_4w1b_qa.gd
godot --disable-render-loop --fixed-fps 60 --audio-driver Dummy -s tools/qa/canopy_guardians.gd -- /tmp/guardian-film
ffmpeg -framerate 12 -i /tmp/guardian-film/frame%04d.png -c:v libx264 -pix_fmt yuv420p guardians.mp4
```

The last scene probe deliberately selects each attack and resets positions, gear,
health and oxygen between cases using the existing 4W fixtures. It records
actual physics updates and records the second quake wave. The additional
in-suite check projects glyph vertices into the same shape used by combat.
Watch the turn and lock of the lane, the near and far edges of the ring, and
the explorer behind the crystal at (52.1, -11) in the Kryolith test.
