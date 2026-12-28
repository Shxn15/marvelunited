extends RefCounted
## The menus as one phone sees them: the way in, the team with a place for everybody, the opponent
## and the rules. The choices are those of hero_selection.gd; the TV shows them on its own stage,
## and whoever a phone looks at stands there as a projection.

const Media := preload("res://scripts/tv/media.gd")
const Phones := preload("res://scripts/tv/phones.gd")
const Seats := preload("res://scripts/tv/seats.gd")
const TablePage := preload("res://scripts/tv/table_page.gd")
const SchemePage := preload("res://scripts/tv/scheme_page.gd")
const Selection := preload("res://scripts/view/hero_selection.gd")
const MenuFlow := preload("res://scripts/view/menu/menu_flow.gd")
const Rules := preload("res://scripts/core/match_challenges.gd")

## Number of a phone -> the place it fills next, by itself the first free one.
var places := {}
## Number of a phone -> whom it looks at.
var looks := {}
var table: TablePage
var _media: Media
var _phones: Phones
var _seats: Seats
## Values of the opponents for a team of this size.
var _foes := {}
var _foes_for := 0


func _init(media: Media, phones: Phones, seats: Seats) -> void:
	_media = media
	_phones = phones
	_seats = seats
	table = TablePage.new(media)


func state(phone: Phones.Phone, s: Selection, offer: Callable) -> Dictionary:
	if s._launching:
		return {"page": "loading"}
	if at_home(s):
		return _home(s, offer)
	if s.screen.helpers.dealing():
		return _deal(phone, s, offer)
	return _foe(phone, s, offer) if s._choosing_foe else _team(phone, s, offer)


## The main menu is on the TV.
static func at_home(s: Selection) -> bool:
	var menu := MenuFlow.menu_of(s)
	return menu != null and menu.visible and not menu._leaving


func _home(s: Selection, offer: Callable) -> Dictionary:
	var result := {"page": "home", "resume": ""}
	var last: String = s._selected[0] if not s._selected.is_empty() else s.standing("hero")[0]
	result.merge(table.person(last))
	var menu := MenuFlow.menu_of(s)
	offer.call("play", menu._play)
	var saved: Dictionary = menu._save
	if not saved.is_empty():
		result.resume = "resume"
		result.against = str(s._db.villains.get(str(saved.scenario.get("villain", "")), {}).get("name", ""))
		offer.call("resume", menu._resume)
	return result


# ---------------------------------------------------------------- the team

func _team(phone: Phones.Phone, s: Selection, offer: Callable) -> Dictionary:
	_forget_gone(s)
	var result := {"page": "team", "list": "hero", "seats": [], "size": s._count, "turn": place_of(phone, s), "alone": not several(), "next": "", "mode": s._mode}
	var waiting := _without_hero(s)
	for i: int in s._count:
		result.seats.append(_seat(phone, s, i, waiting))
	offer.call("back", s.leave_selection)
	for size: int in [2, 3, 4] if not s.commander() else []:
		if absi(size - s._count) == 1 and s.size_open(size) and (size > s._count or size >= _phones.with_us().size()):
			result["more" if size > s._count else "less"] = "size/%d" % size
			offer.call("size/%d" % size, s._set_count.bind(size))
	# With several phones a free place needs nobody: the bot takes somebody.
	if s.team_ready() or (several() and waiting.is_empty() and not s._selected.is_empty()):
		result.next = "next"
		offer.call("next", _go_on.bind(s))
	return result


func several() -> bool:
	return _phones.with_us().size() > 1


## Everybody with a phone needs a place in the team.
func make_room(s: Selection) -> void:
	# One of them leads the villain.
	var many := _phones.with_us().size() - int(s.villain_led() and _phones.with_us().size() > 1)
	if many > s._count and s.size_open(many) and not s._choosing_foe and not s._launching and not at_home(s):
		s._set_count(many)


## A place of the team: who stands there, and who plays him.
func _seat(phone: Phones.Phone, s: Selection, i: int, waiting: Array) -> Dictionary:
	var seat := {"i": i, "by": "", "me": false}
	if i < s._selected.size():
		var id: String = s._selected[i]
		seat.merge(table.person(id))
		seat.name = s._db.heroes[id].name
		var number := int(_seats.chosen.get(id, Seats.BOT if several() else phone.number))
		seat.by = "BOT" if number == Seats.BOT and several() else "HANDY %d" % number if several() else ""
		seat.me = number == phone.number
		return seat
	var next: int = i - s._selected.size()
	if next < waiting.size():
		seat.me = waiting[next] == phone.number
		seat.by = "HANDY %d" % waiting[next]
	elif not several():
		seat.me = true
	return seat


