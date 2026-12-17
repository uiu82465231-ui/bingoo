# Sprint 7 — colossal 3D alien megafauna

The explorer is 1.8 m tall. Sizes are taken from the rest-pose part layout (`MegafaunaMeshS7.assembled_aabb`), which the suite checks.

| Species | Temperament | Height | Length | Wingspan | vs explorer |
| --- | --- | --- | --- | --- | --- |
| `canopy_titan` | peaceful, defensive when attacked | ~10.1 m (head ~9.7 m, antler fronds ~10.1 m) | ~13.7 m (body 8 m) | — | ~5.6x taller |
| `sky_leviathan` | peaceful, never hittable | body ~2.6 m thick, flies 9–14 m up | ~10 m body (+ ~4 m glow tendrils) | ~13.5 m | ~7.5x wider |
| `basalt_behemoth` | hostile, territorial | ~5.9 m (dorsal crystal spikes) | ~9.7 m incl. tail and head | — | ~3.3x taller |

## Models (`scripts/world/megafauna_mesh_s7.gd`)
Procedural faceted vertex-coloured parts with pivots (cached, the WorldMeshBuilderS5 materials, no `.glb`):
* Titan: heavy rounded body with a pale belly, moss and fungus gardens on the back with glowing caps and fronds, long curving
  neck and head (glowing eyes, antler fronds), tail, 4 pillar legs with toes.
* Leviathan: manta / sky-whale body with glowing back spots and eyes, two swept wings with a glowing rim, three trailing glow tendrils.
* Behemoth: armoured basalt body with plates, amber / violet dorsal crystal spikes, horned head with glowing eyes, stub tail,
  4 thick legs.
Animation (`MegafaunaBodyS7._animate`): diagonal leg stride, neck sway, tail swing, a slight body bob; wings flap and tendrils trail
for the Leviathan. The Leviathan casts a soft shadow disc on the ground.

## AI (`scripts/game/megafauna_brain_s7.gd`, pure, integer ms, `WorldWrap.wrapped_delta`)
* Titan: wanders around its home, sheds a glowing pod every 45 s (E: Luminous Tissue + Bio Filament). It turns hostile only when
  damaged. It then closes in and answers with a 1.4 s telegraphed stomp (6.5 m ring, 3 damage, knockback 6). It calms down after 20 s
  without being hit, or when the explorer leaves, and walks home.
* Behemoth: aggro inside 16 m. At close range: a 1.2 s telegraphed Ground-Slam Shockwave (expanding ring, 7 m radius, 3 damage,
  knockback 7, 4.2 s cooldown). At 7–13 m: a 0.8 s telegraphed charge lunge (2 damage, knockback 5). Leash 30 m, then it retreats home.
* No aggro, and any wind-up fizzles, when the explorer is aboard the ship, in a vehicle, flying the drone or downed, or when enemy AI
  is off (test boot). A blocking modal freezes the body completely (`ModalFreeze`).
* Footsteps play a low thud and, within 18 m (Titan) / 14 m (Behemoth), give a small camera micro-shake (respects Settings →
  Screen Shake). Shockwaves shake more.
* Drops on defeat (bag, overflow to the ship locker):
  * Behemoth: Bio Core (the bioluminescent core), Chitin Plate ×3, Raw Alien Meat ×2, Basalt Core ×3, Alien Hide ×2, plus a bonus
    Bio Core roll.
  * Titan: Bio Core ×2, Luminous Tissue ×3, Alien Hide ×2.
  * Defeats are recorded with `HarvestState.register_capture` (respawn after 20 min, saved in `resources_4j`).

## Spawning (`scripts/game/megafauna_s7.gd`, `scripts/world/megafauna_controller_s7.gd`)
A territory is a Frontier chunk chosen by a seeded hash (1 in 6 for ground species, 1 in 5 for the Leviathan). It must be in the
species' biome (Titan: Giant Root Forest and Wetlands; Behemoth: Crystal Highlands; Leviathan: all). Ground giants never use the
main trail band (cz 0). The home must keep 35 m (+ half the wander radius) from:
* the landing / ship / river / camp / quarry core rects and the SafeSpawn clearing;
* the Frontier Gate and the Luminous Cavern entrance;
* every settlement clearing and dungeon gate.

Distances are wrapped. The controller keeps one body per species (at most 3) for the nearest territory within 4 chunks of the
explorer. Bodies are children of `FrontierController.megafauna_s7` in the group `megafauna_s7` only. They are drawn at
`WorldWrap.nearest_image` of their canonical position, so the seam needs no shift.

Weapons hit the enemy-layer hit box: `ClickOrders.is_target_alive` accepts the group, so hitscan, shotgun and lock-on work. The
bodies have no world-layer collider. Sprint 8 adds one exception, the Canopy Titan's separate `ClimbFrame` child: climbable leg
pillars under a deck, open underneath, so it never traps the explorer. See `docs/SYMBIOSIS-S8.md`.

Tests: `tests/integration/test_sprint7_megafauna.gd`.
