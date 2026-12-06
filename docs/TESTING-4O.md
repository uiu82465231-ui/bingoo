# STARLiT Phase 4O — Testing

How to run every Phase 4O check, what each one covers, and the latest results.
Results in the tables were measured on the branch head named in [HANDOFF-4O](HANDOFF-4O.md).

## 1. Commands

```bash
# once per checkout (new class_name scripts)
godot --headless --path . --editor --import

# main suite (unit + integration, 4O suites included)
godot --headless --path . -s res://tests/run_tests.gd
# one suite only
STARLIT_TEST_ONLY=test_dungeon_defense_scene godot --headless --path . -s res://tests/run_tests.gd

# Phase 4O QA (sections QA-A .. QA-I, real held keys / clicks in the real scene)
godot --headless --path . -s res://tests/qa/test_phase4o_qa.gd

# P1 hotfix: reload / raid save integrity (main suite) and the 100-load soak
STARLIT_TEST_ONLY=test_reload_raid_4o godot --headless --path . -s res://tests/run_tests.gd
STARLIT_TEST_ONLY=test_save_compat_4o godot --headless --path . -s res://tests/run_tests.gd
godot --headless --path . -s res://tests/qa/test_reload_soak_4o.gd -- 100
QA4O_ONLY=eg godot --headless --path . -s res://tests/qa/test_phase4o_qa.gd   # only QA-E and QA-G

# regressions run by CI on every playtest push
for q in test_phase4i_qa test_frontier_floor_minimap_qa test_frontier_wildlife_cave_qa test_camera_rmb_boss_qa \
         test_explorer_field test_phase4j_qa test_phase4k_qa test_phase4l_advanced_qa test_phase4m_qa \
         test_phase4e_qa test_phase4n_qa test_phase4o_qa test_reload_soak_4o; do
  godot --headless --path . -s res://tests/qa/$q.gd || break
done
godot --headless --path . -s res://tools/qa/memory_loop_4o.gd -- 10

# Web (QA-J): export once, serve, run the real-input playthrough
mkdir -p build/web && touch build/.gdignore
godot --headless --path . --export-release "Web" build/web/index.html
cp data/build_info.json build/web/build-info.json
python3 -m http.server 8793 --bind 127.0.0.1 --directory build/web &
node tests/web/web_playthrough_4o.mjs "http://127.0.0.1:8793/index.html?noenemy" /tmp/web4o

# fixtures used by QA-J (rewritten from the current rules)
godot --headless --path . -s res://tools/qa/make_save_fixture_4o.gd -- tests/fixtures/saves/save_v3_4o_loop.json loop
godot --headless --path . -s res://tools/qa/make_save_fixture_4o.gd -- tests/fixtures/saves/save_v3_4o_defense.json defense

# performance (section 16): headless = CPU frame cost only; run without --headless on a GPU machine
godot --headless --path . -s res://tools/qa/benchmark_4o.gd -- 22 2
godot --path . -s res://tools/qa/benchmark_4o.gd -- 22 2

# balance probe: lock + hold fire vs the Sanctuary defender, standing vs stepping out of telegraphs
godot --headless --path . -s res://tools/qa/probe_defender_fight.gd

# screenshots (section 20, shots 1-23) with a display
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
    -s res://tools/qa/capture_4o_screens.gd -- docs/screenshots/4o
```

Tests write only under `user://test_saves/…`; the player save is never touched.

## 2. Suites added in 4O

