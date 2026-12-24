shader_type canvas_item;
// The table lies behind the end screen, soft and in the colour of the winner.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform bool villain = false;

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
	COLOR = vec4(c * (0.30 + 0.95 * v) + (villain ? vec3(0.045, 0.0, 0.018) : vec3(0.0, 0.018, 0.05)), COLOR.a);
}
