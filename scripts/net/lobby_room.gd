class_name LobbyRoom
extends RefCounted
## The four places of an online lobby: who sits there, and with which hero. The host changes them,
## every guest has a copy. They are in the order of the turns, bots last. A place is plain data:
##   id     its player; that of a bot is BOTS or more
##   name   as the others read it
##   hero   the hero it looks at, "" before the first one
##   ready  the hero is taken, and nobody else gets it
##   bot    played by the bot at the table of the host
##   away   its player is gone during a match; until somebody is back, the bot plays there too
##   line   how good the connection is, from 0 (not a word) to 4

const PLACES := 4
const HOST := 1
const BOTS := 100
const NAME_LENGTH := 20
const EMPTY := {"id": 0, "name": "", "hero": "", "ready": false, "bot": false, "away": false, "line": 4}

var places: Array = []

static var _heroes: Array = []


## The place of a player, {} for nobody.
func of(id: int) -> Dictionary:
	return _first(func(place: Dictionary) -> bool: return place.id == id)


## Everybody who is no bot.
func people() -> Array:
	return places.filter(func(place: Dictionary) -> bool: return not place.bot)


## Who has taken this hero, {} for nobody.
func taker(hero: String) -> Dictionary:
	return _first(func(place: Dictionary) -> bool: return place.ready and place.hero == hero)


func _first(fits: Callable) -> Dictionary:
	for place: Dictionary in places:
		if fits.call(place):
			return place
	return {}


## The names of all who have not taken a hero.
func undecided() -> Array:
	return places.filter(func(place: Dictionary) -> bool: return not place.ready).map(func(place: Dictionary) -> String: return place.name)


## The heroes that are taken, in the order of their turns.
func team() -> Array:
	return places.filter(func(place: Dictionary) -> bool: return place.ready).map(func(place: Dictionary) -> String: return place.hero)


# ---------------------------------------------------------------- the host

## A place for somebody who comes in. The caller has made sure that there is one: a friend goes
## before a bot.
func sit_down(who: String) -> Dictionary:
	if places.size() >= PLACES:
		places.erase(_first(func(place: Dictionary) -> bool: return place.bot))
	var place := _add(HOST)
	place.name = tidy(who, place.id)
	places.insert(people().size(), place)
	return place


## The place for somebody who comes back without a proof, {} for none: one of the same name whose
## line is dead. During a match also any other whose player is gone, or that of a bot.
func vacancy(who: String, in_match: bool) -> Dictionary:
	var place := _first(func(known: Dictionary) -> bool: return known.line == 0 and known.name.to_lower() == who.strip_edges().to_lower())
	if place.is_empty() and in_match:
		place = _first(func(known: Dictionary) -> bool: return known.away)
	if place.is_empty() and in_match:
		place = _first(func(known: Dictionary) -> bool: return known.bot)
	return place


## Somebody plays there again.
func take_seat(place: Dictionary, who: String) -> void:
	place.name = ""
	place.merge({"name": tidy(who, place.id % BOTS + 1 if place.bot else place.id), "bot": false, "away": false, "line": EMPTY.line}, true)


func add_bot(hero: String) -> Dictionary:
	var place := _add(BOTS)
	place.merge({"name": tidy("Bot", place.id - BOTS + 1), "bot": true}, true)
	places.append(place)
	pick(place.id, hero, true)
	return place


func _add(first: int) -> Dictionary:
	var id := first
	while not of(id).is_empty():
		id += 1
	return EMPTY.merged({"id": id}, true)


func remove(id: int) -> void:
	places = places.filter(func(place: Dictionary) -> bool: return place.id != id)


## Whether somebody else can come in.
func has_room() -> bool:
	return people().size() < PLACES


## `ready`: takes the hero, otherwise only looks at it. False if somebody else has it.
func pick(id: int, hero: String, ready: bool) -> bool:
	var place := of(id)
	if place.is_empty() or not (hero.is_empty() or is_hero(hero)):
		return false
	if ready and (hero.is_empty() or taker(hero).get("id", id) != id):
		return false
	place.hero = hero
	place.ready = ready
	return true


## Two of the same name would be a riddle.
func tidy(who: String, number: int) -> String:
	var text := who.strip_edges().left(NAME_LENGTH)
	if text.is_empty():
		text = "Spieler %d" % number
	return text if places.all(func(place: Dictionary) -> bool: return place.name != text) else "%s (%d)" % [text, number]


# ---------------------------------------------------------------- a guest

## Places as they come over the wire. Anything else is left alone.
func take_over(list: Array) -> bool:
	if list.size() > PLACES or not list.all(_is_place):
		return false
	places = list
	return true


static func _is_place(place: Variant) -> bool:
	return place is Dictionary and place.size() == EMPTY.size() \
		and EMPTY.keys().all(func(key: String) -> bool: return typeof(place.get(key)) == typeof(EMPTY[key]))


static func is_hero(id: String) -> bool:
	if _heroes.is_empty():
		_heroes = Array(DirAccess.get_files_at("res://data/heroes")).filter(func(file: String) -> bool: return file.ends_with(".json")) \
			.map(func(file: String) -> String: return file.get_basename())
	return id in _heroes
