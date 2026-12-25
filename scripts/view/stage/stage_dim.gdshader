shader_type spatial;
// The table of the menus is quieter than in a match: a sheet of night lies on it, thin around
// the heroes.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float most = 0.5;

void fragment() {
	vec2 d = (UV - vec2(0.505, 0.70)) * vec2(1.7, 1.0);
	ALBEDO = vec3(0.0004, 0.003, 0.010);
	ALPHA = most * smoothstep(0.12, 0.62, length(d)) * (1.0 - smoothstep(14.6, 14.9, length((UV - 0.5) * 32.0)));
}
