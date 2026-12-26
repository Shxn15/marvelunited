class_name MenuStage
extends TextureRect
## The stage behind the main menu, the selection and the gallery: the round holo table at night
## before the drawn city, heroes in the light of projectors (StageFigure) and the opponent as large
## as the sky. The screens over it only say what it shows; it goes from one look to the next by
## itself. One 3D picture of its own, as sharp as the window, drawn only while it can be seen.
##
## Places are parts of a 16:9 picture (0 to 1 from the upper left), which is the 1600 x 900 canvas
## of the screens. A wider or higher window shows more around it.

const HoloTable := preload("res://scripts/view/holo_table.gd")
const SKY := preload("res://scripts/view/stage/stage_sky.gdshader")
const GIANT := preload("res://scripts/view/stage/stage_giant.gdshader")
const MIST := preload("res://scripts/view/stage/stage_mist.gdshader")
const DIM := preload("res://scripts/view/stage/stage_dim.gdshader")
const WARM := preload("res://scripts/view/stage/stage_warm.gdshader")
const SPARKS := preload("res://scripts/view/stage/stage_sparks.gdshader")
const ROOFS := preload("res://scripts/view/stage/stage_roofs.gdshader")
const CITY := preload("res://assets/gui/selection/skyline.webp")
const HOUSES := preload("res://assets/gui/selection/skyline_houses.png")

const SHAPE := 16.0 / 9.0
const FIELD := 24.0
const PITCH := 7.5
const FAR := 33.0
const PLACES := 4
## middle: height of the middle of the picture over the table; city: so much lower the drawn city
## lies; roofs: where the dark below its houses begins; low: so much further down the mist reaches;
## face, room: where the face of the opponent is and how large it may be; light: how much of its light it
## keeps; red: how much of city and table is its; flood: red everywhere; dim: the night on the table;
## veil: the night over the city.
const LOOKS := {
	&"menu": {"middle": 5.0, "city": 0.0, "roofs": 0.795, "low": 0.0, "face": Vector2(0.842, 0.322), "room": Vector2(0.330, 0.590), "light": 1.0, "red": 1.0, "flood": 0.0, "dim": 0.52, "veil": 0.0},
	&"friends": {"middle": 5.0, "city": 0.0, "roofs": 0.795, "low": 0.0, "face": Vector2(0.842, 0.322), "room": Vector2(0.330, 0.590), "light": 0.0, "red": 0.0, "flood": 0.0, "dim": 0.52, "veil": 0.0},
	&"team": {"middle": 3.55, "city": -0.100, "roofs": 0.635, "low": 0.0, "face": Vector2(0.848, 0.245), "room": Vector2(0.310, 0.550), "light": 1.0, "red": 1.0, "flood": 0.0, "dim": 0.52, "veil": 0.0},
	&"looking": {"middle": 3.55, "city": -0.100, "roofs": 0.635, "low": 0.0, "face": Vector2(0.848, 0.245), "room": Vector2(0.310, 0.550), "light": 0.26, "red": 1.0, "flood": 0.0, "dim": 0.52, "veil": 0.0},
	&"opponent": {"middle": 3.55, "city": -0.100, "roofs": 0.635, "low": 0.0, "face": Vector2(0.846, 0.220), "room": Vector2(0.310, 0.550), "light": 0.62, "red": 1.0, "flood": 0.0, "dim": 0.52, "veil": 0.0},
	&"board": {"middle": -0.35, "city": -0.385, "roofs": 0.395, "low": 0.045, "face": Vector2(0.848, -0.035), "room": Vector2(0.310, 0.550), "light": 0.30, "red": 1.0, "flood": 0.0, "dim": 0.52, "veil": 0.0},
	&"gallery": {"middle": 6.6, "city": 0.0, "roofs": 0.795, "low": 0.0, "face": Vector2(0.848, 0.322), "room": Vector2(0.330, 0.590), "light": 0.0, "red": 0.0, "flood": 0.0, "dim": 0.86, "veil": 0.66},
	&"villains": {"middle": 6.6, "city": 0.0, "roofs": 0.795, "low": 0.0, "face": Vector2(0.848, 0.322), "room": Vector2(0.330, 0.590), "light": 0.0, "red": 1.0, "flood": 1.0, "dim": 0.86, "veil": 0.66},
}
## Seconds the opponent needs to go; how long all other ways take is in the shared profile.
const GO := 0.16
## From where the red comes over the table, and how far.
const RED_FROM := Vector3(10.5, 0.0, -15.0)
const RED_FAR := 14.5
const FLOOD_FAR := 34.0
const BLUE_SIDE := Color("#2f9bff")
const RED_SIDE := Color("#ff4444")

static var studio_profile := preload("res://design/studio.tres")

