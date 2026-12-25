shader_type spatial;
// The light on the table around a place of the lobby: gold for one's own, green for "ready".
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.30, 1.0, 0.69);
uniform float strength = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float angle = atan(p.x, -p.y) + TIME * 0.05;
	float line = 1.0 - smoothstep(0.008, 0.016, abs(r - 0.74));
	float dash = smoothstep(-0.2, 0.1, cos(angle * 48.0));
	float outer = (1.0 - smoothstep(0.012, 0.022, abs(r - 0.81))) * dash;
	float pool = exp(-abs(r - 0.70) * 9.0);
	ALBEDO = (tint * (line * 1.25 + outer * 0.72 + pool * 0.44) + line * 0.25) * strength * (1.0 - smoothstep(0.92, 1.0, r));
	ALPHA = 1.0;
}
