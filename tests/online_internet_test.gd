extends "res://tests/online_seats.gd"
## The way over the internet to a lobby (Rendezvous), without the internet: a mailbox and servers that
## tell an address (STUN) run in this test. Notes that nobody else can read; the best way to the other
## side; a guest who finds nobody next door, a match, a dead line and the way back; what a guest is
## told when it does not work.
## godot --headless --path . --script res://tests/online_internet_test.gd

var office := Office.new()
var outside := Outside.new()
var elsewhere := Outside.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	assert(not Rendezvous.exists() and not RouterDoor.allowed, "a test never goes to the internet by itself")
	process_frame.connect(func() -> void:
		office.poll()
		outside.poll()
		elsewhere.poll())
	_check_seal()
	_check_answers()
	_check_order()
	Mailbox.ear = "ws://127.0.0.1:%d/%%s/ws" % office.ears.get_local_port()
	Mailbox.slot = "http://127.0.0.1:%d/%%s" % office.slots.get_local_port()
	Stun.servers = [["127.0.0.1", outside.port()], ["127.0.0.1", elsewhere.port()]]
	await _check_mailbox()
	await _check_stun()
	await _check_way()
	await _check_failures()
	print("ONLINE_INTERNET_OK")
	quit(0)


## A public mailbox like ntfy.sh. One door for those who listen (WebSocket), one for notes (HTTP).
class Office extends RefCounted:
	var ears := TCPServer.new()
	var slots := TCPServer.new()
	var listeners: Array[WebSocketPeer] = []
	var letters: Array[StreamPeerTCP] = []
	var texts := {}
	## Every note that was left: [name, text]. So many more are turned away.
	var notes: Array = []
	var refusals := 0
	## Nobody can listen at this place.
	var deaf := ""

	func _init() -> void:
		assert(ears.listen(0, "127.0.0.1") == OK and slots.listen(0, "127.0.0.1") == OK)

	func poll() -> void:
		while ears.is_connection_available():
			var listener := WebSocketPeer.new()
			listener.accept_stream(ears.take_connection())
			listeners.append(listener)
		while slots.is_connection_available():
			letters.append(slots.take_connection())
		for listener: WebSocketPeer in listeners.duplicate():
			listener.poll()
			var fresh := listener.get_ready_state() == WebSocketPeer.STATE_OPEN and not listener.has_meta("name")
			if fresh:
				listener.set_meta("name", listener.get_requested_url().get_slice("/", 3))
				listener.send_text(JSON.stringify({"event": "open"}))
			if listener.get_ready_state() == WebSocketPeer.STATE_CLOSED:
				listeners.erase(listener)
			elif fresh and listener.get_meta("name") == deaf:
				listener.close()
		for letter: StreamPeerTCP in letters.duplicate():
			letter.poll()
			if letter.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				letters.erase(letter)
				continue
			if letter.get_available_bytes() > 0:
				texts[letter] = texts.get(letter, "") + letter.get_utf8_string(letter.get_available_bytes())
			var parts: PackedStringArray = texts.get(letter, "").split("\r\n\r\n", true, 1)
			if parts.size() == 2 and parts[1].to_utf8_buffer().size() >= int(parts[0].to_lower().get_slice("content-length: ", 1).get_slice("\r\n", 0)):
				texts.erase(letter)
				_take(letter, parts[0].get_slice(" ", 1).trim_prefix("/"), parts[1], parts[0])

	func _take(letter: StreamPeerTCP, name: String, text: String, head: String) -> void:
		assert(head.begins_with("POST ") and head.contains("Cache: no") and head.contains("Firebase: no"))
		refusals -= 1
		letter.put_data(("HTTP/1.1 %s\r\nContent-Length: 2\r\n\r\n{}" % ("200 OK" if refusals < 0 else "429 Too Many Requests")).to_utf8_buffer())
		if refusals < 0:
			notes.append([name, text])
			for listener in listeners:
				if listener.get_meta("name", "") == name:
					listener.send_text(JSON.stringify({"event": "message", "message": text}))

	func hang_up() -> void:
		for listener in listeners:
			listener.close()


## Tells everybody how they look from outside; behind a difficult router that is another port for
## everyone who asks.
class Outside extends RefCounted:
	var socket := PacketPeerUDP.new()
	var shift := 0
	var silent := false
	var asked := 0

	func _init() -> void:
		assert(socket.bind(0, "127.0.0.1") == OK)

	func port() -> int:
		return socket.get_local_port()

	func poll() -> void:
		while socket.get_available_packet_count() > 0:
			var question := socket.get_packet()
			asked += 1
			if silent:
				continue
			assert(question.size() == Stun.HEAD and question.slice(0, 8) == PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42]))
			var hidden := Stun._number((socket.get_packet_port() + shift) ^ 0x2112, 2) + Stun._number(0x7F000001 ^ Stun.COOKIE, 4)
			socket.set_dest_address(socket.get_packet_ip(), socket.get_packet_port())
			socket.put_packet(PackedByteArray([1, 1, 0, 12]) + question.slice(4) + PackedByteArray([0, 0x20, 0, 8, 0, 1]) + hidden)


