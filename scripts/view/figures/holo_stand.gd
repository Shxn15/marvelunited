class_name HoloStand
extends Node3D
## WIP "Figuren auf Holo-Podesten": the figure is cut out of its portrait and stands in front
## of the frame, its head above it. The frame is held by a projector foot whose light falls on
## the figure from below: in its own colour, golden in its turn, off when it is knocked out.
## Mesh and baked light come from tools/make_figure_stand.py, the outlines of the figures from
## tools/make_figure_masks.py. A picture without a mask (own ones, and tight ones cut from
## dashboards) stays whole and fills the frame.

static var studio_profile := preload("res://design/studio.tres")
const DIR := "res://assets/figures/"
const METAL := preload("res://scripts/view/figures/stand_metal.gdshader")
const PICTURE := preload("res://scripts/view/figures/stand_picture.gdshader")
const FIGURE := preload("res://scripts/view/figures/stand_figure.gdshader")
const TURN_LIGHT := Color("#ffbe1e")
const ENEMY_LIGHT := Color("#ff2036")
## As in tools/make_figure_stand.py: where the frame stands, its lean and half its outline.
const FOOT := Vector3(0.0, 0.155, -0.03)
const LEAN := -18.0
const OPENING := [Vector2(0.435, 0.03), Vector2(0.71, 0.33), Vector2(0.71, 1.50), Vector2(0.58, 1.63)]
## The picture: half its width, its lower edge and its usual shape.
const HALF := 0.70
const LOW := 0.05
const ASPECT := 0.7045
## Free space above the picture for the rim of the figure.
const HEADROOM := 0.03
## A whole picture ends with the frame; its uppermost part may show the edge of a dashboard.
const WHOLE_TOP := 1.63
const WHOLE_CUT := 0.06
const LAYERS := 3
const LAYER_STEP := 0.011
const FRONT := 0.066
## Steps of the swing, and how soon it dies away.
const STEP := 1.0 / 240.0
const DAMPING := 0.36
const AT_ONCE := 0.7
## Seconds until the flare of a blow is gone.
const FLARE := 0.3

## Its solid parts: they take the overlays of the figure (Puck.refresh_ink()).
var solid: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _color := Color.WHITE
var _active := false
var _dark := 0.0
## The lens with the jaws and the frame; it turns on the foot when the figure strikes or is hit.
var _turn: MeshInstance3D
var _speed := 0.0
var _late := 0.0
var _flare := 0.0

static var _sheets := {}


static func mask_path(id: String) -> String:
	return DIR + "masks/" + id.replace("/", "__") + ".png"


static func make(id: String, portrait: Texture2D, color: Color, enemy: bool) -> HoloStand:
	var stand := HoloStand.new()
	stand.name = "PortraitStand"
	# Pale colours would make a white light.
	stand._color = ENEMY_LIGHT if enemy else Color.from_hsv(color.h, clampf(color.s * 1.25, 0.0, 1.0), 1.0)
	stand._build(id, portrait, "enemy" if enemy else "hero")
	stand._relight()
	stand.set_process(false)
	return stand


func _build(id: String, portrait: Texture2D, kind: String) -> void:
	var metal := _paint(METAL)
	metal.set_shader_parameter("metal", _sheet(load(DIR + "stand_%s_metal.png" % kind)))
	metal.set_shader_parameter("masks", _sheet(load(DIR + "stand_%s_masks.png" % kind)))
	metal.set_shader_parameter("tint", _color.lerp(Color.WHITE, 0.12))
	var foot := _part(kind, "Foot", metal)
	add_child(foot)
	_turn = _part(kind, "Turn", metal)
	add_child(_turn)
	var frame := Node3D.new()
	frame.name = "Bezel"
	frame.position = FOOT
	frame.rotation_degrees.x = LEAN
	_turn.add_child(frame)
	# Pictures of another shape lose their edges, more of them below than above the head.
	var ratio := ASPECT / portrait.get_size().aspect()
	var part := Vector2(minf(1.0, ratio), minf(1.0, 1.0 / ratio))
	var crop := Rect2((Vector2.ONE - part) * Vector2(0.5, 0.18), part)
	var art := _with_mipmaps(portrait)
	var back := MeshInstance3D.new()
	back.name = "Portrait"
	var opening := PackedVector2Array(OPENING)
	for i in range(OPENING.size() - 1, -1, -1):
		opening.append(OPENING[i] * Vector2(-1, 1))
	var cut_out := ResourceLoader.exists(mask_path(id))
	if not cut_out:
		var drawn := HALF * 2.0 / ASPECT
		var share := (WHOLE_TOP - LOW) / drawn
		crop = Rect2(crop.position + Vector2(0.0, (WHOLE_CUT + share - 1.0) * crop.size.y), crop.size)
	back.mesh = _sheet_mesh(opening, crop)
	back.position.z = -0.02
	var picture := _paint(PICTURE)
	picture.set_shader_parameter("art", art)
	back.set_surface_override_material(0, picture)
	picture.set_shader_parameter("shade", 0.7 if cut_out else 1.0)
	frame.add_child(back)
	solid.append(back)
	if not cut_out:
		return
	var wide := HALF + HEADROOM
	var top := LOW + HALF * 2.0 / ASPECT + HEADROOM
	var shape := _sheet_mesh(PackedVector2Array([Vector2(-wide, LOW), Vector2(wide, LOW), Vector2(wide, top), Vector2(-wide, top)]), crop)
	var mask := _with_mipmaps(load(mask_path(id)))
	for i in LAYERS + 1:
		var layer := MeshInstance3D.new()
		layer.name = "Figure%d" % i
		layer.mesh = shape
		layer.position.z = FRONT + i * LAYER_STEP
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cut := _paint(FIGURE)
		cut.set_shader_parameter("art", art)
		cut.set_shader_parameter("mask", mask)
		cut.set_shader_parameter("top", top - HEADROOM - 0.005)
		cut.set_shader_parameter("cardboard", i < LAYERS)
		cut.set_shader_parameter("board", Color("#b9c8d6") if kind == "hero" else Color("#a08c8e"))
		cut.render_priority = i
		layer.set_surface_override_material(0, cut)
		frame.add_child(layer)


