class_name HeroCard
extends RefCounted
## Eine Heldenkarte. Symbole (unten auf der Karte) duerfen vom naechsten Helden
## mitgenutzt werden, der Spezialeffekt nur vom Besitzer.

var id := ""
var name := ""
var owner_id := ""
var symbols: Array = []
var special_text := ""
var mandatory := false
var special_effects: Array = []
var art := ""  # Kartenfront mit Aktionsstreifen
## "Starting Hand" on the back: the card lies on top of the deck after shuffling.
var starting_hand := false
## "Bottom of the Deck" on the back: it starts under the shuffled deck.
var bottom_of_deck := false
## Whoever holds this card has to play it.
var must_play := false


static func from_dict(d: Dictionary, p_owner_id: String) -> HeroCard:
	var c := HeroCard.new()
	c.id = str(d.get("id", ""))
	c.name = str(d.get("name", c.id))
	c.owner_id = p_owner_id
	c.symbols = d.get("symbols", []).duplicate()
	var special: Dictionary = d.get("special", {})
	c.special_text = str(special.get("text", ""))
	c.mandatory = bool(special.get("mandatory", false))
	c.special_effects = special.get("effects", []).duplicate(true)
	c.art = str(d.get("art", ""))
	c.starting_hand = bool(d.get("starting_hand", false))
	c.bottom_of_deck = bool(d.get("bottom_of_deck", false))
	c.must_play = bool(d.get("must_play", false))
	return c


func has_special() -> bool:
	return not special_effects.is_empty()


func describe() -> String:
	var s := "%s\n%s" % [name, Sym.list_text(symbols)]
	if has_special():
		s += "\nSpezial: " + special_text
	return s
