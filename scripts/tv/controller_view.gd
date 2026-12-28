extends RefCounted
## What every phone sees now, and what it may do. A phone gets a picture of the menu or the match made
## for it alone (menu_page.gd, match_page.gd). Everything it may do in it has a name here that belongs
## to an action of the game; the phone only sends such a name, and only one it has been given counts.
## No rules, costs, cards, files or targets are ever read from what a phone says.

const Media := preload("res://scripts/tv/media.gd")
const Phones := preload("res://scripts/tv/phones.gd")
const Seats := preload("res://scripts/tv/seats.gd")
const MenuPage := preload("res://scripts/tv/menu_page.gd")
const MatchPage := preload("res://scripts/tv/match_page.gd")
const Couch := preload("res://scripts/tv/couch.gd")
const Selection := preload("res://scripts/view/hero_selection.gd")
const CampaignMenu := preload("res://scripts/view/gauntlet_menu.gd")
## Between two reactions of the same phone.
const MOOD_MS := 900

## A phone asks for the window with the code, or wants it closed.
signal code_wanted(on: bool)

var media := Media.new()
var phones := Phones.new()
var seats := Seats.new(phones)
var menu := MenuPage.new(media, phones, seats)
var table := MatchPage.new(media, seats)
## The TV's part while phones play (tv_controller.gd sets it).
var couch: Couch
var selection: Selection
var hud: Hud
var playback: BoardPlayback
## The window with the code is on the TV.
var code_shown := false
## True while phones play. Nobody hands over the mouse then, so the banner of a new hero does not
## wait for a click at the PC.
var remote := false:
	set(value):
		if remote != value:
			remote = value
			_hand_over()
## Number of a phone -> what it may do: name -> Callable.
var _offers := {}
## Number of a phone -> what it was told last, and on which line: a new line knows nothing yet.
var _told := {}
## The same for the list of heroes or opponents it has.
var _listed := {}
var _lists := {}
var _shared := {}
var _due := true
var _blocked := false
var _scene := []
var _moods := {}
## After the match straight to the team, not to the main menu.
var _to_team := false


func _init() -> void:
	phones.changed.connect(_on_phones)


func attach(p_menu: Selection, display: Hud, stage: BoardPlayback = null) -> void:
	if is_instance_valid(selection) and selection.roster_changed.is_connected(invalidate):
		selection.roster_changed.disconnect(invalidate)
	if is_instance_valid(hud) and hud.game.changed.is_connected(invalidate):
		hud.game.changed.disconnect(invalidate)
	selection = p_menu
	hud = display
	playback = stage
	menu.places.clear()
	menu.looks.clear()
	_lists.clear()
	_listed.clear()
	if selection != null:
		selection.roster_changed.connect(invalidate)
		if _to_team:
			_to_team = false
			selection.enter_mode.call_deferred("play")
			selection.get_node("MainMenu").hide()
	if hud != null:
		hud.game.changed.connect(invalidate)
		if not phones.with_us().is_empty():
			_sit_down()
	_play()
	_hand_over()
	if couch != null:
		couch.attach(selection, hud, playback)
	invalidate()


func _hand_over() -> void:
	if is_instance_valid(hud):
		hud.banner.hand_over = not remote
		if remote:
			hud.banner.release()


## The heroes of a match go to the phones; those nobody plays to the bot.
func _sit_down() -> void:
	var bots: bool = hud.bot_switch.offered()
	var rest := seats.give_out(hud.game, bots)
	if seats.shared and bots:
		hud.bot_switch.give(rest)


func _on_phones() -> void:
	var before := remote
	if not phones.with_us().is_empty() and not before and is_instance_valid(hud) and seats.at.is_empty():
		_sit_down()
	_play()
	settle_villain()
	invalidate()


## Phones play, unless the only one leads the villain and the heroes have the mouse.
func _play() -> void:
	remote = not phones.with_us().is_empty() and not (is_instance_valid(hud) and seats.only_villain())


## Who leads the villain: before a match as it is chosen there (VillainDeal), and the table knows it.
func settle_villain() -> void:
	if is_instance_valid(selection):
		var with_hero: Array = seats.chosen.values()
		selection.dealing.show_phones(phones.with_us().map(func(p: Phones.Phone) -> int: return p.number), with_hero)
		seats.villain = selection.dealing.leader if selection.villain_led() else Seats.OPEN
	elif is_instance_valid(hud) and hud.villain_desk != null:
		var name := seats.villain_name()
		if hud.villain_desk.phone != name:
			hud.villain_desk.phone = name
			hud.refresh()


## A phone takes the villain, or gives him back to the PC.
func _lead(phone: Phones.Phone) -> void:
	var mine := seats.villain_player() == phone
	seats.lead(0 if mine else phone.number)
	if mine and seats.only_villain():
		_sit_down()
	_play()
	settle_villain()


func invalidate() -> void:
	_due = true
	_offers.clear()
	_shared.clear()


