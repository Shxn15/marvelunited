class_name SuperVillain
extends RefCounted
## Super Villain mode of Spider-Geddon: one player leads the villain. He plays every Master Plan out of
## a hand of two and may add one of his three Super Villain cards per turn (SuperVillainCards); every
## hero has a Super Hero card (SuperHeroCards). Only villains with "super_villain_tokens" on their
## dashboard fit. The choices of the setup lie in scenario.challenges.super_villain, all optional:
##   {"locations": [six ids], "start": index, "cards": [three ids], "hero_cards": {hero id: [ids]},
##    "tokens": {hero id: {symbol: n}}}
## His decisions carry "side": "villain" in GameState.pending; ties are up to the heroes, as always.

const KIND := "super_villain"
const HAND := 2
const DEALT := 4
const KEPT := 3
const DATA := "res://data/super_cards.json"
const BLIND := "super_villain_blind"
const CARD := "super_villain_card"

static var _data := {}

## Hidden from the heroes: his plans and his cards.
var hand: Array = []
var cards: Array = []
## Hero index -> ids of his Super Hero cards.
var hero_cards := {}
## The Super Villain card that belongs to the plan being resolved.
var now := ""
## One of his cards per turn, and one Super Hero card per hero and turn.
var spent := false
var heroes_spent: Array = []
## Saw That Coming: no hero uses action tokens until the next villain turn.
var tokens_frozen := false
## Flexible Plans: how far he goes instead, -1 for what is printed.
var steps := -1
## Ids of the threats the heroes have cleared.
var cleared: Array = []


static func data(side := "") -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data if side.is_empty() else _data[side]


static func card(id: String) -> Dictionary:
	return data("villain").get(id, data("hero").get(id, {}))


static func title(id: String) -> String:
	return str(card(id).get("name", id))


static func chosen(scenario: Dictionary) -> bool:
	return scenario.get("challenges", {}).get(KIND) is Dictionary


static func fits(villain: Dictionary) -> bool:
	return not villain.get("super_villain_tokens", []).is_empty()


## Whether the heroes choose where he starts; some villains bring their own place.
static func start_open(villain: Dictionary) -> bool:
	return not villain.has("starting_location") and not villain.has("opposite_locations")


## Whether the open question shows what the heroes must not see.
static func secret(pending: Dictionary) -> bool:
	return pending.get("kind", "") in [KIND, BLIND, CARD]


## Six locations out of the pool, those that belong to him where they have to lie.
static func lay_out(villain: Dictionary, pool: Array, count := 6) -> Array:
	var ids := pool.duplicate()
	ids.shuffle()
	var own: Array = villain.get("opposite_locations", []) + ([villain.starting_location] if villain.has("starting_location") else [])
	for id: String in own:
		ids.erase(id)
	if villain.has("opposite_locations"):
		ids.push_front(own[0])
		ids.insert(3, own[1])
	if villain.has("starting_location"):
		ids.push_front(str(villain.starting_location))
	return ids.slice(0, count)


## The six locations laid out during the setup, [] where chance decides.
static func table(scenario: Dictionary) -> Array:
	return scenario.challenges[KIND].get("locations", []) if chosen(scenario) else []


## How many Super Hero cards every hero keeps.
static func hero_share(heroes: int) -> int:
	return 2 if heroes == 1 else 1


static func hero_deal(heroes: int) -> int:
	return 3 if heroes == 1 else heroes + 1


func setup(g: GameController) -> void:
	var settings: Dictionary = g.scenario.challenges[KIND]
	var mine: Array = data("villain").keys()
	g._shuffle(mine)
	cards = settings.get("cards", mine.slice(0, KEPT)).duplicate()
	var theirs: Array = data("hero").keys()
	g._shuffle(theirs)
	for h: HeroState in g.heroes:
		var own: Array = settings.get("hero_cards", {}).get(h.id, [])
		if own.is_empty():
			for i in hero_share(g.heroes.size()):
				own = own + [theirs.pop_back()]
		hero_cards[h.index] = own.duplicate()
	var tokens: Array = g.db.villains[g.villain.id].super_villain_tokens
	var given: Dictionary = settings.get("tokens", {})
	for i in tokens.size() if given.is_empty() else 0:
		g.heroes[i % g.heroes.size()].tokens[tokens[i]] += 1
	for h: HeroState in g.heroes:
		for symbol: String in given.get(h.id, {}):
			h.tokens[symbol] += int(given[h.id][symbol])
	for i in HAND:
		_draw(g)
	g.log_msg("Super Villain: %s wird von einem Spieler geführt. Die Helden starten mit %d Aktionsmarkern." % [g.villain.name, tokens.size()])


