class_name HoloStand
extends Node3D
## WIP "Figuren auf Holo-Podesten": the figure is cut out of its portrait and stands in front
## of the frame, its head above it, and the same from behind. The frame is held by a projector foot whose light falls on
## the figure from below: in its own colour, golden in its turn, off when it is knocked out.
## Mesh and baked light come from tools/make_figure_stand.py, the outlines of the figures from
## tools/make_figure_masks.py. A picture without a mask (own ones, and tight ones cut from
## dashboards) stays whole and fills the frame.

static var studio_profile := preload("res://design/studio.tres")
const DIR := "res://assets/figures/"
const METAL := preload("res://scripts/view/figures/stand_metal.gdshader")
const PICTURE := preload("res://scripts/view/figures/stand_picture.gdshader")
const FIGURE := preload("res://scripts/view/figures/stand_figure.gdshader")
const EDGE := preload("res://scripts/view/figures/stand_edge.gdshader")
const TURN_LIGHT := Color("#ffbe1e")
const ENEMY_LIGHT := Color("#ff2036")
## As in tools/make_figure_stand.py: where the frame stands, its lean and half its outline.
const FOOT := Vector3(0.0, 0.155, -0.03)
const LEAN := -18.0
const OPENING := [Vector2(0.435, 0.03), Vector2(0.71, 0.33), Vector2(0.71, 1.50), Vector2(0.58, 1.63)]
## Free space above the picture for the rim of the figure.
const HEADROOM := 0.03
## A whole picture ends with the frame; its uppermost part may show the edge of a dashboard.
const WHOLE_TOP := 1.63
const WHOLE_CUT := 0.06
## Half the thickness of the figure. It is drawn after the other see-through parts.
const DEPTH := 0.086
const PRIORITY := 3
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


## The foot and the frame alone, with `bay` in the frame: a place where nobody stands yet.
static func empty(color: Color, bay: Material) -> HoloStand:
	var stand := HoloStand.new()
	stand.name = "EmptyStand"
	stand._color = color
	stand._add_part(stand._frame("hero"), "Portrait", FigureCut.sheet(_opening(), Rect2(0, 0, 1, 1)), bay)
	stand._relight()
	stand.set_process(false)
	return stand


## The foot alone, as a projector for a picture of its own (MenuStage).
static func projector(color: Color) -> HoloStand:
	var stand := empty(color, null)
	stand._turn.hide()
	return stand


## Another light for a projector, so much of it.
func shine(color: Color, power: float) -> void:
	_color = color
	_relight()
	_materials[0].set_shader_parameter("tint", color.lerp(Color.WHITE, 0.12))
	for material in _materials:
		material.set_shader_parameter("power", power)


## The plane of the frame, in which the figure stands.
func bezel() -> Node3D:
	return _turn.get_node("Bezel")


func _frame(kind: String) -> Node3D:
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
	return frame


static func _opening() -> PackedVector2Array:
	var opening := PackedVector2Array(OPENING)
	for i in range(OPENING.size() - 1, -1, -1):
		opening.append(OPENING[i] * Vector2(-1, 1))
	return opening


func _build(id: String, portrait: Texture2D, kind: String) -> void:
	var frame := _frame(kind)
	# Pictures of another shape lose their edges, more of them below than above the head.
	var ratio := FigureCut.ASPECT / portrait.get_size().aspect()
	var part := Vector2(minf(1.0, ratio), minf(1.0, 1.0 / ratio))
	var crop := Rect2((Vector2.ONE - part) * Vector2(0.5, 0.18), part)
	var art := _with_mipmaps(portrait)
	var cut_out := ResourceLoader.exists(mask_path(id))
	if not cut_out:
		var share := (WHOLE_TOP - FigureCut.LOW) / FigureCut.HEIGHT
		crop = Rect2(crop.position + Vector2(0.0, (WHOLE_CUT + share - 1.0) * crop.size.y), crop.size)
	var picture := _paint(PICTURE)
	picture.set_shader_parameter("art", art)
	picture.set_shader_parameter("shade", 0.7 if cut_out else 1.0)
	solid.append(_add_part(frame, "Portrait", FigureCut.sheet(_opening(), crop), picture))
	if not cut_out:
		return
	var wide := FigureCut.HALF + HEADROOM
	var top := FigureCut.LOW + FigureCut.HEIGHT + HEADROOM
	var shape := FigureCut.sheet(PackedVector2Array([Vector2(-wide, FigureCut.LOW), Vector2(wide, FigureCut.LOW), Vector2(wide, top), Vector2(-wide, top)]), crop)
	var mask := _with_mipmaps(load(mask_path(id)))
	# The same print on the front and, mirrored, on the back.
	for side: int in [1, -1]:
		var cut := _paint(FIGURE)
		cut.set_shader_parameter("art", art)
		cut.set_shader_parameter("mask", mask)
		cut.set_shader_parameter("top", FigureCut.TOP)
		cut.render_priority = PRIORITY
		var print_side := _add_part(frame, "Figure" if side > 0 else "FigureBack", shape, cut)
		print_side.position.z = side * DEPTH
	var edge := FigureCut.edge(id, crop, DEPTH)
	if edge != null:
		var cardboard := _paint(EDGE)
		cardboard.set_shader_parameter("board", Color("#8c9cae") if kind == "hero" else Color("#74595d"))
		cardboard.set_shader_parameter("depth", DEPTH)
		_add_part(frame, "Edge", edge, cardboard)


func _add_part(to: Node3D, part: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part
	node.mesh = mesh
	node.set_surface_override_material(0, material)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(node)
	return node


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
		if material.shader in [FIGURE, EDGE]:
			material.set_shader_parameter("backlight", tint)


## What lies over the figure: the dark of the knocked-out one, light from a blow or the pointer.
func ink(dark: float, ray: Color, strength: float) -> void:
	_dark = dark
	for material in _materials:
		if material.shader in [FIGURE, EDGE]:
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