func _check_seal() -> void:
	var password := InviteCode.fresh_secret()
	var seal := Sealed.new(password)
	var note := {"from": 5, "ways": [["203.0.113.7", 52311, 2]], "text": "x".repeat(30)}
	for length in 40:
		note.text = "x".repeat(length)
		assert(Sealed.new(password).read(seal.write(note)) == note)
	var text := seal.write(note)
	assert(text != seal.write(note) and Sealed.new(InviteCode.fresh_secret()).read(text).is_empty())
	assert(not Marshalls.base64_to_raw(text).get_string_from_ascii().contains("203") and Sealed.derive(password, "place") != Sealed.derive(password, "note"))
	# Changed on the way, cut off, or something else altogether.
	var bytes := Marshalls.base64_to_raw(text)
	for at in range(0, bytes.size(), 7):
		var other := bytes.duplicate()
		other[at] ^= 4
		assert(seal.read(Marshalls.raw_to_base64(other)).is_empty(), str(at))
	for nonsense: String in ["", "Hallo", "äöü", "AAAA", text.left(-4), text + "AAAA", Marshalls.raw_to_base64(PackedByteArray([1, 2, 3]))]:
		assert(seal.read(nonsense).is_empty(), nonsense)


## The answers printed in RFC 5769.
func _check_answers() -> void:
	var sign := "b7e7a701bc34d686fa87dfae".hex_decode()
	var known := "2112a442b7e7a701bc34d686fa87dfae8022000b7465737420766563746f7220"
	var four := ("0101003c" + known + "002000080001a147e112a643000800142b91f599fd9e90c38c7489f92af9ba53f06be7d780280004c07d4c96").hex_decode()
	var six := ("01010048" + known + "002000140002a1470113a9faa5d3f179bc25f4b5bed2b9d900080014a382954e4be67bf11784c97c8292c275bfe3ed4180280004c8fb0b4c").hex_decode()
	assert(Stun.read(four, sign) == ["192.0.2.1", 32853])
	assert(Stun.read(six, sign) == ["2001:db8:1234:5678:11:2233:4455:6677", 32853])
	# The plain address of older servers, an answer to somebody else, half of one, a question.
	assert(Stun.read(("0101000c2112a442" + sign.hex_encode() + "000100080001cb20c0a80207").hex_decode(), sign) == ["192.168.2.7", 52000])
	assert(Stun.read(four, "000000000000000000000000".hex_decode()).is_empty() and Stun.read(Stun._request(sign), sign).is_empty())
	for length in four.size():
		var part := Stun.read(four.slice(0, length), sign)
		assert(part.is_empty() or part == ["192.0.2.1", 32853], str(length))
	assert(["1.2.3.4", "93.184.1.1", "100.128.0.1", "172.32.0.1"].all(RouterDoor.is_public)
		and not ["", "10.0.0.1", "192.168.2.1", "172.16.0.1", "100.64.0.1", "127.0.0.1", "169.254.1.1", "0.0.0.0", "2001:db8::1"].any(RouterDoor.is_public))


func _check_order() -> void:
	var home := ["192.168.178.20", 5000, Rendezvous.Way.HOME]
	var seen := ["203.0.113.7", 5000, Rendezvous.Way.SEEN]
	var guess := ["203.0.113.7", 6000, Rendezvous.Way.GUESS]
	var door := ["203.0.113.7", 5000, Rendezvous.Way.DOOR]
	var six := ["2001:db8:0:0:0:0:0:7", 5000, Rendezvous.Way.SEEN]
	var theirs := [home, seen, guess, door, six]
	# From another home, although the addresses inside are alike.
	var own := [["192.168.178.31", 7000, Rendezvous.Way.HOME], ["198.51.100.4", 7000, Rendezvous.Way.SEEN]]
	assert(Rendezvous.in_order(theirs, own, false, false) == [door, six, seen, guess])
	assert(Rendezvous.in_order(theirs, own, true, false) == [door, seen, six, guess])
	assert(Rendezvous.in_order([seen, six], own, false, true) == [seen, six] and Rendezvous.in_order([seen, six], own, true, true) == [six, seen])
	# From the same one: the address at home, the second time as the last.
	own[1][0] = "203.0.113.7"
	assert(Rendezvous.in_order(theirs, own, false, false)[0] == home and Rendezvous.in_order(theirs, own, true, true) == [door, six, seen, guess, home])
	own[0][0] = "192.168.56.1"
	assert(home not in Rendezvous.in_order(theirs, own, false, false))
	# A tunnel, if both have one: as the last, the second time as the first.
	var tunnel := ["100.101.1.7", 5000, Rendezvous.Way.TUNNEL]
	theirs.append(tunnel)
	assert(tunnel not in Rendezvous.in_order(theirs, own, false, true))
	own.append(["100.70.2.2", 7000, Rendezvous.Way.TUNNEL])
	assert(Rendezvous.in_order(theirs, own, false, false).back() == tunnel and Rendezvous.in_order(theirs, own, true, true)[0] == tunnel)
	own[2][0] = "26.1.2.3"
	assert(tunnel not in Rendezvous.in_order(theirs, own, false, true))
	assert(theirs.all(Rendezvous._is_way) and not [[], home.slice(0, 2), ["Heim", 5, 0], ["1.2.3.4", 0, 0], ["1.2.3.4", 5, 9], ["1.2.3.4", 5.0, 0], "x"].any(Rendezvous._is_way))