var figures: Array[StageFigure] = []
var pictures := StagePictures.new()
## Asked before every picture: whether something else fills the window.
var covered := Callable()
## Paths another part of the menu is loading (StagePictures.news()).
var busy_path := Callable()
var camera := Camera3D.new()
## What belongs to a screen of its own, as the wall of the gallery.
var world := Node3D.new()
var _view := SubViewport.new()
var _table: Node3D
var _parts := {}
var _look := {}
var _from := {}
var _to := {}
var _name := &""
var _way := 1.0
var _foe := ""
var _next_foe := ""
var _shown_foe := 0.0
var _aspect := StageFigure.ASPECT
var _gems := []


func _init() -> void:
	name = "Stage"
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_look = LOOKS[&"menu"].duplicate()
	_from = _look
	_to = _look


func _ready() -> void:
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	texture = _view.get_texture()
	camera.current = true
	camera.far = 400.0
	_view.add_child(camera)
	_view.add_child(world)
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("#02060f")
	var sky := WorldEnvironment.new()
	sky.environment = air
	_view.add_child(sky)
	_table = HoloTable.new()
	_table.environment = air
	_view.add_child(_table)
	_table.build(BoardView.RING_RADIUS)
	_table.layout(6, 0.0, BoardView.RING_RADIUS, 1.0)
	_table.round_only()
	for label: Label3D in _table.labels:
		label.hide()
	_table.surface.set_shader_parameter("bloom", minf(0.75, _table.surface.get_shader_parameter("bloom")))
	_table.surface.set_shader_parameter("gloss", minf(0.55, _table.surface.get_shader_parameter("gloss")))
	_build()
	for i in PLACES:
		figures.append(StageFigure.new(world, camera))
	_settle(0.0, true)


func _build() -> void:
	var night := PlaneMesh.new()
	night.size = Vector2.ONE * 32.0
	var dim := MeshInstance3D.new()
	dim.mesh = night
	dim.position.y = 0.01
	dim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dim.material_override = GlassKit.paint(DIM, {})
	dim.material_override.render_priority = -2
	_view.add_child(dim)
	_parts.dim = dim
	var warm := dim.duplicate() as MeshInstance3D
	warm.position.y = 0.012
	warm.material_override = GlassKit.paint(WARM, {})
	warm.material_override.render_priority = -1
	_view.add_child(warm)
	_parts.warm = warm
	_parts.roofs = sheet(GlassKit.paint(ROOFS, {}), -9)
	_parts.sky = sheet(GlassKit.paint(SKY, {"art": CITY, "mask": HOUSES}), -20)
	_parts.houses = sheet(GlassKit.paint(SKY, {"art": CITY, "mask": HOUSES, "houses": 1.0}), -10)
	_parts.giant = sheet(GlassKit.paint(GIANT, {}), -15)
	_parts.mist0 = sheet(GlassKit.paint(MIST, {"thick": 0.80, "seed": 3.0, "top": 0.72}), -12)
	_parts.mist1 = sheet(GlassKit.paint(MIST, {"thick": 0.85, "seed": 8.0, "top": 0.66, "size_in": Vector2(7.0, 2.0)}), -8)
	# It creeps over the rim of the table.
	_parts.mist2 = sheet(GlassKit.paint(MIST, {"thick": 0.72, "seed": 14.0, "top": 0.70, "foot": 0.45, "size_in": Vector2(6.0, 1.3), "tint": Vector3(0.16, 0.003, 0.010), "glow": Vector3(0.75, 0.02, 0.035)}), 2)
	var veil := StandardMaterial3D.new()
	veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_parts.veil = sheet(veil, -5)
	_parts.embers = sheet(GlassKit.paint(SPARKS, {"tint": Vector3(1.0, 0.075, 0.022), "grid": Vector2(13.0, 11.0)}), 3)
	_parts.lights = sheet(GlassKit.paint(SPARKS, {"tint": Vector3(0.10, 0.60, 1.0), "grid": Vector2(9.0, 8.0), "share": 0.5, "speed": 0.08}), 3)


