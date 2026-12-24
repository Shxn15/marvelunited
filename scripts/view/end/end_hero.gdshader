shader_type canvas_item;
// A hero cut out of the portrait (tools/make_figure_masks.py) in a slanted bay: the head stands
// out above it. Shadows are printed as dots, the light comes from the winner's side.
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
uniform bool villain = false;
// Picture and bay on the canvas; the control is PAD larger than the picture on every side.
uniform vec2 at;
uniform vec2 dim;
uniform vec4 bay;
uniform float slant = 0.2;
// Knocked out: hardly any colour left.
uniform float out_cold = 0.0;
const float PAD = 14.0;

void fragment() {
	vec2 pad = vec2(PAD) / dim;
	vec2 uv = UV * (1.0 + 2.0 * pad) - pad;
	float d = (texture(mask, clamp(uv, 0.002, 0.998)).r - 0.502) * 0.12 * dim.x;
	d -= max(0.0, -uv.y) * dim.y;
	// Where the picture itself ends above the bay, the corners are round.
	vec2 q = max(vec2(abs(uv.x - 0.5) * dim.x - dim.x * 0.5 + 70.0, 70.0 - uv.y * dim.y), vec2(0.0));
	if (uv.y < 0.35) {
		d = min(d, 66.0 - length(q));
	}
	vec2 grad = vec2(dFdx(d), dFdy(d));
	grad /= max(length(grad), 0.0001);
	float a = smoothstep(-6.8, -5.2, d);
	vec2 s = at + UV * (dim + 2.0 * PAD) - PAD;
	float xl = bay.x + (bay.y + bay.w - s.y) * slant;
	float xr = xl + bay.z;
	float below = smoothstep(bay.y - 2.0, bay.y + 2.0, s.y);
	float sides = smoothstep(0.0, 1.5, s.x - xl - 5.0) * smoothstep(0.0, 1.5, xr - s.x);
	a *= mix(smoothstep(-34.0, -30.0, s.x - xl) * smoothstep(-34.0, -30.0, xr - s.x), sides, below);
	a *= 1.0 - smoothstep(bay.y + bay.w - 4.0, bay.y + bay.w - 2.5, s.y);
	vec3 c = texture(TEXTURE, clamp(uv, 0.0, 1.0)).rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, (villain ? 0.78 : 1.06) * (1.0 - 0.8 * out_cold));
	float deep = smoothstep(0.30, 1.0, uv.y);
	c *= villain ? mix(vec3(1.12, 0.92, 0.88), vec3(0.62, 0.20, 0.24), deep) : mix(vec3(1.06, 1.08, 1.10), vec3(0.40, 0.52, 0.74), deep);
	c *= 1.0 - 0.22 * out_cold;
	vec2 g = s / 6.0;
	g.x += floor(g.y) * 0.5;
	float shade = clamp(smoothstep(0.42, -0.05, uv.x) * 0.55 + smoothstep(0.55, 1.0, uv.y) * 0.62, 0.0, 1.0);
	c = mix(c, c * (villain ? vec3(0.34, 0.16, 0.24) : vec3(0.15, 0.24, 0.40)), (1.0 - smoothstep(-0.05, 0.05, length(fract(g) - 0.5) - 0.52 * shade)) * 0.75);
	float face = max(0.0, dot(-grad, normalize(villain ? vec2(0.8, -0.7) : vec2(0.6, -0.85)))) * (1.0 - out_cold);
	c += (villain ? vec3(1.0, 0.42, 0.22) : vec3(0.15, 0.80, 1.0)) * pow(face, 1.2) * smoothstep(15.0, 2.0, d) * 1.15;
	c += (villain ? vec3(1.0, 0.72, 0.50) : vec3(0.75, 0.95, 1.0)) * pow(face, 1.5) * smoothstep(5.0, 1.0, d) * 0.7;
	c = mix(villain ? vec3(0.055, 0.008, 0.022) : vec3(0.008, 0.022, 0.060), c, smoothstep(-0.8, 0.8, d));
	COLOR = vec4(c, a) * COLOR;
}
