extends SceneTree
## Online matches without a view: the invite code; the referee; the same match at any pace; a lobby
## over a real connection (who gets in and who does not); matches against every villain between
## tables that only know each other through it, with actions taken back; a table that went wrong
## and is set up anew; and what happens when somebody leaves.
## godot --headless --path . --script res://tests/online_rules_test.gd

const Report := preload("res://tests/balance_report.gd")
const Bot := preload("res://tests/bot.gd")
const HERE := ["127.0.0.1"]

var db := ContentDB.new()
var original: Dictionary
var villains: Array
var heroes: Array
var counts := {"moves": 0, "choices": 0, "undos": 0, "others": 0, "silent": 0}


## A screen without a picture: plays the course of the match on a table of its own, as OnlineTable
## does. Its rules wait for an animation now and then, each table for another time.
class Seat extends RefCounted:
	var session := OnlineSession.new()
	var g: GameController
	var played := 0
	var ahead: Array = []
	var theirs := false
	var called := 0
	var told: Array = []
	var dice := RandomNumberGenerator.new()
	## Frames until the picture lets the rules go on.
	var showing := 0

	func _init(root: Window, number: int) -> void:
		dice.seed = number
		root.add_child(session)
		session.table_called.connect(func() -> void: called += 1)
		session.told.connect(func(text: String) -> void: told.append(text))

	func sit(db: ContentDB, scenario := {}, seed_value := 0) -> void:
		var start := session.take_table(db, scenario, seed_value)
		assert(not start.is_empty())
		if g != null:
			g.abandon()
		var content := ContentDB.new()
		for part: String in ["heroes", "villains", "locations", "maps", "chaos"]:
			content.set(part, db.get(part))
		content.scenario = start.scenario.duplicate(true)
		g = GameController.new()
		g.undo_enabled = true
		var fresh: bool = start.journal.is_empty()
		g.paced = fresh
		g.flowing = true
		g.presentation.connect(func(_event: Dictionary) -> void: showing = dice.randi_range(0, 2))
		g.setup(content, start.seed)
		for entry: Dictionary in start.journal:
			ChoicePoint.play(g, entry)
		g.paced = true
		played = 0
		ahead = []
		called = 0
		g.decided.connect(func(entry: Dictionary) -> void:
			if not theirs:
				ahead.append(entry)
				assert(session.submit(entry)))

	func rests() -> bool:
		return not g.waiting and (not g.pending.is_empty() or g._queue.is_empty())

	func may() -> bool:
		if g.game_over or not rests() or played + ahead.size() < session.course.size():
			return false
		var hero := g.decider()
		return (session.seats[hero.index] == session.me) if hero != null else (session.me == OnlineSession.HOST and not g.pending.is_empty())

	func look() -> void:
		showing -= 1
		if showing <= 0 and g.waiting:
			g.resume_presentation()
		elif showing <= 0 and g.flow_open:
			ActionFlow.landed(g)

	## Whether this table shows the match as the referee has it after what was played here.
	func agrees() -> bool:
		return MatchReferee.mark(g) == (session.course[played - 1].mark if played > 0 else session.match_start.mark)

	## Plays what has come in; the number of decisions of the others among it.
	func follow() -> int:
		var others := 0
		while rests() and called == 0:
			if ahead.is_empty() and not agrees():
				assert(session.again())
				return others
			if played >= session.course.size():
				break
			var known: Dictionary = session.course[played]
			if not ahead.is_empty():
				assert(known.by == session.me and known.entry == ahead[0], "%s is not what was decided here: %s" % [known.entry, ahead[0]])
				ahead.pop_front()
			else:
				theirs = true
				if known.entry.has("undo"):
					assert(TurnUndo.undo(g), "cannot be taken back here: " + TurnUndo.blocked_reason(g))
				else:
					ChoicePoint.play(g, known.entry)
				theirs = false
				others += 1
			played += 1
		return others


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	villains = db.villains.keys()
	villains.sort()
	heroes = db.heroes.keys()
	heroes.sort()
	_check_code()
	_check_referee()
	_check_pace()
	await _check_door()
	await _check_matches()
	await _check_repair()
	await _check_leaving()
	print(counts)
	assert(counts.values().all(func(count: int) -> bool: return count > 20))
	print("ONLINE_RULES_OK")
	quit(0)