## A sheet that always faces the camera; lay() says which part of the picture it covers.
func sheet(material: Material, order := 0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = QuadMesh.new()
	node.material_override = material
	material.render_priority = order
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(node)
	return node


## Height of a 16:9 picture so far away, in the units of the room.
func span(away: float) -> float:
	return 2.0 * away * tan(deg_to_rad(FIELD * 0.5))


func lay(node: MeshInstance3D, part: Rect2, away: float) -> void:
	var high := span(away)
	var middle := part.get_center()
	node.position = Vector3((middle.x - 0.5) * high * SHAPE, (0.5 - middle.y) * high, -away)
	node.scale = Vector3(maxf(0.0001, part.size.x * high * SHAPE), maxf(0.0001, part.size.y * high), 1.0)


## The point of the table that is seen there.
func on_table(at: Vector2) -> Vector3:
	var half := tan(deg_to_rad(FIELD * 0.5))
	var way := camera.basis * Vector3((at.x - 0.5) * 2.0 * half * SHAPE, (0.5 - at.y) * 2.0 * half, -1.0)
	return camera.position + way * (-camera.position.y / minf(way.y, -0.001))


func depth(point: Vector3) -> float:
	return (point - camera.position).dot(-camera.basis.z)


# ---------------------------------------------------------------- what it shows

## Goes over to one of LOOKS.
func take(next: StringName, at_once := false) -> void:
	if next == _name and not at_once:
		return
	_name = next
	_from = _look.duplicate()
	_to = LOOKS[next]
	_way = 1.0 if at_once else 0.0
	if at_once:
		_look = _to.duplicate()
	for figure in figures:
		figure.side_light(RED_SIDE if _to.red > 0.0 else BLUE_SIDE)


func look_name() -> StringName:
	return _name


## Who stands on a place: `kind` is one of StageFigure.Kind.
func show_figure(index: int, id: String, kind: StageFigure.Kind) -> void:
	var figure := figures[index]
	if figure.hero == id and figure.kind == kind:
		return
	var somebody := kind in [StageFigure.Kind.THERE, StageFigure.Kind.LOOKED_AT]
	figure.show_hero(id, kind, pictures.of(id) if somebody else null, StagePictures.outline(id) if somebody else null)


## The opponent in the sky, "" for none. `stones`: [across, down, radius, colour] on its picture,
## which keep their own light.
func show_foe(id: String, stones := []) -> void:
	_gems = stones
	if id == _next_foe:
		_set_gems()
		return
	_next_foe = id


func _dress_foe() -> void:
	_foe = _next_foe
	_parts.giant.visible = not _foe.is_empty()
	if _foe.is_empty():
		return
	var paint: ShaderMaterial = _parts.giant.material_override
	paint.set_shader_parameter("mask", StagePictures.outline(_foe))
	paint.set_shader_parameter("eyes", VillainFaces.glow(_foe))
	_give_giant(pictures.of(_foe))
	_set_gems()


func _give_giant(picture: Texture2D) -> void:
	if picture == null:
		return
	_aspect = picture.get_size().aspect()
	(_parts.giant.material_override as ShaderMaterial).set_shader_parameter("art", picture)


func _set_gems() -> void:
	var places: Array[Vector4] = []
	var tints: Array[Vector3] = []
	for i in 4:
		var stone: Array = _gems[i] if i < _gems.size() else [0.0, 0.0, 0.0, Color.BLACK]
		places.append(Vector4(stone[0], stone[1], stone[2], 0.0))
		tints.append(Vector3(stone[3].r, stone[3].g, stone[3].b))
	var paint: ShaderMaterial = _parts.giant.material_override
	paint.set_shader_parameter("gems", places)
	paint.set_shader_parameter("gem_tints", tints)
	paint.set_shader_parameter("side_fade", 0.03 if not _gems.is_empty() else 0.10)


## The whole portrait of the opponent, so that its face is where the look wants it.
func _giant_place() -> Rect2:
	var face := VillainFaces.box(_foe).duplicate()
	# Its stones have to be seen as well.
	for stone: Array in _gems:
		face[0] = minf(face[0], stone[0] - stone[2])
		face[1] = maxf(face[1], stone[0] + stone[2])
	var shape := _aspect / SHAPE
	var high: float = clampf(minf(_look.room.y / (face[3] - face[2]), _look.room.x / ((face[1] - face[0]) * shape)), 0.86, 1.30)
	var dim := Vector2(high * shape, high)
	return Rect2(_look.face - Vector2((face[0] + face[1]) * 0.5, (face[2] + face[3]) * 0.5) * dim, dim)


# ---------------------------------------------------------------- every picture

func _process(delta: float) -> void:
	var on: bool = is_visible_in_tree() and not (covered.is_valid() and covered.call())
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	for id in pictures.news(busy_path):
		_new_picture(id)
	if not on:
		return
	var pixels := Vector2i((size * get_viewport().get_screen_transform().get_scale()).ceil()).max(Vector2i(16, 16))
	if _view.size != pixels:
		_view.size = pixels
	_view.scaling_3d_scale = get_window().scaling_3d_scale
	_settle(minf(delta, 0.1), false)


func _new_picture(id: String) -> void:
	for figure in figures:
		if figure.hero == id:
			figure.give_picture(pictures.of(id))
	if _foe == id:
		_give_giant(pictures.of(id))


## Everything is where it goes, without the way there.
func finish() -> void:
	_way = 1.0
	if _foe != _next_foe:
		_dress_foe()
	_shown_foe = 1.0
	_settle(0.0, true)


func moving() -> bool:
	return _way < 1.0 or figures.any(func(figure: StageFigure) -> bool: return figure.busy())


func _settle(delta: float, at_once: bool) -> void:
	_way = minf(1.0, _way + delta / studio_profile.buehne_schwenk)
	var t := smoothstep(0.0, 1.0, _way)
	for key: String in _to:
		_look[key] = lerp(_from[key], _to[key], t)
	if _foe != _next_foe:
		_shown_foe = maxf(0.0, _shown_foe - delta / GO) if not _foe.is_empty() else 0.0
		if _shown_foe <= 0.0:
			_dress_foe()
	else:
		_shown_foe = minf(1.0, _shown_foe + delta / studio_profile.buehne_gegner)
	_aim()
	_paint()
	for figure in figures:
		figure.advance(delta, at_once)
		figure.settle(self)


## How the camera stands once it looks at this height over the table.
static func eye(height: float) -> Transform3D:
	var middle := Vector3(0.0, height, 4.0)
	var tilt := deg_to_rad(PITCH)
	return Transform3D(Basis.IDENTITY, middle + Vector3(0.0, sin(tilt), cos(tilt)) * FAR).looking_at(middle)


func _aim() -> void:
	camera.transform = eye(_look.middle)
	# The canvas is 900 high whatever the window is: a higher one shows more above and below.
	var higher := maxf(1.0, size.y / 900.0) if size.y > 0.0 else 1.0
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(FIELD * 0.5)) * higher))


