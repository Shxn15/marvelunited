class_name TablePick
extends Node3D
## WIP "Auswahl auf dem Tisch" (WipSettings.TABLE_PICK): the open question is answered on the
## table itself. An arrow of light floats over everything that can be chosen. The thing below
## it is clickable too, and the whole location while there is only one answer there. The words
## belong to the ChoiceStage, which also hands the answer to the rules.

signal aimed(spot: ChoiceMap.Spot)
signal picked(spot: ChoiceMap.Spot)

static var studio_profile := preload("res://design/studio.tres")
## A click this soon was meant for what was there before the question.
const SETTLE := 0.2
## The next arrow comes in this much later.
const WAVE := 0.045
## Upper edge of a location card, in front of the printed name.
const EDGE := Vector3(0, 0.13, -2.55)
const LIFT_TIME := 0.11
## Two arrows at the same height stand at least this far apart, a little more than their width.
const APART := 1.2

var board: BoardView
var open := false
## Nobody answers here (replay viewer): arrows, but no mouse.
var mute := false
## The answer whose picture above the hand is below the mouse (ChoiceTray), -1 without one.
var pointed := -1
var _map: ChoiceMap
var _arrows: Array[PickArrow] = []
## The arrow of the last answer, still in the table.
var _leaving: Array[PickArrow] = []
var _aim: ChoiceMap.Spot
var _time := 0.0
var _age := 0.0
## Location -> how far its card and the figures on it are lifted.
var _lifted := {}


func _init(p_board: BoardView) -> void:
	board = p_board
	name = "TablePick"
	set_process(false)


func ask(map: ChoiceMap, p_mute := false) -> void:
	end()
	_map = map
	mute = p_mute
	open = true
	pointed = -1
	_age = 0.0
	for spot: ChoiceMap.Spot in map.spots:
		var arrow := PickArrow.new(spot, WAVE * _arrows.size())
		add_child(arrow)
		_arrows.append(arrow)
	board._clear_hover()
	board.picks = take
	board._highlight()
	set_process(true)
	_process(0.0)


## The question is gone: the arrow of the answer stabs the table, the others vanish at once.
func end(option := -1) -> void:
	if not open:
		return
	open = false
	_point_at(null)
	for i: int in _lifted:
		_set_height(i, 0.0)
	_lifted.clear()
	for arrow in _arrows:
		if arrow.spot.option == option and arrow.visible:
			arrow.stab()
			_leaving.append(arrow)
		else:
			arrow.hide()
			arrow.queue_free()
	_arrows.clear()
	board.picks = Callable()
	board._highlight()


func _process(delta: float) -> void:
	_time += delta
	_age += delta
	var beat := sin(TAU * _time / maxf(0.2, studio_profile.pfeil_takt))
	if open:
		_look()
		_lift(delta)
		for arrow in _arrows:
			_seat(arrow)
		_spread()
		for arrow in _arrows:
			arrow.advance(delta, beat, _time, arrow.spot == _aim)
	for arrow in _leaving:
		arrow.advance(delta, beat, _time, false)
		if arrow.gone:
			arrow.queue_free()
	_leaving = _leaving.filter(func(arrow: PickArrow) -> bool: return not arrow.gone)
	if not open and _leaving.is_empty():
		set_process(false)


## The table may be rebuilt and figures may move while the question is open.
func _seat(arrow: PickArrow) -> void:
	var spot := arrow.spot
	var pawn := pawn_of(spot)
	if pawn != null:
		arrow.visible = pawn.visible
		arrow.seat(pawn.position, Puck.MODEL_HEIGHT * pawn.scale.y + 0.16, 0.8 * pawn.scale.x)
		return
	var tile: LocationView = board.location_views[spot.location]
	arrow.visible = tile.visible
	if spot.target == ChoiceSpots.PLACE:
		arrow.seat(tile.position + EDGE)
	elif spot.target == ChoiceSpots.THREAT:
		# On its title, so that what the threat does stays readable.
		arrow.seat(tile.position + Vector3(0, 0.12, LocationView.THREAT_Z - 1.1))
	elif spot.target == ChoiceSpots.CRISIS:
		arrow.seat(tile.crisis_place(), 0.1, 0.5)
	else:
		var slots := _slots(spot)
		if slots.is_empty():
			arrow.hide()
			return
		tile.light_tokens(slots, PickArrow.TINTS[spot.deed])
		if arrow.slot not in slots:
			arrow.slot = _clearest(tile, slots)
		arrow.seat(tile.token_place(arrow.slot), 0.1, 0.42)


