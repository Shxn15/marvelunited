extends "res://tests/online_seats.gd"
## The table of an online match on the screen of its host; the friend has none to look at. It is set
## up anew in the middle of the villain's turn, the friend leaves and comes back, and the menu of the
## match shows what can be done then.
## godot --headless --path . --script res://tests/online_table_test.gd

## Baron Zemo asks twice in his very first turn.
const SEED := 2
const TEAM := ["iron_man", "black_widow"]

var session: OnlineSession
var ben: Seat


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1600, 900)
	WipSettings.use_defaults()
	Engine.time_scale = 20.0
	db.load_all()
	change_scene_to_file("res://scenes/main.tscn")
	await _until(func() -> bool: return current_scene != null and current_scene._selection != null, "the menu")
	session = current_scene._online
	await _begin()
	await _check_villain_turn()
	await _check_leaving()
	await _check_way_back()
	Engine.time_scale = 1.0
	print("ONLINE_TABLE_OK")
	quit(0)


func _table() -> OnlineTable:
	return current_scene.get_node_or_null("OnlineTable") as OnlineTable if current_scene != null else null


func _begin() -> void:
	ben = Seat.new(root, 3)
	assert(session.open_lobby("Anna", HERE))
	ben.session.join(session.code, "Ben")
	await _until(ben.session.seated, "the friend")
	session.pick(TEAM[0], true)
	ben.session.pick(TEAM[1], true)
	await _until(func() -> bool: return session.room.team() == TEAM, "the heroes")
	current_scene._selection._db.scenario.villain = "baron_zemo"
	current_scene.setup_seed = SEED
	current_scene._selection._db.scenario.location_pool = preload("res://tests/base_match.gd").pool_before_multiverse(db)
	current_scene._selection.launch(session.room.team())
	await _until(func() -> bool: return _table() != null and ben.session.calls(), "the match")
	ben.sit(db)


## Both play on until `done`, without pauses.
func _go_on(done: Callable, what: String) -> void:
	var stop := Time.get_ticks_msec() + 30000
	while not done.call():
		assert(Time.get_ticks_msec() < stop, "waited in vain: " + what)
		await process_frame
		if ben.session.calls():
			ben.sit(db)
		if ben.session.in_match():
			ben.look()
			ben.follow()
			if ben.may():
				_decide(ben)
		var table := _table()
		if table == null or table._wrong:
			continue
		var g: GameController = table._game
		if g.waiting:
			current_scene.playback.skip_step()
		if table._hud.banner.visible:
			table._hud.banner.finish()
		if done.call() or not table._asked() or table._hud.laying_out or g.locked() or not table.at_rest() or table._played < session.course.size():
			continue
		if not g.pending.is_empty():
			table._hud.choose_option(0)
		else:
			g.perform(Bot.choose(g, g.get_actions(), ben.dice))


## His card lies on the table again, and the rest of his turn is shown on it.
func _check_villain_turn() -> void:
	await _go_on(func() -> bool: return session.course.size() == 1 and _table()._asked() and _table()._ahead.is_empty(), "the second question")
	var old := _table()
	assert(old._game.villain.resolving and not old._game.pending.is_empty() and current_scene.playback.plan.visible)
	var card: String = current_scene.playback.plan.card.name
	var asked: String = old._game.pending.prompt
	var id := old.get_instance_id()
	old._go_wrong()
	await _until(func() -> bool: return _table() != null and _table().get_instance_id() != id, "another table")
	var plan: MasterPlanView = current_scene.playback.plan
	assert(_table()._game.villain.resolving and _table()._game.pending.prompt == asked and _table()._game.journal.size() == session.match_start.journal.size())
	assert(plan != null and plan.visible and plan.card.name == card and plan.deal == 1.0 and current_scene.playback.villain_turn)
	await _go_on(func() -> bool: return _table()._game.phase == GameController.Phase.HERO_ACTIONS, "the turn of a hero")
	assert(session._repairs == 0 and not current_scene.playback.villain_turn)


func _entries() -> Array:
	current_scene.hud.open_pause()
	var menu: Control = current_scene.hud.pause_menu
	return menu._entries.filter(func(node: Control) -> bool: return node is Button).map(func(node: Control) -> String: return str(node.name))


func _check_leaving() -> void:
	var note := _table().note
	assert(_table()._game.away_heroes == {1: "Ben"} and not note._news.visible)
	# Not a word from him for a while, and it is his turn.
	await _go_on(func() -> bool: return _table()._game.away_player() == "Ben" and not _table()._game.waiting and _table()._game.pending.is_empty(), "the turn of the friend")
	session.room.of(2).line = 0
	note._process(0.0)
	assert(note._turn.visible and note._turn.text == "BEN ANTWORTET NICHT", note._turn.text)
	session.room.of(2).line = 4
	note._process(0.0)
	assert(note._turn.text == "BEN IST DRAN")
	assert("Zweitesfenster" not in _entries())
	current_scene.hud.pause_menu.free()
	# He leaves. The news waits until the menu is closed.
	SecondWindow.started = [1]
	current_scene.hud.open_pause()
	ben.session.leave()
	await _until(func() -> bool: return session.bots == [1], "him to be gone")
	note._process(0.0)
	assert(note._text.text == "Ben ist gegangen. Solange spielt der Bot." and not note._news.visible)
	current_scene.hud.pause_menu.free()
	note._process(0.0)
	assert(note._news.visible and _table()._game.away_heroes.is_empty() and _table()._game.bot_heroes == [1])
	assert(_entries() == ["Weiterspielen", "Codekopieren", "Zweitesfenster", "Neustarten", "Einstellungen", "Regelbuch", "TvModus", "Hauptmenue"])
	assert(current_scene.hud.pause_menu._lost_place() == 2)
	current_scene.hud.pause_menu.free()
	SecondWindow.started = []
	# The bot plays his hero.
	var made := session.course.size()
	await _go_on(func() -> bool: return session.course.size() > made + 3 and _table()._game.active_hero() != null and _table()._game.active_hero().index == 0, "the bot to play")


func _check_way_back() -> void:
	ben.session.join(session.code, "Ben")
	await _go_on(func() -> bool: return ben.session.in_match() and not ben.session.calls(), "the friend again")
	assert(session.bots.is_empty() and session.seats == {0: 1, 1: 2} and _table()._game.away_heroes == {1: "Ben"} and _table()._game.bot_heroes.is_empty())
	assert(_table().note._text.text == "Ben ist wieder da.")
	var made := session.course.size()
	await _go_on(func() -> bool: return session.course.size() > made + 12, "the match together")
	assert(session._repairs == 0 and ben.session._repairs == 0)
	# Back to the lobby, for both.
	current_scene.hud.menu_requested.emit()
	await _until(func() -> bool: return current_scene != null and current_scene._selection != null and current_scene._selection.has_node("MainMenu/OnlineLobby"), "the lobby")
	await _until(func() -> bool: return not ben.session.in_match(), "the friend to know")
	assert(session.room.team() == TEAM and session.room.people().size() == 2)
	ben.g.abandon()
	ben.session.queue_free()
