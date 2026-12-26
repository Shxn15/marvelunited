// A picture on the wall of the gallery, behind glass. In the dark it is a print in the colour of the
// night, in the light it has its own colours. With MIRROR it is the one seen in the table.
uniform sampler2D art : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
// The part of the picture that is shown: from, size.
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);
// Its size in pixels of the canvas, without the room for its glow.
uniform vec2 dim = vec2(93.0, 122.0);
// Cut corners as on all keys, or round ones as on cards.
uniform float cut = 9.0;
uniform float rounded = 0.0;
// How much of its own colours, and whether it is the one that is looked at.
uniform float light = 1.0;
uniform float lit = 0.0;
// 0: gone.
uniform float fade = 1.0;
uniform vec3 glow_of = vec3(1.0, 0.62, 0.12);
uniform vec3 night = vec3(0.10, 0.30, 0.78);
uniform vec3 pale = vec3(0.50, 0.75, 1.0);
uniform vec3 rim_dark = vec3(0.10, 0.42, 0.75);
uniform vec3 rim_light = vec3(0.45, 0.86, 1.0);
// 1: the picture brings its own frame and glass.
uniform float bare = 0.0;
// Radius of the table.
uniform float table = 14.7;
const float PAD = 22.0;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float shape(vec2 p) {
	vec2 q = abs(p - dim * 0.5) - dim * 0.5;
	float square = max(max(q.x, q.y), max((cut - p.x - p.y) * 0.7071, (p.x + p.y - dim.x - dim.y + cut) * 0.7071));
	vec2 r = q + rounded;
	float soft = length(max(r, vec2(0.0))) + min(max(r.x, r.y), 0.0) - rounded;
	return mix(square, soft, step(0.5, rounded));
}

void fragment() {
	vec2 p = (UV - 0.5) * (dim + 2.0 * PAD) + dim * 0.5;
	float d = shape(p);
	float soft = max(fwidth(p.x), fwidth(p.y)) * 0.75;
	float a = 1.0 - smoothstep(-soft, soft, d);
	vec2 at = part.xy + part.zw * clamp(p / dim, vec2(0.0), vec2(1.0));
	vec4 own = texture(art, at);
	vec3 c = own.rgb;
#ifdef MIRROR
	c = textureLod(art, at, 3.6).rgb;
#endif
	float grey = dot(c, vec3(0.32, 0.52, 0.16));
	vec3 dark = night * (0.020 + 0.62 * pow(grey, 0.9)) + pale * 0.18 * grey * grey;
	vec3 r = mix(dark, c, smoothstep(0.0, 1.0, light));
	r *= mix(1.0, 0.80, smoothstep(0.55, 1.0, p.y / dim.y));
	// The glass in front of it.
	float shine = 1.0 - smoothstep(-0.6, 0.6, p.x + p.y * 0.72 - dim.x * 0.86);
	r += vec3(0.55, 0.80, 1.0) * shine * (0.012 + 0.045 * light) * (1.0 - p.y / dim.y);
	vec3 line = mix(rim_dark, rim_light, light);
	r = mix(r, line, (1.0 - smoothstep(0.6, 1.7, abs(d + 0.9))) * mix(0.55, 0.85, light) * (1.0 - lit));
	r = mix(r, glow_of * 1.25 + vec3(0.12), (1.0 - smoothstep(1.4, 2.8, abs(d + 1.6))) * lit);
	float halo = exp(-max(0.0, d) / 6.5) * lit;
	float shadow = exp(-max(0.0, shape(p - vec2(0.0, 4.0))) / 7.0) * 0.55;
	ALBEDO = mix(mix(vec3(0.0, 0.002, 0.010), glow_of, clamp(halo * 1.8, 0.0, 1.0)), r, a);
	float seen = max(a, max(shadow, halo * 0.85));
	if (bare > 0.5) {
		vec2 q = abs(p - dim * 0.5) - dim * 0.5;
		a = own.a * (1.0 - smoothstep(-soft, soft, max(q.x, q.y)));
		ALBEDO = own.rgb / max(own.a, 0.01);
		seen = a;
	}
#ifdef MIRROR
	vec3 way = place - CAMERA_POSITION_WORLD;
	vec3 hit = CAMERA_POSITION_WORLD + way * (CAMERA_POSITION_WORLD.y / -way.y);
	float inside = 1.0 - smoothstep(table - 0.10, table, length(hit.xz));
	// Nearer to the eye the table swallows it.
	seen = a * inside * 0.60 * (0.25 + 0.75 * light) * (1.0 - smoothstep(-13.0, 6.0, hit.z));
#endif
	ALPHA = seen * fade;
}
