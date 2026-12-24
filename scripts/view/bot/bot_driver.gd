class_name BotDriver
extends Node
## WIP "Bot spielt mit" (WipSettings.BOT_PLAYER): plays the heroes in GameState.bot_heroes on the
## real table, with everything there is to see. BotMind thinks out the next decision on a copy of
## the match, on another thread and as soon as the rules rest. Once the table has come to rest too
## the choice is shown for a moment (the card rises, the symbol slides out, the target lights up)
## and then goes the same way as a click. Nothing is planned beyond that one decision: whoever
## switches the bot off goes on exactly there. Holding the space bar leaves out the pauses.

static var studio_profile := preload("res://design/studio.tres")

var _game: GameController
var _hud: Hud
var _playback: BoardPlayback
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
	name = "BotDriver"
	_game = game
	_hud = hud
	_playback = playback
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
		_show()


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
	if _hud.covered() or (_hud.training_room != null and _hud.training_room.visible):
		return false
	return not (_game.flow_open or _playback.running or _playback.lanes.busy() or is_instance_valid(_playback.opening) \
		or _hud.laying_out or _hud.banner.busy() or _hud.hand_swoosh.busy() or _hud.hand_view.dealing() \
		or _hud.flights.busy() or _hud.exchange.moving())


## Where a player would have the pointer now.
func _show() -> void:
	if _idea.has("choice"):
		var option: int = _idea.choice
		if _card_of(option) >= 0:
			_hud.hand_view.present(_card_of(option))
		elif _hud.choice_stage.open:
			_hud.choice_stage.point(option)
		elif _hud.crisis_stage.open:
			_hud.crisis_stage.point(option)
		elif _hud.exchange.visible:
			_hud.exchange.point(option)
		elif _hud.decision.visible:
			_hud.decision.point(option)
		elif option < _hud._actions_box.get_child_count():
			HudSkin.light(_hud._actions_box.get_child(option))
	elif _idea.action.kind == "play":
		_hud.hand_view.present(_idea.action.index)
	else:
		_hud.dock.point(_idea.action)


func _act() -> void:
	var question := _game.pending
	var entries := _game.journal.size()
	var alone := _game.bot_plays_all()
	_game.unlocked(_do.bind(_idea))
	if _game.journal.size() > entries:
		_game.bot_moves += int(alone)
	elif is_same(question, _game.pending) and not _hud.exchange.moving():
		push_warning("Bot: the rules do not allow %s" % _idea)
		_hud.bot_switch.give([])
	_forget()


func _do(idea: Dictionary) -> void:
	if idea.has("choice"):
		if _card_of(idea.choice) >= 0:
			_hud._discard_index(_card_of(idea.choice))
		else:
			_hud.choose_option(idea.choice)
	elif idea.action.kind == "play":
		_hud._play_index(idea.action.index)
	else:
		_game.perform(idea.action)


## The card in the hand that this answer means, -1 if it is not about one.
func _card_of(option: int) -> int:
	return int(_game.pending.options[option].get("card_index", -1)) if _game.pending.kind in ["discard", "hand"] else -1
