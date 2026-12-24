class_name ChoiceMap
extends RefCounted
## The open question as things on the table (ChoiceSpots): which answer is where, and the few
## words the player reads about it. read() gives null for a question that is no choice between
## things on the table; the window with the list asks it then.

## All other kinds are about cards, tokens or players and have views of their own.
const KINDS := ["location", "option", "crisis"]
## Answers without a place ("Fertig") stand as buttons beside the question. With more of them
## it is a list after all.
const MAX_PLAIN := 3
const USUAL := {
	ChoiceSpots.MOVE: "Hierher bewegen", ChoiceSpots.HARM: "Hier angreifen", ChoiceSpots.HELP: "Hier helfen",
}


## One answer that can be clicked on the table.
class Spot extends RefCounted:
	var option := -1
	var location := -1
	## As in ChoiceSpots: "place", "thug", "threat", "villain", "six/kraven" …
	var target := ""
	var slot := -1
	var deed := ""
	var title := ""
	var effect := ""

	func is_figure() -> bool:
		return target == ChoiceSpots.VILLAIN or "/" in target


var spots: Array[Spot] = []
## The answers that have no place on the table, by their number in the question.
var plain: Array[int] = []


static func read(game: GameController) -> ChoiceMap:
	if game.pending.is_empty() or game.pending.kind not in KINDS:
		return null
	var map := ChoiceMap.new()
	var found := ChoiceSpots.read(game)
	var taken := {}
	for i in found.size():
		if found[i].is_empty():
			map.plain.append(i)
			continue
		var place := "%d/%s/%d" % [found[i].location, found[i].target, found[i].slot]
		if taken.has(place):
			return null
		taken[place] = true
		map.spots.append(_spot(game, i, found[i]))
	return map if not map.spots.is_empty() and map.plain.size() <= MAX_PLAIN else null


static func _spot(game: GameController, option: int, found: Dictionary) -> Spot:
	var spot := Spot.new()
	spot.option = option
	spot.location = found.location
	spot.target = found.target
	spot.slot = found.slot
	spot.deed = found.deed
	_word(spot, game, str(game.pending.options[option].label), str(game.pending.get("effect", "")))
	return spot


## "Savage Land · Sauron" is the henchman Sauron for the player who sees where he lies; a
## location keeps its name, and what else the label says ("2 Handlanger") goes below it.
static func _word(spot: Spot, game: GameController, label: String, effect: String) -> void:
	var place: String = game.locations[spot.location].name
	var words := Array(label.split(" · "))
	words.erase(place)
	if spot.target == ChoiceSpots.PLACE:
		spot.title = place
	else:
		spot.title = words.pop_front() if not words.is_empty() else place
	spot.effect = " · ".join(words)
	if spot.effect.is_empty():
		spot.effect = effect
	if spot.effect.is_empty() and spot.target == ChoiceSpots.PLACE:
		spot.effect = USUAL[spot.deed]


## The only answer at this location, or null.
func alone_at(location: int) -> Spot:
	var here := spots.filter(func(s: Spot) -> bool: return s.location == location)
	return here[0] if here.size() == 1 else null


func of_option(option: int) -> Spot:
	for spot: Spot in spots:
		if spot.option == option:
			return spot
	return null