func _check_code() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var some := [["192.168.178.24"], ["10.0.0.7"], ["172.16.4.1"], ["127.0.0.1"], ["8.8.4.4", "192.168.0.255"],
		["192.168.1.1", "10.255.255.255", "1.2.3.4", "192.168.56.1"]]
	for addresses: Array in some:
		for again in 40:
			var port := dice.randi_range(1, 65535)
			var secret := InviteCode.fresh_secret()
			var text := InviteCode.write(addresses, port, secret)
			assert(InviteCode.read(text) == {"addresses": addresses, "port": port, "secret": secret}, text)
			# As somebody would type it.
			assert(InviteCode.read(" %s\n" % text.to_lower().replace("-", " ").replace("0", "o").replace("1", "l")) == InviteCode.read(text))
			# One wrong sign, two neighbours that changed places, one too few.
			var signs := InviteCode.plain(text)
			var at := dice.randi_range(0, signs.length() - 1)
			var other := InviteCode.SIGNS[(InviteCode.SIGNS.find(signs[at]) + dice.randi_range(1, 31)) % 32]
			assert(InviteCode.read(signs.left(at) + other + signs.substr(at + 1)).is_empty(), text)
			at = dice.randi_range(1, signs.length() - 1)
			if signs[at] != signs[at - 1]:
				assert(InviteCode.read(signs.left(at - 1) + signs[at] + signs[at - 1] + signs.substr(at + 1)).is_empty(), text)
			assert(InviteCode.read(signs.left(-1)).is_empty())
	assert(InviteCode.write(["192.168.178.24"], 52431, 77).length() == 19, "four groups of four in a home network")
	assert(InviteCode.write(["192.168.1.1"], 5, 1) != InviteCode.write(["192.168.1.1"], 5, 2))
	assert(InviteCode.write([], 5, 1).is_empty() and InviteCode.write(["fe80::1", "Heimnetz"], 5, 1).is_empty())
	for text: String in ["", "-", "ABC", "Hallo!", "U", "0000-0000-0000-0000"]:
		assert(InviteCode.read(text).is_empty(), text)


## Who may decide, and that nothing else gets through.
func _check_referee() -> void:
	db.scenario = original.duplicate(true)
	assert(Report._configure(db, "normal", "ultron", ["iron_man", "black_widow", "captain_america"]))
	var referee := MatchReferee.new(db, db.scenario, 77, {0: 1, 1: 2, 2: 1}, 1)
	var g := referee.table
	assert(referee.decider() == 1 and g.current_hero == 0 and g.phase == GameController.Phase.HERO_PLAY)
	var before := MatchReferee.mark(g)
	var play := {"action": g.get_actions()[0]}
	assert(not referee.take(2, play), "not the turn of this player")
	for nonsense: Dictionary in [{}, {"choice": 0}, {"choice": "0"}, {"action": 5}, {"action": {}}, {"action": {"kind": "play", "index": 99}}, {"undo": true},
			{"action": {"kind": "play", "index": "0"}}, {"action": {"kind": "play", "index": 0, "x": []}}, {"action": {"kind": "end_turn"}}, {"training": {"kind": "win"}}]:
		assert(not referee.take(1, nonsense) and MatchReferee.mark(g) == before, str(nonsense))
	assert(referee.take(1, play) and MatchReferee.mark(g) != before)
	# What a click adds to an action has a StringName for a key, also on the other side of a wire.
	while g.phase != GameController.Phase.HERO_ACTIONS:
		assert(referee.take(referee.decider(), {"choice": 0}))
	var clicked: Dictionary = _end(g)
	clicked.use_wild = false
	clicked.slot = 1
	assert(clicked.keys().any(func(key: Variant) -> bool: return key is StringName) and MatchReferee._plain(clicked))
	var sent: Dictionary = bytes_to_var(var_to_bytes({"action": clicked}))
	assert(sent.action == clicked and referee.take(1, sent))
	# Card, turn and question of the other player.
	while referee.decider() == 1:
		assert(referee.take(1, {"choice": 0} if not g.pending.is_empty() else {"action": _end(g)}))
	assert(g.decider().index == 1 and referee.decider() == 2 and not referee.take(1, {"action": g.get_actions()[0]}))
	g.pending = {}
	g.ask("?", [{"label": "a", "value": 0}, {"label": "b", "value": 1}], func(_value: Variant) -> void: pass, g.heroes[2])
	assert(referee.decider() == 1)
	g.pending = {}
	g.phase = GameController.Phase.VILLAIN
	assert(referee.decider() == 1, "between the turns the host decides")
	g.abandon()


