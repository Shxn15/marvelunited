extends SceneTree
## Phones play the real game: from the main menu over the selection and a turn to the end of the match,
## with only the names the game has given them; and the TV follows their thumbs.

const Fixture := preload("res://tests/base_match.gd")
const Fake := preload("res://tests/tv_phone.gd")
const View := preload("res://scripts/tv/controller_view.gd")
const Couch := preload("res://scripts/tv/couch.gd")

var main: Node
var view: View
var one: Fake
var two: Fake
var g: GameController
var hud: Hud


func _init() -> void:
	run.call_deferred()


func run() -> void:
	WipSettings.use_defaults()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	view = main._tv.view
	assert(not main._tv.server.is_open() and not view.remote)
	await _check_window()
	await _check_menu()
	_check_card()
	_check_actions()
	_check_undo_and_joker()
	_check_questions()
	_check_waiting()
	_check_log_and_menu()
	_check_couch()
	_check_mouse()
	_check_two()
	_check_mood()
	await _check_end()
	print("TV_CONTROLLER_OK")
	quit()


## The page of a phone, freshly made.
func _page(phone: Fake) -> Dictionary:
	view.invalidate()
	return phone.state()


# ---------------------------------------------------------------- before the match

func _check_window() -> void:
	var tv: Node = main._tv
	tv.show_panel()
	assert(view.code_shown and is_instance_valid(tv._panel) and tv._panel.name == "TvPanel")
	one = Fake.new(view)
	# Whoever comes first and is ready closes the window for all.
	assert(not view.code_shown and not is_instance_valid(tv._panel) or tv._panel == null)
	assert(view.remote and one.phone.ready and one.phone.number == 1)
	assert(one.state().page == "home")
	# A phone that asks for another one brings the window back; then its page has the way on.
	assert(one.tap("code"))
	await process_frame
	assert(view.code_shown and one.state().page == "code")
	assert(one.tap("code/off") and not view.code_shown and one.state().page == "home")


