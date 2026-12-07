# STARLiT — World Map & Waypoints (Phase 4T)

- **[M]** opens the map window on the **Surface** layer (`WorldMap4T`) unless the explorer is underground; the
  layer bar still switches to L-1..L-5 (unchanged Underground map).
- Surface view: equal X/Z scale, fitted to the core world + discovered chunks + waypoints + explorer; fog of war on
  undiscovered Frontier chunks; terrain features in discovered chunks (violet); seen (mint) and recorded (grey)
  discoveries; settlements / dungeon gates; ship (amber); waypoints (colour, name, active ring); explorer.
- **Waypoints**: left-click the map to drop one (default name "Waypoint N", the first becomes active); side
  list: set active, cycle icon / colour, rename (name field + Enter), delete. Up to 24. Layers: surface,
  underwater, underground L-1..L-5. Saved in `exploration_4t`.
- **HUD minimap**: active waypoint name and distance, a ring when in view, an edge arrow when not; discovery pips.
- **Guidance**: `ExplorationState4T.active_guidance(pos)` gives distance and compass bearing (0 = north, -Z).
- **Beacon fast travel**: not added in 4T (the 4S Exploration Beacon is still data-only); the waypoint system
  covers navigation. Rules for a later fast travel are listed in HANDOFF-4T.
