# STARLiT — Phase 4R Ship Guardian Energy Capsule (`GUARDIAN-ENERGY-CAPSULE.md`)

## 1. Concept & Visual Realization
Inspired directly by the project's HD-2D cutaway ship concept art, the **Ship Guardian Energy Capsule** (`GuardianEnergyCapsule3D` in `scripts/world/spaceship_controller.gd`) is a physical **tri-chamber glowing core** installed prominently on the Ship Hub main deck (`Vector3(0.75, 0.45, 14.15)`), clear of the Ramp, Pet Pad, Incubator, Cargo Locker, and Cockpit Star Map:
- **Chamber 1 (Left — Brood Magenta `Color(0.96, 0.28, 0.68)`)**: Vespara's Biological Resonance.
- **Chamber 2 (Center — Crystal Violet `Color(0.68, 0.42, 1.0)`)**: Kryolith's Harmonic Crystal Resonance.
- **Chamber 3 (Right — Abyssal Cyan `Color(0.24, 0.92, 1.0)`)**: Neravoss's Deep-Ocean Resonance.

## 2. Requirements & Assembly Lifecycle
- **Unlock Condition**: Permanent attunement to all 3 Planet Guardians (`vespara`, `kryolith`, `neravoss`).
- **Build Cost**: `2 Brood Shard`, `2 Titan Shard`, `2 Abyssal Shard`, `1 Resonant Crystal`, `1 Resonant Bio Tissue`, `1 Abyssal Resonance Tissue`.
- **Assembly Time**: `15,000 ms` (15 s gameplay time), saved & resumed cleanly mid-build across SaveV3 reloads.
- **States**:
  1. `locked` — Not yet built; 3D capsule hidden inside Ship Hub.
  2. `building` — Ingredients deducted and recorded in `capsule_spent`; capsule renders with warm amber assembly glow (`0.45` emission). Cancelling via `cancel_capsule_build()` refunds **100%** of spent materials with zero loss or duplication.
  3. `installed` — Assembly finished; capsule glows steadily (`0.95` emission) awaiting activation.
  4. `active` — Activated via `activate_capsule()`; all 3 chambers glow brilliantly (`1.8` emission + `2.4` energy `OmniLight3D`)!

## 3. Live Ship Power & Sandbox Freedom
- **Continuous Ship Power Bonus**: `+120 kW` added directly into `SpaceshipState.metrics().power_gen_kw` (via `WeakRef` link `ship.bind_guardian4r(guardian4r)` — zero RefCounted cycles).
- **Energy Reserve**: `+500 kJ` reserve capacity tracked in `guardian4r.capsule_energy_reserve_kj()`.
- **Post-Activation Freedom**: Activating the Capsule does NOT lock the save or force credits — players continue exploring, rematching Guardians, expanding the modular spaceship, and preparing for Phase 5 interplanetary departure.
