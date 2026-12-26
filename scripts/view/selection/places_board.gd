class_name PlacesBoard
extends Control
## The places new matches are laid out from, on the board of the selection: a click takes one out of
## the game or brings it back. What a place does is told beside the team (`looked`).

signal looked(id: String)

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const Pool := preload("res://scripts/core/location_pool.gd")

var grid := FaceGrid.new()
var _selection: Node


## `selection`: the hero selection with the pool of places and their small pictures.
func setup(selection: Node, room: Vector2) -> void:
	name = "PlacesBoard"
	_selection = selection
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = room
	grid.name = "Grid"
	grid.with_signs = false
	grid.calm = 0.86
	grid.dimmed = 0.86
	# The drawing of a place, without its name and its rule.
	grid.part = Rect2(0.10, 0.27, 0.80, 0.447)
	grid.picture_of = func(id: String) -> Texture2D: return _selection._previews.texture("location", id)
	grid.missed = func(ids: Array) -> void: _selection._previews.hurry("location", ids)
	grid.off_of = func(id: String) -> bool: return _selection._excluded_locations.has(id)
	add_child(grid)
	grid.looked.connect(func(id: String) -> void:
		if not id.is_empty():
			looked.emit(id))
	grid.chosen.connect(_toggle)
	refresh("")


## `query`: only places whose name or set holds it.
func refresh(query: String) -> void:
	var needle := RosterCatalog.normalize(query.strip_edges())
	var db: ContentDB = _selection._db
	grid.show_ids(Pool.enabled_ids(db, []).filter(func(id: String) -> bool:
		var place: Dictionary = db.locations[id]
		return needle.is_empty() or RosterCatalog.normalize(str(place.get("name", id)) + " " + str(place.get("expansion", ""))).contains(needle)))
	grid.fit_board(size, 120.0 / 67.0, 190.0)


func _toggle(id: String) -> void:
	_selection._set_location_enabled(_selection._excluded_locations.has(id), id)
	grid.queue_redraw()


static func count(selection: Node) -> String:
	var all := Pool.enabled_ids(selection._db, []).size()
	return "%d VON %d" % [Pool.enabled_ids(selection._db, selection._excluded_locations).size(), all]
