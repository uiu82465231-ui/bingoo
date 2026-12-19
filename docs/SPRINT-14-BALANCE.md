# Sprint 14 · Resource flow and balance

Production starts on the ordinary landing route. Two mineable cyan nodes provide a total of four ore at the landing. Two ore repair the generator, one makes an Algae Culture, and one supplies the capsule casing. The player can collect Raw Water at a shore or draw condenser water at the repaired generator for 2 kJ. Three fixed planters are commissioned for 2 kJ at the Fabricator. Existing player-built planters work within 20 m of the dome on the surface.

| Culture | Growth target | Water | Energy per crop | Yield | Processing |
| --- | ---: | --- | ---: | --- | --- |
| O2 Algae | 75 s | One water | 18 kJ | 2 algae, 1 culture returned | 2 algae + 1 cyan ore + 1 kJ → 1 Oxygen Capsule |
| Energy Crystals | 90 s | One water | 21.6 kJ | 3 crystals, 1 culture returned | 2 crystals + 1 kJ → 1 Power Cell |
| Bio-Polymer Bulbs | 105 s | Two water | 25.2 kJ | 3 bulbs, 1 culture returned | Bulbs feed the Rad Lining, Pressure Seal, Spore Filter and Thermal Protection recipes |

The S3 alternative cultures remain valid. Starleaf supplies the same O2 Algae ingredient, and Emberpepper supplies the same Energy Crystal ingredient. Empty plots accept the first available culture. Tab cycles carried cultures. Water and progress carry through a power cut. Maturity, consumption and seed return use the existing farming transaction.

| Suit and habitat | Initial tuning |
| --- | --- |
| EVA oxygen | 100 units, 0.556 units/s in neutral air on Standard, about 180 seconds |
| Refilling | 22 units/s in powered habitat, near the powered relay, aboard ship or at an underground air source |
| Oxygen Capsule | Restores up to 60 units. It consumes one item from the carried bag. |
| Emergency refuge | The unpowered dome sustains breathable air up to 24 units. Clone Bay recovery also provides the reserve. After repairing the dome, resting in the Habitat refuge sets a new recovery point. |
| Suit power | Existing headlamp field, capacity 40, initial power 12, nominal drain 1/s while on, Power Cell restores up to 25 |
| Charger | 7 suit units/s, costing 0.2 kJ per suit unit |
| Habitat storage | 90 kJ, 24 kJ on the first successful repair, 0.5 kW idle load, up to 4 kW solar generation based on the existing planetary light level |
| Habitat Relay | Can be switched off. One carried Power Cell adds 14 kJ and restarts the relay. |
| Fabrication | 1 kJ on success, including the three culture recipes |
| Crater Plains | Radiation beyond the starter valley. Rad Lining removes the 1.15× air drain and periodic injury. |
| Alien Sea | Diving uses the canonical tank and existing depth pressure. Pressure Seal prevents pressure injury. |
| Xenogrove | Spores raise air drain to 1.9×. Install a Spore Filter. |
| Crystal Highlands | Temperature raises air drain to 1.3× and causes occasional injury. Thermal Protection mitigates surface exposure. |


## Standard route measurements

The gameplay scene reported 22.03 s from New Game to generator repair, 27.13 s to the first planting and feeding, and 109.50 s to the first harvest. The harvest time includes the route's deliberate wait before pressing E. The plant's simulation target is 75 s of powered time, and time spent in the test's Inventory interval was paused. Refilling a completely empty 100-unit tank takes approximately 4.55 s with powered air. The nearest starter cyan deposit is about 8.9 m straight-line from spawn, and the habitat centre is about 16.4 m away. Walls and mineable props add distance to the walk.