func _check_menu() -> void:
	var menu: Node = main._selection
	Fixture.select(menu)
	menu._hidden_heroes = ["thor"]
	menu._refresh()
	assert(not one.tap("next") and not one.tap("") and not one.tap("team/99"), "Only what is on offer")
	assert(one.tap("play"))
	var state := one.state()
	for i in 90:
		if state.page == "team":
			break
		await process_frame
		state = one.state()
	assert(state.page == "team" and state.size == 2 and state.next == "" and state.seats.size() == 2 and state.turn == 0 and state.alone)
	var heroes: Dictionary = one.last("list")
	assert(heroes.kind == "hero" and not heroes.items.any(func(i: Dictionary) -> bool: return i.id == "thor"))
	assert(heroes.items.all(func(i: Dictionary) -> bool: return i.worth.size() == 4 and i.head.size() >= 3 and not str(i.name).is_empty()))
	var lists := one.wire.told.filter(func(m: Dictionary) -> bool: return m.t == "list").size()
	# Whoever it looks at stands on the table of the TV as a projection.
	one.say({"t": "look", "k": "iron_man"})
	one.state()
	assert(menu.screen.guests == {0: "iron_man"} and menu.screen.looked == "iron_man" and menu._selected.is_empty())
	one.say({"t": "look", "k": "nobody"})
	one.state()
	assert(menu.screen.guests.is_empty())
	one.say({"t": "pick", "k": "iron_man"})
	assert(menu._selected == ["iron_man"] and one.state().seats[0].name == "Iron Man")
	one.say({"t": "pick", "k": "iron_man"})
	assert(one.last("no").t == "no" and menu._selected == ["iron_man"])
	# Another size, a hero in the place of another one, and one who leaves again.
	assert(one.tap("size/3") and menu._count == 3 and one.state().less == "size/2")
	one.say({"t": "pick", "k": "hulk"})
	one.say({"t": "place", "k": "change", "i": 1})
	assert(one.state().turn == 1)
	one.say({"t": "pick", "k": "captain_america"})
	assert(menu._selected == ["iron_man", "captain_america"])
	one.say({"t": "pick", "k": "black_widow"})
	one.say({"t": "place", "k": "out", "i": 1})
	assert(menu._selected == ["iron_man", "black_widow"] and one.state().next == "")
	assert(one.tap("size/2") if one.state().less == "size/2" else false)
	assert(one.state().next == "next")
	one.say({"t": "star", "k": "hulk"})
	assert(menu._catalog.is_favorite("hero", "hulk") and one.state().page == "team")
	assert(one.last("list").items[0].id == "hulk" and one.wire.told.filter(func(m: Dictionary) -> bool: return m.t == "list").size() == lists + 1)
	one.say({"t": "star", "k": "hulk"})
	# The opponent and the rules.
	assert(one.tap("next") and one.state().page == "foe" and menu._choosing_foe)
	assert(one.last("list").kind == "villain" and menu.screen.guests.is_empty())
	one.say({"t": "foe", "k": "sinister_six"})
	assert(menu._villain == "sinister_six" and one.state().id == "sinister_six")
	one.say({"t": "foe", "k": "iron_man"})
	assert(menu._villain == "sinister_six", "Only an opponent can be one")
	one.say({"t": "foe", "k": "ultron"})
	state = one.state()
	assert(state.health == RosterCatalog.health_text(menu._db.villains.ultron, 2) and state.leads and state.go == "go")
	assert(one.tap("level/2") and menu.challenges().difficulty == "hard" and one.state().level == 2)
	assert(one.tap("level/0") and one.tap("rule/plan_b/1") and menu.challenges().plan_b and one.state().extra[0].on == 1)
	assert(one.tap("rule/plan_b/0"))
	assert(one.tap("back") and one.state().page == "team" and one.tap("next"))
	# A window at the PC lies over everything: it is closed first.
	var over := AcceptDialog.new()
	menu.add_child(over)
	over.popup_centered()
	state = one.state()
	assert(state.page == "paused" and state.close == "close")
	over.free()
	assert(one.state().page == "foe")
	main.animate_turns = false
	main.setup_seed = 16
	assert(one.tap("go") and not one.tap("go"), "A match begins once")
	for i in 3:
		await process_frame
	g = main.game
	hud = main.hud
	hud.banner.finish()
	assert(g.scenario.villain == "ultron" and view.seats.of_phone(one.phone) == [0, 1] and not hud.banner.hand_over)


# ---------------------------------------------------------------- the turn

func _check_card() -> void:
	var state := _page(one)
	var hero := g.active_hero()
	assert(state.page == "match" and state.mode == "play" and state.alone and state.hero.i == hero.index and state.turn.by == "")
	assert(state.hand.size() == hero.hand.size() and state.hand[0].name == hero.hand[0].name and state.moods.size() == 4)
	assert(state.table.places.size() == g.locations.size() and state.table.heroes[0].cards == hero.hand.size())
	assert(state.hand.all(func(c: Dictionary) -> bool: return c.has("gives")))
	# What it knows of an older state is worth nothing.
	assert(not one.tap("99.0/play/0") and not one.tap(state.stamp + "/play/9"))
	one.say({"t": "do", "k": 7})
	one.say({"t": "do"})
	view.hear(one.phone, "no json")
	view.hear(one.phone, "[1,2]")
	assert(g.storyline.size() == 1 or g.storyline.back().type == "villain")
	var card: HeroCard = hero.hand[0]
	assert(one.tap(state.hand[0].k) and not one.tap(state.hand[0].k), "A double tap plays one card")
	assert(g.storyline.back().card == card and hud.flights.busy())
	hud.flights.finish_all()


