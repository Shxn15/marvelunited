shader_type canvas_item;
// `count` slanted cells in a row, each like a piece of printed glass; the last one grows in.
uniform vec2 dim;
uniform float count = 5.0;
uniform float cell = 26.0;
uniform float gap = 5.0;
uniform vec3 hot : source_color;
uniform vec3 deep : source_color;
const float PAD = 24.0;
const float LEAN = 0.30;

float box(vec2 p, vec2 middle, vec2 half_of) {
	vec2 q = abs(p - middle) - half_of;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

void fragment() {
	vec2 p = UV * (dim + 2.0 * PAD) - PAD;
	float x = p.x + (p.y - dim.y) * LEAN;
	float at = clamp(floor(x / (cell + gap)), 0.0, max(0.0, ceil(count) - 1.0));
	float d = box(vec2(x, p.y), vec2(at * (cell + gap) + cell * 0.5, dim.y * 0.5), vec2(cell, dim.y) * 0.5 - 2.0) - 2.0;
	float soft = max(fwidth(p.y), 0.35);
	float a = 1.0 - smoothstep(-soft, soft, d);
	float y = clamp(p.y / dim.y, 0.0, 1.0);
	vec3 c = mix(hot, deep, smoothstep(0.25, 1.15, y));
	// Printed dots, thicker towards the foot.
	vec2 grid = p / vec2(5.2, 5.2);
	grid = vec2(grid.x + 0.5 * mod(floor(grid.y), 2.0), grid.y);
	float r = 0.44 * smoothstep(0.42, 1.10, y);
	c = mix(c, deep * 0.62, (1.0 - smoothstep(r - 0.10, r + 0.06, length(fract(grid) - 0.5))) * step(0.02, r) * 0.75);
	c = mix(c, mix(hot, vec3(1.0), 0.62), (1.0 - smoothstep(1.4, 2.6, abs(d + 2.0))) * smoothstep(0.55, 0.0, y));
	c = mix(c, mix(hot, vec3(1.0), 0.25), (1.0 - smoothstep(0.4, 1.5, abs(d + 0.9))) * 0.6);
	float shadow = exp(-max(0.0, d - 1.0) / 4.5) * 0.62;
	float glow = exp(-max(0.0, d) / 7.0) * 0.34;
	COLOR = vec4(mix(mix(vec3(0.0, 0.003, 0.015), hot, glow), c, a), max(a, shadow) * clamp(count - at, 0.0, 1.0) * step(0.01, count) * COLOR.a);
}
