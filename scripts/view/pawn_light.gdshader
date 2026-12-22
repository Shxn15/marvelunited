shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// Light on the edges of a figure and a little of it everywhere, for miniatures as well as
// for the flat stands.
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 0.0;

void fragment() {
	float edge = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	ALBEDO = tint.rgb * strength * (0.06 + 0.9 * edge * edge * edge);
}
