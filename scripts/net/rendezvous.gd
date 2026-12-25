class_name Rendezvous
extends RefCounted
## How computers in different homes find each other without a server of ours. A router lets in only
## answers to what somebody inside has sent, and outside its computers have another address. So both
## sides ask how a socket of theirs looks from outside (Stun), tell each other through a Mailbox,
## sealed with the password of the code, and then send to each other at the same time. Either router
## takes the packets of the other side for answers, and from then on the line goes straight from one
## computer to the other (NetLink.meet).
##
## The host waits at the mailbox as long as the lobby is open. A guest leaves its ways there, the
## host leaves its own in return. If one of the routers is known to use another port for every
## partner, the host also asks its own to open a door (RouterDoor); in the second try both do. Over
## IPv6 no router changes anything, so no door is needed there. Two in the same home get to each
## other this way too if the firewall of the host has kept the first knocking out.

## Both sides: the other one is on its way to `own_port`, and `ways` lead to it: [address, port, Way],
## the best first.
signal ready_to_meet(own_port: int, ways: Array)

## The address in the own home; a door that is open for everybody; the address of an ordinary
## router; that of a router which will use another port this time; an address in a network that a
## program like Tailscale has laid between the two.
enum Way {HOME, DOOR, SEEN, GUESS, TUNNEL}
## The best first: in the first try and every other one, and in those between.
const ORDER := [Way.HOME, Way.DOOR, Way.SEEN, Way.GUESS, Way.TUNNEL]
const OTHER_ORDER := [Way.TUNNEL, Way.DOOR, Way.SEEN, Way.GUESS, Way.HOME]
## Host: what friends from other homes can expect. HARD: they get in if their own router is easy.
enum Outlook {ASKING, GOOD, HARD, NONE}

## Milliseconds: a guest leaves its note again after AGAIN without an answer, and gives this try up
## after PATIENCE; if the host is there but needs longer, after WAIT. The outlook is clear after CLEAR.
const AGAIN := 2500
const PATIENCE := 6000
const WAIT := 9000
const CLEAR := 5000
## At the same time. More than a full lobby would be somebody who wants to do harm.
const MOST_VISITS := 6
const MOST_WAYS := 8
const MOST_HOMES := 3
const Server := preload("res://scripts/tv/local_server.gd")

## Guest: the host has said a word.
var answered := false

var _box := Mailbox.new()
var _seal: Sealed
var _hosting := false
var _stun: Stun
var _door: RouterDoor
## The own router opens no door; asking again would only take time.
var _doorless := false
var _since := 0
var _seen: Outlook = Outlook.ASKING
## Guest: its number, that of this try, its ways and the note about them, when that goes out again,
## and the end of the try.
var _me := 0
var _try := 0
var _ways: Array = []
var _note := ""
var _again := 0
var _until := 0
## Host: "guest:try" -> {"from", "try", "ways", "fickle", "stun", "door", "note"}; the ways of the guest
var _visits := {}


func _init() -> void:
	_box.arrived.connect(_on_note)


static func exists() -> bool:
	return Mailbox.exists()


## Host: waits for guests who know the password.
func wait(password: PackedByteArray) -> void:
	_begin(password)
	_hosting = true
	if exists():
		_stun = Stun.new()


func outlook() -> Outlook:
	return _seen


func _look_out() -> void:
	var known := _stun != null and _stun.poll()
	var now := Outlook.GOOD
	if Time.get_ticks_msec() - _since < CLEAR and not (known and _box.listening):
		now = Outlook.ASKING
	elif not known or not _box.listening or _stun.ways.is_empty():
		now = Outlook.NONE
	elif _stun.fickle:
		now = Outlook.HARD
	if now != _seen:
		_seen = now
		note_down("outlook %s, mailbox %s, from outside %s" % [Outlook.keys()[now], _box.listening, _kinds(_all_ways(_stun, null)) if known else "?"])


