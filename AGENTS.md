# Marvel United development instructions

Apply to both human and AI contributors (including ChatGPT and Claude).

- `codex/code-cleanup` is the main branch and the GitHub default branch. Start every change from its current head and check that head before editing. Use a short-lived branch for larger work, merge it back and then delete it, so that only the main branch remains. Never force-push or delete branches with unique commits.
- Keep changes small, focused and reviewable. Refactoring must preserve gameplay, visuals, input and saved settings unless a separate feature request explicitly changes them.
- Godot 4.3 is the current CI target. Avoid new engine APIs unless the engine version is intentionally upgraded. Use clear types at module boundaries; avoid cyclic preloads.
- Rules and effect sequencing belong in `scripts/core`. View scripts consume rule state and cues; animation must not independently change the rules. Add character, card and location content in data where possible.
- Keep lightweight menu previews separate from full-resolution cards and match-only models. Do not synchronously load the entire asset library at startup.
- Run the import (`godot --headless --editor --import`), then `tools/run_tests.sh` for all tests or `tools/run_tests.sh <test> ...` for targeted ones, then the Windows CI workflow. A green build is necessary, not proof of visual correctness. Do not report a run as passed before its result is available.
- Add regression tests for changed logic. Preserve timing and queue semantics, especially villain BAM, placements, overflow and animation completion.
- Record actual measurements separately from estimates; report unavailable monitors as unavailable. See `docs/maintenance.md`.
- `tests/replay_test.gd` replays 1,386 seeded bot games and compares each with `tests/replay_expected.txt`. A refactoring must keep it green unchanged. Re-record (`godot --headless --path . --script res://tests/replay_test.gd -- --record`) only when rules, log texts or presentation cues change on purpose, and name that change in the commit message.
- `python3 tools/check_code.py` must pass: every GDScript function declares parameter and return types (`Variant` where a value is really dynamic), and every `tests/*_test.gd` is registered in `tools/run_tests.sh` with its success marker, so CI runs it. CI (`.github/workflows/windows-build.yml`) runs on pushes to the main branch and on pull requests into it; if the main branch is ever renamed, update those triggers and this file in the same change.
- Villain rule parameters (K.O. and crisis limits, overflow variants, invulnerability, BAM! threat order) belong in `data/villains/*.json`. Only genuinely new mechanics need code, kept in `scripts/core/villain_rules.gd` or the effect libraries.
- `uploads/` is the raw upload inbox and is ignored by Godot (`.gdignore`). Sort files the game uses into `assets/`, reference them from data, and remove the upload copy once its Git blob matches the sorted file.

## UI texture reuse (mandatory)

- For every new or modified UI screen, menu, window, dialog, panel or control, reuse the existing Marvel United UI artwork and established styling rather than introducing a new visual style. This applies to menus, character selection, settings, in-game HUD and future game modes.
- Inspect the existing assets in `assets/gui/hud/` and the shared UI styling helpers before implementing. Reuse the appropriate original button textures (including normal, hover, pressed and disabled states), window/panel textures (`window_dark.png`, `panel_dark.png` and other existing panel variants), and existing portrait frames where appropriate. Preserve the existing fonts, color palette, backgrounds and interaction feedback.
- Use the existing vertical scrollbar textures `scroll_track_v.png`, `scroll_thumb_v_normal.png`, `scroll_thumb_v_hover.png` and `scroll_thumb_v_pressed.png`. For sliders use `slider_track.png`, `slider_fill_sky.png`, `slider_knob_normal.png` and `slider_knob_hover.png`. Reuse existing checkbox/radio textures when those controls are needed. Do not substitute default Godot styling where matching artwork exists.
- Prefer shared theme/skin helpers and existing nine-slice/margin conventions over duplicated styling. Preserve aspect ratios and verify hover, pressed, disabled and focus states, legibility and scaling at supported resolutions. Do not alter original texture files merely to fit a new layout.
- Only create replacement or additional UI artwork when no suitable existing asset is available; explain the gap and obtain the project owner's approval before introducing new artwork or changing the established visual style. Existing intentional screen-specific artwork and layout are retained unless a requested change requires otherwise.
- Review new UI against these rules before completion; report any unverified visual behavior or exceptions. A code check alone is not a visual test.
