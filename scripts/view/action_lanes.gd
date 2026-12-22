class_name ActionLanes
extends RefCounted
## WIP "Aktionen ohne Wartezeit": plays the results of a hero's own actions while the game
## already goes on (ActionFlow). Every result claims the figures and cards it moves. What
## has nothing in common plays at the same time; what needs the same piece waits in the
## order of the actions, and what it waits for then runs faster (`fluss_tempo`), but always
## to its end. Until its turn comes the table shows how it was before (BoardPlayback.rewind()).
## The rules are done with all of it: nothing here changes them.

static var studio_profile := preload("res://design/studio.tres")
## A target that is chosen, but not hit yet.
const CHOSEN := Color("#ffd24d")
## Between the hits of one special on several targets.
const STAGGER := 0.09
## The hit a flight to the missions follows from, by the kind of its token.
const LEADS := {Sym.THUG: ["thug_hit"], "threat": ["henchman_hit", "heroic_drop"]}

## One result on its way, or a figure's walk to its next place.
class Lane extends RefCounted:
	var event: Dictionary
	## Figures and cards only this one may move meanwhile, and those it only flies to.
	var own: Array = []
	var shared: Array = []
	## The hit this one follows from.
	var after: Lane
	## The hero is still on the way to the place where this happens.
	var guest: Puck
	## A token leaves this row (-1: none).
	var row := -1
	var delay := 0.0
	var frame := 0
	var started := false
	var done := false

	func meets(other: Lane) -> bool:
		return own.any(func(piece: Object) -> bool: return piece in other.own or piece in other.shared) \
			or shared.any(func(piece: Object) -> bool: return piece in other.own)

var _stage: BoardPlayback
var _lanes: Array[Lane] = []
## Rows with a gap: location -> seconds until the tokens close up.
var _rows := {}


func _init(stage: BoardPlayback) -> void:
	_stage = stage


func busy() -> bool:
	return not _lanes.is_empty() or not _rows.is_empty()


## A completed mission is still being announced.
func speaks() -> bool:
	return _lanes.any(func(lane: Lane) -> bool: return lane.started and lane.event.kind == "mission_done")


## A cue that runs along (GameState.waiting is off).
func add(event: Dictionary) -> void:
	var board := _stage.board
	var lane := _lane(event.duplicate())
	var e := lane.event
	match e.kind:
		"thug_hit":
			_lift(lane, e.get("piece", Sym.THUG))
			_claim_hero(lane, int(e.hero))
		"henchman_hit":
			if e.get("moving", false):
				lane.own.append(board.rider_pucks[e.id])
			else:
				_claim_card(lane, true)
				_claim_hero(lane, int(e.hero))
		"heroic_drop":
			# A piece is put down; only on a card with pictures a fist is a blow of the hero.
			var blow: bool = e.get("symbol") == Sym.ATTACK and not board.location_views[e.location].has_pieces()
			_claim_card(lane, blow or e.cleared)
			if blow:
				_claim_hero(lane, int(e.get("attacker", -1)))
		"rescue":
			_lift(lane, Sym.CIVILIAN)
		"transfer":
			if e.token == Sym.CIVILIAN:
				_lift(lane, Sym.CIVILIAN)
			lane.after = _lead(lane)
			# A thug's token drops onto the card so hard that the card recoils.
			(lane.own if e.token == Sym.THUG else lane.shared).append(board._core.cards[e.token])
		"weak_spot":
			lane.own.append(board._core.cards[e.id])
		"six_defeat":
			lane.own.append(board.six_pucks[e.id])
		"damage":
			e.tile = int(e.actor.location)
			e.life_after = ActionFlow.health_after(e)
			e.life_before = _life_before(e.actor)
			lane.own.append(_stage.pawn_of(e.actor))
			_claim_hero(lane, int(e.get("attacker", -1)))
	_await_hero(lane)
	# Several hits of one special follow each other closely instead of all at once.
	if lane.own.is_empty() and lane.after == null:
		lane.delay = STAGGER * _lanes.filter(func(l: Lane) -> bool: return l.frame == lane.frame and l.event.kind == e.kind).size()
	_enter(lane)
	if e.kind == "transfer" and e.progress == e.total:
		# The rules count the mission right after this cue.
		var done := _lane({"kind": "mission_done", "token": e.token, "number": _stage.game.missions_completed + 1})
		done.own.assign([board._core.cards[e.token], _stage.hud])
		done.after = lane
		_enter(done)


