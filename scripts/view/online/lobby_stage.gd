class_name LobbyStage
extends TextureRect
## The stage of the online lobby: the holo table of the match with four places in front and the
## opponent as a red projection behind them. A hero that somebody only looks at is a projection
## too, a blue one; taken, it stands there as the figure of the match. One 3D picture of its own,
## as sharp as the window, drawn only while it can be seen.

const HoloTable := preload("res://scripts/view/holo_table.gd")
const FOE := preload("res://scripts/view/online/lobby_foe.gdshader")
const BEAM := preload("res://scripts/view/online/lobby_beam.gdshader")
const GLOW := preload("res://scripts/view/online/lobby_glow.gdshader")
const SKY := preload("res://scripts/view/online/lobby_sky.gdshader")
const RING := preload("res://scripts/view/online/lobby_ring.gdshader")
const BAY := preload("res://scripts/view/online/lobby_bay.gdshader")
const HERO := preload("res://scripts/view/online/lobby_hero.gdshader")

## Before a lobby: one's own figure, large. In it: four places and the opponent. The same from
## farther away, with room for a list below.
enum Pose {ENTRANCE, ROOM, CHOICE}

const PLACES := 4
## Of the figure at the entrance.
const OWN := 4
const FIELD := 24.0
const PITCH := 12.5
## Distance of the camera and the height of the middle of the picture.
const VIEW := {Pose.ENTRANCE: Vector2(33.0, 2.3), Pose.ROOM: Vector2(33.0, 2.45), Pose.CHOICE: Vector2(39.0, -1.75)}
const SHAPE := 16.0 / 9.0
const STEP := 4.55
const ZOOM := 2.05
const OWN_ZOOM := 3.0
const FOE_AT := Vector3(0.0, -1.6, -4.5)
const FOE_HIGH := 9.3
## The same with a list below: smaller, so that the head stays in the picture.
const FOE_LOW := Vector2(-2.3, 0.72)
## How far the red reaches, and from where.
const RED_FROM := Vector3(0.0, 0.0, -8.0)
const RED := 8.5
const BLUE_LIGHT := Color("#36c4ff")
const GOLD_LIGHT := Color("#ffbe1e")
const GREEN_RING := Color("#4dffb0")
const GOLD_RING := Color("#ffb62e")
## Seconds: from one pose to the next, a projection building up, a figure rising.
const TURN := 0.55
const BUILD := 0.45
const RISE := 0.35

class Place extends RefCounted:
	var holder := Node3D.new()
	var stand: HoloStand
	var picture: ShaderMaterial
	var ring: MeshInstance3D
	var zoom := 1.0
	## What it shows, to tell whether that has changed, and the hero of it.
	var stamp := ""
	var hero := ""

var pose := Pose.ENTRANCE
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _table: Node3D
var _places: Array[Place] = []
var _foe := ""
var _foe_art: MeshInstance3D
var _foe_parts: Array[MeshInstance3D] = []
## 0 in one pose, 1 in the next (_shown); 0 without the opponent, 1 with it.
var _way := 1.0
var _from := VIEW[Pose.ENTRANCE]
var _red := 0.0
var _foe_tween: Tween


func _init() -> void:
	name = "Stage"
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	texture = _view.get_texture()
	_camera.current = true
	_view.add_child(_camera)
	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("#030914")
	world.environment = air
	_view.add_child(world)
	_table = HoloTable.new()
	_table.environment = air
	_view.add_child(_table)
	_table.build(BoardView.RING_RADIUS)
	_table.layout(6, 0.0, BoardView.RING_RADIUS, 1.0)
	for label: Label3D in _table.labels:
		label.hide()
	# Quieter than in a match: the figures are the bright part here.
	_table.surface.set_shader_parameter("bloom", minf(0.7, _table.surface.get_shader_parameter("bloom")))
	_table.surface.set_shader_parameter("gloss", minf(0.55, _table.surface.get_shader_parameter("gloss")))
	_sheet(SKY, Vector2(260, 86), Vector3(0, -2, -71)).material_override.render_priority = -10
	_foe_parts = [_sheet(GLOW, Vector2(64, 30), Vector3(0, -7, -7.5)), _sheet(BEAM, Vector2(8.2, 8.9), FOE_AT + Vector3(0, -0.05, 0.2))]
	_foe_art = _sheet(FOE, Vector2(1, 1), FOE_AT + Vector3(0, FOE_HIGH * 0.02, 0))
	_foe_parts.append(_foe_art)
	for i in PLACES + 1:
		_places.append(_make_place(i))
	_set_red(0.0)
	_look()


func _sheet(shader: Shader, dim: Vector2, at: Vector3) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = dim
	quad.center_offset = Vector3(0, dim.y * 0.5, 0)
	var sheet := MeshInstance3D.new()
	sheet.mesh = quad
	sheet.material_override = GlassKit.paint(shader, {})
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.position = at
	_view.add_child(sheet)
	return sheet


