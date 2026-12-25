shader_type spatial;
render_mode unshaded, cull_back;
// The print of a solid card (CardSolid): round corners, a narrow rim, soft light of the lamp.
uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 dim;
uniform float radius = 0.15;
uniform vec3 rim;
// 0: no rim, otherwise its width.
uniform float line = 0.030;
uniform float lit = 0.0;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

float box(vec2 p, vec2 h, float r) {
	vec2 q = abs(p) - h + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	float d = -box(local.xy, dim * 0.5, radius);
	float w = fwidth(d);
	vec3 c = texture(face, crop.xy + UV * crop.zw).rgb * mix(0.88, 1.05, 1.0 - UV.y);
	c += vec3(0.11, 0.13, 0.15) * smoothstep(0.42, 0.0, abs(UV.x * 0.8 + UV.y * 0.45 - 0.42)) * 0.50;
	if (line > 0.0) {
		vec3 edge = mix(mix(rim, vec3(1.0), 0.45) * 0.92, rim * 1.05, lit);
		c = mix(c, c * 0.55, (1.0 - smoothstep(line, line + 0.05, d)) * 0.6);
		c = mix(c, edge, 1.0 - smoothstep(line - w * 0.5, line + w * 0.5, d));
	}
	ALBEDO = c;
}
