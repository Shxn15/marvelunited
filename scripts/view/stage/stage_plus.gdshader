shader_type spatial;
// A free place: a plus of light over its foot.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 lamp = vec3(0.10, 0.62, 1.0);
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	vec2 q = abs(p);
	float arm = min(max(q.x - 0.50, q.y - 0.105), max(q.x - 0.105, q.y - 0.50));
	float body = 1.0 - smoothstep(0.0, 0.015, arm);
	float edge = exp(-abs(arm) / 0.016);
	float glow = exp(-max(arm, 0.0) / 0.10) * (1.0 - smoothstep(0.75, 1.0, length(p)));
	float scan = 0.82 + 0.18 * sin(UV.y * 260.0 - TIME * 3.0);
	ALBEDO = (lamp * (body * 0.42 + glow * 0.30) + vec3(0.55, 0.88, 1.0) * edge * 0.75) * scan;
	ALPHA = 1.0;
}