func _lane(event: Dictionary) -> Lane:
	var lane := Lane.new()
	event.along = true
	event.tempo = 1.0
	lane.event = event
	lane.frame = Engine.get_process_frames()
	return lane


func _enter(lane: Lane) -> void:
	for piece: Object in lane.own:
		if piece is Puck:
			piece.claims += 1
	_lanes.append(lane)


## The strike in the same step that sends this token on its way to the missions.
func _lead(lane: Lane) -> Lane:
	for i in range(_lanes.size() - 1, -1, -1):
		var other := _lanes[i]
		if other.frame != lane.frame:
			break
		if other.event.kind in LEADS.get(lane.event.token, []) and int(other.event.get("location", -1)) == int(lane.event.location):
			return other
	return null


## Health of an enemy before this hit. One of the Six has already lost it when the cue comes,
## so it is what the last hit left, or what the dashboard still shows.
func _life_before(actor: Variant) -> int:
	if not actor is SixEncounter.Member:
		return int(actor.health)
	for i in range(_lanes.size() - 1, -1, -1):
		if _lanes[i].event.get("actor") == actor:
			return _lanes[i].event.life_after
	return int(_stage.board._core.hp[actor.id].text)


func _claim_hero(lane: Lane, index: int) -> void:
	if index >= 0:
		lane.own.append(_stage.board.hero_pucks[index])


## Nothing is rescued or covered before the hero has arrived there.
func _await_hero(lane: Lane) -> void:
	var hero := _stage.game.active_hero()
	if hero == null or hero.location != int(lane.event.get("location", -1)):
		return
	var pawn: Puck = _stage.board.hero_pucks[hero.index]
	if pawn not in lane.own and (pawn.is_moving() or _lanes.any(func(l: Lane) -> bool: return _walks(l, pawn))):
		lane.guest = pawn


func _walks(lane: Lane, pawn: Puck) -> bool:
	return lane.event.kind == "walk" and lane.event.pawn == pawn


## The threat card of a location. While it is claimed it stays on the table, even if the
## rules have already put another one there.
func _claim_card(lane: Lane, alone: bool) -> void:
	var tile: LocationView = _stage.board.location_views[lane.event.location]
	tile.card_held = true
	(lane.own if alone else lane.shared).append(tile)


## A token leaves its row: it stays in sight until it is hit or picked up. The others keep
## their places too, so the next click reaches what is seen there.
func _lift(lane: Lane, token: String) -> void:
	var e := lane.event
	if int(e.slot) < 0:
		return
	var board := _stage.board
	var tile: LocationView = board.location_views[e.location]
	var side := LocationView.TOKEN_SIDE
	var ghost := BoardMesh.plate(board, Vector3(side, 0.09, side), board.to_local(tile.to_global(tile.vacate(int(e.slot)))),
		0.09, Color.WHITE, LocationView.TOKENS[token])
	BoardMesh.contact(ghost, Vector2.ONE * side, Vector3(0.025, -0.046, 0.04), 0.1, 0.09, 0.82)
	var chosen := BoardMesh.glow(ghost, Vector2.ONE * side, Vector3(0, 0.051, 0), 0.095, 0.05, 0.27)
	chosen.material_override.set_shader_parameter("tint", CHOSEN)
	chosen.show()
	e.ghost = ghost
	lane.row = int(e.location)
	_rows[lane.row] = studio_profile.reihe_pause