func _check_actions() -> void:
	var hero := g.active_hero()
	hero.tokens[Sym.MOVE] = 1
	hero.tokens[Sym.WILD] = 1
	g.process()
	var state := _page(one)
	assert(state.mode == "act" and state.keys.size() == 4 and state.end.has("k") and not str(state.end.left).is_empty())
	var ways: Array = state.keys.move.ways
	assert(ways.size() >= 2 and ways.all(func(w: Dictionary) -> bool: return w.on == "place" and w.has("w") and not str(w.name).is_empty()))
	var before := hero.location
	assert(one.tap(ways[0].w) and hero.location == int(ways[0].at) and g.journal.back().action.use_wild)
	assert(not one.tap(ways[0].k), "From another place the same name would lead somewhere else")
	assert(before != hero.location)


func _check_undo_and_joker() -> void:
	var hero := g.active_hero()
	var at := hero.location
	var state := _page(one)
	assert(state.undo == "undo" and one.tap("undo") and hero.location != at)
	state = _page(one)
	assert(state.keys.wild.have >= 1)


func _check_questions() -> void:
	var hero := g.active_hero()
	g.damage_hero(hero, 1)
	g.process()
	var state := _page(one)
	assert(state.mode == "discard" and state.hand.all(func(c: Dictionary) -> bool: return c.has("k")) and state.ask.step == 1)
	var gone: HeroCard = hero.hand[1]
	assert(one.tap(state.hand[1].k) and gone not in hero.hand)
	var chosen := []
	var places := [2, 3].map(func(i: int) -> Dictionary: return {"label": g.locations[i].name, "value": i})
	g.ask("Wohin?", places, chosen.append, hero, "location")
	g.changed.emit()
	state = _page(one)
	var late: String = state.ask.places[0].k
	assert(state.mode == "ask" and state.ask.places.map(func(p: Dictionary) -> int: return int(p.at)) == [2, 3] and state.ask.cards.is_empty())
	assert(one.tap(state.ask.places[1].k) and chosen == [3])
	g.ask("Kampfanalyse · Wer bekommt den Angriff?", g.heroes.map(func(h: HeroState) -> Dictionary: return {"label": h.name, "value": h}), chosen.append, hero, "hero")
	g.changed.emit()
	assert(not one.tap(late))
	state = _page(one)
	assert(state.ask.from == "Kampfanalyse" and state.ask.cards.map(func(c: Dictionary) -> String: return c.name) == g.heroes.map(func(h: HeroState) -> String: return h.name))
	assert(state.ask.cards.all(func(c: Dictionary) -> bool: return state.faces.has(c.fig)))
	assert(one.tap(state.ask.cards[1].k) and chosen[1] == g.heroes[1])
	# Cards out of the hand, or none of them.
	var options := range(hero.hand.size()).map(func(i: int) -> Dictionary: return {"label": "Angriff + Angriff", "value": i, "card_index": i, "card": hero.hand[i]})
	g.ask("Tauschen?", options + [{"label": "Nicht tauschen", "value": -1}], chosen.append, hero, "option")
	g.changed.emit()
	state = _page(one)
	assert(state.mode == "pick" and state.hand.all(func(c: Dictionary) -> bool: return c.has("k")) and state.ask.plain.size() == 1)
	assert(one.tap(state.ask.plain[0].k) and chosen[2] == -1)
	# Cards that lie elsewhere are pictures.
	g.ask("Welche?", g.heroes[1].hand.map(func(c: HeroCard) -> Dictionary: return {"label": "Joker · Joker", "value": 0, "card": c}), chosen.append, hero, "option")
	g.changed.emit()
	state = _page(one)
	assert(state.ask.cards.size() == g.heroes[1].hand.size() and str(state.ask.cards[0].pic).begins_with("c-") and state.ask.plain.is_empty())
	assert(one.tap(state.ask.cards[0].k))


