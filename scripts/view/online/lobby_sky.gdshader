shader_type spatial;
// Night over the city around the table. It begins exactly in the colour of the ground there.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;

void fragment() {
	float up = 1.0 - UV.y;
	vec3 c = vec3(0.004, 0.019, 0.060);
	c += vec3(0.004, 0.030, 0.055) * smoothstep(0.0, 0.10, up) * exp(-up * 7.0);
	c *= mix(1.0, 0.55, smoothstep(0.10, 0.45, up));
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}