## Of several tokens the one that is seen best beside the figures in front of it.
func _clearest(tile: LocationView, slots: Array) -> int:
	var best: int = slots[0]
	var most := -1.0
	for slot: int in slots:
		var at := board.camera.unproject_position(tile.token_place(slot)).x
		var room := INF
		for pawn: Puck in board.figures():
			if pawn.visible and tile.contains(pawn.place()):
				room = minf(room, absf(at - board.camera.unproject_position(pawn.place()).x))
		if room > most + 1.0:
			most = room
			best = slot
	return best


## Arrows that would cover each other in the picture stand side by side: the one of a figure
## over its head, the one of the token behind it beside that.
func _spread() -> void:
	var camera := board.camera
	# Where the tips are in the picture; an arrow needs `width` there.
	var tips: Array[Vector2] = []
	for figures: bool in [true, false]:
		for arrow in _arrows:
			if not arrow.visible or arrow.spot.is_figure() != figures:
				continue
			var tip := camera.unproject_position(arrow.tip())
			var width := APART * tip.distance_to(camera.unproject_position(arrow.tip() + camera.global_basis.x))
			var row := tips.filter(func(other: Vector2) -> bool: return absf(other.y - tip.y) < width).map(func(other: Vector2) -> float: return other.x)
			var place := _nearest_gap(tip.x, row, width)
			arrow.aside = (place - tip.x) / width * APART
			tips.append(Vector2(place, tip.y))


## The place nearest to `home` that is `width` away from all in `row`.
func _nearest_gap(home: float, row: Array, width: float) -> float:
	var places := [home]
	for x: float in row:
		places.append_array([x + width, x - width])
	places = places.filter(func(place: float) -> bool: return row.all(func(x: float) -> bool: return absf(place - x) > width - 0.5))
	var best: float = places[0]
	for place: float in places:
		if absf(place - home) < absf(best - home) - 0.5:
			best = place
	return best


## The figure an answer means, or null.
func pawn_of(spot: ChoiceMap.Spot) -> Puck:
	if spot.target == ChoiceSpots.VILLAIN:
		return board.villain_puck
	var id := spot.target.get_slice("/", 1)
	match spot.target.get_slice("/", 0):
		"hero":
			return board.hero_pucks[int(id)]
		"six":
			return board.six_pucks.get(id)
		"companion":
			return board.companion_pucks.get(id)
		"rider":
			return board.rider_pucks.get(id)
	return null


## The tokens an answer means: a certain one, or all of that kind at the location.
func _slots(spot: ChoiceMap.Spot) -> Array:
	var loc: LocationState = board.game.locations[spot.location]
	if spot.slot >= 0:
		return [spot.slot] if spot.slot < loc.tokens.size() else []
	return range(loc.tokens.size()).filter(func(i: int) -> bool: return loc.matches(i, spot.target))


func _look() -> void:
	var away: bool = mute or board._right_pressed or (board._pressing and board._dragged) \
		or get_viewport().gui_get_hovered_control() != null
	_point_at(_map.of_option(pointed) if away else at(board._pointer))


