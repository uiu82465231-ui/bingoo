# STARLiT Power Network (Phase 4M)

Rules: `IndustryState._build_power_networks` and `_power_step` (`scripts/game/industry_state.gd`).
Overview: [INDUSTRIAL-SYSTEM](INDUSTRIAL-SYSTEM.md).

## Parts

| Part | Output / range | Fuel or source | Research |
|---|---|---|---|
| Bio-Fuel Generator | 20 kW, link 3 m | Bio Fuel Cell 600 kJ, Industrial Fuel 1.5 MJ (10 slots) | Power I |
| Crystal Energy Generator | 30 kW, link 3 m | Crystal Fragment 400 kJ, Cave Crystal Dust 250 kJ, Deep Cavern Prism 900 kJ | Power II |
| Geothermal Generator | 40 kW, link 3 m | free, **only in L-4** (Abyssal Mineral Depths) | Deep Mining Logistics |
| Advanced Power Core (3×3) | 80 kW, link 4 m | Energy Capacitor 6 MJ, Industrial Fuel 1.5 MJ | Power III |
| Solar Collector | 12 kW × light level, link 3 m | **surface only**; the night world gives 25% (3 kW), underground 0 | Power II |
| Power Cable | link 1.6 m | — | Power I |
| Power Pole | link 6 m | — | Power I |
| Power Relay | link 12 m | — | Power II |
| Power Junction | link 4 m | — | Power II |
| Industrial Battery | 2 MJ, charges 20 kW, discharges 30 kW, link 1.6 m | — | Power I |
| Power Controller | link 3 m | keeps a battery reserve (default 20%; `Tab` steps +10% and wraps 50% → 0%) for priority ≤ 4 | Power II |
| Power Unit (4H, legacy) | 8 kW, its 3 m socket | its stored charge (Battery Cells / Bio Fuel) | — |

## Networks

- **Nodes** are generators, batteries, poles/cables/relays/junctions, controllers and the legacy Power Unit.
  Two nodes on the same layer join when their distance ≤ the longer of their two ranges (union-find).
- **Consumers** (machines, belts, inserters, flow parts, research stations, drone stations/pads, lifts) join the
  **first node in creation order** whose range reaches the edge of their footprint. A consumer never bridges two networks.
- Networks are rebuilt only when the outpost changes (placement, dismantle, load).
- The Power tab and the lines drawn between linked nodes show each network.

## One power step (100 ms)

For each network:
1. Each consumer asks for `power × dt` **only when it has work** (a machine with a recipe that can run, a belt
   with items, an inserter with something to move, research running, a drone that needs charge, a lift in transit).
2. Supply = what each generator can give this step (fuel in the tank, light, layer) + what batteries can discharge.
3. Demand is served **by priority group** (lower number first: research 4, machines 5, belts/inserters 6,
   transport 7). Inside a group everyone gets the same fraction (fair share). With a controller, groups above
   priority 4 may not draw the battery below its reserve.
4. The fraction becomes each consumer's **satisfaction** (0–1000 per mille). Machines, belts and inserters advance
   at that speed: "Low Power" below 1000, "No Power" at 0.
5. Surplus generation charges batteries (at most 20 kW each).
6. Generators are drawn in order **free first** (sun, geothermal), then the legacy Power Unit, then fuel. Fuel is
   burned only for energy actually used: a cell goes into the burner (`burn_j`) when needed.

**No phantom energy:** `generated + discharged == used + charged`, in whole joules, every step. The unit, QA and
stress suites assert it, plus "fuel burned == energy generated".

## Outages

- Out of fuel: the battery carries the network until it is empty (then "No Power"). The QA power section runs
  this sequence. Generators show "Out of Fuel".
- An overload (demand > supply) gives everyone in the lowest-served group the same share: "Low Power".
- A consumer outside every node's range has no power at all.
