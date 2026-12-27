extends "res://tests/wip_scene.gd"
## WIP "Bot spielt mit" at a real table with the real playback: the switches at the hero decks; the
## bot shows what it chooses, then plays it like a click; whoever switches it off goes on exactly
## there; nobody can interfere while it decides; it plays a single hero as a partner; it answers
## every window of the game; and what a match counts for that it has played alone.
## godot --headless --path . --script res://tests/bot_play_test.gd

const Fake := preload("res://tests/tv_phone.gd")

var bot: BotDriver
var lever: BotSwitch


func run() -> void:
	WipSettings.use_defaults()
	Engine.time_scale = 20.0
	await _begin()
	await _check_switches()
	await _check_turn()
	await _check_hands_off()
	await _check_partner()
	await _stop()
	await _check_windows()
	await _check_end()
	Engine.time_scale = 1.0
	print("BOT_PLAY_OK")
	quit(0)


func _begin() -> void:
	await _start_paced()
	bot = main.get_node("BotDriver")
	lever = hud.bot_switch


func _until(done: Callable, what: String) -> void:
	for frame in 6000:
		if done.call():
			return
		await process_frame
	assert(false, "waited in vain: " + what)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _press(button: Button) -> void:
	_click(button.get_global_rect().get_center())


func _point_away() -> void:
	await _hover(Vector2(700, 300))
	await _frames(20)


func _table() -> String:
	return str(StateCodec.encode(g), g.journal)


## What the bot is about to do: "play", "end_turn", any other action or "" for an answer.
func _deed() -> String:
	return bot._idea.get("action", {}).get("kind", "") if bot._shown else ""


func _end_turn() -> void:
	g.perform(g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == "end_turn").front())


## By hand to the hero's actions, with a question on the way answered plainly.
func _to_actions() -> void:
	await _settle()
	while g.phase != GameController.Phase.HERO_ACTIONS or g.is_busy():
		if not g.pending.is_empty():
			hud.choose_option(0)
		elif not g.is_busy():
			g.perform(g.get_actions()[0])
		await process_frame
	await _settle()


func _check_switches() -> void:
	bot.set_process(false)
	await _frames(2)
	assert(lever.visible and not lever._all.on and not lever._all.partly and not lever._take_over.visible)
	assert(lever._single.size() == 2 and not lever._single.any(func(p: Button) -> bool: return p.visible))
	assert(_readable(BotSwitch.ABOUT) and _readable(lever._take_over.text))
	_press(lever._all)
	await _point_away()
	assert(g.bot_heroes == [0, 1] and g.bot_plays_all() and lever._all.on and lever._take_over.visible)
	assert(not lever._single.any(func(p: Button) -> bool: return p.visible), "the tab says it all")
	_press(lever._all)
	await _frames(2)
	assert(g.bot_heroes.is_empty() and not lever._all.on and not lever._take_over.visible)
	# One hero alone: the pointer at the decks brings the small switches.
	await _hover(hud.hero_decks.slots[1].get_global_rect().get_center())
	await _frames(20)
	assert(lever._single.all(func(p: Button) -> bool: return p.visible and _readable(p.tooltip_text)))
	_press(lever._single[1])
	assert(g.bot_heroes == [1])
	await _point_away()
	assert(lever._single[1].visible and not lever._single[0].visible and lever._all.partly and not lever._all.on)
	assert(not lever._take_over.visible, "it is not the turn of that hero")
	# The tab completes it, then takes all of them back.
	_press(lever._all)
	assert(g.bot_heroes == [0, 1])
	# With the decks put away it stands beside their handle, still within reach.
	hud.hero_decks._toggle()
	await _frames(30)
	var handle := hud.hero_decks.toggle.get_global_rect()
	assert(not lever._all.get_global_rect().intersects(handle) and absf(lever._all.get_global_rect().end.y - handle.end.y) < 1.0)
	assert(not lever._take_over.get_global_rect().intersects(lever._all.get_global_rect()))
	_press(lever._all)
	assert(g.bot_heroes.is_empty())
	hud.hero_decks._toggle()
	await _frames(30)
	# Without the WIP switch nobody plays but the people.
	lever.give([0])
	WipSettings._values[WipSettings.BOT_PLAYER] = false
	main._on_wip_changed(WipSettings.BOT_PLAYER)
	await _frames(2)
	assert(g.bot_heroes.is_empty() and not lever.visible)
	WipSettings._values[WipSettings.BOT_PLAYER] = true
	await _frames(2)
	assert(lever.visible)
	bot.set_process(true)


