class_name SymbolShape
extends RefCounted
## The game piece of an action symbol: cardboard in the outline of the fields printed on the
## threat cards, as thick as the tokens of the civilians and thugs. The outlines are the mean
## of all scans, traced along their white rim.

## Size on the table of the square picture of a symbol, of the crisis triangle and of the
## life counter of a henchman.
const SIDE := Vector2(1.179, 1.148)
const CRISIS_SIDE := Vector2(1.018, 1.013)
const LIFE_SIDE := Vector2(0.87, 0.87)
const CRISIS := "crisis"
const LIFE := "life"
const EDGE := Color("#191626")
const PAPER := Color("#f3f5f9")
## Corner points from the middle of the picture, in hundredths of it, clockwise.
const OUTLINES := {
	Sym.MOVE: [Vector2(-57.3, 41.5), Vector2(-56.5, 36), Vector2(-35.5, -36.5), Vector2(-33.5, -39), Vector2(46.5, -39),
		Vector2(48.2, -36), Vector2(42.2, -13.5), Vector2(63.5, 5), Vector2(64.7, 11), Vector2(62.5, 14.7), Vector2(43.5, 22.3),
		Vector2(30.5, 27), Vector2(26.6, 40.8), Vector2(24.8, 42.9), Vector2(-55.5, 42.9)],
	Sym.HEROIC: [Vector2(-56.7, 41.5), Vector2(-55.7, 36), Vector2(-35.5, -36.5), Vector2(-33.5, -39), Vector2(47.5, -39),
		Vector2(49, -36.5), Vector2(46.5, -25), Vector2(60.5, -25.5), Vector2(62.3, -23), Vector2(61.5, -20), Vector2(43.2, 7),
		Vector2(55, 40.5), Vector2(54, 43.4), Vector2(49.5, 43.4), Vector2(28.5, 37), Vector2(27.5, 41), Vector2(25.5, 43.1),
		Vector2(-54.7, 43.1)],
	Sym.ATTACK: [Vector2(-57.4, 42.5), Vector2(-56.5, 36), Vector2(-36.5, -37), Vector2(-34.5, -40.3), Vector2(11.5, -41.2),
		Vector2(27.7, -55.4), Vector2(32.4, -57), Vector2(34.5, -55.1), Vector2(34.9, -41.5), Vector2(45.7, -41.2),
		Vector2(48.2, -39), Vector2(45.7, -27.3), Vector2(59, -27.7), Vector2(60.5, -25.5), Vector2(60, -22), Vector2(46.4, -2.6),
		Vector2(46.8, -0.7), Vector2(59, 11), Vector2(59.4, 14), Vector2(56.5, 16.1), Vector2(41, 22), Vector2(38.9, 24),
		Vector2(38.8, 37.5), Vector2(35.5, 42.5), Vector2(31.7, 44.2), Vector2(-55.4, 44.2)],
	Sym.WILD: [Vector2(-55.8, 35), Vector2(-57.2, 30), Vector2(-57, 24), Vector2(-39.6, -36.3), Vector2(-34, -42.7),
		Vector2(-29.5, -44.2), Vector2(36.7, -44), Vector2(42.4, -41), Vector2(45.3, -37), Vector2(46.4, -28.5), Vector2(53.2, -25.8),
		Vector2(56.8, -21), Vector2(57.9, -13), Vector2(46.8, 24.7), Vector2(42, 29.5), Vector2(37, 32.2), Vector2(28.8, 33.4),
		Vector2(27, 37), Vector2(22.7, 40.4), Vector2(8.6, 41.8), Vector2(0.7, 45.3), Vector2(-28.8, 45.3), Vector2(-36.3, 41.4),
		Vector2(-44.6, 41.6), Vector2(-50.5, 39.8)],
	CRISIS: [Vector2(-50.4, 47), Vector2(-54.6, 40), Vector2(-54.6, 27), Vector2(-16.2, -40.4), Vector2(-11.2, -46), Vector2(-5, -48.8),
		Vector2(0, -49.4), Vector2(5, -48.8), Vector2(11, -46), Vector2(16, -40.4), Vector2(54.4, 27), Vector2(54.4, 40), Vector2(50.2, 47),
		Vector2(42.4, 51.2), Vector2(-42.6, 51.2)],
	LIFE: [Vector2(-47, -26.5), Vector2(-28.8, -47), Vector2(48, -47), Vector2(48, 24.6), Vector2(25.7, 48), Vector2(-47, 48)],
}

static var _meshes := {}


static func side(symbol: String) -> Vector2:
	return CRISIS_SIDE if symbol == CRISIS else LIFE_SIDE if symbol == LIFE else SIDE


## The outline in table units, x to the right and y towards the player.
static func outline(symbol: String) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point: Vector2 in OUTLINES[symbol]:
		points.append(point * 0.01 * side(symbol))
	return points


## Half the size of the box around the outline, for the plane of a shadow or a glow.
static func reach(symbol: String) -> Vector2:
	var most := Vector2.ZERO
	for point in outline(symbol):
		most = most.max(point.abs())
	return most


## Print on top, cardboard around it; its bottom lies at the height 0.
static func piece(symbol: String, height: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _mesh(symbol, height)
	var print_side := ShaderMaterial.new()
	print_side.shader = preload("res://scripts/view/threats/symbol_print.gdshader")
	print_side.set_shader_parameter("art", ActionArt.ICONS[symbol])
	print_side.set_shader_parameter("paper", PAPER)
	node.set_surface_override_material(0, print_side)
	return node


## The soft shadow at its foot.
static func shadow(parent: Node3D, symbol: String, at: Vector3, falloff: float, opacity: float) -> MeshInstance3D:
	return _cut(BoardMesh.contact(parent, reach(symbol) * 2.0, at, 0.0, falloff, opacity), symbol)


## A glow along its edge.
static func glow(parent: Node3D, symbol: String, at: Vector3, thickness: float, radius: float) -> MeshInstance3D:
	return _cut(BoardMesh.glow(parent, reach(symbol) * 2.0, at, 0.0, thickness, radius), symbol)


static func _cut(plane: MeshInstance3D, symbol: String) -> MeshInstance3D:
	var points := outline(symbol)
	plane.material_override.set_shader_parameter("outline", points)
	plane.material_override.set_shader_parameter("corners", points.size())
	return plane


static func _mesh(symbol: String, height: float) -> ArrayMesh:
	var key := "%s %f" % [symbol, height]
	if _meshes.has(key):
		return _meshes[key]
	var points := outline(symbol)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	var corners := Geometry2D.triangulate_polygon(points)
	for i in range(0, corners.size(), 3):
		var face := [points[corners[i]], points[corners[i + 1]], points[corners[i + 2]]]
		# Seen from above the front of a face runs clockwise.
		if (face[1] - face[0]).cross(face[2] - face[0]) < 0.0:
			face.reverse()
		for point: Vector2 in face:
			surface.set_uv(point / side(symbol) + Vector2.ONE * 0.5)
			surface.add_vertex(Vector3(point.x, height, point.y))
	var mesh := surface.commit()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		var a := Vector3(points[i].x, height, points[i].y)
		var next := points[(i + 1) % points.size()]
		var b := Vector3(next.x, height, next.y)
		surface.set_normal((b - a).cross(Vector3.UP).normalized())
		var down := Vector3.DOWN * height
		for corner: Vector3 in [b, a, a + down, a + down, b + down, b]:
			surface.add_vertex(corner)
	surface.commit(mesh)
	mesh.surface_set_material(1, BoardMesh.cardboard(EDGE))
	_meshes[key] = mesh
	return mesh
