shader_type canvas_item;
// One entry of the main menu: a slanted light with printed dots on its left, dark glass that runs
// out to the right. `pick` 1: chosen, all of it in colour.
uniform vec2 dim;
uniform vec3 hot = vec3(1.0, 0.74, 0.12);
uniform float pick = 0.0;
uniform float wedge_at = 26.0;
const float PAD = 24.0;
const float CUT = 16.0;
float shape(vec2 p) {
	vec2 q = abs(p - dim * 0.5) - dim * 0.5;
	return max(max(q.x, q.y), max((CUT - p.x - p.y) * 0.7071, (p.x + p.y - dim.x - dim.y + CUT) * 0.7071));
}
void fragment() {
	vec2 p = UV * (dim + 2.0 * PAD) - PAD;
	float d = shape(p);
	float a = 1.0 - smoothstep(-0.7, 0.7, d);
	float x = p.x + (p.y - dim.y * 0.5) * 0.28;
	float wedge = 1.0 - smoothstep(wedge_at - 1.8, wedge_at - 0.4, x);
	vec2 grid = p / vec2(7.0, 3.5);
	vec2 q = vec2(fract(grid.x + 0.5 * mod(floor(grid.y), 2.0)) - 0.5, fract(grid.y) - 0.5) * vec2(7.0, 3.5);
	float high = 1.0 - p.y / dim.y;
	// At rest.
	vec3 c = vec3(0.020, 0.036, 0.074) + 0.016 * high;
	c += hot * 0.17 * exp(-max(0.0, x - wedge_at) / 60.0) * (1.0 - wedge);
	vec3 field = hot * 0.80 * (0.85 + 0.30 * high);
	c = mix(c, mix(field, field * 0.55, 1.0 - smoothstep(0.95, 1.5, length(q))), wedge);
	float o = mix(0.90, 0.30, smoothstep(0.30, 1.0, UV.x));
	// Chosen: full of colour, the dots grow towards the right end.
	float t = clamp((x - dim.x * 0.55) / (dim.x * 0.45), 0.0, 1.0);
	vec3 full = hot * (0.90 + 0.22 * high);
	full = mix(full, full * 0.72, (1.0 - smoothstep(t * 1.9 - 0.3, t * 1.9 + 0.3, length(q))) * step(0.02, t));
	c = mix(c, full, pick);
	o = mix(o, 1.0, pick);
	float line = (1.0 - smoothstep(0.4, 1.4, abs(d + 0.8))) * mix(1.0 - 0.75 * smoothstep(0.35, 1.0, UV.x), 1.0, pick);
	c = mix(c, mix(hot * 0.75, vec3(1.0, 0.96, 0.80), pick), line * mix(0.75, 0.95, pick));
	o = max(o, line * 0.75);
	float shadow = exp(-max(0.0, shape(p - vec2(0.0, 5.0))) / 8.0) * mix(0.30 * (1.0 - 0.7 * UV.x), 0.50, pick);
	float glow = exp(-max(0.0, d) / 9.0) * pick * 0.34;
	COLOR = vec4(mix(mix(vec3(0.0, 0.004, 0.02), hot, clamp(glow * 2.6, 0.0, 1.0)), c, a), max(a * o, max(shadow, glow) * (1.0 - a))) * COLOR;
}
