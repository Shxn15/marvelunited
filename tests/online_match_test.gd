extends SceneTree
## An online match between two real games: this process is the host, a second one is started as its
## guest with the same script. Both go through the lobby, choose their heroes there and take a bot
## along. They play a match on their real tables with the real playback and the mouse, take actions
## back, cannot act for each other, repair a table that went wrong, lose the line and find back,
## start again and end in the lobby. The button "ZWEITES FENSTER" starts a game that comes in by
## itself and leaves with the lobby.
## godot --headless --path . --script res://tests/online_match_test.gd

const Bot := preload("res://tests/bot.gd")
const TEAM := ["iron_man", "black_widow", "captain_america"]

var session: OnlineSession
var guest := false
var dice := RandomNumberGenerator.new()
var decided := 0
var taken_back := 0
var clicked := 0
## News from the session.
var told: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1600, 900)
	WipSettings.use_defaults()
	NetLink.patience = Vector2i(5000, 9000)
	Engine.time_scale = 20.0
	guest = SecondWindow.is_this()
	dice.seed = 11 if guest else 7
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(5)
	session = _main()._online
	session.told.connect(func(text: String) -> void: told.append(text))
	if guest:
		await _as_guest()
	else:
		await _as_host()


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _until(done: Callable, what: String, seconds := 20.0) -> void:
	var stop := Time.get_ticks_msec() + int(seconds * 1000)
	while not done.call():
		assert(Time.get_ticks_msec() < stop, "%s waited in vain: %s" % ["guest" if guest else "host", what])
		await process_frame


func _main() -> Node:
	return current_scene


func _table() -> OnlineTable:
	return _main().get_node_or_null("OnlineTable") as OnlineTable if _main() != null else null


func _lobby() -> Control:
	return _main()._selection.get_node_or_null("MainMenu/OnlineLobby") if _main() != null and _main()._selection != null else null


# ---------------------------------------------------------------- both

## Plays on until `done`: every decision of this side as soon as the table lets it happen, by the
## ways of the HUD. The other side's turn is only looked at.
func _play(done: Callable, what: String, seconds := 100.0) -> void:
	var stop := Time.get_ticks_msec() + int(seconds * 1000)
	var locked_seen := false
	while not done.call():
		assert(Time.get_ticks_msec() < stop, "%s: %s does not end, at decision %d" % ["guest" if guest else "host", what, session.course.size()])
		await process_frame
		var table := _table()
		if table == null or table._wrong or table._leaving or not session.in_match():
			continue
		var g: GameController = table._game
		var hud: Hud = table._hud
		if g.waiting:
			_main().playback.skip_step()
		if hud.banner.visible:
			hud.banner.finish()
		if not table._asked() or hud.laying_out or is_instance_valid(_main().playback.opening):
			continue
		if g.locked():
			if not locked_seen and not g.bot_decides() and not session.stalled() and table.at_rest() and g.phase == GameController.Phase.HERO_ACTIONS and g.pending.is_empty():
				var seen := table._played
				await _frames(2)
				if is_instance_valid(table) and table._played == seen and session.course.size() == seen:
					locked_seen = true
					_check_locked(table)
			continue
		if table._played < session.course.size() or not table.at_rest():
			continue
		_decide(table)


func _decide(table: OnlineTable) -> void:
	var g: GameController = table._game
	var hud: Hud = table._hud
	var known := g.journal.size()
	if not g.pending.is_empty():
		hud.choose_option(dice.randi_range(0, g.pending.options.size() - 1))
	elif TurnUndo.can_undo(g) and dice.randf() < 0.15:
		hud.undo_last()
		assert(g.journal.size() < known)
		taken_back += 1
	else:
		var action := Bot.choose(g, g.get_actions(), dice)
		if action.kind == "play":
			hud._play_index(action.index)
		elif _by_mouse(table, action):
			clicked += 1
		else:
			g.perform(action)
		assert(g.journal.size() == known + 1)
	decided += 1