func _paint() -> void:
	var red: float = _look.red
	var foe: Rect2 = _giant_place()
	var at: float = _look.face.x
	# A wide window gets a wider sky.
	var wide := maxf(1.0, size.x / maxf(1.0, size.y) / SHAPE) if size.y > 0.0 else 1.0
	var part := Rect2(-0.02, -0.235 + _look.city, 1.04, 1.04)
	part = Rect2(0.5 - 0.52 * wide, part.position.y - part.size.y * 0.5 * (wide - 1.0), part.size.x * wide, part.size.y * wide)
	for key: String in ["sky", "houses"]:
		var paint: ShaderMaterial = _parts[key].material_override
		paint.set_shader_parameter("red_at", Vector2((at - part.position.x) / part.size.x, (0.40 - part.position.y) / part.size.y))
		paint.set_shader_parameter("red", red)
		paint.set_shader_parameter("flood", _look.flood)
	lay(_parts.sky, part, 190.0)
	lay(_parts.houses, part, 150.0)
	lay(_parts.roofs, Rect2(0.5 - 0.55 * wide, _look.roofs - 0.03, 1.1 * wide, 1.2), 149.0)
	lay(_parts.giant, foe, 170.0)
	var giant: ShaderMaterial = _parts.giant.material_override
	giant.set_shader_parameter("strength", _look.light)
	giant.set_shader_parameter("arrive", _shown_foe)
	_parts.giant.visible = not _foe.is_empty() and _look.light > 0.01
	var city: float = _look.city
	var fog: float = red * (1.0 - _look.flood)
	lay(_parts.mist0, Rect2(at - 0.38, 0.40 + city, 0.76, 0.34 + _look.low), 160.0)
	lay(_parts.mist1, Rect2(at - 0.42, 0.47 + city, 0.84, 0.28 + _look.low), 140.0)
	lay(_parts.mist2, Rect2(at - 0.26, 0.565 + city, 0.60, 0.20), 40.0)
	for key: String in ["mist0", "mist1", "mist2"]:
		_parts[key].visible = fog > 0.01
		(_parts[key].material_override as ShaderMaterial).set_shader_parameter("strength", fog)
	lay(_parts.embers, Rect2(0.56, 0.05, 0.44, 0.72), 120.0)
	_parts.embers.visible = fog > 0.01
	(_parts.embers.material_override as ShaderMaterial).set_shader_parameter("strength", fog)
	lay(_parts.lights, Rect2(0.28, 0.20, 0.46, 0.62), 26.0)
	(_parts.dim.material_override as ShaderMaterial).set_shader_parameter("most", _look.dim)
	lay(_parts.veil, Rect2(0.5 - 0.55 * wide, -0.3, 1.1 * wide, 1.6), 120.0)
	_parts.veil.visible = _look.veil > 0.01
	(_parts.veil.material_override as StandardMaterial3D).albedo_color = Color(Color("#03121f").lerp(Color("#1f0309"), _look.flood), _look.veil)
	_parts.warm.visible = _look.flood > 0.01
	(_parts.warm.material_override as ShaderMaterial).set_shader_parameter("most", _look.flood)
	_table.divide(RED_FROM.lerp(Vector3.ZERO, _look.flood), maxf(RED_FAR * red, FLOOD_FAR * _look.flood))


func _exit_tree() -> void:
	var session := ReleaseSessionService.lookup(self)
	for path: String in pictures.leave():
		if session != null:
			session.retire_texture_request(path)
