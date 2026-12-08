# STARLiT — Guardian Art (Phase 4U)

Combat state machine, hitboxes, damage timing and Rematch rules from 4R/4S are unchanged. 4U only changes what the
player sees and hears while a Guardian winds up.

## In the game after 4U

| Guardian | Telegraph shape (readable without colour) | Colour | Warning sound | Sprite poses |
|---|---|---|---|---|
| Vespara — The Brood Sovereign | ring + three inward claw chevrons, dashed border turning | magenta / crimson `#E84393` | `gdn_vespara_warn` insect chitter swell | existing 4R poses: idle_01, idle_02, telegraph, attack, enraged, defeated |
| Kryolith — The Crystal Titan | hexagon (6-sided border and fill), no rotation (heavy) | violet / crystal `#B83BF0` | `gdn_kryolith_warn` grinding rumble | same pose set |
| Neravoss — The Abyssal Leviathan | ring + pulsing outer wave ring | cyan / abyssal `#37D6F5` | `gdn_neravoss_warn` deep falling call | same pose set |
| AETHRON (optional) | unchanged 4K behaviour | violet / cyan | — | `AethronBoss` |

Timing indicator: the centre fill grows from 5 % to 100 % over the Guardian's `telegraph_s`, so the border is
reached when the attack lands; radius grows with phase (`2.8 + 0.45 × phase`), matching the 4R hit radius.

Weak point (4R): `weak_point_open` during RECOVERING keeps the 4R visual (pose change + glow); unchanged.

## PENDING ART

Full sheets for all four (12 states each: idle, patrol, alert, claw / slam / tail sweep, charge anticipation,
charge / shockwave / rush, projectile / crystal shot / vortex, summon, weak-point exposure, hit, phase transition,
defeat), arena dressing (brood nests, crystal pillars, abyss ruins) and the Core / material pickups are specified
in `IMAGE-PROMPTS-4U.md` (Guardian Pack). Status PENDING ART until delivered and audited.
