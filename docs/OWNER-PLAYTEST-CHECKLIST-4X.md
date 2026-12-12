# STARLiT — Owner Manual Playtest Checklist (Post-Phase 4W-06)

> **Status (4W-06 candidate):** READY FOR THE OWNER. CI is green on the candidate commit (see `docs/HANDOFF-4W-06.md` for the exact SHA, run ID, download location and what was / was not verified). No human playtest has occurred to date. This copy of the 4X checklist (originally prepared in commit 7412e8d) was updated only where the candidate behaves differently; changed lines are marked **(4W-06)**; the **4X-fix** lines below were added by the 4X playtest-fix branch (`docs/HANDOFF-4X-FIXES.md`).
>
> **Build:** run `STARLiT.exe` from the package named in the handoff (README.txt inside), or the Web build of the same commit. `build-info.json` names the commit; mention it in every report. The Windows exe has never been started on Windows / a real GPU by the team: if it does not start, that is finding #1 (Windows version, GPU, message).

---

## How to Record Each Check

Tag every observation using one of these five categories so triage stays clean:
1. **`[PASS/FAIL]` Functional:** Did the mechanic work as intended without softlocks, crashes, or item loss?
2. **`[BALANCE]` Balance:** TTK, damage, HP/rest pacing, hunger/thirst drain, resource costs, energy/yields.
3. **`[UX]` Usability:** Clarity of prompts, hints, menus, keyboard/mouse controls, camera readability.
4. **`[FUN]` Subjective Enjoyment:** Pacing, combat feel, exploration excitement, companion attachment.
5. **`[DEFERRED-TRIPO]` Commercial Visuals:** Placeholder 3D/2D art, animations, or models already scheduled for the Tripo/art pass (do not log as gameplay bugs).

---

## 1. Fresh Save & Onboarding
- [ ] `[PASS/FAIL]` Start a new game (`Explorer` / `Standard` / `Hardcore`); verify Opening Sequence plays cleanly and can be skipped.
- [ ] `[PASS/FAIL]` Verify starter bag (5 slots), flashlight (12 s), and Clone Bay Rest `[E]` when damaged.
- [ ] `[UX]` Are movement (`WASD`), Dash, RMB Target Lock, LMB Attack, and `[E]`/`[C]` prompts clear without reading docs?
- [ ] `[PASS/FAIL]` **(4W-06)** Mining ore (`[E]` on an ore node) with the *Mining* Suit Module (`mod_mining`) equipped is visibly faster (about 0.39 s instead of 0.51 s per swing); moving mid-swing cancels it and gives no ore.
- [ ] `[BALANCE]` Does the opening Cyan/cell/thorn loop feel fair rather than punishing?

## 2. Four Core Playstyles (Freedom & Viability)
- [ ] **Exploration-First:** `[PASS/FAIL]` Follow the 3 Guardian Exploration Clues (`Vespara`, `Kryolith`, `Neravoss`) and clear the planet without building a large factory. `[FUN]` Does discovery feel rewarding?
- [ ] **Combat / Hunter-First:** `[PASS/FAIL]` Focus on weapons (Shotgun, Crystal Lance, Venom Rifle, Arc Blaster, Plasma Blade, Tidal Pulse) and Guardian Rematches. `[BALANCE]` Do weapon niches feel distinct?
- [ ] **Companion-Focused:** `[PASS/FAIL]` Scan (RMB), capture (`Y`), feed (`E`), evolve/assign habitat jobs, ride (`E`), and craft Bio Harness / Abyssal Companion Suit. `[FUN]` Do companions feel useful and alive?
- [ ] **Builder / Industry-First:** `[PASS/FAIL]` Switch Raid Mode (`Peaceful` / `Relaxed` / `Standard` / `High`), build outposts, belts, power, blueprints, and Guardian industrial upgrades. `[UX]` Is Build Mode (`[9]`/`[0]`/`Z`/`[`/`]`) intuitive?

## 3. Crafting & Equipment
- [ ] `[PASS/FAIL]` Craft at `[O]` Workbench, `[C]` in-world stations, and `Esc` Sandbox Armory / Guardian Arsenal; test Batch Craft (`1/5/10/Max`) and 3 Loadout Presets.
- [ ] `[PASS/FAIL]` Equip/unequip Suit Modules (2 slots) and Guardian Armours; verify Max HP, speed, and resistance update immediately without reload.
- [ ] `[PASS/FAIL]` Test Restorative Broth, Trail Ration `[R]`, and Medpatch (refused when full or downed; consumes 1 when applicable).
- [ ] `[UX]` Are missing ingredient counts and source hints clear before clicking Craft?

## 4. World Biomes: Surface, Caves & Underwater
- [ ] **Surface & Frontier:** `[PASS/FAIL]` Cross biome seams, rivers (swim), and procedural Frontier features without getting stuck or falling out of bounds.
- [ ] **Caves (`L-1`–`L-5`):** `[PASS/FAIL]` Enter/exit Luminous Cavern and travel `L-1`..`L-5`; verify Mistfall Grotto waterfall room, spore/heat hazards, and that transitions never grant free HP heals.
- [ ] **Underwater:** `[PASS/FAIL]` Dive in Reef / Neravoss zone; verify O2 drain, Rebreather/Abyssal Suit effects, and companion underwater following rules.
- [ ] `[UX]` Is camera visibility acceptable around tall trees, cave walls, and dense factory machines? `[DEFERRED-TRIPO]` Note placeholder art separately.

