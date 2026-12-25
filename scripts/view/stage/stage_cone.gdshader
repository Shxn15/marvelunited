shader_type spatial;
// The light of the projector under the hero.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 lamp = vec3(0.10, 0.62, 1.0);
uniform float strength = 0.6;
void fragment() {
	float up = 1.0 - UV.y;
	float x = (UV.x - 0.5) / mix(0.62, 1.0, up);
	float side = abs(x) * 2.0;
	float rays = 0.70 + 0.30 * sin(x * 70.0 + TIME * 0.35) * sin(x * 27.0 + 1.0 - TIME * 0.22);
	float body = (1.0 - smoothstep(0.50, 1.0, side)) * rays * 0.60 + exp(-abs(side - 0.88) * 15.0) * 0.55;
	ALBEDO = lamp * body * pow(1.0 - up, 1.7) * smoothstep(0.0, 0.015, up) * strength;
	ALPHA = 1.0;
}
