class_name DrawnCard
extends RefCounted
## A drawn card on its way from the deck into the fan (WipSettings.CARD_FEEL): it leaves
## the pile face down in a small arc, turns over shortly before the hand and sinks into
## its place. Only the paper flies. The card itself lies at its place from the start, so
## the pointer and a click find it at once and nothing has to be waited for or cut off.

static var studio_profile := preload("res://design/studio.tres")
## Last part of the way: the open card sinks into the fan.
const SINK := 0.2
## Height above its place where the card turns, as a part of the arc.
const HOLD := 0.55

## The pile on the screen.
var from: Rect2
## Seconds since it set off; negative while a card drawn with it goes first.
var time := 0.0
var _frames := 0
var _side := 1.0
var _heard := false


func _init(pile: Rect2, order := 0) -> void:
	from = pile
	time = -order * studio_profile.ziehen_abstand


func duration() -> float:
	return maxf(0.05, studio_profile.ziehen_dauer)


func done() -> bool:
	return time >= duration()


## Runs on; true at the moment the card begins to turn over.
func advance(delta: float) -> bool:
	time += FlightLayer.in_flight(delta, _frames)
	_frames += 1
	if _heard or turned() <= 0.0:
		return false
	_heard = true
	return true


## 0 face down, 1 open.
func turned() -> float:
	var length := maxf(0.02, minf(studio_profile.ziehen_umdrehen, duration() * (1.0 - SINK)))
	return clampf((time - duration() * (1.0 - SINK) + length) / length, 0.0, 1.0)


## Lays the paper of `view` where the card is now. At the end this is exactly its rest.
func pose(view: CardView) -> void:
	var paper := view.paper
	paper.visible = time >= 0.0
	var t := clampf(time / duration(), 0.0, 1.0)
	# The pile and the place in the hand, both as the card view sees them.
	var home := paper.position + paper.pivot_offset
	var way := view.get_global_transform().affine_inverse()
	var pile := way * from.get_center()
	var small := from.size.x / view.size.x * way.get_scale().x
	_side = signf(home.x - pile.x) if not is_equal_approx(home.x, pile.x) else -1.0
	var gone := 1.0 - pow(1.0 - t, 2.4)
	var sink := smoothstep(1.0 - SINK, 1.0, t)
	var flip := turned()
	var over := lerpf(flip, smoothstep(0.0, 1.0, flip), 0.65)
	var height: float = studio_profile.ziehen_bogen * (sin(PI * minf(t / (1.0 - SINK), 1.0)) * (1.0 - HOLD) + HOLD * smoothstep(0.0, 0.5, t)) * (1.0 - sink)
	var tilt := sin(PI * gone)
	# While it is in the air the card is complete; it folds into the fan at the end.
	var unfolded := lerpf(1.0, view._expanded, sink)
	paper.fold(unfolded, view.height_at(unfolded))
	paper.place(pile.lerp(home, gone) + Vector2.UP.rotated(way.get_rotation()) * height,
		lerp_angle(way.get_rotation(), 0.0, gone) + _side * 0.12 * tilt,
		lerpf(small, 1.0, smoothstep(0.0, 0.75, t)) + 0.05 * sin(PI * flip))
	paper.turn = _side * PI * (1.0 - over)
	paper.lean = Vector2(0.0, 0.3 * sin(PI * flip)) + paper.lean * sink
	paper.gleam = studio_profile.ziehen_lichtreflex if t < 1.0 else 0.0
	paper.lift = lerpf(1.3, view._expanded, sink)
