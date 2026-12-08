# STARLiT — Onboarding (Phase 4V)

What a new player sees in the first hour and what 4V changed. In-game text is English.

## 1. Starter bag: 3 → 5 slots (Cargo Expansion 5 → 8)

### Evaluation

The evaluation (`tools/qa/bag_eval_4v.gd`) runs the real `Inventory` rules (real `max_stack`; consumables stay in
the bag, everything else is deposited at the ship) over the early-route pickup stream. The legs are:
1. Trip 1 to the north clearing.
2. River Glade.
3. Lookout survey.
4. Workbench harvest loop.
5. Drone hollow and quarry.
6. First Frontier band.
7. Brood nest.

The stream has 55 pickups. A *forced return* is a walk back to the ship because a pickup did not fit.

| Bag slots | Forced returns | Worst leg |
|---|---|---|
| 3 (old start) | **22** | First Frontier band (8) |
| 5 (new start) | **3** | First Frontier band (2) |
| 6 | 1 | First Frontier band (1) |
| 8 (new Cargo Expansion) | 1 | First Frontier band (1) |

Trip 1 (the 1B "two trips" demo) needs no forced return at any size, so the 1B loop keeps its shape.

### Decision

The new start is **5 slots**, and Cargo Expansion now goes **5 → 8**.
- 3 slots made almost every leg after the first a walk back.
- 6 slots would have left the expansion almost meaningless on the early route.
- With 5/8 the upgrade still removes the remaining early forced returns and matters on longer Frontier legs.

Tuning lives in two places: `tuning_1b.json` `bag_slots` and `outpost_4h.json` `cargo_expansion`. The upgrade toast
reads the real numbers from the definitions.

### Save compatibility

Bag size is not stored in saves. It comes from tuning plus `outpost.cargo_level`. So:
- every SaveV1, SaveV2 and SaveV3 loads with 5 slots, or 8 with the expansion;
- every stored stack is kept, because the bag only gets bigger.

The 1B and 2A fixtures are checked in `test_ux_4v`.

## 2. Contextual tips (bug 4V-03, fixed)

4Q defined 12 tips, but only `build_mode` was ever triggered, so new players never saw first-ore, bag-full, dive
or egg help.

4V adds `ExperienceState.auto_tips()`. Every 0.5 s it fires the first state tip whose condition holds, through
the existing 12 s cooldown, and each tip shows once (saved in `experience_4q.completed_tips`).

| Tip | Trigger |
|---|---|
| `first_ore` | cyan / violet ore in the bag |
| `bag_full` | bag stacks = bag slots |
| `guardians_intro` (new) | first Guardian discovered: explains the 3 Guardians → Energy Capsule goal and the HUD tracker |
| `first_dive` | diving |
| `first_egg` | a creature egg in the bag |
| `first_machine` | first industrial structure placed |
| `first_npc` | first settlement NPC met |
| `planet_ready` | Planet Completion Summary reports complete |
| `tier_locked` | event: a harvest refused with "Requires Tier N" |
| `first_raid` | event: Ashen raid warning |
| `open_research` / `open_shipyard` | event: those Industry tabs opened |
| `build_mode` | event: Build Mode opened (4Q) |

The Opening Sequence (4Q, skippable) is unchanged.

## 3. Guardian progress (0/3) always visible

The HUD right column now has a **PLANET GUARDIANS x/3** panel (`GuardianTracker`). It shows one row per Guardian
(`[x]` defeated, `[!]` found, `[ ]` unknown) and one line with the next step, from
`GuardianState.progress_summary()`:

| State | Next step |
|---|---|
| Next Guardian not yet defeated | `Next: <name> · <location>` |
| Defeated, reward not claimed | `Claim <name>'s reward at its arena` |
| All three defeated | Energy Capsule build, then activate, then complete |

The Esc menu subtitle shows the same count.

## 4. First-hour checklist (agent run, headless + rendered)

| Step | What tells the player | Verified by |
|---|---|---|
| Start on the ship | Opening Sequence prompt, ship-hub music | `test_audio_4v`, 4Q suites |
| Set Lumen's job | objective line "Set Lumen at the pet pad" | 1B tests |
| First ore | `first_ore` tip, bag icon | `test_ux_4v` |
| Bag full | `bag_full` tip (Sort / Deposit All / Field Storage) | `test_ux_4v` |
| Tier-locked node | refusal toast + `tier_locked` tip | `test_ux_4v` |
| First Guardian found | Guardian intro tip + tracker `[!]` | `test_ux_4v` |
| Guardian defeated | victory music hold, tracker 1/3, "Claim reward" | `test_audio_4v`, `test_ux_4v` |

A human first-time player test is **PENDING HUMAN REVIEW** (see `PLAYTHROUGH-4V.md`).
