# STARLiT — Phase 4S Tool Progression & Gathering (`TOOL-PROGRESSION.md`)

## 1. Multi-Tier Tool & Guardian Upgrade Integration
Phase 4S builds directly on Phase 4J's multi-tier tools (`Basic / Reinforced / Energy / Plasma` Mining, Cutting & Bio Harvesters) and Phase 4R's Guardian upgrades:
- **Resonance Mining Drill** (`+50%` rock/vein mining speed) + **Harmonic Mining Module** (`+30%`) shorten `HarvestController` gather cycles smoothly to a responsive `180 ms` floor.
- **Bio Harvester Upgrade** (`+35%` flora/tree speed + `+1` bonus biological yield) boosts floating `+N` harvest popups immediately.
- **Target-Lock Resource Identification**: RMB target-lock on any harvest node displays resource name, remaining charges, and required tool tier; moving out of range or taking damage cleanly cancels `MiningAction` without double-deducting charges.
