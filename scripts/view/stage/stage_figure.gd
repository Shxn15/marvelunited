class_name StageFigure
extends RefCounted
## One place on the table of MenuStage: a projector foot, and over it a hero who is there, one who is
## only looked at (a blue projection), or nobody yet (a plus of light). `spot` says where, in parts
## of the picture: across, height of the figure, and how far down its foot stands.

enum Kind {NONE, FREE, LOOKED_AT, THERE}

const HERO := preload("res://scripts/view/stage/stage_hero.gdshader")
const GHOST := preload("res://scripts/view/stage/stage_ghost.gdshader")
const PLUS := preload("res://scripts/view/stage/stage_plus.gdshader")
const CONE := preload("res://scripts/view/stage/stage_cone.gdshader")
const RING := preload("res://scripts/view/online/lobby_ring.gdshader")
const BLUE := Color("#2f9bff")
const RED := Color("#ff4030")
const GOLD := Color("#ffb21e")
## Width of a portrait to its height, and how much wider than that the sheet is for its flying dots.
const ASPECT := 0.7045
const PAST := 0.12
## Width of the foot in its own units; it is as wide as the portrait.
const FOOT := 1.75
## Seconds: to another spot, the flash when a hero comes.
const WALK := 0.50
const FLASH := 0.45
static var studio_profile := preload("res://design/studio.tres")

var kind := Kind.NONE
var hero := ""
var spot := Vector3(0.5, 0.5, 0.75)
var _from := spot
var _to := spot
var _way := 1.0
## 0: not on the table, 1: there.
var _size := 0.0
var _arrive := 1.0
var _flash := 0.0
var _light := 1.0
var _light_to := 1.0
var _marked := false
var _lamp := BLUE
var _base: HoloStand
var _ground := Node3D.new()
var _ring: MeshInstance3D
var _air: Array[MeshInstance3D] = []
var _hero: ShaderMaterial
var _ghost: ShaderMaterial
var _plus: ShaderMaterial


## `floor_of` takes what stands on the table, `eye` (the camera) what floats in the picture.
func _init(floor_of: Node3D, eye: Node3D) -> void:
	_base = HoloStand.projector(BLUE)
	_ground.add_child(_base)
	BoardMesh.contact(_ground, Vector2.ONE * FOOT, Vector3(0, 0.004, 0.02), 0.87, 0.30, 0.90)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 3.1
	_ring = MeshInstance3D.new()
	_ring.mesh = plane
	_ring.position.y = 0.02
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.material_override = GlassKit.paint(RING, {})
	_ground.add_child(_ring)
	floor_of.add_child(_ground)
	_hero = GlassKit.paint(HERO, {"past": PAST})
	_ghost = GlassKit.paint(GHOST, {})
	_plus = GlassKit.paint(PLUS, {})
	# Behind the figure, the figure, in front of it.
	for i in 3:
		var sheet := MeshInstance3D.new()
		sheet.mesh = QuadMesh.new()
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.add_child(sheet)
		_air.append(sheet)
	for i in [0, 2]:
		_air[i].material_override = GlassKit.paint(CONE, {"strength": 0.9 if i == 0 else 0.55})
		_air[i].material_override.render_priority = 4 + i * 2
	for paint: ShaderMaterial in [_hero, _ghost, _plus]:
		paint.render_priority = 6
	_tint()
	_show()


## Who is there. The same again changes nothing.
func show_hero(id: String, next: Kind, picture: Texture2D, outline: Texture2D) -> void:
	if id == hero and next == kind:
		return
	var taken := id == hero and kind == Kind.LOOKED_AT and next == Kind.THERE
	hero = id
	kind = next
	give_picture(picture)
	_hero.set_shader_parameter("mask", outline)
	_ghost.set_shader_parameter("mask", outline)
	_flash = 1.0 if next == Kind.THERE else 0.0
	_arrive = 0.55 if taken else 0.0
	_show()


## The full portrait replaces the small one.
func give_picture(picture: Texture2D) -> void:
	_hero.set_shader_parameter("art", picture)
	_ghost.set_shader_parameter("art", picture)


func stand(at: Vector3, at_once := false) -> void:
	if at.is_equal_approx(_to) and not at_once:
		return
	_from = at if at_once or _size <= 0.0 else spot
	_to = at
	_way = 1.0 if at_once else 0.0
	if at_once:
		spot = at


