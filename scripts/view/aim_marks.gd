class_name AimMarks
extends RefCounted
## WIP "Aktionsknöpfe mit Gefühl": what the button or target below the pointer in the
## ActionDock would hit lights up on the table: the figure itself, the marker, the free field
## of a threat, and for a move the locations in reach. Existing highlights only, for looks.

const GOLD := Color("#ffcf5b")
var _board: BoardView
var _figures: Array[Puck] = []


func _init(board: BoardView) -> void:
	_board = board


## Shows exactly these actions; an empty list brings the usual highlights back.
func show(actions: Array) -> void:
	_board.set_preview_actions(actions)
	var figures: Array[Puck] = []
	var game := _board.game
	var hero := game.active_hero()
	if hero != null:
		var tile: LocationView = _board.location_views[hero.location]
		for action: Dictionary in actions:
			for figure: Puck in _figures_of(action, hero.location):
				if is_instance_valid(figure) and figure not in figures:
					figures.append(figure)
			_mark(tile, game.locations[hero.location], action)
	for figure in _figures:
		if is_instance_valid(figure) and figure not in figures:
			figure.set_lit(false)
	for figure in figures:
		figure.set_lit(true)
	_figures = figures


func _figures_of(action: Dictionary, location: int) -> Array:
	match action.kind:
		"attack_villain", "heroic_hit": return [_board.villain_puck]
		"attack_companion": return [_board.companion_pucks.get(action.id)]
		"attack_rider": return _board.game.riders.at(location).map(func(rider: ThreatCard) -> Puck: return _board.rider_pucks.get(rider.id))
		"six_attack", "weak_spot": return [_board.six_pucks.get(action.id)]
	return []


func _mark(tile: LocationView, loc: LocationState, action: Dictionary) -> void:
	match action.kind:
		"attack_thug", "rescue":
			var civilian: bool = action.kind == "rescue"
			for i in mini(tile._glows.size(), loc.tokens.size()):
				if tile._glows[i].visible and (loc.tokens[i] == Sym.CIVILIAN) == civilian:
					tile._glows[i].material_override.set_shader_parameter("tint", GOLD)
		"threat":
			if tile.has_fields():
				for i in tile._fields.size():
					if tile.symbol_on(i) == action.get("symbol"):
						tile.aim_at(i)
						break