## A click writes more into an action than get_actions() offers: the token, the field, the wild
## symbol. False if the mouse finds nothing to click for this one.
func _by_mouse(table: OnlineTable, action: Dictionary) -> bool:
	var g: GameController = table._game
	var dock: ActionDock = table._hud.dock
	var board: BoardView = _main().board
	var known := g.journal.size()
	var here := g.active_hero().location
	if action.kind in ["attack_thug", "rescue"] and dice.randf() < 0.6:
		var tile: LocationView = board.location_views[here]
		var wanted := Sym.THUG if action.kind == "attack_thug" else Sym.CIVILIAN
		for slot in g.locations[here].tokens.size():
			if g.journal.size() == known and g.locations[here].matches(slot, wanted):
				_click(board.camera.unproject_position(tile.token_place(slot)))
	elif action.kind == "move":
		board.select_move(true, g.remaining(Sym.MOVE) == 0)
		_click(board.camera.unproject_position(board.location_position(action.to)))
	elif dock._buttons.has(ActionArt.action_symbol(action)):
		_click(dock._buttons[ActionArt.action_symbol(action)].get_global_rect().get_center())
		if dock._flyout.visible:
			_click(dock._choices.get_child(0).get_global_rect().get_center())
	if g.journal.size() == known:
		dock.clear_choices()
		board._cancel()
	return g.journal.size() > known


func _click(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)
	for held: bool in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = held
		button.position = at
		root.push_input(button, true)


## While the other side acts: its name is on show, there is nothing to click, and no way around.
func _check_locked(table: OnlineTable) -> void:
	var g: GameController = table._game
	var hud: Hud = table._hud
	var who := g.away_player().to_upper()
	assert(who == "FENSTER 2" if not guest else who in ["ANNA", "BOT"])
	assert(hud.dock._state.text == who + " SPIELT", hud.dock._state.text)
	assert(table.note._turn.visible and table.note._turn.text == who + " IST DRAN", table.note._turn.text)
	assert(hud._end_actions.get_child_count() == 0 and not hud.bot_switch.visible)
	var before := MatchReferee.mark(g)
	for action: Dictionary in g.get_actions():
		g.perform(action)
	hud.undo_last()
	assert(MatchReferee.mark(g) == before and table._ahead.is_empty())


func _seats_are(table: OnlineTable) -> void:
	assert(session.seats == {0: 1, 1: 2, 2: 1} and session.bots == [2])
	assert(table._game.scenario.heroes == TEAM and table._game.scenario.villain == "loki")
	assert(table._game.away_heroes == ({0: "Anna", 2: "Bot"} if guest else {1: "Fenster 2"}) and table._game.bot_heroes == ([] if guest else [2]))
	assert(table._game.away_questions == ("Anna" if guest else "") and table._game.undo_enabled)
	# Also a table that was set up in the middle of a turn can take it back.
	var journal: Array = table._game.journal
	var done := journal.slice(TurnUndo.open_turn(journal)).filter(func(entry: Dictionary) -> bool: return entry.has("action"))
	assert(table._game.undo_stack.size() == done.size(), "%d of %d can be taken back" % [table._game.undo_stack.size(), done.size()])


## To the last blow, the same on both sides. The host does not wait for the guest with the next match.
func _whole_match() -> void:
	await _until(func() -> bool: return _table() != null and _table()._game.heroes.size() == 3, "the table")
	_seats_are(_table())
	var table := _table()
	var g: GameController = table._game
	await _play(func() -> bool: return g.game_over and (table._leaving or (not g.waiting and table._ahead.is_empty() and table._played == table._course.size())), "the match")
	assert(session._repairs == 0 and MatchReferee.mark(g) == table._course.back().mark)
	print("%s: %d Entscheidungen von %d, %d mit der Maus, %d zurückgenommen, %s" % ["Gast" if guest else "Gastgeber", decided, table._course.size(), clicked, taken_back, "Sieg" if g.won else "Niederlage"])
	assert(decided > 10 and clicked > 5)
	if not guest:
		assert(MatchHistory.load_history().filter(func(row: Dictionary) -> bool: return row.id == MatchHistory.match_id(g)).size() == 1)
		await _until(func() -> bool: return _main().hud._overlay.visible and _main().hud._overlay.next_button != null, "the end screen")


# ---------------------------------------------------------------- host

