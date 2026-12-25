class_name CardSolid
extends RefCounted
## WIP: cards as solid pieces for small 3D pictures in the HUD (DeckPiles, ThreatGlass). A card
## stands upright in its own space: x to the right, y up, the print looks along +z.

const TOP := preload("res://scripts/view/glass/card_top.gdshader")
const EDGE := preload("res://scripts/view/glass/card_edge.gdshader")
const CORNER := 7
static var _meshes := {}


## `count` cards on each other; the print of the first one lies at z = 0, the others below it.
static func stack(dim: Vector2, radius: float, deep: float, count: int, print_values: Dictionary) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _mesh(dim, radius, deep * count)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_surface_override_material(0, GlassKit.paint(TOP, {"dim": dim, "radius": radius}))
	node.set_surface_override_material(1, GlassKit.paint(EDGE, {"deep": deep, "height": deep * count}))
	wear(node, print_values)
	return node


static func materials(node: MeshInstance3D) -> Array[Material]:
	return [node.get_surface_override_material(0), node.get_surface_override_material(1)]


## Another height or another print for the same stack.
static func change(node: MeshInstance3D, dim: Vector2, radius: float, deep: float, count: int, print_values: Dictionary) -> void:
	node.mesh = _mesh(dim, radius, deep * count)
	(node.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("dim", dim)
	(node.get_surface_override_material(1) as ShaderMaterial).set_shader_parameter("height", deep * count)
	wear(node, print_values)


static func wear(node: MeshInstance3D, print_values: Dictionary) -> void:
	var top := node.get_surface_override_material(0) as ShaderMaterial
	for key: String in print_values:
		var value: Variant = print_values[key]
		top.set_shader_parameter(key, Vector3(value.r, value.g, value.b) if value is Color else value)


static func outline(dim: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var inner := dim * 0.5 - Vector2.ONE * radius
	for corner in 4:
		var middle: Vector2 = [inner, Vector2(-inner.x, inner.y), -inner, Vector2(inner.x, -inner.y)][corner]
		for i in CORNER + 1:
			points.append(middle + Vector2.from_angle((corner + float(i) / CORNER) * PI * 0.5) * radius)
	return points


static func _mesh(dim: Vector2, radius: float, deep: float) -> ArrayMesh:
	var key := "%v %f %f" % [dim, radius, deep]
	if _meshes.has(key):
		return _meshes[key]
	var points := outline(dim, radius)
	var front := SurfaceTool.new()
	front.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := SurfaceTool.new()
	side.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		for p: Vector2 in [Vector2.ZERO, b, a]:
			front.set_normal(Vector3.BACK)
			front.set_uv(Vector2(p.x / dim.x + 0.5, 0.5 - p.y / dim.y))
			front.add_vertex(Vector3(p.x, p.y, 0.0))
		var way := (b - a).normalized()
		side.set_normal(Vector3(way.y, -way.x, 0.0))
		for v: Vector3 in [Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), Vector3(b.x, b.y, -deep), Vector3(a.x, a.y, 0), Vector3(b.x, b.y, -deep), Vector3(a.x, a.y, -deep)]:
			side.add_vertex(v)
	var mesh := front.commit()
	side.commit(mesh)
	_meshes[key] = mesh
	return mesh
