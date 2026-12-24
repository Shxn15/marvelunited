class_name BotMind
extends RefCounted
## What the bot does next in a running match, without touching that match. The rules are
## deterministic: seed, scenario and journal give the same table again, in a controller of its own
## that no view listens to (saves and replays rely on the same). BotPlanner tries everything there.
## The live match only hands over plain data and the content is copied, so think() can run on
## another thread:
##
##   var mind := BotMind.new(game.db)
##   var idea := mind.think(BotMind.situation(game))   # {"action": {...}}, {"choice": 2} or {}
##
## No idea ({}) means that the journal does not lead to this table: a match continued from a save
## of an older version, in the middle of a question. fallback() decides then.

## The content, for this thread alone.
var _db: ContentDB
var _source: ContentDB
## Entries of the journal before the last moment without a question or anything queued; -1: none.
var _idle := -1


func _init(db: ContentDB) -> void:
	_source = db


## All that think() needs to know about the live table `g`.
static func situation(g: GameController) -> Dictionary:
	return {"seed": g.initial_seed, "scenario": MatchHistory.replay_scenario(g),
		"journal": g.journal.duplicate(true), "log": g.log_lines.duplicate(), "question": _question(g),
		"stale": g.journal_stale, "state": StateCodec.encode(g) if g.journal_stale and not g.is_busy() else {}}


## The plain answer, from a look at the table alone.
static func fallback(g: GameController) -> Dictionary:
	if not g.pending.is_empty():
		return {"choice": 0}
	var actions := g.get_actions()
	return {} if actions.is_empty() else {"action": BotPlanner.greedy(g, actions)}


func think(about: Dictionary) -> Dictionary:
	if _db == null:
		_db = ContentDB.new()
		for part: String in ["heroes", "villains", "locations", "chaos"]:
			_db.set(part, (_source.get(part) as Dictionary).duplicate(true))
	var table := _table(about)
	var idea := {}
	if table != null and table.log_lines == about.log and _question(table) == about.question and not table.game_over:
		if not table.pending.is_empty():
			idea.choice = _answer(about, table.pending.options.size())
		elif not table.get_actions().is_empty():
			idea.action = BotPlanner.best(table)
	if table != null:
		table.abandon()
	return idea


## The table after the first `count` entries of the journal (all of them by default).
func _table(about: Dictionary, count := -1) -> GameController:
	var entries: Array = about.journal if count < 0 else about.journal.slice(0, count)
	var table := GameController.new()
	_db.scenario = about.scenario.duplicate(true)
	table.setup(_db, about.seed)
	_idle = -1
	if about.stale:
		# The journal does not lead here, but the state itself is known.
		return table if StateCodec.decode(table, about.state) else null
	for i in entries.size():
		if not table.is_busy():
			_idle = i
		ChoicePoint.play(table, entries[i])
	return table


## The question is put again for every answer: from the last idle moment, or from the start of
## the match when there was none yet (the villain's first turn).
func _answer(about: Dictionary, count: int) -> int:
	var from := _idle
	var tables: Array[GameController] = []
	var again := func() -> GameController:
		tables.append(_table(about))
		return tables[-1]
	if from >= 0:
		tables.append(_table(about, from))
		var point := ChoicePoint.mark(tables[0])
		var moves: Array = about.journal.slice(from)
		again = func() -> GameController:
			point.rebuild(tables[0], moves)
			return tables[0]
	var best := BotPlanner.answer(count, again)
	for table in tables:
		table.abandon()
	return best


static func _question(g: GameController) -> Array:
	return [] if g.pending.is_empty() else [g.pending.prompt] + g.pending.options.map(func(o: Dictionary) -> String: return str(o.label))
