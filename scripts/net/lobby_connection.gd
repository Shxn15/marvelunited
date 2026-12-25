class_name LobbyConnection
extends Node
## The lobby of online matches over the wire (NetLink): one computer is the host, up to three
## friends join with the code it shows (InviteCode). Who sits there and with which hero is in the
## LobbyRoom; the host changes it and tells everybody. OnlineSession adds the match.
##
## A guest looks for the host next door first, at the addresses in the code, and a moment later also
## over the internet (Rendezvous). If its line goes dead, it knocks again by itself. The pass it got
## with its place, or else its name, brings it back there.

## Places, plan, connection or lobby are not what they were.
signal changed
## News for the table.
signal told(text: String)

enum Role {NONE, HOST, GUEST}

const HOST := LobbyRoom.HOST
const NOBODY := "Unter diesem Code antwortet niemand. Ist die Lobby noch offen?"
const OFFLINE := "In deinem Netz antwortet niemand, und übers Internet geht es gerade nicht."
const BLOCKED := "Eure Router lassen keine direkte Verbindung zu. Lasst jemand anderen die Lobby öffnen."
const OTHER_VERSION := "Ihr habt verschiedene Spielversionen. Alle brauchen dieselbe."
const GONE := "Die Verbindung zum Gastgeber ist weg."
const CLOSED := "Der Gastgeber hat die Lobby geschlossen."
## Milliseconds from the code to the place.
const GETTING_IN := 40000
## So long a guest knocks again after its line went dead: in the lobby and in a match.
const COMING_BACK := Vector2i(40000, 180000)
## The pause between two rounds of knocking, longer from one to the next up to the second; and how
## long the host is looked for only next door.
const KNOCK_AGAIN := Vector2i(1500, 15000)
const NEXT_DOOR := 600
## Rounds of a new guest, if the host is there but the routers stand in between.
const MOST_ROUNDS := 2
## A sign of life goes out this often. After this long without one the line counts as silent.
const BEAT := 1000
const SILENT := 6000

var role := Role.NONE
var room := LobbyRoom.new()
var me := 0
## The code of this lobby.
var code := ""
## What the host has chosen, for the lobbies of the guests: villain, difficulty, rules, locations.
var plan := {}
## Why it did not work the last time, for the lobby.
var problem := ""
## Guest: the line is dead and is being picked up again.
var lost := false

var _link := NetLink.new()
var _meeting := Rendezvous.new()
var _secret := PackedByteArray()
var _beat := 0
## Host: peer -> player; peer -> the question it has not answered yet; player -> pass.
var _guests := {}
var _questions := {}
var _passes := {}
## Guest: the way to the host and the peer that is the host; its own name, pass and choice; when it
## knocks again, when it looks for the host over the internet, and when it gives up.
var _way := {}
var _host := 0
var _name := ""
var _pass := PackedByteArray()
var _wish := ["", false]
## The host is on this computer: its port was taken here when this guest came in.
var _next_door := false
var _knock_at := 0
var _visit_at := 0
var _rounds := 0
var _in_round := false
var _give_up := 0


func _init() -> void:
	_link.opened.connect(_on_opened)
	_link.received.connect(_on_received)
	_link.closed.connect(_on_closed)
	_meeting.ready_to_meet.connect(_link.meet)


func _process(_delta: float) -> void:
	if _link.is_open():
		_link.poll()
	if role == Role.NONE:
		return
	_meeting.poll()
	var now := Time.get_ticks_msec()
	if role == Role.GUEST and (me == 0 or lost):
		_look_for_host(now)
	if role != Role.NONE and now >= _beat:
		_beat = now + BEAT
		_send_signs()


## Guest: one round after the other, until somebody answers. If the host has not said a word in the
## first one, it is not there.
func _look_for_host(now: int) -> void:
	if now > _give_up:
		_part(_why_not())
	elif _visit_at > 0:
		if now >= _visit_at:
			_visit_at = 0
			if _host == 0 and _may_go_out():
				_meeting.visit(_secret)
	elif _link.is_open() or _meeting.is_busy():
		return
	elif _in_round:
		_in_round = false
		if lost:
			_knock_at = now + clampi(KNOCK_AGAIN.x * _rounds * _rounds, KNOCK_AGAIN.x, KNOCK_AGAIN.y)
		elif not _meeting.answered or _rounds >= MOST_ROUNDS:
			_part(_why_not())
	elif now >= _knock_at:
		_in_round = true
		_rounds += 1
		_host = 0
		_visit_at = now + NEXT_DOOR
		_link.knock(_way.addresses, _way.port)


## A second window of this computer finds its host here or nowhere.
func _may_go_out() -> bool:
	return Rendezvous.exists() and not SecondWindow.is_this()


## Guest: how far it is on its way into the lobby.
func progress() -> String:
	return "SUCHE DEN GASTGEBER …" if not _meeting.answered else "GASTGEBER GEFUNDEN, VERBINDE …" if _rounds < MOST_ROUNDS else "NOCH EIN VERSUCH AUF ANDEREM WEG …"


