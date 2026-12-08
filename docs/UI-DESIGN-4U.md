# STARLiT — UI Design (Phase 4U)

## Added in 4U

| UI | Where | Notes |
|---|---|---|
| Beacon destination panel | `scripts/ui/beacon_travel_panel.gd` | one row per beacon: name · distance · layer · reason when not reachable; disabled rows for inactive / other-layer / too close; Esc or Cancel closes; modal (player input blocked); buttons named `BeaconGo_<uid>` / `BeaconCancel` |
| Beacons on the World Map | `WorldMap4T` | diamond + mast, mint active / amber not activated, name label; side list with distance |
| Graphics preset | Settings → `Menu_set_gfx` | cycles Low / Medium / High, saved |
| Activation / travel prompts | `BeaconController4U.prompt_for` | `[E] Activate Beacon N`, `[E] Beacon N · Fast travel (k destinations)` |

Resolution check (QA-I, `test_phase4u_qa`): the beacon panel, its buttons and the graphics button stay inside
800×600, 960×540, 1280×720 and 1920×1080. Controls are unchanged (WASD, RMB lock only, LMB attack / harvest, E,
Space, F, V, B, H, I, O, J, M, K/L, 8); the panel uses the existing modal guard (`ui_modal_open`).

## PENDING

Typography pass, HUD regrouping, inventory compare / inspect panels, Guardian Arsenal and companion UI art:
tracked in `IMAGE-PROMPTS-4U.md` (UI Pack) and the HANDOFF.
