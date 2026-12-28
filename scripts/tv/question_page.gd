extends RefCounted
## An open question for a phone: which answers are places on its board, which are pictures (faces,
## cards, tokens) and which are only words. The names of the answers carry the number of the
## question, so that a late tap never answers the next one.

const Media := preload("res://scripts/tv/media.gd")
const TablePage := preload("res://scripts/tv/table_page.gd")
## Signs in the pictures of answers (ChoiceSpots.PICTURES) that are stickers.
const SIGNS := [Sym.MOVE, Sym.ATTACK, Sym.HEROIC, Sym.WILD]

var _media: Media
var _table: TablePage
## The question that is asked now, and how many there were.
var _asked := {}
var _number := 0


func _init(media: Media, table: TablePage) -> void:
	_media = media
	_table = table


## The question of `g`, with `offer`: func(name, action) that lets the phone do something.
func state(g: GameController, hud: Hud, offer: Callable) -> Dictionary:
	var p := g.pending
	var ask := {"n": number(g), "kind": p.kind, "places": [], "cards": [], "plain": []}
	_words(p, ask)
	var own := g.decider()
	var map := ChoiceMap.read(g)
	var only_places := map != null and map.pictures.is_empty() and map.spots.all(func(s: ChoiceMap.Spot) -> bool: return s.target == ChoiceSpots.PLACE)
	for i: int in p.options.size():
		var option: Dictionary = p.options[i]
		var k := "q%d/%d" % [_number, i]
		var card := int(option.get("card_index", -1))
		if own != null and card in range(own.hand.size()) and _front(option) in [null, own.hand[card]]:
			# A card of his own is pulled out of the hand.
			offer.call(k, hud._discard_index.bind(card) if p.kind in ["hand", "discard"] else hud.choose_option.bind(i))
			ask.get_or_add("hand", {})[card] = k
			continue
		offer.call(k, hud.choose_option.bind(i))
		var spot: ChoiceMap.Spot = map.of_option(i) if map != null else null
		if only_places and spot != null:
			ask.places.append({"k": k, "at": spot.location, "name": spot.title, "note": spot.effect})
			continue
		var card_like := _picture(g, option, spot, map, i)
		if card_like.is_empty():
			ask.plain.append({"k": k, "name": _short(str(option.label)), "note": str(option.get("details", ""))})
		else:
			card_like.k = k
			ask.cards.append(card_like)
	_special(g, ask)
	return ask


## The number of the question asked now.
func number(g: GameController) -> int:
	if not is_same(g.pending, _asked):
		_asked = g.pending
		_number += 1
	return _number


## Which option an answer of a phone means, -1 if it is not about the question asked now.
func option_of(g: GameController, k: String) -> int:
	var parts := k.trim_prefix("q").split("/")
	if not k.begins_with("q") or parts.size() != 2 or int(parts[0]) != _number or not is_same(g.pending, _asked):
		return -1
	return int(parts[1])


## "Kampfanalyse · Wer bekommt den Angriff?": where it comes from, and what is asked.
static func _words(p: Dictionary, ask: Dictionary) -> void:
	var words := str(p.prompt).split(" · ", true, 1)
	ask.from = words[0] if words.size() > 1 else ""
	ask.title = str(p.get("question", words[-1]))
	ask.deed = str(p.get("deed", ""))


static func _short(label: String) -> String:
	return label.get_slice("   ·   ", 0)


## The hero card an answer means, null if it is about something else.
static func _front(option: Dictionary) -> HeroCard:
	var card: Variant = option.get("card", option.get("value"))
	return card if card is HeroCard else null


