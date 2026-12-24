shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// An arrow of light that points down at what can be chosen. It always stands upright before
// the camera: a bright edge, inside it fine lines that run to the tip, a soft glow around it.
uniform vec4 tint : source_color = vec4(1.0, 0.76, 0.24, 1.0);
// 0: not there. Above 1: lit up by the mouse or by the blow on the table.
uniform float strength = 0.0;
uniform float scan = 0.0;

// Half of the outline is enough, the arrow is symmetrical. Y points down as in UV. The wings
// are swept back a little.
const float STEM = 0.15;
const float WING = 0.52;
const float TOP = -0.70;
const float NECK = 0.02;
const float SWEEP = -0.13;
const float TIP = 0.70;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size.x, INV_VIEW_MATRIX[1] * size.y, INV_VIEW_MATRIX[2] * size.z, MODEL_MATRIX[3]);
}

float line(vec2 p, vec2 a, vec2 b) {
	vec2 e = b - a;
	vec2 w = p - a;
	return length(w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0));
}

// Distance to the outline, negative inside.
float arrow(vec2 p) {
	p.x = abs(p.x);
	float d = min(min(line(p, vec2(0.0, TOP), vec2(STEM, TOP)), line(p, vec2(STEM, TOP), vec2(STEM, NECK))),
		min(line(p, vec2(STEM, NECK), vec2(WING, SWEEP)), line(p, vec2(WING, SWEEP), vec2(0.0, TIP))));
	bool stem = p.y > TOP && p.y <= NECK && p.x < STEM;
	float back = mix(NECK, SWEEP, clamp((p.x - STEM) / (WING - STEM), 0.0, 1.0));
	bool head = p.y > back && p.x < WING * (TIP - p.y) / (TIP - SWEEP);
	return stem || head ? -d : d;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = arrow(p) - 0.035;
	float aa = fwidth(d);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float rim = inside * smoothstep(-0.075 - aa, -0.075 + aa, d);
	float down = clamp((p.y - TOP) / (TIP - TOP), 0.0, 1.0);
	float lines = 0.86 + 0.14 * sin((p.y * 8.0 - scan) * TAU);
	// A light runs through it from the stem to the tip.
	float ahead = (fract(scan * 0.22) * 1.9 - 0.4 - down) * 5.0;
	float wave = exp(-ahead * ahead);
	float glow = exp(-max(d, 0.0) * 8.0) * 0.55 * smoothstep(1.0, 0.8, max(abs(p.x), abs(p.y)));
	float lit = max(strength - 1.0, 0.0);
	// Dark just around it, so that it also stands out before a bright street.
	float edge = (1.0 - smoothstep(0.045, 0.045 + aa * 2.0, d)) * (1.0 - inside);
	vec3 fill = tint.rgb * mix(0.5 + 0.35 * min(lit, 1.0), 1.02, down) * lines + tint.rgb * 0.4 * wave;
	vec3 color = mix(fill, mix(tint.rgb, vec3(1.0), 0.36), rim);
	// Lighter below the mouse, but red must not turn pink.
	color = mix(color, vec3(1.0), 0.09 * lit * inside);
	ALBEDO = mix(mix(tint.rgb * (0.9 + 0.5 * lit), vec3(0.01, 0.03, 0.08), edge * 0.8), color * (1.0 + 0.35 * rim + 0.12 * lit), inside);
	ALPHA = clamp(max(max(inside * mix(0.8, 0.97, max(down, rim)), edge * 0.75), glow * (1.0 + lit)), 0.0, 1.0) * min(strength, 1.0);
}