## A new place for a figure that is still busy: it goes there afterwards. False when it is
## free, then it can go at once.
func later(pawn: Puck, at: Vector3, size: Vector3) -> bool:
	if not _stage.game.flowing or (pawn.claims == 0 and (_stage.game.waiting or not pawn.is_moving())):
		return false
	var goal := pawn.place()
	var goal_size := pawn.size_at_rest()
	for lane in _lanes:
		if _walks(lane, pawn):
			goal = lane.event.to
			goal_size = lane.event.size
	if not goal.is_equal_approx(at) or not goal_size.is_equal_approx(size):
		var walk := _lane({"kind": "walk", "pawn": pawn, "to": at, "size": size})
		walk.own.append(pawn)
		_enter(walk)
		ActionFlow.started(_stage.game)
	return true


## The table still shows what is not finished, after every sync with the rules.
func rewind() -> void:
	for i in range(_lanes.size() - 1, -1, -1):
		_stage.rewind(_lanes[i].event)


func advance(delta: float) -> void:
	if busy():
		_run(delta)
	if not busy() and _stage.game.flow_open:
		ActionFlow.landed(_stage.game)


func _run(delta: float) -> void:
	for lane: Lane in _lanes.duplicate():
		if not lane.started:
			lane.delay -= delta
			if _free(lane):
				_play(lane)
	for lane in _lanes:
		lane.event.tempo = studio_profile.fluss_tempo if _stage.game.waiting or _awaited(lane) else 1.0
	_close_rows(delta)


## Everything before it that needs one of its pieces is done, and its figures stand.
func _free(lane: Lane) -> bool:
	if lane.delay > 0.0 or (lane.after != null and not lane.after.done):
		return false
	for other in _lanes:
		if other == lane:
			break
		if lane.meets(other) or (lane.guest != null and _walks(other, lane.guest)):
			return false
	var stands := true
	for piece: Object in lane.own + [lane.guest]:
		if piece is Puck and piece.is_moving():
			piece.hurry(studio_profile.fluss_tempo)
			stands = false
	return stands


## Something later waits for a piece of this one.
func _awaited(lane: Lane) -> bool:
	return _lanes.any(func(other: Lane) -> bool:
		return not other.started and (other.after == lane or other.meets(lane) or (other.guest != null and _walks(lane, other.guest))))


func _play(lane: Lane) -> void:
	lane.started = true
	lane.after = null
	await _stage.play_along(lane.event)
	_finish(lane)


func _finish(lane: Lane) -> void:
	lane.done = true
	_lanes.erase(lane)
	if is_instance_valid(lane.event.get("ghost")):
		lane.event.ghost.queue_free()
	for piece: Object in lane.own + lane.shared:
		if not is_instance_valid(piece):
			continue
		if piece is Puck:
			piece.claims -= 1
			if piece.claims == 0 and not piece.is_moving():
				piece.move_to(piece.place(), false)
		elif piece is LocationView and not _lanes.any(func(l: Lane) -> bool: return piece in l.own or piece in l.shared):
			piece.card_held = false
			_stage.board.refresh_location(piece.index)
			_stage.rewind_all()


## The tokens close up once nobody has taken one from their row for a moment.
func _close_rows(delta: float) -> void:
	for i: int in _rows.keys():
		if _lanes.any(func(lane: Lane) -> bool: return lane.row == i):
			continue
		_rows[i] -= delta
		if (_rows[i] <= 0.0 or _stage.game.waiting) and _stage.board.location_views[i].slide_row(delta / studio_profile.reihe_dauer):
			_rows.erase(i)


## Ends everything at once, at its place (undo, training, a location that is replaced).
func finish() -> void:
	var skipping := _stage.skipping
	_stage.skipping = true
	for i in 500:
		if _lanes.is_empty():
			break
		for lane in _lanes:
			lane.delay = 0.0
			for piece: Object in lane.own + [lane.guest]:
				if piece is Puck and not lane.started:
					piece.settle()
		advance(0.0)
		_stage.frame_passed.emit()
	for i: int in _rows:
		_stage.board.location_views[i].slide_row(1.0)
	_rows.clear()
	_stage.skipping = skipping
	ActionFlow.landed(_stage.game)
