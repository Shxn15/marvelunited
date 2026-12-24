shader_type canvas_item;
// A hero cut out of the portrait (tools/make_figure_masks.py) in a slanted bay: the head stands
// out above it, the sides of the bay go on above it. No printed dots here, the portraits have
// their own grain. The light comes from the winner's side and burns with his flames.
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
uniform bool villain = false;
// Picture and bay on the canvas; the control is PAD larger than the picture on every side.
uniform vec2 at;
uniform vec2 dim;
uniform vec4 bay;
uniform float slant = 0.2;
// Knocked out: hardly any colour left.
uniform float out_cold = 0.0;
uniform float heat = 0.3;
// Below this height the body leans along the bay, so that the picture always fills it.
uniform float neck;
const float PAD = 64.0;
varying float shown;

void vertex() {
	shown = COLOR.a;
}

void fragment() {
	vec2 s = at + UV * (dim + 2.0 * PAD) - PAD;
	vec2 uv = (s - at + vec2(max(0.0, s.y - neck) * slant, 0.0)) / dim;
	float xl = bay.x + (bay.y + bay.w - s.y) * slant;
	float xr = xl + bay.z;
	float above = 1.0 - smoothstep(bay.y - 1.0, bay.y + 1.0, s.y);
	float d = (texture(mask, clamp(uv, 0.002, 0.998)).r - 0.502) * 0.12 * dim.x;
	d -= max(0.0, -uv.y) * dim.y;
	vec2 grad = vec2(dFdx(d), dFdy(d));
	grad /= max(length(grad), 0.0001);
	// Above the bay the figure ends in a drawn line where the bay's sides would go on, and is
	// round where the picture itself ends.
	vec2 q = max(vec2(abs(uv.x - 0.5) * dim.x - dim.x * 0.5 + 70.0, 70.0 - uv.y * dim.y), vec2(0.0));
	d = mix(d, min(min(d, 66.0 - length(q)), min(s.x - xl - 6.0, xr - s.x - 6.0)), above);
	float a = smoothstep(-6.8, -5.2, d);
	a *= mix(smoothstep(0.0, 1.5, s.x - xl - 5.0) * smoothstep(0.0, 1.5, xr - s.x), 1.0, above);
	a *= 1.0 - smoothstep(bay.y + bay.w - 4.0, bay.y + bay.w - 2.5, s.y);
	vec3 c = texture(TEXTURE, clamp(uv, 0.0, 1.0)).rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, (villain ? 0.86 : 1.06) * (1.0 - 0.8 * out_cold));
	// Down into the bay it gets dark in the colour of the plate, from the head to the feet.
	float deep = smoothstep(bay.y + bay.w * 0.30, bay.y + bay.w * 1.02, s.y);
	c *= villain ? mix(vec3(1.10, 0.95, 0.92), vec3(0.42, 0.13, 0.17), deep) : mix(vec3(1.06, 1.08, 1.10), vec3(0.20, 0.33, 0.56), deep);
	c *= 1.0 - 0.22 * out_cold;
	c *= 1.0 - 0.30 * smoothstep(0.45, 0.0, (s.x - xl) / bay.z);
	float face = max(0.0, dot(-grad, normalize(villain ? vec2(0.8, -0.7) : vec2(0.6, -0.85)))) * (1.0 - out_cold) * (0.55 + 1.5 * heat);
	c += (villain ? vec3(1.0, 0.42, 0.22) : vec3(0.15, 0.80, 1.0)) * pow(face, 1.2) * smoothstep(17.0, 2.0, d) * 1.1;
	c += (villain ? vec3(1.0, 0.72, 0.50) : vec3(0.75, 0.95, 1.0)) * pow(face, 1.5) * smoothstep(5.0, 1.0, d) * 0.7;
	c = mix(villain ? vec3(0.055, 0.008, 0.022) : vec3(0.008, 0.022, 0.060), c, smoothstep(-0.8, 0.8, d));
	COLOR = vec4(c, a * shown);
}
