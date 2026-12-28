extends RefCounted
## S.H.I.E.L.D. solo mode (official rules): one player coordinates three heroes.
## The three decks are shuffled into one Hero deck; the hand (5 cards at setup),
## the deck and the action tokens belong to the player, so the heroes share the
## very same Array, Deck and Dictionary. Each turn the player plays a card of any
## hero; that hero is the active hero for the turn and benefits from the symbols
## of the previous card as usual. A knock-out of any hero loses the match.

const HEROES := 3
const STARTING_HAND := 5
## Name shown while no hero is chosen for the turn yet.
const TITLE := "S.H.I.E.L.D."


static func enabled(g: GameState) -> bool:
	return g.solo_mode()


## The challenge switch in a scenario (before a match exists).
static func chosen(scenario: Dictionary) -> bool:
	return bool(scenario.get("solo", false)) or bool(scenario.get("challenges", {}).get("solo", false))


## After the heroes were created (decks prepared, not drawn): one deck, one hand.
static func setup(g: GameController) -> void:
	var cards: Array = []
	for h: HeroState in g.heroes:
		cards.append_array(h.deck.cards)
	var deck := Deck.new(cards)
	deck.shuffle(g.rng)
	# Starting Hand cards of all three heroes are in the opening hand.
	var first: Array = deck.cards.filter(func(c: HeroCard) -> bool: return c.starting_hand)
	var last: Array = deck.cards.filter(func(c: HeroCard) -> bool: return c.bottom_of_deck)
	deck.cards = first + deck.cards.filter(func(c: HeroCard) -> bool: return not c.starting_hand and not c.bottom_of_deck) + last
	var hand: Array = []
	var tokens: Dictionary = g.heroes[0].tokens
	for h: HeroState in g.heroes:
		h.deck = deck
		h.hand = hand
		h.tokens = tokens
	g.villain.behaviour.prepare_hand(g, g.heroes[0], STARTING_HAND)
	g.log_msg("S.H.I.E.L.D.-Solomodus: ein gemeinsames Deck aus %d Karten, %d auf der Hand." % [deck.size() + hand.size(), hand.size()])


## Index of the hero a hand card belongs to, or -1.
static func owner_index(g: GameState, card: HeroCard) -> int:
	for h: HeroState in g.heroes:
		if h.id == card.owner_id and not h.eliminated:
			return h.index
	return -1


## The played card decides the active hero.
static func choose_hero(g: GameController, index: int) -> void:
	var hand: Array = g.active_hero().hand
	if index < 0 or index >= hand.size():
		return
	var owner := owner_index(g, hand[index])
	if owner >= 0 and owner != g.current_hero:
		g.current_hero = owner
		var h := g.active_hero()
		g.log_msg("[color=#%s][b]%s handelt.[/b][/color]" % [h.color.to_html(false), h.name])
