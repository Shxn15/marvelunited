class_name HoloHit
extends Node3D
## WIP "Treffer aus Licht" (WipSettings.HOLO_HIT): a slim cut of light at the enemy and a ring
## that runs flat over the table below the figures. Replaces the ink and smoke of ComicImpact
## for blows. It stands on the board itself, so the camera may move, and frees itself.

static var studio_profile := preload("res://design/studio.tres")
const BLUE := Color("#1478ff")
## The hero is the one who is hurt.
const RED := Color("#ff5a62")
const ICE := Color("#7fecff")
## The number stays longer than the flash.
const READ := 0.8

var power := 1.0
## Below 1 for slow motion.
var speed := 1.0
var damage_text := ""
var soft := false
var elapsed := 0.0
var duration := 0.34
var _flash: ShaderMaterial
var _ring: ShaderMaterial
var _number: Label3D
var _camera: Camera3D
var _birth_frame := Engine.get_process_frames()


## `foot` is the height of the ring in the world, `at` the middle of the hit.
static func play(board: BoardView, at: Vector3, foot: float, p_power: float, tint := BLUE, text := "", gentle := false) -> HoloHit:
	var hit := HoloHit.new()
	hit.power = p_power
	hit.damage_text = text
	hit.soft = gentle
	hit.duration = studio_profile.treffer_dauer * (1.0 + 0.15 * (p_power - 1.0))
	hit._camera = board.camera
	board.add_child(hit)
	hit.global_position = at
	hit._build(foot - at.y, tint)
	return hit


func _build(foot: float, tint: Color) -> void:
	var size: float = power * studio_profile.treffer_groesse
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.9 * size
	_flash = _part(quad, preload("res://scripts/view/holo/holo_hit.gdshader"), Vector3.ZERO, tint)
	_flash.set_shader_parameter("soft", 1.0 if soft else 0.0)
	_flash.set_shader_parameter("turn", 0.62 + 0.5 * sin(float(get_instance_id() % 97)))
	_flash.render_priority = 6
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 3.1 * size
	_ring = _part(plane, preload("res://scripts/view/holo/holo_ring.gdshader"), Vector3.UP * foot, tint)
	_ring.render_priority = 2
	if damage_text.is_empty():
		return
	_number = Label3D.new()
	_number.font = TableStyle.display_font
	_number.text = damage_text
	_number.font_size = 96
	_number.pixel_size = 0.0062
	_number.outline_size = 22
	_number.outline_modulate = Color("#071a35")
	_number.modulate = Color.WHITE.lerp(tint, 0.12)
	_number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_number.no_depth_test = true
	_number.render_priority = 9
	_number.outline_render_priority = 8
	add_child(_number)
	_show_number()


func _part(shape: Mesh, shader: Shader, at: Vector3, tint: Color) -> ShaderMaterial:
	var part := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("age", 0.0)
	part.mesh = shape
	part.material_override = material
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return material


func _process(delta: float) -> void:
	# As in ComicImpact: the time before the frame of the hit belongs to the swing.
	if Engine.get_process_frames() != _birth_frame:
		elapsed += delta * speed
	if elapsed >= (duration if _number == null else maxf(duration, READ)):
		queue_free()
		return
	var age := minf(1.0, elapsed / duration)
	_flash.set_shader_parameter("age", age)
	_ring.set_shader_parameter("age", age)
	if _number != null:
		_show_number()


## Beside the figure, not on it.
func _show_number() -> void:
	var t := elapsed / READ
	var up := 1.0 - pow(1.0 - minf(1.0, t * 2.4), 3.0)
	var side := _camera.global_basis.x if is_instance_valid(_camera) else Vector3.RIGHT
	_number.position = side * 0.92 + Vector3.UP * (0.12 + 0.42 * up)
	_number.scale = Vector3.ONE * (1.0 + 0.35 * sin(PI * minf(1.0, t * 3.4)))
	var shown := 1.0 - smoothstep(0.62, 1.0, t)
	_number.modulate.a = shown
	_number.outline_modulate.a = shown
