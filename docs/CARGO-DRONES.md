# STARLiT Cargo Drones and the Cargo Lift (Phase 4M)

Rules: `IndustryDrones` (`scripts/game/industry_drones.gd`, `state.ind.air`). Visuals: `IndustryController._draw_drones`.
Overview: [INDUSTRIAL-SYSTEM](INDUSTRIAL-SYSTEM.md). These are not the 4B survey drone (`G`), which is unchanged.

## Drones

| Drone | Cargo | Speed | Battery | Flight cost | Range (round trip) | Charge | Recipe |
|---|---|---|---|---|---|---|---|
| Light Cargo Drone | 10 | 6 m/s | 300 kJ | 900 J/m | 160 m | 6 kW | Mechanical or Advanced Assembler, Robotics I |
| Industrial Cargo Drone | 24 | 8 m/s | 700 kJ | 1.4 kJ/m | 260 m | 10 kW | Advanced Assembler, Robotics II |
| Heavy Transport Drone | 48 | 6.5 m/s | 1.6 MJ | 2.6 kJ/m | 320 m | 16 kW | Advanced Assembler, Robotics III |

Loading and unloading take 2–3 s.

## Buildings

| Building | Docks | Role |
|---|---|---|
| Cargo Drone Station (4 kW) | 1 | Home dock and charger; also a 12-slot pick-up/drop point |
| Cargo Drone Depot (8 kW, Robotics II) | 3 | Bigger home, 20 slots |
| Logistics Landing Platform | 0 | Unpowered 12-slot pick-up/drop point anywhere in range |
| Drone Charging Pad (3 kW) | — | Adds its charge rate to stations within 4 m |

## How to use

1. Craft a drone at an assembler and carry it.
2. `E` at a station with free docks registers it (the item leaves the bag).
3. In the Industry window → Drones tab: **Source >**, **Destination >** and **Item >** cycle the choices.
   Sources and destinations are stations, platforms and storage on the drone's layer. Item can be "any".
   **Apply route** sets the route; it is refused if out of range or across layers.
4. **Recall / Resume** sends it home (cargo kept) or back to work.

## Behaviour

- Docked: charges from its station (× the station's power satisfaction) plus pads. It leaves only when it
  has enough charge for the whole trip + 10%, the source has a matching item, and the destination can take it.
- States: Docked, Charging, Waiting, Loading, Flying, Unloading, Returning, Emergency Return,
  Destination Full, No Route.
- **Emergency return**: if the charge drops to the cost of flying home plus a 4 m margin, it turns back with its cargo.
  With a flat battery it crawls home at 25% speed and draws nothing more.
- Items are taken from the source and put into the destination one by one through the same rules as
  inserters: filters, max, reserves and hauler reservations all apply. Nothing is created or lost in flight.
- **Save while flying**: position (mm), leg, timer, cargo and energy are saved; loading continues the flight
  exactly (unit + QA tests). Dismantling a station waits while its drone is out on a route.

## Cargo Lift (between layers)

| Lift | Power | Time per layer | Batch | Research |
|---|---|---|---|---|
| Cargo Lift | 15 kW | 15 s | 20 items | Deep Mining Logistics |
| Underground Transfer Station | 10 kW | 12 s | 20 items | Robotics II |

- Build one lift on each layer. `Tab` on a lift chooses its target layer (surface or a discovered layer); it pairs
  with the first lift on that layer.
- Items put into a lift (`E`, inserter, hauler, drone) ride down/up in batches. Transit time = time per layer ×
  layers crossed, and runs only with power ("No Power" pauses it). At the other end they go into the partner lift's
  slots; if those are full the batch waits ("Destination Full"). Nothing is lost.
- A Layer Logistics Container beside a lift is a collection crate for drones and haulers.
