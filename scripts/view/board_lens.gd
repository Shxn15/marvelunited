class_name BoardLens
extends RefCounted
## What an animation adds to the player's camera for a moment: a push towards a point on
## the table and a shake. The player's own focus, zoom and angle stay untouched below it,
## so clear() leads back to exactly the same view. BoardView applies it every frame.

static var studio_profile := preload("res://design/studio.tres")
const SHAKE_TIME := 0.34

## The point the camera leans towards and how much closer it gets there (0 to 0.8).
var point := Vector3.ZERO
var closer := 0.0
## 0: the player's view, 1: all the way at the point.
var push := 0.0
var _jolt := 0.0
var _clock := 0.0


## `strength` is roughly the first swing in table units.
func shake(strength: float) -> void:
	_jolt = maxf(_jolt, strength * studio_profile.wackeln_staerke)
	_clock = 0.0


func clear() -> void:
	push = 0.0
	_jolt = 0.0


func advance(delta: float) -> void:
	_clock += delta
	if _clock >= SHAKE_TIME:
		_jolt = 0.0


func focus(own: Vector3) -> Vector3:
	return own.lerp(point, push)


func distance(own: float) -> float:
	return own * (1.0 - closer * push)


## Shift of the picture, dying away: down first, like a table that was hit.
func shift() -> Vector2:
	if _jolt <= 0.0:
		return Vector2.ZERO
	var left := 1.0 - _clock / SHAKE_TIME
	return Vector2(0.55 * sin(_clock * 71.0), -cos(_clock * 58.0)) * (_jolt * left * left)
