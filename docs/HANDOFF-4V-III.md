# STARLiT — Handoff (Phase 4V-III)

Read in this order: PROGRESS-4V-III, BUG-REGISTER-4V-III, GUARDIAN-COMBAT-QA-4V-III, PROGRESSION-VALIDATION-4V-III, GAMEPLAY-FRICTION-4V-III, TESTING-4V-III,
then GAMEPLAY-AUDIT-4V-II (updated in place).

- Branch `claude/starlit-gameplay-quality-audit`; nothing merged, nothing deployed.
- This phase did change game code (small): 4V3-01 (gear effects) and 4V3-06 (healing). See TESTING-4V-III "Game changes". Full regression results are in PROGRESS / TESTING.
- Test rule now in force: a test that claims to prove walking, Dash or traversal presses the move actions (`RealWalk`). `ClickOrders.place_order` is not a player input.
- Escalations: 4V3-02 (Guardian industry + companion bonuses have no consumer, package in BUG-REGISTER-4V-III), 4V3-05 (boss identity, package in GUARDIAN-COMBAT-QA).
- Owner decisions waiting (not agent calls): F1 lamp warning, F2 cyan hint / budget, F3 healing visibility and ship heal, F4 altar position, F5 when the drain starts, F6 toast wording.
- Still PENDING: human playtest, RTX 3050, Windows launch, art / audio / Tripo models (nothing in this phase touched art).
