extends SceneTree
## Not a test of its own: the screens and the lobby shared by online_rules_test.gd and
## online_lobby_test.gd. They talk to each other over a real connection on this computer.

const Report := preload("res://tests/balance_report.gd")
const Bot := preload("res://tests/bot.gd")
const HERE := ["127.0.0.1"]

var db := ContentDB.new()
var original: Dictionary
var counts := {"moves": 0, "choices": 0, "undos": 0, "others": 0}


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
		var fresh: bool = start.journal.is_empty()
		g.paced = fresh
		g.flowing = true
		g.presentation.connect(func(_event: Dictionary) -> void: showing = dice.randi_range(0, 2))
		g.setup(content, start.seed)
		for i: int in start.journal.size():
			g.undo_enabled = i >= TurnUndo.open_turn(start.journal)
			ChoicePoint.play(g, start.journal[i])
		g.undo_enabled = true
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
	await _until(func() -> bool: return seats.all(func(s: Seat) -> bool: return s.session.room.places.size() == guests + 1), "the lobby")
	return seats


func _close(seats: Array[Seat]) -> void:
	for seat in seats:
		if seat.g != null:
			seat.g.abandon()
		seat.session.leave()
		seat.session.queue_free()
	await process_frame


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
		assert(seat.session.seats == seats[0].session.seats and seat.session.bots == seats[0].session.bots)