## The opponent floats a little; in the pose for a list it is lower and smaller.
func _place_foe() -> void:
	var low := smoothstep(0.0, 1.0, _way)
	low = low if pose == Pose.CHOICE else 1.0 - low if _from == VIEW[Pose.CHOICE] else 0.0
	_foe_art.scale = Vector3.ONE * lerpf(1.0, FOE_LOW.y, low)
	_foe_art.position.y = lerpf(FOE_AT.y, FOE_LOW.x, low) + FOE_HIGH * 0.02 + 0.10 * sin(Time.get_ticks_msec() * 0.0011)


## Four in a shallow arc, each turned a little to the middle; the one at the entrance beside them.
func _make_place(index: int) -> Place:
	var place := Place.new()
	var side := index - (PLACES - 1) * 0.5
	place.zoom = OWN_ZOOM if index == OWN else ZOOM
	place.holder.position = Vector3(-7.0, 0.0, 7.6) if index == OWN else Vector3(side * STEP, 0.0, 6.7 + (absf(side) - 0.5) * 0.7)
	place.holder.rotation.y = deg_to_rad(9.0 if index == OWN else -side * 4.5)
	place.holder.scale = Vector3.ONE * place.zoom
	_view.add_child(place.holder)
	BoardMesh.contact(place.holder, Vector2.ONE * 1.75, Vector3(0, 0.002, 0.01), 0.87, 0.30, 0.90)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.75
	place.ring = MeshInstance3D.new()
	place.ring.mesh = plane
	place.ring.position.y = 0.006
	place.ring.material_override = GlassKit.paint(RING, {})
	place.ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	place.ring.hide()
	place.holder.add_child(place.ring)
	place.holder.hide()
	return place


# ---------------------------------------------------------------- what it shows

## Place `index` (or OWN): the hero there, "" for a free place; `taken`, or only looked at. One's
## own place is golden, those who are ready stand in green light.
func show_place(index: int, hero: String, tint: Color, taken: bool, mine: bool) -> void:
	var place := _places[index]
	var stamp := "%s %s %s" % [hero, taken, mine]
	if stamp == place.stamp:
		return
	var news := not place.stamp.is_empty()
	var was := place.hero
	place.stamp = stamp
	place.hero = hero
	place.picture = null
	if place.stand != null:
		place.stand.queue_free()
	var portrait := TableStyle.portrait(hero) if not hero.is_empty() else null
	if taken and portrait != null:
		place.stand = HoloStand.make(hero, portrait, tint, false)
		place.holder.add_child(place.stand)
		place.stand.set_active(mine)
		if news:
			# The projection becomes solid, with the flash of a blow.
			place.stand.release(0.55 if was == hero else 0.0)
	else:
		var light := GOLD_LIGHT if mine else BLUE_LIGHT
		place.stand = HoloStand.empty(light, GlassKit.paint(BAY, {"tint": light, "plus": 1.0 if hero.is_empty() else 0.0}))
		place.holder.add_child(place.stand)
		if portrait != null:
			_project(place, hero, portrait)
	place.ring.visible = mine or taken
	(place.ring.material_override as ShaderMaterial).set_shader_parameter("tint", GOLD_RING if mine else GREEN_RING)
	if news and place.ring.visible:
		_flash(place.ring)


func _project(place: Place, hero: String, portrait: Texture2D) -> void:
	var outline := HoloStand.mask_path(hero)
	var cut := ResourceLoader.exists(outline)
	place.picture = GlassKit.paint(HERO, {"art": portrait, "cut": 1.0 if cut else 0.0, "arrive": 0.0})
	if cut:
		place.picture.set_shader_parameter("mask", load(outline))
	var quad := QuadMesh.new()
	quad.size = Vector2(FigureCut.HALF * 2.0, FigureCut.HEIGHT)
	quad.center_offset = Vector3(0, FigureCut.LOW + FigureCut.HEIGHT * 0.5, 0)
	var figure := MeshInstance3D.new()
	figure.name = "Projection"
	figure.mesh = quad
	figure.position.z = HoloStand.DEPTH
	figure.material_override = place.picture
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	place.stand.bezel().add_child(figure)
	var way := place.stand.create_tween()
	way.tween_method(_build_up.bind(place.picture), 0.0, 1.0, BUILD)


func _build_up(value: float, picture: ShaderMaterial) -> void:
	picture.set_shader_parameter("arrive", value)


