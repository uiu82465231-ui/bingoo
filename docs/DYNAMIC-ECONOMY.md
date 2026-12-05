# Dynamic Economy (Phase 4O)

Rules: `scripts/game/economy_state.gd` (`state.market`). Save: SaveV3 optional block `economy_4o` (strict).

- **Star Credits**: one integer wallet (start 40, cap 999 999 999). Earned from quests, dungeon rewards, kills,
  selling; spent at shops.
- **Shops** (5): Grove Market (Mira Sel), Forgehold Smithy (Doga Flint), Shell Market (Pell Shoal), Scrap Bazaar
  (Vex Karrow), Smugglers' Den (Sable Quint, Ashen ≥ Neutral). Each item has a max stock and restocks one unit per
  `restock_ms` of game time (whole-ms timers, saved). Shops also buy a list of goods, including Phase 4M
  industry outputs (steel plate, gears, circuits, alloys, fuel).
- **Prices**: base price per item (data "prices") × multiplier. Each (shop, item) has an integer pressure:
  buying +1 per unit, selling −1; multiplier = 1 + 0.05 × pressure; pressure decays one step toward 0 every 60 s.
- **No arbitrage**: buy multiplier is clamped to 0.60–1.80 *after* the reputation factor; sell multiplier
  (0.45 × m × rep) is clamped to 0.20–0.55. Buy rounds up, sell rounds down, so no sell price anywhere ever
  reaches a buy price anywhere (tested over every shop × item × pressure × tier).
- **Atomic trades**: a buy with too few credits, no stock or no bag room changes nothing; a sell with too few
  items changes nothing.
- Hostile tier: the shop refuses to trade.