func _paint(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	_materials.append(material)
	return material


## In the hero's turn the light is golden, stronger, and runs around the ring.
func set_active(on: bool) -> void:
	_active = on
	_relight()


## In the mist of an enemy its light falls on the edge of the figure.
func set_backlight(tint: Color) -> void:
	for material in _materials:
		if material.shader == FIGURE:
			material.set_shader_parameter("backlight", tint)


## What lies over the figure: the dark of the knocked-out one, light from a blow or the pointer.
func ink(dark: float, ray: Color, strength: float) -> void:
	_dark = dark
	for material in _materials:
		if material.shader == FIGURE:
			material.set_shader_parameter("dark", dark)
			material.set_shader_parameter("ray", ray)
			material.set_shader_parameter("ray_strength", strength)
	_relight()


func _relight() -> void:
	var lamp := TURN_LIGHT if _active else _color
	var power: float = studio_profile.podest_licht_zug if _active else studio_profile.podest_licht
	power += 1.6 * _flare * _flare
	power *= 1.0 - clampf(_dark / Puck.KO_DARK, 0.0, 1.0)
	for material in _materials:
		material.set_shader_parameter("lamp", lamp)
		material.set_shader_parameter("power", power)
	_materials[0].set_shader_parameter("chase", 1.0 if _active else 0.0)


## A flat piece in the plane of the frame, with the picture where it belongs.
static func _sheet_mesh(outline: PackedVector2Array, crop: Rect2) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var height := HALF * 2.0 / ASPECT
	# Seen from the front the corners have to go round clockwise.
	var corners := Geometry2D.triangulate_polygon(outline)
	var a := outline[corners[1]] - outline[corners[0]]
	if a.cross(outline[corners[2]] - outline[corners[0]]) > 0.0:
		corners.reverse()
	for n in corners:
		var p := outline[n]
		tool.set_normal(Vector3.BACK)
		tool.set_uv(crop.position + Vector2(p.x / (HALF * 2.0) + 0.5, 1.0 - (p.y - LOW) / height) * crop.size)
		tool.add_vertex(Vector3(p.x, p.y, 0.0))
	return tool.commit()


func _part(kind: String, part: String, metal: ShaderMaterial) -> MeshInstance3D:
	var scene: Node = (load(DIR + "stand_%s.glb" % kind) as PackedScene).instantiate()
	var piece := MeshInstance3D.new()
	piece.name = part
	piece.mesh = (scene.get_node(part) as MeshInstance3D).mesh
	piece.set_surface_override_material(0, metal)
	scene.free()
	solid.append(piece)
	return piece


## The frame turns on the foot by `angle` (radians, to the right), led by an animation.
func swing(angle: float) -> void:
	set_process(false)
	_speed = 0.0
	_turn.rotation.y = angle
	if _flare > 0.0:
		_flare = 0.0
		_relight()


## Lets go of it: after `freeze` seconds it swings back to the front by itself. A blow turns it
## by `push`: most of it at once, the rest with the swing. Its light flares up.
func release(push := 0.0, freeze := 0.0) -> void:
	_turn.rotation.y += push * AT_ONCE
	_speed = push * (1.0 - AT_ONCE) * _pace() * exp(DAMPING * acos(DAMPING) / sqrt(1.0 - DAMPING * DAMPING))
	_late = -freeze
	_flare = 1.0
	_relight()
	set_process(true)


func angle() -> float:
	return _turn.rotation.y


func _pace() -> float:
	return PI / (maxf(studio_profile.schlag_nachschwingen, 0.05) * sqrt(1.0 - DAMPING * DAMPING))


func _process(delta: float) -> void:
	_late += minf(delta, 0.1)
	_flare = maxf(0.0, _flare - delta / FLARE)
	_relight()
	var now := _turn.rotation.y
	while _late >= STEP:
		_late -= STEP
		_speed += (-now * _pace() * _pace() - _speed * 2.0 * DAMPING * _pace()) * STEP
		now += _speed * STEP
	_turn.rotation.y = now
	if absf(now) < 0.003 and absf(_speed) < 0.05 and _flare <= 0.0:
		swing(0.0)


## The sheets of the two feet are shared by all figures.
static func _sheet(texture: Texture2D) -> Texture2D:
	var known: WeakRef = _sheets.get(texture.resource_path)
	if known == null or known.get_ref() == null:
		var ready := _with_mipmaps(texture)
		_sheets[texture.resource_path] = weakref(ready)
		return ready
	return known.get_ref()


## Imported without them, small pictures on the table would flicker.
static func _with_mipmaps(texture: Texture2D) -> Texture2D:
	var image := texture.get_image()
	if image == null or image.has_mipmaps():
		return texture
	if image.is_compressed():
		image.decompress()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
