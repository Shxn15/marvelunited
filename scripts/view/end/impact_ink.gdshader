shader_type canvas_item;
// One impact picture: a villain in ink on speed lines, black and white only. The three tones come
// from tools/make_villain_ink.py, the outline from tools/make_figure_masks.py.
// Lengths are in screen heights.
uniform sampler2D tones : filter_linear_mipmap, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform float aspect = 1.7778;
uniform vec3 light = vec3(0.984, 0.984, 0.965);
uniform vec3 ink = vec3(0.027, 0.024, 0.051);
uniform float seed;
uniform vec2 shake;
// Where the speed lines run to and how much room they leave.
uniform vec2 focus;
uniform float hole = 0.30;
// The head on the screen and in the picture, and the size of the whole picture.
uniform vec2 at;
uniform vec2 head;
uniform vec2 dim;
uniform float turn;
// Seen from below: whatever is lower is nearer.
uniform float low;
// Lines in front of the body start this far from the focus.
uniform float near = 9.0;
// 1: struck in two.
uniform float crack;
// Above 0 the strokes of the hero's banner run over the picture from the left.
uniform float sweep;

float h(float n) { return fract(sin(n * 127.1 + seed * 31.7) * 43758.5453); }

// Wedges that open towards the rim; r is the distance to the focus, a the angle (0 to 1).
float wedge(float r, float a, float n, float shift, float least, float start, float spread, float soft, float grow) {
	float cell = floor(a * n);
	float f = abs(fract(a * n) - 0.5) * 2.0;
	float w = h(cell + shift);
	float from = start + spread * h(cell * 1.7 + 9.0 + shift * 0.01);
	return w > least ? smoothstep(0.0, soft, (r - from) * grow * w - f * 0.30) : 0.0;
}

vec3 figure(vec2 uv, vec2 s) {
	vec3 t = texture(tones, uv).rgb;
	vec3 w = max(fwidth(t), vec3(0.04));
	t = smoothstep(vec3(0.5) - w, vec3(0.5) + w, t);
	vec2 g = s * 92.0;
	g.x += floor(g.y) * 0.5;
	float soft = max(fwidth(g.y), 0.03);
	float dots = 1.0 - smoothstep(0.30 - soft, 0.30 + soft, length(fract(g) - 0.5));
	vec3 c = mix(light, ink, (1.0 - t.g) * dots);
	return mix(c, ink, max(t.r, t.b));
}

void fragment() {
	vec2 s = UV * vec2(aspect, 1.0) - shake;
	vec2 q = s - focus;
	float r = length(q);
	float a = atan(q.y, q.x) / 6.28318 + 0.5;
	float lines = 0.0;
	for (int k = 0; k < 3; k++) {
		lines = max(lines, wedge(r, a, float(70 + k * 47), float(k) * 300.0, 0.42, hole, 0.42, 0.05, 0.88));
	}
	vec3 back = mix(light, ink, lines);
	vec3 c = back;

	vec2 p = s - at;
	p = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * p;
	vec2 m = p - vec2(-0.04, 0.375);
	float along = m.y * 0.8 - m.x * 0.6;
	float line = m.x * 0.8 + m.y * 0.6 - 0.06 - 0.06 * (abs(fract(along * 4.3) - 0.5) * 2.0 - 0.5) - 0.02 * (abs(fract(along * 13.0) - 0.5) * 2.0 - 0.5);
	p -= crack * vec2(0.8, 0.6) * sign(line) * 0.035;
	p /= max(0.35, 1.0 + low * p.y);
	vec2 uv = p / dim + head;
	float d = textureLod(mask, clamp(uv, 0.0, 1.0), 0.0).r - 0.5;
	vec3 body = figure(clamp(uv, 0.0, 1.0), s);
	if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
		float inside = smoothstep(-0.01, 0.01, d);
		c = mix(c, ink, smoothstep(-0.20, -0.17, d) * (1.0 - inside));
		c = mix(c, body, inside);
		// Where the picture itself ends in the figure, the lines eat into it: never a straight cut.
		vec3 cut = vec3(textureLod(mask, vec2(0.008, uv.y), 0.0).r, textureLod(mask, vec2(0.992, uv.y), 0.0).r, textureLod(mask, vec2(uv.x, 0.008), 0.0).r);
		cut = smoothstep(vec3(0.44), vec3(0.60), cut);
		vec3 way = vec3(uv.x * dim.x, (1.0 - uv.x) * dim.x, uv.y * dim.y);
		float eaten = 0.0;
		for (int k = 0; k < 2; k++) {
			float n = float(110 + k * 63);
			float f = abs(fract(a * n) - 0.5) * 2.0;
			vec3 e = ((0.02 + 0.16 * pow(h(floor(a * n) + 500.0 + float(k) * 91.0), 2.0)) * (1.0 - f) + 0.012) * cut - way;
			e = smoothstep(vec3(-0.004), vec3(0.004), e) * step(vec3(0.02), cut);
			eaten = max(eaten, max(e.x, max(e.y, e.z)));
		}
		c = mix(c, back, eaten);
	}
	c = mix(c, light, crack * (1.0 - smoothstep(0.018, 0.023, abs(line) - 0.02 * r)));
	c = mix(c, ink, crack * (1.0 - smoothstep(0.004, 0.007, abs(abs(line) - 0.018 - 0.02 * r))));
	for (int k = 0; k < 2; k++) {
		c = mix(c, ink, wedge(r, a, float(46 + k * 31), 900.0 + float(k) * 77.0, 0.40, near, 0.30, 0.03, 0.99));
	}

	float alpha = 1.0;
	if (sweep > 0.0) {
		float covered = 0.0;
		float tail = 0.0;
		for (int k = 0; k < 3; k++) {
			float n = float(8 + k * 15);
			float y = UV.y * n;
			float f = abs(fract(y) - 0.5) * 2.0;
			float tip = sweep * (0.74 + 0.38 * h(floor(y) + 40.0 + float(k) * 13.0));
			float on = smoothstep(0.0, 0.10, tip - UV.x - f * (k == 0 ? 0.16 : 0.42));
			covered = max(covered, on);
			tail = max(tail, on * (1.0 - smoothstep(0.10, 0.62, tip - UV.x)));
		}
		vec3 stroke = textureLod(paint, vec2(0.12 + 0.34 * fract(UV.x * 0.3), 0.5 * (0.30 + 0.40 * UV.y)), 1.0).rgb;
		float glow = clamp(dot(stroke, vec3(0.35, 0.45, 0.2)) * 1.5 + 0.45 * h(floor(UV.y * 120.0)) - 0.1, 0.0, 1.3);
		c = mix(c, vec3(0.09, 0.72, 0.95) * glow + vec3(0.5) * pow(glow, 4.0) * 0.6, covered);
		alpha = mix(1.0, tail, covered);
	}
	COLOR = vec4(c, alpha);
}
