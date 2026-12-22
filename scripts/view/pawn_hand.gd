class_name PawnHand
extends RefCounted
## WIP "Figuren anfassen": the player's hand on a figure. It jumps up on a short spring and
## then hangs from the pointer by its head: its place follows the mouse without any delay,
## only the lean swings behind like a pendulum. The hand knows no rules; BoardInput decides
## where the figure is put down (Puck.put_down()).

static var studio_profile := preload("res://design/studio.tres")
## The pointer moves the figure in the plane at this height above its foot.
const GRIP := 0.84
## The hand stays above the table: at most this far from its middle.
const REACH := 17.0
## Spring and pendulum are worked out in steps of this length, whatever the frame rate.
const STEP := 1.0 / 240.0

var pawn: Puck
## Seconds since the button went down.
var age := 0.0
## Where the figure hangs above the table: x and z of its head, y of its place.
var spot := Vector3.ZERO
## func(pixel: Vector2, height: float) -> Vector3: the point below the pointer
## (BoardControls.world_point()).
var _point: Callable
## From the point below the pointer to the figure: it never jumps when it is taken.
var _offset := Vector3.ZERO
var _rise := 0.0
var _climb := 0.0
var _foot := Vector3.ZERO
var _swing := Vector3.ZERO


func _init(figure: Puck, point: Callable, pixel: Vector2) -> void:
	pawn = figure
	_point = point
	_take(pixel)


## A figure that is still busy with an earlier action is picked up as soon as that is done.
func _take(pixel: Vector2) -> void:
	if pawn.claims > 0:
		return
	pawn.pick_up()
	_rise = pawn.position.y - pawn.place().y
	spot = Vector3(pawn.position.x, pawn.place().y, pawn.position.z)
	_foot = spot
	_offset = spot - _under(pixel)


func _under(pixel: Vector2) -> Vector3:
	return _point.call(pixel, spot.y + GRIP * pawn.scale.y)


func advance(delta: float, pixel: Vector2) -> void:
	age += delta
	if not pawn.held:
		_take(pixel)
		return
	var before := spot
	var under := _under(pixel)
	if under.is_finite():
		spot = under + _offset
		var out := Vector2(spot.x, spot.z).limit_length(REACH)
		spot = Vector3(out.x, pawn.place().y, out.y)
	var steps := clampi(ceili(minf(delta, 0.1) / STEP), 1, 30)
	for i in steps if delta > 0.0 else 0:
		_step(before.lerp(spot, float(i + 1) / steps), minf(delta, 0.1) / steps)
	pawn.hang(spot, _rise, _lean())


func _step(at: Vector3, dt: float) -> void:
	# The spring of the lift: its first swing goes `anheben_federn` too high.
	var over := clampf(studio_profile.anheben_federn, 0.01, 0.9)
	var damp := -log(over) / sqrt(PI * PI + log(over) * log(over))
	var pace: float = PI / (maxf(0.02, studio_profile.anheben_dauer) * sqrt(1.0 - damp * damp))
	_climb += ((studio_profile.anheben_hoehe - _rise) * pace * pace - 2.0 * damp * pace * _climb) * dt
	_rise = maxf(0.0, _rise + _climb * dt)
	# The foot is a weight on a thread below the head, slowed down by the still air. At the
	# largest lean the thread is taut: the foot is dragged along, and swings on from there.
	var beat: float = TAU * studio_profile.pendel_tempo
	var from := _foot
	_swing += ((at - _foot) * beat * beat - _swing * (2.0 * studio_profile.pendel_daempfung * beat)) * dt
	_foot += _swing * dt
	var pull := at - _foot
	var taut := Puck.HELD_AT * tan(deg_to_rad(studio_profile.pendel_neigung))
	if pull.length() > taut:
		_foot = at - pull.limit_length(taut)
		_swing = (_foot - from) / dt


## Direction in which the head is ahead of the foot; its length is the angle.
func _lean() -> Vector3:
	var pull := spot - _foot
	return pull.normalized() * atan(pull.length() / Puck.HELD_AT)