## Phones that have not chosen anybody yet, in their order.
func _without_hero(s: Selection) -> Array:
	var numbers := []
	for phone in _phones.with_us():
		if not s._selected.any(func(id: String) -> bool: return _seats.chosen.get(id, -1) == phone.number):
			numbers.append(phone.number)
	return numbers if several() else []


## Whoever left the team by the mouse at the PC is nobody's hero any more.
func _forget_gone(s: Selection) -> void:
	for id: String in _seats.chosen.keys():
		if id not in s._selected:
			_seats.chosen.erase(id)
	for number: int in places.keys():
		if places[number] >= s._selected.size():
			places.erase(number)


## The place this phone fills next: one it has picked, else the first free one. With several phones
## everybody without a hero has a place of his own; whoever has one fills places for the bot, and
## without any of those he changes his own hero.
func place_of(phone: Phones.Phone, s: Selection) -> int:
	if places.has(phone.number):
		return places[phone.number]
	if several():
		var waiting := _without_hero(s)
		if phone.number in waiting:
			return s._selected.size() + waiting.find(phone.number)
		if not waiting.is_empty() or s._selected.size() >= s._count:
			return s._selected.find(_hero_of(phone, s))
	return s._selected.size()


## The first hero in the team that belongs to this phone, "" if none does.
func _hero_of(phone: Phones.Phone, s: Selection) -> String:
	for id: String in s._selected:
		if _seats.chosen.get(id, -1) == phone.number:
			return id
	return ""


## Whom the phones look at, for the projections on the TV: place -> hero.
func guests(s: Selection) -> Dictionary:
	var found := {}
	for phone in _phones.with_us():
		var id := str(looks.get(phone.number, ""))
		var place := place_of(phone, s)
		if not id.is_empty() and place in range(s._count):
			found[place] = id
	return found


## The hero in sight comes to the team. False if he cannot.
func pick(phone: Phones.Phone, s: Selection, id: String) -> bool:
	if s._choosing_foe or id not in s.standing("hero") or s._launching:
		return false
	var place := place_of(phone, s)
	var there := s._selected.find(id)
	if there >= 0 and there != place or place not in range(s._count):
		return false
	# In front of a place nobody has filled yet there may be others: it moves up.
	place = mini(place, s._selected.size())
	var before: String = s._selected[place] if place < s._selected.size() else ""
	var number := int(_seats.chosen.get(before, phone.number)) if not before.is_empty() else Seats.BOT if several() and not _hero_of(phone, s).is_empty() else phone.number
	if there < 0:
		s.take_turn(place)
		s.pick(id)
	_seats.chosen.erase(before)
	_seats.chosen[id] = number
	places.erase(phone.number)
	return true


## What can be done with a place: fill it anew, empty it, or change who plays there.
func at_place(phone: Phones.Phone, s: Selection, what: String, place: int) -> bool:
	if s._choosing_foe or place < 0 or place >= s._selected.size():
		return false
	var id: String = s._selected[place]
	match what:
		"change":
			places[phone.number] = place
		"out":
			_seats.chosen.erase(id)
			s._toggle(id)
		"who":
			_seats.chosen[id] = Seats.BOT if _seats.chosen.get(id, -1) == phone.number else phone.number
		_:
			return false
	s.roster_changed.emit()
	return true


## To the opponent. Free places are filled by chance, for the bot.
func _go_on(s: Selection) -> void:
	while s._selected.size() < s._count:
		var size := s._selected.size()
		s.take_turn(size)
		var free: Array = s.standing("hero").filter(func(id: String) -> bool: return id not in s._selected)
		if free.is_empty():
			return
		s.pick(str(free.pick_random()))
		_seats.chosen[s._selected[size]] = Seats.BOT
	s._show_foe_page()


# ---------------------------------------------------------------- the opponent