func _point_at(spot: ChoiceMap.Spot) -> void:
	if spot == _aim:
		return
	for lit: ChoiceMap.Spot in [_aim, spot]:
		if lit == null:
			continue
		var on := lit == spot
		var pawn := pawn_of(lit)
		if pawn != null:
			pawn.set_lit(on)
		elif lit.location < board.location_views.size():
			(board.location_views[lit.location] as LocationView).set_aimed(lit.target, on, PickArrow.TINTS[lit.deed])
	_aim = spot
	aimed.emit(spot)


## What a click at `pixel` chooses: the arrow itself, else the thing there, else the only
## answer at the location there. Null beside all of them.
func at(pixel: Vector2) -> ChoiceMap.Spot:
	var best: ChoiceMap.Spot = null
	var nearest := 1.0
	for arrow in _arrows:
		var box := on_screen(arrow)
		var off := box.get_center().distance_to(pixel) / maxf(1.0, box.size.y * 0.5 + 4.0)
		if arrow.visible and off < nearest:
			nearest = off
			best = arrow.spot
	if best != null:
		return best
	for spot: ChoiceMap.Spot in _map.spots:
		var pawn := pawn_of(spot)
		if pawn != null and board._over_puck(pixel, pawn):
			return spot
	var index := board._location_at(pixel)
	if index < 0:
		return null
	var tile: LocationView = board.location_views[index]
	var slot := tile.marker_at(board.world_point(pixel, LocationView.TOKEN_Y))
	var point := board.world_point(pixel, 0.09)
	for spot: ChoiceMap.Spot in _map.spots:
		if spot.location != index:
			continue
		if (spot.target == ChoiceSpots.CRISIS and tile.over_crisis(point)) \
				or (spot.target == ChoiceSpots.THREAT and tile.over_threat(point)) \
				or (slot >= 0 and spot.target in LocationView.TOKENS and slot in _slots(spot)):
			return spot
	return _map.alone_at(index)


## The arrow in the picture, in pixels.
func on_screen(arrow: PickArrow) -> Rect2:
	var middle := board.camera.unproject_position(arrow.middle())
	var half := middle.distance_to(board.camera.unproject_position(arrow.middle() + board.camera.global_basis.y * arrow.half_height()))
	return Rect2(middle - Vector2.ONE * half, Vector2.ONE * half * 2.0)


## Where the arrow below the mouse is in the picture; empty without one.
func aim_box() -> Rect2:
	for arrow in _arrows:
		if arrow.spot == _aim:
			return on_screen(arrow)
	return Rect2()


## The other arrows in the picture, for words that must not cover them.
func other_boxes() -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	for arrow in _arrows:
		if arrow.visible and arrow.spot != _aim:
			boxes.append(on_screen(arrow))
	return boxes


## Every click on the table is for the question while it is open, also one beside the answers.
func take(pixel: Vector2) -> bool:
	var spot := at(pixel) if not mute and _age >= SETTLE else null
	if spot != null:
		picked.emit(spot)
	return true


## The location below the mouse comes a little off the table, with everything on it.
func _lift(delta: float) -> void:
	var wanted := _aim.location if _aim != null and _aim.target == ChoiceSpots.PLACE else -1
	var most: float = studio_profile.pfeil_karte_heben
	if wanted >= 0 and not _lifted.has(wanted):
		_lifted[wanted] = 0.0
	for i: int in _lifted.keys():
		_lifted[i] = move_toward(_lifted[i], most if i == wanted else 0.0, delta * most / LIFT_TIME)
		_set_height(i, _lifted[i])
		if i != wanted and _lifted[i] <= 0.0:
			_lifted.erase(i)


func _set_height(i: int, height: float) -> void:
	if i >= board.location_views.size():
		return
	var tile: LocationView = board.location_views[i]
	var ground := board.location_position(i)
	tile.position.y = ground.y + height
	for pawn: Puck in board.figures():
		if pawn.is_moving() or pawn.held:
			continue
		var off := (pawn.place() - ground).abs()
		if maxf(off.x, off.z) < LocationView.SIZE.x * 0.5:
			pawn.position.y = pawn.place().y + height
