shader_type spatial;
// Mist: soft puffs, thick below, torn above.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint = vec3(0.30, 0.006, 0.014);
uniform vec3 glow = vec3(0.9, 0.03, 0.04);
uniform float thick = 0.8;
uniform vec2 size_in = vec2(5.0, 1.6);
uniform float seed = 0.0;
uniform float top = 0.5;
// So much of it fades out below.
uniform float foot = 0.0;
uniform float strength = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float r = 0.0;
	for (int i = 0; i < 4; i++) {
		r += a * noise(p);
		p = p * 2.03 + 17.0;
		a *= 0.5;
	}
	return r;
}

void fragment() {
	vec2 p = UV * size_in + vec2(TIME * 0.05, 0.0);
	vec2 bend = vec2(fbm(p + 3.0), fbm(p + 9.0)) - 0.5;
	float puff = fbm(p + bend * 1.5);
	float up = 1.0 - UV.y;
	float a = smoothstep(top + 0.45 * (puff - 0.35), 0.0, up) * smoothstep(0.22, 0.62, puff + 0.25 * (1.0 - up));
	a *= smoothstep(0.0, foot + 0.001, up + (puff - 0.5) * 0.3 * step(0.01, foot));
	a *= smoothstep(0.0, 0.18, UV.x) * smoothstep(0.0, 0.18, 1.0 - UV.x) * smoothstep(0.0, 0.10, UV.y + 0.02);
	ALBEDO = mix(tint, glow, smoothstep(0.50, 0.80, puff) * 0.55);
	ALPHA = clamp(a * thick, 0.0, 1.0) * strength;
}
