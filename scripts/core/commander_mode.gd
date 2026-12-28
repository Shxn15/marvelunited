class_name CommanderMode
extends RefCounted
## Commander, the solo mode of Spider-Geddon: one hero on the table, a deck of twelve special cards
## of four supporting heroes, two of them always face up (`display`), and Battle Plans for up to two
## points (BattlePlans). The settings lie in scenario.challenges.commander:
##   {"helpers": [{"hero": id, "cards": [three card ids]}, … four], "plans": [ids of the plans]}
## The villain plays as against two heroes (GameState.team_count).

const HELPERS := 4
const CARDS := 3
const SHOWN := 2
const TOKENS_KEPT := 3
const TEAM := 2
const KIND := "commander"

var deck: Deck
var display: Array = []
var plans: Array = []
## The supporting heroes as owners of their cards in the storyline: {id: HeroState}; never on the table.
var helpers := {}
## The hero turn right after a villain turn is always a regular one.
var after_villain := true
## What the Battle Plans have already done in this turn, and for this damage.
var used := {}


static func chosen(scenario: Dictionary) -> bool:
	return scenario.get("challenges", {}).get(KIND) is Dictionary


## The cards of a hero that may join the supporting deck.
static func fitting(definition: Dictionary) -> Array:
	return definition.deck.filter(func(card: Dictionary) -> bool: return card.has("special") and not card.get("starting_hand", false))


static func can_help(definition: Dictionary) -> bool:
	return fitting(definition).size() >= CARDS


## What stands in the way of these settings with this main hero, "" when nothing does.
static func problem(db: ContentDB, settings: Dictionary, main: String) -> String:
	var seen := [main]
	var team: Array = settings.get("helpers", [])
	if team.size() != HELPERS:
		return "Es fehlen Helfer."
	for helper: Dictionary in team:
		var id := str(helper.get("hero", ""))
		if not db.heroes.has(id) or id in seen:
			return "Ein Helfer fehlt oder ist doppelt."
		seen.append(id)
		var allowed := fitting(db.heroes[id]).map(func(card: Dictionary) -> String: return card.id)
		var picked: Array = helper.get("cards", [])
		if picked.size() != CARDS or picked.any(func(card: String) -> bool: return card not in allowed or picked.count(card) > 1):
			return "%s braucht noch Karten." % db.heroes[id].name
	return "" if BattlePlans.cost(settings.get("plans", [])) <= BattlePlans.BUDGET else "Zu viele Kampfpläne."


func setup(g: GameController) -> void:
	var settings: Dictionary = g.scenario.challenges[KIND]
	plans = settings.get("plans", []).duplicate()
	var cards := []
	for helper: Dictionary in settings.helpers:
		var state := HeroState.from_dict(g.db.heroes[helper.hero], -1)
		cards.append_array(state.deck.cards.filter(func(card: HeroCard) -> bool: return card.id in helper.cards))
		state.deck = Deck.new()
		state.location = -1
		helpers[state.id] = state
	deck = Deck.new(cards)
	deck.shuffle(g.rng)
	_refill()
	g.log_msg("Commander: %s spielt mit %d Helferkarten von %s." % [g.heroes[0].name, cards.size(), ", ".join(helpers.values().map(func(h: HeroState) -> String: return h.name))])


func _refill() -> void:
	while display.size() < SHOWN and not deck.is_empty():
		display.append(deck.draw())


## Whether the turn may start with a supporting card.
func offers(g: GameController) -> bool:
	var h := g.active_hero()
	return not after_villain and not display.is_empty() and not h.random_next and not g.forced_pick.has(h)


## Instead of the draw: draw and play a card of one's own, or play one of the two on display.
func start_turn(g: GameController) -> void:
	used.clear()
	var h := g.active_hero()
	if not offers(g):
		HeroTurn.draw_card(g)
		return
	if h.ko:
		h.ko = false
		var n := h.draw_cards(maxi(0, int(g.scenario.get("ko_draw", 4)) - 1 - h.hand.size()))
		g.log_msg("  %s steht wieder auf und zieht %d Karte(n)." % [h.name, n])
	var options := []
	if not (h.hand.is_empty() and h.deck.is_empty()):
		options.append({"label":"Karte ziehen", "value":-1})
	for i in display.size():
		var card: HeroCard = display[i]
		options.append({"label":"%s · %s" % [helpers[card.owner_id].name, card.name], "value":i, "card":card, "details":card.describe()})
	g.phase = GameController.Phase.HERO_PLAY
	g.ask("Karte ziehen oder Helferkarte spielen?", options, _begin.bind(g), h, KIND)


func _begin(i: int, g: GameController) -> void:
	if i < 0:
		HeroTurn.draw_card(g)
		return
	var h := g.active_hero()
	g.phase = GameController.Phase.HERO_PLAY
	var loc: LocationState = g.locations[h.location]
	g.turn["no_sharing"] = loc.has_passive("no_sharing")
	if HeroTurn._starts_on_threat(loc) and not g.villain.threats_before_draw:
		g._add_steps([g._trigger_threat.bind(loc)])
	g._add_steps([_play.bind(g, i)])


## "As if the card belonged to the main hero", until the end of the turn.
func _play(g: GameController, i: int) -> void:
	if g.active_hero().ko or i >= display.size():
		return
	var card: HeroCard = display.pop_at(i)
	var gives := func(forfeit: String) -> void:
		HeroTurn.put_down(g, card, {"helper":helpers[card.owner_id], "forfeit":forfeit})
		BattlePlans.played(g, self, card, forfeit)
	var options := BattlePlans.forfeits(g, self)
	if options.is_empty():
		gives.call("")
		return
	options.push_front({"label":"Karte normal nutzen", "value":""})
	g.ask("%s · Karte nutzen oder verzichten?" % card.name, options, gives, g.active_hero(), "option")


## Before the next turn of anybody: the card goes over to its owner, the display is filled up and
## no more than three action tokens stay.
func end_turn(g: GameController) -> void:
	var entry: Dictionary = g.turn.get("entry", {})
	if entry.has("helper"):
		entry.hero = entry.helper
	after_villain = false
	_refill()
	g._add_steps([_keep_tokens.bind(g)])


func _keep_tokens(g: GameController) -> void:
	var h: HeroState = g.heroes[0]
	if h.total_tokens() <= TOKENS_KEPT or h.eliminated:
		return
	var options := []
	for symbol: String in Sym.ALL:
		if int(h.tokens.get(symbol, 0)) > 0:
			options.append({"label":"1 %s-Marker" % Sym.label(symbol), "value":symbol})
	var drop := func(symbol: String) -> void:
		h.tokens[symbol] -= 1
		g.log_msg("  %s legt 1 %s-Marker ab." % [h.name, Sym.label(symbol)])
		_keep_tokens(g)
	g.ask("Höchstens %d Aktionsmarker · Welchen legst du ab?" % TOKENS_KEPT, options, drop, h, "token")


func villain_done(g: GameController) -> void:
	after_villain = true
	BattlePlans.villain_done(g, self)


## Without a card on the hand, in the deck and on display the match is lost.
func stuck(g: GameController) -> bool:
	return not offers(g)
