# STARLiT — Closed Alpha Player Guide

Welcome, explorer. STARLiT is a single-player open-world survival sandbox. You crash-land on a living moon, build
up from a small ship, and choose your own way to play: exploring, crafting, fighting, taming companions or
building factories. There are no classes, no multiplayer and no daily chores.

## 1. Starting the game

**Web (any OS):** open https://uiu82465231-ui.github.io/bingoo/ in Chrome or Edge (WebGL 2 needed). Click once
inside the page. Your save stays in that browser on that computer.

**Windows (when a Windows build is shared with you):**
1. Unzip the folder anywhere.
2. Run `STARLiT.exe`. Windows SmartScreen may warn because the build is unsigned: choose *More info → Run anyway*.
3. Saves and settings are stored in `%APPDATA%\Godot\app_userdata\STARLiT\`.

## 2. Controls

| Key | Action |
|---|---|
| W A S D | move / swim / drive / fly the drone |
| Space | dash |
| Left mouse | attack, fire, mine (hold to keep firing) |
| Right mouse | lock a target (enemy, creature, ore, tree). Right-click empty ground to unlock |
| E | interact: doors, stations, ore, harvest, talk, beacons, discoveries, ride |
| F | flashlight · Q battery cell · R eat a ration · N oxygen canister · V dive / surface |
| I | inventory (Sort, Deposit All) · O crafting · J codex · M map · H companions |
| B | Build Mode ([9] category, [0] search, [Z] rotate, [ / ] height) · 8 industry & shipyard |
| F2 | quest journal · F4 factions |
| K / L | quick save / quick load |
| Esc | menu (Continue, Settings, Save, Story, Controls, Diagnostics) |
| F3 | info overlay (shows the build SHA) |

## 3. Settings

Esc → **Settings**:
- **Graphics: Low / Medium / High.** Use High on a desktop GPU, Medium on a laptop, Low if big factories stutter.
  Gameplay is identical at every preset.
- **Volume for 8 channels**, saved immediately: Master, Music, Ambient, SFX, Combat, UI, Creature and Industrial.
- **Accessibility:** Screen Shake, Reduced Flash, Damage Numbers, Shape + Color target indicators.
- **Base Raid Frequency:** Peaceful, Relaxed, Standard or High.

The music in this alpha is placeholder synth music. The final soundtrack is not in the game yet.

## 4. Saving

- **K** saves, **L** loads. The game also autosaves at safe moments.
- Esc → **Load / Export / Import Save**:
  - *Export Save JSON* shows your save as text you can copy and keep.
  - *Import* loads such a text. A broken or edited file is refused and your current game is kept.
- Web saves live in that browser profile. Clearing site data deletes them, so export first.

## 5. Your goal on this moon

The HUD's top-right panel shows **PLANET GUARDIANS x/3** and the next step.
1. Explore and gather. Mine ore, cut wood, harvest plants. Your bag starts with **5 slots**; the Ship Cargo
   Expansion raises it to **8**. Deposit at the ship locker or a Field Storage.
2. Craft better tools and weapons at the workbench (O). Tier-locked nodes tell you which tool they need.
3. Defeat the three Planet Guardians:
   - **Vespara** in the Brood Sanctuary (west forest);
   - **Kryolith** in the Crystal Highlands;
   - **Neravoss** in the Crystal Abyss, underwater (dive with V).
   Each one shows a coloured warning shape before it attacks. Step out of it.
4. Claim each Guardian's reward and craft Guardian gear from its materials. You can fight them again later for
   more materials.
5. Build the 3-chamber **Guardian Energy Capsule** for your ship (Esc → Guardian Arsenal), then activate it.

**AETHRON**, deep in cave layer L-5, is an optional challenge. After the capsule you can keep playing freely.

## 6. Play your way

Nothing is mandatory except the Guardians for the ship. You can:
- tame and evolve companions;
- run automated factories;
- trade with the settlements;
- map caves and reefs;
- set up Exploration Beacons for fast travel;
- just build a base.

## 7. Tips for new players

- Help Lumen first: set Lumen's job at the pet pad (Follow or Work).
- When a tip appears on screen, it shows once. Read it.
- Carry a few rations and battery cells. Night and caves are dark, and the flashlight (F) needs cells.
- A full bag is not a disaster. Rewards that do not fit wait at their spot until you return.
- Exploration Beacons (build and activate them with E) let you fast-travel between them. This is not allowed
  during fights, raids, while swimming or while driving.
- Press F3 and note the SHA when reporting a bug.

## 8. Known issues in this alpha

- Most characters, creatures, Guardians and props use earlier sprite packs. New painted art is planned
  (PENDING ART). Some sprites are side-view only, for example the explorer walking away from the camera.
- Music and ambience are placeholder synth loops; creature voices are pending.
- Performance has not been measured on the target GPU (RTX 3050). Very large factories can drop frames on
  Low-end machines.
- Beacon travel works only between beacons on the same layer of the home planet.
- The Windows build is unsigned.
- On the Web the Diagnostics summary cannot read the error log; check the browser console (F12) instead.

## 9. Feedback and bug reports

Please fill in `ALPHA-FEEDBACK-TEMPLATE.md`. For a bug report:
1. Open Esc → **Diagnostics**. It shows a short summary: build, platform, settings, progress counts and recent
   errors. It never includes your name or save.
2. Read it, then press **Copy** or **Save as Text File**, and attach it.
3. If the bug concerns your progress, attach an exported save as well.
