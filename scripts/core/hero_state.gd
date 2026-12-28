class_name HeroState
extends RefCounted
## Laufzeitzustand eines Helden.

var index := 0
var id := ""
var name := ""
var color := Color("#3a7bff")
var model := ""    # optionaler Pfad zu einer 3D-Szene (ersetzt den Puck)
var texture := ""  # optionale Textur fuer den Puck
var description := ""
## Warm (ruby) portrait frame instead of the default arctic one (data: portrait_frame).
var warm_frame := false
var deck: Deck
var hand: Array = []  # HeroCard
## Cards removed from the game by an effect (they are out of hand, deck and storyline).
var removed: Array = []
var location := 0
var ko := false
var ko_tokens := 0
var eliminated := false
## Out of play until his next turn, together with the henchman `away_with`. `ko` is set along with
## it, so that every rule passes him over; knocked_out() tells the two apart.
var away := false
var away_with: ThreatCard = null
## Who may take the seat of this eliminated hero (HeroReplacement), empty for nobody.
var successor := ""
## Equipment cards in front of the hero (Equipment); dealt by MatchChallenges.prepare_deck.
var equipment: Array = []
var invulnerable := false
var random_next := false
## Lasting effects from specials until this hero's next turn (EffectLibrary guards),
## e.g. {"dora_milaje": true}.
var guards: Dictionary = {}
## Started the turn on a threat that blanks specials until the next own turn
## (passive "blank_specials_lasting").
var specials_blanked := false
## The same for the current own turn only (passive "blank_specials_turn").
var specials_blanked_turn := false
## Counts as a mutant for villain rules (data: mutant).
var mutant := false
var tokens := {Sym.MOVE: 0, Sym.ATTACK: 0, Sym.HEROIC: 0, Sym.WILD: 0}


static func from_dict(d: Dictionary, p_index: int) -> HeroState:
	var h := HeroState.new()
	h.index = p_index
	h.id = str(d.get("id", ""))
	h.name = str(d.get("name", h.id))
	h.color = Color(str(d.get("color", "#3a7bff")))
	h.model = str(d.get("model", ""))
	h.texture = str(d.get("texture", ""))
	h.description = str(d.get("description", ""))
	h.warm_frame = str(d.get("portrait_frame", "")) == "warm"
	h.mutant = bool(d.get("mutant", false))
	var cards: Array = []
	for entry in d.get("deck", []):
		for i in int(entry.get("count", 1)):
			cards.append(HeroCard.from_dict(entry, h.id))
	h.deck = Deck.new(cards)
	for entry: Dictionary in d.get("equipment", []):
		h.equipment.append(EquipmentCard.from_dict(entry))
	return h


func draw_cards(n: int) -> int:
	## Zieht bis zu n Karten. Ist das Deck leer, wird einfach nicht gezogen.
	var drawn := 0
	for i in n:
		var c = deck.draw()
		if c == null:
			break
		hand.append(c)
		drawn += 1
	return drawn


## Cards marked "Starting Hand" go on top of the shuffled deck (rulebook, setup 7),
## so the opening draw takes them; "Bottom of the Deck" cards go below. Their order among themselves is kept.
func starting_hand_on_top() -> void:
	var first: Array = deck.cards.filter(func(c: HeroCard) -> bool: return c.starting_hand)
	var last: Array = deck.cards.filter(func(c: HeroCard) -> bool: return c.bottom_of_deck)
	if not first.is_empty() or not last.is_empty():
		deck.cards = first + deck.cards.filter(func(c: HeroCard) -> bool: return not c.starting_hand and not c.bottom_of_deck) + last


## A card the hero has to play now, or -1.
func forced_card() -> int:
	return hand.find_custom(func(c: HeroCard) -> bool: return c.must_play)


## Really knocked out, not just out of play (`away`).
func knocked_out() -> bool:
	return ko and (not away or hand.is_empty())


func has_guard(id: String) -> bool:
	return guards.has(id)


func total_tokens() -> int:
	var n := 0
	for k in tokens.keys():
		n += int(tokens[k])
	return n