## Guest: one more try to meet the host, with a new socket.
func visit(password: PackedByteArray) -> void:
	if _me == 0:
		_begin(password)
		_me = Crypto.new().generate_random_bytes(8).decode_s64(0) | 1
	_try += 1
	_note = ""
	_door = null
	_stun = Stun.new()
	_until = Time.get_ticks_msec() + PATIENCE + RouterDoor.LOOKING * 4


## Guest: this try may still lead to a meeting.
func is_busy() -> bool:
	return _me != 0 and _stun != null and Time.get_ticks_msec() < _until


## Guest: the internet is there.
func is_online() -> bool:
	return _box.listening


## For the log file of the game, in case it does not work somewhere. Addresses are left out.
func note_down(what: String) -> void:
	if exists():
		print("Online %.1f s: %s" % [(Time.get_ticks_msec() - _since) / 1000.0, what])


static func _kinds(ways: Array) -> String:
	return ", ".join(ways.map(func(way: Array) -> String: return "%s v%d" % [Way.keys()[way[2]], 6 if ":" in way[0] else 4])) if not ways.is_empty() else "nothing"


func _begin(password: PackedByteArray) -> void:
	stop()
	_since = Time.get_ticks_msec()
	_seal = Sealed.new(password)
	_box.open(Sealed.derive(password, "place").hex_encode().left(40))


func stop() -> void:
	_box.close()
	_hosting = false
	_visits.clear()
	_stun = null
	_door = null
	_doorless = false
	_note = ""
	_me = 0
	_try = 0
	_seen = Outlook.ASKING
	answered = false


func poll() -> void:
	_box.poll()
	if _hosting:
		if exists():
			_look_out()
		for visit: Dictionary in _visits.values():
			_go_on(visit)
	elif _me != 0 and _stun != null:
		_go_on_visiting()


static func _has_ipv6(ways: Array) -> bool:
	return ways.any(func(way: Array) -> bool: return ":" in way[0])


## Whether the router has said yes or no, or needs no question.
func _asked(door: RouterDoor) -> bool:
	if door == null:
		return true
	if not door.poll():
		return false
	_doorless = door.way.is_empty()
	return true


## Everything that leads to the port of `stun`.
static func _all_ways(stun: Stun, door: RouterDoor) -> Array:
	var ways := []
	if door != null and not door.way.is_empty():
		ways.append(door.way + [Way.DOOR])
	for way: Array in stun.ways:
		if door == null or way != door.way:
			ways.append(way + [Way.GUESS if stun.fickle and ":" not in way[0] else Way.SEEN])
	for address: String in Server.interfaces().slice(0, MOST_HOMES):
		ways.append([address, stun.port, Way.HOME])
	for address in IP.get_local_addresses():
		# Neither of this computer alone, nor the one from outside, if there is no router at all.
		var known: bool = Server.private_ipv4(address) or address.get_slice(".", 0) in ["127", "169"] or ways.any(func(way: Array) -> bool: return way[0] == address)
		if ":" not in address and not known:
			ways.append([address, stun.port, Way.TUNNEL])
	return ways.slice(0, MOST_WAYS)


## The ways of the other side, the best first. An address in a home says something only to somebody
## in the same one: both look the same from outside then, and their addresses begin alike. One in a
## tunnel is of use to somebody who has one too. Each side knocks only at the first way: the guest
## takes IPv6 where there is both, the host IPv4, and `crosswise` the other way round.
static func in_order(theirs: Array, own: Array, hosting: bool, crosswise: bool) -> Array:
	var together := _outside(theirs) == _outside(own)
	var useful := theirs.filter(func(way: Array) -> bool: return way[2] not in [Way.HOME, Way.TUNNEL] or ((together or way[2] == Way.TUNNEL)
		and own.any(func(mine: Array) -> bool: return mine[2] == way[2] and _begins_like(mine[0], way[0], 3 if way[2] == Way.HOME else 1))))
	var order := OTHER_ORDER if crosswise else ORDER
	var rank := func(way: Array) -> int: return order.find(way[2]) * 2 + int((":" in way[0]) == (hosting != crosswise))
	useful.sort_custom(func(a: Array, b: Array) -> bool: return rank.call(a) < rank.call(b))
	return useful


