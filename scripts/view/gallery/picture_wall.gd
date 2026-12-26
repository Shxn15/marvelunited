class_name PictureWall
extends Node3D
## The wall of the gallery: pictures on a curve behind the holo table (MenuStage), and their images in
## its glass. They are dark until the light comes, which follows the pointer.
##
## A place on the wall is its turn around the middle of the curve and how many pixels of the 1600 x 900
## canvas it lies below the middle of the picture, as in the middle of the wall.

## Distance of its middle from the eye, and the radius it is curved with.
const FAR := 60.0
const ROUND := 21.5
## The night right behind whoever stands in the middle.
const NIGHT := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float most = 0.0;
void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	ALBEDO = vec3(0.0008, 0.0035, 0.0120);
	ALPHA = most * exp(-dot(d, d) * 2.6) * (1.0 - smoothstep(0.75, 1.0, length(d)));
}"

var pictures: Array[WallPicture] = []
## Where the light is on the canvas and how far it reaches; what it leaves in the dark and gives at most.
var spot := Vector2(800, 340)
var reach := 240.0
var dusk := 0.08
var noon := 0.98
## Where the light goes.
var aim := Vector2(800, 340)
var _dark: MeshInstance3D
var _deep := 0.0
var _gone := false
var _leaving: Array[WallPicture] = []
var _front := Node3D.new()
var _below := Node3D.new()
var _lit: WallPicture


func _init(stage: MenuStage) -> void:
	name = "PictureWall"
	# As the camera sees it once it has got there.
	var eye := MenuStage.eye(MenuStage.LOOKS[&"gallery"].middle)
	_front.transform = eye
	_below.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), Vector3.ZERO) * eye
	add_child(_front)
	add_child(_below)
	var night := Shader.new()
	night.code = NIGHT
	_dark = stage.sheet(GlassKit.paint(night, {}), 3)
	stage.lay(_dark, Rect2(0.27, 0.10, 0.46, 0.88), 36.0)
	stage.world.add_child(self)


# ---------------------------------------------------------------- where things are

static func _half() -> float:
	return tan(deg_to_rad(MenuStage.FIELD * 0.5))


## Units per pixel of the canvas, in the middle of the wall.
static func unit() -> float:
	return 2.0 * FAR * _half() / 900.0


## A place on the wall in the space of the eye, turned to its middle.
static func stand(at: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -at.x), Vector3(ROUND * sin(at.x), -at.y * unit(), -(FAR - ROUND + ROUND * cos(at.x))))


## Where a point in the space of the eye is seen on the canvas.
static func on_canvas(point: Vector3) -> Vector2:
	var k := 450.0 / (-point.z * _half())
	return Vector2(800.0 + point.x * k, 450.0 - point.y * k)


static func seen(at: Vector2) -> Vector2:
	return on_canvas(stand(at).origin)


## The turn whose place is seen at x.
static func turn_at(x: float) -> float:
	var low := -1.2
	var high := 1.2
	for i in 30:
		var middle := (low + high) * 0.5
		if seen(Vector2(middle, 0.0)).x < x:
			low = middle
		else:
			high = middle
	return low


## How wide a picture between two places seen at these x is.
static func width(left: float, right: float) -> float:
	return (turn_at(right) - turn_at(left)) * ROUND / unit()


# ---------------------------------------------------------------- what hangs there

## Another set of pictures. Those that hang already glide to their new places, the others go.
## Every entry: id, at, dim, and maybe art, zoom, bent, mute (cannot be clicked), growth, looks (values of
## the shader), mirrored (false: no image in the table).
func show_pictures(entries: Array) -> void:
	_lit = null
	var old := {}
	for picture in pictures:
		old[picture.id] = picture
	pictures.clear()
	for entry: Dictionary in entries:
		var picture: WallPicture = old.get(entry.id)
		if picture != null and not picture.bent:
			old.erase(entry.id)
			picture.look_at_it(false)
			picture.glide(entry.at, entry.dim)
		else:
			picture = _hang(entry)
		picture.zoom = entry.get("zoom", 0.0)
		if entry.get("art") != null:
			picture.give(entry.art)
		pictures.append(picture)
	for picture: WallPicture in old.values():
		picture.leaving = true
		picture.look_at_it(false)
		_leaving.append(picture)


func _hang(entry: Dictionary) -> WallPicture:
	var picture := WallPicture.new(entry.id, entry.at, entry.dim, entry.get("looks", {}), entry.get("bent", false))
	picture.open = not entry.get("mute", false)
	picture.growth = entry.get("growth", 0.13)
	picture.hang(_front, _below if entry.get("mirrored", true) else null)
	# From the middle outwards.
	picture.wait = absf(entry.at.x) * 0.16 + 0.04
	return picture


## One more beside those that hang there.
func add_picture(entry: Dictionary) -> void:
	var picture := _hang(entry)
	picture.give(entry.art)
	pictures.append(picture)


func picture_of(id: Variant) -> WallPicture:
	for picture in pictures:
		if typeof(picture.id) == typeof(id) and picture.id == id:
			return picture
	return null


## Which picture is there on the canvas; null for none.
func picture_at(point: Vector2) -> WallPicture:
	# The one that is looked at has come forward over the others.
	if _lit != null and Geometry2D.is_point_in_polygon(point, _lit.outline()):
		return _lit
	for picture in pictures:
		if not picture.leaving and Geometry2D.is_point_in_polygon(point, picture.outline()):
			return picture
	return null


func look_at_one(picture: WallPicture) -> void:
	if picture == _lit:
		return
	if _lit != null:
		_lit.look_at_it(false)
	_lit = picture
	if _lit != null:
		_lit.look_at_it(true)


## The next picture from `here` in this direction on the canvas; the same one where there is none.
func neighbour(here: WallPicture, way: Vector2) -> WallPicture:
	var from := seen(here.at)
	var best := here
	var least := INF
	for picture in pictures:
		var to := seen(picture.at) - from
		var along := to.dot(way)
		if picture == here or along < 12.0:
			continue
		var cost := along + absf(to.dot(way.orthogonal())) * 2.6
		if cost < least:
			least = cost
			best = picture
	return best


## The gallery is over: everything fades, then the wall is gone.
func leave() -> void:
	show_pictures([])
	_gone = true


func _process(delta: float) -> void:
	advance(minf(delta, 0.1))
	if _gone and _leaving.is_empty() and _deep <= 0.0:
		_dark.queue_free()
		queue_free()


func advance(delta: float, at_once := false) -> void:
	spot = aim if at_once else spot.lerp(aim, 1.0 - exp(-delta * 11.0))
	_deep = move_toward(_deep, 0.0 if _gone else 1.0, 10.0 if at_once else delta * 4.0)
	(_dark.material_override as ShaderMaterial).set_shader_parameter("most", 0.80 * _deep)
	for picture in pictures:
		picture.advance(delta, light_on(picture), at_once)
	for picture: WallPicture in _leaving.duplicate():
		if not picture.advance(delta, picture.light, at_once):
			picture.take_down()
			_leaving.erase(picture)


func light_on(picture: WallPicture) -> float:
	return dusk + (noon - dusk) * exp(-pow(seen(picture.at).distance_to(spot) / reach, 2.0)) if reach > 0.0 else noon
