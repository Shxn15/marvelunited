shader_type spatial;
// Red light in the air behind the opponent.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength = 0.30;
uniform vec2 dim = vec2(64.0, 30.0);

void fragment() {
	vec2 d = (UV - vec2(0.5, 0.52)) * dim;
	float r = length(d * vec2(0.62, 1.0));
	float a = atan(d.x, -d.y);
	float rays = 0.72 + 0.28 * sin(a * 21.0 + TIME * 0.12) * sin(a * 8.0 + 0.7 - TIME * 0.07);
	float edge = (1.0 - smoothstep(0.34, 0.5, abs(UV.x - 0.5))) * (1.0 - smoothstep(0.30, 0.5, abs(UV.y - 0.5)));
	ALBEDO = vec3(1.0, 0.010, 0.0176) * strength * exp(-r * 0.27) * mix(1.0, rays, smoothstep(2.0, 7.0, r)) * edge;
	ALPHA = 1.0;
}
