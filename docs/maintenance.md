# Technical maintenance and release checklist

## Code structure
The selection view delegates compact previews, layout, the gallery, location dialog construction and visibility persistence. Camera geometry (including board picking), figure layout, movement/action costs, storyline and hero-location queries, location filter predicates and master-plan placement planning are independent of UI/state orchestration. HUD summary/location text and villain playback descriptions/timing are independently testable presentation helpers. Symbol payment is isolated in ActionRules with regression coverage for card/marker priority, explicit wild selection and token bonuses. The controller retains stateful rule sequencing; HUD and playback retain widget/tween orchestration. Villain parameters are read from `data/villains/*.json`; mechanics that only one villain has live in `scripts/core/villains/<id>.gd` behind the hooks of `VillainBehaviour` (setup, K.O., location crises, end of turn, storyline flips, BAM! while absent, HUD and dashboard counters). Hero abilities that only one hero has live in `scripts/core/heroes/<id>.gd`; shared ops stay in `hero_effects.gd`. The controller delegates its rules to VillainTurn, HeroActions, HeroDamage, MissionRules, RapidAttacks and TrainingTools. Controller and views contain no character ids. Do not keep splitting these scripts solely to reduce line count. Actual Windows performance and visual smoke testing remain separate release checks.

## CI and game rules
Tests run locally before every push to `codex/live-test`; the Windows workflow runs only on demand, when an EXE is needed. It imports Godot 4.8, generates previews, runs `tools/run_tests.sh` and exports the executable. The script runs every test script listed in it plus 200 seeded matches each with the default villain, Red Skull and Taskmaster (600 total); each test must exit cleanly, print its success marker and log no script error. Failed runs upload the test logs as the `test-logs` artifact. A newer push to the same branch cancels a build that is still running. Do not infer success from a queued run. For another villain run `tools/run_tests.sh sim_test:<villain_id>` locally.

## Actual performance
Use the exported Windows build on the same PC, resolution, map and settings for before/after measurements. Run three cold starts and three warm starts; record median and worst observed timings for startup, selection, gallery, match load, and return to menu. Record idle and combat FPS with identical camera positions and animation settings; log RAM/VRAM and confirm resources are released after repeated matches. The local `user://performance.jsonl` log records elapsed stages and engine-reported memory, FPS and process time at instrumented points. Engine static memory is not the Windows process working set; check that separately in Task Manager. Headless FPS and unavailable memory monitors are not benchmarks.

## Manual release smoke test
- Open the selection; fill places, swap two heroes, change the team size and the opponent; open the board with everybody, search, filter, favorite, hide and unhide heroes; roll the band and verify that the pictures in sight come first.
- Open the gallery from the menu and with the right button from the selection: move over the wall, pick a team, open a hero, turn his pages, take a card off the wall and go back step by step. Set rules, switch places off and on, and restart to check saved preferences and the last team.
- Play a full match for each base villain, including BAM, overflow, threats, moves, damage, rescues and all mission completions. Compare classic and Manhattan maps, traffic toggle, camera movement and animation speed.
- Return to the menu and start a second match; check for stuck input, stale textures and excessive memory growth.

## Branches
`codex/live-test` is the only long-lived branch and is meant to be the GitHub default branch (GitHub offers manual workflows only when they exist there). The rules for agents are in `AGENTS.md`. Before deleting any branch, confirm that `git rev-list --count origin/codex/live-test..origin/<branch>` is 0 and that no open pull request still needs it. Never delete the sole reference to unmerged work.

On 2026-12-15 these branches had no commits outside the main branch. Their last commits remain in its history; a branch can be restored with `git push origin <sha>:refs/heads/<name>`:
- `claude/confident-meitner-csssng` (former default branch): `fd9300d7d4778b6d3909569cd2ea09cc2ecbe1c3`
- `codex/comic-impact-animationen`: `fcef975bb68b0d778caf643a76870e844cfc6962`
- `codex/miniaturen-orte-spielbrett`: `6c4246dd1d7936bdae2b4bc6805e24be71ab7fa9`

Headless runs in this container print `ERR_CANT_OPEN` from ALSA when no sound device exists; that is the environment, not the game. "ObjectDB instances leaked at exit" appears when a script quits while a match is still animating; `repeat_match_test` checks that normal match ends release their objects.
