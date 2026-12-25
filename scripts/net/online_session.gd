class_name OnlineSession
extends Node
## Playing together on several computers: one is the host, up to three friends join with the code
## it shows (InviteCode). Lives below ReleaseSession, so lobby and connection outlast the scenes.
##
## The MatchReferee of the host has the say. A decision shows at once on the table where it was
## made and goes to the host, who passes it on to all in one order: the `course` of the match.
## Every screen plays it on a table of its own (OnlineTable).

## Players, connection or lobby are not what they were.
signal changed
## A match begins or has to be set up anew: the scene starts over and asks for take_table().
signal table_called
## Somebody else plays a hero from now on (see `seats`), or nobody is left at the other end.
signal seats_changed
## The host has ended the match for everybody.
signal match_closed
## News for the table.
signal told(text: String)

enum Role {NONE, HOST, GUEST}

const PLAYERS := 4
const HOST := 1
## Of the messages below. Another number means another version of the game.
const VERSION := 1
## What the entries of each message are.
const MESSAGES := {
	# From the host: a question that only the password answers, who a guest is, or why not.
	"hello": [TYPE_INT, TYPE_PACKED_BYTE_ARRAY],
	"welcome": [TYPE_INT],
	"no": [TYPE_STRING],
	"players": [TYPE_ARRAY],
	# Number of the match, everything a table needs, the seats, entries of the course before it.
	"match": [TYPE_INT, TYPE_DICTIONARY, TYPE_DICTIONARY, TYPE_INT],
	# Number of the match, place in the course, who, the decision, mark of the referee after it.
	"course": [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_DICTIONARY, TYPE_STRING],
	"seats": [TYPE_INT, TYPE_DICTIONARY, TYPE_STRING],
	"over": [TYPE_INT],
	# From a guest: version, content, name and proof; a decision; "my table went wrong".
	"join": [TYPE_INT, TYPE_STRING, TYPE_STRING, TYPE_PACKED_BYTE_ARRAY],
	"move": [TYPE_INT, TYPE_DICTIONARY],
	"again": [TYPE_INT],
}
## Where the host listens, if nothing else does.
const PORT := 24816
const NAME_PATH := "user://online_profile.cfg"
const NAME_LENGTH := 20
const NOBODY := "Unter diesem Code antwortet niemand. Ist die Lobby noch offen?"
const OTHER_VERSION := "Ihr habt verschiedene Spielversionen. Alle brauchen dieselbe."
## Milliseconds from the code to the seat.
const GETTING_IN := 12000
## So often a table is set up anew before it is given up.
const REPAIRS := 2

var role := Role.NONE
## {"id", "name"} of everybody in the lobby, the host first.
var players: Array = []
var me := 0
## The code of this lobby (host).
var code := ""
## Why it did not work the last time, for the lobby.
var problem := ""

## The match on the tables, as a save with the mark at that point: {"seed", "scenario", "journal",
## "mark"}. Empty while there is none.
var match_start := {}
## All decisions since then, in order: {"by": player, "entry": {...}, "mark": String}.
var course: Array = []
## Hero index -> player.
var seats := {}

var _link := NetLink.new()
var _referee: MatchReferee
## Tells the matches of this lobby apart.
var _number := 0
## Entries of the course before `match_start`.
var _from := 0
## No table has taken the match yet.
var _called := false
var _repairs := 0
var _secret := 0
var _name := ""
## Host: peer -> player; peer -> the question it has not answered yet.
var _guests := {}
var _questions := {}
## Guest: the peer that is the host, and when it gives up getting in.
var _host := 0
var _give_up := 0


## The one session of this game, created on first use.
static func of(release: ReleaseSessionService) -> OnlineSession:
	var session := release.get_node_or_null("OnlineSession") as OnlineSession
	if session == null:
		session = OnlineSession.new()
		session.name = "OnlineSession"
		release.add_child(session)
	return session


func _init() -> void:
	_link.opened.connect(_on_opened)
	_link.received.connect(_on_received)
	_link.closed.connect(_on_closed)
	_link.unanswered.connect(_fail.bind(NOBODY))


func _process(_delta: float) -> void:
	if _link.is_open():
		_link.poll()
	if role == Role.GUEST and me == 0 and Time.get_ticks_msec() > _give_up:
		_fail(NOBODY)


func _exit_tree() -> void:
	_link.close()


# ---------------------------------------------------------------- lobby

## Opens a lobby of one's own; `code` then leads here.
func open_lobby(who: String, addresses: Array) -> bool:
	leave()
	if _link.host(PORT if NetLink.is_free(PORT) else 0) != OK:
		problem = "Es lässt sich keine Lobby öffnen."
		changed.emit()
		return false
	role = Role.HOST
	me = HOST
	_secret = InviteCode.fresh_secret()
	code = InviteCode.write(addresses, _link.port(), _secret)
	players = [{"id": HOST, "name": _tidy(who, HOST)}]
	changed.emit()
	return true