## Every choice is on show before it happens, and off means: exactly here.
func _check_turn() -> void:
	_press(lever._all)
	await _until(func() -> bool: return bot._shown, "the first card")
	var idea := bot._idea
	assert(idea.action.kind == "play" and g.journal.is_empty())
	assert(hud.hand_view._cards[idea.action.index].hovering and hud.dock._state.text == "BOT SPIELT")
	assert(hud.dock._preview_rows.size() > 0, "the card tells what it would give")
	await _until(func() -> bool: return g.journal.size() == 1, "the card to be played")
	assert(g.journal[0].action.kind == "play" and g.journal[0].action.index == idea.action.index)
	await _until(func() -> bool: return _deed() not in ["", "play", "end_turn"], "an action")
	assert(hud.dock._buttons[hud.dock._group].button_pressed, "its symbol slides out")
	assert(hud._end_actions.get_child_count() == 0, "nothing to end by hand")
	await _until(func() -> bool: return g.journal.size() == 2, "the action")
	_press(lever._take_over)
	assert(g.bot_heroes.is_empty() and not g.bot_decides())
	await _settle()
	await _frames(2)
	var before := _table()
	assert(g.phase == GameController.Phase.HERO_ACTIONS and g.journal.size() == 2 and g.bot_moves == 2)
	assert(_end_button().text.contains("ZUG BEENDEN") and hud.dock._state.text == "AKTIONEN")
	await _frames(150)
	assert(_table() == before, "it goes on by itself")
	# What the bot did can be taken back like any action of one's own, and so can its count.
	if TurnUndo.can_undo(g):
		_undo_button().pressed.emit()
		assert(g.journal.size() == 1 and g.bot_moves == 1)
	# On again: from here.
	_press(lever._all)
	var known := g.journal.size()
	await _until(func() -> bool: return g.journal.size() > known, "to go on")
	lever.give([])
	await _settle()


## While the bot decides, no click, key or phone gets in between.
func _check_hands_off() -> void:
	bot.set_process(false)
	await _to_actions()
	lever.give([0, 1])
	await _frames(2)
	var before := _table()
	assert(hud.dock._buttons.size() > 0)
	for button: Button in hud.dock._buttons.values():
		_press(button)
	assert(hud.dock._group.is_empty())
	assert(not board._can_take(board.camera.unproject_position(board.hero_pucks[g.active_hero().index].global_position)))
	await _ctrl_z()
	for action: Dictionary in g.get_actions():
		g.perform(action)
	assert(_table() == before)
	# A phone comes: it only watches the bot, and can take over.
	var phone := Fake.new(main._tv.view)
	var page := phone.state()
	assert(page.mode == "wait" and page.back == "mine" and not page.has("keys") and not phone.tap(page.stamp + "/end_turn/false"))
	# The next hero's hand.
	lever.give([])
	_end_turn()
	await _settle()
	while g.phase != GameController.Phase.HERO_PLAY or g.is_busy():
		if not g.pending.is_empty() and not g.waiting:
			hud.choose_option(0)
		await process_frame
	await _settle()
	lever.give([0, 1])
	await _frames(2)
	before = _table()
	var rest: Variant = lever._take_over.get_meta("tap", null)
	await _play_card(0)
	assert(_table() == before)
	assert(lever._take_over.get_meta("tap") != rest, "the button to take over answers the click")
	lever.give([])
	page = phone.state()
	assert(page.mode == "play" and page.hand.any(func(c: Dictionary) -> bool: return c.has("k")))
	main._tv.stop()
	bot.set_process(true)


