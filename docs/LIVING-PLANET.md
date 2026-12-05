# STARLiT Phase 4N — Living Planet & Dynamic Ecosystem

The home planet now runs on one clock. Weather, light, seasons, the marsh pods,
the animals, the trader and the Grow Beds all read it, so the world changes
while you play and stays the same after a save and reload.

## The first loop (what a player discovers without F3)

1. Leave the ship with Lumen on **Follow**. The HUD status panel (top left)
   shows a new line: light phase · season · day, then the weather.
2. The **forecast** comes about 20 s before an event: the HUD turns amber
   ("Forecast: Spore wind in 14s (reeds lean east)"), a chime plays, the
   marsh reeds lean harder, and mint spore motes start to drift around the
   explorer. The first time, a toast points to the marsh (north-east).
3. **Spore wind** (active): the moths leave the reeds and fly lily to lily.
   Each feed carries pollen to the paired bankside pod. A pod that opens glows
   **mint** with a ring at its foot.
4. Lumen (Follow) drifts toward a ready pod within 10 m, pings it, and the
   Lumen HUD line reads "senses ready pollen N m away".
5. RMB-lock the pod (or face it) and press **E**: a 0.9 s harvest hold.
   Moving, getting hurt or stepping away cancels it, and then nothing changes.
   At the end, +1 Wetland pollen lands in the bag (it is added to the Codex),
   and the pod shrinks to a navy bud with a faint cyan pulse (recovering).
6. Back at a Grow Bed: **E** plants the pollen. Water it with E (Clean water,
   or a Condenser within 7.5 m), or let **alien rain** water open-air beds.
7. **K** saves. After a reload the clock continues, the storm keeps its place,
   and harvested pods stay harvested.

## Rules (`scripts/game/planet_state.gd`, `state.planet`)

| Piece | Rule |
|---|---|
| Clock | `world_ms` (whole ms) + `world_seed` (tuning `planet.default_seed` 4242). It advances only on the home planet during play. |
| Light | `day_ms` 480 000 (8 min): misty dawn < 0.25, blue dusk < 0.6, deep night. Twilight only: ambient and moon light never drop below 0.42. |
| Seasons | spore → wet → spore…, each `season_days` 3 days (24 min). Spore season: spore wind weight 5 (rain 3), moth nectar rest 6 s, spore winds +10 s. Wet season: rain weight 5 (spore wind 3), Grow Beds grow at 1250 ‰. |
| Weather segments | Segment *n* = [calm][forecast][active][ending]. Its kind is `hash(seed, n)` weighted by the season at its start. Segment 0 is a spore wind (40 s calm, 60 s active). Every 3rd segment is a spore wind, so pollen is available in every season. Saved: `seg_idx`, `seg_start_ms`. |
| Spore wind | Sets `eco.pollen_air`: moths pollinate only while it blows (active + ending). |
| 4E view | The planet writes `eco.weather_ms`: the calm window during calm/rain, the forecast ramp at the end of the calm window, and the breeze window during the wind. 4E code and tests read it unchanged. |
| Rain | Waters every surface Grow Bed at stage 1–3 that is not watered, at most once per rain event (`rained_beds {sid: seg_idx}`). Underground beds use their own water rules. No beds exist aboard the ship. |
| Crystal mist (rare) | 30 % of calm-kind segments from #3 on. Site from `crystal_mist.sites`. A discovery point is open during active + ending. Rewards land all-or-nothing; with a full bag the point stays. `mist_claimed` records the event so the reward is never paid twice. |
| Factory noise | Every 1 s of world time, rebuild an 8 m grid of surface industrial machines whose status is Working / Low Power / Moving. Disabled, No Power, Waiting and Idle machines are quiet. Animals query `noise_source_near(pos)` (radius 7 m). The grid is not saved; it is rebuilt from state. |

Saved block: SaveV3 `planet_4n` =
`{version, seed, world_ms, seg_idx, seg_start_ms, rained_beds, mist_claimed, hints}`.
Restore is strict and all-or-nothing:
- every key must be present and no unknown keys are allowed
- values must be whole ms
- `seg_start_ms` ≤ `world_ms`, and `world_ms` must lie inside the saved segment
- rain and mist marks may not be newer than the segment
- hints must be known

A save without the block (pre-4N) starts a fresh clock. A corrupt block fails the whole load.

## Time behaviour

