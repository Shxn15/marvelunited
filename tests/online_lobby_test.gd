extends "res://tests/online_seats.gd"
## The lobby of online matches, without a view: its places; who gets in over a real connection and
## who does not; heroes and bots; and what happens during a match when somebody leaves, comes back,
## takes over, watches, or the line goes dead.
## godot --headless --path . --script res://tests/online_lobby_test.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_check_room()
	await _check_door()
	await _check_heroes()
	await _check_leaving()
	await _check_dead_line()
	print("ONLINE_LOBBY_OK")
	quit(0)


## The places without a connection.
func _check_room() -> void:
	var room := LobbyRoom.new()
	assert(room.sit_down(" Anna ").id == LobbyRoom.HOST and room.sit_down("").name == "Spieler 2" and room.sit_down("Anna").name == "Anna (3)")
	assert(room.undecided() == ["Anna", "Spieler 2", "Anna (3)"] and room.team().is_empty() and room.taker("storm").is_empty())
	# Two may look at the same hero, one can take it.
	assert(room.pick(1, "storm", false) and room.pick(2, "storm", false) and room.pick(2, "storm", true) and not room.pick(1, "storm", true))
	assert(room.taker("storm").id == 2 and room.of(1).hero == "storm" and not room.of(1).ready)
	assert(not room.pick(1, "", true) and not room.pick(1, "../storm", false) and not room.pick(9, "gambit", true) and room.pick(1, "gambit", true))
	# A bot comes last, a friend before it, and the last friend instead of it.
	assert(room.add_bot("hulk").name == "Bot" and room.team() == ["gambit", "storm", "hulk"] and room.has_room())
	assert(room.sit_down("Ben").id == 4 and room.places.size() == 4 and room.taker("hulk").is_empty() and not room.has_room())
	room.remove(4)
	room.add_bot("hulk")
	# Who comes back without a proof: only to a place whose line is dead, and its name counts.
	assert(room.vacancy("Spieler 2", false).is_empty() and room.vacancy("Neu", true).bot)
	room.of(2).line = 0
	assert(room.vacancy("spieler 2 ", false).id == 2 and room.vacancy("Neu", false).is_empty())
	room.of(2).away = true
	var place := room.vacancy("Neu", true)
	room.take_seat(place, "Neu")
	assert(place.id == 2 and place.name == "Neu" and place.line == 4 and not place.away and place.hero == "storm" and place.ready)
	# Only places come over the wire.
	var copy := LobbyRoom.new()
	assert(copy.take_over(bytes_to_var(var_to_bytes(room.places))) and copy.places == room.places)
	for nonsense: Array in [[1], [{}], [{"id": 1}], room.places + room.places, [LobbyRoom.EMPTY.merged({"id": "1"}, true)], [LobbyRoom.EMPTY.merged({"x": 1})]]:
		assert(not copy.take_over(nonsense) and copy.places == room.places, str(nonsense))


func _check_door() -> void:
	var seats: Array[Seat] = await _lobby(3)
	var host := seats[0].session
	assert(host.room.places.map(func(p: Dictionary) -> int: return p.id) == [1, 2, 3, 4])
	assert(host.room.places.map(func(p: Dictionary) -> String: return p.name) == ["Anna", "Gast", "Gast (3)", "Gast (4)"])
	assert(seats.all(func(s: Seat) -> bool: return s.session.room.places == host.room.places and s.session.problem.is_empty() and s.session.code == host.code))
	assert(seats[2].session.me == 3 and seats[2].session.name_of(1) == "Anna")
	# Four are enough.
	var late := OnlineSession.new()
	root.add_child(late)
	late.join(host.code, "Zu spät")
	await _until(func() -> bool: return not late.problem.is_empty(), "the full lobby")
	assert(late.problem.contains("voll") and late.role == OnlineSession.Role.NONE and host.room.places.size() == 4)
	# One leaves, the place is free again, and the number too.
	seats[1].session.leave()
	await _until(func() -> bool: return host.room.places.size() == 3 and seats[3].session.room.places.size() == 3, "somebody to leave")
	late.join(host.code, "")
	await _until(late.seated, "the free place")
	assert(late.me == 2 and host.name_of(2) == "Spieler 2")
	# A code with another password, one with another port, none at all.
	var where := InviteCode.read(host.code)
	late.join(InviteCode.write(where.addresses, where.port, InviteCode.fresh_secret()), "Fremd")
	await _until(func() -> bool: return not late.problem.is_empty(), "the wrong password")
	assert(late.problem.contains("gilt nicht mehr") and host.room.places.size() == 3)
	late.join("ABCD-EFGH", "Fremd")
	assert(late.problem.contains("kein gültiger Code") and late.role == OnlineSession.Role.NONE)
	# Another version.
	late.join(host.code, "Alt")
	late._link.received.disconnect(late._on_received)
	late._link.received.connect(func(peer: int, message: Array) -> void:
		if message[0] == "hello":
			late._link.send(peer, ["join", OnlineMessages.VERSION, "andere Karten", "Alt", InviteCode.proof(where.secret, message[2]), PackedByteArray()])
		else:
			late._on_received(peer, message))
	await _until(func() -> bool: return not late.problem.is_empty(), "the other version")
	assert(late.problem == OnlineSession.OTHER_VERSION)
	# The host closes the lobby: everybody learns it at once and does not knock again.
	host.leave()
	await _until(func() -> bool: return not seats[2].session.seated() and not seats[3].session.seated(), "the end of the lobby")
	assert(seats[2].session.problem == OnlineSession.CLOSED and not seats[2].session.lost)
	late.queue_free()
	await _close(seats)


