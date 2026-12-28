class_name HelperChoice
extends RefCounted
## What is chosen for a Commander match besides the five heroes: three cards of every helper, and
## the Battle Plans. Cards once chosen for a hero are kept as long as the menu is open.

## {hero id: [card ids]}
var cards := {}
var plans: Array = []


## The cards of a helper that may come along, each once by name first.
static func fitting(db: ContentDB, id: String) -> Array:
	return CommanderMode.fitting(db.heroes[id])


## Who comes for the first time brings three cards, different ones where there are enough.
func of(db: ContentDB, id: String) -> Array:
	if not cards.has(id):
		var all := fitting(db, id)
		var names := []
		var first := all.filter(func(card: Dictionary) -> bool:
			var fresh: bool = card.name not in names
			names.append(card.name)
			return fresh)
		var ordered: Array = first + all.filter(func(card: Dictionary) -> bool: return card not in first)
		cards[id] = ordered.slice(0, CommanderMode.CARDS).map(func(card: Dictionary) -> String: return card.id)
	return cards[id]


## A card more or less; with three already the one chosen first makes room.
func toggle(db: ContentDB, id: String, card: String) -> void:
	var own := of(db, id)
	if card in own:
		own.erase(card)
	else:
		if own.size() >= CommanderMode.CARDS:
			own.pop_front()
		own.append(card)


func full(db: ContentDB, id: String) -> bool:
	return of(db, id).size() == CommanderMode.CARDS


func toggle_plan(id: String) -> void:
	if id in plans:
		plans.erase(id)
	elif affordable(id):
		plans.append(id)


func affordable(id: String) -> bool:
	return BattlePlans.cost(plans + [id]) <= BattlePlans.BUDGET


## For the scenario; `helpers` without the main hero.
func settings(db: ContentDB, helpers: Array) -> Dictionary:
	return {"helpers":helpers.map(func(id: String) -> Dictionary: return {"hero":id, "cards":of(db, id).duplicate()}), "plans":plans.duplicate()}


func save(file: ConfigFile) -> void:
	file.set_value("commander", "cards", cards)
	file.set_value("commander", "plans", plans)


## Only what still exists.
func recall(file: ConfigFile, db: ContentDB) -> void:
	var stored: Variant = file.get_value("commander", "cards", {})
	for id: Variant in stored if stored is Dictionary else {}:
		if not id is String or not db.heroes.has(id) or not stored[id] is Array:
			continue
		var known := fitting(db, id).map(func(card: Dictionary) -> String: return card.id)
		var kept: Array = stored[id].filter(func(card: Variant) -> bool: return card in known)
		if kept.size() == CommanderMode.CARDS and known.size() >= CommanderMode.CARDS:
			cards[id] = kept
	var chosen: Variant = file.get_value("commander", "plans", [])
	for id: Variant in chosen if chosen is Array else []:
		if id is String and BattlePlans.all().has(id) and id not in plans and affordable(id):
			plans.append(id)
