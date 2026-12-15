# Marvel United development instructions

Apply to both human and AI contributors (including ChatGPT and Claude).

- Start from the agreed current integration branch; check its head before editing. Until the cleanup is verified, use `codex/code-cleanup`. Never force-push or delete branches with unique commits.
- Keep changes small, focused and reviewable. Refactoring must preserve gameplay, visuals, input and saved settings unless a separate feature request explicitly changes them.
- Godot 4.3 is the current CI target. Avoid new engine APIs unless the engine version is intentionally upgraded. Use clear types at module boundaries; avoid cyclic preloads.
- Rules and effect sequencing belong in `scripts/core`. View scripts consume rule state and cues; animation must not independently change the rules. Add character, card and location content in data where possible.
- Keep lightweight menu previews separate from full-resolution cards and match-only models. Do not synchronously load the entire asset library at startup.
- Run import, targeted tests and the Windows CI workflow. A green build is necessary, not proof of visual correctness. Do not report a run as passed before its result is available.
- Add regression tests for changed logic. Preserve timing and queue semantics, especially villain BAM, placements, overflow and animation completion.
- Record actual measurements separately from estimates; report unavailable monitors as unavailable. See `docs/maintenance.md`.
- After a tested integration, use a stable main branch and one development branch; merge temporary feature branches before removing them. Do not move the default branch without verifying the build and CI branch triggers.

## UI texture reuse (mandatory)

- For every new or modified UI screen, menu, window, dialog, panel or control, reuse the existing Marvel United UI artwork and established styling rather than introducing a new visual style. This applies to menus, character selection, settings, in-game HUD and future game modes.
- Inspect the existing assets in `assets/gui/hud/` and the shared UI styling helpers before implementing. Reuse the appropriate original button textures (including normal, hover, pressed and disabled states), window/panel textures (`window_dark.png`, `panel_dark.png` and other existing panel variants), and existing portrait frames where appropriate. Preserve the existing fonts, color palette, backgrounds and interaction feedback.
- Use the existing vertical scrollbar textures `scroll_track_v.png`, `scroll_thumb_v_normal.png`, `scroll_thumb_v_hover.png` and `scroll_thumb_v_pressed.png`. For sliders use `slider_track.png`, `slider_fill_sky.png`, `slider_knob_normal.png` and `slider_knob_hover.png`. Reuse existing checkbox/radio textures when those controls are needed. Do not substitute default Godot styling where matching artwork exists.
- Prefer shared theme/skin helpers and existing nine-slice/margin conventions over duplicated styling. Preserve aspect ratios and verify hover, pressed, disabled and focus states, legibility and scaling at supported resolutions. Do not alter original texture files merely to fit a new layout.
- Only create replacement or additional UI artwork when no suitable existing asset is available; explain the gap and obtain the project owner's approval before introducing new artwork or changing the established visual style. Existing intentional screen-specific artwork and layout are retained unless a requested change requires otherwise.
- Review new UI against these rules before completion; report any unverified visual behavior or exceptions. A code check alone is not a visual test.
