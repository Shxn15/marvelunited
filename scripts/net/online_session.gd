class_name OnlineSession
extends LobbyConnection
## Playing together on several computers. Lives below ReleaseSession, so lobby, connection and match
## outlast the scenes.
##
## The MatchReferee of the host has the say. A decision shows at once on the table where it was
## made and goes to the host, who passes it on to all in one order: the `course` of the match.
## Every screen plays it on a table of its own (OnlineTable).
##
## Whoever drops out of a match keeps the place. Until somebody is back there, the bot at the table
## of the host plays the hero.

## A match begins or has to be set up anew: the scene starts over and asks for take_table().
signal table_called
## Somebody else plays a hero from now on (see `seats`), or nobody is left at the other end.
signal seats_changed
## The host has ended the match for everybody.
signal match_closed

## So often in a row a table is set up anew without agreeing before it is given up.
const REPAIRS := 2
const APART := "Eure Tische zeigen nicht mehr dasselbe. Habt ihr verschiedene Spielversionen?"
const ALONE := " Du kannst allein weiterspielen."

## The match on the tables, as a save with the mark at that point: {"seed", "scenario", "journal",
## "mark"}. Empty while there is none.
var match_start := {}
## All decisions since then, in order: {"by": player, "entry": {...}, "mark": String}.
var course: Array = []
## Hero index -> the player who decides for it. The heroes in `bots` are played by the bot, which
## sits at the table of the host.
var seats := {}
var bots: Array = []

var _referee: MatchReferee
## Tells the matches of this lobby apart.
var _number := 0
## Entries of the course before `match_start`.
var _from := 0
## No table has taken the match yet.
var _called := false
var _repairs := 0
## Host: hero index -> id of the place it belongs to in this match.
var _owners := {}


## The one session of this game, created on first use.
static func of(release: ReleaseSessionService) -> OnlineSession:
	var session := release.get_node_or_null("OnlineSession") as OnlineSession
	if session == null:
		session = OnlineSession.new()
		session.name = "OnlineSession"
		release.add_child(session)
	return session


func in_match() -> bool:
	return not match_start.is_empty()


## A match waits for a table to be set up.
func calls() -> bool:
	return _called


## Who plays this hero.
func player_of(hero: int) -> String:
	return "Bot" if hero in bots else name_of(seats.get(hero, HOST))


## This player has no hero in the match.
func watches() -> bool:
	return not me in seats.values()


# ---------------------------------------------------------------- the tables

## The match for the table that is being set up now, {} if it is one of this computer alone. The
## host opens a new one for all in the lobby; `scenario` has the heroes in it. A guest who starts
## a match alone does not wait for the host any longer.
func take_table(db: ContentDB, scenario: Dictionary, seed_value := 0) -> Dictionary:
	if _called:
		_called = false
		return match_start
	if role == Role.GUEST:
		leave()
	if role != Role.HOST or _guests.is_empty() or not MatchReferee.suits(scenario):
		_end_match()
		return {}
	_open_match(db, scenario, seed_value)
	return match_start


func _open_match(db: ContentDB, scenario: Dictionary, seed_value: int) -> void:
	_number += 1
	_repairs = 0
	_owners = {}
	for i in scenario.heroes.size():
		# A hero nobody has taken goes to the bot; if that is so with all of them, they go round.
		_owners[i] = room.taker(scenario.heroes[i]).get("id", 0)
	if _owners.values().all(func(id: int) -> bool: return id == 0):
		var people := room.people()
		for i: int in _owners:
			_owners[i] = people[i % people.size()].id
	seats = {}
	_deal()
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	_referee = MatchReferee.new(db, scenario, seed_value if seed_value != 0 else maxi(1, dice.randi()), seats, HOST)
	_from = 0
	_begin()
	_tell_places()
	for guest: int in _guests:
		_send_match(guest)


## Host: who decides for which hero, now that somebody has come or gone. The referee knows the
## same dictionary.
func _deal() -> void:
	bots = []
	for hero: int in _owners:
		var place := room.of(_owners[hero])
		var here: bool = not (place.is_empty() or place.bot or place.away)
		seats[hero] = place.id if here else HOST
		if not here:
			bots.append(hero)


## The match from here on, as the referee has it.
func _begin() -> void:
	match_start = _referee.record()
	match_start.mark = MatchReferee.mark(_referee.table)
	course = []


func _send_match(guest: int) -> void:
	var start := _referee.record()
	start.mark = MatchReferee.mark(_referee.table)
	_link.send(guest, ["match", _number, start, seats, bots, _from + course.size()])


