# Architecture

How the game is put together, where new content goes and how changes are checked.
The binding rules for contributors (people, Codex, Claude) are in `AGENTS.md`.

## Layers

```
data/                    content as JSON: heroes, villains, locations, scenario, campaign
scripts/core/            rules engine, no rendering
  game_state.gd          state of a match and read-only queries
  game_controller.gd     setup, step queue, turn sequence, cues, rule delegates (extends game_state.gd)
  villain_turn.gd        master plan, villain movement, BAM!, threats, placement, overflow
  hero_actions.gd        legal actions, costs and their resolution, location actions
  hero_damage.gd         damage, protection, bodyguards, discards, K.O.
  mission_rules.gd       defeats, rescues, cleared threats, villain damage, missions
  rapid_attacks.gd       attacks clicked while an attack animation still runs
  training_tools.gd      training room commands (journal entries, replayed by undo)
  training_table.gd      training: swap hero/location/villain table, free hands, next plan
  match_history.gd       finished matches (user://match_history_v1.dat)
  match_stats.gd         statistics from that history: totals, rank/XP, records, achievements
  villain_rules.gd       shared villain rules: setup order, movement types, K.O. limits
  villain_behaviour.gd   hooks for villain mechanics that need code
  villains/<id>.gd       one file per villain with own mechanics (extends VillainBehaviour)
  hero_effects.gd        effect ops several heroes share, availability checks, helpers
  heroes/<id>.gd         one file per hero with own special abilities
  effect_library.gd      registry: effect op name -> function
  *_effects.gd           villain, location and Gauntlet effect ops
  *_state.gd, *_card.gd  data models built from the JSON
scripts/view/            presentation: board, HUD, menus, animations
  hud.gd                 builds the HUD widgets, settings menus (extends hud_display.gd)
  hud_display.gd         HUD state and refresh: villain, missions, turn, actions, hand, hover
  board_view.gd          3D scene, input dispatch, sync with the game (extends board_controls.gd)
  board_controls.gd      camera, picking, hover previews, highlights
  hero_selection.gd      selection screen: build, pages, launch (extends hero_roster.gd)
  hero_roster.gd         rosters: filters, favorites, visibility, portrait grids, team
  selection_panels.gd    selection state, location pool dialog, opens the gallery
  training/              training room window: hero, board, villain and general tabs, pickers,
                         hand editor, saved setups (training_room.gd builds it)
  menu/                  main menu (over the selection), campaigns, Infinity Gauntlet parts,
                         menu-style confirm, menu_sky (one-pass menu background);
                         menu_flow.gd hands over between them
  stats/                 statistics screen from the main menu: overview, heroes, villain
                         album, chronicle, achievements (stats_screen.gd builds it)
  gallery/               gallery screen (seasons, heroes/villains, detail tabs) and the
                         tilting, shimmering cards; gallery_pages.gd fills the tabs
  settings/              tabbed settings window, its controls and the table preferences
  pause/                 in-game menu: continue, save, restart, settings, main menu
  end/                   end of match screen: result, match stats, XP, records, achievements
  board_playback.gd      queues presentation cues and runs them in order (extends playback_events.gd)
  playback_events.gd     one animation per cue: BAM!, placements, flights, rescues, missions
  playback_stage.gd      playback state and building blocks: tweens, title cards, highlights
scripts/main.gd          wires selection, match, HUD and board
tests/                   headless regression tests, replay digests, test bot
tools/                   run_tests.sh, check_code.py, menu preview generator
```

Large classes are layered by inheritance: each lower layer (`GameState`, `SelectionPanels`,
`HeroRoster`, `HudDisplay`, `BoardControls`, `PlaybackStage`, `PlaybackEvents`) holds state
and helpers and never calls the layer above it; the top file builds the nodes and wires input. Keep view files under
about 600 lines by adding such a layer or a helper script instead of growing one file.

The rule modules are static functions that receive the `GameController` as first
argument. The controller keeps short delegates with the original names, so its public
API and every Callable in the step queue stay stable.

## How a turn runs

All rule steps go through the controller's step queue (`_add_steps`, `process`). When a
step needs a decision, it calls `ask(...)`, which sets `pending` and pauses the queue
until `resolve_choice(index)`. Players act only through `get_actions()` and
`perform(action)`; actions are plain dictionaries, so a future online mode can send them
over the network. Randomness comes from one seeded RNG, so the same seed and the same
actions always give the same game.

Views never change rules. In paced play the controller emits `presentation` cues
(BAM!, drops, overflow, damage, missions) and waits; `BoardPlayback` animates them and
calls `resume_presentation()`.

## Where new content goes

| Content | Data | Code (only when needed) |
| --- | --- | --- |
| Hero | `data/heroes/<id>.json` (deck, specials as effect ops, `portrait_frame`) | a new op only this hero has: `scripts/core/heroes/<id>.gd` with `register_into`, listed in `HeroEffects.HERO_RULES` |
| Villain | `data/villains/<id>.json` (health, BAM!, overflow, limits, switches, master plan, threats) | a mechanic only this villain has: `scripts/core/villains/<id>.gd` overriding `VillainBehaviour` hooks |
| Location | `data/locations/*.json` (slots, start tokens, end-of-turn effect) | a new op in `location_effects.gd` or `expansion_location_effects.gd` |
| Art | `assets/...` (raw uploads stay in `uploads/`, which Godot ignores) | none |

Engine and view code never compare with a hero or villain id. If a new villain needs a
moment the hooks do not cover, add a hook with a neutral default to
`villain_behaviour.gd` and call it from the engine.

## Checks

| Check | What it guards |
| --- | --- |
| `python3 tools/check_code.py` | typed function signatures, every test registered, no character special cases |
| `tests/replay_test.gd` | 1,386 seeded bot games (all villains, paced and unpaced, Gauntlet) must match `tests/replay_expected.txt` exactly |
| `tools/run_tests.sh` | all test scripts plus Red Skull and Taskmaster simulations |
| Windows CI workflow | all of the above, then the Windows export |

A refactoring keeps the replay test green without re-recording. An intended change of
rules, log texts or cues re-records it (`-- --record`) and says so in the commit.
Visual changes are not covered by these checks; look at the game for them.