## One answer as a picture: {"pic" or "fig", "name", "note"}, {} if there is none.
func _picture(g: GameController, option: Dictionary, spot: ChoiceMap.Spot, map: ChoiceMap, index: int) -> Dictionary:
	if option.has("art") and ResourceLoader.exists(str(option.art)):
		return {"pic": _media.art(str(option.art)), "name": option.label, "note": str(option.get("details", ""))}
	var hero := _hero_of(g, option)
	if hero != null:
		var one := _table.person(hero.id)
		one.merge({"name": hero.name, "i": hero.index, "note": _about(g, hero, option, map, index)})
		return one
	if option.has("hero_id"):
		var other := _table.person(str(option.hero_id))
		other.merge({"name": option.label, "note": "", "small": _media.head(str(option.hero_id))})
		return other
	var front := _front(option)
	if front != null:
		return {"pic": _media.card(front), "name": front.name, "note": _short(str(option.label))}
	if spot != null:
		return _on_table(g, spot)
	if map != null:
		for picture: ChoiceMap.Picture in map.pictures:
			if picture.option == index:
				return {"pic": picture.symbol + "_sticker" if picture.symbol in SIGNS else _sign(picture.symbol), "name": picture.title, "note": picture.note}
	return {}


static func _sign(symbol: String) -> String:
	return Sym.CIVILIAN if symbol == ChoiceSpots.MARKED else "masterplan" if symbol == ChoiceSpots.CARD else symbol


static func _hero_of(g: GameController, option: Dictionary) -> HeroState:
	if option.value is HeroState:
		return option.value
	var thing: Variant = ChoiceSpots.picture(g, option)
	return thing if thing is HeroState else null


## What decides the choice of a hero: his crises, his cards, or what the answer does.
static func _about(g: GameController, hero: HeroState, option: Dictionary, map: ChoiceMap, index: int) -> String:
	if g.pending.has("crisis") or g.pending.kind == "crisis":
		var crises := int(g.crisis_tokens.get(hero, 0))
		return "%d Krise%s" % [crises, "" if crises == 1 else "n"]
	if g.pending.kind != "hero":
		return _short(str(option.label)) if str(option.label) != hero.name else ""
	if map != null:
		for picture: ChoiceMap.Picture in map.pictures:
			if picture.option == index and not picture.note.is_empty():
				return picture.note
	var cards := hero.hand.size()
	return "keine Karten" if cards == 0 else "%d Karte%s" % [cards, "" if cards == 1 else "n"]


## Something that stands or lies at a place.
func _on_table(g: GameController, spot: ChoiceMap.Spot) -> Dictionary:
	var loc: LocationState = g.locations[spot.location]
	var here := {"name": spot.title, "note": loc.name, "at": spot.location}
	if spot.effect != "" and spot.title == loc.name:
		here.note = spot.effect
	if spot.target == ChoiceSpots.PLACE:
		here.pic = _media.place(loc)
		return here
	for foe: Dictionary in _table.foes_at(g, spot.location):
		if foe.on == spot.target:
			here.merge({"fig": foe.fig, "foe": true})
			if foe.has("life"):
				here.life = foe.life
			return here
	for thing: Dictionary in _table.things(g, loc):
		if thing.on == spot.target or thing.on == "slot/%d" % spot.slot or (spot.slot < 0 and thing.pic == spot.target):
			here.pic = thing.pic
			if thing.has("life"):
				here.life = thing.life
			return here
	return {}


## Questions that have a stage of their own on the TV.
func _special(g: GameController, ask: Dictionary) -> void:
	var p := g.pending
	if p.has("prevent_spawn"):
		var data: Dictionary = p.prevent_spawn
		var loc: LocationState = g.locations[data.location]
		ask.from = loc.name
		ask.title = "Handlanger aufhalten?"
		var hurt: String = "Jeder Held hier erleidet 1 Schaden." if data.heroes.size() != 1 else "%s erleidet 1 Schaden." % data.heroes[0].name
		for i: int in p.options.size():
			var stops := bool(p.options[i].value)
			ask.plain[i].name = "Aufhalten" if stops else "Durchlassen"
			ask.plain[i].note = hurt if stops else "1 Handlanger kommt hinzu." if loc.free_slots() > 0 else "Ort voll. 1 Handlanger löst Überlauf aus."
	elif p.kind == "ouch":
		ask.title = "Hast du „Aua!“ gerufen?"
		for i: int in p.options.size():
			ask.plain[i].note = "%d Schaden" % int(p.options[i].value)