## A decision made at this table, where it already shows. False: the referee knows better.
func submit(entry: Dictionary) -> bool:
	if role == Role.HOST:
		return _accept(HOST, entry)
	_link.send(_host, ["move", _number, entry])
	return true


## This table shows what the referee has.
func agree() -> void:
	_repairs = 0


## This table went another way than the match: it is set up anew. False: that does not help.
func again() -> bool:
	_repairs += 1
	if _repairs > REPAIRS:
		return false
	if role == Role.HOST:
		_from += course.size()
		_begin()
		_called = true
		table_called.emit()
	else:
		_link.send(_host, ["again", _number])
	return true


## That has not helped: this table is one of this computer alone from now on.
func give_up() -> void:
	if role == Role.GUEST:
		_part(APART)
		return
	leave_match(false)
	seats_changed.emit()
	told.emit(APART + ALONE)


## This player leaves the table. A match that is `finished` leaves the lobby as it is; before
## that a guest goes for good, and the host ends the match for everybody.
func leave_match(finished: bool) -> void:
	# The next match may be waiting already.
	if not in_match() or _called:
		return
	if role == Role.HOST and not finished:
		_send_all(["over", _number])
	elif role == Role.GUEST and not finished:
		leave()
		return
	_end_match()


func _end_match() -> void:
	if _referee != null:
		_referee.table.abandon()
	_referee = null
	match_start = {}
	course = []
	seats = {}
	bots = []
	_owners = {}
	_called = false
	# A place is kept only as long as there is a match to come back to.
	if role == Role.HOST and room.places.any(func(place: Dictionary) -> bool: return place.away):
		room.places = room.places.filter(func(place: Dictionary) -> bool: return not place.away)
		_tell_places()


## A match goes on as one of this computer alone.
func _part(why: String) -> void:
	var at_table := in_match()
	super(why)
	if at_table:
		seats_changed.emit()
		told.emit(why + ALONE)


## Host: makes the decision on the referee's table and tells everybody.
func _accept(player: int, entry: Dictionary) -> bool:
	if _referee == null or not _referee.take(player, entry):
		return false
	var mark := MatchReferee.mark(_referee.table)
	_send_all(["course", _number, _from + course.size(), player, entry, mark])
	course.append({"by": player, "entry": entry, "mark": mark})
	return true


# ---------------------------------------------------------------- coming and going

func _on_arrived(peer: int, place: Dictionary, before: String) -> void:
	if not in_match():
		# Nothing to come back to, if it still sits at a table.
		_link.send(peer, ["over", _number])
		return
	_deal()
	# Whoever finds no hero free watches this match from the own table.
	_tell_seats(place.name + (" schaut zu." if not place.id in _owners.values() else " ist wieder da." if place.name == before else " spielt jetzt mit."), peer)
	_send_match(peer)


func _keeps(place: Dictionary, for_good: bool) -> bool:
	if not place.id in _owners.values():
		return false
	place.away = true
	place.line = 0
	_deal()
	_tell_places()
	_tell_seats("%s %s. Solange spielt der Bot." % [place.name, "ist gegangen" if for_good else "hat keine Verbindung mehr"])
	return true


## Host: who plays which hero from now on, with the reason why.
func _tell_seats(text: String, but := 0) -> void:
	for guest: int in _guests:
		if guest != but:
			_link.send(guest, ["seats", _number, seats, bots, text])
	seats_changed.emit()
	told.emit(text)


# ---------------------------------------------------------------- messages

func _on_match_message(peer: int, message: Array) -> void:
	if role == Role.HOST:
		if _referee != null and message[0] in ["move", "again"] and message[1] == _number \
				and (message[0] == "again" or not _accept(_guests[peer], message[2])):
			_send_match(peer)
		return
	match message[0]:
		"match":
			if message[1] != _number:
				_repairs = 0
			_number = message[1]
			match_start = message[2]
			seats = message[3]
			bots = message[4]
			_from = message[5]
			course = []
			_called = true
			table_called.emit()
		"course":
			if message[1] == _number and message[2] == _from + course.size():
				course.append({"by": message[3], "entry": message[4], "mark": message[5]})
		"seats":
			if message[1] == _number and in_match():
				seats = message[2]
				bots = message[3]
				seats_changed.emit()
				told.emit(message[4])
		"over":
			if message[1] >= _number and in_match():
				_end_match()
				match_closed.emit()
