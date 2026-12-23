shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// A hit in light (HoloHit): one slim cut through the enemy, a short second one across it and
// a few sparks. Faces the camera and is no wider than a figure. `soft` leaves out the cut.
uniform vec4 tint : source_color = vec4(0.24, 0.6, 1.0, 1.0);
uniform float age = 0.0;
uniform float turn = 0.6;
uniform float soft = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

float blade(vec2 p, float angle, float reach, float thick) {
	vec2 way = vec2(cos(angle), sin(angle));
	float along = abs(dot(p, way)) / max(reach, 0.001);
	float across = dot(p, vec2(-way.y, way.x));
	float width = thick * max(0.0, 1.0 - along * along);
	return along < 1.0 ? exp(-across * across / (width * width + 0.00002)) : 0.0;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	float quick = 1.0 - pow(max(1.0 - age / 0.3, 0.0), 3.0);
	float left = 1.0 - smoothstep(0.16, 0.62, age);
	float cut = blade(p, turn, 0.97 * quick, 0.105 * left);
	cut = max(cut, blade(p, turn + 1.75, 0.5 * quick, 0.08 * left)) * (1.0 - soft);
	float heart = exp(-dot(p, p) * mix(46.0, 90.0, soft)) * (1.0 - smoothstep(0.0, 0.42, age));
	float halo = exp(-dot(p, p) * 5.0) * 0.8 * (1.0 - smoothstep(0.0, 0.5, age));
	float sparks = 0.0;
	for (int i = 0; i < 12; i++) {
		float n = float(i);
		float pace = 0.55 + 0.45 * fract(sin(n * 12.99) * 43758.5);
		float angle = 6.2832 * (n + 0.6 * fract(sin(n * 78.2) * 913.7)) / 12.0;
		vec2 way = vec2(cos(angle), sin(angle));
		float gone = clamp(age * (1.1 + 0.5 * pace), 0.0, 1.0);
		float far = 0.16 + 0.74 * pace * (1.0 - pow(max(1.0 - gone, 0.0), 2.6));
		vec2 at = way * far + vec2(0.0, mix(-0.30, 0.22, soft) * gone * gone);
		vec2 off = p - at;
		float along = dot(off, way);
		float across = dot(off, vec2(-way.y, way.x));
		float tail = 0.085 * (1.0 - gone) + 0.012;
		sparks = max(sparks, exp(-along * along / (tail * tail) - across * across / 0.00022) * (1.0 - gone));
	}
	float white = clamp(cut * cut * cut * cut + heart + sparks * 0.55, 0.0, 1.0);
	ALBEDO = mix(tint.rgb, vec3(1.0), white) * (1.0 + 0.5 * white);
	ALPHA = clamp(max(max(cut, heart), max(sparks, halo * (1.0 - soft * 0.5))), 0.0, 1.0);
}
