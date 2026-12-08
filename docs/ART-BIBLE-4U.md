# STARLiT — Art Bible (Phase 4U)

Master visual standard for the first planet. It extends `ART-PAINTED-FOREST.md` (night world), `INDUSTRIAL-ART-4P.md`
and the per-phase art packs; where they disagree, this file wins. Every rule below is checked by a tool or a test
where one exists (column "Check").

## 1. Style

**Detailed Semi-Pixel HD-2D**: hand-painted pixel sprites (billboards / flat props) standing in a real 3D
greybox-plus-shader world with real lights, contact shadows and depth. Mood keywords: mysterious alien planet,
bioluminescent forest, dark twilight, cozy industrial spaceship, ancient civilization, crystal caverns, deep water.

## 2. Camera

| Rule | Value | Check |
|---|---|---|
| Pitch | ~45° oblique (fronts and sides of buildings, wall thickness, tree height, cliff levels all visible) | `CameraRig` (unchanged in 4U) |
| Occlusion | A prop *h* m tall at depth *z* hides the floor up to *z − h*; tall trees only where that strip is already hidden; canopies / ship roof fade | `ART-PAINTED-FOREST.md`, `ship_roof_fade`, `canopy_light` |
| Picking | RMB target lock and LMB attack ray-cast through the same camera; any visual change must keep colliders separate from sprites | `test_camera_rmb_boss_qa` (42 checks) |

## 3. Locked palette

| Role | Colours | Used for |
|---|---|---|
| Environment | `#141B2D` `#1D2742` | night ground, cave rock, panels, plinths |
| Moss / forest | `#234E46` `#2F6B55` | moss, stalks, reef plants, grotto moss |
| Earth / stone | `#4B3A33` `#5F5A64` | rock strata, terraces, machinery, masts |
| Outline | `#0C1021` | rims, dark outlines, beacon rim |
| Warm safety | `#FF9B3D` `#FFD07B` `#D96828` | ship, base, lamps, inactive beacon (amber), warnings in UI |
| Bioluminescence | `#5CF2D6` `#37D6F5` `#9CFFE8` | discovery, resources, active beacon, waterfall, map beacons |
| Danger | `#B83BF0` `#E84393` `#4A1859` | Guardians, hostile telegraphs, ancient glyphs (violet) |

Light language: **amber = safety / base**, **mint-cyan = discovery / resources**, **magenta-crimson = danger /
Guardian**, **violet = ancient technology**. New 4U content uses only these hues (beacon, grotto, underwater clues).

## 4. Pixel scale (texel density)

Sprites are drawn so one source pixel covers a similar world size. Measured `pixel_size` (m per source pixel):

| Class | Frame (source px) | pixel_size | On screen at 1080p (approx.) | Proposal 4U |
|---|---|---|---|---|
| Explorer | 256×256 painted frames (4D anim) | 0.009 (`SpriteFx.DEFAULT_PIXEL_SIZE`) | ~1.8 m tall | keep; new frames 64–96 px *content* inside the 256 canvas |
| Lumen | 256×256 | 0.0072 (4D) / 0.0031 | ~0.7 m | keep |
| Small wildlife | 128–256 | 0.011–0.013 | 0.6–1.0 m | 48–96 px content |
| Large wildlife / Strider | 256 | 0.014 | 1.4 m | 96–192 px content |
| Guardians | 512+ | per boss | 4–7 m | 192–512 px content |
| Item icons | 32–64 | UI | 32–48 px on HUD | 32×32 or 48×48 |

Filtering: `TEXTURE_FILTER_NEAREST_WITH_MIPMAPS` for every world sprite (`SpriteFx.configure_character /
configure_fx`); HUD text stays vector-font (crisp). Do not mix linear-filtered sprites into the world.

## 5. Asset quality rules (QA-A)

Every sprite must have a clean alpha edge (no white fringe), no baked background or frame, a pivot on the ground
contact point (`pivots.json` for props), a separate `*_glow.png` when it emits light, a contact shadow when it
stands on the ground, and a collider that matches its footprint and is separate from the sprite node.

Automated: `python3 tools/art/asset_audit_4u.py` (writes `data/definitions/asset_manifest_4u.json`; `--check`
fails on referenced sprites with a fringe or baked frame). FX and glow masks are exempt from the fringe test
(they are drawn additive). Fix: `python3 tools/art/defringe_4u.py <png...>`.

## 6. Zone identity (first planet)

| Zone | Key colours | Signature elements |
|---|---|---|
| Ship Landing | amber + navy | cutaway hull, lanterns, pet pad, capsule |
| Giant Root Forest | moss + mint | crescent canopies, root bridges, glowing stalks |
| Bioluminescent Wetlands | jade water + mint | lily pads, reeds, moth habitat |
| Crystal Highlands | violet + cyan | layered strata, crystal spires, Kryolith arena |
| Frontier | per biome (4T variants) | plateaus, ravines, ruin walls, beacons |
| Caves L-1…L-5 | cyan → organic → teal mist → volcanic → violet tech | L-1 Mistfall Grotto waterfall (4U) |
| Underwater | teal → deep blue | reef vent bubbles, sunken machinery, scale marks (4U) |
| Settlements | warm amber safety light per culture | Verdari Grove, Kharuun Forgehold, Nymari Haven, Ashen Outpost, Nomad Camp |

## 7. Accessibility

Telegraphs and status read by **shape + motion + colour** (never colour alone); settings keep screen shake,
reduced flash and particle quality (particle quality now also scales the grotto mist).