func _as_host() -> void:
	var menu: Control = _main()._selection.get_node("MainMenu")
	menu.open_online()
	var lobby := _lobby()
	await _check_second_window(lobby)
	lobby.entrance.player_name.text = "Anna"
	lobby.entrance.create.pressed.emit()
	assert(session.role == OnlineSession.Role.HOST and not InviteCode.read(session.code).is_empty())
	await _frames(2)
	assert(lobby.tray.visible and not session.room.of(1).ready)
	_choose(lobby, TEAM[0])
	assert(not lobby.tray.visible and lobby.go.text == "WARTE AUF FREUNDE" and lobby.go.disabled)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/online_match_test.gd", "--", SecondWindow.CODE + session.code])
	await _until(func() -> bool: return session.room.people().size() == 2, "the guest")
	assert(session.room.of(2).name == SecondWindow.title() and lobby.go.disabled)
	# A bot with a hero of one's choice, and another opponent.
	(lobby.plates[2].get_node("Bot") as Button).pressed.emit()
	await _frames(2)
	(lobby.plates[2].get_node("Change") as Button).pressed.emit()
	_choose(lobby, TEAM[2])
	(lobby.plan.get_node("ChangeFoe") as Button).pressed.emit()
	_choose(lobby, "loki")
	await _until(func() -> bool: return session.room.team() == TEAM and not lobby.go.disabled, "the hero of the guest")
	assert(lobby.go.text == "PARTIE STARTEN" and lobby.stage._foe == "loki")
	await _wait_for_sign("the guest to look at its lobby")
	lobby.go.pressed.emit()
	await _whole_match()
	# Again, from the end screen. The guest's next match comes by itself.
	var number := session._number
	_main().hud._overlay.next_button.pressed.emit()
	await _until(func() -> bool: return session._number == number + 1 and _table() != null and _table()._played == 0, "the next match")
	await _play(func() -> bool: return "Fenster 2 ist wieder da." in told and session.course.size() >= 12 and _table()._played >= 12, "the second match")
	await _check_pause(["Weiterspielen", "Codekopieren", "Neustarten", "Einstellungen", "Regelbuch", "TvModus", "Hauptmenue"])
	assert(not _main()._save_game().ok)
	# The host leaves the match; the lobby stays, and with it the guest.
	_main().hud.menu_requested.emit()
	await _until(func() -> bool: return _lobby() != null, "the lobby")
	assert(not session.in_match() and session.room.people().size() == 2 and session.room.team() == TEAM and not _lobby().tray.visible)
	await _wait_for_sign("the guest in the lobby")
	# With a friend inside it asks first.
	(_lobby()._keys.get_node("Back") as Button).pressed.emit()
	assert(session.role == OnlineSession.Role.HOST and _lobby().has_node("MenuConfirm"))
	session.leave()
	assert(session.role == OnlineSession.Role.NONE and _lobby().entrance.visible)
	await _until(func() -> bool: return not OS.is_process_running(pid), "the guest to close")
	assert(OS.get_process_exit_code(pid) == 0)
	Engine.time_scale = 1.0
	print("ONLINE_MATCH_OK")
	quit(0)


## From the open list, as with the mouse.
func _choose(lobby: Control, id: String) -> void:
	assert(lobby.tray.visible)
	lobby.tray._choose(id)
	assert(lobby.tray.current == id and not lobby.tray.about.button.disabled)
	lobby.tray.about.button.pressed.emit()


## A file by which the guest tells the host that it has seen enough of the lobby.
func _sign() -> String:
	return "user://online_match_test_%s.txt" % (SecondWindow.code() if guest else session.code)


func _give_sign() -> void:
	FileAccess.open(_sign(), FileAccess.WRITE).store_string("da")


func _wait_for_sign(what: String) -> void:
	await _until(func() -> bool: return FileAccess.file_exists(_sign()), what)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_sign()))


func _check_second_window(lobby: Control) -> void:
	lobby.open_lobby()
	(lobby._keys.get_node("SecondWindow") as Button).pressed.emit()
	await _until(func() -> bool: return session.room.people().size() == 2, "the second window")
	assert(session.room.of(2).name == SecondWindow.title() and SecondWindow.started.size() == 1)
	# Even at the very moment in which the other one comes in.
	session.leave()
	await _until(func() -> bool: return not OS.is_process_running(SecondWindow.started[0]), "the second window to close")


