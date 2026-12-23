shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// A round window into the original card art. Ink and paint are on the
// outside only, so the portrait stays perfectly still after the impact.
uniform vec4 crop;
uniform bool villain;
uniform float age;
uniform float opacity;
uniform float impact;

float band(float x, float width) {
	return 1.0 - smoothstep(0.0, width, abs(x));
}

void fragment() {
	vec2 pos = (UV - 0.5)*2.6;
	float radius = length(pos);
	float aa = max(fwidth(radius)*0.65, 0.002);
	float angle = atan(pos.y, pos.x + 0.00001);
	float along = villain ? -pos.x : pos.x;
	vec3 accent = villain ? vec3(1.0,0.22,0.12) : vec3(0.03,0.90,1.0);
	vec3 ivory = villain ? vec3(1.0,0.94,0.79) : vec3(0.94,1.0,1.0);
	vec3 black = vec3(0.012,0.024,0.062);
	vec4 photo = texture(TEXTURE, crop.xy + pos*crop.zw);
	vec3 face = mix(black, photo.rgb, photo.a);
	// Continuous ivory liner, black pen and an uneven dry edge in team colour.
	float nib = 0.005*sin(angle*5.0) + 0.004*sin(angle*11.0+1.6) + 0.002*sin(angle*37.0);
	float r = radius + nib;
	float liner = 1.0-smoothstep(0.0155-aa, 0.0155+aa, abs(radius - 0.945 + nib*0.26));
	float tint = 1.0-smoothstep(0.009-aa, 0.009+aa, abs(r - 0.973));
	vec3 rim = mix(mix(black, ivory, liner), accent, tint);
	vec3 rgb = mix(face, rim, smoothstep(0.895-aa,0.895+aa,radius));
	float a = 1.0-smoothstep(1.0-aa, 1.0+aa, r);
	// Broken brush arcs run tangentially into the long strokes of the flame.
	float brush = 1.0 - smoothstep(0.008,0.035,abs(r-1.026 + 0.025*along));
	brush *= smoothstep(-0.9,0.6,along) * (0.76 + 0.24*sin(175.0*r+angle*4.0));
	float halo = band(r - 1.0,0.285);
	float shock = band(radius-1.0-clamp(age-0.165,0.0,0.2)*1.55,0.023)*impact;
	// A single highlight races over the ink. No perpetual spinner.
	float sweep = clamp((age-0.16)*2.3,0.0,1.0);
	float phase = sweep*TAU - 2.45;
	float glint = band(length(vec2(along,pos.y) - vec2(cos(phase),sin(phase))*0.964),0.195);
	glint *= sin(PI*sweep);
	vec3 light = accent*(brush + shock + halo*halo*(0.39 + 0.06*sin(age*9.0) + impact))*(1.0-a);
	light += ivory*(glint*1.6 + impact*0.17*a);
	COLOR = vec4(rgb*a + light, a)*opacity;
}
