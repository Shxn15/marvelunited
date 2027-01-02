extends RefCounted
## A running match as one phone sees it: what it may do now, on keys that always have the same place,
## and with the targets for each of them. Everything it may do is offered under a name; the phone
## only ever sends such a name back (controller_view.gd).

const Media := preload("res://scripts/tv/media.gd")
const Phones := preload("res://scripts/tv/phones.gd")
const Seats := preload("res://scripts/tv/seats.gd")
const TablePage := preload("res://scripts/tv/table_page.gd")
const QuestionPage := preload("res://scripts/tv/question_page.gd")
const SchemePage := preload("res://scripts/tv/scheme_page.gd")
const EndScreen := preload("res://scripts/view/end/end_screen.gd")
const KEYS := [Sym.HEROIC, Sym.MOVE, Sym.WILD, Sym.ATTACK]
## The four faces: by the symbol that all cards with the same picture share.
const MOODS := [Sym.HEROIC, Sym.WILD, Sym.ATTACK, Sym.MOVE]
const MANY := {Sym.MOVE: "Bewegungen", Sym.ATTACK: "Angriffe", Sym.HEROIC: "Heldentaten", Sym.WILD: "Joker"}

var table: TablePage
var question: QuestionPage
## Name of what a phone may do -> what it is for the rules, for the marks on the TV (couch.gd).
var actions := {}
var _media: Media
var _seats: Seats
## The previews of the cards in the hand, made once for a hand.
var _gives := {}
var _gives_for := []


func _init(media: Media, seats: Seats) -> void:
	_media = media
	_seats = seats
	table = TablePage.new(media)
	question = QuestionPage.new(media, table)


## `offer`: func(name, action). `shared`: what all phones see, once per change (table_page.gd).
func state(phone: Phones.Phone, hud: Hud, playback: BoardPlayback, shared: Dictionary, offer: Callable) -> Dictionary:
	var g := hud.game
	var own := _seats.of_phone(phone)
	var result := {"page": "match", "mode": "wait", "own": own, "table": shared, "undo": "", "end": {}, "local": {}, "skip": "",
		"alone": not _seats.shared, "stamp": _stamp(g)}
	if g.game_over and not g.waiting and not g.spectator:
		return _ending(g, hud, result, offer)
	var leads := _seats.villain_player() == phone
	if leads:
		result.lead = true
		result.plot = SchemePage.plot(g, _media)
	elif g.super_villain != null and not own.is_empty():
		result.aid = SchemePage.aid(g, own, _media)
	if own.is_empty() and not leads and not g.spectator and not g.heroes.is_empty():
		return _free_seats(phone, g, hud, result, offer)
	var decider := g.decider()
	if g.pending.get("side", "") == "villain":
		return _villain_side(phone, hud, playback, result, offer)
	var mine := decider != null and _seats.plays(phone, decider.index) and not g.locked()
	# Between the turns everybody may answer.
	if decider == null and not g.pending.is_empty() and not g.locked() and not own.is_empty():
		mine = true
	_who(g, phone, decider, result)
	var hero := decider if mine and decider != null else _next_own(g, own)
	if hero != null:
		result.hero = {"i": hero.index, "bot": hero.index in g.bot_heroes, "for": _seats.stands_in(phone, hero.index)}
		result.moods = _moods(g, hero)
		_hand(g, hero, result)
	if not mine or decider == null and g.pending.is_empty():
		_waiting(g, own, hud, playback, result, offer)
		return result
	if g.waiting:
		# His own action still shows: the page stays, only nothing can be done.
		result.busy = true
	if not g.pending.is_empty():
		_ask(g, hud, result, offer)
	elif g.phase == GameController.Phase.HERO_PLAY:
		result.mode = "play"
		_plays(g, hud, result, offer)
	else:
		result.mode = "act"
		_acts(g, decider, hud, result, offer)
	if result.get("busy", false):
		_waiting(g, own, hud, playback, result, offer, false)
	return result


## Super Villain: a decision of the villain. What he holds only his own phone gets to see.
func _villain_side(phone: Phones.Phone, hud: Hud, playback: BoardPlayback, result: Dictionary, offer: Callable) -> Dictionary:
	var g := hud.game
	var own: Array = result.own
	_who(g, phone, null, result)
	var hero := _next_own(g, own)
	if hero != null:
		result.hero = {"i": hero.index, "bot": hero.index in g.bot_heroes, "for": _seats.stands_in(phone, hero.index)}
		result.moods = _moods(g, hero)
		_hand(g, hero, result)
	if not result.has("lead") or g.waiting or g.locked():
		if not result.has("lead"):
			result.turn.by = _seats.villain_name() if _seats.villain_player() != null else "AM PC"
		_waiting(g, own, hud, playback, result, offer)
	elif SuperVillain.secret(g.pending):
		result.mode = "scheme"
		result.scheme = SchemePage.asked(g, _media, question.number(g), func(k: String, option: int) -> void: offer.call(k, hud.choose_option.bind(option)))
		# Others play with this phone as well: they must not see it by accident.
		result.scheme.veil = not own.is_empty()
	else:
		_ask(g, hud, result, offer)
	return result


