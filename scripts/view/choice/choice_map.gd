class_name ChoiceMap
extends RefCounted
## The open question as things to click instead of lines in a list: which answer lies where on
## the table (TablePick), which one is a picture above the hand (ChoiceTray), and the few words
## the player reads about it. read() gives null for a question that is neither; the window with
## the list asks it then.

## Kinds of questions about things on the table, and about heroes, symbols and tokens. All
## other kinds are about cards and have views of their own.
const PLACES := ["location", "option", "crisis"]
const PICTURES := ["hero", "token", "option"]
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


## One answer as a picture above the hand.
class Picture extends RefCounted:
	var option := -1
	## The hero, or null; then `symbol` is one of ChoiceSpots.PICTURES.
	var hero: HeroState
	var symbol := ""
	## Whose cards are drawn (ChoiceSpots.CARD).
	var owner: HeroState
	var deed := ""
	var title := ""
	var note := ""


var spots: Array[Spot] = []
var pictures: Array[Picture] = []
## The answers that are neither, by their number in the question.
var plain: Array[int] = []


static func read(game: GameController) -> ChoiceMap:
	var kind := str(game.pending.get("kind", ""))
	var map := ChoiceMap.new()
	if kind in PLACES and map._place(game):
		return map
	map = ChoiceMap.new()
	return map if kind in PICTURES and map._show(game) else null


## Every answer at its place on the table; false when the question is not about that.
func _place(game: GameController) -> bool:
	var found := ChoiceSpots.read(game)
	var taken := {}
	for i in found.size():
		if found[i].is_empty():
			plain.append(i)
			continue
		var place := "%d/%s/%d" % [found[i].location, found[i].target, found[i].slot]
		if taken.has(place):
			return false
		taken[place] = true
		spots.append(_spot(game, i, found[i]))
	return not spots.is_empty() and plain.size() <= MAX_PLAIN


## Every answer as a picture; a hero also where the figure stands. False when an answer has
## none, unless it chooses nothing.
func _show(game: GameController) -> bool:
	var found := ChoiceSpots.read(game)
	for i in found.size():
		var option: Dictionary = game.pending.options[i]
		var thing: Variant = ChoiceSpots.picture(game, option)
		if thing == null and ChoiceSpots.declines(option):
			plain.append(i)
			continue
		# "Hulk nimmt 2 Krisen" is a yes to a question, not the choice of a hero.
		if thing == null or (thing is HeroState and game.pending.kind != "hero"):
			return false
		var picture := Picture.new()
		picture.option = i
		picture.deed = str(game.pending.get("deed", ChoiceSpots.HELP))
		if thing is HeroState:
			var figure := _spot(game, i, found[i])
			spots.append(figure)
			picture.hero = thing
			picture.deed = figure.deed
			picture.title = thing.name
			picture.note = figure.effect if figure.effect != str(game.pending.get("effect", "")) else ""
		else:
			picture.symbol = thing
			picture.owner = _owner(game, option)
			_name(picture, str(option.label))
		pictures.append(picture)
	_shorten()
	return not pictures.is_empty() and plain.size() <= MAX_PLAIN


## Words that all symbols share tell nothing: "Ja" over each of them, or "nehmen" below.
func _shorten() -> void:
	var symbols := pictures.filter(func(p: Picture) -> bool: return p.hero == null)
	var shared := func(words: Array) -> bool: return words.size() > 1 and words.count(words[0]) == words.size()
	if shared.call(symbols.map(func(p: Picture) -> String: return p.title)):
		for picture: Picture in symbols:
			picture.title = picture.note
			picture.note = ""
	var notes := symbols.map(func(p: Picture) -> String: return p.note).filter(func(note: String) -> bool: return not note.is_empty())
	if shared.call(notes):
		for picture: Picture in symbols:
			picture.note = ""


static func _owner(game: GameController, option: Dictionary) -> HeroState:
	for hero: HeroState in game.heroes:
		if hero.id == option.get("hero_id", ""):
			return hero
	var chooser: Variant = game.pending.get("chooser")
	return chooser if chooser is HeroState else game.active_hero()


## "Angriff-Marker an Hulk geben" below the picture of an attack is "Angriff", and below that
## "an Hulk geben"; "Hund · Angriff" keeps its order.
static func _name(picture: Picture, label: String) -> void:
	var words := label.split(" · ", true, 1)
	var known := Sym.label(picture.symbol)
	picture.title = words[0]
	if words.size() > 1:
		picture.note = words[1]
	elif picture.symbol == ChoiceSpots.MARKED:
		picture.title = "Markiert"
	elif label == known or label.begins_with(known + " ") or label.begins_with(known + "-"):
		picture.title = known
		picture.note = label.substr(known.length()).trim_prefix("-Marker").strip_edges()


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