# ---------------------------------------------------------------- once a frame

## Whether a window at the PC lies over everything, and what else changes without a word.
func check_dialog() -> void:
	var blocked := false
	if is_instance_valid(selection):
		blocked = selection.covered() or is_instance_valid(selection._gallery) or _window_in(selection)
	elif is_instance_valid(hud):
		blocked = _window_in(hud) or _over_table()
	var scene := [selection != null and MenuPage.at_home(selection), is_instance_valid(selection) and selection.screen.helpers.dealing(), code_shown, is_instance_valid(hud) and hud._overlay.visible and hud._overlay.next_button != null]
	if blocked != _blocked or scene != _scene:
		_blocked = blocked
		_scene = scene
		invalidate()


static func _window_in(parent: Node) -> bool:
	return parent.get_children().any(func(child: Node) -> bool: return (child is Window or child is CampaignMenu) and child.visible)


## As Hud.covered(), but the end of the match is no window.
func _over_table() -> bool:
	return hud.get_children().any(func(node: Node) -> bool:
		return node is Control and node not in [hud.banner, hud._overlay] and node.visible and node.mouse_filter == Control.MOUSE_FILTER_STOP)


## Tells every phone what has changed for it.
func tell() -> void:
	if not _due:
		return
	_due = false
	settle_villain()
	if is_instance_valid(selection):
		menu.make_room(selection)
		if couch != null:
			couch.show_guests(menu.guests(selection) if remote and not selection._choosing_foe else {})
	for phone in phones.here():
		var state := state_of(phone)
		if state.has("list"):
			_send_list(phone, state.list)
		var text := JSON.stringify(state)
		var told := [phone.line.get_instance_id(), text]
		if _told.get(phone.number) != told:
			_told[phone.number] = told
			phone.line.say(text)


func state_of(phone: Phones.Phone) -> Dictionary:
	var state := _page(phone)
	state.t = "state"
	state.me = phone.number
	state.phones = phones.all.map(func(p: Phones.Phone) -> Array: return [p.number, p.here()])
	var faces := {}
	faces.merge(menu.table.faces)
	faces.merge(table.table.faces)
	state.faces = faces if state.page == "match" else {state.get("fig", ""): faces.get(state.get("fig", ""))} if state.has("fig") else {}
	if state.page == "team":
		for seat: Dictionary in state.seats:
			if seat.has("fig"):
				state.faces[seat.fig] = faces[seat.fig]
	return state


func _page(phone: Phones.Phone) -> Dictionary:
	var offers := {}
	_offers[phone.number] = offers
	var offer := func(name: String, action: Callable) -> void: offers[name] = action
	if not phone.ready:
		return {"page": "hello"}
	if code_shown:
		offer.call("code/off", code_wanted.emit.bind(false))
		return {"page": "code"}
	if _blocked:
		return _paused(offer)
	if is_instance_valid(selection):
		offer.call("code", code_wanted.emit.bind(true))
		return menu.state(phone, selection, offer)
	if is_instance_valid(hud) and hud.game != null and not hud.game.heroes.is_empty():
		if _shared.is_empty():
			_shared = table.table.state(hud.game)
		var state := table.state(phone, hud, playback, _shared, offer)
		_menu(phone, state, offer)
		return state
	return {"page": "loading"}


func _paused(offer: Callable) -> Dictionary:
	# A lobby with friends is not left by a phone.
	var lobby := is_instance_valid(selection) and selection.has_node("MainMenu/OnlineLobby")
	if not lobby:
		offer.call("close", _escape)
	return {"page": "paused", "close": "" if lobby else "close"}


static func _escape() -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.physical_keycode = KEY_ESCAPE
		key.pressed = down
		Input.parse_input_event(key)


## What the menu of a phone can do in a match.
func _menu(phone: Phones.Phone, state: Dictionary, offer: Callable) -> void:
	var g := hud.game
	state.menu = []
	if state.mode != "end":
		if hud.bot_switch.offered() and not (state.own as Array).is_empty():
			state.menu.append("bot")
			state.bot = (state.own as Array).all(func(i: int) -> bool: return i in g.bot_heroes)
			offer.call("bot", _toggle_bot.bind(state.own, not state.bot))
		if g.super_villain != null:
			state.menu.append("lead")
			offer.call("lead", _lead.bind(phone))
		if not g.training_mode() and not g.tutorial_mode() and not _online():
			state.menu.append("save")
		if not _online():
			state.menu.append("again")
			offer.call("again", hud.emit_signal.call_deferred.bind("restart_requested"))
		state.menu.append("menu")
		offer.call("menu", hud.emit_signal.call_deferred.bind("menu_requested"))
	elif "team" in state.leave:
		offer.call("team", func() -> void:
			_to_team = true
			hud.emit_signal.call_deferred("menu_requested"))
	offer.call("code", code_wanted.emit.bind(true))


