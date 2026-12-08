# STARLiT — Performance (Phase 4V)

## 1. Benchmark (`tools/qa/benchmark_4v.gd -- 3`)

**Kind: NOT a GPU benchmark.** It ran headless with the GL Compatibility renderer, 1280×720 logical, preset High,
seed 40291, in the CI-class Linux container. Numbers are CPU frame cost (script + physics). The headless frame
pacing caps at about 145 FPS. Draw calls and VRAM read 0 because nothing is rendered.

The **RTX 3050 target is PENDING HARDWARE**. Run
`godot --path . -s res://tools/qa/benchmark_4v.gd -- 10 high` (then `medium`, `low`) in a 1080p window on that
machine.

| Scenario | avg FPS | mean ms | p99 ms | 1 % low FPS | script ms | nodes | peak voices | audio players |
|---|---|---|---|---|---|---|---|---|
| warmup | 145.9 | 6.85 | 10.21 | 92.0 | 1.76 | 2910 | 0 | 8 |
| 01 Ship Hub + Energy Capsule | 145.1 | 6.89 | 10.30 | 87.6 | 2.30 | 2926 | 0 | 8 |
| 02 dense Giant Root Forest | 145.0 | 6.90 | 12.76 | 73.3 | 4.11 | 3565 | 1 | 8 |
| 03 Wetlands + rain | 145.0 | 6.89 | 13.16 | 69.0 | 4.25 | 3509 | 1 | 8 |
| 04 Crystal Highlands | 145.1 | 6.89 | 12.64 | 73.8 | 3.33 | 3556 | 1 | 8 |
| 05 Frontier streaming | 145.1 | 6.89 | 12.51 | 75.0 | 4.76 | 3386 | 1 | 8 |
| 06 Underground L-5 | 145.1 | 6.89 | 11.44 | 80.7 | 5.98 | 3661 | 1 | 8 |
| 07 underwater abyss | 144.9 | 6.90 | 13.11 | 65.8 | 5.98 | 3425 | 1 | 8 |
| 08 wildlife + companions | 145.0 | 6.89 | 12.51 | 71.2 | 5.55 | 3472 | 1 | 8 |
| 09 Vespara combat (engaged) | 145.0 | 6.89 | 11.07 | 79.8 | 5.14 | 3072 | 1 | 8 |
| 10 Kryolith combat (engaged) | 145.0 | 6.89 | 13.12 | 72.4 | 3.79 | 3456 | 1 | 8 |
| 11 Neravoss combat (engaged, diving) | 145.0 | 6.89 | 11.28 | 86.9 | 2.87 | 3425 | 1 | 8 |
| 12 modular spaceship | 145.1 | 6.89 | 10.28 | 92.0 | 2.81 | 2953 | 1 | 8 |
| 13 factory, 242 buildings | 143.4 | 6.97 | 19.47 | 44.1 | 123.6 * | 5743 | 1 | 8 |
| 14 factory + raid + rain + capsule | 142.9 | 7.00 | 21.16 | 42.1 | 4.76 | 5478 | 1 | 8 |
| 15 settlement with NPCs | 143.4 | 6.97 | 20.37 | 44.8 | 5.45 | 5824 | 1 | 8 |
| 16 **Mistfall Grotto** (new) | 144.9 | 6.90 | 17.81 | 52.1 | 4.43 | 3744 | 1 | 8 |
| 17 **Underwater Reef** (new) | 137.0 | 7.30 | 22.67 | 33.7 | 4.75 | 6089 | 1 | 8 |

\* Scenario 13's script average includes the one-off factory build and sync of 242 buildings in its first frames.
It read 68.6 in the previous run and its mean frame stays at 6.97 ms. This is a single spike, not sustained cost.

**Guardian scenarios (V0 fix):** every Guardian spawned and engaged before measuring.
- `spawn_wait_frames` was 0, 3 and 0.
- The boss states were AWAKENING with HP 570 / 880 / 1174.
- In 4U, "Neravoss combat" measured an arena with no boss.

**Audio metrics:**
- **Peak SfxSynth voices:** 1 of 8 in every scenario. Headless counts admissions, and the benchmark fires only a
  few shots.
- **AudioStreamPlayer nodes:** 8 throughout: the director's 4 plus 4 settlement and ambience players. This never
  grew.
- **Music labels:** the benchmark prints the music context at the end of each window. In scenario 09 it read
  `ship_hub`, a benchmark staging artifact. A direct probe confirms that the engaged Vespara gives
  `guardian_combat`; the real-scene contexts are covered by 4V QA-H and the Web 4V run.

**Transit + beacon rounds (3 + warm-up):**
- 4 / 4 beacon round trips.
- After warm-up: nodes +0, orphans 0, objects +0, static RAM +0.0 MB, resident chunks 0 → 0. **PASS.**
- In one round, wildlife or a Guardian on the route had hurt the explorer, so the 6 s combat hold correctly
  refused travel. The benchmark records this (`rounds_with_combat_hold_cleared=1`) and clears the hold, because it
  measures cost, not that rule.

## 2. Memory (`tools/qa/memory_audit_4v.gd -- 300`)

300 loads of the 4U fixture, sampled every 25 loads after a 10-load warm-up:

| Window | static RAM / 100 loads | nodes | orphans | resources | audio players | SFX cache | replaced states alive |
|---|---|---|---|---|---|---|---|
| 10 → 100 | +0.00 MB | +0 | +0 | +0 | +0 | +0 | 0 |
| 100 → 200 | +0.04 MB | +0 | +0 | +0 | +0 | +0 | 0 |
| 200 → 300 | +0.04 MB | +0 | +0 | +0 | +0 | +0 | 0 |

Objects grow by +100 per 100 loads, but those are the audit's own WeakRef list (one per load).

**Conclusion: no leak.** The 4U benchmark's "+2.6 MB drift" was measured from a cold start (first-load caches).

Also green:
- `test_phase4v_qa` 100-reload soak: replaced states alive 0, orphans +0, static RAM +0.0 MB;
- `memory_loop_4o` (10 loops): growth +0 everywhere.

## 3. Costs added by 4V

| Feature | Cost |
|---|---|
| Music Director | 4 players total, created once. Each placeholder loop is 8 s × 16 kHz mono (256 KB as 16-bit). It is built one loop at a time under a **1.5 ms per-frame budget** (500-sample slices). Natively that is about 110 frames per loop (≈ 2 s), longer on Web; it was 5 000 samples per frame per loop before 4V-16. Loops are cached per context. At most 15 cached loops ≈ 3.8 MB. A delivered `.ogg` replaces a synth loop |
| `SfxSynth` | unchanged cache; the repeat guard reduces multi-ray shotgun voices to 1 |
| HUD tracker | text rebuilt only when Guardian records, capsule or planet change (signature check) |
| Bag icons | 7 PNGs of 48 × 48 plus the 4R / 4S icons, loaded once at HUD setup |
| Auto tips | condition check every 0.5 s (bag / guardians / flags; `completion_summary` only for the last tip) |

## 4. Web (software rendering)

Web 4V (SwiftShader, CI-class machine) ran 22 / 22 with no console errors. The fresh-save run took 504 s of
real time for 123 s of game time while two other heavy jobs ran, so it is not a frame-rate measurement.

Real-browser frame rates on a GPU are **PENDING HARDWARE / HUMAN** (F3 shows FPS).
