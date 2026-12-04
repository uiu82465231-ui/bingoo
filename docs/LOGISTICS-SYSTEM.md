# STARLiT Logistics (Phase 4M)

Belts, inserters, flow parts and storage. Rules: `IndustryState` (`scripts/game/industry_state.gd`).
Overview: [INDUSTRIAL-SYSTEM](INDUSTRIAL-SYSTEM.md).

## Directions

Everything sits on 1 m cells. A part faces **forward** (+X at rotation 0, +Z at 90; Build Mode `Z` turns it 90°).
**Left** of forward is `(f.z, -f.x)` and **right** is `(-f.z, f.x)`. On screen, with the default camera, a belt
facing right has its left side toward the top.

## Conveyors

| Belt | Time per cell | Items per cell | Research |
|---|---|---|---|
| Basic Conveyor | 1.0 s | 4 | Logistics I |
| Reinforced Conveyor | 0.7 s | 4 | Logistics II |
| High-Speed Conveyor | 0.4 s | 4 | Logistics III |
| Conveyor Ramp | 0.9 s | 3 | Logistics III (height is visual in this phase) |
| Underground Conveyor Link | 0.6 s per cell spanned | 4 | Logistics III; an entry pairs with the next link ahead with the same facing, up to 5 cells away |

- Two phases per step: every belt advances its items (front first, items keep their spacing = time ÷ capacity),
  then front items that reached the end hand off to whatever is ahead (belt, machine, storage, flow part).
- A belt only accepts from its back or its sides; a full target stops the line (nothing is dropped).
- Belts draw a little power (0.1–0.25 kW) and slow down in proportion to the network's satisfaction.
- Machines push finished output onto a belt that leads away from them (auto-output).

## Inserters

An inserter takes from the cell behind it (or 2 cells for the Long-Reach) and drops into the cell ahead.

| Inserter | Swing | Reach | Note |
|---|---|---|---|
| Basic | 1.2 s | 1 | |
| Fast | 0.6 s | 1 | |
| Long-Reach | 1.5 s | 2 | |
| Filter | 1.0 s | 1 | `Tab` cycles its filter through the items in your bag (or none) |

- **Only items the target accepts now** are picked (machine inputs of the current recipe, storage filters, room).
- **The pick is atomic.** When two inserters (or an inserter and a hauler) want the same last item, the first in
  creation order gets it; the other sees nothing. Hauler reservations are respected.
- If the target fills up while the item is in the hand, the inserter **holds it** ("Target Full") until there is room.
- Statuses: Idle, Moving, Waiting, Target Full, No Target, No Power.

## Flow parts

Each holds a small buffer and hands one item per step to its outputs (left / forward / right).

| Part | Rule |
|---|---|
| Splitter | alternates left and right (round robin); if one side is full the other is used |
| Merger | everything forward |
| Item Sorter | the filtered item (or item category) goes **left**, everything else **forward**; `Tab` sets the filter |
| Priority Junction | forward first, then left, then right |
| Overflow Outlet | forward until it is full, then right |
| Logistics Gate | forward while open. Open/close from the Logistics tab. `Tab` sets a threshold: open only while the storage two cells ahead holds fewer than N items |

## Storage

| Storage | Slots | Accepts | Research |
|---|---|---|---|
| Industrial Storage (2×2) | 16 | anything | Logistics II |
| Ore Silo (2×2) | 24 | raw minerals | Logistics II |
| Biological Storage (2×2) | 16 | botanical + xenobiology | Bio Technology I |
| Component Warehouse (2×2) | 20 | industrial + processed parts | Logistics III |
| Logistics Container (1×1) | 8 | anything (drone / lift pick-up point) | Logistics III |
| Layer Logistics Container (1×1) | 10 | anything (beside a lift) | Deep Mining Logistics |

Per storage (Storage tab, `Tab` on it):
- **Filter**: only listed items.
- **Max** per item.
- **Reserve** per item: kept back from inserters, haulers and drones.
- **Priority** 0–9: haulers and drones fill the higher one first.

`E` stores what fits from the bag; `C` takes everything out. Dismantling returns the contents.

## Legacy outpost modules

The 4H/4J processors (Alloy Furnace and friends) and Field Storage take part: inserters and haulers can feed and
empty them (a processor keeps a partial-batch buffer), and the old Power Unit acts as an 8 kW generator for
industrial networks within its socket range.
