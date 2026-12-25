shader_type spatial;
// The light that rises from the table and carries the projection of the opponent.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength = 0.55;

void fragment() {
	float up = 1.0 - UV.y;
	float x = (UV.x - 0.5) / mix(0.42, 1.0, up);
	float side = abs(x) * 2.0;
	float rays = 0.75 + 0.25 * sin(x * 60.0 + TIME * 0.4) * sin(x * 23.0 + 1.0 - TIME * 0.3);
	float body = (1.0 - smoothstep(0.55, 1.0, side)) * rays * 0.55 + exp(-abs(side - 0.90) * 16.0) * 0.55;
	ALBEDO = vec3(1.0, 0.023, 0.027) * body * pow(1.0 - up, 1.35) * smoothstep(0.0, 0.02, up) * strength;
	ALPHA = 1.0;
}
