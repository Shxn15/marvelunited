extends RefCounted
## Where something on the table is in the picture, for the frame around it: a place, or what stands
## and lies there, by the names of table_page.gd ("slot/2", "threat", "villain", "six/kraven" …).

const HEAD := Puck.MODEL_HEIGHT + 0.12


static func of(board: BoardView, at: int, on: String) -> Rect2:
	if at < 0 or at >= board.location_views.size():
		return Rect2()
	var tile: LocationView = board.location_views[at]
	var pawn := pawn_of(board, on)
	if pawn != null:
		return _pawn_box(board, pawn) if pawn.visible else Rect2()
	var half := Vector2(LocationView.SIZE.x, LocationView.SIZE.z) * 0.5
	var middle := tile.position
	var what := on.get_slice("/", 0)
	if what == "slot":
		var slot := int(on.get_slice("/", 1))
		if slot < 0 or slot >= tile._tokens.size():
			return Rect2()
		middle = tile.token_place(slot)
		half = Vector2.ONE * LocationView.TOKEN_SIDE * 0.5
	elif what in ["threat", "hidden"]:
		middle = tile.position + Vector3(0, 0.1, LocationView.THREAT_Z)
		half = LocationView.THREAT_SIZE * 0.5
	elif what == "crisis":
		middle = tile.crisis_place()
		half = Vector2(0.5, 0.62)
	return _flat(board, middle, half)


static func pawn_of(board: BoardView, on: String) -> Puck:
	var id := on.get_slice("/", 1)
	match on.get_slice("/", 0):
		"villain":
			return board.villain_puck
		"six":
			return board.six_pucks.get(id)
		"companion":
			return board.companion_pucks.get(id)
		"rider":
			return board.rider_pucks.get(id)
		"hero":
			return board.hero_pucks[int(id)]
	return null


## A piece that lies on the table.
static func _flat(board: BoardView, middle: Vector3, half: Vector2) -> Rect2:
	var points := [Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y), Vector3(half.x, 0, half.y), Vector3(-half.x, 0, half.y)]
	return _around(board, points.map(func(p: Vector3) -> Vector3: return middle + p))


## A figure with its foot, as wide as it is seen.
static func _pawn_box(board: BoardView, pawn: Puck) -> Rect2:
	var side := board.camera.global_basis.x * 0.78 * pawn.scale.x
	var foot := pawn.position + Vector3(0, 0.02, 0.35)
	return _around(board, [foot - side, foot + side, pawn.position + Vector3.UP * HEAD * pawn.scale.y])


static func _around(board: BoardView, points: Array) -> Rect2:
	var box := Rect2()
	for i in points.size():
		if board.camera.is_position_behind(points[i]):
			return Rect2()
		var at := board.camera.unproject_position(points[i])
		box = Rect2(at, Vector2.ZERO) if i == 0 else box.expand(at)
	return box