## A solo player with a partner: the bot plays its hero, and only that one.
func _check_partner() -> void:
	var mine := g.active_hero().index
	var partner := 1 - mine
	var counted := g.bot_moves
	lever.give([partner])
	var before := _table()
	await _frames(150)
	assert(_table() == before, "this is the turn of the player")
	for turn in 2:
		g.perform(g.get_actions()[0])
		await _until(func() -> bool: return not g.is_busy() or not g.pending.is_empty(), "the card")
		while g.active_hero() != null and g.active_hero().index == mine and not g.bot_decides():
			if not g.pending.is_empty():
				hud.choose_option(0)
			elif not g.is_busy():
				_end_turn()
			await process_frame
		var known := g.journal.size()
		await _until(func() -> bool:
			if not g.waiting and not g.pending.is_empty() and not g.bot_decides():
				hud.choose_option(0)
			return not g.is_busy() and g.phase == GameController.Phase.HERO_PLAY and g.active_hero().index == mine, "the partner")
		assert(g.journal.slice(known).filter(func(e: Dictionary) -> bool: return e.get("action", {}).get("kind", "") in ["play", "end_turn"]).size() >= 2)
	assert(g.bot_heroes == [partner] and g.bot_moves == counted, "with a partner the match counts as always")
	lever.give([])


## Every kind of question, each in the window of its own (Dev Tools of the training room).
func _check_windows() -> void:
	Fixture.prepare(root)
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.restart_training = true
	main = load("res://scenes/main.tscn").instantiate()
	main.setup_seed = 16
	root.add_child(main)
	session.restart_training = false
	hud = main.hud
	board = main.board
	g = main.game
	await _settle()
	bot = main.get_node("BotDriver")
	lever = hud.bot_switch
	var stage := hud.get_node("DevStage")
	lever.give([1])
	for kind: String in Rehearsal.CHOICES:
		if kind == "end_turn":
			continue
		stage.begin(kind)
		assert(g.bot_heroes.is_empty(), "a test belongs to the one who tests")
		await _until(func() -> bool: return not g.pending.is_empty() and not g.waiting, kind)
		lever.give([0, 1])
		var answered := 0
		while not g.pending.is_empty():
			await _until(func() -> bool: return bot._shown, kind + " to be shown")
			await _frames(1)
			assert(_lit(bot._idea.choice), kind + " shows what the bot chooses")
			var question := g.pending
			await _until(func() -> bool: return not is_same(question, g.pending) and not g.waiting, kind + " to be answered")
			answered += 1
		assert(answered >= (2 if kind in ["discard", "swap"] else 1), kind)
		await _until(func() -> bool: return not hud.training_room.testing, kind + " to end")
		assert(g.bot_heroes == [1], "as before the test")
	# It waits while somebody rebuilds the table.
	assert(hud.training_room.visible)
	lever.give([0, 1])
	await _frames(100)
	assert(g.journal.is_empty() and not bot._shown)
	await _stop()


## The place on the screen that shows `option` is lit.
func _lit(option: int) -> bool:
	if g.pending.kind in ["discard", "hand"] and not hud.exchange.visible:
		return hud.hand_view._cards[g.pending.options[option].card_index].hovering
	if hud.exchange.visible:
		return hud.exchange._cards[option].get_parent().has_meta("hover_motion")
	if hud.crisis_stage.open:
		return hud.crisis_stage._heroes[option].get_node("Glow").modulate.a > 0.0
	if hud.choice_stage.open:
		return hud.choice_stage.table.pointed == option
	return hud.decision.visible and hud.decision._answers[option].modulate != Color.WHITE


## The bot plays to the end. Its match counts for nothing, but it can be saved and resumed.
func _check_end() -> void:
	await _begin()
	# The player has ended this very match before: that entry stays, and nobody sees its XP again.
	MatchHistory.record(g, true)
	var history := MatchHistory.load_history().size()
	# Few cards are left, so the end is near. The journal does not know of it: the plain answer
	# has to do (BotMind.fallback), as in a match from an older version.
	g.villain.deck.cards.resize(2)
	lever.give([0, 1])
	await _until(func() -> bool: return g.journal.size() >= 4 and not g.is_busy(), "a few moves")
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.save_path = "user://bot_play_test.dat"
	assert(session.save_game(g) and int(session._read(session.save_path).bot_moves) == g.bot_moves and g.bot_moves >= 4)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	session.save_path = ReleaseSessionService.SAVE_PATH
	for frame in 20000:
		if g.game_over and hud._overlay.visible:
			break
		await process_frame
	await _frames(2)
	assert(g.game_over and g.played_by_bot() and not lever.visible)
	assert(MatchHistory.load_history().size() == history, "no entry for the career")
	var notes := hud._overlay.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	assert(notes.any(func(text: String) -> bool: return text.contains("der Bot allein gespielt")), str(notes))
	await _stop()
