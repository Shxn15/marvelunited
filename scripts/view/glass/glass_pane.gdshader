shader_type canvas_item;
// Dark glass without a look at the table behind it: the rail, the plates and buttons of the
// match. Cut corners and a light line at two of them, as on the windows (glass_window). A
// picture may melt into it. The control is PAD larger than the glass on every side.
uniform vec2 dim;
uniform float corner = 18.0;
uniform float reach = 60.0;
uniform vec3 light = vec3(0.50, 0.90, 1.0);
uniform vec3 body = vec3(0.022, 0.044, 0.088);
uniform float solid = 0.90;
// Picture: its place in the glass (left, top, width, height), where it begins and ends to fade.
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 place = vec4(0.0);
uniform vec2 fade_right = vec2(1000.0, 1001.0);
uniform vec2 fade_left = vec2(-2.0, -1.0);
uniform vec2 fade_foot = vec2(1000.0, 1001.0);
const float PAD = 30.0;

float shape(vec2 p) {
	vec2 q = abs(p - dim * 0.5) - dim * 0.5;
	float d = max(max(q.x, q.y), (corner - p.x - p.y) * 0.7071);
	return max(d, (p.x + p.y - dim.x - dim.y + corner) * 0.7071);
}

float line(vec2 p, vec2 a, vec2 b) {
	vec2 way = b - a;
	return length(p - a - way * clamp(dot(p - a, way) / dot(way, way), 0.0, 1.0));
}

float bracket(vec2 p) {
	vec2 low = vec2(1.4, corner + 0.6);
	vec2 high = vec2(corner + 0.6, 1.4);
	return min(line(p, low, high), min(line(p, high, vec2(corner + reach, 1.4)), line(p, low, vec2(1.4, corner + reach * 0.30))));
}

void fragment() {
	vec2 p = UV * (dim + 2.0 * PAD) - PAD;
	float d = shape(p);
	float a = 1.0 - smoothstep(-0.6, 0.6, d);
	vec3 c = body + 0.020 * (1.0 - p.y / dim.y);
	float o = solid;
	if (place.z > 0.0) {
		vec2 uv = (p - place.xy) / place.zw;
		float m = 1.0 - smoothstep(fade_right.x, fade_right.y, p.x + (p.y - dim.y * 0.5) * 0.20);
		m *= smoothstep(fade_left.x, fade_left.y, p.x - (dim.y * 0.5 - p.y) * 0.20) * (1.0 - smoothstep(fade_foot.x, fade_foot.y, p.y));
		m *= step(0.0, uv.x) * step(uv.x, 1.0) * step(uv.y, 1.0);
		c = mix(c, texture(art, clamp(uv, 0.0, 1.0)).rgb, m);
		o = mix(o, 1.0, m);
	}
	c = mix(c, light * 0.55 + 0.02, (1.0 - smoothstep(0.35, 1.15, abs(d + 0.7))) * 0.60);
	if (reach > 0.0) {
		float l = min(bracket(p), bracket(dim - p));
		c = mix(c, light * 1.02 + 0.06, 1.0 - smoothstep(0.75, 1.65, l));
		c += light * 0.20 * exp(-l / 5.0);
	}
	float shadow = exp(-max(0.0, shape(p - vec2(0.0, 6.0))) / 9.0) * 0.55;
	COLOR = vec4(mix(vec3(0.0, 0.004, 0.02), c, a), max(a * o, shadow * (1.0 - a))) * COLOR;
}