| Situation | Planet clock | What you see |
|---|---|---|
| Walking across chunk seams / Frontier chunks | runs | Weather is global; animals are re-chosen by the stream centre only. |
| Rover, drone flight | runs | Same as walking. |
| Diving (pond, underwater) | runs | Surface rain/motes keep falling around the explorer. |
| Caves / underground layers | runs | No rain or motes; the HUD line reads "Surface: …" so you know what waits upstairs. |
| Aboard the ship | runs | No rain or motes inside; light phases apply. |
| Spore moon / other planet | **paused** | The moon keeps its own environment; the HUD line is hidden. |
| Pause / panels that stop the tree | paused | Physics stops, so the tick stops. |
| Game closed | paused | No offline catch-up (same as the 4E pods). |
| Reload | continues from the saved ms | The same segment, phase and remaining time; nothing is re-rolled. |

## Animals (`frontier_controller.gd`, `wetland_ecology.gd`)

- **Wetland moths (marsh):** roost by the reeds in calm, shelter low under the
  pads in rain, and feed lily to lily in the spore wind (pollinating). They
  flee the explorer within 2.4 m.
- **Frontier moths:** flock; ride the wind north-east in the spore wind;
  shelter low in rain.
- **Moss Shellback (herbivore):** forages between home and anchor; in rain it
  goes home and tucks into its shell.
- **Shard Strider (predator):** patrols. At deep night or in the spore wind it
  hunts the nearest other-species animal within 9 m. On reaching it, the prey
  bolts (3.5 s) and the strider returns home with an 8 s cooldown. There is no
  kill, so loot and population never change.
- **Everyone:** backs off from a working machine and returns once it is quiet.
  Walkers step only onto low, flat floor found by a down ray (never trunks,
  rock tops or pond water); when blocked they side-step. Movement stays inside
  the chunk's inner rect (Frontier seams). Animals keep a 1.2 m gap to each
  other (`SEPARATION_M`), so flocks never stack and an RMB click resolves the
  animal it is drawn on.
- **Population:** `MAX_WILDLIFE_TOTAL` 10. Which animals fill the cap depends
  only on the stream centre chunk and the resident set (nearest chunks first),
  so walking back to a spot shows the same animals. Behaviour is derived from
  state; nothing per animal is saved. Pets and tamed creatures (4L) are not
  frontier wildlife and are never touched.

## Camp and companions

- **Nomad Trader** (`Level/ForestCamp/Trader`, with its `Use` point and art)
  eases under the dome tent front (local 1.05, 0.95) while it rains and returns
  afterwards. The E point moves with it and stays reachable from the open side.
- **Lumen (Follow):** pod hint (above). Follow / Work / pet pad roles are
  unchanged. The 4L Assist rules (releasing RMB-locked calm animals) are not
  touched.

## Ownership map (who owns time, state and drawing)

| System | Time | Saved state | Drawing |
|---|---|---|---|
| PlanetState | `world_ms` (whole ms, home only) | `planet_4n` | — |
| EcosystemState (4E) | pod recovery ms (home only); `weather_ms` is a planet view | `ecosystem` | — |
| WetlandEcology | reads eco + planet | — | moths, reeds, pods (3 states), spore bursts |
| OutpostState Grow Bed | `grow_ms` × `grow_rate_pm` (planet) | `outpost` | OutpostController |
| IndustryState (4M) | fixed 100 ms steps | `industry_4m` | IndustryController (planet only reads statuses) |
| Frontier wildlife | derived each frame | — (cap set by position) | FrontierController |
| Companions (4L/4L-II) | own ms | `companions_4l(2)` | CompanionController (untouched) |
| PlanetController | reads planet | — | HUD weather line, light, rain/motes, trader, mist point, Lumen hint |
| HUD / minimap | — | — | `hud_1b.set_weather`, `pet_hint`; minimap unchanged |

## Future events (not on the roadmap yet)

These are documented only; none exist in code:
- **Magnetic storm:** compass/minimap jitter, drone range halved, cargo drones grounded. Needs its own segment kind and drone rules.
- **Eclipse:** a deep-night override with bright fungal glow. Needs readable-light QA before it can ship.
- **Meteor shower:** falling crystal chunks at seeded sites. It would reuse the mist claim pattern (one claim per event).

Each would be a new `KIND_*` with its own weight, forecast signal and claim record in `planet_4n` (bump `version`).
