shader_type spatial;
// A hero that is only looked at: a blue projection over the free place.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec3 lamp = vec3(0.10, 0.62, 1.0);
uniform float arrive = 1.0;
void fragment() {
	vec2 uv = UV;
	float away = (texture(mask, clamp(uv, vec2(0.002), vec2(0.998))).r - 0.502) * 0.12;
	float inside = smoothstep(-0.002, 0.002, away);
	float form = pow(dot(texture(art, uv).rgb, vec3(0.32, 0.54, 0.14)), 0.85);
	float scan = 0.84 + 0.16 * sin(uv.y * 620.0 - TIME * 5.0);
	float edge = exp(-abs(away) / 0.0048);
	float glow = exp(min(away, 0.0) / 0.018) * (1.0 - inside);
	vec3 r = mix(lamp * 0.55, vec3(0.80, 0.97, 1.0), smoothstep(0.25, 0.95, form)) * (0.12 + form * 1.05) * scan;
	r = mix(r, vec3(0.62, 0.93, 1.0), edge * 0.8);
	float fade = smoothstep(0.0, 0.09, min(uv.x, 1.0 - uv.x)) * smoothstep(0.0, 0.05, uv.y) * smoothstep(0.0, 0.16, 1.0 - uv.y);
	fade *= smoothstep(0.0, 0.10, arrive * 1.25 - (1.0 - uv.y));
	ALBEDO = mix(lamp, r * 1.45, max(inside, edge));
	ALPHA = max(inside * 0.88, max(edge * 0.95, glow * 0.45)) * fade;
}
