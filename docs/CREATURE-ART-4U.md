# STARLiT — Creature Art (Phase 4U)

## Behaviour added in 4U (habitats, `HabitatRules4U`)

| Species | Rain | Night | Other | Scene |
|---|---|---|---|---|
| Moss Shellback | shelters (feature habitat) | — | — | Frontier (4N/4T rule kept) |
| Shard Strider | heads for cover (`sheltering_in_habitat`) | hunts (4N) | crystal mist: `ranging_in_mist` | Frontier |
| Root Weaver | `retreating_to_roots` | `weaving` | day: `resting_in_roots` | cave L-2 |
| Hollow Grazer | `huddling` | `resting` | day: `grazing` | cave L-2 |
| Glowfin | `sheltering_deep` (school drops, slows) | `glowing_school` | spore wind: `riding_current` | Shallow Glow Reef |
| Lantern Stalker | — | `lurking` | flashlight within 6 m: `recoiling_from_light` | Luminous Cavern |

Deterministic (pure rules from the saved world clock / weather), never saved, no spawns added: chunk unload /
reload keeps the same animals by id (`test_habitats_4u`). Creature ids, breeding, eggs, evolution, cargo and loot
are untouched.

## Visuals

Existing sprites (4L / 4L-II / night pack). Evolution forms, mount poses, the full animation sets (idle, walk,
run, swim, fly, feed, sleep, alert, attack, hit, flee, work, carry, mount, downed, revive) and Lumen / Emberling
expression sheets are PENDING ART (`IMAGE-PROMPTS-4U.md`, Companion + Wildlife Packs).