func _check_mailbox() -> void:
	var boxes: Array[Mailbox] = [Mailbox.new(), Mailbox.new(), Mailbox.new()]
	var heard := [[], [], []]
	for i in 3:
		boxes[i].arrived.connect(func(note: String) -> void: heard[i].append(note))
		boxes[i].open("hier" if i < 2 else "dort")
	var poll := func(done: Callable) -> Callable: return func() -> bool:
		for box in boxes:
			box.poll()
		return done.call()
	await _until(poll.call(func() -> bool: return boxes.all(func(box: Mailbox) -> bool: return box.listening)), "the ears")
	for note: String in ["eins", "zwei", "drei"]:
		boxes[0].leave(note)
	await _until(poll.call(func() -> bool: return heard[0].size() == 3 and heard[1].size() == 3), "three notes")
	assert(heard[0] == ["eins", "zwei", "drei"] and heard[1] == heard[0] and heard[2].is_empty())
	# Turned away twice, then taken; turned away three times it is lost, and the next one goes out.
	office.refusals = 2
	boxes[1].leave("vier")
	await _until(poll.call(func() -> bool: return heard[0].size() == 4), "the note after two refusals")
	office.refusals = Mailbox.TRIES
	boxes[1].leave("weg")
	boxes[1].leave("fünf")
	await _until(poll.call(func() -> bool: return heard[0].size() == 5), "the note after a lost one")
	assert(heard[0].slice(3) == ["vier", "fünf"])
	# The line is cut: it listens again by itself.
	office.hang_up()
	await _until(poll.call(func() -> bool: return not boxes[0].listening), "the cut")
	await _until(poll.call(func() -> bool: return boxes[0].listening and boxes[1].listening), "the ears again")
	boxes[0].leave("sechs")
	await _until(poll.call(func() -> bool: return heard[1].back() == "sechs"), "a note after the cut")
	for box in boxes:
		box.close()


func _check_stun() -> void:
	var stun := Stun.new()
	await _until(stun.poll, "the address from outside")
	assert(stun.port > 0 and stun.ways == [["127.0.0.1", stun.port]] and not stun.fickle and NetLink.is_free(stun.port))
	elsewhere.shift = 7
	stun = Stun.new()
	await _until(stun.poll, "two addresses")
	stun.ways.sort()
	assert(stun.ways == [["127.0.0.1", stun.port], ["127.0.0.1", stun.port + 7]] and stun.fickle)
	# Only one of them answers; nobody does.
	elsewhere.silent = true
	stun = Stun.new()
	await _until(stun.poll, "one address")
	assert(stun.ways.size() == 1 and not stun.fickle)
	outside.silent = true
	stun = Stun.new()
	await _until(stun.poll, "no address")
	assert(stun.ways.is_empty() and stun.port > 0)
	for server: Outside in [outside, elsewhere]:
		server.silent = false
		server.shift = 0


## A friend in another home. Next door nobody answers there: the code leads to a port of this
## computer at which nothing listens.
func _code_for_elsewhere(host: OnlineSession) -> String:
	var where := InviteCode.read(host.code)
	return InviteCode.write(["127.0.0.1"], 9, where.secret)