func _end(g: GameController) -> Dictionary:
	return g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind in ["end_turn", "play"]).back()


## A match against every villain to its end: on the silent table of the referee and on one that
## stops for its animations, or only for some of them (ActionFlow), exactly the same happens.
func _check_pace() -> void:
	var dice := RandomNumberGenerator.new()
	for i in villains.size():
		dice.seed = i
		if not _configure(i, 2 + i % 3):
			continue
		var referee := MatchReferee.new(db, db.scenario, 900 + i, {}, 1)
		referee.table.undo_enabled = false
		var g := GameController.new()
		g.paced = true
		g.flowing = i % 4 != 0
		g.presentation.connect(func(_event: Dictionary) -> void: pass)
		g.setup(db, 900 + i)
		while true:
			while g.waiting:
				g.resume_presentation()
			if g.flow_open and dice.randf() < 0.4:
				ActionFlow.landed(g)
			assert(MatchReferee.mark(g) == MatchReferee.mark(referee.table), "%s: another match after %s" % [villains[i], g.journal.slice(-1)])
			if g.game_over:
				break
			var entry := {"action": Bot.choose(g, g.get_actions(), dice)} if g.pending.is_empty() else {"choice": dice.randi_range(0, g.pending.options.size() - 1)}
			assert(referee.take(1, entry), "refused: %s" % entry)
			ChoicePoint.play(g, entry)
			counts.silent += 1
		assert(referee.table.game_over)
		g.abandon()
		referee.table.abandon()


func _configure(villain: int, team: int) -> bool:
	db.scenario = original.duplicate(true)
	return Report._configure(db, "normal", villains[villain], range(team).map(func(h: int) -> String: return heroes[(villain * 11 + h * 17) % heroes.size()]))


func _until(done: Callable, what: String, patience := 12000) -> void:
	var stop := Time.get_ticks_msec() + patience
	while not done.call():
		assert(Time.get_ticks_msec() < stop, "waited in vain: " + what)
		await process_frame


func _lobby(guests: int) -> Array[Seat]:
	var seats: Array[Seat] = [Seat.new(root, 1)]
	assert(seats[0].session.open_lobby("Anna", HERE))
	for i in guests:
		seats.append(Seat.new(root, 2 + i))
		seats[-1].session.join(seats[0].session.code, "Gast")
		await _until(func() -> bool: return seats[-1].session.seated(), "guest %d" % i)
	await _until(func() -> bool: return seats.all(func(s: Seat) -> bool: return s.session.players.size() == guests + 1), "the lobby")
	return seats


func _close(seats: Array[Seat]) -> void:
	for seat in seats:
		if seat.g != null:
			seat.g.abandon()
		seat.session.leave()
		seat.session.queue_free()
	await process_frame


func _check_door() -> void:
	var seats: Array[Seat] = await _lobby(3)
	var host := seats[0].session
	assert(host.players.map(func(p: Dictionary) -> int: return p.id) == [1, 2, 3, 4])
	assert(host.players.map(func(p: Dictionary) -> String: return p.name) == ["Anna", "Gast", "Gast (3)", "Gast (4)"])
	assert(seats.all(func(s: Seat) -> bool: return s.session.players == host.players and s.session.problem.is_empty()))
	assert(seats[2].session.me == 3 and seats[2].session.name_of(1) == "Anna")
	# Four are enough.
	var late := OnlineSession.new()
	root.add_child(late)
	late.join(host.code, "Zu spät")
	await _until(func() -> bool: return not late.problem.is_empty(), "the full lobby")
	assert(late.problem.contains("voll") and late.role == OnlineSession.Role.NONE and host.players.size() == 4)
	# One leaves, the place is free again, and the number too.
	seats[1].session.leave()
	await _until(func() -> bool: return host.players.size() == 3 and seats[3].session.players.size() == 3, "somebody to leave")
	late.join(host.code, "")
	await _until(late.seated, "the free place")
	assert(late.me == 2 and late.name_of(2) == "Spieler 2")
	# A code with another password, one with another port, none at all.
	var where := InviteCode.read(host.code)
	late.join(InviteCode.write(where.addresses, where.port, where.secret ^ 1), "Fremd")
	await _until(func() -> bool: return not late.problem.is_empty(), "the wrong password")
	assert(late.problem.contains("gilt nicht mehr") and host.players.size() == 3)
	late.join("ABCD-EFGH", "Fremd")
	assert(late.problem.contains("kein gültiger Code") and late.role == OnlineSession.Role.NONE)
	# Another version.
	late.join(host.code, "Alt")
	late._link.received.disconnect(late._on_received)
	late._link.received.connect(func(peer: int, message: Array) -> void:
		if message[0] == "hello":
			late._link.send(peer, ["join", OnlineSession.VERSION, "andere Karten", "Alt", InviteCode.proof(where.secret, message[2])])
		else:
			late._on_received(peer, message))
	await _until(func() -> bool: return not late.problem.is_empty(), "the other version")
	assert(late.problem == OnlineSession.OTHER_VERSION)
	# The host is gone: everybody learns it.
	host.leave()
	await _until(func() -> bool: return not seats[2].session.seated() and not seats[3].session.seated(), "the end of the lobby")
	assert(seats[2].session.problem.contains("Verbindung zum Gastgeber"))
	late.queue_free()
	await _close(seats)