## Everything a phone names belongs to this turn of this hero.
func _stamp(g: GameController) -> String:
	return "%d.%d" % [g.storyline.size(), g.current_hero]


## Who has to decide: "" for this phone, or the name of somebody else.
func _who(g: GameController, phone: Phones.Phone, decider: HeroState, result: Dictionary) -> void:
	var foe := g.phase in [GameController.Phase.VILLAIN, GameController.Phase.SENTINEL] or decider == null
	var turn := {"foe": foe, "i": -1 if decider == null else decider.index, "by": ""}
	if g.spectator:
		turn.by = "WIEDERHOLUNG"
	elif decider != null and decider.index in g.bot_heroes:
		turn.by = "BOT"
	elif not g.away_player().is_empty():
		turn.by = g.away_player()
	elif decider != null and not _seats.plays(phone, decider.index):
		turn.by = _seats.name_of(decider.index)
	result.turn = turn


## The hero of this phone whose turn comes next.
func _next_own(g: GameController, own: Array) -> HeroState:
	for step in g.heroes.size():
		var hero: HeroState = g.heroes[posmod(g.current_hero + step * g.turn_direction, g.heroes.size())]
		if hero.index in own and not hero.eliminated:
			return hero
	return null


func _waiting(g: GameController, own: Array, hud: Hud, playback: BoardPlayback, result: Dictionary, offer: Callable, mode := true) -> void:
	if mode:
		result.mode = "watch" if g.spectator else "villain" if result.turn.foe else "wait"
	if is_instance_valid(playback) and playback.can_skip() and g.pending.is_empty():
		result.skip = "skip"
		offer.call("skip", playback.skip_step)
		if is_instance_valid(playback.opening):
			result.mode = "opening"
	if g.bot_decides() and hud.bot_switch.offered():
		var hero := g.decider()
		if hero != null and hero.index in own:
			result.back = "mine"
			offer.call("mine", hud.bot_switch.take_over)


# ---------------------------------------------------------------- the hand

func _hand(g: GameController, hero: HeroState, result: Dictionary) -> void:
	result.hand = []
	for card: HeroCard in hero.hand:
		result.hand.append({"img": _media.card(card), "id": card.id, "name": card.name, "text": card.special_text, "sym": card.symbols})
	# What the others hold, so that their pictures are there in time.
	result.soon = []
	for other: HeroState in g.heroes:
		if other != hero and _seats.at.get(other.index) == _seats.at.get(hero.index):
			for card: HeroCard in other.hand:
				result.soon.append(_media.card(card))


func _plays(g: GameController, hud: Hud, result: Dictionary, offer: Callable) -> void:
	var hand: Array = g.active_hero().hand
	var now := [_stamp(g), hand.duplicate(), g.log_lines.size()]
	if now != _gives_for:
		_gives_for = now
		_gives.clear()
		for i: int in hand.size():
			_gives[i] = PlayPreview.preview(g, i)
	for i: int in result.hand.size():
		var card: Dictionary = result.hand[i]
		var preview: Dictionary = _gives.get(i, {})
		if preview.is_empty() or result.get("busy", false):
			continue
		card.k = "%s/play/%d" % [result.stamp, i]
		card.gives = {}
		for symbol: String in preview.pool:
			if int(preview.pool[symbol]) > 0:
				card.gives[symbol] = preview.pool[symbol]
		if preview.facedown:
			card.down = true
		if preview.ignore_one:
			card.minus = true
		card.usable = PlayPreview.usable_symbols(preview.actions)
		offer.call(card.k, hud._play_index.bind(i))


# ---------------------------------------------------------------- the actions

