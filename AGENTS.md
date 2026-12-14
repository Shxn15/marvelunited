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
