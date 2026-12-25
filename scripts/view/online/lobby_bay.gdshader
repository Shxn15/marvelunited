shader_type spatial;
// The frame of a place in the lobby where nobody stands: thin light, with a plus for "free".
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.21, 0.77, 1.0);
uniform float plus = 1.0;
varying vec2 place;

void vertex() {
	place = VERTEX.xy;
}

void fragment() {
	vec2 p = abs(place - vec2(0.0, 0.90));
	float low = 1.0 - smoothstep(0.0, 1.5, place.y);
	float seen = 1.0 - smoothstep(0.004, 0.014, fwidth(place.y));
	float sign_at = min(max(p.x - 0.26, p.y - 0.030), max(p.y - 0.26, p.x - 0.030));
	float aa = fwidth(place.x);
	float breath = 0.85 + 0.15 * sin(TIME * 2.4);
	vec3 light = tint * (0.05 + 0.22 * low * low) * (0.75 + 0.25 * sin(place.y * 210.0) * seen);
	light += vec3(0.62, 0.90, 1.0) * (1.0 - smoothstep(-aa, aa, sign_at)) * 0.95 * plus * breath;
	light += tint * exp(-max(sign_at, 0.0) * 9.0) * 0.20 * plus * breath;
	ALBEDO = light;
	ALPHA = 1.0;
}