func _draw(g: GameController) -> void:
	if not g.villain.deck.is_empty():
		hand.append(g.villain.deck.draw())


## A question for the villain player.
static func decide(g: GameController, prompt: String, options: Array, answer: Callable, kind := "option", context := {}) -> void:
	g.ask(prompt, options, answer, null, kind, {"side":"villain"}.merged(context))


# ---------------------------------------------------------------- his turn

## Draws, then plays one plan of his hand, with one of his cards if he likes.
func play(g: GameController) -> void:
	spent = false
	heroes_spent.clear()
	tokens_frozen = false
	now = ""
	steps = -1
	g.plan_luck_hero = null
	_draw(g)
	if hand.is_empty():
		g._lose("%s hat alle Masterpläne überstanden." % g.villain.name)
		return
	var opening: bool = not g.storyline.any(func(entry: Dictionary) -> bool: return entry.type == "villain")
	var options := []
	for i in hand.size():
		var plan: MasterPlanCard = hand[i]
		if opening and plan.id != g.villain.first_card and hand.any(func(c: MasterPlanCard) -> bool: return c.id == g.villain.first_card):
			continue
		options.append({"label":plan.name, "value":{"plan":i, "card":""}, "art":plan.art, "details":plan.describe()})
		for id: String in cards if not g.skip_next_plan else []:
			if SuperVillainCards.fits_plan(g, self, id, plan):
				options.append({"label":"%s + %s" % [plan.name, title(id)], "value":{"plan":i, "card":id}, "art":plan.art, "details":str(card(id).text)})
	decide(g, "%s · Welchen Masterplan spielst du?" % g.villain.name, options, _use.bind(g), KIND)


func _use(choice: Dictionary, g: GameController) -> void:
	var plan: MasterPlanCard = hand.pop_at(int(choice.plan))
	now = str(choice.card)
	if not now.is_empty():
		take(g, now)
	VillainTurn.use_plan(g, plan)


## One of his cards leaves the game and everybody sees which.
func take(g: GameController, id: String) -> void:
	cards.erase(id)
	spent = true
	g.log_msg("  [color=#ff8a80]Super Villain · %s[/color] · %s" % [title(id), card(id).text])
	g.cue({"kind":"notice", "title":title(id), "message":str(card(id).text), "art":str(card(id).art), "stage":"SCHURKENKARTE"})


## A plan laid face down out of his hand, after he has drawn one.
func lay_blind(g: GameController, lay: Callable) -> void:
	_draw(g)
	if hand.is_empty():
		g._lose("%s hat alle Masterpläne überstanden." % g.villain.name)
		return
	var options := []
	for i in hand.size():
		options.append({"label":hand[i].name, "value":i, "art":hand[i].art, "details":hand[i].describe()})
	decide(g, "Welchen Masterplan legst du verdeckt an?", options, func(i: int) -> void: lay.call(hand.pop_at(i)), BLIND)


## After every hero turn, once the end-of-turn effect of the location is done.
func after_hero(g: GameController) -> void:
	spent = false
	heroes_spent.clear()
	var options := []
	for id: String in cards:
		if SuperVillainCards.fits_turn(g, self, id):
			options.append({"label":title(id), "value":id, "art":str(card(id).art), "details":str(card(id).text)})
	if options.is_empty():
		return
	options.append({"label":"Nichts ausspielen", "value":""})
	var answer := func(id: String) -> void:
		if not id.is_empty():
			take(g, id)
			SuperVillainCards.after_turn(g, self, id)
	decide(g, "Zugende der Helden · Spielst du eine Schurkenkarte?", options, answer, CARD)
