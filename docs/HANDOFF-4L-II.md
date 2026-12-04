# STARLiT: Phase 4L-II Handoff (Advanced Companions)

Branch `feature/starlit-phase-4l-advanced-companions`, created from `origin/playtest` @ `3a6356d` (Phase 4L).
Map of the feature: [COMPANION-SYSTEM](COMPANION-SYSTEM.md). Tests: [TESTING-4L-II](TESTING-4L-II.md).

## 1. What was built

| Area | Status | Where |
|---|---|---|
| Branching evolution | Done. 6 species have trees: Moss Shellback (Armored → Bastion / Terra → Titan Excavator / Aquatic → Tideback), Prism Crawler, Root Weaver, Lantern Stalker, Hollow Grazer and Shard Strider, with combat / worker / exploration branches. Branch requirements are level, bond, materials, an optional habitat module and research. Identity is kept. | `tools/data/make_creatures_4l.py` (`evolution_tree`), `CompanionState.evolve`, [CREATURE-EVOLUTION](CREATURE-EVOLUTION.md) |
| Traits, levels, skills | Done. Nature traits with caps (max 3, bonus cap). The skill comes from the branch form (`skill_of`). | `companion_state.gd` |
| Breeding genetics | Done. Parent ids, generation (max of parents + 1, capped), and a variant and outcome fixed when breeding starts / the egg is created. Breeding starts at the ship **or beside a Breeding Habitat module**. | [CREATURE-BREEDING](CREATURE-BREEDING.md) |
| Habitats (6 outpost modules) | Done. Feeding Station, Companion Rest Pad, Creature Habitat, Breeding Habitat, Advanced Incubator (+2 slots, aquatic + thermal) and Creature Medical Station. They use normal Build Mode on the surface and underground, with costs, dismantle and painted sprites. | `outpost_4h.json`, `OutpostState.HABITAT_ORDER`, [CREATURE-HABITAT](CREATURE-HABITAT.md) |
| Creature labor | Done. 9 jobs. The Miner → Field Storage → Transporter → Alloy Furnace loop runs in game time (ms ticks, saved). Statuses are visible in the Work tab and on the workers. | `companion_advanced.gd`, [CREATURE-LABOR](CREATURE-LABOR.md) |
| Mounts | Done. Ground / aquatic / cave mounts with Riding and Aquatic Saddles. E rides and gets off (no new key). WASD drives with `mount_scale` (1.42 for Terra), and stamina is spent per second while moving. Safe dismount: the explorer is the body that moves, so getting off leaves them standing where they are, and the mount is placed beside them. The ride also ends by itself when the mount reaches water it cannot swim, a dive it cannot make, missing gear, or no stamina. Aquatic mounts run at 1.0 on land and can dive. | `companion_controller.gd`, [MOUNT-SYSTEM](MOUNT-SYSTEM.md) |
| Environmental pet gear | Done (4L gear + Spore Filter Collar, Oxygen Support Module, Cave Navigation Light). | `add_items_4l2.py`, region profiles |
| AI modes | Done. Assist / Defensive / **Guard** / Passive / Stay / **Return**; Work and Rest are statuses. | `companion_controller.gd` |
| Downed / medical / permadeath | Done. Medkit in the field; the Medical Station treats all. Hardcore death is permanent. | `companion_advanced.gd` |
| Companion UI tabs | Done. Overview, Evolution Tree, Breeding, Habitat, Work, Equipment, History, Codex. Checked at 960×540, 1280×720 and 1920×1080, with no click-through. | `companion_panel_tabs.gd` |
| Art | Done. 36 branch-form sprites and the habitat module sprites with glow, painted by script. | `tools/art/paint_4l2_companions.py` |
| SaveV3 | Done. New optional instance fields plus an optional `companions_4l2` block, restored strictly. Loads pre-4L, the 4L save from 3a6356d, and 4L-II saves. | `game_state_1b.gd`, `save_service.gd` |

## 2. Known gaps (honest list)

- **Nest playthroughs:** no new nest playthrough for L-1 to L-4 or underwater was added in 4L-II. The 4L nest
  tests (`test_companion_rules`, `test_companion_scene`, `web_playthrough_4l.mjs`) still run and pass.
- **Real-GPU benchmark not run.** This container has no GPU. `tools/qa/benchmark_4l2.gd` gave a headless
  CPU-only result; see §5. Run it on a desktop with a GPU to get a real number.
- Structures can still be built on top of a creature nest. When that happens, the nearer E target wins.
  The QA fixture generator now refuses such spots, but Build Mode itself does not.
- Labor output depends on game time. With the software renderer, Web game time ran at about half speed,
  so a 40 s miner cycle took about 80 s of wall time there.

## 3. Controls

Unchanged. Every letter key was already bound, so riding uses **E**: it only mounts when nothing else is the
E target and a saddled mount is within 2.5 m. H opens the Companions UI, B opens Build Mode (habitats are
listed after the outpost modules), and C on a Creature Habitat houses the active companion.

## 4. QA results

| Suite | Baseline 3a6356d | This branch |
|---|---|---|
| Main headless | 1612 / 0 | 1833 / 0 |
| Phase 4L-II QA (new) | — | 312 / 0 |
| 4K, 4J, Explorer, Camera/Boss, Wildlife/Cave, Floor/Minimap, 4I, 4H, 4G, 4F, 4E, 4D, Overhaul, Wetland | 235, 25, 23, 42, 21, 19, 23, 29, 24, 37, 35, 44, 31, pass | identical |
| Web 4L-II playthrough (new) | — | 13 / 0 |
| Web: boot, save 1B, 4I, Floor/Minimap, Cave frontier, Camera/Boss, 4J, 4K, 4L | all pass in CI at 3a6356d | 4/0, pass (exit 0, no FAIL), 6/0, 5/0, 6/0, 5/0, 5/0, 6/0, 12/0 (local SwiftShader run of this build) |

## 5. Performance

`tools/qa/benchmark_4l2.gd` (habitat full, 2 workers, mount active), headless in the cloud container:
2898 frames in 20 s = 144.9 fps, mean 6.90 ms, p95 9.16 ms, physics 7.80 ms/frame (renderer gl_compatibility, display headless, no adapter; 9 creatures, 4 shown at the habitat, 2 jobs). This is **NOT a GPU benchmark**: it is the CPU frame cost only, measured with no rendering.
For a real GPU result, run this on a machine with a GPU:

```bash
godot --path . -s res://tools/qa/benchmark_4l2.gd -- 30
```

## 6. Commits

Split by system: evolution/traits → habitats/labor/saddles/medical → script uids → art → riding/modes/workers →
UI tabs → breeding at the habitat → QA fixtures/suites → docs/CI.

## 7. Screenshots

`docs/screenshots/4l2_01..18_*.jpg` (Web build, SwiftShader), captured by `tools/qa/capture_4l2_screens.mjs`:
01 habitat camp with workers · 02 Overview · 03–09 Evolution Tree, Breeding, Habitat, Work, Equipment, History,
Codex at 1280×720 · 10 riding the Terra Shellback · 11 Feeding Station prompt · 12 Build Mode on Creature Habitat ·
13–15 Evolution / Habitat / Work at 960×540 · 16–18 the same at 1920×1080.