func _check_pause(entries: Array) -> void:
	_main().hud.open_pause()
	var menu: Control = _main().hud.pause_menu
	var found: Array = menu._entries.filter(func(node: Control) -> bool: return node is Button).map(func(node: Control) -> String: return str(node.name))
	assert(found == entries, str(found))
	await _frames(2)
	# The host may have ended the match by now, and with it the menu.
	if is_instance_valid(menu):
		menu.close()


# ---------------------------------------------------------------- guest

func _as_guest() -> void:
	# main.gd has knocked with the code of the command line and opened the lobby.
	await _until(func() -> bool: return session.seated() and session.room.places.size() >= 2 and _lobby() != null and _lobby().tray.visible, "the seat")
	assert(session.name_of(1) == "Anna" and AudioServer.is_bus_mute(0))
	# The hero of the host is gone already.
	_lobby().tray._choose(TEAM[0])
	assert(_lobby().tray.about.button.disabled and session.room.taker(TEAM[0]).name == "Anna")
	_choose(_lobby(), TEAM[1])
	await _until(func() -> bool: return session.room.of(session.me).ready, "the own hero")
	assert(not _lobby().tray.visible and _lobby().go.text == "WARTE AUF ANNA" and _lobby()._keys.get_node_or_null("SecondWindow") == null)
	_give_sign()
	await _whole_match()
	# Until then the next one is up to the host.
	var overlay: Control = _main().hud._overlay
	overlay._build(_main().game) if overlay.visible else overlay.present(_main().game)
	await process_frame
	assert(overlay.next_button.disabled and overlay.next_button.text.contains("ANNA"), overlay.next_button.text)
	await _until(func() -> bool: return session._number == 2 and _table() != null and not _table()._leaving and not _table()._game.game_over, "the next match")
	await _play(func() -> bool: return _table()._played >= 5 and not _table()._game.locked() and _table()._asked() and _table()._ahead.is_empty() \
		and not _table()._game.undo_stack.is_empty(), "the start of the second match")
	# A table that shows something else is set up anew, in the middle of one's own turn.
	var old := _table().get_instance_id()
	_table()._game.rng.state += 1
	_table()._compared = -1
	await _until(func() -> bool: return session._repairs == 1, "the mistake to be noticed")
	await _until(func() -> bool: return _table() != null and _table().get_instance_id() != old and not session.calls(), "another table")
	assert(session._repairs <= 1 and not _main().game.undo_stack.is_empty())
	_seats_are(_table())
	await _lose_the_line()
	await _check_pause(["Weiterspielen", "Codekopieren", "Einstellungen", "Regelbuch", "TvModus", "Hauptmenue"])
	# The host ends it: back in the lobby.
	await _play(func() -> bool: return _lobby() != null, "the second match")
	assert(not session.in_match() and session.seated() and session._repairs == 0)
	_give_sign()
	# It closes by itself with the lobby (SecondWindow).
	await _frames(100000)
	assert(false, "still open")


## Not a word more, on neither side. The table is locked, the game knocks again by itself, and until
## then the bot plays for it.
func _lose_the_line() -> void:
	await _play(func() -> bool: return _table() != null and _table()._played + session._from >= 7, "the match before the line goes dead")
	var old := _table().get_instance_id()
	for wire: ENetConnection in session._link._wires:
		wire.destroy()
	var peer: int = session._link._peers.keys()[0]
	session._link._wires.clear()
	session._link._peers.clear()
	session._link.closed.emit(peer, false)
	assert(session.lost and session.stalled() and session.in_match())
	await _frames(2)
	var table := _table()
	assert(table._game.locked() and table.note._turn.visible and table.note._turn.text == "VERBINDE NEU …")
	var before := table._game.journal.size()
	for action: Dictionary in table._game.get_actions():
		table._game.perform(action)
	assert(table._game.journal.size() == before)
	await _until(func() -> bool: return _table() != null and _table().get_instance_id() != old and not session.calls(), "the way back", 40.0)
	assert(not session.lost and _main().game.journal.size() >= before)
	_seats_are(_table())
