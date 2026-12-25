shader_type spatial;
// A hero on the stage: solid, in the light of the table from below and of the opponent from the
// side. Where the picture ends, the figure comes apart in halftone dots of light.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// The outline of the figure; without one the whole picture is shown.
uniform sampler2D mask : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec3 lamp = vec3(0.10, 0.62, 1.0);
uniform vec3 foe = vec3(1.0, 0.06, 0.06);
// 0: not there yet, 1: all of it; it builds up from its foot. `flash`: light of the moment it came.
uniform float arrive = 1.0;
uniform float flash = 0.0;
// 1: in full light.
uniform float bright = 1.0;
uniform float grid = 58.0;
uniform float side_from = 0.078;
uniform float low_from = 0.17;
// The sheet is wider than the picture by this much on either side: there the dots fly on.
uniform float past = 0.12;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 at_all = vec2((UV.x - 0.5) * (1.0 + 2.0 * past) + 0.5, UV.y);
	float out_by = max(0.0, max(-at_all.x, at_all.x - 1.0));
	vec2 uv = vec2(clamp(at_all.x, 0.004, 0.996), clamp(at_all.y + out_by * 0.55, 0.002, 0.998));
	float m = texture(mask, clamp(uv, vec2(0.002), vec2(0.998))).r;
	float away = (m - 0.502) * 0.12;
	float inside = smoothstep(-0.0012, 0.0016, away);
	vec3 c = texture(art, uv).rgb;
	vec2 e = vec2(0.010, 0.0);
	vec2 to_in = vec2(texture(mask, uv + e.xy).r - texture(mask, uv - e.xy).r, (texture(mask, uv + e.yx).r - texture(mask, uv - e.yx).r) * 1.42);
	to_in = normalize(to_in + vec2(0.0001));
	// The picture itself ends at its border: no outline there.
	float border = min(min(at_all.x, 1.0 - at_all.x), min(uv.y, 1.0 - uv.y));
	float rim = (1.0 - smoothstep(0.002, 0.030, away)) * smoothstep(0.02, 0.09, border);
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	// The night takes a little from the side turned away; the table lights from below.
	vec3 r = c * 0.98;
	float below = smoothstep(0.45, 1.0, uv.y);
	r = mix(r, r * (lamp * 1.25 + 0.25) + lamp * 0.05, below * 0.55);
	float right = smoothstep(0.15, 0.95, -to_in.x);
	float left = smoothstep(0.15, 0.95, to_in.x);
	r += foe * rim * right * (0.55 + 0.8 * l) * 0.95;
	r += vec3(0.25, 0.75, 1.0) * rim * left * (0.35 + 0.6 * l) * 0.75;
	// Dark outline as on the figures of the match.
	r *= mix(mix(1.0, 0.10, smoothstep(0.02, 0.06, border)), 1.0, smoothstep(0.0, 0.0045, away));
	// Coming apart at the edges of the picture.
	float to_side = min(at_all.x, 1.0 - at_all.x);
	// No straight edge: tongues of light, longer and shorter ones, that lean upwards.
	float lean = at_all.y + (0.5 - abs(at_all.x - 0.5)) * 1.3;
	float torn = 0.5 + 0.24 * sin(lean * 19.0 + 1.1) + 0.16 * sin(lean * 43.0 + 4.0) + 0.10 * sin(lean * 97.0 + 2.0);
	to_side -= (torn - 0.25) * 0.120 * past / 0.20;
	float solid = min(min(smoothstep(-past * 0.92, side_from, to_side), smoothstep(0.0, 0.055, uv.y)), smoothstep(0.0, low_from, 1.0 - uv.y));
	solid *= smoothstep(0.0, 0.22, arrive * 1.25 - (1.0 - uv.y));
	vec2 g = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * (at_all * vec2(1.0, 1.42) * grid);
	// Farther out more and more of them are missing.
	solid *= 1.0 - step(0.0001, out_by) * step(hash(floor(g)), smoothstep(0.0, past, out_by) * 0.95);
	float at = length(fract(g) - 0.5) * 1.30;
	float seen = smoothstep(at - 0.10, at + 0.10, solid * 1.12);
	float burn = 1.0 - min(min(smoothstep(-0.02, side_from, to_side), smoothstep(0.0, 0.055, uv.y)), smoothstep(0.35, 0.98, smoothstep(0.0, low_from, 1.0 - uv.y)));
	r = mix(r, lamp * (0.55 + 1.1 * l) + 0.05, burn * 0.80);
	r = (r + (lamp * 0.8 + 0.15) * flash * (0.35 + l)) * bright;
	float halo = bright * exp(min(away, 0.0) / 0.012) * (1.0 - inside);
	ALBEDO = mix(mix(vec3(0.12, 0.55, 1.0), foe, smoothstep(-0.3, 0.3, -to_in.x)), r, inside);
	ALPHA = max(inside * seen, halo * 0.26 * smoothstep(0.02, 0.10, to_side) * smoothstep(0.0, 0.10, solid));
}
