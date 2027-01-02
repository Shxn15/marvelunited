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
  hero_turn.gd           hero turn: start, draw, playing a card, end of turn (hero hooks)
  hero_actions.gd        legal actions, costs and their resolution, location actions
  action_flow.gd         WIP: which results of a hero's action the rules do not wait for
  hero_damage.gd         damage, protection, bodyguards, discards, K.O.
  mission_rules.gd       defeats, rescues, cleared threats, villain damage, missions
  rapid_attacks.gd       attacks clicked while an attack animation still runs
  training_tools.gd      training room commands (journal entries, replayed by undo)
  training_table.gd      training: swap hero/location/villain table, free hands, next plan
  rehearsal.gd           Dev Tools: stages one choice or event and puts the match back afterwards
  choice_spots.gd        WIP: where on the table the answers of a question lie, and which are pictures
  match_history.gd       finished matches (user://match_history_v1.dat), each with its replay
  match_stats.gd         statistics from that history: totals, rank/XP, records, achievements
  solo_mode.gd           S.H.I.E.L.D. solo: three heroes share deck, hand and tokens; K.O. loses
  commander_mode.gd      Commander solo: one hero, deck and display of the helpers, whose card it is; the numbers of
                         a villain come from GameState.team_count(), "another hero" from other_heroes()
  battle_plans.gd        its Battle Plans (data/battle_plans.json)
  super_villain.gd       Super Villain: a player leads the villain. His hand of plans, his cards, the deal of the
                         setup (scenario.challenges.super_villain); his questions carry "side": "villain" in
                         GameState.pending, secret() says which of them the heroes must not see
  super_villain_cards.gd, super_hero_cards.gd   the cards of both sides (data/super_cards.json)
  tutorial_setup.gd      scenario of the interactive tutorial (data/tutorial.json)
  villain_rules.gd       shared villain rules: setup order, movement types, K.O. limits
  villain_behaviour.gd   hooks for villain mechanics that need code
  villain_companion.gd   a further villain figure with own location and health (e.g. Scarlet
                         Witch beside Quicksilver), listed by VillainBehaviour.companions
  villains/<id>.gd       one file per villain with own mechanics (extends VillainBehaviour)
                         and the effect ops only it uses (VillainEffects.VILLAIN_RULES)
  passives.gd            every threat passive with its rule; content_check_test checks data and code
  state_codec.gd         the whole rule state as plain data (saves survive rule updates)
  choice_point.gd        rebuilds a waiting choice from the last idle table plus the moves since
  bot_planner.gd         the bot: tries every card, action and answer to the end of the turn
  bot_mind.gd            what it does next in a running match, thought out on a table of its own
  hero_effects.gd        HERO_RULES, availability checks, helpers for hero ops
  hero_shared_ops.gd     effect ops several heroes share; hero_spider_ops.gd those of the Spider-Heroes
  hero_replacement.gd    a hero leaves the match and a new one takes the place
  equipment.gd           the additional rule "Ausrüstung": equipment cards and their use; equipment_charge.gd
                         turns them face up again, each in its own way
  multiverse_locations.gd  the locations of Multiverse: start of a turn, covered symbols, drawn henchmen
  heroes/<id>.gd         one file per hero with own special abilities
  effect_library.gd      registry: effect ops (with on-play flag), hero guards (damage stages)
                         and hero turn hooks
  phoenix_villain.gd     shared rules of the five Phoenix Five villains (Train Hope, inherited
                         BAM!s); phoenix_campaign.gd keeps the progress between their matches
  *_effects.gd           villain, location and Gauntlet effect ops
  *_state.gd, *_card.gd  data models built from the JSON
  play_preview.gd        WIP: what playing a hand card would give (get_actions on a hypothetical turn)
  target_hints.gd        WIP: targets the remaining symbols reach after moving; symbols still usable
  danger_forecast.gd     WIP: heroes who would take damage soon, read from the effect data
  bam_hits.gd            WIP: heroes a BAM! is sure to hit, known when its cue arrives
  turn_undo.gd           WIP: undo inside the own turn, stopped by new information
  state_snapshot.gd      WIP: in-place copy and restore of the match state, for undo
  match_stats.gd         WIP: damage and K.O. per hero for the end-of-match summary
scripts/net/             online matches between friends, without a server of ours (see below)
  invite_code.gd         the code of a lobby: addresses, port and password in 20 signs or a few more
  net_link.gd            the wire (ENet, UDP): host, guests, messages in order, signs of life
  rendezvous.gd          how computers in different homes find each other; it uses the next four
  stun.gd                how a socket of this computer looks from outside, asked at public servers
  mailbox.gd             a public place (ntfy.sh) where both sides leave each other a note
  sealed.gd              these notes, which only somebody with the password of the lobby can read
  router_door.gd         asks the own router for an open port (UPnP) where nothing else helps
  online_messages.gd     what the computers say to each other, and the version they have to share
  lobby_room.gd          the four places of a lobby: who, which hero, ready, bot, away
  lobby_connection.gd    the lobby over the wire: who gets in, who comes back to which place
  online_session.gd      the match on top of it: seats, bots and the course; outlasts the scenes
  match_referee.gd       the host's table without a view, which makes every decision first
  online_profile.gd      what this computer remembers: name, last hero, last place
  second_window.gd       starts the game a second time beside this window, to try it out alone
scripts/view/            presentation: board, HUD, menus, animations
  hud.gd                 builds the HUD widgets, settings menus (extends hud_display.gd)
  hud_display.gd         HUD refresh: villain, missions, turn, actions, hand, hover (extends hud_state.gd)
  hud_state.gd           HUD signals, widget references and layout constants
  board_view.gd          3D scene and sync with the game (extends board_input.gd)
  board_input.gd         pointer and keyboard input: clicks, drags, pan, focus (extends board_controls.gd)
  board_controls.gd      camera, picking, hover previews, highlights
  hero_selection.gd      the menus before a match: stage, selection, main menu, gallery, previews, last team,
                         launch (extends hero_roster.gd)
  hero_roster.gd         the choices without a look: team in turn order, whose turn it is, opponent, rules,
                         lists with filters, favorites, hidden heroes; the phone remote uses it too
                         (extends selection_panels.gd)
  selection_panels.gd    what these share, and the location pool dialog of the online lobby
  selection/             the selection on the screen: selection_screen.gd (team left, whoever is looked at
                         right, glass at the foot that opens to a board), face_grid.gd (all faces of a band or a
                         board in one control), actor_board.gd (everybody at once, with filter_panel.gd and
                         roster_filter.gd), rules_board.gd with rule_tile.gd, places_board.gd, actor_look.gd
                         (name and symbols), symbol_rows.gd (sticker, number, cells), go_button.gd
  commander/             helpers and Battle Plans on the table; the choice of them is selection/helper_part.gd and
                         helper_choice.gd
  super_villain/         the secret page of the villain at the PC (villain_desk.gd), the same words for it and the
                         phone (villain_choice.gd), the cards of the heroes on the table (side_cards.gd); the page
                         before the match is selection/deal_part.gd with its choices in villain_deal.gd
  training/              training room window: hero, board, villain and general tabs, pickers,
                         hand editor, saved setups (training_room.gd builds it); Dev Tools page
                         and dev_stage.gd, which shows a test and clears the table after it
  stage/                 the 3D stage of the menus: menu_stage.gd, a night over the city with the opponent as a
                         giant behind the houses and the holo table with up to four figures; one named look
                         (LOOKS) per screen, places are parts of a 16:9 picture; stage_figure.gd (hero cut out of
                         his portrait, tilted to the viewer), stage_pictures.gd (portraits from a thread, a few
                         kept), stage_shade.gd (soft dark under writing) and the shaders. It rests while a
                         screen of its own fills the window (`covered`)
  menu/                  main menu (over the selection), its lines (menu_entry.gd), campaigns, Infinity
                         Gauntlet parts, menu-style confirm, menu_sky (one-pass menu background);
                         menu_flow.gd hands over between them
  phoenix/               Phoenix Five: campaign screen and the stacked villain dashboards
  stats/                 statistics screen from the main menu: overview, heroes, villain
                         album, chronicle, achievements (stats_screen.gd builds it)
  gallery/               the gallery on the stage of the menus: gallery_screen.gd (what is seen and what a
                         click does), gallery_frame.gd (name, rail, keys), picture_wall.gd (the curved wall with
                         the light that follows the pointer), wall_picture.gd (one picture and its image in the
                         table), wall_layout.gd (places for any number of faces or cards, none behind the figure),
                         wall_pages.gd (page to read, page of a comic), wall_art.gd (large pictures from a thread),
                         front_card.gd and card_talk.gd (a picture taken off the wall, and its text);
                         gallery_book.gd says what there is of an actor, page by page, out of the data
  settings/              tabbed settings window, its controls and the table preferences
  pause/                 in-game menu: continue, save, restart, settings, main menu
  end/                   end of match screen: result, match stats, XP, records, achievements;
                         WIP: comic_end.gd lays a victory or defeat out in the style of the turn
                         banner, end_impact.gd plays the black and white pictures of the villain
                         before it, drawn from his portrait (assets/figures/ink, data/villain_ink.json),
                         shattered_ring.gd breaks the picture of a beaten villain; the heroes' heads
                         are found with data/figure_heads.json
  tutorial/              tutorial coach: stages each step with training commands, frames the HUD
  rules/                 rule book: chapters and terms (data/rules.json), villain rules, search
  glossary.gd            explains the rule-book terms found in card, threat and location texts
  place_tokens.gd        what else lies at a location (bombs, Spider-Bots, letters …) and the markers on the
                         enemies there: one list for the windows and the phones; table_extras.gd puts them on
                         the table, with the own missions of a villain, the team card and Takeover
  villain_markers.gd     tokens a villain's rules put on tiles and pawns (VillainBehaviour.board_markers)
  replay/                replay viewer: plays a recorded match (GameState.spectator locks input)
  menu/online_lobby.gd   the online lobby; its parts are in online/: lobby_stage.gd (the holo table with
                         four places and the opponent), lobby_entrance.gd (open one or type in a code),
                         place_plate.gd (who sits there), actor_tray.gd with roster_tile.gd and
                         actor_about.gd (the list of heroes or opponents), lobby_plan.gd (opponent and
                         rules), lobby_button.gd, lobby_kit.gd (small parts in the glass look)
  online/                in a match: online_table.gd plays the decisions of the others on this table and
                         passes on one's own; online_note.gd shows whose turn it is and news about them
  ghost_hand.gd          a decision of somebody who does not sit here, shown and played like a click
                         (BotDriver, OnlineTable)
  board_playback.gd      queues presentation cues and runs them in order (extends playback_actions.gd)
  action_lanes.gd        WIP: plays results that run along with the game, side by side where they
                         share no figure or card; click_guard.gd tells a double click from two
  cards/                 WIP: a card as a sheet of paper in true perspective (card_paper.gd and
                         .gdshaderinc), its exchangeable shimmers (card_foil.gd, foil_*.gdshader),
                         the drawn card on its way from the deck (drawn_card.gd), the played
                         one on its way into the storyline (played_card.gd) and the villain's
                         card that is slammed onto its place (plan_slam.gd)
  playback_actions.gd    one animation per cue of a hero's actions: strikes, rescues, symbols on
                         threats, flights to the missions, the winning hit
  playback_events.gd     one animation per cue of the villain's turn: BAM!, moves, placements
  playback_stage.gd      playback state and building blocks: tweens, title cards, highlights
  puck.gd                figure: model, hop, fall and getting up, pose(), knock(), settle()
  pawn_hand.gd           the player's hand on a figure: spring, pointer, pendulum (Puck.hang())
  pawn_light.gd          light on the figure that can be taken
  figures/               WIP: holo_stand.gd, the projector foot with the frame and the figure cut out of its
                         portrait, and its shaders; its picture turns with a blow (table_strike.gd);
                         figure_cut.gd its flat and thick shapes (data/figure_edges.json);
                         villain_mist.gd around enemies; portrait_stand.gd is the flat stand
  threats/               WIP: the symbols on threat cards as pieces: outline, print and shadow
                         (symbol_shape.gd), where the fields are printed, how pieces lie on them
                         and which one is clicked (threat_fields.gd, data/threat_fields.json),
                         the flight with the stamp (symbol_drop.gd), the jump (card_twitch.gd)
  board_lens.gd          camera push and shake an animation adds to the player's own view
  focus_blur.gd          WIP: depth of field in the close view, a layer between the table and the HUD
  shock_wave.gd          wave of a heavy impact over the table (BAM!, the villain's landing)
  wip_settings.gd        WIP switches (saved); wip_menu.gd: gear submenu and options dialog
  glass/                 windows of frosted glass: glass_kit.gd (window, heading strips, lettering),
                         glyph.gd (small drawn signs on buttons), word_tabs.gd (words in a row to choose from),
                         location_glass.gd (the window of a place; location_inspector.gd is the older
                         one), float_tokens.gd (pieces of the table floating in a window), end_secrets.gd
                         (whose end-of-turn effect is still unknown), unlock_note.gd (tells it at the place).
                         threat_glass.gd (window of a threat; threat_preview.gd is the older one).
                         GLASS_HUD: bar_glass.gd (look of the StorylineBar, which keeps nodes and logic),
                         villain_glass.gd (window below the villain; faces in data/villain_faces.json),
                         dock_glass.gd (look of the ActionDock), end_glass.gd (end of turn, undo),
                         log_glass.gd (the log, with the pieces from token_prints.gd), glass_pane.gd and
                         glass_key.gd (plate and quiet button, both without a look at the table behind).
                         SOLID_DECKS: deck_piles.gd paints the stacks of the DeckTray from card_solid.gd
  choice/                WIP: questions answered with a click on the thing itself: choice_map.gd (which
                         answer is where, or which picture, in words), table_pick.gd (arrows, mouse),
                         choice_tray.gd (portraits and symbols above the hand), choice_stage.gd (the
                         question and the way to the rules), pick_arrow.gd with its shader
  bot/                   WIP: bot_switch.gd (who plays: the BOT buttons at the hero decks) and
                         bot_driver.gd (shows the bot's choice on the table, then plays it)
  discard_stage.gd ...   one view helper per WIP improvement (flight_layer, play_animator,
                         villain_countdown, end_turn_guard, end_turn_bubble, mission_celebration, hand_swoosh,
                         turn_indicator, bam_blow with bam_symbol and held_text, threat_tear,
                         final_blow, table_setup, overflow_callout, match_summary)
  studio_profile.gd      shared presentation values (duration, blur, strength ...), stored in
                         design/studio.tres; every ranged float is a live slider in MU Studio
scripts/main.gd          wires selection, match, HUD and board
tests/                   headless regression tests, replay digests, test bots, balance report
tools/                   run_tests.sh, check_code.py, menu preview generator, check_card_symbols.py,
                         make_figure_masks.py (outline and head of a new hero or villain) and
                         make_figure_stand.py (model and baked light of that stand, needs Blender's bpy),
                         make_villain_ink.py (inks a new villain for the impact pictures)
```

Large classes are layered by inheritance: each lower layer (`GameState`, `SelectionPanels`,
`HeroRoster`, `HudDisplay`, `BoardControls`, `PlaybackStage`, `PlaybackEvents`,
`PlaybackActions`) holds state and helpers and never calls the layer above it; the top
file builds the nodes and wires input. Keep view files under 600 lines by adding such a
layer or a helper script instead of growing one file; `tools/check_code.py` fails above
600 lines and lists files above 540.

The rule modules are static functions that receive the `GameController` as first
argument. The controller keeps short delegates with the original names, so its public
API and every Callable in the step queue stay stable.

## How a turn runs

All rule steps go through the controller's step queue (`_add_steps`, `process`). When a
step needs a decision, it calls `ask(...)`, which sets `pending` and pauses the queue
until `resolve_choice(index)`. Players act only through `get_actions()` and
`perform(action)`; actions are plain dictionaries, so an online match can send them
over the network. Randomness comes from one seeded RNG, so the same seed and the same
actions always give the same game, with animations or without.

Views never change rules. In paced play the controller emits `presentation` cues
(BAM!, drops, overflow, damage, missions) and waits; `BoardPlayback` animates them and
calls `resume_presentation()`.

## Online matches

One computer is the host; up to three friends join with its code (`InviteCode`), at home or over
the internet. There is no server of ours and no list of lobbies. `OnlineSession` lives below
`ReleaseSession`, so the lobby stays when the scene starts over.

- Every screen plays the whole match on a table of its own, from the same scenario and seed.
  Only decisions go over the wire: the entries of the journal, and `{"undo": true}`.
- A decision counts at once on the table where it is made (`GameState.decided`). It goes to the
  `MatchReferee` of the host, an ordinary `GameController` without a view. It refuses what is not
  allowed or not this player's, and passes the rest on to all in one order, the `course`.
- `OnlineTable` plays the course on this screen at the pace of its animations. A table that lags
  behind leaves out the pauses.
- `GameState.away_heroes` and `away_questions` say who decides at another screen; like
  `bot_heroes` they lock out everybody here (`locked()`) and are no part of the match. A question
  that names no hero between the turns is up to the host.
- After every decision the referee sends a mark of its table (log, dice, open question). A table
  with another mark is set up anew from the journal, twice at most. So nothing in the rules may
  depend on time, on the view or on a setting: `tests/online_rules_test.gd` plays every villain
  on a silent and on an animated table and compares both after every decision.
- An action made by a click has more in it than `get_actions()` offers (`action.slot = 2`), and
  such a key is a `StringName`, not a `String`, also after the wire. Whoever checks what comes
  over it has to accept both. `tests/online_match_test.gd` therefore plays with the mouse.
- Before a match everybody has a place in the `LobbyRoom` and takes a hero there; the host may
  give free places to bots. Without a hero nobody can start.

### Leaving and coming back

- Whoever leaves a match or loses the line keeps the place (`away`), and the bot at the host's
  table plays the hero. A dead line is picked up again by itself (`LobbyConnection.lost`): 40
  seconds long in the lobby, three minutes in a match. Meanwhile the own table is locked.
- The same code leads back in the middle of a match: to the old place with the pass that came
  with it (`OnlineProfile`) or with the same name, otherwise to a place whose player is gone or to
  that of a bot. Whoever finds no hero free watches. The table is set up from the journal; from
  the start of the open turn on it has to be able to take back what others did
  (`TurnUndo.open_turn`), and in the villain's turn his plan lies there already
  (`BoardPlayback.join_turn`). The menu of the match has the code to copy.
- `NetLink` tells hanging up from a line that went dead. Everybody says "here" once a second;
  six seconds without a word count as silence, and at the host the bars at the name are gone.
- If the host leaves the match, it ends for everybody and the lobby stays. If the host is gone,
  every guest can go on alone.
- Not there yet: saving an online match.

### Over the internet

A router lets in only answers to what somebody inside has sent, and outside its computers have
another address. So both sides find out how they look from there, tell each other, and then send at
the same time: each router takes the packets of the other side for answers. From then on the line
goes straight from one computer to the other (`Rendezvous`, `NetLink.meet`).

1. As long as a lobby is open, its host listens at a mailbox (`Mailbox`: ntfy.sh). The name of the
   place comes from the password of the code.
2. A guest knocks at the addresses in the code first (`LobbyConnection.NEXT_DOOR`). If nobody
   answers there at once, it asks public servers how a fresh socket looks from outside (`Stun`:
   Cloudflare and Google, sipgate if both are silent) and leaves the answer at the mailbox.
3. The host asks the same for a socket of its own, made for this guest, and answers.
4. Both open an ENet wire at the port of that socket, greet all ways of the other side and knock at
   the best: inside the same home (a firewall there may have kept the first knocking out), at an
   open door, over IPv6 or IPv4. A second try takes another way (`Rendezvous.in_order`), first of
   all one through a program like Tailscale if both have it.

- What goes to the mailbox is `Sealed` with the password of the code. Whoever runs the mailbox
  sees the name of the place, the size of the notes and the internet address of who leaves them;
  the servers of `Stun` see that address too. Names, heroes and moves never go there. Nothing of
  this happens before somebody opens a lobby or joins one.
- Some routers use another port for every partner (`Stun.fickle`). The other side still gets
  through if it has an easy router and opens a door in it (`RouterDoor`, UPnP), or if both have
  IPv6. If neither helps, the guest reads `LobbyConnection.BLOCKED`: somebody else should open the
  lobby. There is no detour through a server.
- Beside its code the host reads how far it reaches (`Rendezvous.outlook`), and a guest reads how
  far it is on its way (`LobbyConnection.progress`). The log file of the game says more in the
  lines that begin with `Online`, without addresses: what is seen from outside, the ways of every
  try, and when a line stands.
- Tests and other scripted runs never go out (`Mailbox.ear` is empty, `RouterDoor.allowed` is
  false), and neither does a second window. `tests/online_internet_test.gd` brings its own mailbox
  and its own servers.

Measured on 2026-12-25 on one Linux machine: three homes as network namespaces with nftables as
routers, coturn and an ntfy server of its own, without any delay between them. In the real internet
the distances come on top.

| Host and guest | In the lobby after |
| --- | --- |
| ordinary routers | 0.8 to 0.9 s |
| the same home, both firewalls let in only answers | 0.9 s |
| one difficult router, a door at the other side | 1.9 s |
| one difficult router, a door only there | 17.6 s (second try) |
| two difficult routers with IPv6 (emulated machine, the meeting alone) | 0.5 s after the guest asked |
| one difficult router, no door, but a tunnel like that of Tailscale | 16.5 s (second try) |
| one difficult and one ordinary router, no door | not at all, message after 23 s |
| a router that lets no UDP out | not at all, message after 24 s |

Not measured: real routers, the real services, and Windows.

## Phones as controllers

Up to four phones play while the PC is their TV ([tv-modus.md](tv-modus.md) for players). One opt-in
listener in the home network serves everything on one port; nothing is ever sent elsewhere.

```
web/tv/                  the page on the phone: plain modules, no library, German words only
  app.js                 which page is in sight; pairing, pauses and everything without a match
  line.js, touch.js      the way to the game; fingers (tap, hold, pull, two at once)
  screen.js, kit.js      size, full screen, vibration; glass panes, lettering, icons
  match.js               a match: it alone knows which gesture does what
  table.js, keys.js, near.js, hand.js, ask.js, scheme.js   its parts: ring, thumb keys, targets, cards, answers, the
                         secret cards of a villain led by a player
  choose.js, stage.js, figure.js, sheets.js     selection; the stage; cut-out figures; pages of glass
scripts/tv/
  tv_controller.gd       listens, asks once a frame, owns the window with the code (tv_panel.gd)
  local_server.gd        page, pictures and pairing over HTTP; turns `/line` into a WebSocket
  live_line.gd           that WebSocket (RFC 6455), as Godot's own cannot take over a connection
  phones.gd, seats.gd    who is let in and still there; who plays which hero, who stands in
  controller_view.gd     what every phone sees and may do; the only door into the game
  menu_page.gd, match_page.gd, table_page.gd, question_page.gd, scheme_page.gd   the state of a page as plain data
  media.gd               pictures, cut and packed in threads; only named ones are ever sent
  couch.gd, couch_stage.gd, target_box.gd   the TV follows the thumbs: card, frame, camera, reactions
```

- **Offers by name.** With every state a phone gets names for what it may do (`offer`), and it only
  sends such a name back. The name of an action carries the turn, that of an answer the number of
  the question, so a late tap never means something else. Rules, costs, cards and targets are never
  read from what a phone says; all other messages (look, aim, lift, camera) only change the picture.
- A state goes out when something has changed (`invalidate()`, at most once a frame) and only if it
  differs from the last one on this line. What all phones see alike is built once.
- **One player or several.** `Seats` decides: a single phone plays every hero; with more, everybody
  plays his own and the bot the rest. A phone that is away for more than `PATIENCE_MS` is
  represented by another one until it is back.
- An option of `GameController.ask()` that is a hero card names it as `card`; then the phone shows
  the card instead of a key with words (`tests/tv_pages_test.gd` checks every question).
- **Couch mode** (`Hud.set_couch`): hand and keys make room, the table takes the whole height. The
  mouse at the PC brings everything back for `Couch.MOUSE_MS`. The frame around a target and the
  leaning camera (`BoardView.guest_lens`) never touch rules or the player's own camera.
- What the TV keeps to itself (`EndSecrets`, face-down cards) is not in any state either.
- Pictures under `assets/gui/phone` are the game's own stage, rendered without anybody on it.

## Where new content goes

Step by step (German): [adding_content.md](adding_content.md).

| Content | Data | Code (only when needed) |
| --- | --- | --- |
| Hero | `data/heroes/<id>.json` (deck, specials as effect ops, `portrait_frame`) | a new op only this hero has: `scripts/core/heroes/<id>.gd` with `register_into`, listed in `HeroEffects.HERO_RULES` |
| Villain | `data/villains/<id>.json` (health, BAM!, overflow, limits, switches, master plan, threats) | a mechanic only this villain has: `scripts/core/villains/<id>.gd` overriding `VillainBehaviour` hooks; ops only it uses: `static func register_into` there, listed in `VillainEffects.VILLAIN_RULES` |
| Location | `data/locations/*.json` (slots, start tokens, end-of-turn effect) | a new op in `location_effects.gd` or `expansion_location_effects.gd` |
| Map (3D board) | `data/maps/<id>.json` (scene, sky, panorama, traffic, music) | the scene under `maps/<id>/` |
| Art | `assets/...` (raw uploads stay in `uploads/`, which Godot ignores; editable HUD design sources in `design/hud/`, also ignored) | none |

Engine and view code never compare with a hero or villain id. If a new villain needs a
moment the hooks do not cover, add a hook with a neutral default to
`villain_behaviour.gd` and call it from the engine.

## WIP improvements

Experimental improvements of the game feel are switched one by one in `WipSettings`
(on by default except the ones in `OPT_IN`, saved in `user://wip_settings.cfg`); switched
off, the old code path runs. A retired key is ignored in saved files and never reused.
Their durations and strengths belong in `studio_profile.gd`, not in the view helpers.
They never change rules, log texts or cues, so the replay test stays as it is.
The settings window has two pages for them: `WipSettings.FEEL` (how cards, figures and
actions feel, "WIP-Einstellungen") and `WipSettings.FEATURES` (hints and play aids).
`CardPaper` is the one sheet for hand cards, cards in flight, printed cards in windows and
(as plain drawing) the decks. A shimmer is a small shader that defines `foil()` and includes
`card_paper.gdshaderinc`; `CardFoil.KINDS` lists them and `CardFoil.chosen()` picks one, the
place where unlocked shimmers will come in. Hand cards keep their input place while only
their paper moves, so animations never swallow a click.
Placeholder sounds are computed by `tools/make_sounds.py` into `assets/audio`; a recording
under the same name replaces them.
Their rule-side questions are read-only modules in `scripts/core` (preview, target hints,
danger forecast, unused symbols, rewards); undo is the one exception that writes state:
`GameController.perform()` takes a `StateSnapshot` only when the view set `undo_enabled`,
and undo is never an action of `get_actions()`, so bots and replays are unaffected.
Scripted runs (tests, screenshot tool) use the defaults and never touch the saved file.
The phones (`scripts/tv`, below) follow the same switches. With `HERO_SWAP` off, a new
hero's turn banner waits for a hand-over click at the PC, but not while phones play
(`ControllerView.remote`), because then nobody hands over the mouse.
A moving hand or figure is presentation only: during the hero swap the new cards lie at
their places for input from the start (`offset_transform_visual_only`), and a press ends
the movement before the click is delivered.
With `ACTION_FLOW` on, the results of a hero's own actions (`ActionFlow.KINDS`) do not stop the
rules: the cue comes with `GameState.waiting` off, `ActionLanes` plays it and the next action
is possible at once. A lane claims the figures and cards it moves; lanes without a common
piece run side by side, the others one after the other in the order of the actions, and what
something waits for runs faster (`fluss_tempo`), never cut off. `BoardView.sync()` still draws
the resolved state; `BoardPlayback.rewind_all()` puts back what no lane has shown yet, and a
lane notes what it has shown (`landed`, `lifted`, `gone`). A removed token stays as a glowing
copy until it is hit, and its row closes up only then, so a click always reaches what is
seen; a click on the gap does nothing. Figures go to a new place through `BoardView.seat()`,
which lets a busy one follow later. A decision, the end of the turn, the villain, damage to a
hero and the end of the match wait for everything that still runs (`ActionFlow.barrier()`).
`GameState.interrupted` ends all lanes at once before the table jumps (undo, training, a
replaced location). Only the view sets `GameState.flowing`, so bots, replays and saves see
the blocking cues as before.
Every animation ends exactly at rest, also when `skip_step()` seeks to its end in one step:
`Puck.settle()` puts a figure at its place, `BoardLens.clear()` returns the camera. Slow
motion is the tempo of one animation's own clock, never `Engine.time_scale`.
The BAM! blow throws the heroes back before the rules deal the damage one by one:
`BamHits.sure()` names those who cannot avoid it, from the printed effects or, where the
damage is code, from the hook `VillainBehaviour.bam_targets()`. A hero who may still choose
or be protected moves only with the damage cue.
`TABLE_LIGHT` gives the holo table (`HoloTable.refresh_light()`) bloom, haze, a moving gloss
and soft card shadows (`BoardMesh.shade()`); the maps never get them. The environment keeps the
linear tone mapper, because any other would shift the printed card colours. Only the lines of
the table are brighter than 1.0 and glow, and `playmat.gdshader` rolls them off to white itself.
`TABLE_LIFE` lets the holo table answer: `HoloTable.pulse()` runs a wave from a BAM!, a beat of
the sector for a heroic act or rescue (`PlaybackActions._beat()`) and a light round a location that
has just been secured; a new turn's colour spreads from the figure (`BoardView.light_turn()`),
and before the set-up the projection starts up (`set_boot()`). Nothing waits for these except
the first falling piece.
A turn banner (`TurnBanner`) is painted by `scripts/view/turn/`: `turn_art.gd` places portrait,
name and the textures `turn_flames.webp` and `turn_impulses.png`, `turn_impulse.gd` counts its
exposures and `turn_strike.gd` holds the blow it arrives with. `TurnBanner.struck` lets the table
shake and answer (`BoardView.strike()`); strengths are in the group "Zugbanner".
With `TURN_BEAT` everything painted on it changes on one common beat of four exposures from the blow
to the flight out (`turn_impulse.gd`, `shown`); a new moving part has to read `shown`, not the time.
`ACTION_BUTTONS` gives the buttons of the `ActionDock` their feel: `action_feel.gd` moves only their
picture (visual `offset_transform`) and keeps the movement per symbol, because the dock rebuilds
its buttons after every action. `ActionDock.aimed` names what the button or target below the
pointer could do, and `aim_marks.gd` lights that up on the table. Strengths: group "Aktionsknöpfe".
`tap_feel.gd` gives single HUD buttons (Zug beenden, Rückgängig, Protokoll) the same feel, and
`preview_feel.gd` changes the symbols of the hand preview over from card to card.

`HOLO_HIT` shows blows and rescues in light (`scripts/view/holo/`): `holo_hit.gd` is one blow (cut,
ring below the figures, damage beside them), `light_trail.gd` the light behind a flying marker, and
`holo_moves.gd` joins both to the playback. `symbol_throw.gd` lets the symbol that paid
for a blow fly from its button (`ActionDock.paid()`) to the enemy. Switched off, `ComicImpact` and `MissionEffects` draw
them in ink and smoke as before. Strengths: group "Treffer und Rettung". A shader here must never
raise a number below 0 to a power: the result is no number, and the bloom turns it into a white ball.
`CRISIS_STAGE` shows the choice of who takes a crisis token as an event (`crisis_stage.gd`): the rules
name the number of tokens in the context of the choice (`{"crisis": n}`), and any choice of a hero with
it gets the dark stage instead of the window. The answer reaches the rules at once; the token that flies
to the hero is only a picture.
`TABLE_PICK` lets the player answer on the table instead of in a list (`scripts/view/choice/`). The
rule: what lies on the table is clicked there, everything else appears as a picture above the hand.
`ChoiceSpots` (core) reads the place of an answer from its value: a location, a thug, a rider, the
villain. Where the value does not tell, the rule file adds `location` or `target` to the option. In the
context of the question it may say what the answer does: `ChoiceSpots.harm("2 Schaden")`, `help(...)`,
`attacks(n)` or a `deed` of its own (red, ice blue; gold for a move is the default). No rule reads any
of this, and the replay digests do not cover it. A question whose answers have no place, more than three
of them beside those that have one, or two answers on one spot is asked in the window as before.
`TablePick` seats one arrow per answer every frame, spreads those that would cover each other and takes
every click on the table while it is open (`BoardControls.picks`). Sizes and beat: group "Auswahl auf
dem Tisch". `tests/choice_spots_test.gd` checks the places in random games against every villain,
`tests/table_pick_test.gd` clicks on them.
`HERO_PICK` and `SYMBOL_PICK` ask with pictures above the hand (`ChoiceTray`): which hero (`kind`
"hero") with portraits, whose figures on the table are the same answers, and which symbol or token with
its own art. `ChoiceSpots.picture()` reads the picture from the value; where the value does not tell, the
option names one of `ChoiceSpots.PICTURES` as `picture`, with the `hero_id` of the deck for a card. An
answer that chooses nothing ("Fertig": an empty value, null or -1) is a button beside the question. One
other answer without a picture, and the whole question goes back to the window. `ChoiceSpots.move()`
says that the chosen hero moves. `HandView.set_low()` makes room for the pictures.
`tests/choice_tray_test.gd` clicks on them.
`END_BUBBLE` shows the symbols that are left right above the button that ends the turn
(`end_turn_bubble.gd`), as a row of its own in the column of these buttons. The button stays below the
pointer and its next click ends the turn; a click elsewhere or any action takes the bubble away. Switched
off, `EndTurnGuard` asks in a window. `tests/end_bubble_test.gd` clicks through it.
The Dev Tools of the training room show any choice window and event at once. `Rehearsal` (core) names
the kinds, prepares the table, asks the real question or lets the real rule happen, and puts the whole
match back with a `StateSnapshot`: nothing gets into the journal, the log or the undo stack. `DevStage`
(view) runs it at the table, waits until everything has come to rest and opens the page again; the
launcher button and T end a test early. A new window or event needs an entry in `Rehearsal.CHOICES` or
`EVENTS`, its case in `_prepare`/`_play` and a caption in `training_dev_page.gd`; `tests/rehearsal_test.gd`
then checks it against every villain and `tests/dev_stage_test.gd` at the table.
`BOT_PLAYER` lets a bot play all heroes or some of them, on and off at any moment. `GameState.bot_heroes`
says whom it plays and `bot_decides()` whether the next decision is its own; like `spectator` it locks
out everybody else (`locked()`), and only what runs in `GameController.unlocked()` gets through. No save,
snapshot or journal knows about it, so a match played by the bot is an ordinary match. `BotMind` thinks
on another thread, in a match of its own rebuilt from seed, scenario and journal; the rules must
therefore stay free of static state. `BotDriver` waits until the table has come to rest, points at the
choice (`point()`/`present()` of the view that asks) and then goes the way of a click. A new window for
questions needs such a `point()` and a guard with `game.refuses()` where it takes the answer.
`GameState.bot_moves` counts what the bot decided while it played every hero: more than half of the
match, and `MatchHistory` does not record it. Pauses: group "Bot". `tests/bot_mind_test.gd` checks the
ideas, `tests/bot_play_test.gd` the table.
`READABLE_LOG` rewrites the log for players (`scripts/view/log/`): `match_log.gd` turns the lines of the
rules into turns with short sentences, `log_view.gd` shows them, newest turn on top, and builds only
what changed. The lines of the rules stay as they are; a new wording there needs a pattern in
`match_log.gd`, otherwise the line is shown cleaned up.

A new match lays out its table in sight (`TableSetup`, started by `main.gd`). The rules have
dealt it already and wait with their first cue; the set-up only lifts the finished pieces off
their places and brings them back exactly there. Turn banner (`TurnBanner.parked`) and
playback (`busy()`) go on when all of it lies and no menu covers the table. Every change of
the match (`main._refresh()`) ends it at once. Scripted runs begin with the finished table
unless they set `main.animate_setup`.
`tests/wip_rules_test.gd` covers the rule side; `tests/wip_features_test.gd` (points 0-6),
`tests/wip_flow_test.gd` (points 7-12, 18 and 19, partly with the real playback),
`tests/impact_flow_test.gd` (points 13-17) and `tests/table_setup_test.gd` (point 20), both
run through and skipped, check each improvement on and off in the scene, on the helpers of
`tests/wip_scene.gd`. `tests/action_flow_test.gd` covers the actions without waiting: nothing is
hit or paid twice, and the table ends exactly as the rules say. `tests/bam_hits_test.gd` compares the BAM! forecast with the damage
that follows, for every villain. The bundled typeface has some broken pair distances ("Wä",
"aß"); `TableStyle` switches them off in the font file itself, so every font made from it is even.
It also draws ten signs (`TableStyle.BOXES`, among them × and ½) as an empty box; `TableStyle` hides
them from the loaded font, so they come from the fallback.
`MODEL_PAWNS` puts the few 3D models on the table instead of the stand-ups all others have.

## Checks

| Check | What it guards |
| --- | --- |
| `python3 tools/check_code.py` | typed function signatures, every test registered, no character special cases, no single-character op in a shared file |
| `tests/replay_test.gd` | 2,949 seeded bot games (all villains, paced and unpaced, Gauntlet; later sets in `RELEASES` order last) must match `tests/replay_expected.txt` exactly |
| `tools/run_tests.sh` | all test scripts plus Red Skull and Taskmaster simulations |
| `tests/state_codec_test.gd` | a saved full state (StateCodec) restores to a table that plays on identically, for every villain, solo and Gauntlet |
| `tests/restart_test.gd` | restart and return to the menu during the villain's animation: no script error, the new match starts |
| `tests/repeat_match_test.gd` | three matches in a row in the real scene: object, resource and node counts do not grow |
| `tests/planner_bot_test.gd` | the planning bot leaves the table untouched by its look-ahead and beats the simple bot on a fixed sample |
| `tests/bot_mind_test.gd` | the bot's decision for a running match: always allowed, in every mode, and the live match stays as it is |
| `tests/online_rules_test.gd` | the invite code, matches against every villain over a real connection, a table that went wrong |
| `tests/online_lobby_test.gd` | who gets into a lobby, heroes and bots, leaving and coming back during a match, watching, dead lines |
| `tests/online_internet_test.gd` | the way over the internet with a mailbox and address servers of its own: sealed notes, a guest from another home, a match, a dead line and the way back, what a guest reads when it does not work |
| `tests/online_lobby_view_test.gd` | the lobby on the screen: entrance, list, two who want the same hero, bots, opponent, rules, the large button |
| `tests/online_table_test.gd` | the table of the host in a match with a friend: set up anew in the villain's turn, news and menu when the friend leaves and comes back |
| `tests/online_match_test.gd` | two real games: lobby, a whole match with mouse and playback, a dead line, restart, back to the lobby, the second window |
| `tests/menu_stage_test.gd` | the stage of the menus: its looks, figures, the opponent in the sky, the main menu on it with and without a saved match |
| `tests/selection_test.gd` | the selection with the mouse in the real scene: places and turns, the board, filters, opponent, rules, places, keys, the match that starts |
| `tests/gallery_test.gd` | the gallery: every number of pictures has room, every page of every hero and opponent shows something, the wall, a card in front and all ways back with the mouse |
| `tests/balance_report.gd` | not a test: win rates of both bots per villain and mode, recorded in `docs/balance.md` |
| `tests/content_check_test.gd` | every data file: ids, card counts, symbols, art, ops, health, slots, maps, rule files listed |
| `tests/hero_specials_test.gd` | every hero special against the text printed on its card |
| `python3 tools/check_card_symbols.py` | the action symbols on every hero card scan against the data (needs Pillow, run by hand) |
| Windows CI workflow | all of the above, then the Windows export |

A refactoring keeps the replay test green without re-recording. An intended change of
rules, log texts or cues re-records it (`-- --record`) and says so in the commit.
Visual changes are not covered by these checks; look at the game for them.
