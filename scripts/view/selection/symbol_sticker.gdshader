shader_type canvas_item;
// A symbol from the log with a soft shadow below it. The picture is smaller than its sheet.
uniform float pad = 0.16;
uniform float bright = 1.0;

void fragment() {
	vec2 uv = (UV - 0.5) * (1.0 + 2.0 * pad) + 0.5;
	vec2 near = clamp(uv, vec2(0.0), vec2(1.0));
	vec4 c = texture(TEXTURE, near) * step(length(uv - near), 0.0001);
	vec2 low = uv - vec2(0.0, 0.045);
	vec2 close = clamp(low, vec2(0.03), vec2(0.97));
	float shadow = textureLod(TEXTURE, close, 3.0).a * (1.0 - smoothstep(0.0, 0.13, length(low - close))) * 0.72;
	COLOR = vec4(mix(vec3(0.0, 0.004, 0.02), c.rgb * bright, c.a), max(c.a, shadow)) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
