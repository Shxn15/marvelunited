shader_type canvas_item;
// Speed lines over what lies behind, which is pulled along with them: on the way into the impact
// pictures they close in, on the way out they fly past the viewer. Lengths in screen heights.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float aspect = 1.7778;
uniform float seed;
// How near to the middle the lines come, and how many of them there are (0 to 1).
uniform float front = 1.0;
uniform float keep = 0.0;
// How far the picture behind is pulled outwards, and how bright it still is.
uniform float pull = 0.0;
uniform float bright = 1.0;
const vec3 SHEET = vec3(0.985, 0.985, 0.965);
const vec3 INK = vec3(0.027, 0.024, 0.05);

float h(float n) { return fract(sin(n * 127.1 + seed * 31.7) * 43758.5453); }

float wedge(float r, float a, float n, float shift, float from, float part) {
	float cell = floor(a * n);
	float w = h(cell + shift);
	float f = abs(fract(a * n) - 0.5 - (h(cell * 2.3 + shift) - 0.5) * 0.3) * 2.0;
	return w > 1.0 - part ? smoothstep(0.0, 0.06, (r - from - 0.45 * h(cell * 1.7 + shift + 5.0)) * 0.8 * w - f * 0.30) : 0.0;
}

void fragment() {
	vec2 q = (UV - 0.5) * vec2(aspect, 1.0);
	float r = length(q);
	float a = atan(q.y, q.x) / 6.28318 + 0.5;
	vec3 c = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		c += textureLod(screen, (SCREEN_UV - 0.5) / (1.0 + pull * float(i) / 12.0) + 0.5, 0.0).rgb;
	}
	c *= bright / 12.0;
	float paper = 0.0;
	float dark = 0.0;
	// Four exposures of moving lines.
	for (int i = 0; i < 4; i++) {
		float away = r / (1.0 + 0.045 * float(i));
		float one = 0.0;
		for (int k = 0; k < 2; k++) {
			one = max(one, wedge(away, a, float(90 + k * 60), 600.0 + float(k) * 200.0, front + 0.08, keep * 0.7));
		}
		paper += one * 0.25;
		one = 0.0;
		for (int k = 0; k < 3; k++) {
			one = max(one, wedge(away, a, float(70 + k * 47), float(k) * 200.0, front, keep));
		}
		dark += one * 0.25;
	}
	COLOR = vec4(mix(mix(c, SHEET, paper), INK, dark), 1.0);
}
