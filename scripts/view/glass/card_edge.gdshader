shader_type spatial;
render_mode unshaded, cull_disabled;
// The cut edges of a stack of cards: warm paper, a fine seam below every card, darker near
// the table.
uniform float deep = 0.05;
uniform float height = 0.05;
varying vec3 side;
varying float z;

void vertex() {
	side = NORMAL;
	z = -VERTEX.z;
}

float h(float n) {
	return fract(sin(n * 91.3) * 43758.5);
}

void fragment() {
	vec3 k = normalize(side);
	float light = 0.60 + 0.36 * max(0.0, dot(k, normalize(vec3(-0.45, -0.80, 0.0)))) + 0.10 * max(0.0, -k.x);
	float n = z / deep;
	float w = min(fwidth(n), 1.0);
	vec3 c = vec3(0.93, 0.91, 0.87) * (0.95 + 0.08 * h(floor(n))) * light;
	c *= mix(1.0, 0.50, smoothstep(0.62 - w * 0.5, 0.86 + w * 0.3, fract(n)) * 0.85 * (1.0 - 0.5 * w));
	c *= mix(0.62, 1.0, smoothstep(0.0, 0.32, height - z));
	ALBEDO = c;
}
