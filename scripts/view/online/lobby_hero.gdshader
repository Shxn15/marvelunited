shader_type spatial;
// A hero that somebody only looks at: a blue projection. Taken, it becomes the figure itself.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
// 0: a picture without an outline of its own; the frame ends it.
uniform float cut = 1.0;
// 0: nothing, 1: all of it. It builds up from below in torn lines.
uniform float arrive = 1.0;
const vec3 TINT = vec3(0.021, 0.392, 1.0);
// The limits of the figure in stand_figure.gdshader: half the width of the picture and its slanted
// lower corners; its upper edge, the rounding there, and where the frame begins to narrow.
const vec3 CORNER = vec3(0.70, 0.44, 0.33);
const vec3 UPPER = vec3(2.03, 0.24, 1.50);
varying vec2 place;

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void vertex() {
	place = VERTEX.xy;
}

void fragment() {
	float away = (texture(mask, clamp(UV, vec2(0.002), vec2(0.998))).r - 0.502) * 0.12;
	away = mix(min(min(UV.x, 1.0 - UV.x), UV.y - 0.12), away, cut);
	vec2 past = vec2(abs(place.x), place.y) - vec2(CORNER.x, UPPER.x) + vec2(UPPER.y);
	float shape = UPPER.y - length(max(past, vec2(0.0)));
	vec2 lean = vec2(CORNER.z, CORNER.x - CORNER.y);
	float slant = dot(vec2(CORNER.x - abs(place.x), place.y - CORNER.z), lean) / length(lean);
	away = min(away, min(mix(1.0, shape, step(UPPER.z, place.y)), slant) / (2.0 * CORNER.x));
	float inside = smoothstep(-0.003, 0.002, away);
	float form = pow(dot(texture(art, UV).rgb, vec3(0.32, 0.54, 0.14)), 0.90);
	float seen = 1.0 - smoothstep(0.0025, 0.0075, fwidth(UV.y));
	float scan = 0.80 + 0.20 * sin(UV.y * 760.0 - TIME * 6.0) * seen;
	float edge = exp(-abs(away) / 0.0050);
	float glow = exp(min(away, 0.0) / 0.016) * (1.0 - inside);
	float sweep = exp(-abs(UV.y - fract(-TIME * 0.22) * 1.4 + 0.2) * 22.0);
	vec3 light = mix(TINT * 0.90, vec3(0.80, 0.97, 1.0), smoothstep(0.35, 0.95, form));
	vec3 result = light * (0.10 + form * 0.95) * scan + TINT * sweep * 0.35;
	ALBEDO = mix(result, vec3(0.62, 0.93, 1.0), edge * 0.85);
	float built = smoothstep(0.0, 0.10, arrive * 1.25 - (1.0 - UV.y) - 0.12 * hash(floor(UV.y * 90.0)));
	ALPHA = max(inside * 0.84, max(edge * 0.95, glow * 0.42)) * (1.0 - smoothstep(0.90, 1.0, UV.y) * 0.8) * built;
}