func _check_way() -> void:
	NetLink.patience = Vector2i(400, 900)
	office.notes.clear()
	var seats: Array[Seat] = [Seat.new(root, 1), Seat.new(root, 2), Seat.new(root, 3)]
	var host := seats[0].session
	var guest := seats[1].session
	assert(host.open_lobby("Anna", HERE) and host.outlook() == Rendezvous.Outlook.ASKING)
	await _until(func() -> bool: return host.outlook() == Rendezvous.Outlook.GOOD, "a good outlook")
	guest.join(_code_for_elsewhere(host), "Ben")
	await _until(guest.seated, "the friend from another home")
	assert(host.room.places.size() == 2 and host._link._wires.size() == 2 and guest._link._wires.size() == 1 and not guest._next_door)
	assert(not guest._meeting.is_busy() and office.listeners.size() <= 2)
	# In the mailbox nobody else finds out anything, not even who is there.
	assert(office.notes.size() == 2 and office.notes[0][0] == office.notes[1][0] and office.notes[0][0].length() == 40)
	for note: Array in office.notes:
		var bytes := Marshalls.base64_to_raw(note[1])
		assert(bytes.size() > 100 and not bytes.get_string_from_ascii().contains("ways") and not (note[0] + note[1]).contains(host.code.replace("-", "")))
	# Another one from next door, as always.
	seats[2].session.join(host.code, "Mia")
	await _until(func() -> bool: return seats[2].session.seated() and guest.room.places.size() == 3, "the friend from next door")
	assert(office.notes.size() == 2 and seats[2].session._next_door)
	var team := ["storm", "gambit", "rogue"]
	for i in 3:
		seats[i].session.pick(team[i], true)
	await _until(func() -> bool: return host.room.undecided().is_empty(), "the heroes")
	await _open(seats, "ultron", team, 5)
	await _play(seats, "over the internet", 12)
	# The line goes dead: the guest finds the way back by itself, over a router that is difficult now.
	elsewhere.shift = 7
	_cut(guest)
	await _until(func() -> bool: return guest.lost and host.bots == [1], "both to notice it")
	await _until(guest.calls, "the match again", 20000)
	assert(not guest.lost and host.bots.is_empty() and seats[0].told.back() == "Ben ist wieder da.")
	seats[1].sit(db)
	await _play(seats, "after the dead line", 12)
	elsewhere.shift = 0
	assert(seats.all(func(s: Seat) -> bool: return s.session._repairs == 0))
	await _close(seats)
	NetLink.patience = Vector2i(20000, 45000)


## Pulls the plug: not a word more from here.
func _cut(session: OnlineSession) -> void:
	for wire: ENetConnection in session._link._wires:
		wire.destroy()
	for peer: int in session._link._peers.keys():
		session._link._peers.clear()
		session._link._wires.clear()
		session._link.closed.emit.call_deferred(peer, false)


## Nobody under this code; no internet; a host whose router lets nobody in.
func _check_failures() -> void:
	var host := OnlineSession.new()
	var some: Array[OnlineSession] = [OnlineSession.new(), OnlineSession.new(), OnlineSession.new()]
	for session: OnlineSession in some + [host]:
		root.add_child(session)
	assert(host.open_lobby("Anna", HERE))
	some[0].join(InviteCode.write(HERE, 9, InviteCode.fresh_secret()), "Ben")
	var secret := InviteCode.fresh_secret()
	office.deaf = Sealed.derive(secret, "place").hex_encode().left(40)
	some[1].join(InviteCode.write(HERE, 9, secret), "Ben")
	some[2].join(_code_for_elsewhere(host), "Ben")
	some[2]._meeting.ready_to_meet.disconnect(some[2]._link.meet)
	# What a guest reads on the way.
	for step: String in ["SUCHE DEN GASTGEBER", "GASTGEBER GEFUNDEN", "AUF ANDEREM WEG"]:
		await _until(func() -> bool: return some[2].progress().contains(step), step)
	await _until(func() -> bool: return some.all(func(s: OnlineSession) -> bool: return not s.problem.is_empty()), "three to give up", 40000)
	assert(some.map(func(s: OnlineSession) -> String: return s.problem) == [OnlineSession.NOBODY, OnlineSession.OFFLINE, OnlineSession.BLOCKED])
	assert(some.all(func(s: OnlineSession) -> bool: return s.role == OnlineSession.Role.NONE and not s._link.is_open()))
	# What the host is told about the code.
	elsewhere.shift = 7
	host.open_lobby("Anna", HERE)
	await _until(func() -> bool: return host.outlook() != Rendezvous.Outlook.ASKING, "the outlook")
	assert(host.outlook() == Rendezvous.Outlook.HARD)
	outside.silent = true
	elsewhere.silent = true
	host.open_lobby("Anna", HERE)
	await _until(func() -> bool: return host.outlook() != Rendezvous.Outlook.ASKING, "no outlook")
	assert(host.outlook() == Rendezvous.Outlook.NONE)
	for session: OnlineSession in some + [host]:
		session.leave()
		session.queue_free()
	await process_frame
