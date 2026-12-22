extends RefCounted
## Physical die cuts. UV transforms in the three source photos' reference
## coordinates keep the print, including the narrow outer border, intact.
const BOARD := Vector2(1300,1070)
const CENTER := Vector2(656,513) / BOARD
const X_AXIS := Vector2(1151,-27) / BOARD
const Y_AXIS := Vector2(30,1153) / BOARD
const TARGETS := Vector2(1277,1200)
const BACKS := Vector2(1265,1200)
const TOKEN_X := Vector2(464,-10)
const TOKEN_Y := Vector2(10,467)
const TOKEN_ROUNDING := 0.225
const BOARD_ROUNDING := 0.044
const FACES := [Vector2(427,570), Vector2(832,329), Vector2(846,785)]
const REVERSE := [Vector2(394,321), Vector2(814,545), Vector2(404,783)]


static func dashboard(parent: Node3D, texture: Texture2D, width: float) -> MeshInstance3D:
	return _piece(parent, texture, width, 0.20, BOARD_ROUNDING, CENTER, X_AXIS, Y_AXIS, Color("#6a6865"))


static func token(parent: Node3D, number: int, back: bool) -> MeshInstance3D:
	var texture: Texture2D = load(SentinelProtocol.ART + ("backs.jpg" if back else "targets.jpg"))
	var reference := BACKS if back else TARGETS
	var center: Vector2 = REVERSE[number] if back else FACES[number]
	return _piece(parent, texture, 2.29, 0.115, TOKEN_ROUNDING, center / reference,
		TOKEN_X / reference, TOKEN_Y / reference, Color("#141621"))


static func _piece(parent: Node3D, texture: Texture2D, width: float, thickness: float,
		rounding: float, center: Vector2, axis_x: Vector2, axis_y: Vector2, edge: Color) -> MeshInstance3D:
	var outline := _outline(rounding)
	var top := SurfaceTool.new()
	var sides := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	var down := Vector3.DOWN * thickness
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i+1) % outline.size()]
		for p: Vector2 in [Vector2.ZERO, a, b]:
			top.set_normal(Vector3.UP)
			top.set_uv(center + axis_x * p.x + axis_y * p.y)
			top.add_vertex(Vector3(p.x, 0, p.y) * width)
		var l := Vector3(a.x, 0, a.y) * width
		var r := Vector3(b.x, 0, b.y) * width
		var normal := (r-l).cross(Vector3.UP).normalized()
		for p: Vector3 in [r,l,l+down,l+down,r+down,r]:
			sides.set_normal(normal)
			sides.add_vertex(p)
	var piece := MeshInstance3D.new()
	piece.mesh = sides.commit(top.commit())
	piece.set_surface_override_material(0, BoardMesh.ink(Color.WHITE, texture))
	piece.set_surface_override_material(1, BoardMesh.ink(edge))
	parent.add_child(piece)
	return piece


static func _outline(rounding: float) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for i in 6:
		var tip := Vector2.RIGHT.rotated(i * TAU / 6) * 0.5
		var start := tip.lerp(tip.rotated(-TAU/6), rounding)
		var end := tip.lerp(tip.rotated(TAU/6), rounding)
		for j in 9:
			var t := j / 8.0
			outline.append(start.lerp(tip, t).lerp(tip.lerp(end, t), t))
	return outline


static func flat_dashboard(texture: Texture2D) -> Polygon2D:
	return _flat(texture, 885, BOARD_ROUNDING, CENTER, X_AXIS, Y_AXIS)


static func flat_token(number: int, back := false) -> Polygon2D:
	var texture: Texture2D = load(SentinelProtocol.ART + ("backs.jpg" if back else "targets.jpg"))
	var reference := BACKS if back else TARGETS
	var center: Vector2 = REVERSE[number] if back else FACES[number]
	return _flat(texture, 182, TOKEN_ROUNDING, center / reference, TOKEN_X / reference, TOKEN_Y / reference)


static func _flat(texture: Texture2D, width: float, rounding: float, center: Vector2,
		axis_x: Vector2, axis_y: Vector2) -> Polygon2D:
	var flat := Polygon2D.new()
	var shape := PackedVector2Array()
	var coords := PackedVector2Array()
	for p in _outline(rounding):
		shape.append(p*width)
		coords.append((center + axis_x*p.x + axis_y*p.y) * texture.get_size())
	flat.texture = texture
	flat.polygon = shape
	flat.uv = coords
	flat.antialiased = true
	return flat
