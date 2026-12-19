# Sprint 15 boss design

| Standard encounter | Entry and retreat | Three attacks | Preparation |
| --- | --- | --- | --- |
| Tidal Conduit | Dive at the Alien Sea pool with V. The Shallow Glow Reef vent replenishes oxygen and suit integrity just outside the basin. Walk back to the vent or press V to surface. | Directional Burst uses a locked lane. Tidal Wave uses a disk and a delayed annulus. Hydroplasma Sweep has three ordered sectors. | Pressure Seal reduces local drain and protects at depth. An Oxygen Capsule adds a field reserve. |
| Spore Sovereign | Enter the west clearing from the dry track on the east. Retrace the track to cancel the encounter. | Spore Ring has a delayed outer band. Resonance Pulse is a close disk. Spore Sectors place temporary hazards with an escape route. | Spore Filter reduces grove O2 drain. Carry Power Cells for the lamp and an Oxygen Capsule for the return. |
| Rift Monolith | Enter the Crystal Highlands terraces through the passage south of the Alien Sea pool. Return to the pool to reset the fight. | Rift Beam sweeps ordered sectors. Gravity Pulse expands into a delayed annulus. Crystalline Eruption marks targets before they burst. | Thermal Protection reduces cold-related O2 drain. The Headlamp, Suit Power and oxygen reserves support exploration through the terraces. |

All three encounters give weak-point recovery windows. The game uses the same 4W geometry for the telegraph and the damage test. A world-layer sight check gives solid cover priority. The floor and the arena boundary limit damage vertically and horizontally. Actual player shots, Dash, movement and terrain are sufficient. Guardian fight state pauses with the existing combat modal rule. Leaving the arena, losing the player or changing layers clears queued attacks and hazards. A reset returns the undefeated boss to its home with full health.

The Standard encounter uses modular solid geometry and cached materials. The Tidal Conduit uses cyan rings, the Spore Sovereign uses magenta hexagonal petals, and the Rift Monolith uses a violet segmented obelisk. Their old Guardian IDs continue to identify defeat and rematch state.

## Original asset provenance

The encounter bodies, assembly mounts and launch effects are original project geometry defined in `scripts/s15/expedition_s15.gd` and `scripts/s15/finale_s15.gd`. The expedition synthesizes startup, ignition and departure locally from oscillators and seeded noise in `scripts/audio/sfx_synth.gd`. These contributions ship as repository source. There are no new third-party asset downloads or recording licenses. The cutscene uses the S13 wreck and starfield, and combat and survival reuse existing Godot audio buses and cues.