## Knocks at the lobby behind `text`. `changed` tells how it went: seated(), or `problem`.
func join(text: String, who: String, first_try: Array = []) -> void:
	leave()
	var where := InviteCode.read(text)
	if where.is_empty():
		_fail("Das ist kein gültiger Code. Bitte noch einmal prüfen.")
		return
	role = Role.GUEST
	_name = who
	_secret = where.secret
	_give_up = Time.get_ticks_msec() + GETTING_IN
	_link.knock(first_try + where.addresses, where.port)
	changed.emit()


## In a lobby, and not only on the way there.
func seated() -> bool:
	return me != 0


func name_of(player: int) -> String:
	for known: Dictionary in players:
		if known.id == player:
			return known.name
	return "Spieler %d" % player


## Out of the lobby and of its match.
func leave() -> void:
	if role == Role.NONE:
		problem = ""
		return
	_link.close()
	_clear()
	problem = ""
	changed.emit()


func _clear() -> void:
	role = Role.NONE
	me = 0
	code = ""
	players = []
	_guests.clear()
	_questions.clear()
	_end_match()


func _fail(why: String) -> void:
	_link.close()
	_clear()
	problem = why
	changed.emit()


## Rows of the same name would be a riddle.
func _tidy(who: String, id: int) -> String:
	var text := who.strip_edges().left(NAME_LENGTH)
	if text.is_empty():
		text = "Spieler %d" % id
	return text if players.all(func(known: Dictionary) -> bool: return known.name != text) else "%s (%d)" % [text, id]


# ---------------------------------------------------------------- match

func in_match() -> bool:
	return not match_start.is_empty()


## A match waits for a table to be set up.
func calls() -> bool:
	return _called


## The match for the table that is being set up now, {} if it is one of this computer alone. The
## host opens a new one for all in the lobby; `scenario` has the heroes in it. A guest who starts
## a match alone does not wait for the host any longer.
func take_table(db: ContentDB, scenario: Dictionary, seed_value := 0) -> Dictionary:
	if _called:
		_called = false
		return match_start
	if role == Role.GUEST:
		leave()
	if role != Role.HOST or players.size() < 2 or not suits(scenario):
		_end_match()
		return {}
	_open_match(db, scenario, seed_value)
	return match_start


## Training, tutorial and the solo mode are for one person.
static func suits(scenario: Dictionary) -> bool:
	return not (scenario.get("heroes", []).is_empty() or scenario.get("training", false) or scenario.get("tutorial", false) \
		or scenario.get("solo", false) or scenario.get("challenges", {}).get("solo", false))


func _open_match(db: ContentDB, scenario: Dictionary, seed_value: int) -> void:
	_number += 1
	_repairs = 0
	seats = {}
	# Until everybody chooses a hero in the lobby: in turn, the host first.
	for i in scenario.heroes.size():
		seats[i] = players[i % players.size()].id
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	_referee = MatchReferee.new(db, scenario, seed_value if seed_value != 0 else maxi(1, dice.randi()), seats, HOST)
	_from = 0
	_begin()
	for guest: int in _guests:
		_send_match(guest)


## The match from here on, as the referee has it.
func _begin() -> void:
	match_start = _referee.record()
	match_start.mark = MatchReferee.mark(_referee.table)
	course = []


func _send_match(guest: int) -> void:
	var start := _referee.record()
	start.mark = MatchReferee.mark(_referee.table)
	_link.send(guest, ["match", _number, start, seats, _from + course.size()])


## A decision made at this table, where it already shows. False: the referee knows better.
func submit(entry: Dictionary) -> bool:
	if role == Role.HOST:
		return _accept(HOST, entry)
	_link.send(_host, ["move", _number, entry])
	return true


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
	_called = false


## Host: makes the decision on the referee's table and tells everybody.
func _accept(player: int, entry: Dictionary) -> bool:
	if _referee == null or not _referee.take(player, entry):
		return false
	var mark := MatchReferee.mark(_referee.table)
	_send_all(["course", _number, _from + course.size(), player, entry, mark])
	course.append({"by": player, "entry": entry, "mark": mark})
	return true


# ---------------------------------------------------------------- messages

func _send_all(message: Array) -> void:
	for guest: int in _guests:
		_link.send(guest, message)


func _on_opened(peer: int) -> void:
	if role == Role.HOST:
		_questions[peer] = Crypto.new().generate_random_bytes(16)
		_link.send(peer, ["hello", VERSION, _questions[peer]])
	else:
		_host = peer


