class_name StageShade
extends ColorRect
## Night over the stage where letters stand: on the left, at the foot, at the top, and on the right of
## the 1600 x 900 canvas low (`corner`) or high (`upper`). The amounts go over softly.

const CODE := "shader_type canvas_item;
uniform vec4 most;
uniform float upper;
uniform vec2 dim = vec2(1600.0, 900.0);
void fragment() {
	float a = most.x * (1.0 - smoothstep(0.02, 0.40, UV.x + (UV.y - 0.5) * 0.10));
	a = max(a, most.y * smoothstep(0.78, 1.0, UV.y));
	a = max(a, most.z * smoothstep(0.16, 0.0, UV.y));
	vec2 at = 0.5 + (UV - 0.5) * dim / vec2(1600.0, 900.0);
	vec2 low = (at - vec2(0.90, 0.80)) * vec2(2.6, 4.6);
	a = max(a, most.w * exp(-dot(low, low)));
	vec2 high = (at - vec2(0.86, 0.17)) * vec2(3.4, 4.6);
	a = max(a, upper * exp(-dot(high, high)));
	COLOR = vec4(0.003, 0.010, 0.028, a);
}"
static var _shader: Shader
var _most := Vector4.ZERO
var _upper := 0.0
var _way: Tween


func _init(left := 0.0, foot := 0.0, top := 0.0, corner := 0.0) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	material = GlassKit.paint(_shader, {})
	resized.connect(func() -> void: (material as ShaderMaterial).set_shader_parameter("dim", size))
	_set_most(Vector4(left, foot, top, corner))


func go(left: float, foot: float, top: float, corner: float, upper := 0.0) -> void:
	if _way != null:
		_way.kill()
	_way = create_tween().set_parallel()
	_way.tween_method(_set_most, _most, Vector4(left, foot, top, corner), 0.3)
	_way.tween_method(_set_upper, _upper, upper, 0.3)


func _set_most(value: Vector4) -> void:
	_most = value
	(material as ShaderMaterial).set_shader_parameter("most", value)


func _set_upper(value: float) -> void:
	_upper = value
	(material as ShaderMaterial).set_shader_parameter("upper", value)
