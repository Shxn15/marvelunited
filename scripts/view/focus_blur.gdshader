shader_type canvas_item;
// Depth of field for the close view: everything outside of a shape on the screen gets softer
// the farther away it lies. The shape is the outline of the place in focus, in pixels.
uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 outline[16];
uniform int corners = 0;
uniform vec2 screen = vec2(1600.0, 900.0);
// Largest radius and the way to it, both as a part of the screen height.
uniform float radius = 0.008;
uniform float reach = 0.30;
uniform float amount = 0.0;
const int TAPS = 24;

float outside(vec2 p) {
	float near = 1e12;
	float side = 1.0;
	for (int i = 0, j = corners - 1; i < corners; j = i, i++) {
		vec2 e = outline[j] - outline[i];
		vec2 w = p - outline[i];
		vec2 away = w - e * clamp(dot(w, e) / max(dot(e, e), 0.0001), 0.0, 1.0);
		near = min(near, dot(away, away));
		bvec3 crossed = bvec3(p.y >= outline[i].y, p.y < outline[j].y, e.x * w.y > e.y * w.x);
		if (all(crossed) || all(not(crossed))) side = -side;
	}
	return side * sqrt(near);
}

void fragment() {
	float far = outside(SCREEN_UV * screen) / screen.y;
	float size = radius * amount * smoothstep(0.004, reach, far) * screen.y;
	vec3 color = textureLod(picture, SCREEN_UV, 0.0).rgb;
	if (size > 0.35) {
		// A round lens: samples on a spiral, each from a picture just soft enough to leave no gaps.
		float lod = max(0.0, log2(size * 0.42));
		vec3 sum = color;
		float weight = 1.0;
		for (int i = 0; i < TAPS; i++) {
			float turn = float(i) * 2.39996;
			vec2 at = vec2(cos(turn), sin(turn)) * sqrt((float(i) + 0.5) / float(TAPS)) * size;
			vec3 found = textureLod(picture, SCREEN_UV + at / screen, lod).rgb;
			// Lights open up like in a camera.
			float bright = 1.0 + 1.6 * smoothstep(0.55, 1.0, max(found.r, max(found.g, found.b)));
			sum += found * bright;
			weight += bright;
		}
		color = mix(color, sum / weight, smoothstep(0.35, 1.2, size));
	}
	COLOR = vec4(color, 1.0);
}