| Suite | Kind | Covers |
|---|---|---|
| `tests/unit/test_civilization_rules.gd` | unit | factions, reputation tiers, settlements, NPC routine table |
| `tests/unit/test_economy_quest_rules.gd` | unit | prices (clamps, rounding, no buy/sell loop), stock/restock, quests (accept, objectives, deliver, claim once, repeat cooldown, old-save predicates) |
| `tests/unit/test_dungeon_defense_rules.gd` | unit | 5 puzzle types solvable from every start, doors, fights, chest once, loot RNG, defense HP/ammo/power/filters, gates, raids lifecycle, patrol gating |
| `tests/integration/test_settlement_scene.gd` | scene | 4 settlements, 16 NPCs, routines, shelter, dialogue/trade/journal windows at 4 resolutions, ambient + alerts, emblems |
| `tests/integration/test_dungeon_defense_scene.gd` | scene | gates, zones, puzzles by E, enemies, chest, exit, save inside, Build Mode defense, turrets, raids, patrols |
| `tests/integration/test_save_compat_4o.gd` | scene | SaveV3 with / without every 4O block, fixtures from 1B/2A/4N, strict rejection of bad blocks |
| `tests/integration/test_reload_raid_4o.gd` | scene | P1: 10 loads free every replaced GameState1B and quests still work; forged raid blocks (no raiders, wrong wave / lane / kind, result in the wrong phase, repeated or future win record) are INVALID with game and file unchanged; game-made saves in every raid phase (incl. last raider at 0 HP before the next tick) load and the raid is won and paid once; 5 fixtures still load |
| `tests/qa/test_reload_soak_4o.gd` | QA | P1: 100 loads after a warm-up; old states freed at 10 / 50 / 100; nodes, orphans, objects (minus the soak's own WeakRefs), static RAM flat; Quest / NPC / Trading / Raid afterwards |
| `tests/qa/test_phase4o_qa.gd` | QA | O0 marsh gap + controls; QA-A..QA-I (see §3) |
| `tests/web/web_playthrough_4o.mjs` | Web | QA-J real-input loop (see §4) |

## 3. Section 15 QA map (headless, `test_phase4o_qa.gd`)

| Section | What runs (player actions are held actions / E / clicks) |
|---|---|
| QA-A Movement | walk + Dash through all 4 settlement gates and back; buildings are solid; Rover drives to the grove and is refused at a dungeon gate; riding a saddled Shellback through the Kharuun gate; marsh gap both ways |
| QA-B NPC | discover, E talk (no WASD leak while talking), rep up (Verdari quest) and Ashen down (kill), Kharuun guard DEFEND on a hostile, rain SHELTER, stream out/in without duplicates, reload |
| QA-C Trading | click Buy disabled at 0 credits, Buy 1 / 3, out of stock, bag full, click Sell, Allied discount, restock over time, reload exact credits / stock / bag |
| QA-D Quests | E talk, click Accept, concurrent quests, objectives, reload before claim, click Turn in, reload after claim (no second payout) |
| QA-E Dungeons | all 4 sites: walk + E entry, every room's puzzle by E / walking, real shots on defenders, chest once, every door walked, floor held, minimap rooms, companion follows, save/reload inside, portal exit, re-entry shows the cleared site |
| QA-F Combat | RMB lock + LMB on a patrol raider, miss, moving target, companion assist, kill + loot + reload, wall blocks the shot |
| QA-G Defense | Build Mode keys place wall / gate / turret / power unit; gate blocks → E open → walk through → E close; power cut, ammo by E, out of ammo, filter, damage + Repair Kit, raid warning on the HUD, mid-raid reload, raid won once |
| QA-H Industrial | 2 × 4M factory lines + rain + raid for 10 s: no negative stacks, no phantom power, ore never created; selling factory output moves items/credits once |
| QA-I UI | Journal / Factions / Atlas / Defense tabs inside the viewport at 800×600, 960×540, 1280×720, 1920×1080; focus loss; no LMB leak through the Journal |

## 4. QA-J Web playthrough (`web_playthrough_4o.mjs`)

Fixtures only place the explorer at the start of a stage. Every action is a key press or a click:
Part A (loop fixture): walk past the Frontier Gate → RMB + E cut an Alien wood tree → walk into Verdari Grove →
E talk to Thal (First Contact pays) → click Accept + Turn in (Mending the Longhouse) → E Mira → click Trade →
click Buy → walk to the Sanctuary gate → E enter → E mirrors → RMB + LMB the Ancient Defender → walk the plates
in order → E chest (once) → walk back → E portal → K save → reload, everything persists.
Part B (defense fixture): B, 9 (Defense), Tab (Pulse Turret), mouse aim, LMB place → E load ammo → the raid
starts by itself → real K mid-raid + page reload (same phase, same raider HP, quest still active) → RMB + LMB with the
turret firing → raid won → K + reload → one win record, quest progress kept → 0 console errors.
CI runs it in the `web-qa (civilization-4o)` job on the single Web artifact of the commit.

## 5. Results

See the result table in [HANDOFF-4O](HANDOFF-4O.md#o9--o10-results) (kept there with the SHA it was measured on).
