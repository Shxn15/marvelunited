class_name VillainDeal
extends RefCounted
## What is settled before a Super Villain match: who leads the villain, which three of his four cards
## he keeps, the six locations and where he starts, and what the heroes get. Dealt once for a team and
## an opponent; whoever goes back and forth does not draw anew.

signal changed

## Number of the phone that leads the villain, PC for the mouse here.
const PC := 0
var leader := PC
var locations: Array = []
## Index of the location he starts at, -1 where he brings his own.
var start := -1
## The four cards drawn for him and the ones he keeps.
var dealt: Array = []
var kept: Array = []
## Hero id -> his Super Hero cards; what nobody takes is in `spare`.
var hero_cards := {}
var spare: Array = []
## Hero id -> symbol -> how many.
var tokens := {}
var heroes: Array = []
var villain := ""
var _phones: Array = []
var _picked_leader := false


## Deals for these heroes and this opponent, unless that is done.
func lay_out(db: ContentDB, p_heroes: Array, p_villain: String, pool: Array) -> void:
	var same: bool = heroes == p_heroes and villain == p_villain and locations.all(func(id: String) -> bool: return id in pool or id in _own_places(db, villain))
	if same and not locations.is_empty():
		return
	heroes = p_heroes.duplicate()
	villain = p_villain
	var foe: Dictionary = db.villains[villain]
	locations = SuperVillain.lay_out(foe, pool)
	start = randi_range(0, locations.size() - 1) if SuperVillain.start_open(foe) else -1
	dealt = _drawn("villain", SuperVillain.DEALT)
	kept = []
	var theirs := _drawn("hero", SuperVillain.hero_deal(heroes.size()))
	hero_cards = {}
	tokens = {}
	for id: String in heroes:
		hero_cards[id] = []
		tokens[id] = {}
		for i in SuperVillain.hero_share(heroes.size()):
			hero_cards[id].append(theirs.pop_back())
	spare = theirs
	var given: Array = foe.super_villain_tokens
	for i in given.size():
		var own: Dictionary = tokens[heroes[i % heroes.size()]]
		own[given[i]] = int(own.get(given[i], 0)) + 1


static func _own_places(db: ContentDB, id: String) -> Array:
	var foe: Dictionary = db.villains.get(id, {})
	return foe.get("opposite_locations", []) + [foe.get("starting_location", "")]


static func _drawn(side: String, count: int) -> Array:
	var ids: Array = SuperVillain.data(side).keys()
	ids.shuffle()
	return ids.slice(0, count)


func ready() -> bool:
	return kept.size() == SuperVillain.KEPT


## A card of the villain is kept or not; more than three are never kept.
func toggle(id: String) -> void:
	if id in kept:
		kept.erase(id)
	elif id in dealt and kept.size() < SuperVillain.KEPT:
		kept.append(id)
	changed.emit()


## Two Super Hero cards change places, also one with the spare.
func swap(one: String, other: String) -> void:
	for own: Array in hero_cards.values() + [spare]:
		for i in own.size():
			own[i] = other if own[i] == one else one if own[i] == other else own[i]
	changed.emit()


## A token goes on to the next hero.
func pass_on(hero: String, symbol: String) -> void:
	if heroes.size() < 2 or int(tokens[hero].get(symbol, 0)) < 1:
		return
	var next: String = heroes[(heroes.find(hero) + 1) % heroes.size()]
	tokens[hero][symbol] -= 1
	tokens[next][symbol] = int(tokens[next].get(symbol, 0)) + 1
	changed.emit()


func start_at(index: int) -> void:
	if start >= 0:
		start = index
		changed.emit()


# ---------------------------------------------------------------- who leads him

## The phones that are here, and the ones that have chosen a hero. As long as nobody has said
## otherwise the last one without a hero leads the villain.
func show_phones(numbers: Array, with_hero: Array) -> void:
	var before := leader
	_phones = numbers.duplicate()
	if leader != PC and leader not in numbers:
		_picked_leader = false
	if not _picked_leader:
		var free := numbers.filter(func(number: int) -> bool: return number not in with_hero)
		leader = PC if numbers.is_empty() else free.back() if not free.is_empty() else numbers.back()
	if leader != before:
		changed.emit()


func has_phones() -> bool:
	return not _phones.is_empty()


func next_leader() -> void:
	var all := [PC] + _phones
	leader = all[(all.find(leader) + 1) % all.size()]
	_picked_leader = true
	changed.emit()


## "" for the PC.
func leader_name() -> String:
	return "" if leader == PC else "HANDY %d" % leader


## For the scenario (SuperVillain).
func settings() -> Dictionary:
	var result := {"locations":locations.duplicate(), "cards":kept.duplicate(), "hero_cards":hero_cards.duplicate(true), "tokens":tokens.duplicate(true)}
	if start >= 0:
		result.start = start
	return result