## `light`: how much of its light it keeps. `marked`: the golden ring of the place whose turn it is.
func look(light: float, marked: bool, lamp := BLUE) -> void:
	_light_to = light
	if marked != _marked or lamp != _lamp:
		_marked = marked
		_lamp = lamp
		_tint()


## The light from the side of the opponent; blue where there is none.
func side_light(tint: Color) -> void:
	_hero.set_shader_parameter("foe", _linear(tint))


static func _linear(tint: Color) -> Vector3:
	var light := tint.srgb_to_linear()
	return Vector3(light.r, light.g, light.b)


func _tint() -> void:
	for paint: ShaderMaterial in [_hero, _ghost, _plus, _air[0].material_override, _air[2].material_override]:
		paint.set_shader_parameter("lamp", _linear(_lamp))
	(_ring.material_override as ShaderMaterial).set_shader_parameter("tint", GOLD if _marked else _lamp)


func _show() -> void:
	_air[1].material_override = {Kind.FREE: _plus, Kind.LOOKED_AT: _ghost}.get(kind, _hero)
	_air[2].visible = kind == Kind.THERE and _size > 0.0
	for part: Node3D in [_ground, _air[0], _air[1]]:
		part.visible = _size > 0.0


## Whether anything still moves.
func busy() -> bool:
	return _way < 1.0 or _arrive < 1.0 or _flash > 0.0 or not is_equal_approx(_light, _light_to) or (kind != Kind.NONE and _size < 1.0)


func advance(delta: float, at_once := false) -> void:
	if at_once:
		delta = 10.0
	_way = minf(1.0, _way + delta / WALK)
	spot = _from.lerp(_to, smoothstep(0.0, 1.0, _way))
	_arrive = minf(1.0, _arrive + delta / studio_profile.buehne_held)
	_flash = maxf(0.0, _flash - delta / FLASH)
	_light = move_toward(_light, _light_to, delta * 3.0)
	var size := move_toward(_size, 0.0 if kind == Kind.NONE else 1.0, delta * 4.5)
	if (size > 0.0) != (_size > 0.0):
		_size = size
		_show()
	_size = size


## Puts everything where `stage` sees it at `spot`.
func settle(stage: MenuStage) -> void:
	if _size <= 0.0:
		return
	var grown := smoothstep(0.0, 1.0, _size)
	var place := stage.on_table(Vector2(spot.x, spot.z))
	var away := stage.depth(place)
	var tall := spot.y * grown * stage.span(away)
	_ground.position = place
	_ground.scale = Vector3.ONE * maxf(0.01, tall * ASPECT / FOOT)
	var power := _light * (1.0 - 0.35 * (1.0 - grown))
	_base.shine(_lamp, 1.6 * power)
	(_ring.material_override as ShaderMaterial).set_shader_parameter("strength", 2.0 if _marked else 1.3 * power)
	_hero.set_shader_parameter("bright", _light)
	_hero.set_shader_parameter("flash", _flash * _flash)
	for paint: ShaderMaterial in [_hero, _ghost]:
		paint.set_shader_parameter("arrive", _arrive)
	var high := spot.y * grown
	var wide := high * ASPECT / MenuStage.SHAPE
	var lift := 0.005 * high
	stage.lay(_air[0], Rect2(spot.x - wide * 0.62, spot.z - high * 0.62 + lift * 0.4, wide * 1.24, high * 0.62), away + 0.3)
	match kind:
		Kind.FREE:
			var plus := high * 0.44
			stage.lay(_air[1], Rect2(spot.x - plus * 0.5 / MenuStage.SHAPE, spot.z - high * 0.62, plus / MenuStage.SHAPE, plus), away)
		Kind.LOOKED_AT:
			stage.lay(_air[1], Rect2(spot.x - wide * 0.5, spot.z - high + lift, wide, high), away)
		_:
			stage.lay(_air[1], Rect2(spot.x - wide * (0.5 + PAST), spot.z - high + lift, wide * (1.0 + 2.0 * PAST), high), away)
	stage.lay(_air[2], Rect2(spot.x - wide * 0.56, spot.z - high * 0.30 + lift * 0.5, wide * 1.12, high * 0.30), away - 0.3)


## The figure and its foot, in parts of the picture.
func frame() -> Rect2:
	var wide := spot.y * ASPECT / MenuStage.SHAPE
	return Rect2(spot.x - wide * 0.5, spot.z - spot.y, wide, spot.y * 1.06)
