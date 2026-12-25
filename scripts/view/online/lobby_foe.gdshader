shader_type spatial;
// The opponent as a red projection over the table of the online lobby.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
// 0: a picture without an outline of its own; it fades at its edges.
uniform float cut = 1.0;
uniform float strength = 1.0;
// 0: nothing, 1: all of it. It builds up from below in torn lines.
uniform float arrive = 1.0;
const vec3 TINT = vec3(1.0, 0.0144, 0.0217);

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void fragment() {
	vec2 uv = UV;
	float beat = floor(TIME * 9.0);
	float row = floor(uv.y * 150.0);
	uv.x += (hash(row + beat * 0.37) - 0.5) * 0.030 * step(0.972, hash(row + beat));
	float away = (texture(mask, clamp(uv, vec2(0.002), vec2(0.998))).r - 0.502) * 0.12;
	away = mix(min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)) - 0.02, away, cut);
	float inside = smoothstep(-0.003, 0.002, away);
	vec3 c = texture(art, uv).rgb;
	float form = pow(dot(c, vec3(0.32, 0.52, 0.16)), 1.35);
	float scan = 0.72 + 0.28 * sin(uv.y * 1250.0 - TIME * 5.0);
	scan = mix(0.72, scan, 1.0 - smoothstep(0.0015, 0.0045, fwidth(uv.y)));
	float edge = exp(-abs(away) / 0.0045) * cut;
	float glow = exp(min(away, 0.0) / 0.018) * (1.0 - inside) * cut;
	vec3 light = mix(TINT, vec3(1.0, 0.72, 0.66), smoothstep(0.55, 0.95, form) * 0.55);
	vec3 result = light * form * 0.95 * inside * scan * (0.92 + 0.08 * sin(uv.y * 34.0 - TIME * 2.2));
	result += TINT * (0.05 * inside + 0.75 * edge + 0.24 * glow);
	// Eyes and lamps that are red in the picture burn.
	result += vec3(1.0, 0.22, 0.16) * smoothstep(0.25, 0.55, c.r - max(c.g, c.b)) * 0.9 * inside;
	float fade = 1.0 - smoothstep(0.50, 0.80, uv.y);
	fade *= smoothstep(0.0, 0.13, UV.x) * smoothstep(0.0, 0.13, 1.0 - UV.x) * smoothstep(0.0, 0.015, UV.y);
	fade *= smoothstep(0.0, 0.10, arrive * 1.25 - (1.0 - uv.y) - 0.12 * hash(row));
	ALBEDO = result * strength * fade * (0.94 + 0.06 * sin(TIME * 13.0) * sin(TIME * 3.1));
	ALPHA = 1.0;
}
