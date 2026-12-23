shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// A ribbon of light (LightTrail). UV.x runs from the tail to the head, UV.y across.
uniform vec4 tint : source_color = vec4(0.24, 0.6, 1.0, 1.0);
uniform float strength = 1.0;

void fragment() {
	// Interpolation may leave 0 to 1 by a hair; a root of less than 0 would burn a hole.
	float ahead = clamp(UV.x, 0.0, 1.0);
	float across = abs(UV.y - 0.5) * 2.0;
	float body = 1.0 - smoothstep(0.35, 1.0, across);
	float core = 1.0 - smoothstep(0.0, 0.3, across);
	ALBEDO = mix(tint.rgb, vec3(1.0), core * ahead) * (1.0 + 0.5 * core * ahead);
	ALPHA = body * ahead * sqrt(ahead) * strength;
}
