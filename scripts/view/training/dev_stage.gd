extends Node
## Plays a Rehearsal on the table (training room, "Dev Tools"): the window of the training room
## makes way, the question or the event runs as in a match, and after a moment of calm the table
## stands as before and the training room is back. The TRAININGSRAUM button ends a test early.

const EndTurnGuard := preload("res://scripts/view/end_turn_guard.gd")
## Time to see the result before the table goes back.
const CALM := 0.8

enum Step {REST, SETUP, SHOW, CALM, STOP}

var step := Step.REST
var game: GameController
var hud: Hud
var board: BoardView
var playback: BoardPlayback
var room: TrainingRoom
var _test: Rehearsal
## Whose hand of cards was on show, and the last hero the banner has announced.
var _holder := ""
var _announced := ""
## The heroes the bot plays; it leaves the answers of a test to the one who tests.
var _bots := []
var _left := 0.0


static func attach(p_hud: Hud, p_board: BoardView, p_playback: BoardPlayback) -> void:
	var stage := new()
	stage.name = "DevStage"
	stage.game = p_hud.game
	stage.hud = p_hud
	stage.board = p_board
	stage.playback = p_playback
	stage.room = p_hud.training_room
	p_hud.add_child(stage)
	stage.room.test_requested.connect(stage.begin)
	stage.room.test_stopped.connect(stage.stop)


func _ready() -> void:
	set_process(false)


func begin(kind: String) -> void:
	if step != Step.REST:
		return
	_bots = game.bot_heroes
	hud.bot_switch.give([])
	_holder = game.active_hero().id if game.active_hero() != null else ""
	_announced = hud.banner._last_hero
	_test = Rehearsal.start(game, kind)
	if _test == null:
		hud.bot_switch.give(_bots)
		room.refresh()
		return
	room.set_testing(true)
	hud.end_screen_waits = kind == "final_blow"
	hud._overlay.way_back = stop
	step = Step.SETUP
	set_process(true)


## Ends the test at once. What still moves is brought to its end first.
func stop() -> void:
	if step == Step.REST:
		return
	step = Step.STOP
	Rehearsal.halt(game)


func _process(delta: float) -> void:
	match step:
		Step.SETUP:
			if _quiet():
				step = Step.SHOW
				_show()
		Step.SHOW:
			if _quiet() and not _asks():
				step = Step.CALM
				_left = CALM
		Step.CALM:
			_left -= delta
			if not _quiet() or _asks():
				step = Step.SHOW
			elif _left <= 0.0:
				_finish()
		Step.STOP:
			hud.banner.finish()
			if playback.running or game.waiting:
				playback.skipping = true
			else:
				_finish()


func _show() -> void:
	_test.run(game)
	if _test.kind == "end_turn":
		var action := {"kind": "end_turn", "use_location": false}
		if WipSettings.enabled(WipSettings.END_BUBBLE):
			hud.end_bubble.only_shown = true
			hud.end_bubble.asks(hud._end_actions.get_child(-1), action, game)
		else:
			EndTurnGuard.ask(hud, game, action, func() -> void: pass)


## Nothing moves any more.
func _quiet() -> bool:
	return not game.waiting and not playback.running and not playback.lanes.busy() and not hud.banner.visible \
		and not hud.hand_swoosh.busy() and not hud.hand_view._cards.any(func(c: CardView) -> bool: return c.dealing or c.arrival != null) \
		and not board.hero_falling() and not playback._figures_moving()


## The player has something to answer.
func _asks() -> bool:
	return not game.pending.is_empty() or hud.has_node("EndTurnWarning") or hud.end_bubble.is_open() or hud._overlay.visible


func _finish() -> void:
	step = Step.REST
	set_process(false)
	if hud.has_node("EndTurnWarning"):
		hud.get_node("EndTurnWarning").free()
	hud.end_bubble.close()
	hud.end_bubble.only_shown = false
	hud.banner.finish()
	hud.banner._last_hero = _announced
	hud.flights.finish_all()
	hud.dock.clear_choices()
	hud.hand_swoosh.rest_with(_holder)
	hud.story_bar.set_revealing(false)
	# The cards of the restored hand are not drawn anew.
	hud._decks.clear()
	board.villain_gone = false
	board.lens.clear()
	board.settle_figures()
	playback.finale_done = false
	_test.finish(game)
	_test = null
	playback.on_turn(_holder, "")
	board.settle_figures()
	hud.hand_view.settle()
	hud.end_screen_waits = false
	hud._overlay.way_back = Callable()
	room.set_testing(false)
	room.open()
	hud.bot_switch.give(_bots)