func _check_waiting() -> void:
	g.waiting = true
	g.changed.emit()
	var state := _page(one)
	assert(state.busy and state.mode in ["act", "play"] and not one.tap(state.end.get("k", "x")), "While something moves nothing else begins")
	main.playback.villain_turn = true
	g.changed.emit()
	state = _page(one)
	assert(state.skip == "skip" and one.tap("skip") and main.playback.skipping)
	main.playback.villain_turn = false
	main.playback.skipping = false
	g.waiting = false
	g.changed.emit()
	# The bot takes over, and gives back.
	state = _page(one)
	assert("bot" in state.menu and not state.bot and one.tap("bot") and g.bot_heroes.size() == 2)
	state = _page(one)
	assert(state.hero.bot and state.turn.by == "BOT" and state.back == "mine" and state.mode == "wait")
	assert(one.tap("mine") and g.active_hero().index not in g.bot_heroes)
	hud.bot_switch.give([])


func _check_log_and_menu() -> void:
	one.say({"t": "log"})
	var turns: Array = one.last("log").turns
	assert(not turns.is_empty() and turns.any(func(t: Dictionary) -> bool: return not t.lines.is_empty()) and turns.all(func(t: Dictionary) -> bool: return not str(t.title).is_empty()))
	one.say({"t": "save"})
	assert(not str(one.last("note").text).is_empty())
	var state := _page(one)
	assert(state.menu == ["bot", "save", "again", "menu"])
	assert(view._offers[1].has("again") and view._offers[1].has("menu") and view._offers[1].has("code"))
	# A place that has never been cleared keeps what it does to itself.
	for i in g.locations.size():
		assert(state.table.places[i].secret == EndSecrets.hides(g.locations[i]))


# ---------------------------------------------------------------- the TV

func _check_couch() -> void:
	var tv: Node = main._tv
	var couch: Couch = view.couch
	couch._mouse_at = -Couch.MOUSE_MS
	couch.advance(0.016, view.remote)
	assert(couch.on and hud.couch and hud.hand_view.top_edge() >= 0.0 and main.board.pointer_off)
	assert(couch.stage._shield.visible)
	var state := _page(one)
	# What a thumb aims at gets a frame with its name, and only while it aims.
	assert(state.mode == "act")
	var way: Dictionary = state.keys.move.ways[0]
	one.say({"t": "aim", "k": way.k})
	assert(couch.stage._framed and couch.stage._tag.text == str(way.name).to_upper() and couch.stage._frame.at == int(way.at))
	couch.advance(0.1, true)
	couch.advance(0.1, true)
	assert(couch.stage._shown > 0.0 and couch.stage._box.has_area())
	one.say({"t": "aim", "k": "nonsense"})
	assert(not couch.stage._framed)
	one.say({"t": "aim", "k": way.k})
	one.say({"t": "aim", "k": ""})
	assert(not couch.stage._framed)
	# The camera: a place, the villain, and back by itself once something is done.
	one.say({"t": "view", "at": 3})
	assert(couch.looking == 3 and main.board._target_distance < BoardControls.DIST_DEFAULT)
	one.say({"t": "view", "at": -2})
	assert(couch.looking == Couch.VILLAIN_BOARD)
	one.say({"t": "view", "at": 99})
	assert(couch.looking == g.locations.size() - 1)
	one.say({"t": "turn", "x": 40, "y": 0, "z": 1.0})
	one.say({"t": "turn", "x": "a", "y": null, "z": 1000000})
	assert(one.tap(state.keys.move.ways[0].k) and couch.looking == Couch.ALL)
	# The next hero's hand: a card on its way up looks in from below.
	var end: String = _page(one).end.k
	assert(one.tap(end))
	for i in 400:
		if g.phase == GameController.Phase.HERO_PLAY and g.pending.is_empty() and not g.waiting:
			break
		if not g.pending.is_empty():
			hud.choose_option(0)
		g.resume_presentation()
	hud.banner.finish()
	state = _page(one)
	assert(state.mode == "play" and state.hero.i == g.active_hero().index)
	one.say({"t": "lift", "k": state.hand[1].k, "h": 0.6})
	assert(couch.stage._card != null and couch.stage._card.card == g.active_hero().hand[1] and hud.held_card == couch.stage._card)
	for i in 30:
		couch.advance(0.05, true)
	assert(couch.stage._height > 0.55 and couch.stage._card.position.y < couch.stage.size.y)
	one.say({"t": "lift", "k": "", "h": 0})
	for i in 60:
		couch.advance(0.05, true)
	assert(couch.stage._card == null and hud.held_card == null)
	assert(tv.view.couch == couch)


