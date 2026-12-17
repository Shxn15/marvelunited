shader_type canvas_item;
render_mode unshaded;

// A 320 × 456 card in a slightly larger viewport. Inverse projection gives
// perspective-correct UVs even at the corners, without a second 3D viewport.
uniform float yaw = -12.0;
uniform float reveal = 0.0;
uniform float lock_in = 0.0;
uniform bool selected = false;
uniform bool villain = false;
uniform vec4 region_uv = vec4(0.,0.,1.,1.);
uniform vec4 accent : source_color = vec4(0.3, 0.8, 1., 1.);
const vec2 half_card = vec2(160.0, 228.0);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float card_distance(vec2 p) {
	float radius = p.x * p.y > 0.0 ? 56.0 : 1.5;
	vec2 d = abs(p) - half_card + radius;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - radius;
}

void fragment() {
	vec2 s = (UV - 0.5) * vec2(396.0,536.0);
	float angle = radians(yaw);
	float x = s.x / (cos(angle) - s.x * sin(angle) / 1100.0);
	vec2 p = vec2(x, s.y * (1.0 + x * sin(angle) / 1100.0));
	float d = card_distance(p);
	float edge = card_distance(p - vec2(-6.0,5.0));
	float shadow = 1.0 - smoothstep(-1.0,23.0,card_distance(p - vec2(-5.0,13.0)));
	vec2 dims = half_card*2.0 - 16.0;
	float ratio = (dims.x/dims.y) * TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y * region_uv.w / region_uv.z;
	vec2 crop = min(vec2(1.0), vec2(ratio, 1.0/ratio));
	vec2 uv = clamp((p/dims)*crop + 0.5, vec2(0.001), vec2(0.999));
	vec4 art = texture(TEXTURE, region_uv.xy + uv * region_uv.zw);
	vec3 ink = villain ? vec3(0.11,0.02,0.06) : vec3(0.014, 0.043, 0.105);
	vec3 metal = villain ? vec3(1.,0.47,0.42) : vec3(0.60,0.87,1.0);
	if (selected) { metal = vec3(1.,0.76,0.15); }
	float line = p.x * 0.004 + p.y * 0.002;
	float stripe = smoothstep(0.88,1.,cos(line*31.0));
	vec3 rim = mix(metal*0.68, metal, clamp(0.58 - line*0.55 + stripe*0.38,0.,1.));
	rim = mix(rim, vec3(1.), 0.59 * (1.0-smoothstep(0.,2.,abs(d+2.))));
	rim = mix(rim, ink, smoothstep(-1.7,-0.5,d));
	rim = mix(ink, rim, smoothstep(-7.3,-6.0,d));
	vec3 face = mix(accent.rgb, art.rgb, art.a);
	vec3 rgb = mix(rim,face,1.0-smoothstep(-9.,-7.9,d));
	// A narrow holographic reflection crosses the foil once per cycle.
	float sweep = fract(TIME / 4.8);
	float beam = abs(p.x/320.0 + p.y/1300.0 + 1.0 - sweep*3.1);
	float shine = 0.2 * (1.-smoothstep(0.0,0.18,beam)) + 0.14 * (1.-smoothstep(0.,0.014,abs(beam-0.21)));
	float dots = 1.0-smoothstep(0.18,0.28,length(fract(p*0.19)-0.5));
	vec3 reflection = villain ? vec3(1.,0.73,0.61) : vec3(0.66,0.84,1.);
	rgb += mix(reflection,vec3(1.,0.83,0.52),lock_in) * (shine*(0.66+0.34*dots) + reveal*0.16);
	rgb += lock_in * (0.17 + smoothstep(-42.,0.,d)*0.46) * vec3(1.,0.88,0.46);
	float layer = 1.-smoothstep(-0.6,0.6,edge);
	vec3 side = mix(ink, metal * (0.3+0.14*stripe), layer*(1.-smoothstep(-2.,-1.,edge)));
	float front = 1.-smoothstep(-0.6,0.6,d);
	COLOR = vec4(mix(side, rgb, front), max(max(front,layer), 0.6*shadow)) * tint;
}
