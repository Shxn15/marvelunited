class_name ClickGuard
extends RefCounted
## WIP "Aktionen ohne Wartezeit": no animation locks the input after a click any more, so the
## second click of a double click would hit the same enemy once more. A repeated click on the
## same target only counts after `doppelklick_sperre`; another target counts at once.

static var studio_profile := preload("res://design/studio.tres")
var _target := ""
var _free_at := 0


func repeats(target: String) -> bool:
	var now := Time.get_ticks_msec()
	if target == _target and now < _free_at:
		return true
	_target = target
	_free_at = now + int(studio_profile.doppelklick_sperre * 1000.0)
	return false
