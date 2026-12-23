class_name LightTrail
extends MeshInstance3D
## The light a marker draws behind itself on its way to a mission (WipSettings.HOLO_HIT). The
## animation says where the head is; after the landing the tail runs in by itself.

const STEPS := 18
const RUN_IN := 0.16
## Position in the world for a way from 0 to 1.
var path: Callable
var width := 0.3
## How much of the way the ribbon covers.
var length := 0.5
var _ribbon := ImmediateMesh.new()
var _ink := ShaderMaterial.new()
var _camera: Camera3D
var _head := 0.0


static func along(board: BoardView, way: Callable, tint: Color, p_width: float, p_length: float) -> LightTrail:
	var trail := LightTrail.new()
	trail.path = way
	trail.width = p_width
	trail.length = p_length
	trail._camera = board.camera
	trail._ink.shader = preload("res://scripts/view/holo/light_trail.gdshader")
	trail._ink.set_shader_parameter("tint", tint)
	trail._ink.render_priority = 4
	trail.mesh = trail._ribbon
	trail.material_override = trail._ink
	trail.top_level = true
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board.add_child(trail)
	trail.global_transform = Transform3D.IDENTITY
	return trail


func at(head: float) -> void:
	_head = head
	_draw_ribbon(maxf(0.0, head - length), head)


## The marker has arrived.
func land() -> void:
	var tail := maxf(0.0, _head - length)
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		_draw_ribbon(lerpf(tail, _head, t), _head)
		_ink.set_shader_parameter("strength", 1.0 - t * t), 0.0, 1.0, RUN_IN)
	tween.tween_callback(queue_free)


func _draw_ribbon(tail: float, head: float) -> void:
	_ribbon.clear_surfaces()
	if head - tail < 0.004 or not is_instance_valid(_camera):
		return
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var way := lerpf(tail, head, t)
		var here: Vector3 = path.call(way)
		var ahead: Vector3 = path.call(minf(1.0, way + 0.01)) - path.call(maxf(0.0, way - 0.01))
		var side := ahead.cross(_camera.global_position - here).normalized() * width * 0.5 * (0.25 + 0.75 * t)
		for edge: int in 2:
			_ribbon.surface_set_uv(Vector2(t, edge))
			_ribbon.surface_add_vertex(here + side * (1.0 if edge == 1 else -1.0))
	_ribbon.surface_end()
