# STARLiT Phase 4Q — New Player Experience (NPE)

## Overview
Phase 4Q delivers a complete onboarding flow so new players can launch, configure, learn, and save STARLiT without external documentation or `[F3]` diagnostics, while keeping immediate boot compatibility for all automated tests.

## Key Source Files
- **Onboarding & Story Rules**: [`scripts/game/experience_state.gd`](../scripts/game/experience_state.gd) (`ExperienceState`, SaveV3 optional strict block `experience_4q`)
- **Main Menu & Overlay UI**: [`scripts/ui/main_menu_overlay.gd`](../scripts/ui/main_menu_overlay.gd) (`MainMenuOverlay`, layer 40)
- **Settings Persistence**: [`scripts/game/settings_state.gd`](../scripts/game/settings_state.gd) (`SettingsState`, `user://starlit_settings.json` + Web `localStorage`)

## Features
1. **Main Menu (`[Esc]` / top-right `Menu [Esc]` button / `?menu=1`)**:
   - Displays STARLiT branding over the live animated Verdant Moon scene.
   - **Continue / Resume** (adapts to valid save availability), **New Game Setup** (Player Name, World Name, World Seed, Difficulty `Explorer` / `Standard` / `Hardcore` + overwrite confirmation when a save exists), **Load / Export / Import Save JSON**, **First Planet Story & Completion**, **Settings**, **Controls Reference**, **Credits**, and **Quit to Desktop** (Desktop only).
2. **Skippable Opening Sequence (`OPENING_STEPS`, 5 live milestones)**:
   - Advances organically through real gameplay actions (`ship_landed` -> `tools_ready` -> `lumen_ready` -> `first_harvest` -> `first_craft`).
   - Includes a one-click **`Skip`** button that cleanly completes onboarding without losing starter items or story credit.
   - Automatically hides whenever modal windows (`Phase4JUI`, `Star Map`, `MainMenuOverlay`) are open.
3. **Contextual Tips (`CONTEXTUAL_TIPS`, 12 triggers)**:
   - Cooldown-gated (`12 s` minimum between tips) and persisted in `experience_4q.completed_tips` so completed tips never spam the player on reload.
