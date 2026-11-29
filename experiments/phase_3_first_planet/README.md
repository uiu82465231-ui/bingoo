# Phase 3 · first-planet traverse on streamed chunks

Open `first_planet_traverse.tscn` in the editor and press **F6** (run current
scene). `project.godot` is unchanged, so **F5** still opens the main game.

| Key | Action |
|---|---|
| WASD / arrows | walk, or swim in the river |
| E | gather fruit / water, start climbing at the ladder foot or top |
| C | craft a trail ration at the lookout camp (1 fruit + 1 water) |
| R | eat a ration |
| K | save (not while climbing) |

## Layout (world coordinates, 1 unit = 1 m, chunks 12 m)

- **River** x 9..15, every z. The x = 12 chunk seam runs down its middle, so
  every crossing swims over a seam. Banks are at y 0 and the bed at y -1.2.
  While in the water the explorer is held at the surface (feet level with the
  banks), so it climbs out onto either bank without a step.
- **Lookout cliff** x 17..23, z -18..-11.6, 2.4 m high. The ladder is on the
  south face at (20, 0, -11.15). The climb ends at (20, 2.4, -12.6), north of
  the z = -12 seam, so chunks load and free during the climb.
- **Sources** with stable IDs: `fruit_west_a` (3, 3), `fruit_west_b` (5, -7),
  `spring_east` (18.5, 3). The **craft camp** is on the deck at (20, 2.4, -15.6).

Every chunk builds only the part of each feature inside it, so seams line up
exactly. The 3 x 3 chunks around the explorer stay resident; the rest are
freed. The camera view (13 m tall) is narrower than that block, so the edge of
the loaded world never shows. A gathered ID is stored in the trail state,
never in a chunk, so a rebuilt chunk does not respawn it.

## Save

`user://phase3_first_planet_v1.json`, separate from the game save:
`{version 1, seed, position, gathered[], fruit, water, rations, hunger,
thirst}`. Loading is strict (unknown source IDs, more supplies than gathered
sources, bad numbers): on error the scene starts fresh and leaves the file
untouched. Writes go through `.tmp` and are verified before replacing the file.

## Tests

- `tests/integration/test_phase3_first_planet.gd` (listed in `tests/run_tests.gd`):
  swim both ways across the seam, climb up and down while chunks stream,
  gather + craft, walk until the source chunks are freed and return, save,
  free the scene, reopen it, invalid save kept.
- Two-process reopen check:
  `godot --headless --path . --fixed-fps 60 --script res://experiments/phase_3_first_planet/reopen_check.gd -- write`
  then the same command with `-- read`.
- Screenshots: `xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture_phase3.gd`

Placeholders only (primitive boxes). On hold this round: vehicles, drones,
extra bosses, new planets, model import.
