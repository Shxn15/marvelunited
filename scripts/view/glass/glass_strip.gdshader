shader_type canvas_item;
// A heading strip on the glass: cut corners as the window, a bright edge on the left.
uniform vec2 dim;
uniform vec3 deep;
uniform vec3 hot;
const float CUT = 11.0;

void fragment() {
	vec2 p = UV * dim;
	vec2 q = abs(p - dim * 0.5) - dim * 0.5;
	float d = max(max(q.x, q.y), max((CUT - p.x - p.y) * 0.7071, (p.x + p.y - dim.x - dim.y + CUT) * 0.7071));
	float edge = 1.0 - smoothstep(3.0, 4.0, p.x);
	vec3 c = mix(mix(deep, hot, 0.10) + hot * 0.12 * (1.0 - UV.x), hot * 1.1, edge);
	COLOR = vec4(c, (1.0 - smoothstep(-0.6, 0.6, d)) * mix(mix(0.80, 0.36, UV.x), 1.0, edge));
}
