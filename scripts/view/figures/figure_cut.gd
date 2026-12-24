class_name FigureCut
extends RefCounted
## The shapes of a figure that is cut out of its portrait, in the plane of the frame
## (HoloStand): flat sheets with the picture on them, and the thick cardboard edge between the
## front and the back. The edges are measured (data/figure_edges.json, made by
## tools/make_figure_masks.py, thousandths of the picture).

const EDGES := "res://data/figure_edges.json"
## The picture: half its width, its lower edge and its usual shape.
const HALF := 0.70
const LOW := 0.05
const ASPECT := 0.7045
const HEIGHT := HALF * 2.0 / ASPECT
## The dark rim around the figure, and where the frame ends it: as in stand_figure.gdshader.
const RIM := 0.0224
const CORNER := Vector2(0.44, 0.33)
const SHOULDER := 1.50
const TOP := LOW + HEIGHT - 0.005
const ROUND := 0.24

static var _measured := {}


## A flat piece in the plane of the frame, with the picture where it belongs.
static func sheet(outline: PackedVector2Array, crop: Rect2) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in Geometry2D.triangulate_polygon(outline):
		var p := outline[n]
		tool.set_normal(Vector3.BACK)
		tool.set_uv(crop.position + Vector2(p.x / (HALF * 2.0) + 0.5, 1.0 - (p.y - LOW) / HEIGHT) * crop.size)
		tool.add_vertex(Vector3(p.x, p.y, 0.0))
	return tool.commit()


## The edge of the figure `id`, `depth` to the front and to the back; null if none is measured.
static func edge(id: String, crop: Rect2, depth: float) -> ArrayMesh:
	if _measured.is_empty():
		_measured = JSON.parse_string(FileAccess.get_file_as_string(EDGES))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walls := 0
	for line: Array in _measured.get(id.replace("/", "__"), []):
		var points := PackedVector2Array()
		for i in range(0, line.size(), 2):
			var on_picture := (Vector2(line[i], line[i + 1]) * 0.001 - crop.position) / crop.size
			points.append(Vector2((on_picture.x - 0.5) * HALF * 2.0, LOW + (1.0 - on_picture.y) * HEIGHT))
		for piece in Geometry2D.intersect_polygons(points, _limits()):
			var outside := -1.0 if Geometry2D.is_polygon_clockwise(piece) else 1.0
			for i in piece.size():
				var a := piece[i - 1]
				var b := piece[i]
				var normal := (b - a).orthogonal().normalized() * outside
				for corner: Vector3 in [Vector3(a.x, a.y, depth), Vector3(b.x, b.y, depth), Vector3(b.x, b.y, -depth),
						Vector3(a.x, a.y, depth), Vector3(b.x, b.y, -depth), Vector3(a.x, a.y, -depth)]:
					tool.set_normal(Vector3(normal.x, normal.y, 0.0))
					tool.add_vertex(corner)
				walls += 1
	return tool.commit() if walls > 0 else null


## Within the frame the figure ends at its sides and slanted corners, above it in a round shape.
static func _limits() -> PackedVector2Array:
	var side := PackedVector2Array([Vector2(lerpf(CORNER.x, HALF, LOW / CORNER.y), LOW), Vector2(HALF, CORNER.y), Vector2(HALF, SHOULDER)])
	for i in 9:
		side.append(Vector2(HALF, TOP) - Vector2.ONE * ROUND + Vector2.from_angle(PI * 0.5 * i / 8.0) * (ROUND + RIM))
	for i in range(side.size() - 1, -1, -1):
		side.append(side[i] * Vector2(-1, 1))
	return side