func _why_not() -> String:
	return GONE if lost else BLOCKED if _meeting.answered else OFFLINE if _may_go_out() and not _meeting.is_online() else NOBODY


func _exit_tree() -> void:
	_link.close()
	_meeting.stop()


# ---------------------------------------------------------------- what the match adds

func in_match() -> bool:
	return false


## A message that is not about the lobby.
func _on_match_message(_peer: int, _message: Array) -> void:
	pass


## Host: somebody has a place now, new or again. `before` had it until then, "" for nobody.
func _on_arrived(_peer: int, _place: Dictionary, _before: String) -> void:
	pass


## Host: nobody plays at this place any more. False if the match does not need it either.
func _keeps(_place: Dictionary, _for_good: bool) -> bool:
	return false


## The lobby is gone, and with it the match.
func _end_match() -> void:
	pass


# ---------------------------------------------------------------- the lobby

## Opens a lobby of one's own; `code` then leads here.
func open_lobby(who: String, addresses: Array) -> bool:
	leave()
	if _link.host(InviteCode.PORT if NetLink.is_free(InviteCode.PORT) else 0) != OK:
		problem = "Es lässt sich keine Lobby öffnen."
		changed.emit()
		return false
	role = Role.HOST
	me = HOST
	_secret = InviteCode.fresh_secret()
	code = InviteCode.write(addresses, _link.port(), _secret)
	_meeting.wait(_secret)
	room.sit_down(who)
	changed.emit()
	return true


## Knocks at the lobby behind `text`. `changed` tells how it went: seated(), or `problem`. With the
## pass of an earlier time it is the old place again.
func join(text: String, who: String, first_try: Array = [], old_pass := PackedByteArray()) -> void:
	leave()
	var where := InviteCode.read(text)
	if where.is_empty():
		_part("Das ist kein gültiger Code. Bitte noch einmal prüfen.")
		return
	role = Role.GUEST
	code = InviteCode.write(where.addresses, where.port, where.secret)
	_name = who
	_pass = old_pass
	_secret = where.secret
	_way = {"addresses": first_try + where.addresses, "port": where.port}
	_look_again(0, GETTING_IN)
	changed.emit()


## Guest: a new row of rounds, the first after `pause`.
func _look_again(pause: int, patience: int) -> void:
	_host = 0
	_rounds = 0
	_in_round = false
	_knock_at = Time.get_ticks_msec() + pause
	_visit_at = 0
	_give_up = Time.get_ticks_msec() + patience


## In a lobby, and not only on the way there.
func seated() -> bool:
	return me != 0


## Whether this screen hears nothing from the host at the moment.
func stalled() -> bool:
	return role == Role.GUEST and seated() and (lost or _link.silence(_host) > SILENT)


## For a guest on the computer of its host (SecondWindow): not a word from there, and its port is
## free again. That game is gone, even if it did not say so.
func orphaned() -> bool:
	return role == Role.GUEST and _next_door and (lost or _link.silence(_host) > SILENT) and NetLink.is_free(_way.port)


func name_of(player: int) -> String:
	return room.of(player).get("name", "Spieler %d" % player)


## Host: whether friends from other homes find this lobby.
func outlook() -> Rendezvous.Outlook:
	return _meeting.outlook()


## For OnlineProfile: with it a game that was closed comes back to its place. Empty for the host.
func own_pass() -> PackedByteArray:
	return _pass if role == Role.GUEST and seated() else PackedByteArray()


## The hero this player looks at, or with `ready` takes. The host also chooses for its bots.
func pick(hero: String, ready: bool, id := me) -> void:
	if role == Role.HOST:
		if room.pick(id, hero, ready):
			_tell_places()
	elif seated():
		_wish = [hero, ready]
		_link.send(_host, ["pick", hero, ready])


## Host: a bot takes this hero, or a bot goes.
func add_bot(hero: String) -> void:
	if role == Role.HOST and room.places.size() < LobbyRoom.PLACES and room.taker(hero).is_empty():
		room.add_bot(hero)
		_tell_places()


func remove_bot(id: int) -> void:
	if role == Role.HOST and room.of(id).get("bot", false):
		room.remove(id)
		_tell_places()


## Host: what is going to be played.
func show_plan(p_plan: Dictionary) -> void:
	if role == Role.HOST and p_plan != plan:
		plan = p_plan
		_send_all(["plan", plan])
		changed.emit()


func _tell_places() -> void:
	_send_all(["places", room.places])
	changed.emit()


## Out of the lobby and of its match, for good.
func leave() -> void:
	if role == Role.NONE:
		problem = ""
		return
	_link.close()
	_clear()
	problem = ""
	changed.emit()


func _clear() -> void:
	_meeting.stop()
	role = Role.NONE
	me = 0
	code = ""
	plan = {}
	lost = false
	room = LobbyRoom.new()
	_wish = ["", false]
	_guests.clear()
	_questions.clear()
	_passes.clear()
	_end_match()


