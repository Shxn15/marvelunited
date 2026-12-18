shader_type canvas_item;
render_mode unshaded;

// A card that leans towards the pointer. Inverse projection gives perspective
// correct UVs; a holographic band and a glare follow the tilt; the card casts
// a soft shadow inside its own rect.
uniform vec2 rect_size = vec2(200.0, 300.0);
uniform vec2 card_size = vec2(180.0, 270.0);
uniform vec2 tilt = vec2(0.0);
uniform float hover : hint_range(0.0, 1.0) = 0.0;
uniform float radius = 10.0;
uniform vec4 rim : source_color = vec4(1.0, 0.82, 0.32, 1.0);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 s = (UV - 0.5) * rect_size;
	float D = max(card_size.x, card_size.y) * 2.6;
	float ca = cos(tilt.x), sa = sin(tilt.x), cb = cos(tilt.y), sb = sin(tilt.y);
	vec3 ax = vec3(ca, 0.0, -sa);
	vec3 ay = vec3(sa * sb, cb, ca * sb);
	vec3 n = vec3(sa * cb, -sb, ca * cb);
	vec3 eye = vec3(0.0, 0.0, -D);
	vec3 dir = vec3(s, D);
	float t = -dot(n, eye) / dot(n, dir);
	vec3 p = eye + t * dir;
	vec2 local = vec2(dot(p, ax), dot(p, ay));
	vec2 uv = local / card_size + 0.5;
	float d = box(local, card_size * 0.5, radius);
	float inside = 1.0 - smoothstep(-0.8, 0.8, d);

	vec4 art = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	float shade = 0.9 + 0.1 * n.z + 0.18 * (n.y - n.x);
	vec3 col = art.rgb * shade;
	float band = uv.x * 0.9 + uv.y * 0.55 + tilt.x * 2.4 - tilt.y * 1.8;
	vec3 holo = 0.5 + 0.5 * cos(6.2831 * (band * 1.4 + vec3(0.0, 0.33, 0.67)));
	float lines = pow(0.5 + 0.5 * sin(band * 26.0), 8.0);
	float sweep = 1.0 - smoothstep(0.0, 0.22, abs(fract(band * 0.5) - 0.5));
	vec3 foil = holo * (0.10 + 0.30 * lines + 0.28 * sweep) * hover;
	vec2 g = vec2(0.5) + vec2(-tilt.x, tilt.y) * 1.8;
	float glare = (1.0 - smoothstep(0.0, 0.62, distance(uv, g))) * 0.32 * hover;
	col = 1.0 - (1.0 - col) * (1.0 - foil - vec3(glare));
	float edge = (1.0 - smoothstep(0.0, 2.5, abs(d + 1.5))) * hover;
	col = mix(col, rim.rgb, edge * 0.85);

	float sd = box(s - vec2(-tilt.x, tilt.y) * 22.0 - vec2(0.0, 8.0 + 8.0 * hover), card_size * 0.5, radius);
	float shadow = (1.0 - smoothstep(-8.0, 16.0 + 10.0 * hover, sd)) * (0.35 + 0.25 * hover);
	vec4 card = vec4(col * tint.rgb, tint.a);
	COLOR = mix(vec4(0.0, 0.0, 0.0, shadow * tint.a), card, inside * art.a);
}
