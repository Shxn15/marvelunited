// A card as a stiff sheet of paper in true perspective: rounded corners, front and back,
// soft shadow, bright rim. A shimmer (foil_*.gdshader) first defines
//     vec3 foil(vec2 at, vec2 tilt, vec3 ink)
// and then includes this file. `at` runs from 0 to 1 over the card, `tilt` is its lean in
// radians, `ink` the print below. The result is the light that lies on the print.

// The drawn rect and the card in its middle, in pixels of the node.
uniform vec2 quad = vec2(288.0, 368.0);
uniform vec2 card = vec2(192.0, 272.0);
// Height of the complete print. A card at rest in the hand is lower: it shows a part of
// the picture above the action strip and unfolds from 0 to 1 when it is raised.
uniform float whole = 272.0;
uniform float unfolded = 1.0;
// How far away the eye is.
uniform float eye = 707.0;
// The print brings its own shape (its alpha, premultiplied) instead of the round corners.
uniform bool cut_out = false;
// Radians around the upright axis. Beyond a quarter turn the back shows.
uniform float turn = 0.0;
// Radians: x around the upright axis, y around the level one.
uniform vec2 lean = vec2(0.0);
uniform float radius = 9.0;
// 0 lies in the hand, 1 is held up: the shadow falls farther and softer.
uniform float lift = 0.0;
uniform float shadow = 1.0;
uniform float rim = 0.0;
uniform float rim_width = 2.0;
uniform float glow = 1.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.78, 1.0);
uniform float shine = 0.0;
// The lamp mirrored in the card while it turns over.
uniform float gleam = 0.0;
uniform bool has_front = true;
uniform bool has_back = false;
uniform sampler2D back : source_color, repeat_disable, filter_linear_mipmap;
// Position and size of the used part of the back picture.
uniform vec4 back_crop = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 back_color : source_color = vec4(0.1, 0.2, 0.35, 1.0);
uniform vec4 back_edge : source_color = vec4(0.5, 0.7, 0.9, 1.0);

// The printed action strip begins here; the cut-out of the picture at rest here.
const float STRIP = 0.79;
const float CUT = 0.155;
// Mipmaps are taken a little sharper than usual, for the small print.
const float SHARP = 0.7;
const vec3 LAMP = vec3(-0.45, -0.7, -1.3);

varying vec4 tint;

float outline(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void vertex() {
	tint = COLOR;
}

void fragment() {
	// The eye stands in front of the middle; each pixel looks for its place on the card.
	vec2 spot = (UV - 0.5) * quad;
	float far = eye;
	float a = turn + lean.x;
	float b = lean.y;
	vec3 across = vec3(cos(a), 0.0, -sin(a));
	vec3 down = vec3(sin(a) * sin(b), cos(b), cos(a) * sin(b));
	vec3 n = vec3(sin(a) * cos(b), -sin(b), cos(a) * cos(b));
	vec3 ray = vec3(spot, far);
	float facing = dot(n, ray);
	facing = abs(facing) < 0.001 ? 0.001 : facing;
	float reach = n.z * far / facing;
	vec3 hit = vec3(0.0, 0.0, -far) + reach * ray;
	vec2 at = vec2(dot(hit, across), dot(hit, down));
	float d = outline(at, card * 0.5, radius);
	float soft = max(fwidth(d), 0.0001);
	float inside = clamp(0.5 - d / soft, 0.0, 1.0) * step(0.0, reach);

	vec2 place = at / card + 0.5;
	float row = at.y + card.y * 0.5;
	vec2 even = vec2(place.x, row / whole);
	vec2 gx = dFdx(even) * SHARP;
	vec2 gy = dFdy(even) * SHARP;
	bool front = facing > 0.0;
	vec3 ink;
	float paper = 1.0;
	if (front && has_front) {
		float head = card.y - (1.0 - STRIP) * whole;
		float v = row < head ? even.y + (1.0 - unfolded) * CUT : STRIP + (row - head) / whole;
		vec4 print = textureGrad(TEXTURE, clamp(vec2(place.x, v), vec2(0.0), vec2(1.0)), gx, gy);
		ink = cut_out ? print.rgb / max(print.a, 0.001) : print.rgb;
		if (cut_out) paper = print.a;
	} else {
		ink = back_color.rgb;
		if (has_back) {
			vec2 seen = clamp(vec2(front ? place.x : 1.0 - place.x, even.y), vec2(0.0), vec2(1.0));
			vec4 cover = textureGrad(back, back_crop.xy + seen * back_crop.zw, gx * back_crop.zw, gy * back_crop.zw);
			ink = mix(ink, cover.rgb, cover.a);
		}
		ink = mix(ink, back_edge.rgb, clamp(0.5 + (d + card.x * 0.022) / soft, 0.0, 1.0));
	}

	vec3 up = front ? -n : n;
	float lit = dot(up, LAMP) / -LAMP.z;
	ink *= clamp(mix(1.0, lit, 0.5), 0.45, 1.2);
	// The lamp's reflection wanders across the card while it turns over, and is gone
	// before the card lies flat to the eye.
	float turned = acos(clamp(abs(n.z), 0.0, 1.0)) / 1.5708;
	float band = place.x - 0.5 + 0.4 * (place.y - 0.5) - (1.7 * turned - 0.85);
	float flash = (exp(-band * band * 30.0) + 0.35 * exp(-band * band * 5.0)) * smoothstep(0.03, 0.16, turned) * gleam;
	vec3 light = vec3(1.0, 0.97, 0.9) * flash;
	if (front && shine > 0.0) {
		light += foil(place, lean, ink) * shine;
	}
	ink = 1.0 - (1.0 - ink) * (1.0 - clamp(light, 0.0, 1.0));
	// The cut edge of the paper catches a little light, so that cards in a fan stay apart.
	if (!cut_out) ink = mix(ink, vec3(1.0, 0.98, 0.93), 0.3 * (1.0 - smoothstep(0.4, 1.5, abs(d + 0.5))));
	ink = mix(ink, rim_color.rgb, rim * (1.0 - smoothstep(rim_width - 0.6, rim_width + 0.6, -d)));
	// Seen from the side only the thickness of the paper is left.
	float side = (1.0 - smoothstep(0.5, 1.4, abs(spot.x))) * (1.0 - smoothstep(0.015, 0.05, abs(cos(a))))
			* step(abs(spot.y), card.y * 0.5 - radius * 0.5);
	ink = mix(ink, vec3(0.93, 0.91, 0.86), side * (1.0 - inside));
	inside = max(inside * paper, side);

	float fall = clamp(lift, 0.0, 1.5);
	vec2 cast = card * 0.5 * vec2(max(abs(cos(a)), 0.05), 1.0);
	float below = outline(spot - vec2(0.0, 2.0 + 10.0 * fall), cast, min(radius, cast.x));
	float dark = (1.0 - smoothstep(-3.0 - 5.0 * fall, 9.0 + 15.0 * fall, below)) * (0.6 - 0.14 * fall) * shadow;
	float halo = exp(-max(d, 0.0) / 4.5) * rim * glow * step(0.0, reach);
	float under = clamp(halo + dark * (1.0 - halo), 0.0, 1.0);
	float alpha = inside + under * (1.0 - inside);
	vec3 around = rim_color.rgb * halo / max(under, 0.0001);
	vec3 result = (ink * inside + around * under * (1.0 - inside)) / max(alpha, 0.0001);
	COLOR = vec4(result * tint.rgb, alpha * tint.a);
}
