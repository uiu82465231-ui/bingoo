# STARLiT Phase 4P — Industrial Art, Animations & Audio

## Overview
Phase 4P ships a cohesive **HD-2D Semi-Pixel Art & Procedural Audio Pass** matching STARLiT's painted indigo-night visual palette (warm amber/cyan accents, crisp 1 px dark silhouettes, readable top-down oblique silhouettes), with zero external dependencies and strict performance budgets.

## Key Source Files
- **Art Generator (Pure Python Stdlib)**: [`tools/art/paint_engineering_4p.py`](../tools/art/paint_engineering_4p.py)
- **Generated Sprites (32 PNGs)**: `assets/sprites/engineering_4p/`
  - **12 Aerospace Item Icons** (`item_*.png`, 32×32 px crisp pixel icons)
  - **20 HD-2D Machine Sprites** (`machine_*.png`, 64×64 px oblique semi-pixel machinery covering vertical logistics, solar/crystal generators, battery banks, breakers, cargo hubs, vehicle workshop, and shipyard terminal)
- **3D Sprite & Animation Wiring**: [`scripts/world/industry_controller.gd`](../scripts/world/industry_controller.gd)
- **Voice-Limited Procedural SFX & Weather Audio**: [`scripts/audio/sfx_synth.gd`](../scripts/audio/sfx_synth.gd), [`scripts/world/forest_landing.gd`](../scripts/world/forest_landing.gd)

## Simulation-Driven Visual Feedback
- **Active Machinery**: Subtle 2% sinusoidal operational pulse + glowing cyan/amber status lamps (`Working`, `Waiting for Input`, `Low Power`, `Output Full`, `Disabled`).
- **Power-Off / Unpowered State**: Automatic visual dimming (`Color(0.55, 0.58, 0.65)`) so blackouts are immediately legible in the 3D scene without opening a UI menu.
- **Vertical Item Lift Carriage**: Animated vertical carriage marker oscillating smoothly along the lift shaft whenever items are in transit.
- **Power Switch Breaker**: Visual lever state switching cleanly between emerald **CLOSED** and amber **OPEN**.
- **Blueprint Holograms**: Translucent cyan 3D boxes marking active Ghost Plans (`_sync_ghosts`).
- **Modular Spaceship Cutaway**: 9 walkable 3D cutaway expansion rooms + glowing exterior thrusters, solar wings, deep-space antenna, and armored hull plates rendered around the landed ship (`SpaceshipController`).

## Voice-Limited Audio (`SfxSynth`)
- Enforces `MAX_VOICES = 8` concurrent cached procedural voices so dense 240-building factories never cause audio clipping or frame stalls.
- Includes distinct cues for `build_snap`, `blueprint_stamp`, `breaker_toggle`, `shipyard_queue`, `shipyard_complete`, plus subtle Phase 4N ambient rain and spore-wind beds.