## 5. Vehicles & Beacon Fast Travel
- [ ] **Rover & Survey Drone:** `[PASS/FAIL]` Unlock and drive Rover (cargo ore-only, enter/exit); launch/scan/recall Survey Drone (`G` / `WASD` / `E`).
- [ ] **Exploration Beacons:** `[PASS/FAIL]` Place, activate, rename, fast-travel between Beacons, and dismantle (`[U]` 100% refund); verify travel is refused during active combat/Guardian/raid/swim/vehicle.

## 6. Three Planetary Guardians & Optional AETHRON
- [ ] **Vespara (Brood Sovereign):** `[PASS/FAIL]` Verify Brood Mother vs Vespara arena ownership (no simultaneous double-boss ambush); defeat Vespara, claim `Brood Core`, test Resonance Altar rematch.
- [ ] **Kryolith (Crystal Titan):** `[PASS/FAIL]` Defeat Kryolith, claim `Crystal Core`, verify Resonance Altar accessibility (including after save/reload).
- [ ] **Neravoss (Abyssal Leviathan):** `[PASS/FAIL]` Defeat Neravoss underwater with oxygen vents/gear, claim `Abyssal Core`, test rematch.
- [ ] **Optional AETHRON (`L-5`):** `[PASS/FAIL]` Awaken and defeat AETHRON; verify planetary tracker remains `3/3` independent of AETHRON and ordinary modals pause AETHRON per policy. **(4W-06)** `[I]`/`[O]`/`[H]`, Esc and the Star Map now freeze AETHRON's attacks and timers. Its summoned drones are passive. Other field creatures keep moving under `[I]` (open owner decision).
- [ ] `[BALANCE]` / `[FUN]` Rate telegraph readability, attack variety, fight duration, and fairness for all 4 bosses.

## 7. Ship Energy Capsule & Progression Closure
- [ ] `[PASS/FAIL]` Assemble all 3 chambers of the Ship **Guardian Energy Capsule** (`+120 kW` / `+500 kJ`); test cancel refund and mid-build save/reload.
- [ ] `[PASS/FAIL]` Activate Capsule; verify First Planet completion summary triggers while world, rematches, and sandbox remain open.

## 8. Save & Reload Integrity
- [ ] `[PASS/FAIL]` Save and reload across: surface, cave `L-1`, underwater, mid-factory production, during/after a raid, and post-Guardian clear; confirm saving while downed is refused.
- [ ] `[PASS/FAIL]` Verify HP, Max HP, equipped modules, companion state, and placed buildings/beacons match pre-save state exactly.

## 9. UI Readability, Keyboard Navigation & Audio
- [ ] `[PASS/FAIL]` Test keyboard-only navigation (`Tab`, Arrows, `Enter`, `Esc`) across `Esc` Menu, Settings, `[I]`, `[O]`, `[H]`, `[8]`, Dialogue/Civ, and Beacon panels. **(4W-06)** The first `Tab` / arrow now focuses the open panel, `Tab` stays inside it, `Esc` closes it (the Esc menu closes entirely, not back one sub-screen, by design). The HUD buttons (`Menu [Esc]`, Quickbar slots, opening Skip) are mouse-only; after clicking one, `Space` / `Enter` must not re-trigger it.
- [ ] `[UX]` Check text wrapping, font readability, HUD Guardian tracker, and audio bus sliders (`Master`/`Music`/`SFX`/etc.) at target resolution.

## 10. Performance, Stability & Overall Enjoyment
- [ ] `[PASS/FAIL]` **(4W-06)** Windows exe: starts, shows the title / opening, reaches the forest, `Esc` -> Diagnostics shows the commit from `build-info.json`. Run on target PC hardware (real GPU, e.g. RTX 3050) and WebGL build; watch for frame drops in Underwater Reef, dense 200+ building factories, and Settlements.
- [ ] `[PASS/FAIL]` Zero freezes, crashes, or stuck inputs across a continuous 30+ minute session.
- [ ] `[FUN]` **Overall Verdict:** Rate core loop engagement (1–5), standout moments, and top 3 friction points to address before wider release.

## 4X-fix retest items (candidate `claude/starlit-4x-playtest-fixes`)
- [ ] `[PASS/FAIL]` **(4X-fix P1-A)** Die inside or beside a thorn patch (ThornsNorth, west end of the detour) with Lumen following: the stasis pod stands on solid ground **outside** the thorns (>= 1 m clear), you can open it with `[E]` from outside without a thorn hit, and exactly one pod exists. Die again while Lumen is in the pod: still one pod, same place, no item lost or duplicated. Save and reload next to the pod: it is still there. A save made on the older build with a pod inside the thorns is moved out on load (the items are not touched; copy your save first).
- [ ] `[PASS/FAIL]` **(4X-fix P1-B)** Walk around the landed ship with the default camera, especially both sides of the boarding ramp and the east flank: your explorer stays visible (the hull walls and side pods fade like the roof when they are between the camera and you). Check it still feels like the same ship when the view is clear (walls solid), that you cannot walk through the hull, and that stations still cannot be used through a wall. `[UX]` note which two camera angles hid you on the old build.
- [ ] `[PASS/FAIL]` **(4X-fix P2)** After a first trip with Follow, the objective asks "Now try Work at the pet pad". Set Lumen to Work at the pad: the instruction changes to "Head north for violet ore (Lumen: Work)" at once and after save + reload. `[UX]` Is it clear that Work keeps the dark shortcut sealed (use the thorn detour)? Is the pet pad the first thing a new player does, or do they head out first?