## Plays until the match is over or `steps` decisions have been made; then all have seen all of it.
func _play(seats: Array[Seat], what: String, steps := 5000) -> void:
	var made := 0
	var idle := 0
	while made < steps and seats.any(func(s: Seat) -> bool: return not s.g.game_over):
		await process_frame
		idle += 1
		assert(idle < 2000, "%s stands still" % what)
		for seat in seats:
			seat.look()
			counts.others += seat.follow()
			# Several decisions in a row, faster than they come back.
			for quick in seat.dice.randi_range(1, 3):
				if made >= steps or not seat.may():
					break
				_decide(seat)
				made += 1
				idle = 0
	await _settle(seats, what)


func _settle(seats: Array[Seat], what: String) -> void:
	await _until(func() -> bool:
		for seat in seats:
			seat.look()
			seat.follow()
		return seats.all(func(s: Seat) -> bool: return s.called == 0 and s.rests() and s.ahead.is_empty() and s.played == s.session.course.size() \
			and s.session._from + s.played == seats[0].session._from + seats[0].played), what + ": the last decisions")
	for seat in seats:
		assert(seat.g.log_lines == seats[0].g.log_lines and seat.g.journal == seats[0].g.journal and seat.g.won == seats[0].g.won, what)


func _decide(seat: Seat) -> void:
	var g := seat.g
	var dice := seat.dice
	if not g.pending.is_empty():
		g.resolve_choice(dice.randi_range(0, g.pending.options.size() - 1))
		counts.choices += 1
	elif TurnUndo.can_undo(g) and dice.randf() < 0.12:
		assert(TurnUndo.undo(g))
		counts.undos += 1
	else:
		var actions := g.get_actions()
		for action: Dictionary in actions:
			assert(MatchReferee._plain(action), "no plain data: %s" % action)
		g.perform(Bot.choose(g, actions, dice))
		counts.moves += 1


## All in the lobby sit down at the match that the host opens.
func _open(seats: Array[Seat], villain: String, team: Array, seed_value: int) -> void:
	db.scenario = original.duplicate(true)
	assert(Report._configure(db, "normal", villain, team))
	seats[0].sit(db, db.scenario.duplicate(true), seed_value)
	await _until(func() -> bool: return seats.all(func(s: Seat) -> bool: return s == seats[0] or s.session.calls()), "the match")
	for seat in seats.slice(1):
		assert(seat.called == 1)
		seat.sit(db)
		assert(seat.session.seats == seats[0].session.seats)


## Every villain once over the connection, a few to the end.
func _check_matches() -> void:
	for guests in [1, 2, 3]:
		var seats: Array[Seat] = await _lobby(guests)
		for i in range(guests - 1, villains.size(), 3):
			if _configure(i, 2 + i % 3):
				await _open(seats, villains[i], db.scenario.heroes, 900 + i)
				await _play(seats, "%s, %d Gäste" % [villains[i], guests], 14 if i % 18 != guests - 1 else 5000)
				assert(seats.all(func(s: Seat) -> bool: return s.session._repairs == 0), villains[i] + ": a table had to be set up anew")
		await _close(seats)


