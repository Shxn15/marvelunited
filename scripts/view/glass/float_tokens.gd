class_name FloatTokens
extends Control
## WIP: the pieces of the table float in a window, each in front of the flat picture (`anchor`)
## that keeps its place in the layout. One small 3D picture for all of them, drawn only while
## the window is open.

const PAD := 40.0
const FIELD := 24.0
## Sharper than the screen, so that the thin edges do not flicker while they turn.
const DENSITY := 1.6
const HUES := {
	Sym.CIVILIAN: Color(0.05, 0.45, 0.75), Sym.THUG: Color(0.75, 0.08, 0.08), Sym.DOOMBOT: Color(0.10, 0.50, 0.20),
	"threat": Color(0.02, 0.0, 0.06)}
const DARK := Color(0.05, 0.0, 0.10)

class Floater extends RefCounted:
	var anchor: Control
	var holder: Node3D
	var piece: MeshInstance3D
	var shade: ColorRect
	var size := 1.0
	var order := 0

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _picture := TextureRect.new()
var _floaters: Array[Floater] = []
var _age := 0.0
## Seconds since the window opened: the pieces pop up one after the other.
var _open := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_camera.fov = FIELD
	_camera.near = 10.0
	_camera.far = 6000.0
	_view.add_child(_camera)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#9fc4ff")
	world.environment.ambient_light_energy = 1.2
	_view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 2.4
	_view.add_child(sun)
	_picture.texture = _view.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.material = GlassKit.paint(preload("res://scripts/view/glass/float_stage.gdshader"), {})
	add_child(_picture)


func clear() -> void:
	for floater in _floaters:
		floater.holder.queue_free()
		floater.shade.queue_free()
		if is_instance_valid(floater.anchor):
			floater.anchor.self_modulate.a = 1.0
	_floaters.clear()


## The next window opens: its pieces pop up.
func restart() -> void:
	_open = 0.0


## `kind`: a token of the board, "threat" or the symbol of an action.
func add(anchor: TextureRect, kind: String) -> void:
	var floater := Floater.new()
	floater.anchor = anchor
	floater.order = _floaters.size()
	floater.holder = Node3D.new()
	_view.add_child(floater.holder)
	if SymbolShape.OUTLINES.has(kind):
		floater.piece = SymbolShape.piece(kind, 0.16)
		floater.holder.add_child(floater.piece)
		floater.size = 1.0 / 1.18
	else:
		floater.piece = BoardMesh.plate(floater.holder, Vector3(0.77, 0.15, 0.77), Vector3.ZERO, 0.09,
			Color("#5a2c86") if kind == "threat" else Color("#262038"), anchor.texture)
		(floater.piece.get_surface_override_material(0) as StandardMaterial3D).albedo_color = Color.WHITE
		floater.size = 1.0 / 0.77
	floater.shade = ColorRect.new()
	floater.shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floater.shade.material = GlassKit.paint(preload("res://scripts/view/glass/float_shade.gdshader"), {"hue": HUES.get(kind, DARK)})
	add_child(floater.shade)
	move_child(floater.shade, 0)
	anchor.self_modulate.a = 0.0
	_floaters.append(floater)


func _process(delta: float) -> void:
	var on := is_visible_in_tree() and not _floaters.is_empty()
	_picture.visible = on
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		return
	_age += delta
	_open += delta
	var full := size + Vector2.ONE * PAD * 2.0
	var density := maxf(1.0, get_global_transform_with_canvas().get_scale().x) * DENSITY
	var pixels := Vector2i((full * density).ceil())
	if _view.size != pixels:
		_view.size = pixels
	_picture.position = -Vector2.ONE * PAD
	_picture.size = full
	_camera.position.z = full.y * 0.5 / tan(deg_to_rad(FIELD * 0.5))
	for floater in _floaters:
		if is_instance_valid(floater.anchor):
			_pose(floater)


func _pose(floater: Floater) -> void:
	var edge := floater.anchor.size.x
	var middle := get_global_transform().affine_inverse() * (floater.anchor.get_global_transform() * (floater.anchor.size * 0.5))
	var phase := floater.order * 1.15
	var up := sin(_age * TAU / 3.0 + phase)
	var pop := clampf((_open - 0.06 - floater.order * 0.035) / 0.22, 0.0, 1.0)
	var grown := 1.0 + 2.2 * pow(pop - 1.0, 3.0) + 1.2 * pow(pop - 1.0, 2.0)
	floater.holder.visible = pop > 0.0
	floater.holder.position = Vector3(middle.x - size.x * 0.5, size.y * 0.5 - middle.y + 1.0 + up * 2.0, 0.0)
	floater.piece.basis = (Basis(Vector3.UP, sin(_age * TAU / 6.0 + phase) * 0.45) \
		* Basis(Vector3.RIGHT, PI * 0.5 - 0.22 + 0.06 * cos(_age * TAU / 3.0 + phase))).scaled_local(Vector3.ONE * edge * floater.size * maxf(0.01, grown))
	floater.shade.size = Vector2(edge * 1.3, edge * 0.5)
	floater.shade.position = middle + Vector2(-edge * 0.65, edge * 0.28)
	(floater.shade.material as ShaderMaterial).set_shader_parameter("strength", (0.80 - 0.20 * up) * pop)
