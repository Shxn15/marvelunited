extends RefCounted
## Markers of a villain's own rules (VillainBehaviour.board_markers), e.g. Senator
## Kelly on a tile or the Hunted token on a pawn. Drawn like the challenge markers.
const Markers := preload("res://scripts/view/challenge_markers.gd")


static func sync(g: GameController, tiles: Array, pawns: Array) -> void:
	var on_tiles := {}
	var on_pawns := {}
	var amounts := {}
	for marker: Dictionary in g.villain.behaviour.board_markers(g):
		if marker.has("location"):
			on_tiles[int(marker.location)] = str(marker.art)
		elif marker.has("hero"):
			on_pawns[int(marker.hero)] = str(marker.art)
			amounts[int(marker.hero)] = str(marker.get("amount", ""))
	for i in tiles.size():
		if tiles[i].get_node_or_null("VillainMarker") != null or on_tiles.has(i):
			Markers._marker(tiles[i], "VillainMarker", Vector3(2.5,0.14,1.15), 1.2, on_tiles.get(i, ""))
	for i in pawns.size():
		if pawns[i].get_node_or_null("VillainMarker") != null or on_pawns.has(i):
			Markers._marker(pawns[i], "VillainMarker", Vector3(0.54,0.25,0.38), 0.64, on_pawns.get(i, ""), amounts.get(i, ""))
