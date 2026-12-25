shader_type canvas_item;
// One action: dark glass, the colour of its symbol and printed dots come in from the left.
uniform vec2 dim;
uniform vec3 hot;
// 1: can be used. `pick`: 0 at rest, 1 chosen.
uniform float on = 1.0;
uniform float pick = 0.0;
const float PAD = 24.0;
const float CUT = 13.0;
const float WEDGE = 54.0;

float shape(vec2 p) {
	vec2 q = abs(p - dim * 0.5) - dim * 0.5;
	return max(max(q.x, q.y), max((CUT - p.x - p.y) * 0.7071, (p.x + p.y - dim.x - dim.y + CUT) * 0.7071));
}

void fragment() {
	vec2 p = UV * (dim + 2.0 * PAD) - PAD;
	float d = shape(p);
	float a = 1.0 - smoothstep(-0.7, 0.7, d);
	float x = p.x + (p.y - dim.y * 0.5) * 0.28;
	vec3 c = mix(vec3(0.026, 0.044, 0.084), hot * 0.30 + 0.01, pick * 0.85) + 0.018 * (1.0 - p.y / dim.y);
	float wedge = 1.0 - smoothstep(WEDGE - 1.8, WEDGE - 0.4, x);
	c += hot * 0.20 * on * exp(-max(0.0, x - WEDGE + 1.0) / 40.0) * (1.0 - wedge);
	// The dots of the printed buttons, in staggered rows.
	vec2 grid = p / vec2(6.5, 3.25);
	vec2 q = vec2(fract(grid.x + 0.5 * mod(floor(grid.y), 2.0)) - 0.5, fract(grid.y) - 0.5) * vec2(6.5, 3.25);
	vec3 field = hot * mix(0.20, 0.62, on) * (0.80 + 0.45 * (1.0 - p.y / dim.y));
	c = mix(c, mix(field, field * 0.52, 1.0 - smoothstep(0.95, 1.45, length(q))), wedge);
	c = mix(c, hot * mix(0.30, 1.0, on), (1.0 - smoothstep(0.7, 1.7, abs(x - WEDGE))) * 0.9);
	c = mix(c, hot * mix(0.22, 0.55, on), (1.0 - smoothstep(0.4, 1.4, abs(d + 0.8))) * mix(0.55, 0.8, on));
	c = mix(c, mix(hot, vec3(1.0), 0.45), pick * (1.0 - smoothstep(0.8, 2.0, abs(d + 1.2))));
	float shadow = exp(-max(0.0, shape(p - vec2(0.0, 5.0))) / 8.0) * 0.50;
	float glow = exp(-max(0.0, d) / 6.0) * pick * 0.30;
	COLOR = vec4(mix(mix(vec3(0.0, 0.004, 0.02), hot, clamp(glow * 2.6, 0.0, 1.0)), c, a), max(a * mix(0.86, 0.94, on), max(shadow, glow))) * COLOR;
}
