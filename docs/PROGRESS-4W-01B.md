# Progress — Phase 4W-01B Guardian Combat Overhaul

Branch `claude/starlit-phase-4w-guardian-combat`, base `0cdb173` (tested SHA of 4W-01A: `655da0b`).

| Checkpoint | State | Commit |
|---|---|---|
| B0 baseline (real-input fights at 0cdb173, dodge + no-dodge) | done | `2181707` |
| B1 shared lifecycle, data-driven attacks, hazards, pause | done | `9efe6c0` (WIP), `454d4d7` |
| B2 Vespara (Claw Rush, Spore Bloom, Sweeping Claw) | done | `9efe6c0`, `454d4d7` |
| B3 Kryolith (Crystal Quake, Crystal Eruption, Resonance Beam) | done | `9efe6c0`, `454d4d7` |
| B4 Neravoss (Tidal Charge, Pressure Pulse, Current Surge) | done | `9efe6c0`, `454d4d7` |
| B5 HP / difficulty / weapon investigation | done (no weapon tuning) | `454d4d7`, final |
| B6 rematch confirmation, reward integrity, Kryolith + Venom pedestal | done | `9efe6c0`, `454d4d7`, final |
| B7 save compatibility, CPU performance, cleanup cycles | done | final |
| B8 regression, docs, CI | done | final |

Final regression (local, headless): main 3551 / 0; Guardian combat QA 308 / 0; weapon QA 40 / 0; 4G 24, 4R 22, 4S 13,
4U 27, 4V 29, camera / RMB / boss 42, audit 4V-II 26, audit 4V-III 40, fresh progression 13, 4E 37 (all 0 failed);
real-input fights for all three Guardians pass every check.

CI run 48365027739 on `14cf9a7` (dispatched once): build-and-headless green, 9 / 10 Web QA groups green;
`civilization-4o` failed at the Ancient Defender dungeon fight (explorer down; 4 follow-on failures). Locally, a Web
export of the same SHA passes that playthrough 3 / 3 times; nothing on this branch touches the dungeon or 4O enemies.
Treated as a timing-sensitive test (details in TESTING-4W-01B.md); not re-dispatched. Deploy: skipped (feature branch).

Human combat feel: NEEDS HUMAN REVIEW. Not release ready by this phase alone.
