# STARLiT — Aquatic Exploration (Phase 4T)

Existing zones are unchanged: Shallow Glow Reef, Abyssal Root Caverns, Crystal Abyss (`scenes/world/*.tscn`),
oxygen / pressure rules in `UnderwaterState`, gear from 4F / 4G / 4R / 4S.

4T adds three underwater discoveries (they need a dive, cond `dive`):

| Id | Name | Position | Reward |
|---|---|---|---|
| `wd_reef_vent` | Glow Reef Oxygen Vent | (52, 0, -46) | 2 Bio filament, 1 Luminous tissue |
| `wd_sunken_ruin` | Sunken Ruin Plinth | (53.5, 0, -64.5) | 1 Proto-tech fragment, 1 Ancient circuit |
| `wd_abyss_trace` | Leviathan Scale Marks | (50.5, 0, -76) | clue to Neravoss |

The surface shallow stream variant is wadeable water (no dive) and the Frontier ponds keep SWIM. QA-J walks into
a wetland pond (WALK -> SWIM) and back out with real keys.

Not done in 4T (backlog): new aquatic flora / coral meshes, fish schools, caustics and bubble effects beyond the
existing reef visuals.
