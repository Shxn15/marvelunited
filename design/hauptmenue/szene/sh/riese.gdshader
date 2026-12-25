shader_type spatial;
// The opponent of the day, as large as the sky: red light and halftone, eyes that burn.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
uniform float cut = 1.0;
uniform vec2 dots = vec2(150.0, 213.0);
uniform float strength = 1.0;
uniform float eyes = 1.0;
uniform float side_fade = 0.10;
uniform float top_fade = 0.05;
// Stones that keep their own colours: place on the picture and radius.
uniform vec4 gems[4];
uniform vec3 gem_tints[4];
void fragment() {
	vec2 uv = UV;
	float away = (texture(mask, clamp(uv, vec2(0.002), vec2(0.998))).r - 0.502) * 0.12;
	away = mix(min(min(uv.x, 1.0 - uv.x), uv.y) - 0.02, away, cut);
	float inside = smoothstep(-0.002, 0.002, away);
	vec3 c = texture(art, uv).rgb;
	float l = dot(c, vec3(0.30, 0.52, 0.18));
	float form = pow(l, 0.80);
	// Halftone in the half shadows.
	vec2 g = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * (uv * dots);
	float dot_at = length(fract(g) - 0.5) * 1.35;
	float ink = smoothstep(dot_at - 0.16, dot_at + 0.16, form * 1.55);
	float shade = mix(form, form * (0.55 + 0.75 * ink), 0.65);
	vec3 deep = vec3(0.030, 0.0004, 0.004);
	vec3 mid = vec3(0.62, 0.008, 0.018);
	vec3 high = vec3(1.0, 0.24, 0.17);
	vec3 r = mix(deep, mid, smoothstep(0.02, 0.50, shade));
	r = mix(r, high, smoothstep(0.52, 1.05, shade));
	// Light runs along the outline.
	float edge = exp(-abs(away - 0.002) / 0.0042) * cut;
	r += vec3(1.0, 0.10, 0.08) * edge * 0.85;
	// What is yellow or red in the picture burns: eyes, lamps, fire.
	float glow_in = smoothstep(0.18, 0.55, c.r - c.b) * smoothstep(0.35, 0.8, c.r) * smoothstep(0.05, 0.35, c.g);
	r = mix(r, vec3(1.0, 0.62, 0.26) * 1.3, glow_in * eyes);
	for (int i = 0; i < 4; i++) {
		if (gems[i].z > 0.0) {
			float far = length((uv - gems[i].xy) * vec2(1.0, 1.43)) / gems[i].z;
			r = mix(r, c * c * 1.7 + 0.02, 1.0 - smoothstep(0.92, 1.12, far));
			r += gem_tints[i] * (exp(-far * 1.15) * 0.95);
		}
	}
	float halo = exp(min(away, 0.0) / 0.020) * (1.0 - inside) * cut;
	float side = smoothstep(0.0, side_fade, uv.x) * smoothstep(0.0, side_fade, 1.0 - uv.x) * smoothstep(0.0, top_fade, uv.y);
	float low = 1.0 - smoothstep(0.62, 0.98, uv.y);
	ALBEDO = mix(vec3(1.0, 0.03, 0.04), r, inside) * strength;
	ALPHA = clamp(inside * 0.96 + halo * 0.42, 0.0, 1.0) * side * low;
}
