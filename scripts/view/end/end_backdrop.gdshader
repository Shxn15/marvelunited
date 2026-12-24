shader_type canvas_item;
// The table lies behind the end screen, soft and in the colour of the winner; streaks of wind in
// that colour race over it, away from his banner.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform bool villain = false;
uniform float aspect = 1.7778;
uniform float age = 0.0;
uniform float heat = 0.3;

float dice(float n) { return fract(sin(n * 127.1) * 43758.5453); }

void fragment() {
	vec3 c = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		float a = float(i) * 2.39996;
		c += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a) * 1.77) * sqrt(float(i) / 24.0) * 0.005, 2.0).rgb;
	}
	c /= 24.0;
	c = mix(vec3(dot(c, vec3(0.3, 0.5, 0.2))), c, 0.30);
	vec3 top = villain ? vec3(1.35, 0.30, 0.32) : vec3(0.35, 0.95, 1.35);
	vec3 bottom = villain ? vec3(0.75, 0.16, 0.26) : vec3(0.16, 0.42, 0.95);
	c *= mix(top, bottom, smoothstep(0.1, 1.0, UV.y));
	float v = smoothstep(1.15, 0.2, length((UV - vec2(0.5, 0.42)) * vec2(1.0, 0.9)));
	c = c * (0.30 + 0.95 * v) * (0.90 + 0.35 * heat) + (villain ? vec3(0.045, 0.0, 0.018) : vec3(0.0, 0.018, 0.05));
	vec2 p = UV * vec2(aspect, 1.0);
	p.x = (villain ? -p.x : p.x) - p.y * 0.2;
	float wind = 0.0;
	for (int k = 0; k < 3; k++) {
		float lanes = 19.0 + 17.0 * float(k);
		float lane = floor(p.y * lanes) + 60.0 * float(k);
		float run = fract(p.x * 0.42 - age * (0.22 + 0.50 * dice(lane + 0.5)) + dice(lane * 1.7));
		float across = 1.0 - 2.0 * abs(fract(p.y * lanes) - 0.5);
		wind += step(0.55, dice(lane * 3.3)) * smoothstep(0.45, 0.96, run) * (1.0 - smoothstep(0.96, 1.0, run)) * smoothstep(0.25, 1.0, across) * (0.5 - 0.11 * float(k));
	}
	c += (villain ? vec3(1.0, 0.24, 0.16) : vec3(0.12, 0.72, 1.0)) * wind * 0.42;
	COLOR = vec4(c, COLOR.a);
}