func _flash(ring: MeshInstance3D) -> void:
	var light := ring.material_override as ShaderMaterial
	var way := ring.create_tween()
	way.tween_method(func(value: float) -> void: light.set_shader_parameter("strength", value), 3.2, 1.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## The opponent; another one takes the place of the first in a flicker.
func show_foe(id: String) -> void:
	if id == _foe:
		return
	var first := _foe.is_empty()
	_foe = id
	if _foe_tween != null:
		_foe_tween.kill()
	_foe_tween = create_tween()
	if not first:
		_foe_tween.tween_method(_arrive_foe, 1.0, 0.0, BUILD * 0.5)
	_foe_tween.tween_callback(_dress_foe)
	_foe_tween.tween_method(_arrive_foe, 0.0, 1.0, BUILD * 1.6)
	if first:
		_dress_foe()
		_arrive_foe(0.0)


func _dress_foe() -> void:
	var portrait := TableStyle.portrait(_foe)
	_foe_art.visible = portrait != null and _red > 0.0
	if portrait == null:
		return
	var outline := HoloStand.mask_path(_foe)
	var cut := ResourceLoader.exists(outline)
	var quad := _foe_art.mesh as QuadMesh
	quad.size = Vector2(FOE_HIGH * portrait.get_width() / portrait.get_height(), FOE_HIGH)
	quad.center_offset.y = FOE_HIGH * 0.5
	var light := _foe_art.material_override as ShaderMaterial
	light.set_shader_parameter("art", portrait)
	light.set_shader_parameter("cut", 1.0 if cut else 0.0)
	if cut:
		light.set_shader_parameter("mask", load(outline))


func _arrive_foe(value: float) -> void:
	(_foe_art.material_override as ShaderMaterial).set_shader_parameter("arrive", value)


## The light of the opponent, from nothing (0) to all of it (1).
func _set_red(value: float) -> void:
	_red = value
	_table.divide(RED_FROM, RED * value)
	for part in _foe_parts:
		part.visible = value > 0.0
	for i in _foe_parts.size():
		var full: float = [0.30, 0.55, 1.0][i]
		(_foe_parts[i].material_override as ShaderMaterial).set_shader_parameter("strength", full * value)


# ---------------------------------------------------------------- how it is seen

func take_pose(next: Pose, at_once := false) -> void:
	if next == pose and not at_once:
		return
	var in_room := next != Pose.ENTRANCE
	_from = _shown()
	pose = next
	_way = 1.0 if at_once else 0.0
	for i in _places.size():
		var place := _places[i]
		var on := in_room != (i == OWN)
		if on and not place.holder.visible and not at_once:
			var way := place.holder.create_tween()
			place.holder.scale = Vector3.ONE * 0.01
			way.tween_property(place.holder, "scale", Vector3.ONE * place.zoom, RISE).set_delay(0.06 * i if in_room else 0.0) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		place.holder.visible = on
	var red := 0.0 if not in_room else 0.72 if next == Pose.CHOICE else 1.0
	if at_once:
		_set_red(red)
	else:
		create_tween().tween_method(_set_red, _red, red, TURN)
	_look()


## Whether the camera is still on its way.
func moving() -> bool:
	return _way < 1.0


func _shown() -> Vector2:
	return _from.lerp(VIEW[pose], smoothstep(0.0, 1.0, _way))


func _look() -> void:
	var view := _shown()
	var middle := Vector3(0.0, view.y, 4.0)
	var tilt := deg_to_rad(PITCH)
	_camera.look_at_from_position(middle + Vector3(0.0, sin(tilt), cos(tilt)) * view.x, middle)
	# A narrower window shows the same width, a wider one more of it.
	var narrow := maxf(1.0, SHAPE / maxf(0.1, size.x / maxf(1.0, size.y)))
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(FIELD * 0.5)) * narrow))


## Where the front of the foot of a place is, in the units of this picture.
func foot(index: int) -> Vector2:
	var place := _places[index]
	return _on_picture(place.holder.position + Vector3(0.0, 0.0, 0.9 * place.zoom))


## The figure and its stand, to click on.
func frame(index: int) -> Rect2:
	var place := _places[index]
	var middle := _on_picture(place.holder.position + Vector3(0.0, 1.0 * place.zoom, 0.0))
	var half := absf(_on_picture(place.holder.position + Vector3(0.75 * place.zoom, 1.0 * place.zoom, 0.0)).x - middle.x)
	var low := _on_picture(place.holder.position + Vector3(0.0, 0.0, 0.7 * place.zoom)).y
	return Rect2(middle.x - half, 2.0 * middle.y - low, half * 2.0, 2.0 * (low - middle.y))


## By hand: the 3D picture gets its size only when it is drawn.
func _on_picture(point: Vector3) -> Vector2:
	var seen := _camera.transform.affine_inverse() * point
	var scale_to := size.y * 0.5 / (tan(deg_to_rad(_camera.fov * 0.5)) * -seen.z)
	return size * 0.5 + Vector2(seen.x, -seen.y) * scale_to


func _process(delta: float) -> void:
	var on := is_visible_in_tree()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		return
	var pixels := Vector2i((size * get_viewport().get_screen_transform().get_scale()).ceil()).max(Vector2i(16, 16))
	if _view.size != pixels:
		_view.size = pixels
	_view.scaling_3d_scale = get_window().scaling_3d_scale
	_way = minf(1.0, _way + delta / TURN)
	_look()
	_place_foe()