func _acts(g: GameController, hero: HeroState, hud: Hud, result: Dictionary, offer: Callable) -> void:
	var keys := {}
	var spent: Dictionary = g.turn.get("spent", {})
	for symbol: String in KEYS:
		keys[symbol] = {"have": g.remaining(symbol), "spent": int(spent.get(symbol, 0)), "ways": []}
	result.keys = keys
	result.more = []
	var played: HeroCard = g.turn.get("card")
	if played != null and played.has_special() and not g.turn.get("entry", {}).get("facedown", false) and not g.turn.get("special_used", true):
		result.special = {"name": played.name, "text": played.special_text, "why": g.special_unavailable_reason()}
	actions.clear()
	if TurnUndo.can_undo(g) and WipSettings.enabled(WipSettings.UNDO):
		result.undo = "undo"
		offer.call("undo", hud.undo_last)
	var joker := g.remaining(Sym.WILD) > 0
	for action: Dictionary in g.get_actions():
		var k := "%s/%s" % [result.stamp, _name(action)]
		match str(action.kind):
			"end_turn":
				_end(g, action, k, result)
				offer.call(k, g.perform.bind(action))
				continue
			"special":
				result.special.k = k
				offer.call(k, g.perform.bind(action))
				continue
		var symbol := ActionArt.action_symbol(action)
		var way := {"k": k, "name": title_of(g, action), "on": target_of(g, hero, action), "cost": int(action.get("cost", 1))}
		if action.kind == "move":
			way.at = int(action.to)
		elif way.on.is_empty():
			way.note = _note_of(action)
		actions[k] = action
		offer.call(k, g.perform.bind(action))
		if symbol in Sym.ACTIONS and joker:
			var wild := action.duplicate()
			wild.use_wild = true
			way.w = k + "/w"
			actions[way.w] = wild
			offer.call(way.w, g.perform.bind(wild))
		if keys.has(symbol):
			keys[symbol].ways.append(way)
		else:
			result.more.append(way)


## The fields that tell an action from the others (HeroActions.IDENTITY).
static func _name(action: Dictionary) -> String:
	var parts := PackedStringArray([str(action.kind)])
	for field: String in HeroActions.IDENTITY:
		if action.has(field):
			parts.append(str(action[field]))
	return "/".join(parts)


func _end(g: GameController, action: Dictionary, k: String, result: Dictionary) -> void:
	if action.use_location:
		var loc: LocationState = g.locations[g.active_hero().location]
		result.local = {"k": k, "name": loc.name, "text": loc.end_of_turn_text}
	else:
		result.end = {"k": k, "left": _left(g), "must": str(action.label).contains("Pflicht")}


## "2 Bewegungen + 1 Angriff" that are still good for something, "" if nothing is.
static func _left(g: GameController) -> String:
	if not WipSettings.enabled(WipSettings.END_WARNING):
		return ""
	var left := TargetHints.unused(g)
	var parts := PackedStringArray()
	for symbol: String in Sym.ALL:
		if left.has(symbol):
			parts.append("%d %s" % [left[symbol], Sym.label(symbol) if int(left[symbol]) == 1 else MANY[symbol]])
	if left.has("special"):
		parts.append("Spezial")
	return " + ".join(parts)


## The card in the hand that a name means, -1 if it means none of them now.
func card_of(k: String, g: GameController) -> int:
	var option := question.option_of(g, k)
	if option >= 0:
		return int(g.pending.options[option].get("card_index", -1)) if option < g.pending.options.size() else -1
	return int(k.get_slice("/", 2)) if k.begins_with(_stamp(g) + "/play/") and g.pending.is_empty() else -1


## What an action is aimed at, in the words of table_page.gd: "slot/2", "threat", "villain" …
static func target_of(g: GameController, hero: HeroState, action: Dictionary) -> String:
	var loc: LocationState = g.locations[hero.location]
	match str(action.kind):
		"move": return "place"
		"attack_thug": return "slot/%d" % int(action.get("slot", loc.find_token(Sym.THUG)))
		"rescue": return "slot/%d" % loc.find_token(Sym.CIVILIAN)
		"attack_villain", "heroic_hit", "free_hostage": return "villain"
		"threat": return "threat"
		"reveal_threat": return "hidden"
		"clear_crisis": return "crisis"
		"weak_spot", "six_attack": return "six/" + str(action.id)
		"attack_companion": return "companion/" + str(action.id)
		"attack_rider":
			var riders: Array = g.riders.at(hero.location)
			return "rider/" + str(riders[0].id) if riders.size() == 1 else ""
	return ""


## What is hit, in a word; for all others what the label begins with, such as "Pyrogenesis".
static func title_of(g: GameController, action: Dictionary) -> String:
	var loc: LocationState = g.locations[int(action.get("location", g.active_hero().location))]
	match str(action.kind):
		"move": return g.locations[int(action.to)].name
		"attack_thug": return Sym.label(loc.tokens[action.slot] if int(action.get("slot", -1)) in range(loc.tokens.size()) else Sym.THUG)
		"rescue": return Sym.label(Sym.CIVILIAN)
		"attack_villain", "heroic_hit": return g.villain.name
		"free_hostage": return "Entführten retten"
		"threat": return loc.threat.name
		"clear_crisis": return "Krise"
		"weak_spot", "six_attack": return g.six.members[action.id].name
	return str(action.name) if action.has("name") else str(action.label).get_slice(" · ", 0)


