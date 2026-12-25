shader_type spatial;
// The drawn night over the city; around the opponent it burns red.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// White where the houses are.
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
// 1: only the houses, for the sheet in front of the opponent.
uniform float houses = 0.0;
uniform vec2 red_at = vec2(0.76, 0.42);
uniform float red = 1.0;
// 1: the whole sky is red, not only around the opponent.
uniform float flood = 0.0;
uniform float night = 0.8;

void fragment() {
	vec3 c = texture(art, UV).rgb;
	vec2 d = (UV - red_at) * vec2(1.777, 1.0) * vec2(0.92, 0.86);
	float near = red * mix(exp(-dot(d, d) * 3.6), 0.82, flood);
	float l = dot(c, vec3(0.16, 0.52, 0.32));
	if (houses > 0.5) {
		// Windows keep their light.
		float lit = smoothstep(0.10, 0.45, c.r);
		vec3 cold = c * (0.80 + 1.1 * lit);
		vec3 hot = vec3(1.0, 0.045, 0.06) * l * 1.35 + vec3(0.010, 0.0, 0.002);
		vec3 h = mix(cold, hot, clamp(near * 0.95, 0.0, 0.90) * (1.0 - lit * 0.7));
		// Haze between the houses, thicker towards the ground.
		float haze = smoothstep(0.66, 0.92, UV.y);
		h = mix(h, mix(vec3(0.006, 0.040, 0.095), vec3(0.20, 0.006, 0.014), clamp(near * 1.1, 0.0, 1.0)), haze * 0.62);
		ALBEDO = h * night * 1.15;
		ALPHA = texture(mask, UV).r;
	} else {
		vec3 hot = vec3(1.0, 0.030, 0.045) * (l * 2.3 + 0.012);
		ALBEDO = mix(c, hot, clamp(near * 1.15, 0.0, 0.96)) * night;
		ALPHA = 1.0;
	}
}
