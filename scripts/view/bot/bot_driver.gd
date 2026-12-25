class_name BotDriver
extends GhostHand
## WIP "Bot spielt mit" (WipSettings.BOT_PLAYER): plays the heroes in GameState.bot_heroes on the
## real table, with everything there is to see. BotMind thinks out the next decision on a copy of
## the match, on another thread and as soon as the rules rest. Once the table has come to rest too
## the choice is shown for a moment and then goes the same way as a click (GhostHand). Nothing is
## planned beyond that one decision: whoever switches the bot off goes on exactly there. Holding
## the space bar leaves out the pauses.

var _mind: BotMind
## The thought on the other thread (-1: none) and where it puts its idea.
var _task := -1
var _thought := {}
## What is decided now: the length of the journal (-1: nothing) and the open question.
var _entries := -1
var _question := {}
var _idea := {}
var _shown := false
var _wait := 0.0


func setup(game: GameController, hud: Hud, playback: BoardPlayback) -> void:
	super(game, hud, playback)
	name = "BotDriver"
	_mind = BotMind.new(game.db)


func _process(delta: float) -> void:
	_listen()
	if not _game.bot_decides() or _game.waiting or (_game.pending.is_empty() and _game.is_busy()):
		_forget()
		return
	if _entries != _game.journal.size() or not is_same(_question, _game.pending):
		_forget()
		if _task >= 0:
			return
		_think()
	if not _calm():
		_pause(studio_profile.bot_denkpause)
		return
	_wait -= delta
	if _wait > 0.0 or _idea.is_empty():
		return
	if _shown:
		_act()
	else:
		_shown = true
		# The end of a turn is no place to point at.
		_pause(studio_profile.bot_zeigen if _idea.get("action", {}).get("kind") != "end_turn" else 0.0)
		point_out(_idea)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _pause(seconds: float) -> void:
	_wait = 0.0 if Input.is_key_pressed(KEY_SPACE) else seconds


func _think() -> void:
	_entries = _game.journal.size()
	_question = _game.pending
	if _question.get("options", []).size() == 1:
		# Asked only to be seen: there is nothing to think about, and the journal never knows of it.
		_idea = {"choice": 0}
		return
	var about := BotMind.situation(_game)
	var mind := _mind
	var thought := {}
	_thought = thought
	_task = WorkerThreadPool.add_task(func() -> void: thought.idea = mind.think(about))


## A thought cannot be stopped. One that comes too late is not listened to.
func _listen() -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _entries >= 0:
		_idea = _thought.get("idea", {})
		if _idea.is_empty():
			_idea = BotMind.fallback(_game)


func _forget() -> void:
	_entries = -1
	_question = {}
	_idea = {}
	_shown = false


## Nothing moves any more, no window lies over the table, and nobody rebuilds it by hand.
func _calm() -> bool:
	return not _hud.covered() and not (_hud.training_room != null and _hud.training_room.visible) and at_rest()


func _act() -> void:
	var entries := _game.journal.size()
	var alone := _game.bot_plays_all()
	if not play_out(_idea):
		push_warning("Bot: the rules do not allow %s" % _idea)
		_hud.bot_switch.give([])
	elif _game.journal.size() > entries:
		_game.bot_moves += int(alone)
	_forget()
