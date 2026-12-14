# Technical maintenance and release checklist

## Current cleanup
The selection view delegates compact previews, layout, gallery page construction, location dialog construction and visibility persistence. Camera geometry (including board picking), figure layout, movement/action costs, storyline and hero-location queries, location filter predicates and master-plan placement planning are independent of UI/state orchestration. HUD summary/location text and villain playback descriptions/timing are independently testable presentation helpers. Symbol payment is isolated in ActionRules with regression coverage for card/marker priority, explicit wild selection and token bonuses. The controller retains stateful rule sequencing; HUD and playback retain widget/tween orchestration. Do not keep splitting these scripts solely to reduce line count. The UI redesign may proceed from a verified integration commit; actual Windows performance and visual smoke testing remain separate release checks.

## CI and game rules
The Windows workflow imports Godot 4.3, generates previews, runs regression tests, and exports the executable. It also runs 200 seeded matches each with the default villain, Red Skull and Taskmaster (600 total). Inspect individual step logs for the success markers; do not infer success from a queued run. For other villains run `godot --headless --script res://tests/sim_test.gd -- red_skull` (or `taskmaster`) from the project root.

## Actual performance
Use the exported Windows build on the same PC, resolution, map and settings for before/after measurements. Run three cold starts and three warm starts; record median and worst observed timings for startup, selection, gallery, match load, and return to menu. Record idle and combat FPS with identical camera positions and animation settings; log RAM/VRAM and confirm resources are released after repeated matches. The local `user://performance.jsonl` log records elapsed stages and engine-reported memory, FPS and process time at instrumented points. Engine static memory is not the Windows process working set; check that separately in Task Manager. Headless FPS and unavailable memory monitors are not benchmarks.

## Manual release smoke test
- Open hero and villain selection; search, filter, favorite, hide and unhide heroes; scroll and verify simultaneous previews.
- Open gallery and switch profile, cards and equipment repeatedly. Toggle locations, check filters, inspect the high-res hover and restart to check saved preferences.
- Play a full match for each base villain, including BAM, overflow, threats, moves, damage, rescues and all mission completions. Compare classic and Manhattan maps, traffic toggle, camera movement and animation speed.
- Return to the menu and start a second match; check for stuck input, stale textures and excessive memory growth.

## Branches
Keep the current known-good development branch until the cleanup builds successfully. Verify ancestry and open pull requests before establishing main/develop, update CI branch triggers and default branch through GitHub settings, and remove only branches whose work is safely retained. Never delete the sole reference to an unmerged feature.

## UI handoff
The older development branches were checked against cleanup commit `372b152`: all published changes are ancestors of cleanup (93, 29 and 12 commits ahead respectively). Keep their refs and any open PRs until the ongoing texture work has been reconciled. Use `codex/code-cleanup` as the current integration branch, not the outdated default branch. For the new UI, branch from the latest successful build or use the integration branch after CI is green. Preserve existing signals, presentation cues and rule APIs. Do not change the default branch or delete refs until the user can verify their outstanding work is integrated.
