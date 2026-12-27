extends SceneTree
## Bot games against every opponent, seen as a phone would see them: every action and every answer has
## a name to tap, words to read and, where it is aimed at something, a thing that is really there.

const Bot := preload("res://tests/bot.gd")
const Media := preload("res://scripts/tv/media.gd")
const Phones := preload("res://scripts/tv/phones.gd")
const Seats := preload("res://scripts/tv/seats.gd")
const MatchPage := preload("res://scripts/tv/match_page.gd")
const MOST := 260

var page := MatchPage.new(Media.new(), Seats.new(Phones.new()))
var hud := Hud.new()
var db := ContentDB.new()
var offers := {}
var states := 0
## Kinds of answers there were.
var seen := {"places": 0, "cards": 0, "plain": 0, "hand": 0}


func _init() -> void:
	db.load_all()
	var original: Dictionary = db.scenario.duplicate(true)
	var heroes: Array = db.heroes.keys()
	var villains: Array = db.villains.keys()
	for v: int in villains.size():
		db.scenario = original.duplicate(true)
		db.scenario.villain = villains[v]
		db.scenario.heroes = range(2 + v % 3).map(func(i: int) -> String: return heroes[(v * 9 + i * 17) % heroes.size()])
		_play(300 + v)
	assert(states > 2000 and seen.values().min() > 20)
	hud.free()
	print("TV_PAGES_OK · %d states of %d opponents" % [states, villains.size()])
	quit()


func _play(number: int) -> void:
	var g := GameController.new()
	g.setup(db, number)
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 31
	for step in MOST:
		if g.game_over:
			break
		states += 1
		if not g.pending.is_empty():
			_check_question(g)
			g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
			continue
		var actions := g.get_actions()
		if g.phase == GameController.Phase.HERO_PLAY:
			_check_hand(g)
		else:
			_check_actions(g, actions)
		g.perform(Bot.choose(g, actions, rng))


func _offer(name: String, action: Callable) -> void:
	assert(action.is_valid() and not offers.has(name), "Every name stands for one thing")
	offers[name] = action


func _fresh(g: GameController) -> Dictionary:
	offers.clear()
	return {"stamp": page._stamp(g), "undo": "", "end": {}, "local": {}, "hand": []}


func _check_hand(g: GameController) -> void:
	var result := _fresh(g)
	page._hand(g, g.active_hero(), result)
	page._plays(g, hud, result, _offer)
	assert(offers.size() == g.active_hero().hand.size() and result.hand.all(func(c: Dictionary) -> bool: return c.has("k") and not str(c.img).is_empty()))
	for i: int in result.hand.size():
		assert(page.card_of(result.hand[i].k, g) == i)
	_check_table(g)


func _check_actions(g: GameController, actions: Array) -> void:
	var result := _fresh(g)
	page._acts(g, g.active_hero(), hud, result, _offer)
	var shared := _check_table(g)
	var place: Dictionary = shared.places[g.active_hero().location]
	var there: Array = (place.things + place.heads).filter(func(t: Dictionary) -> bool: return t.has("on")).map(func(t: Dictionary) -> String: return t.on)
	var ways: Array = result.more.duplicate()
	for symbol: String in result.keys:
		ways.append_array(result.keys[symbol].ways)
	for way: Dictionary in ways:
		assert(not str(way.name).is_empty() and offers.has(way.k) and page.actions.has(way.k))
		assert(way.on in ["", "place"] or way.on in there, "Somebody to aim at: %s of %s" % [way.on, there])
		if way.on == "place":
			assert(way.at in range(g.locations.size()) and way.cost > 0)
	var ends := int(not result.end.is_empty()) + int(not result.local.is_empty())
	assert(ways.size() + ends + int(result.get("special", {}).has("k")) == actions.size(), "Every action has its key")


func _check_table(g: GameController) -> Dictionary:
	var shared := page.table.state(g)
	for i: int in g.locations.size():
		var loc: LocationState = g.locations[i]
		# What a place does at the end of a turn stays a secret, on the phone as on the TV.
		assert(not shared.places[i].secret or (shared.places[i].end == "" and not shared.places[i].has("open")))
		assert(shared.places[i].secret == EndSecrets.hides(loc))
	var text := JSON.stringify(shared)
	assert(not text.contains("res://") and not text.contains("RefCounted") and not text.contains("initial_seed"))
	assert(shared.heroes.size() == g.heroes.size() and shared.missions.size() == g.missions.size())
	for one: Dictionary in shared.heroes + [shared.foe]:
		assert(page.table.faces.has(one.fig), "A phone knows where every face is")
	return shared


func _check_question(g: GameController) -> void:
	var result := _fresh(g)
	var hero := g.decider()
	if hero != null:
		page._hand(g, hero, result)
	page._ask(g, hud, result, _offer)
	var ask: Dictionary = result.ask
	var taken: Array = result.hand.filter(func(c: Dictionary) -> bool: return c.has("k"))
	var all: Array = ask.places + ask.cards + ask.plain + taken
	assert(not str(ask.title).is_empty() and all.size() == g.pending.options.size() and offers.size() == all.size())
	for answer: Dictionary in all:
		assert(offers.has(answer.k) and not str(answer.name).is_empty())
	for i: int in g.pending.options.size():
		var option: Dictionary = g.pending.options[i]
		assert(page.question.option_of(g, "q%d/%d" % [ask.n, i]) == i)
		# A card is shown as a card, never as "Angriff + Angriff" on a key.
		if option.get("card") is HeroCard or option.has("card_index"):
			assert(not ask.plain.any(func(p: Dictionary) -> bool: return p.k == "q%d/%d" % [ask.n, i]), g.pending.prompt)
	assert(page.question.option_of(g, "q%d/0" % (int(ask.n) - 1)) == -1, "A late tap never answers the next question")
	seen.places += ask.places.size()
	seen.cards += ask.cards.size()
	seen.plain += ask.plain.size()
	seen.hand += taken.size()
