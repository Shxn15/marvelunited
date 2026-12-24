shader_type canvas_item;
// Frosted glass with cut corners. The frame is a hair line, only two corners carry the light
// lines, slashes and printed dots of the older windows (panel_dark, window_dark).
// The control is PAD larger than the window on every side, for the shadow.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 dim;
// Picture in the head of the window: its height (0: none) and the part of the picture it shows.
uniform sampler2D art : source_color, filter_linear_mipmap, repeat_disable;
uniform float head = 0.0;
uniform vec4 crop = vec4(0.06, 0.335, 0.88, 0.242);
uniform float corner = 24.0;
const float PAD = 40.0;
const vec3 SKY = vec3(0.50, 0.90, 1.0);

float shape(vec2 p) {
	vec2 q = abs(p - dim * 0.5) - dim * 0.5;
	float d = max(max(q.x, q.y), (corner - p.x - p.y) * 0.7071);
	return max(d, (p.x + p.y - dim.x - dim.y + corner) * 0.7071);
}

float line(vec2 p, vec2 a, vec2 b) {
	vec2 way = b - a;
	return length(p - a - way * clamp(dot(p - a, way) / dot(way, way), 0.0, 1.0));
}

// The light line around the upper left corner; the lower right one is the same turned round.
float bracket(vec2 p) {
	const float IN = 1.6;
	vec2 low = vec2(IN, corner + IN * 0.41);
	vec2 high = vec2(corner + IN * 0.41, IN);
	return min(line(p, low, high), min(line(p, high, vec2(corner + 88.0, IN)), line(p, low, vec2(IN, corner + 30.0))));
}

float bar(vec2 p) {
	return (1.0 - smoothstep(1.9, 2.6, abs(p.y - 3.4))) * smoothstep(corner + 6.0, corner + 10.0, p.x) * (1.0 - smoothstep(corner + 50.0, corner + 54.0, p.x));
}

float slashes(vec2 p) {
	float x = p.x + p.y * 0.45;
	float result = 0.0;
	for (int i = 0; i < 3; i++) {
		result = max(result, 1.0 - smoothstep(1.7, 2.5, abs(x - float(i) * 8.0)));
	}
	return result * (1.0 - smoothstep(3.6, 4.4, abs(p.y)));
}

void fragment() {
	vec2 p = UV * (dim + 2.0 * PAD) - PAD;
	vec2 uv = p / dim;
	float d = shape(p);
	float inside = 1.0 - smoothstep(-0.6, 0.6, d);
	vec3 behind = vec3(0.0);
	for (int i = 0; i < 20; i++) {
		float a = float(i) * 2.39996;
		behind += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a) * 1.77) * sqrt(float(i) / 20.0) * 0.016, 3.0).rgb;
	}
	vec3 c = mix(behind / 20.0 * 0.55, vec3(0.030, 0.055, 0.110), 0.74) + 0.020 * (1.0 - uv.y);
	if (head > 0.0) {
		vec3 picture = texture(art, crop.xy + clamp(vec2(uv.x, p.y / head), 0.0, 1.0) * crop.zw).rgb;
		// White skies step back, so that the lettering stays readable on every place.
		picture /= 1.0 + 0.75 * smoothstep(0.35, 1.0, dot(picture, vec3(0.3, 0.55, 0.15)));
		picture *= mix(0.44, 1.05, smoothstep(0.10, 0.80, uv.x));
		c = mix(c, picture, (1.0 - smoothstep(head * 0.45, head * 1.02, p.y)) * step(0.0, p.y));
	}
	vec2 from_end = dim - p;
	vec2 grid = p / 6.0;
	grid.x += floor(grid.y) * 0.5;
	c += vec3(0.064, 0.168, 0.248) * smoothstep(120.0, 20.0, length(from_end * vec2(1.0, 1.35))) * (1.0 - smoothstep(0.22, 0.32, length(fract(grid) - 0.5)));
	c += vec3(0.09, 0.15, 0.19) * smoothstep(1.3, 0.3, abs(d + 0.8));
	float light = min(bracket(p), bracket(from_end));
	c = mix(c, SKY * 1.05, 1.0 - smoothstep(0.75, 1.75, light));
	c += SKY * 0.20 * exp(-light / 5.0);
	c = mix(c, vec3(0.86, 0.99, 1.0), max(bar(p), bar(from_end)));
	c = mix(c, SKY, 0.9 * max(slashes(p - vec2(dim.x - 34.0, 13.0)), slashes(p - vec2(18.0, dim.y - 13.0))));
	float shadow = exp(-max(0.0, shape(p - vec2(0.0, 9.0))) / 13.0) * 0.55;
	COLOR = vec4(mix(vec3(0.0, 0.004, 0.02), c, inside), max(inside, shadow * (1.0 - inside)));
}
