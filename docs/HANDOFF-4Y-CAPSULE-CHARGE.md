# Capsule charge persistence (follow-up to 4Y)

Branch `claude/starlit-capsule-charge-persist`, cut from the verified 4Y candidate `880af19`.

## Reported problem (reproduced)
`SpaceshipState.energy_stored_kj` (the live charge inside the +500 kJ Guardian Energy Capsule reserve) was never written to SaveV3: a legitimately activated
Capsule with 440 kJ stored came back with 0 kJ right after load (activation, +120 kW and +500 kJ capacity were already restored by the `guardians_4r` block).
Second finding: `SpaceshipState.is_default()` ignored the charge, so a ship with nothing built and an active Capsule did not even write a `ship_4p` block.

## Fix (`scripts/game/spaceship_state.gd`)
- `ship_4p` gets an OPTIONAL field `energy_stored_kj` (SAVE_VERSION stays 1). It is written only while the charge is above 0, so uncharged ships and every older save
  are byte-identical to before. A missing field = 0 kJ (the established default, also when the whole block is absent).
- Restore order: `guardians_4r` is validated and loaded first, then `ship_4p`; capacity = `reserve_capacity_kj()` = the loaded Capsule's `+500 kJ` (0 unless active).
- Strict validation, all-or-nothing like the rest of the block: a charge that is negative, NaN / infinite, not a number (string, null, bool, array), above the derived capacity,
  or present while no Capsule is active is refused (`ship_4p: bad energy_stored_kj` / `... exceeds the reserve capacity`); the live state stays untouched.
- `persisted_charge_kj()` limits what is written to the capacity (a stale charge on a ship without a reserve is never written, so the writer cannot produce a file the loader refuses).
- `is_default()` is false while a charge would be written.

## Tests
`tests/integration/test_capsule_charge_persist.gd` (118 checks, in the main runner): reproduction (capacity / stored / activation before save and right after load, before any tick),
empty / partial / full, in-place and fresh loads, activation + +120 kW + +500 kJ independent of the charge, 6 fresh + 4 in-place repeated cycles (block byte-identical),
conservation (twin that never saved ends equal after 3 s; never above capacity; `consume_reserve_kj` exact and refused when short), legacy (field missing, block missing, SaveV1/V2 fixtures),
10 invalid values, default-built ship keeps its charge, no capacity without an active Capsule. The 4Y E2E now includes the charge in its parity fingerprint.
No existing assertion was changed except the E2E's "not saved" note (the gap it documented is gone) and its replaced post-reload check.
