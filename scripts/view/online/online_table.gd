class_name OnlineTable
extends GhostHand
## This screen's table in an online match. What is decided here counts at once and goes to the
## OnlineSession; it comes back in the course of the match like every other decision. What the
## others decide is played here as soon as the table has shown what came before: pointed out for
## a moment, then done like a click. A table that lags behind leaves the pauses out. The marks of
## the host's referee tell whether this table still shows the same match; if not it is set up anew.
## The table of the host also seats the bot, for heroes without a player.

## Who plays which hero is not what it was.
signal seats_taken

## So long the end of a match can at least be seen before the next one, and so long at most
## everything takes that has still to be shown (seconds).
const LAST_LOOK := Vector2(1.5, 12.0)

var note: OnlineNote
var _session: OnlineSession
## All decisions of this match in their order, and the mark before the first. The session may
## already be at the next match.
var _course: Array
var _start_mark := ""
## Entries of the course that have happened on this table.
var _played := 0
## Decisions made here that have not come back yet.
var _ahead: Array = []
## Entries whose mark was compared; -1: not even that of the start.
var _compared := -1
## What happens on the table now was decided somewhere else.
var _theirs := false
## The next decision has been pointed out.
var _shown := false
var _wait := 0.0
## This table went another way and waits for a new one.
var _wrong := false
## The next match waits for this table.
var _leaving := false
## Nothing is heard from the host: nobody acts here, it would be lost.
var _stalled := false


func join(session: OnlineSession, game: GameController, hud: Hud, playback: BoardPlayback) -> void:
	setup(game, hud, playback)
	name = "OnlineTable"
	_session = session
	_course = session.course
	_start_mark = session.match_start.mark
	note = OnlineNote.new(hud, session)
	hud._root.add_child(note)
	game.decided.connect(_on_decided)
	session.seats_changed.connect(_take_seats)
	session.told.connect(note.say)
	_take_seats()


func _process(delta: float) -> void:
	if _stalled != _session.stalled() and not (_wrong or _leaving or _game.game_over):
		_stalled = not _stalled
		_game.spectator = _stalled
		seats_taken.emit()
	if _wrong or not (_leaving or _session.in_match()):
		return
	if not _hud.exchange.moving():
		_theirs = false
	_come_back()
	if _wrong or not _asked():
		_shown = false
		return
	_compare()
	var idea := _next()
	if _wrong or idea.is_empty() or is_instance_valid(_playback.opening) or _hud.laying_out:
		return
	if _leaving or _course.size() - _played > 1:
		_hud.banner.finish()
	elif not at_rest():
		return
	elif not _shown:
		_shown = true
		# The end of a turn and an action taken back are nothing to point at.
		var plain: bool = idea.has("undo") or idea.get("action", {}).get("kind") == "end_turn"
		_wait = 0.0 if plain else studio_profile.mitspieler_zeigen
		if not plain:
			point_out(idea)
		return
	elif _wait > 0.0:
		_wait -= delta
		return
	_play(idea)


## The next match waits. What was decided in this one is still shown, up to its last blow; nobody
## acts here any more.
func last_look() -> void:
	if _wrong or _leaving:
		return
	_leaving = true
	_game.spectator = true
	var stop := Time.get_ticks_msec() + int(LAST_LOOK.y * 1000)
	while not _wrong and (_played < _course.size() or _game.waiting or not at_rest()) and Time.get_ticks_msec() < stop:
		await get_tree().process_frame
	if _game.game_over:
		await get_tree().create_timer(LAST_LOOK.x).timeout


## The rules wait for a decision.
func _asked() -> bool:
	return not (_game.waiting or _game.game_over or _hud.exchange.moving()) and (not _game.pending.is_empty() or _game._queue.is_empty())


## A question with one answer is asked only to be seen (StoryExchange). The course of the match
## knows nothing of it: its player clicks it away, everywhere else it goes by itself.
func _only_shown() -> bool:
	return _game.pending.get("options", []).size() == 1


func _next() -> Dictionary:
	if _only_shown():
		return {"choice": 0} if _leaving or not _game.away_player().is_empty() else {}
	return _course[_played].entry if _ahead.is_empty() and _played < _course.size() else {}


func _play(idea: Dictionary) -> void:
	_shown = false
	var counts := not _only_shown()
	var entries := _game.journal.size()
	var done := true
	_theirs = true
	if idea.has("undo"):
		_game.unlocked(_hud.take_back)
		done = _game.journal.size() < entries
	else:
		done = play_out(idea)
	_theirs = _hud.exchange.moving()
	_played += int(counts)
	if not done:
		_go_wrong()


func _on_decided(entry: Dictionary) -> void:
	if not _theirs and not _wrong and not _leaving and _session.in_match():
		_ahead.append(entry)
		if not _session.submit(entry):
			_go_wrong()


## One's own decisions come back in the order they were made.
func _come_back() -> void:
	while not _ahead.is_empty() and _played < _course.size():
		var known: Dictionary = _course[_played]
		if known.by != _session.me or known.entry != _ahead[0]:
			_go_wrong()
			return
		_ahead.pop_front()
		_played += 1


func _compare() -> void:
	if _compared == _played or not _ahead.is_empty() or _only_shown():
		return
	_compared = _played
	if MatchReferee.mark(_game) != (_course[_played - 1].mark if _played > 0 else _start_mark):
		_go_wrong()
	elif not _leaving:
		_session.agree()


func _go_wrong() -> void:
	push_warning("Online: this table went another way than the match at decision %d" % _played)
	if _leaving:
		_wrong = true
	elif _session.again():
		_wrong = true
		# Nobody acts on it until the new one is there.
		_game.spectator = true
	else:
		_session.give_up()


func _take_seats() -> void:
	var away := {}
	if _session.in_match():
		for hero: int in _session.seats:
			if _session.seats[hero] != _session.me:
				away[hero] = _session.player_of(hero)
	_game.away_heroes = away
	_game.away_questions = "" if not _session.in_match() or _session.me == OnlineSession.HOST else _session.name_of(OnlineSession.HOST)
	if _session.role == OnlineSession.Role.HOST:
		_hud.bot_switch.give(_session.bots.duplicate())
	seats_taken.emit()
