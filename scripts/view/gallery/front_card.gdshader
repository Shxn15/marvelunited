shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
// One picture taken off the wall of the gallery: it leans, and its foil shimmers.
uniform sampler2D art : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 dim = vec2(420.0, 598.0);
uniform vec2 tilt = vec2(0.0);
uniform float radius = 20.0;
// How much of the foil and of the golden light; boards have less of it.
uniform float foil_of = 1.0;
// 1: the picture has an outline of its own.
uniform float bare = 0.0;
uniform float fade = 1.0;
const float PAD = 60.0;

float box(vec2 p, vec2 half_of, float r) {
	vec2 q = abs(p) - half_of + r;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * (dim + 2.0 * PAD);
	float d = box(p, dim * 0.5, radius);
	float soft = fwidth(p.x) * 0.8;
	float a = 1.0 - smoothstep(-soft, soft, d);
	vec2 uv = clamp(p / dim + 0.5, vec2(0.0), vec2(1.0));
	vec4 own = texture(art, uv);
	vec3 c = own.rgb;
	float band = uv.x * 0.9 + uv.y * 0.55 + tilt.x * 2.4 - tilt.y * 1.8;
	vec3 holo = 0.5 + 0.5 * cos(6.2831 * (band * 1.4 + vec3(0.0, 0.33, 0.67)));
	float lines = pow(0.5 + 0.5 * sin(band * 26.0), 8.0);
	float sweep = 1.0 - smoothstep(0.0, 0.22, abs(fract(band * 0.5) - 0.5));
	vec3 foil = holo * holo * (0.05 + 0.16 * lines + 0.17 * sweep) * foil_of;
	vec2 g = vec2(0.5) + vec2(-tilt.x, tilt.y) * 1.5;
	float glare = (1.0 - smoothstep(0.0, 0.70, distance(uv, g))) * 0.16 * foil_of;
	c = 1.0 - (1.0 - c) * (1.0 - foil - vec3(glare));
	c = mix(c, vec3(1.0, 0.72, 0.20), (1.0 - smoothstep(1.6, 3.4, abs(d + 2.0))) * 0.95);
	float glow = exp(-max(0.0, d) / 16.0) * 0.55;
	float shadow = (1.0 - smoothstep(-20.0, 55.0, box(p - vec2(0.0, 22.0), dim * 0.5, radius))) * 0.70;
	ALBEDO = mix(mix(vec3(0.0, 0.002, 0.01), vec3(1.0, 0.52, 0.08), clamp(glow * 1.3, 0.0, 1.0)), c, a);
	ALPHA = max(a, max(shadow, glow)) * fade;
	if (bare > 0.5) {
		ALBEDO = own.rgb / max(own.a, 0.01);
		ALPHA = own.a * a * fade;
	}
}
