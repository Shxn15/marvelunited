extends "res://tests/online_seats.gd"
## Online matches without a view: the invite code; the referee; the same match at any pace; matches
## against every villain between tables that only know each other through a real connection, with
## actions taken back; and a table that went wrong and is set up anew.
## godot --headless --path . --script res://tests/online_rules_test.gd

var villains: Array
var heroes: Array


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	db.load_all()
	db.scenario.location_pool = preload("res://tests/base_match.gd").original_pool()
	original = db.scenario.duplicate(true)
	villains = db.villains.keys()
	villains.sort()
	heroes = db.heroes.keys()
	heroes.sort()
	counts["silent"] = 0
	_check_code()
	_check_referee()
	_check_pace()
	await _check_matches()
	await _check_repair()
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
			var port := dice.randi_range(1, 65535) if again % 2 == 0 else InviteCode.PORT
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
	var some_secret := InviteCode.fresh_secret()
	assert(InviteCode.write(["192.168.178.24"], InviteCode.PORT, some_secret).length() == 24, "five groups of four in a home network")
	assert(InviteCode.write(["192.168.1.1"], 5, some_secret) != InviteCode.write(["192.168.1.1"], 5, InviteCode.fresh_secret()))
	assert(InviteCode.write([], 5, some_secret).is_empty() and InviteCode.write(["fe80::1", "Heimnetz"], 5, some_secret).is_empty())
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
	# A decision the referee does not know of: not allowed, so this table is wrong.
	seats[2].session._link.send(seats[2].session._host, ["move", seats[2].session._number, {"action": {"kind": "win"}}])
	await _until(seats[2].session.calls, "the match after a wrong decision")
	seats[2].sit(db)
	await _settle(seats, "at the end")
	# It is not tried forever. This player goes on alone, and the others with the bot.
	seats[1].session._repairs = OnlineSession.REPAIRS
	assert(not seats[1].session.again())
	seats[1].session.give_up()
	assert(not seats[1].session.in_match() and seats[1].session.problem == OnlineSession.APART and seats[1].told.back() == OnlineSession.APART + OnlineSession.ALONE)
	await _until(func() -> bool: return seats[0].session.bots == [1] and seats[2].session.bots == [1], "the bot")
	await _close(seats)