## Two IPv4 addresses with the same first numbers.
static func _begins_like(one: String, other: String, numbers: int) -> bool:
	return one.split(".").slice(0, numbers) == other.split(".").slice(0, numbers)


static func _outside(ways: Array) -> Array:
	var found := []
	for way: Array in ways:
		if way[2] in [Way.SEEN, Way.GUESS] and ":" not in way[0] and way[0] not in found:
			found.append(way[0])
	found.sort()
	return found


# ---------------------------------------------------------------- guest

func _go_on_visiting() -> void:
	var now := Time.get_ticks_msec()
	if _note.is_empty():
		if not _stun.poll():
			return
		if _door == null and _try > 1 and not _doorless:
			_door = RouterDoor.new(_stun.port)
		if not _asked(_door):
			return
		_ways = _all_ways(_stun, _door)
		_note = _seal.write({"from": _me, "try": _try, "ways": _ways, "fickle": _stun.fickle})
		note_down("try %d, mailbox %s, own ways %s" % [_try, _box.listening, _kinds(_ways)])
		_again = 0
		_until = now + PATIENCE
	if _box.listening and now >= _again:
		_again = now + AGAIN
		_box.leave(_note)


# ---------------------------------------------------------------- host

func _go_on(visit: Dictionary) -> void:
	if not visit.note.is_empty() or not visit.stun.poll():
		return
	var over_ipv6: bool = _has_ipv6(visit.ways) and _has_ipv6(visit.stun.ways)
	if visit.door == null and not _doorless and (visit.try > 1 or ((visit.fickle or visit.stun.fickle) and not over_ipv6)):
		visit.door = RouterDoor.new(visit.stun.port)
		_box.leave(_seal.write({"to": visit.from, "try": visit.try, "ways": [], "fickle": visit.stun.fickle, "wait": true}))
	if not _asked(visit.door):
		return
	var own := _all_ways(visit.stun, visit.door)
	visit.note = _seal.write({"to": visit.from, "try": visit.try, "ways": own, "fickle": visit.stun.fickle})
	_box.leave(visit.note)
	_meet(visit.stun.port, in_order(visit.ways, own, true, visit.try % 2 == 0), visit.try, own)


# ---------------------------------------------------------------- notes

func _on_note(text: String) -> void:
	var note := _seal.read(text)
	if not (note.get("try") is int and note.get("ways") is Array and note.get("fickle") is bool and note.ways.size() <= MOST_WAYS and note.ways.all(_is_way)):
		return
	if _hosting and note.get("from") is int:
		_let_come(note)
	elif not _hosting and _me != 0 and note.get("to") is int and note.to == _me:
		answered = true
		if note.try != _try or _stun == null:
			return
		if note.has("wait"):
			_until = Time.get_ticks_msec() + WAIT
			_again = _until
			return
		var own_port := _stun.port
		_stun = null
		_meet(own_port, in_order(note.ways, _ways, false, _try % 2 == 0), _try, _ways)


func _let_come(note: Dictionary) -> void:
	var number := "%d:%d" % [note.from, note.try]
	if _visits.has(number):
		# The answer may have been lost.
		if not _visits[number].note.is_empty():
			_box.leave(_visits[number].note)
		return
	if _visits.size() >= MOST_VISITS:
		_visits.erase(_visits.keys()[0])
	_visits[number] = {"from": note.from, "try": note.try, "ways": note.ways, "fickle": note.fickle, "stun": Stun.new(), "door": null, "note": ""}


func _meet(own_port: int, ways: Array, number: int, own: Array) -> void:
	note_down("try %d, going to %s, coming from %s" % [number, _kinds(ways), _kinds(own)])
	ready_to_meet.emit(own_port, ways)


static func _is_way(way: Variant) -> bool:
	return way is Array and way.size() == 3 and way[0] is String and way[0].is_valid_ip_address() and way[1] is int and way[1] > 0 and way[1] < 65536 and way[2] in ORDER
