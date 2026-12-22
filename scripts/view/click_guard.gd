class_name ClickGuard
extends RefCounted
## WIP "Aktionen ohne Wartezeit": no animation locks the input after a click any more, so the
## second click of a double click would hit the same enemy once more. A repeated click on the
## same target only counts after `doppelklick_sperre`; another target counts at once.

static var studio_profile := preload("res://design/studio.tres")
## Further apart, in pixels, two clicks are not one double click.
const NEAR := 9.0
var _target := ""
var _free_at := 0
var _spot := Vector2.INF
var _spot_free_at := 0


func repeats(target: String) -> bool:
	var now := Time.get_ticks_msec()
	if target == _target and now < _free_at:
		return true
	_target = target
	_free_at = now + int(studio_profile.doppelklick_sperre * 1000.0)
	return false


## The second click of a double click on the same spot of the table. The first one was an
## action and may have put something else below the pointer; the second one is not for that.
func doubles(at: Vector2) -> bool:
	return Time.get_ticks_msec() < _spot_free_at and at.distance_to(_spot) < NEAR


## The click at this spot was an action.
func acted(at: Vector2) -> void:
	_spot = at
	_spot_free_at = Time.get_ticks_msec() + int(studio_profile.doppelklick_sperre * 1000.0)
