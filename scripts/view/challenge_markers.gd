extends RefCounted
## Markers travel with their tile or pawn, even after the ring changes.
const DIR := "res://assets/textures/tokens/"


static func _marker(on: Node3D, key: String, at: Vector3, size: float, art: String, amount := "") -> void:
	var mesh := on.get_node_or_null(key) as MeshInstance3D
	if art.is_empty():
		if mesh:
			mesh.hide()
		return
	if mesh == null:
		mesh = BoardMesh.decal(on, Vector2.ONE * size, at, load(DIR + art + ".svg"))
		mesh.name = key
		var text := BoardMesh.label(mesh, "", Vector3(size*0.52,0.04,0.11), 0.34, 0.73, Color.WHITE)
		text.outline_size = 18
		text.outline_modulate = TableStyle.INK
	if mesh.get_meta("art", "") != art:
		mesh.material_override.albedo_texture = load(DIR + art + ".svg")
		mesh.set_meta("art", art)
	mesh.visible = true
	mesh.get_child(0).text = amount


static func sync(g: GameController, tiles: Array, pawns: Array) -> void:
	var rules := g.challenges
	if not rules.secret and not rules.endangered:
		return
	for i in tiles.size():
		var loc: LocationState = g.locations[i]
		var count := int(rules.press.get(loc, 0))
		var owner: HeroState = rules.links.get(loc)
		_marker(tiles[i], "Risk", Vector3(-2.62,0.13,0.79), 0.88, "risk%d" % (owner.index + 1) if owner else "")
		_marker(tiles[i], "Reporter", Vector3(2.48,0.14,0.79), 0.88, "journalist" if count else "", "×%d" % count if count > 1 else "")
	for h: HeroState in g.heroes:
		var count := int(rules.exposure.get(h, 0))
		_marker(pawns[h.index], "Risk", Vector3(0.54,0.23,0.38), 0.64, "risk%d" % (h.index + 1) if h in rules.links.values() else "")
		_marker(pawns[h.index], "Photo", Vector3(-0.25,0.27,0.79), 0.55, "exposure" if count else "", "%d/3" % count)