## Everybody chooses a hero, and all see it; bots; what is going to be played.
func _check_heroes() -> void:
	var seats: Array[Seat] = await _lobby(1)
	var host := seats[0].session
	var guest := seats[1].session
	var shown := func(what: Callable) -> Callable: return func() -> bool: return what.call(host.room) and what.call(guest.room)
	host.show_plan({"villain": "loki"})
	guest.show_plan({"villain": "ultron"})
	host.pick("storm", true)
	guest.pick("gambit", false)
	await _until(shown.call(func(room: LobbyRoom) -> bool: return room.team() == ["storm"] and room.of(2).hero == "gambit" and room.undecided() == ["Gast"]), "the first choice")
	assert(guest.plan == {"villain": "loki"} and host.plan == guest.plan)
	# One hero for one player: the second one keeps looking.
	guest.pick("storm", true)
	guest.pick("hulk", true)
	host.add_bot("hulk")
	await _until(shown.call(func(room: LobbyRoom) -> bool: return room.undecided().is_empty() or room.places.size() == 3 and room.taker("hulk").get("bot", false)), "two for one hero")
	guest.pick("gambit", true)
	guest.remove_bot(LobbyRoom.BOTS)
	guest.add_bot("rogue")
	host.add_bot("rogue")
	await _until(shown.call(func(room: LobbyRoom) -> bool: return room.team() == ["storm", "gambit", "hulk", "rogue"]), "four heroes")
	assert(host.room.places.size() == 4 and host.room.has_room())
	# The bot can get another hero, and a friend is more welcome than a bot.
	host.pick("jubilee", true, LobbyRoom.BOTS + 1)
	var late := Seat.new(root, 9)
	late.session.join(host.code, "Ben")
	await _until(shown.call(func(room: LobbyRoom) -> bool: return room.people().size() == 3 and room.team() == ["storm", "gambit", "jubilee"]), "a friend instead of a bot")
	host.remove_bot(LobbyRoom.BOTS + 1)
	await _until(func() -> bool: return late.session.room.places.size() == 3 and not late.session.room.places.any(func(p: Dictionary) -> bool: return p.bot), "no bot")
	seats.append(late)
	await _close(seats)


