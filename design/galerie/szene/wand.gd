extends RefCounted
## A curved wall of pictures behind the holo table, in the space of the camera.
const DIR := "res://design/galerie/szene/"
## Distance of its middle, and the radius it is curved with.
const FAR := 60.0
const ROUND := 21.5
const PAD := 22.0
var stage: TextureRect
var _shader := Shader.new()
var _under := Shader.new()
var _half := 0.0
## Colours of the pictures in the dark and of their edges, if they are not blue.
var colours := {}


func _init(p_stage: TextureRect) -> void:
	stage = p_stage
	_shader.code = FileAccess.get_file_as_string(DIR + "bild.gdshader")
	# What the table mirrors lies below it.
	_under.code = _shader.code.replace("depth_draw_never", "depth_draw_never, depth_test_disabled")
	_half = tan(deg_to_rad(12.0))


## Units per pixel of a 1600 x 900 picture, in the middle of the wall.
func unit() -> float:
	return 2.0 * FAR * _half / 900.0


## Where a point of the wall is seen, in pixels. `y`: pixels below the middle, as in the middle.
func seen(turn: float, y: float) -> Vector2:
	var away := FAR - ROUND + ROUND * cos(turn)
	return Vector2(800.0 + ROUND * sin(turn) / (away * _half) * 450.0, 450.0 + (y * unit()) / (away * _half) * 450.0)


## The turn whose picture is seen at x.
func turn_at(x: float) -> float:
	var low := -1.6
	var high := 1.6
	for i in 40:
		var half := (low + high) * 0.5
		if seen(half, 0.0).x < x: low = half
		else: high = half
	return low


func hang(art: Texture2D, turn: float, y: float, dim: Vector2, more := {}, nearer := 0.0) -> void:
	var radius := ROUND - nearer
	var quad := QuadMesh.new()
	quad.size = (dim + Vector2.ONE * PAD * 2.0) * unit()
	var paint := ShaderMaterial.new()
	paint.shader = _shader
	paint.set_shader_parameter("art", art)
	paint.set_shader_parameter("dim", dim)
	for key: String in colours:
		paint.set_shader_parameter(key, colours[key])
	for key: String in more:
		paint.set_shader_parameter(key, more[key])
	paint.render_priority = 2 if more.get("lit", 0.0) > 0.0 else 1
	var where: Transform3D = stage.cam.transform * Transform3D(Basis(Vector3.UP, -turn), Vector3(radius * sin(turn), -y * unit(), -(FAR - ROUND + radius * cos(turn))))
	_put(quad, paint, where)
	var under := paint.duplicate() as ShaderMaterial
	under.shader = _under
	under.set_shader_parameter("mirror", 1.0)
	under.render_priority = 3
	if absf(seen(turn, y).x - 800.0) < 190.0:
		return
	var flip := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), Vector3.ZERO)
	_put(quad, under, flip * where)


## One wide picture that follows the curve, between two places seen at these x.
func span(art: Texture2D, left: float, right: float, y: float, high: float, more := {}) -> void:
	var from := turn_at(left)
	var to := turn_at(right)
	var dim := Vector2((to - from) * ROUND / unit(), high)
	var pad := PAD * unit() / ROUND
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	var order := PackedInt32Array()
	const PARTS := 32
	for i in PARTS + 1:
		var turn := lerpf(from - pad, to + pad, i / float(PARTS))
		for j in 2:
			points.append(Vector3(ROUND * sin(turn), (-y + (0.5 - j) * (high + 2.0 * PAD)) * unit(), -(FAR - ROUND + ROUND * cos(turn))))
			uv.append(Vector2(i / float(PARTS), j))
		if i < PARTS:
			order.append_array([i * 2, i * 2 + 2, i * 2 + 1, i * 2 + 1, i * 2 + 2, i * 2 + 3])
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_TEX_UV] = uv
	parts[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	var paint := ShaderMaterial.new()
	paint.shader = _shader
	paint.set_shader_parameter("art", art)
	paint.set_shader_parameter("dim", dim)
	for key: String in more:
		paint.set_shader_parameter(key, more[key])
	paint.render_priority = 1
	var where: Transform3D = stage.cam.transform
	_put(mesh, paint, where)
	if more.get("bare", 0.0) > 0.0:
		return
	var under := paint.duplicate() as ShaderMaterial
	under.shader = _under
	under.set_shader_parameter("mirror", 1.0)
	under.render_priority = 3
	_put(mesh, under, Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), Vector3.ZERO) * where)


## How wide a picture between these two places is, before the curve.
func width(left: float, right: float) -> float:
	return (turn_at(right) - turn_at(left)) * ROUND / unit()


func _put(mesh: Mesh, paint: Material, where: Transform3D) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.view.add_child(node)
	node.transform = where


## Upper middle of a portrait in this shape.
static func part_of(art: Texture2D, shape: float, zoom := 1.0) -> Vector4:
	var own := art.get_size().aspect()
	var size := Vector2(minf(1.0, shape / own), minf(1.0, own / shape)) * zoom
	return Vector4(0.5 - size.x * 0.5, 0.0, size.x, size.y)
