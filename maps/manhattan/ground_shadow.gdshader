shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
void fragment() {
	float r = length(UV*2.0-1.0);
	ALBEDO = OUTPUT_IS_SRGB ? vec3(0.06,0.07,0.17) : vec3(0.002,0.003,0.02);
	ALPHA = COLOR.r*(1.0-smoothstep(0.52,1.0,r));
}
