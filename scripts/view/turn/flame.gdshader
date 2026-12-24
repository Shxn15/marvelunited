shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// Two hand-painted silhouettes on one sheet. Coordinates always travel from
// the avatar to the point; only the villain's paint (never its type) is mirrored.
uniform bool villain;
uniform float age;
uniform sampler2D album : source_color, filter_linear_mipmap;
uniform float charge;
uniform float tile;
uniform float departure;
// 1 on the end screen: the paint itself runs along, not only the light on it.
uniform float wild = 0.0;

float dice(float n) { return fract(sin(n * 91.7) * 4371.3); }

float pulse(float d, float half_width) {
	float x = d / half_width;
	return exp2(-x*x);
}

void fragment() {
	vec2 p = vec2(villain ? 1.0 - UV.x : UV.x, UV.y - 0.5);
	vec3 dye = villain ? vec3(1.0, 0.107, 0.045) : vec3(0.005, 0.77, 1.0);
	float hit = pulse(age - 0.17, 0.062);
	float travel = smoothstep(0.0, villain ? 0.155 : 0.135, age);
	float close = smoothstep(0.0, 0.64, departure);
	float tip = 0.966 + 0.001*sin(23.0*age) + 0.013*charge + 0.012*hit;
	// Thin flash leads the paint in. The trailing edge catches up on the way out.
	float lead = mix(-0.02, tip, travel);
	float tail = -0.10 + 1.11*departure*departure;
	float line = smoothstep(tail-0.09, tail+0.07, p.x) * (1.0-smoothstep(lead-0.056, lead, p.x));
	float speed = 1.0-smoothstep(0.105, 0.215, age) + close;
	float open = smoothstep(0.035, 0.178, age) * (1.0-close);
	float x = clamp(p.x / tip, 0.0, 1.0);
	float y = p.y / (0.07 + open*(0.93 + hit*0.058));
	// Keep the printing under the name steady. More of the broad centre is
	// reserved for type, with the last third drawn out into a needle.
	float u = x*(0.735 + 0.265*smoothstep(0.5, 1.0, x));
	float rim = smoothstep(0.10, 0.31, abs(y)) + smoothstep(0.62, 1.0, x);
	float flow = x*20.0 - age*14.0;
	float flutter = sin(flow + y*6.0) + 0.42*sin(1.9*flow - y*9.0);
	float v = y + (villain ? 0.532 : 0.564) + rim*flutter*(0.001 + 0.007*wild);
	u += rim*(0.002 + 0.008*wild)*sin(flow*0.8 - y*8.0);
	vec2 sheet = vec2(clamp(u, 0.0, 1.0), 0.5*(clamp(v, 0.01, 0.99) + (villain ? 1.0 : 0.0)));
	vec4 ink = texture(TEXTURE, sheet);
	float edge = 1.0-smoothstep(0.44, 0.49, abs(y));
	float reveal = line * open * edge * smoothstep(0.01, 0.98, ink.a);
	// A second pass of light runs along the brush cuts, with a single
	// diagonal reflection over the print when the badge locks in.
	float sweep = pulse(x + y*0.15 - (age-0.2)*1.95, 0.060);
	float rail = abs(y) - 0.29*(1.0-x) - 0.004*flutter;
	float spark = pulse(rail, 0.008) * pow(max(0.0, sin(flow - y*15.0)), 4.0);
	float wake = pulse(rail, 0.044) * (0.5 + 0.5*sin(flow*1.25 - y*7.0));
	// Second screen of ink dots, visible only in the outer brush cuts.
	vec2 grid = vec2(p.x*182.0, y*60.0);
	grid.x += floor(grid.y)*0.5;
	float coverage = pulse(rail-0.058, 0.079) * (1.0-smoothstep(0.39,0.72,x));
	float dots = 1.0-smoothstep(0.17,0.34,length(fract(grid)-0.5));
	vec3 pigment = mix(ink.rgb, vec3(0.01,0.025,0.09), coverage*dots*0.48);
	vec3 paint = pigment*(1.0 + hit*0.18 + 0.10*sweep + wake*0.065);
	// Peel two tapered paint strokes off the top and bottom of the ring.
	// Their roots sit behind the portrait, their tips ride the outer rails.
	float brush_x = (p.x-0.155) * 3.45;
	float brush_y = abs(y) - 0.348 + 0.12*brush_x + 0.008*flutter;
	float bristle = pulse(brush_y,0.015) + 0.4*pulse(brush_y-0.034,0.005);
	bristle *= smoothstep(-0.02,0.14,brush_x)*(1.0-smoothstep(0.2,0.95,brush_x));
	float opacity = reveal * (1.0 - 0.15*smoothstep(0.14, 0.32, abs(y)));
	float glow = pulse(p.y, 0.032 + 0.3*open*(1.0-x)) * (0.195 + hit*0.35 + 0.05*sin(age*9.0));
	glow += pulse(p.y, 0.043) * pulse(p.x-lead, 0.105) * (0.35 + 0.08*charge);
	float beam = speed*(pulse(p.y, 0.0045) + 0.45*pulse(p.y, 0.025));
	vec3 light = dye*(glow*(1.0-opacity) + bristle*open) + (0.55*dye + 0.68)*(beam + spark*open*0.17);
	// Taper instead of clipping the brightest part of the tip.
	light += (dye + 0.55)*pulse(p.y,0.0039)*smoothstep(0.69,0.89,x)*open;

	// Keep every cel inside the printed silhouette, including the brightest
	// stroke of the 4x4 atlas. Both contours narrow towards the point.
	vec2 cell = vec2(mod(tile,4.0), floor(tile*0.25));
	vec2 local = vec2(0.059+0.882*x, 0.522+0.73*y);
	vec4 fire = texture(album, (cell + clamp(local,0.01,0.99))*0.25);
	if (villain) {
		fire.rgb = vec3(fire.b, fire.g*0.34 + fire.r*0.58, fire.r*0.76);
	}
	float wing = smoothstep(0.12,0.21,abs(y))*smoothstep(0.08,0.24,x);
	paint = mix(paint, fire.rgb*1.22, fire.a*wing*(0.05+charge*0.64));
	float taper = 1.0-smoothstep(0.247,0.30,abs(y)+max(0.0,x-0.44)*0.49);
	opacity *= mix(1.0, smoothstep(0.20,0.40,x)*taper, smoothstep(0.26,0.36,x));
	if (wild > 0.0) {
		// Brush strokes racing to the point.
		float strokes = 0.0;
		for (int k = 0; k < 2; k++) {
			float lanes = 17.0 + 14.0*float(k);
			float lane = floor((y/(1.0-0.62*x) + 1.0)*lanes);
			float run = fract(x*0.9 - age*(0.85 + 0.75*dice(lane + 40.0*float(k))) + dice(lane*3.1 + float(k)));
			float across = 1.0 - 2.0*abs(fract((y/(1.0-0.62*x) + 1.0)*lanes) - 0.5);
			strokes = max(strokes, step(0.60, dice(lane*7.7 + float(k)*9.0)) * smoothstep(0.62, 0.97, run) * (1.0-smoothstep(0.97, 1.0, run)) * smoothstep(0.0, 0.7, across));
		}
		vec3 bright = villain ? vec3(1.0,0.86,0.62) : vec3(0.80,1.0,1.0);
		paint = mix(paint, bright, strokes*0.62*wild);
	}
	vec3 shine = villain ? vec3(1.0,0.79,0.45) : vec3(0.64,0.94,1.0);
	paint += shine*pulse(rail,0.014)*charge;
	COLOR = vec4(paint*opacity + light*line*edge, opacity);
}