func _check_leaving() -> void:
	var seats: Array[Seat] = await _lobby(2)
	var host := seats[0].session
	var team := ["iron_man", "black_widow", "captain_america", "hulk"]
	for i in 3:
		seats[i].session.pick(team[i], true)
	host.add_bot("hulk")
	await _until(func() -> bool: return seats.all(func(s: Seat) -> bool: return s.session.room.team() == team), "the heroes")
	await _open(seats, "ultron", team, 77)
	assert(host.seats == {0: 1, 1: 2, 2: 3, 3: 1} and host.bots == [3] and host.player_of(1) == "Gast" and seats[1].session.player_of(3) == "Bot")
	await _play(seats, "four", 16)
	# One goes home: the bot plays that hero, everybody knows, and the place is kept.
	seats[1].session.leave_match(false)
	assert(not seats[1].session.in_match() and seats[1].session.role == OnlineSession.Role.NONE)
	await _until(func() -> bool: return seats[2].told.size() == 1 and seats[0].told.size() == 1, "the news")
	assert(seats[2].told == seats[0].told and seats[0].told[0] == "Gast ist gegangen. Solange spielt der Bot.")
	assert(host.seats == {0: 1, 1: 1, 2: 3, 3: 1} and host.bots == [1, 3] and seats[2].session.seats == host.seats and seats[2].session.bots == host.bots)
	assert(host.room.of(2).away and host.room.team() == team)
	var rest: Array[Seat] = [seats[0], seats[2]]
	await _play(rest, "without one", 12)
	# The code leads back to that place, in the middle of the match.
	seats[1].session.join(host.code, "gast")
	await _until(seats[1].session.calls, "the match again")
	assert(seats[1].session.me == 2 and host.seats == {0: 1, 1: 2, 2: 3, 3: 1} and host.bots == [3] and seats[0].told.back() == "gast spielt jetzt mit.")
	seats[1].sit(db)
	await _play(seats, "back again", 12)
	# With the pass it is one's own place, whatever the name; the old line is still up.
	var again := Seat.new(root, 7)
	again.session.join(host.code, "gast", [], seats[1].session.own_pass())
	await _until(again.session.calls, "the match with the pass")
	assert(again.session.me == 2 and seats[0].told.back() == "gast ist wieder da.")
	await _until(func() -> bool: return seats[1].session.role == OnlineSession.Role.NONE, "the old line to be cut")
	again.sit(db)
	seats[1].session.queue_free()
	seats[1] = again
	# Somebody else can take over the bot. Then the lobby is full, in a match too.
	var more := Seat.new(root, 20)
	more.session.join(host.code, "Ben")
	await _until(more.session.calls, "the match for somebody else")
	assert(host.bots.is_empty() and host.seats[3] == more.session.me and host.seats[3] != 1 and seats[0].told.back() == "Ben spielt jetzt mit.")
	more.sit(db)
	seats.append(more)
	var late := OnlineSession.new()
	root.add_child(late)
	late.join(host.code, "Zu spät")
	await _until(func() -> bool: return late.problem.contains("voll"), "the full table")
	late.queue_free()
	await _play(seats, "with one more")
	assert(host._referee.table.game_over)
	# The match is over: all stay in the lobby, and the next one begins there.
	for seat in seats:
		seat.session.leave_match(true)
	assert(not host.in_match() and host.seated() and seats[2].session.seated() and host.take_table(db, {"heroes": []}).is_empty())
	more.session.leave()
	await _until(func() -> bool: return host.room.places.size() == 3, "one to go home")
	seats.resize(3)
	host.pick("storm", true)
	await _open(seats, "red_skull", ["storm", "black_widow", "captain_america"], 5)
	assert(host.seats == {0: 1, 1: 2, 2: 3} and host.bots.is_empty())
	await _play(seats, "again", 10)
	# Who comes too late for a hero watches from the own table.
	more.session.join(host.code, "Ben")
	await _until(more.session.calls, "the match to watch")
	more.sit(db)
	assert(more.session.watches() and not host.watches() and seats[0].told.back() == "Ben schaut zu.")
	seats.append(more)
	await _play(seats, "with a spectator", 12)
	more.session.leave()
	await _until(func() -> bool: return host.room.places.size() == 3 and host.bots.is_empty(), "the spectator to be gone")
	seats.resize(3)
	more.session.queue_free()
	# A place that is still empty at the end of the match is given up.
	seats[1].session.leave()
	await _until(func() -> bool: return host.bots == [1], "one more to go home")
	# The host ends this one early.
	var ended := [0]
	seats[2].session.match_closed.connect(func() -> void: ended[0] += 1)
	host.leave_match(false)
	await _until(func() -> bool: return ended[0] == 1 and seats[2].session.room.places.size() == 2, "the end of the match")
	assert(not seats[2].session.in_match() and seats[2].session.seated() and host.room.of(2).is_empty())
	# The last guest leaves during a match: the bot goes on, and the way back is still open.
	rest = [seats[0], seats[2]]
	await _open(rest, "ultron", ["storm", "captain_america"], 5)
	await _play(rest, "last", 4)
	seats[2].session.leave()
	await _until(func() -> bool: return host.bots == [1], "the last guest to be gone")
	assert(host.in_match() and host.seats == {0: 1, 1: 1})
	seats[2].session.join(host.code, "Gast (3)")
	await _until(seats[2].session.calls, "the last guest again")
	seats[2].sit(db)
	await _play(rest, "together", 4)
	# The host leaves during a match: the guests can go on alone.
	host.leave()
	await _until(func() -> bool: return not seats[2].session.in_match(), "the host to be gone")
	assert(seats[2].told.back().contains("allein weiterspielen") and seats[2].session.problem == OnlineSession.CLOSED)
	# Alone in the lobby, or with a match for one person: no online match.
	assert(host.open_lobby("Anna", HERE) and host.take_table(db, db.scenario).is_empty())
	# A guest who starts something alone does not wait any longer.
	seats[2].session.join(host.code, "Gast")
	await _until(func() -> bool: return seats[2].session.room.places.size() == 2, "the guest again")
	assert(seats[2].session.take_table(db, db.scenario).is_empty() and seats[2].session.role == OnlineSession.Role.NONE)
	await _until(func() -> bool: return host.room.places.size() == 1, "the guest to be gone")
	assert(MatchReferee.suits({"heroes": ["storm"]}) and not MatchReferee.suits({"heroes": ["storm"], "training": true})
		and not MatchReferee.suits({"heroes": ["storm"], "challenges": {"solo": true}}))
	await _close(seats)


