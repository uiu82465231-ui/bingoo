# STARLiT Phase 4Q — Visual & Audio Asset Register

## Visual Consistency & HD-2D Semi-Pixel Pipeline
- **World & Props**: `assets/sprites/starlit_night/` (painted indigo-night palette + unshaded `*_glow.png` maps, `pivots.json`).
- **Companions (4L / 4L-II)**: `assets/sprites/companions_4l2/` (36+ evolution species sprites).
- **Civilizations & NPCs (4O)**: 16 NPC portraits & world sprites + security drones.
- **Industrial & Aerospace (4P)**: `assets/sprites/engineering_4p/` (12 crisp 32×32 aerospace icons + 20 64×64 HD-2D machine sprites generated deterministically by `tools/art/paint_engineering_4p.py`).
- **UI & Overlays (4Q)**: Cohesive deep-indigo translucent cards with cyan/mint/amber hairline borders across HUD, Industry (12 tabs), Star Map, and Main Menu Overlay (`800×600` through `1920×1080`).

## Procedural & Ambient Audio (`SfxSynth`)
- Voice-limited polyphony (`MAX_VOICES = 8`) preventing clipping in 240-building factories.
- Master volume & mute wired live from `SettingsState` (`user://starlit_settings.json` / Web `localStorage`).
- Biome & weather ambient beds (`ambient_settlement_4o.wav` + Phase 4N rain/spore-wind procedural cues).

## Remaining Future Art Polish (Tracked for Phase 5)
- Optional dedicated 3D cutaway exterior art upgrades for future off-world biomes (Cinder Spire / Phase 5 destinations) — all First Planet gameplay systems have complete visual feedback and zero missing-texture errors.
