extends RefCounted
## The TV while phones play. The cards and the keys are on the phones, so here they make room for the
## table; what a thumb does shows at once: the card it pulls up looks in from below, what it aims at
## gets a frame, the camera goes where somebody wants to look and comes back by itself. Whoever takes
## the mouse has the whole PC game again. Nothing here decides anything.

const MatchPage := preload("res://scripts/tv/match_page.gd")
const Stage := preload("res://scripts/tv/couch_stage.gd")
## The hand comes back for so long after the mouse was used.
const MOUSE_MS := 9000
## A place, and the board of the villain: beside its middle, and how near.
const PLACE := Vector3(0.0, 0.0, 0.55)
const PLACE_DISTANCE := 8.4
const BOARD := Vector3(0.0, 0.0, 0.45)
const BOARD_DISTANCE := 8.4
## While something at his own place is aimed at, the camera leans there; after the hit it stays a moment.
const LEAN := 0.60
const LEAN_IN := 0.32
const LEAN_OUT := 0.55
const LINGER := 0.85
const ALL := -1
const VILLAIN_BOARD := BoardControls.DASHBOARD

## Phones play and nobody uses the mouse.
var on := false
## Where the camera was sent: a place, VILLAIN_BOARD or ALL.
var looking := ALL
var stage: Stage
var _hud: Hud
var _playback: BoardPlayback
var _selection: Node
var _mouse_at := -MOUSE_MS
var _phase := -1
var _lean := 0.0
var _leans := false
var _linger := 0.0
var _slide: Tween


func attach(selection: Node, hud: Hud, playback: BoardPlayback) -> void:
	_selection = selection
	_hud = hud
	_playback = playback
	stage = null
	on = false
	looking = ALL
	_leans = false
	_lean = 0.0
	_phase = -1
	if hud != null and hud._root != null:
		stage = Stage.new()
		hud._root.add_child(stage)
		# Over the table and the hand, under every window.
		hud._root.move_child(stage, hud.hand_view.get_index() + 1)
		stage.build(hud)


## The mouse at the PC was moved or pressed.
func touched() -> void:
	_mouse_at = Time.get_ticks_msec()


## Once a frame. `remote`: phones play.
func advance(delta: float, remote: bool) -> void:
	if not is_instance_valid(_hud) or not is_instance_valid(stage):
		return
	var wanted := remote and Time.get_ticks_msec() - _mouse_at >= MOUSE_MS
	if wanted != on:
		_set_on(wanted)
	var game := _hud.game
	if game.phase != _phase:
		_phase = game.phase
		if on and _phase in [GameController.Phase.VILLAIN, GameController.Phase.SENTINEL]:
			look(ALL)
	_lean_camera(delta)
	stage.advance(delta)


func _set_on(wanted: bool) -> void:
	on = wanted
	_hud.set_couch(on)
	stage.shield(on)
	if not on:
		let_go()
	if _playback == null or not is_instance_valid(_playback.board):
		return
	if _slide != null:
		_slide.kill()
	var board := _playback.board
	board.pointer_off = on
	_slide = _hud.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_slide.tween_property(board, "screen_margin_bottom", _hud.screen_margins().bottom, 0.6)


# ---------------------------------------------------------------- what a thumb does

## "lift": a card on its way up, "aim": a target, "view": the camera, "turn": two fingers.
func hear(said: Dictionary, word: String, page: MatchPage, hud: Hud) -> void:
	if not is_instance_valid(stage):
		return
	_mouse_at = -MOUSE_MS
	match str(said.t):
		"lift":
			_lift(word, _part(said, "h"), page, hud.game)
		"aim":
			_aim(word, page, hud.game)
		"view":
			look(clampi(int(_part(said, "at", -2.0, 12.0)), VILLAIN_BOARD, hud.game.locations.size() - 1))
		"turn":
			if on and _playback != null:
				_playback.board.turn_view(Vector2(_part(said, "x", -400.0, 400.0), _part(said, "y", -400.0, 400.0)), _part(said, "z", 0.5, 2.0, 1.0))


static func _part(said: Dictionary, field: String, low := 0.0, high := 1.0, otherwise := 0.0) -> float:
	var number: Variant = said.get(field, otherwise)
	return clampf(number, low, high) if (number is float or number is int) and is_finite(number) else otherwise


## Whatever a thumb held is let go.
func let_go() -> void:
	if is_instance_valid(stage):
		stage.drop()
		stage.frame({})
	_leans = false
	_linger = 0.0
	if is_instance_valid(_hud):
		_hud.preview_card(-1)
		_hud.dock.clear_choices()