func _online() -> bool:
	return not hud.game.away_heroes.is_empty() or not hud.game.away_questions.is_empty()


func _toggle_bot(own: Array, on: bool) -> void:
	var bots: Array = hud.game.bot_heroes.filter(func(i: int) -> bool: return i not in own)
	hud.bot_switch.give(bots + own if on else bots)


## Everybody to choose from is only sent once, and again when something about it changes.
func _send_list(phone: Phones.Phone, kind: String) -> void:
	var key := [kind, selection._catalog.favorites, selection._hidden_heroes, selection._banned_heroes, selection._count if kind == "villain" else 0, selection.villain_led()]
	var stamp := var_to_str(key).sha256_text()
	if not _lists.has(kind) or _lists[kind][0] != stamp:
		_lists[kind] = [stamp, JSON.stringify({"t": "list", "kind": kind, "items": menu.list(selection, kind)})]
	var listed := [phone.line.get_instance_id(), stamp]
	if _listed.get([phone.number, kind]) != listed:
		_listed[[phone.number, kind]] = listed
		phone.line.say(_lists[kind][1])


# ---------------------------------------------------------------- what a phone says

func hear(phone: Phones.Phone, text: String) -> void:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return
	var said: Dictionary = json.data
	var word := _word(said, "k")
	match _word(said, "t"):
		"hi":
			phone.line.say('{"t":"hi"}')
		"ready":
			phone.ready = true
			_due = true
			if phones.here().all(func(p: Phones.Phone) -> bool: return p.ready):
				code_wanted.emit(false)
		"do":
			if not act(phone, word):
				phone.line.say('{"t":"no"}')
		"save":
			if is_instance_valid(hud) and not hud.game.training_mode():
				phone.line.say(JSON.stringify({"t": "note", "text": hud.save_game().text}))
		"log":
			if is_instance_valid(hud):
				phone.line.say(JSON.stringify({"t": "log", "turns": table.table.story(hud.game), "faces": table.table.faces}))
		"look", "pick", "place", "foe", "star":
			_choose(phone, said, word)
		"lift", "aim", "view", "turn":
			if couch != null and _is_on_turn(phone):
				couch.hear(said, word, table, hud)
		"mood":
			_mood(phone, int(_number(said, "n", 0, MatchPage.MOODS.size() - 1)))


static func _word(said: Dictionary, field: String) -> String:
	var word: Variant = said.get(field, "")
	return (word as String).left(160) if word is String else ""


static func _number(said: Dictionary, field: String, low: float, high: float) -> float:
	var number: Variant = said.get(field, low)
	return clampf(number, low, high) if (number is float or number is int) and is_finite(number) else low


## Does what `name` stands for, if this phone may do that now.
func act(phone: Phones.Phone, name: String) -> bool:
	check_dialog()
	# If something has changed just now, first comes what may be done after that.
	tell()
	var action: Callable = _offers.get(phone.number, {}).get(name, Callable())
	if not action.is_valid() or (is_instance_valid(selection) and selection._launching):
		return false
	invalidate()
	if couch != null:
		couch.done(name)
	action.call()
	return true


func _choose(phone: Phones.Phone, said: Dictionary, word: String) -> void:
	if not is_instance_valid(selection) or _blocked or MenuPage.at_home(selection):
		return
	var kind := "villain" if selection._choosing_foe else "hero"
	var known: bool = word in selection.standing(kind)
	match _word(said, "t"):
		"look":
			menu.looks[phone.number] = word if known else ""
			_due = true
			if couch != null:
				couch.look_at_one(word if known else "")
		"pick":
			if not known or not menu.pick(phone, selection, word):
				phone.line.say('{"t":"no"}')
		"place":
			menu.at_place(phone, selection, word, int(_number(said, "i", 0, 3)))
		"foe":
			menu.choose_foe(phone, selection, word)
		"star":
			if known:
				selection._favorite(kind, word)


## Only whose turn it is moves things on the TV.
func _is_on_turn(phone: Phones.Phone) -> bool:
	if not is_instance_valid(hud) or _blocked or code_shown:
		return false
	var g := hud.game
	var hero := g.decider()
	if g.pending.get("side", "") == "villain":
		return not g.locked() and seats.villain_player() == phone and not SuperVillain.secret(g.pending)
	return not g.locked() and not g.game_over and (seats.plays(phone, hero.index) if hero != null else not g.pending.is_empty())


func _mood(phone: Phones.Phone, number: int) -> void:
	if couch == null or not is_instance_valid(hud) or Time.get_ticks_msec() - int(_moods.get(phone.number, -MOOD_MS)) < MOOD_MS:
		return
	_moods[phone.number] = Time.get_ticks_msec()
	var own := seats.of_phone(phone)
	if own.is_empty():
		return
	var g := hud.game
	var hero: HeroState = g.active_hero() if g.active_hero() != null and g.active_hero().index in own else g.heroes[own[0]]
	couch.show_mood(hero, number)