## What the label goes on to say about something out of the ordinary, "" for all others.
static func _note_of(action: Dictionary) -> String:
	return str(action.label).get_slice(" · ", 1) if not action.has("name") and str(action.label).contains(" · ") else ""


# ---------------------------------------------------------------- questions

func _ask(g: GameController, hud: Hud, result: Dictionary, offer: Callable) -> void:
	var ask := question.state(g, hud, offer)
	result.ask = ask
	result.mode = "ask"
	if ask.has("hand"):
		result.mode = "discard" if ask.kind == "discard" else "pick"
		for index: int in ask.hand:
			result.hand[index].k = ask.hand[index]
		ask.erase("hand")
	if ask.kind == "discard":
		var outlook := HeroDamage.discard_outlook(g)
		ask.step = int(outlook.get("step", 1))
		ask.steps = int(outlook.get("steps", 1))
		ask.out = bool(outlook.get("knock_out", false))


# ---------------------------------------------------------------- around the match

## Nobody sits at this phone yet: it takes a hero from the bot or from another phone.
func _free_seats(phone: Phones.Phone, g: GameController, hud: Hud, result: Dictionary, offer: Callable) -> Dictionary:
	result.mode = "seat"
	result.seats = []
	for hero: HeroState in g.heroes:
		if hero.eliminated or g.away_heroes.has(hero.index):
			continue
		var k := "sit/%d" % hero.index
		result.seats.append({"k": k, "i": hero.index, "by": _seats.name_of(hero.index)})
		offer.call(k, func() -> void:
			_seats.take(phone, hero.index)
			hud.bot_switch.give(g.bot_heroes.filter(func(i: int) -> bool: return i != hero.index)))
	return result


func _ending(g: GameController, hud: Hud, result: Dictionary, offer: Callable) -> Dictionary:
	result.mode = "end"
	result.won = g.won or not g.score.is_empty() or (g.prelude != null and g.prelude.finished)
	result.title = _headline(g)
	result.why = g.game_over_reason
	if not g.score.is_empty():
		result.why = g.score_rank()
	var screen: EndScreen = hud._overlay
	var next: Button = screen.next_button
	result.leave = []
	if not screen.visible or next == null:
		return result
	if not next.disabled:
		result.next = next.text.trim_suffix("»").strip_edges().replace("NOCHMAL SPIELEN", "REVANCHE")
		offer.call("next", next.pressed.emit)
	# In the tutorial and the training there is only one way on.
	var menu := screen.find_child("MainMenu", true, false) as Button
	if menu != null and menu.visible:
		result.leave.append("menu")
		offer.call("menu", hud.emit_signal.call_deferred.bind("menu_requested"))
		# Friends far away and a campaign keep their team.
		if g.away_heroes.is_empty() and not g.gauntlet.enabled and not PhoenixCampaign.active(g):
			result.leave.append("team")
	return result


## As on the end screen of the PC (EndScreen._title()).
static func _headline(g: GameController) -> String:
	if g.prelude != null and g.prelude.finished:
		return "VORSPIEL BEENDET"
	if not g.score.is_empty():
		return "%d PUNKTE" % g.points()
	var last := g.gauntlet.enabled and not g.gauntlet.can_continue() or PhoenixCampaign.active(g) and PhoenixCampaign.checkpoint(g).is_empty()
	return ("KAMPAGNE " if last else "") + (("GEWONNEN" if last else "SIEG!") if g.won else ("VERLOREN" if last else "NIEDERLAGE"))


## Four faces of a hero for the reactions, one for each word.
func _moods(g: GameController, hero: HeroState) -> Array:
	var found := []
	for symbol: String in MOODS:
		found.append(_media.mood(hero.id, mood_art(g.db, hero.id, symbol)))
	return found


## The picture he has on his cards with this symbol, best one without a text over it.
static func mood_art(db: ContentDB, id: String, symbol: String) -> String:
	var best := ""
	var points := -1
	for card: Dictionary in db.heroes.get(id, {}).get("deck", []):
		var symbols: Array = card.get("symbols", [])
		var worth := 2 * int(not symbols.is_empty() and symbols[0] == symbol) + 2 * int(symbols.count(symbol) == symbols.size()) + int(not card.has("special"))
		if worth > points and not str(card.get("art", "")).is_empty():
			points = worth
			best = card.art
	return best