## The line goes dead without a word: nobody has left. The guest knocks again by itself, and until
## it is back the bot plays.
func _check_dead_line() -> void:
	NetLink.patience = Vector2i(400, 900)
	# Not at the usual port: a test that runs at the same time may take it later on, and then the
	# host of this one does not seem to be gone.
	var usual := PacketPeerUDP.new()
	usual.bind(InviteCode.PORT)
	var seats: Array[Seat] = await _lobby(2)
	usual.close()
	var host := seats[0].session
	for i in 3:
		seats[i].session.pick(["storm", "gambit", "rogue"][i], true)
	await _until(func() -> bool: return host.room.undecided().is_empty(), "the heroes")
	# In the lobby.
	_cut(seats[1].session)
	assert(seats[1].session.seated())
	await _until(func() -> bool: return seats[1].session.lost, "the guest to notice it")
	assert(seats[1].session.stalled() and seats[1].session.seated())
	await _until(func() -> bool: return not seats[1].session.lost and host.room.team().size() == 3 and host.room.places.size() == 3, "the place and the hero again")
	# During a match.
	await _open(seats, "ultron", host.room.team(), 5)
	await _play(seats, "before", 10)
	var mine: int = host._owners.find_key(seats[1].session.me)
	_cut(seats[1].session)
	await _until(func() -> bool: return seats[1].session.lost, "the guest to notice it")
	# Not before the host has noticed it too.
	seats[1].session._knock_at += 3000
	await _until(func() -> bool: return host.bots == [mine], "the host to notice it")
	assert(seats[0].told.back() == "Gast hat keine Verbindung mehr. Solange spielt der Bot." and seats[1].session.stalled() and not seats[1].session.orphaned())
	var rest: Array[Seat] = [seats[0], seats[2]]
	await _play(rest, "without the guest", 6)
	await _until(seats[1].session.calls, "the match again")
	assert(not seats[1].session.stalled() and host.bots.is_empty() and seats[0].told.back() == "Gast ist wieder da.")
	seats[1].sit(db)
	await _play(seats, "after", 20)
	assert(seats.all(func(s: Seat) -> bool: return s.session._repairs == 0))
	# A game that has crashed: another one with the same name takes over before the line is given up.
	NetLink.patience = Vector2i(20000, 45000)
	for peer: ENetPacketPeer in host._link._peers.values():
		peer.set_timeout(0, 20000, 45000)
	_cut(seats[1].session)
	seats[1].session.process_mode = Node.PROCESS_MODE_DISABLED
	await _until(func() -> bool: return host._link.silence(host._guests.find_key(seats[1].session.me)) > 2600, "the silence")
	var again := Seat.new(root, 8)
	again.session.join(host.code, "Gast")
	await _until(again.session.calls, "the match after a crash")
	assert(again.session.me == seats[1].session.me and seats[0].told.back() == "Gast ist wieder da.")
	seats[1].session.queue_free()
	seats[1] = again
	again.sit(db)
	await _play(seats, "after the crash", 10)
	# The game of the host ends without a word: a window on the same computer finds out.
	assert(not again.session.orphaned())
	for wire: ENetConnection in host._link._wires:
		wire.destroy()
	host.process_mode = Node.PROCESS_MODE_DISABLED
	await _until(again.session.orphaned, "the silence of the host")
	host._link._wires.clear()
	host._link._peers.clear()
	await _close(seats)


## Pulls the plug: not a word more from here.
func _cut(session: OnlineSession) -> void:
	for wire: ENetConnection in session._link._wires:
		wire.destroy()
	# What was a peer is one no longer, as if the time had run out.
	for peer: int in session._link._peers.keys():
		session._link._peers.erase(peer)
		session._link._wires.clear()
		session._link.closed.emit.call_deferred(peer, false)