func _foe(phone: Phones.Phone, s: Selection, offer: Callable) -> Dictionary:
	var foe: Dictionary = s._db.villains[s._villain]
	var result := {"page": "foe", "list": "villain", "id": s._villain, "leads": _phones.leader() == phone, "go": "",
		"rules": RulesBoard.summary(s.challenges()), "level": maxi(0, Rules.LEVELS.find(s.challenges().get("difficulty", "standard"))),
		"text": str(foe.get("description", "")), "bam": str(foe.get("bam", {}).get("text", "")), "health": RosterCatalog.health_text(foe, s.team_size())}
	if not result.leads:
		result.by = "HANDY %d" % _phones.leader().number if _phones.leader() != null else ""
		return result
	offer.call("back", s._show_hero_page)
	offer.call("dice", s._choose_random_foe)
	if s.can_launch():
		result.go = "go"
		result.word = s.launch_words()
		offer.call("go", s._launch.bind(true))
	result.levels = []
	for i: int in Rules.LEVELS.size():
		result.levels.append([Rules.TITLES[i], RulesBoard.LEVEL_TEXT[i]])
		offer.call("level/%d" % i, _set_rule.bind(s, "difficulty", Rules.LEVELS[i]))
	result.extra = []
	for rule: Array in RulesBoard.RULES:
		var values: Array = [0] + (rule[7] if rule.size() > 7 else [1])
		var value := int(RulesBoard.holds(s.challenges().get(rule[0], 0))) if rule.size() <= 7 else int(s.challenges().get(rule[0], 0))
		result.extra.append({"id": rule[0], "name": rule[2], "text": rule[3], "on": values.find(value), "steps": rule[6] if rule.size() > 6 else []})
		for step: int in values.size():
			offer.call("rule/%s/%d" % [rule[0], step], _set_rule.bind(s, rule[0], values[step] if rule.size() > 7 else values[step] > 0))
	return result


func _set_rule(s: Selection, rule: String, value: Variant) -> void:
	var settings: Dictionary = s.challenges().duplicate(true)
	settings[rule] = value
	s.set_challenges(settings)


func choose_foe(phone: Phones.Phone, s: Selection, id: String) -> bool:
	if not s._choosing_foe or _phones.leader() != phone or id not in s.standing("villain"):
		return false
	if id != s._villain:
		s._choose_villain(id)
	return true


## Before a Super Villain match: his phone shows the four cards, the TV all the rest.
func _deal(phone: Phones.Phone, s: Selection, offer: Callable) -> Dictionary:
	var deal: VillainDeal = s.dealing
	var result := {"page": "deal", "title": "SCHAUT AUF DEN FERNSEHER", "words": "Verteilt dort Marker und Heldenkarten und bestimmt den Startort.", "next": ""}
	if deal.ready() and s.can_launch():
		result.next = "next"
		offer.call("next", s._launch.bind(true))
	if deal.leader != phone.number:
		return result
	result.scheme = SchemePage.dealt(deal, _media, result.next)
	for card: Dictionary in result.scheme.cards:
		offer.call(card.k, deal.toggle.bind(card.id))
	return result


# ---------------------------------------------------------------- everybody to choose from

## All heroes or all opponents, favourites first: name, other names, values and where the head is.
func list(s: Selection, kind: String) -> Array:
	var items := []
	var actors: Dictionary = s.actors(kind)
	for id: String in s.liked_first(kind):
		var actor: Dictionary = actors[id]
		var item := table.person(id, kind == "villain")
		item.merge({"id": id, "name": actor.name, "small": _media.head(id), "head": table.faces[item.fig],
			"star": s._catalog.is_favorite(kind, id), "worth": SymbolRows.of_hero(actor) if kind == "hero" else _worth(s, id, actor)})
		if kind == "villain":
			item.health = _life(actor, s.team_size())
		items.append(item)
	return items


func _worth(s: Selection, id: String, actor: Dictionary) -> Array:
	if _foes_for != s._count:
		_foes_for = s._count
		_foes.clear()
	if not _foes.has(id):
		_foes[id] = SymbolRows.of_foe(actor, s.team_size())
	return _foes[id]


static func _life(actor: Dictionary, team: int) -> String:
	if actor.has("members"):
		return "%d × %d" % [actor.members.size(), team]
	if actor.get("invulnerable", false) or not actor.has("health"):
		return ""
	return str(int(actor.health[str(team)]))
