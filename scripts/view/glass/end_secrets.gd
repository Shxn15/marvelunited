class_name EndSecrets
extends RefCounted
## WIP "Zugende als Überraschung": what a place does at the end of a turn stays unknown while its
## first threat covers it. Once uncovered it stays known for the rest of the match. This only
## concerns what is shown; the rules, bots and logs do not know about it.

static var _match := 0
## Place -> true once a threat covered it before anyone saw what it does.
static var _covered := {}
static var _known := {}
## Free at least once, whether anyone was told on the table or not.
static var _free := {}


## Called with every refresh of the HUD.
static func look(game: GameController) -> void:
	if _match != game.get_instance_id():
		_match = game.get_instance_id()
		_covered.clear()
		_known.clear()
		_free.clear()
	for loc: LocationState in game.locations:
		if loc.has_active_threat() or loc.hidden_threat != null:
			if not _known.has(loc.id):
				_covered[loc.id] = true
		elif _covered.has(loc.id):
			_free[loc.id] = true
		else:
			_known[loc.id] = true


static func hides(loc: LocationState) -> bool:
	return WipSettings.enabled(WipSettings.END_SURPRISE) and _covered.has(loc.id) and not _known.has(loc.id) \
		and not _free.has(loc.id) and (loc.has_active_threat() or loc.hidden_threat != null)


## True exactly once: the threat has just left the place on the table.
static func uncover(loc: LocationState) -> bool:
	if not _covered.has(loc.id) or _known.has(loc.id):
		return false
	_known[loc.id] = true
	return WipSettings.enabled(WipSettings.END_SURPRISE)