## Out of it against one's will.
func _part(why: String) -> void:
	_link.close()
	_clear()
	problem = why
	changed.emit()


## Signs of life; the host also notes how good the lines are.
func _send_signs() -> void:
	if role == Role.GUEST:
		if seated() and not lost:
			_link.send(_host, ["here"])
		return
	_send_all(["here"])
	for stranger: int in _questions.keys():
		if _link.silence(stranger) > GETTING_IN:
			_link.drop(stranger)
	if _note_lines(SILENT):
		_tell_places()


## Host: how good the lines are now. True if that is news.
func _note_lines(silent: int) -> bool:
	var news := false
	for peer: int in _guests:
		var place := room.of(_guests[peer])
		var line := _link.quality(peer, silent)
		news = news or place.line != line
		place.line = line
	return news


# ---------------------------------------------------------------- messages

func _send_all(message: Array) -> void:
	for guest: int in _guests:
		_link.send(guest, message)


func _on_opened(peer: int) -> void:
	_meeting.note_down("a line stands, %s" % _link.whereabouts(peer))
	if role == Role.HOST:
		_questions[peer] = Crypto.new().generate_random_bytes(16)
		_link.send(peer, ["hello", OnlineMessages.VERSION, _questions[peer]])
	else:
		_host = peer


func _on_received(peer: int, message: Array) -> void:
	if not OnlineMessages.fits(message):
		return
	if role == Role.GUEST:
		_as_guest(peer, message)
	elif role == Role.HOST and message[0] == "join" and _questions.has(peer):
		_let_in(peer, message[1], message[2], message[3], message[4], message[5])
	elif role == Role.HOST and _guests.has(peer):
		if message[0] != "pick":
			_on_match_message(peer, message)
		elif room.pick(_guests[peer], message[1], message[2]):
			_tell_places()
		else:
			_link.send(peer, ["places", room.places])


func _let_in(peer: int, version: int, content: String, who: String, proof: PackedByteArray, old_pass: PackedByteArray) -> void:
	var right := InviteCode.proof(_secret, _questions[peer]) == proof
	_questions.erase(peer)
	var place := _old_place(who, old_pass) if right else {}
	var no := "Dieser Code gilt nicht mehr." if not right else OTHER_VERSION if version != OnlineMessages.VERSION or content != OnlineMessages.content_mark() \
		else "Die Lobby ist schon voll." if place.is_empty() and not room.has_room() else ""
	if not no.is_empty():
		_link.send(peer, ["no", no])
		_link.drop(peer)
		return
	var before: String = place.get("name", "")
	if place.is_empty():
		place = room.sit_down(who)
	else:
		room.take_seat(place, who)
	_passes[place.id] = Crypto.new().generate_random_bytes(16)
	for old: int in _guests.keys():
		# Its old line, which has not been given up yet.
		if _guests[old] == place.id:
			_guests.erase(old)
			_link.drop(old)
	_guests[peer] = place.id
	_link.send(peer, ["welcome", place.id, _passes[place.id]])
	_link.send(peer, ["plan", plan])
	_tell_places()
	_on_arrived(peer, place, before)


## Host: the place that somebody who comes in had before. The pass proves whose it is. Without one
## it is a place that nobody plays at; the line of a game that has crashed is silent already.
func _old_place(who: String, old_pass: PackedByteArray) -> Dictionary:
	for id: int in _passes:
		if not old_pass.is_empty() and _passes[id] == old_pass and not room.of(id).is_empty():
			return room.of(id)
	_note_lines(BEAT * 5 / 2)
	return room.vacancy(who, in_match())


func _as_guest(peer: int, message: Array) -> void:
	match message[0]:
		"hello":
			if message[1] != OnlineMessages.VERSION:
				_part(OTHER_VERSION)
			else:
				_link.send(peer, ["join", OnlineMessages.VERSION, OnlineMessages.content_mark(), _name, InviteCode.proof(_secret, message[2]), _pass])
		"no":
			_part(message[1])
		"welcome":
			me = message[1]
			_pass = message[2]
			_next_door = not NetLink.is_free(_way.port)
			lost = false
			_meeting.stop()
			if not _wish[0].is_empty():
				pick(_wish[0], _wish[1])
		"places":
			if room.take_over(message[1]):
				changed.emit()
		"plan":
			plan = message[1]
			changed.emit()
		_:
			_on_match_message(peer, message)


func _on_closed(peer: int, for_good: bool) -> void:
	if role == Role.GUEST:
		if for_good or not seated():
			_part(CLOSED if for_good else GONE)
			return
		if not lost:
			lost = true
			_look_again(KNOCK_AGAIN.x, COMING_BACK.y if in_match() else COMING_BACK.x)
			changed.emit()
		return
	_questions.erase(peer)
	if not _guests.has(peer):
		return
	var place := room.of(_guests[peer])
	_guests.erase(peer)
	if not _keeps(place, for_good):
		room.remove(place.id)
		_tell_places()