## Something was done: the card flies off, the camera comes back by itself.
func done(name: String) -> void:
	_mouse_at = -MOUSE_MS
	if not is_instance_valid(stage):
		return
	stage.played()
	stage.frame({})
	if _leans:
		_leans = false
		_linger = LINGER
	if is_instance_valid(_hud):
		_hud.preview_card(-1)
		_hud.dock.clear_choices()
	if name != "skip" and looking != ALL:
		look(ALL)


## `height`: 0 in the hand, 1 far enough to be played.
func _lift(name: String, height: float, page: MatchPage, game: GameController) -> void:
	var index := page.card_of(name, game)
	var hero: HeroState = game.decider()
	if index < 0 or hero == null or index >= hero.hand.size() or height <= 0.0:
		stage.drop()
		_hud.preview_card(-1)
		return
	stage.lift(hero.hand[index], hero.color, height, game.pending.get("kind") == "discard")
	_hud.preview_card(index if height > 0.3 and game.pending.is_empty() else -1)


func _aim(name: String, page: MatchPage, game: GameController) -> void:
	var board := _playback.board if _playback != null else null
	if board == null:
		return
	var option := page.question.option_of(game, name)
	if option >= 0:
		_point(option, game)
		return
	var action: Dictionary = page.actions.get(name, {})
	if action.is_empty() or game.active_hero() == null:
		stage.frame({})
		_leans = false
		_hud.dock.clear_choices()
		return
	_hud.dock.point(action)
	var here := game.active_hero().location
	var on_place := str(action.kind) == "move"
	var at := int(action.to) if on_place else int(action.get("location", here))
	stage.frame({"board": board, "at": at, "on": page.target_of(game, game.active_hero(), action), "name": page.title_of(game, action), "tint": ActionArt.COLORS.get(ActionArt.action_symbol(action), Color.WHITE)})
	_leans = not on_place
	_linger = 0.0
	if _leans:
		board.guest_lens.point = board.location_position(at) + PLACE
		board.guest_lens.closer = LEAN


## The answer below a thumb lights up where the question is asked on the TV.
func _point(option: int, game: GameController) -> void:
	if _hud.choice_stage.open:
		_hud.choice_stage.point(option)
	elif _hud.crisis_stage.open:
		_hud.crisis_stage.point(option)
	elif _hud.exchange.visible:
		_hud.exchange.point(option)
	elif _hud.decision.visible:
		_hud.decision.point(option)
	var spots := ChoiceSpots.read(game)
	var spot: Dictionary = spots[option] if option < spots.size() else {}
	if spot.get("target", "") == ChoiceSpots.PLACE:
		stage.frame({"board": _playback.board, "at": spot.location, "on": "place", "name": game.locations[spot.location].name, "tint": Color("#ffd05a")})
	else:
		stage.frame({})


# ---------------------------------------------------------------- the camera

func look(at: int) -> void:
	looking = at
	if _playback == null or not is_instance_valid(_playback.board):
		return
	var board := _playback.board
	match at:
		ALL:
			board.look_from(Vector3.ZERO, BoardControls.DIST_DEFAULT)
		VILLAIN_BOARD:
			board.look_from(board._core.position + BOARD, BOARD_DISTANCE)
		_:
			board.look_from(board.location_position(at) + PLACE, PLACE_DISTANCE)


func _lean_camera(delta: float) -> void:
	if _playback == null or not is_instance_valid(_playback.board):
		return
	_linger = maxf(0.0, _linger - delta)
	var to := 1.0 if _leans or _linger > 0.0 else 0.0
	_lean = move_toward(_lean, to, delta / (LEAN_IN if to > 0.0 else LEAN_OUT))
	_playback.board.guest_lens.push = smoothstep(0.0, 1.0, _lean)


# ---------------------------------------------------------------- others

func show_mood(hero: HeroState, number: int) -> void:
	if is_instance_valid(stage):
		stage.mood(hero, MatchPage.mood_art(_hud.game.db, hero.id, MatchPage.MOODS[number]), number)


## Whom the phones look at in the selection stands on the table as a projection: place -> hero.
func show_guests(guests: Dictionary) -> void:
	if is_instance_valid(_selection):
		_selection.screen.show_guests(guests)


## The one a phone looks at now also has his values on the TV.
func look_at_one(id: String) -> void:
	var screen: SelectionScreen = _selection.screen
	screen._on_looked(id)
	if not id.is_empty():
		screen.band.look_at_one(id)
