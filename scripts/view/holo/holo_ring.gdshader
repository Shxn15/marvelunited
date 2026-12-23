shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The ring of light a hit sends over the table (HoloHit). Flat, so figures stand in front.
uniform vec4 tint : source_color = vec4(0.24, 0.6, 1.0, 1.0);
uniform float age = 0.0;

void fragment() {
	float r = length((UV - 0.5) * 2.0);
	float front = 0.16 + 0.8 * (1.0 - (1.0 - age) * (1.0 - age) * (1.0 - age));
	float width = 0.11 * (1.0 - age) + 0.008;
	float off = (r - front) / width;
	float line = exp(-off * off);
	float trail = smoothstep(front - 0.42, front, r) * step(r, front) * 0.34;
	float fade = (1.0 - smoothstep(0.35, 1.0, age)) * (1.0 - smoothstep(0.94, 1.0, r));
	ALBEDO = mix(tint.rgb, vec3(1.0), line * line * line * line * 0.8) * (1.0 + 0.4 * line);
	ALPHA = clamp(max(line, trail), 0.0, 1.0) * fade;
}