## Whoever takes the mouse has the whole game of the PC.
func _check_mouse() -> void:
	var couch: Couch = view.couch
	couch.touched()
	couch.advance(0.016, true)
	assert(not couch.on and not hud.couch and not main.board.pointer_off and not couch.stage._shield.visible)
	one.say({"t": "aim", "k": ""})
	couch.advance(0.016, true)
	assert(couch.on, "A thumb takes the TV back at once")


# ---------------------------------------------------------------- more phones

func _check_two() -> void:
	two = Fake.new(view)
	var state := two.state()
	assert(two.phone.number == 2 and state.mode == "seat" and state.seats.size() == 2)
	var mine := g.active_hero().index
	assert(two.tap("sit/%d" % mine) and view.seats.of_phone(two.phone) == [mine] and view.seats.of_phone(one.phone) == [1 - mine])
	state = _page(two)
	assert(state.mode == "play" and state.hero.i == mine and not state.alone)
	var hers := _page(one)
	assert(hers.mode == "wait" and hers.turn.by == "HANDY 2" and hers.hero.i == 1 - mine and hers.hand.all(func(c: Dictionary) -> bool: return not c.has("k")))
	assert(not one.tap(state.hand[0].k), "Only whose turn it is may play")
	view.couch.look(Couch.ALL)
	one.say({"t": "view", "at": 2})
	assert(view.couch.looking == Couch.ALL, "Only whose turn it is moves the camera")
	# Its screen went dark: after a while the other one plays for it, until it is back.
	two.leave(1000)
	assert(_page(one).mode == "wait")
	two.leave(20000)
	hers = _page(one)
	assert(hers.mode == "play" and hers.hero["for"] and hers.hero.i == mine)
	two.come_back()
	assert(_page(two).mode == "play" and _page(one).mode == "wait")
	# Between the turns everybody may answer.
	var chosen := []
	g.ask("Wer erhält eine Krise?", g.heroes.map(func(h: HeroState) -> Dictionary: return {"label": h.name, "value": h}), chosen.append, null, "hero")
	g.phase = GameController.Phase.VILLAIN
	g.changed.emit()
	assert(_page(one).mode == "ask" and _page(two).mode == "ask")
	assert(one.tap(_page(one).ask.cards[0].k) and chosen == [g.heroes[0]])
	g.phase = GameController.Phase.HERO_PLAY
	g.changed.emit()


func _check_mood() -> void:
	var stage: Control = view.couch.stage
	one.say({"t": "mood", "n": 2})
	assert(stage._moods.size() == 1)
	one.say({"t": "mood", "n": 1})
	assert(stage._moods.size() == 1, "Not one after the other")
	two.say({"t": "mood", "n": 99})
	assert(stage._moods.size() == 2)


func _check_end() -> void:
	g.game_over = true
	g.won = true
	g.game_over_reason = "Ultron ist besiegt!"
	g.phase = GameController.Phase.GAME_OVER
	g.pending = {}
	g.changed.emit()
	for i in 4:
		await process_frame
	var state := _page(two)
	assert(state.mode == "end" and state.won and state.title == "SIEG!" and state.next == "REVANCHE" and state.leave == ["menu", "team"])
	# Straight to the next team.
	assert(two.tap("team"))
	for i in 6:
		await process_frame
	assert(is_instance_valid(view.selection) and view.selection != null and one.state().page == "team")
	# TV mode off: no phone is asked any more, and the PC has its hand and its mouse back.
	current_scene._tv.stop()
	assert(not view.remote and one.wire.why == Fake.Line.OUT and view.phones.all.is_empty())