## A table that shows something else gets the match again, with all that has happened.
func _check_repair() -> void:
	var seats: Array[Seat] = await _lobby(2)
	await _open(seats, "ultron", ["iron_man", "black_widow", "captain_america"], 77)
	await _play(seats, "before", 25)
	for wrong: Seat in [seats[1], seats[0]]:
		wrong.g.rng.state += 1
		wrong.follow()
		await _until(wrong.session.calls, "the match again")
		assert(wrong.called == 1 and wrong.session.match_start.journal == seats[2].g.journal)
		wrong.sit(db)
		await _play(seats, "after", 25)
	assert(seats[2].session._repairs == 0)
	# It is not tried forever.
	seats[1].session._repairs = OnlineSession.REPAIRS
	assert(not seats[1].session.again())
	# A decision the referee does not know of: not allowed, so this table is wrong.
	seats[2].session._link.send(seats[2].session._host, ["move", seats[2].session._number, {"action": {"kind": "win"}}])
	await _until(seats[2].session.calls, "the match after a wrong decision")
	seats[2].sit(db)
	await _settle(seats, "at the end")
	await _close(seats)


func _check_leaving() -> void:
	var seats: Array[Seat] = await _lobby(2)
	var host := seats[0].session
	await _open(seats, "ultron", ["iron_man", "black_widow", "captain_america"], 77)
	assert(host.seats == {0: 1, 1: 2, 2: 3})
	await _play(seats, "three", 12)
	# One goes home: the host plays that hero, and everybody knows.
	seats[1].session.leave_match(false)
	assert(not seats[1].session.in_match() and seats[1].session.role == OnlineSession.Role.NONE)
	await _until(func() -> bool: return seats[2].told.size() == 1 and seats[0].told.size() == 1, "the news")
	assert(seats[2].told == seats[0].told and seats[0].told[0].contains("Gast ist nicht mehr dabei. Anna spielt weiter."))
	assert(host.seats == {0: 1, 1: 1, 2: 3} and seats[2].session.seats == host.seats and seats[2].session.players.size() == 2)
	var rest: Array[Seat] = [seats[0], seats[2]]
	await _play(rest, "two")
	assert(host._referee.table.game_over)
	# The match is over: both stay in the lobby, and the next one begins there.
	seats[2].session.leave_match(true)
	host.leave_match(true)
	assert(not host.in_match() and host.seated() and seats[2].session.seated() and host.take_table(db, {"heroes": []}).is_empty())
	await _open(rest, "red_skull", ["storm", "gambit"], 5)
	assert(host.seats == {0: 1, 1: 3})
	await _play(rest, "again", 10)
	# The host ends this one early.
	var ended := [0]
	seats[2].session.match_closed.connect(func() -> void: ended[0] += 1)
	host.leave_match(false)
	await _until(func() -> bool: return ended[0] == 1, "the end of the match")
	assert(not seats[2].session.in_match() and seats[2].session.seated())
	# The last guest leaves during a match: it goes on as one of this computer alone.
	await _open(rest, "ultron", ["storm", "gambit"], 5)
	await _play(rest, "last", 4)
	seats[2].session.leave()
	await _until(func() -> bool: return not host.in_match(), "the last guest to be gone")
	assert(host.seated() and host.players.size() == 1 and seats[0].told.back().contains("Anna spielt weiter"))
	# The host leaves during a match: the guests can go on alone.
	seats[2].session.join(host.code, "Gast")
	await _until(func() -> bool: return seats[2].session.players.size() == 2, "the guest again")
	await _open(rest, "ultron", ["storm", "gambit"], 6)
	await _play(rest, "last", 4)
	host.leave()
	await _until(func() -> bool: return not seats[2].session.in_match(), "the host to be gone")
	assert(seats[2].told.back().contains("allein weiterspielen") and seats[2].session.problem.contains("Gastgeber"))
	# Alone in the lobby, or with a match for one person: no online match.
	assert(host.open_lobby("Anna", HERE) and host.take_table(db, db.scenario).is_empty())
	# A guest who starts something alone does not wait any longer.
	seats[2].session.join(host.code, "Gast")
	await _until(func() -> bool: return seats[2].session.players.size() == 2, "the guest again")
	assert(seats[2].session.take_table(db, db.scenario).is_empty() and seats[2].session.role == OnlineSession.Role.NONE)
	await _until(func() -> bool: return host.players.size() == 1, "the guest to be gone")
	assert(OnlineSession.suits({"heroes": ["storm"]}) and not OnlineSession.suits({"heroes": ["storm"], "training": true})
		and not OnlineSession.suits({"heroes": ["storm"], "challenges": {"solo": true}}))
	await _close(seats)
