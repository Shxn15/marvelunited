shader_type spatial;
// Dark roofs below the drawn houses. They begin softly.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

void fragment() {
	ALBEDO = vec3(0.0006, 0.0021, 0.0048);
	ALPHA = smoothstep(0.0, 0.05, UV.y);
}
