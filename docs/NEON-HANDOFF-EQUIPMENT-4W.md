# STARLiT — Neon handoff, Package B: Guardian equipment effects (4V3-02)

## 1. Confirmed issue

Crafting these Guardian items spends Guardian materials and records them in `GuardianProgression4R.crafted_tech` (saved), but their
stated effect has **no production consumer** (the rule functions exist and only tests call them; confirmed by caller search at `0e88270`):

| # | Item (slot) | Effect key -> value | Rule function | Missing consumer |
|---|---|---|---|---|
| 1 | Advanced Bio Reactor (industry) | `bio_power_bonus_pct` 25 | `bio_power_bonus_pct()` (line 418) | bio-fuel generator output in `IndustryState._gen_cap_j` (669) |
| 2 | Crystal Power Upgrade (industry) | `crystal_power_bonus_pct` 25 | `crystal_power_bonus_pct()` (422) | crystal resonance generator output, same place |
| 3 | Advanced Energy Storage (industry) | `battery_cap_bonus_pct` 25 | `battery_cap_bonus_pct()` (426) | `IndustryState._battery_cap` (734) |
| 4 | Industrial Cooling Module (industry) | `machine_speed_bonus_pct` 15 | `machine_speed_bonus_pct()` (430) | `IndustryState._machine_step` progress (948) |
| 5 | Companion Bio Harness (companion) | `companion_damage_mult` 0.3, `companion_stamina_mult` 0.25 | `companion_damage_mult()` (410); stamina: none | `CompanionController._attack_tick` (726: `dmg` is an int), stamina use |
| 6 | Pressure Companion Gear (companion) | `companion_armor` 0.2 (`companion_aquatic_safe` IS applied) | none for armour | companion damage taken |
| 7 | Brood Carapace Armor (armour) | `bio_resist` 0.35 (`armor_reduce`, `bonus_hp` ARE applied since 4V3-01) | none | spore / toxin damage: underground hazards (`underground_controller.gd` 855), spore haze |
| + | Venom Pulse / Tidal Pulse (weapon) | `fire_rate_mult` 1.1 / 1.15 | none | blocked by Package A 4W0-02 (all weapons share 0.24 s) |

Already applied (do not redo): weapon damage / DoT / weak point / underwater bonuses, mining and harvest speed, bio yield, oxygen drain,
pressure immunity, companion aquatic safety, armour bonus HP, and (since 4V-III) armour / module damage reduction, Mobility, Titan speed penalty, Abyssal swim.

## 2. Hooks and constraints

- `IndustryState` runs fixed 100 ms integer steps and **conserves energy exactly** (`generated + discharged == used + charged`); it holds
  `PlanetState` through a `WeakRef` but has no reference to `GuardianProgression4R`. Add a bonus provider the same way (WeakRef or a Callable set
  by `GameState1B`), never a strong back-reference (the 100-load soaks catch cycles).
- Integer joules: a +25 % generator bonus must stay integer and deterministic (`w * 125 / 100`), the same way 4N's solar bonus does
  (`full * 1250 / 1000`, `_gen_cap_j`).
- Companion damage is an integer: decide a rounding rule (carry like `PlayerController.damage_reduction`, or round-half-up) and say it in the item text.
- `crafted_tech` is saved in the strict `guardians_4r` block; effects must come from it at runtime, never be stored separately (no stacking on reload).
- Industry and companions are optional systems: no Guardian or capsule path may start to depend on them.

## 3. Tests that must stay green

`test_phase4m_qa` (314: conservation, determinism), `test_phase4p_qa` (23), `test_phase4l_advanced_qa` (312), `test_phase4r_guardians` (unit),
`test_crafting_lifecycle_4v3`, `test_audit_4v3_qa` (G, G2), the 4M / 4P determinism unit tests, the reload soaks.

## 4. Suggested boundaries

One commit per family: (a) the four industry bonuses, (b) the two companion items, (c) `bio_resist`. `fire_rate_mult` goes with Package A.
No new items, no value changes.

## 5. Acceptance criteria

- For each of the 7 rows: a rule test that shows the output before and after crafting the item (e.g. generator watts x1.25, battery capacity x1.25,
  machine cycle /1.15, companion hit +30 % with the documented rounding, companion damage taken -20 %, spore / toxin damage -35 %), the effect
  removed when not crafted, and unchanged after save + load.
- Energy conservation and determinism tests unchanged and green; main suite green; one CI dispatch green.

## 6. Added by the 4W-00B review (4W0-08 and the max HP validation concern)

| # | Item | Detail |
|---|---|---|
| 8 | **4W0-08 (P2, CONFIRMED):** Guardian armour `bonus_hp` (Brood +3, Titan +5, Abyssal +4) | reaches `player.max_hp` only in `ForestLanding._apply_world` (load / respawn / new game), not when the armour is crafted, equipped or removed. The 4G craft paths `scripts/ui/phase4j_ui.gd:732` and `scripts/world/outpost_controller.gd:1307` also write `max_hp = 5 + guardians.bonus_max_hp()` and drop the 4R part. Acceptance: equip / unequip changes `player.max_hp` at once; survives save -> load -> save -> load |

**Open design concern (from the 4W-00B fix `d439d24`).** `GameState1B.load_dict` now accepts any saved `max_hp` from 5 to 64 (`MAX_HP_SANITY`). That removed a
save-lock (a file written at max HP 10 was rejected on the second load), but it is a **range check, not a consistency check**: it does not verify
that the saved max HP equals 5 + the 4G armour tier bonus + the bonus of the armour that is legitimately equipped in the same file. A hand-edited save
with max HP 60 and no armour loads. Because `player.max_hp` is stale in-session after equip / unequip (4W0-08), a strict equality check at load would
reject honest saves; so the proper fix is: (1) make `max_hp` derived from equipment at all times (single function used by `_apply_world`, the craft paths and
equip / unequip), (2) then validate `max_hp == derived value` after the guardian blocks are loaded, with a migration that clamps (never rejects) files written before this fix.
Keep `test_audit_4v3` (`_save_with_bonus_hp`) and `test_audit_4v3_qa` G3 green throughout.
