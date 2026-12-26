class_name WallPicture
extends RefCounted
## One picture on the wall of the gallery (PictureWall) and its image in the table. It glides to
## another place, comes forward when it is looked at and fades in and out.

const SHADER := preload("res://scripts/view/gallery/wall_picture.gdshader")
const MIRROR := preload("res://scripts/view/gallery/wall_mirror.gdshader")
const PAD := 22.0
const GLIDE := 0.45
## Parts of a bent picture.
const PARTS := 24

## What it stands for: an actor, or the number of a card.
var id: Variant
## Turn on the wall, and pixels below its middle.
var at := Vector2.ZERO
var dim := Vector2(93, 122)
## Wide pictures follow the curve of the wall and do not glide.
var bent := false
## Pictures that can be clicked.
var open := true
## Which part of its art is shown: all of its width times `zoom`, from above; 0: the whole art.
var zoom := 0.0
## How much larger it is while it is looked at.
var growth := 0.13
## Fades out, and comes back when this is taken away.
var leaving := false
## Its art is not there yet.
var empty := true
var light := 0.0
var lit := 0.0
var fade := 0.0
var wait := 0.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _dim_from := Vector2.ONE
var _dim_to := Vector2.ONE
var _way := 1.0
var _wanted_lit := 0.0
var _front: MeshInstance3D
var _below: MeshInstance3D
var _paint := ShaderMaterial.new()
var _paint_below: ShaderMaterial
var _drawn := false
var _art: Texture2D


## `looks`: values of the shader (cut, rounded, bare ...).
func _init(p_id: Variant, place: Vector2, size: Vector2, looks: Dictionary, bend := false) -> void:
	id = p_id
	at = place
	dim = size
	_from = place
	_to = place
	_dim_from = size
	_dim_to = size
	bent = bend
	_paint.shader = SHADER
	for key: String in looks:
		_paint.set_shader_parameter(key, looks[key])


func hang(front: Node3D, below: Node3D) -> void:
	_front = MeshInstance3D.new()
	_front.mesh = _bend() if bent else QuadMesh.new()
	_front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_front.material_override = _paint
	_paint.render_priority = 1
	front.add_child(_front)
	if below == null:
		return
	_paint_below = _paint.duplicate()
	_paint_below.shader = MIRROR
	_paint_below.render_priority = 3
	_below = _front.duplicate()
	_below.material_override = _paint_below
	below.add_child(_below)


func take_down() -> void:
	_front.queue_free()
	if _below != null:
		_below.queue_free()


func _tell(key: String, value: Variant) -> void:
	_paint.set_shader_parameter(key, value)
	if _paint_below != null:
		_paint_below.set_shader_parameter(key, value)


func give(art: Texture2D) -> void:
	_art = art
	empty = false
	_tell("art", art)
	_cut()


## The upper middle of the art in the shape of the picture.
func _cut() -> void:
	if _art == null or zoom <= 0.0:
		return
	var own := _art.get_size().aspect()
	var shape := _dim_to.aspect()
	var size := Vector2(minf(1.0, shape / own), minf(1.0, own / shape)) * zoom
	_tell("part", Vector4(0.5 - size.x * 0.5, 0.0, size.x, size.y))


## To another place on the wall.
func glide(place: Vector2, size: Vector2) -> void:
	_from = at
	_to = place
	_dim_from = dim
	_dim_to = size
	_way = 0.0
	_cut()


func look_at_it(on: bool) -> void:
	_wanted_lit = 1.0 if on else 0.0


## `bright`: the light that falls on it now. False once it is gone.
func advance(delta: float, bright: float, at_once := false) -> bool:
	if wait > 0.0 and not at_once:
		wait -= delta
	var fades := fade != (0.0 if leaving else 1.0)
	if wait <= 0.0 or at_once:
		fade = move_toward(fade, 0.0 if leaving else 1.0, 10.0 if at_once else delta * (6.0 if leaving else 3.6))
	var moves := _way < 1.0 or lit != _wanted_lit or not _drawn
	_way = 1.0 if at_once else minf(1.0, _way + delta / GLIDE)
	lit = move_toward(lit, _wanted_lit, 10.0 if at_once else delta * 9.0)
	if moves:
		var t := smoothstep(0.0, 1.0, _way)
		at = _from.lerp(_to, t)
		dim = _dim_from.lerp(_dim_to, t) * (1.0 + growth * lit)
		_place()
		_tell("lit", lit)
		_paint.render_priority = 2 if lit > 0.0 else 1
	if fades or not _drawn:
		_tell("fade", fade)
	var shine := maxf(bright, lit)
	if not is_equal_approx(shine, light) or not _drawn:
		light = shine
		_tell("light", light)
	_drawn = true
	return fade > 0.0 or not leaving


func _place() -> void:
	_tell("dim", dim)
	if bent:
		return
	var where := PictureWall.stand(at)
	var size := (dim + Vector2.ONE * PAD * 2.0) * PictureWall.unit()
	where.basis = where.basis.scaled_local(Vector3(size.x, size.y, 1.0))
	_front.transform = where
	if _below != null:
		_below.transform = where


## Everything that is seen of it, on the canvas.
func outline() -> PackedVector2Array:
	var points := PackedVector2Array()
	if not bent:
		var where := PictureWall.stand(at)
		for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			points.append(PictureWall.on_canvas(where * Vector3(corner.x * dim.x * PictureWall.unit(), -corner.y * dim.y * PictureWall.unit(), 0.0)))
		return points
	var half := dim.x * 0.5 * PictureWall.unit() / PictureWall.ROUND
	for i in 9:
		points.append(PictureWall.seen(Vector2(at.x + lerpf(-half, half, i / 8.0), at.y - dim.y * 0.5)))
	for i in 9:
		points.append(PictureWall.seen(Vector2(at.x + lerpf(half, -half, i / 8.0), at.y + dim.y * 0.5)))
	return points


## The same as a rectangle.
func box() -> Rect2:
	var points := outline()
	var all := Rect2(points[0], Vector2.ZERO)
	for point in points:
		all = all.expand(point)
	return all


## A wide sheet that follows the curve.
func _bend() -> ArrayMesh:
	var half := (dim.x * 0.5 + PAD) * PictureWall.unit() / PictureWall.ROUND
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	var order := PackedInt32Array()
	for i in PARTS + 1:
		for j in 2:
			var y := at.y + (j - 0.5) * (dim.y + 2.0 * PAD)
			points.append(PictureWall.stand(Vector2(at.x + lerpf(-half, half, i / float(PARTS)), y)).origin)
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
	return mesh