func _on_received(peer: int, message: Array) -> void:
	var shape: Array = MESSAGES.get(message[0], [])
	if shape.is_empty() or message.size() != shape.size() + 1:
		return
	for i in shape.size():
		if typeof(message[i + 1]) != shape[i]:
			return
	if role == Role.HOST:
		_as_host(peer, message)
	elif role == Role.GUEST:
		_as_guest(message)


func _as_host(peer: int, message: Array) -> void:
	if message[0] == "join":
		if _questions.has(peer):
			_let_in(peer, message[1], message[2], message[3], message[4])
	elif _guests.has(peer) and _referee != null and message[1] == _number:
		match message[0]:
			"move":
				if not _accept(_guests[peer], message[2]):
					_send_match(peer)
			"again":
				_send_match(peer)


func _let_in(peer: int, version: int, content: String, who: String, proof: PackedByteArray) -> void:
	var right := InviteCode.proof(_secret, _questions[peer]) == proof
	_questions.erase(peer)
	var no := "Dieser Code gilt nicht mehr." if not right else OTHER_VERSION if version != VERSION or content != content_mark() \
		else "Die Lobby ist schon voll." if players.size() >= PLAYERS else ""
	if not no.is_empty():
		_link.send(peer, ["no", no])
		_link.drop(peer)
		return
	var id := HOST + 1
	while players.any(func(known: Dictionary) -> bool: return known.id == id):
		id += 1
	players.append({"id": id, "name": _tidy(who, id)})
	_guests[peer] = id
	_link.send(peer, ["welcome", id])
	_send_all(["players", players])
	changed.emit()


func _as_guest(message: Array) -> void:
	match message[0]:
		"hello":
			if message[1] != VERSION:
				_fail(OTHER_VERSION)
			else:
				_link.send(_host, ["join", VERSION, content_mark(), _name, InviteCode.proof(_secret, message[2])])
		"no":
			_fail(message[1])
		"welcome":
			me = message[1]
		"players":
			players = message[1]
			changed.emit()
		"match":
			if message[1] != _number:
				_repairs = 0
			_number = message[1]
			match_start = message[2]
			seats = message[3]
			_from = message[4]
			course = []
			_called = true
			table_called.emit()
		"course":
			if message[1] == _number and message[2] == _from + course.size():
				course.append({"by": message[3], "entry": message[4], "mark": message[5]})
		"seats":
			if message[1] == _number and in_match():
				seats = message[2]
				seats_changed.emit()
				told.emit(message[3])
		"over":
			if message[1] == _number and in_match():
				_end_match()
				match_closed.emit()


func _on_closed(peer: int) -> void:
	if role == Role.GUEST:
		var playing := in_match()
		_fail("Die Verbindung zum Gastgeber ist weg.")
		if playing:
			seats_changed.emit()
			told.emit("Die Verbindung zum Gastgeber ist weg. Du kannst allein weiterspielen.")
		return
	_questions.erase(peer)
	if not _guests.has(peer):
		return
	var player: int = _guests[peer]
	var gone := name_of(player)
	_guests.erase(peer)
	players = players.filter(func(known: Dictionary) -> bool: return known.id != player)
	_send_all(["players", players])
	changed.emit()
	if in_match() and player in seats.values():
		# The referee knows the same dictionary.
		for hero: int in seats:
			if seats[hero] == player:
				seats[hero] = HOST
		var text := "%s ist nicht mehr dabei. %s spielt weiter." % [gone, name_of(HOST)]
		_send_all(["seats", _number, seats, text])
		if _guests.is_empty():
			# Nobody is left to play with: from here on it is a match like any other.
			_end_match()
		seats_changed.emit()
		told.emit(text)


# ---------------------------------------------------------------- this computer

static func my_name() -> String:
	var config := ConfigFile.new()
	config.load(NAME_PATH)
	return str(config.get_value("profile", "name", ""))


static func remember_name(who: String) -> void:
	var config := ConfigFile.new()
	config.set_value("profile", "name", who.strip_edges())
	config.save(NAME_PATH)


## The same on two computers whose heroes, villains and locations are the same.
static func content_mark() -> String:
	var sum := HashingContext.new()
	sum.start(HashingContext.HASH_MD5)
	for path: String in ["chaos.json", "scenario.json"] + _data_files("heroes") + _data_files("villains") + _data_files("locations"):
		# Git may give the lines of a text another ending on Windows.
		sum.update((path + FileAccess.get_file_as_string("res://data/" + path).replace("\r", "")).to_utf8_buffer())
	return sum.finish().hex_encode()


static func _data_files(folder: String) -> Array:
	var files := Array(DirAccess.get_files_at("res://data/" + folder)).filter(func(file: String) -> bool: return file.ends_with(".json"))
	files.sort()
	return files.map(func(file: String) -> String: return folder + "/" + file)
