shader_type spatial;
// Sparks that rise: one in some of the cells of a grid that moves up.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint = vec3(1.0, 0.30, 0.16);
// Cells across and down, and how many of them hold one.
uniform vec2 grid = vec2(14.0, 9.0);
uniform float share = 0.6;
uniform float speed = 0.12;
uniform float strength = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * grid;
	float column = floor(p.x);
	p.y += TIME * speed * (0.6 + 0.9 * hash(vec2(column, 3.0)));
	vec2 cell = vec2(column, floor(p.y));
	float dice = hash(cell + 7.0);
	float size = mix(0.05, 0.30, pow(hash(cell + 21.0), 3.0));
	vec2 at = vec2(0.5) + (0.5 - size * 0.5) * vec2(sin(TIME * 0.4 + dice * 40.0) * 0.8, hash(cell + 13.0) * 1.6 - 0.8);
	float r = length(fract(p) - at) / size * 2.0;
	float blink = 0.55 + 0.45 * sin(TIME * (0.8 + dice) + dice * 60.0);
	float fade = smoothstep(0.0, 0.10, UV.y) * smoothstep(0.0, 0.10, UV.x) * smoothstep(0.0, 0.06, 1.0 - UV.x);
	ALBEDO = (tint * exp(-r * r * 5.0) + vec3(1.0, 0.92, 0.85) * exp(-r * r * 40.0)) * step(dice, share) * blink * fade * strength * (1.0 - smoothstep(0.7, 1.0, r));
	ALPHA = 1.0;
}
