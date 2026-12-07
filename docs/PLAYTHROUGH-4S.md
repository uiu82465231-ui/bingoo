# STARLiT — Phase 4S End-to-End Playthrough & 4 Playstyle Validation (`PLAYTHROUGH-4S.md`)

*(Agent automated playtest + real-input WebGL verification; human fun-factor validation reserved for Closed Alpha.)*

## 1. Four Validated Playstyle Routes (`tests/qa/test_phase4s_qa.gd` + `tests/unit/test_phase4s_sandbox.gd`)
| Playstyle | Facilities Used | Key Systems Exercised | Guardian Clears & Capsule Status |
| --- | --- | --- | --- |
| **Route A — Nomad Explorer** | Ship Hub only (**0 factory buildings, 0 farm plots**) | Direct exploration, live 3D combat against **all 3 Planet Guardians** (`Vespara`, `Kryolith`, `Neravoss` underwater) + 3 Resonance Altar Rematches (0 dup Cores) | **3/3 Guardians + Energy Capsule ACTIVE (`+120 kW` / `+500 kJ` reserve charging)** |
| **Route B — Combat Hunter** | Ship Hub + Armory | Crafted & live-fired all **7 Weapon Families** (`Pulse Rifle`, `Plasma Shotgun`, `Crystal Resonance Lance`, `Venom Pulse Rifle`, `Arc Blaster`, `Plasma Blade`, `Tidal Pulse Cannon`) + 2 Combat Suit Modules + Boss Hunter Loadout Preset | **7/7 Weapons live-fired via `PlayerController.fire_at()`** |
| **Route C — Creature Explorer** | Ship Hub + Companion Panel | Triggered species active utilities (`Crystal Ore Sonar`, `Shell Bulwark`, `Pack Surge`) + deposited/withdrew **Persistent Companion Cargo** (exact 1:1 conservation across reloads) | **Active Utility + Cargo 100% conserved** |
| **Route D — Engineer / Builder** | Placed `Expedition Supply Station` + `biolum_crystal` theme | **Batch Crafted x5** `Restorative Broth` drawing atomically from **Nearby Storage (`18 m`)** while excluding Cargo Drone reserved items + Recipe Pinning | **Batch Craft + Nearby Storage + Theme 100% verified** |

## 2. Real-Input WebGL Playthrough (`tests/web/web_playthrough_4s.mjs` — 12/12 PASS)
1. Booted WebGL build cleanly with `window.__starlit.sandbox_4s` and visible bottom-center **6-Slot Quickbar Strip**.
2. Clicked `QuickbarSlot_0` on live HUD -> `[Esc]` -> `Menu_sandbox_4s` -> inspected all 5 sub-tabs (`Weapons`, `Loadouts`, `Companions`, `Base & Supplies`, `Batch Craft & Prep`).
3. Saved Loadout #1, triggered Companion Active Ability, switched Base Visual Theme (`biolum_crystal`), pinned `Restorative Broth`.
4. Closed menu (`[Esc]`), moved with real WASD, saved (`[K]`), reloaded browser page -> confirmed `base_theme` & `pinned_recipes` persisted in SaveV3 with **0 console/page errors**.
