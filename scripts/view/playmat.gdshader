shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://scripts/view/holo_city.gdshaderinc"

uniform float radius;
uniform float rim;
uniform vec2 seal;
uniform int threats;
uniform int sectors = 6;
uniform float first_angle;
uniform float stretch = 1.0;
// WipSettings.TABLE_LIGHT. At 0 the table looks as it did without the effects.
uniform float bloom = 0.0;
uniform float gloss = 0.0;
varying vec2 point;
varying vec3 world;

void vertex() {
	point = VERTEX.xz;
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

float band(float x, float width, float aa) {
	return 1.0-smoothstep(width-aa,width+aa,abs(x));
}

float hash(vec2 cell) {
	vec3 v = fract(cell.xyx * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}

// Survey blocks, roof highlights, major avenues and sporadic traces of traffic.
float streets(vec2 m, float aa) {
	vec2 cell = floor(m/block_size);
	vec2 uv = fract(m/block_size);
	vec2 edge = min(uv,1.0-uv)*block_size;
	vec2 major_grid = abs(mod(m+2.0*block_size,4.0*block_size)-2.0*block_size);
	float minor = min(edge.x,edge.y);
	float avenue = min(major_grid.x,major_grid.y);
	float parcels = hash(vec2(cell.x*4.0+floor(uv.x*4.0),cell.y));
	float light = (0.008 + 0.049*parcels)*smoothstep(0.04,0.08,minor);
	light += 0.048*band(minor-0.058,0.012,aa);
	light += 0.080*band(avenue,0.015,aa);
	float trace = fract(m.y*0.095 + 0.32*floor(m.x/block_size.x+0.5) - TIME*0.095);
	light += band(major_grid.x,0.024,aa) * smoothstep(0.954,1.0,trace)*0.46;
	light += 0.32*band(length(major_grid),0.045,aa);
	return light;
}

// `lit` collects how strongly the drawn lines give off light of their own.
vec3 city(vec2 m, float aa, float heat, inout float lit) {
	vec2 river = channel(m);
	float bank = abs(river.x)-river.y;
	float land = smoothstep(-aa,aa,bank);
	vec3 light = light_color(heat);
	vec3 paper = mix(vec3(0.037,0.109,0.173),vec3(0.166,0.038,0.065),heat);
	vec3 map = paper + light*streets(m,aa);
	// Longitudinal flow follows the bends. The river bed stays cool under red light.
	float u = river.x/river.y;
	float current = m.y-TIME*0.42;
	float ripple = sin(4.0*current+5.0*u) + sin(7.5*current-3.0*u);
	float wave = fract(5.5*u + 0.095*ripple);
	float glints = band(wave-0.5,0.048,aa*4.0)*smoothstep(-0.2,1.85,ripple);
	vec3 water = vec3(0.024,0.068,0.13) + vec3(0.045,0.30,0.41)*(0.095+glints*0.53);
	water += light*(0.14*exp(-abs(bank)*3.1)+0.15*band(bank+0.16,0.019,aa));
	map = mix(water,map,land);
	lit += 0.30*band(bank,0.035,aa);
	map += light*(0.41*band(bank,0.035,aa)+0.22*band(bank-0.14,0.018,aa));
	// Short double-span bridges with abutments, confined to the actual crossing.
	float crossing = mod(m.y+(m.x<0.0 ? -1.32 : 0.66)+3.96,7.92)-3.96;
	float span = 1.0-smoothstep(0.28,0.38,bank);
	float pier = band(abs(crossing)-0.115,0.047,aa)*band(bank+0.31,0.075,aa);
	map = mix(map,paper,span*band(crossing,0.14,aa));
	map += light*span*(0.34*band(abs(crossing)-0.098,0.026,aa) + 0.72*pier);
	return map;
}

// Etched eagle on the left of the projection. Coordinates in seal radii.
float insignia(vec2 p, float aa) {
	float r = length(p);
	float ring = band(r-0.965,0.020,aa) + 0.53*band(r-0.902,0.006,aa);
	p *= 1.08;
	float x = abs(p.x);
	float y = p.y;
	float wing = max(max(0.235-x,x-0.87),max(-0.43+0.33*abs(x-0.59)-y,y-0.595+1.44*(x-0.23)));
	float feathers = band(mod(x,0.103)-0.0515,0.006,aa);
	float bird = (1.0-smoothstep(-aa,aa,wing))*(1.0-feathers*0.78);
	float body = max(max(x-0.19,y-0.57+1.25*x),-0.36-y);
	float neck = max(max(-0.12-p.x,p.x-0.08),max(-0.62-y,y+0.27));
	float beak = max(max(0.04-p.x,p.x-0.245),max(-0.67+0.59*p.x-y,y+0.484));
	float tail = max(y-0.72,max(x-0.205,0.605-abs(p.x)*1.12-y));
	float crest = min(min(body,neck),min(beak,tail));
	float stripe = 0.9+0.1*cos(p.y*137.0);
	return ring + stripe*max(bird,1.0-smoothstep(-aa,aa,crest));
}

// Two soft lamps above the table, mirrored in the glass: they move with the camera.
float reflection(vec3 eye) {
	vec3 v = normalize(eye-world);
	vec2 q = world.xz + (world.xz-eye.xz)/max(eye.y-world.y,1.0)*30.0;
	float along = dot(q,vec2(0.52,0.854));
	float lamp = band(along+30.5,2.7,0.7) + 0.6*band(along+25.6,0.8,0.4) + 0.65*band(along+11.0,2.3,0.9);
	return lamp*(0.19+0.30*pow(1.0-v.y,3.0));
}

// The projection is brighter over glass. Keep secured sectors cyan during an alarm.
vec3 projection(vec3 map, vec2 p, float r, float angle, float aa, float heat, vec3 eye, inout float lit) {
	float count = float(sectors);
	float s = fract((angle-first_angle)/TAU + 0.5/count)*count;
	float offset = (fract(s)-0.5)*TAU/count;
	float center = angle-offset;
	bool danger = (threats & (1 << int(s))) != 0;
	vec3 light = light_color(heat);
	vec3 status = danger ? vec3(1.0,0.17,0.22) : vec3(0.06,0.84,1.0);
	vec2 tile = radius*vec2(stretch*sin(center),-cos(center));
	vec2 d = abs(p-tile) - vec2(3.21);
	float dist = length(max(d,vec2(0.0)));
	float pool = exp(-dist*0.82);
	float sector = smoothstep(4.2,7.5,r)*(1.0-smoothstep(11.9,14.4,r));
	float divider = (0.5*TAU/count-abs(offset))*r;
	float hatch = band(mod(p.x+p.y,0.39)-0.195,0.041,aa);
	float wash = sector*smoothstep(0.0,1.05,divider)*(0.073+0.038*hatch);
	// Oblique streaks of reflected light on the cover glass.
	float diagonal = dot(p,vec2(0.44,0.90));
	float sheen = 0.105*exp(-abs(diagonal+7.0)*0.49)+0.082*exp(-abs(diagonal-8.5)*0.91);
	sheen *= 1.0-min(gloss,1.0);
	map += light*(0.100 + 0.115*exp(-abs(r-12.6)*0.76)) + sheen*mix(light,vec3(1.0),0.42);
	map = mix(map,map*0.48+status*0.14,wash*2.7);
	map += status*(wash + pool*0.212 + 0.20*band(dist-0.14,0.025,aa));
	map += mix(status,vec3(1.0),0.48)*0.13*exp(-abs(dist-0.20)*3.1);
	map += light*sector*band(divider,0.015,aa)*0.16;

	// Central dials and direction track share the exact radius of the arrow decals.
	float ticks = smoothstep(0.57,0.94,cos(angle*120.0));
	float dial = band(r-4.48,0.023,aa) + 0.76*ticks*band(r-4.75,0.115,aa);
	float route = band(r-radius,0.024,aa) + 0.37*band(r-radius,0.18,aa);
	float dash = smoothstep(-0.32,0.05,cos(144.0*angle));
	route += dash*band(r-radius-0.13,0.019,aa);
	map += light*(dial*0.42 + route*0.42 + 0.066*exp(-abs(r-4.5)));
	lit += dial*0.20 + route*0.26;
	map += gloss*reflection(eye)*mix(light,vec3(1.0),0.55);
	return map;
}

// The answers of the table to what happens on it. Kind 1: a wave over the whole table, 2: the
// sector of a location beats once, 3: a light runs round a location that is safe now.
vec3 reactions(vec2 p, float aa) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		float age = pulses[i].z;
		if (age >= 1.0 || pulses[i].w < 0.5) continue;
		vec2 at = p-pulses[i].xy;
		float amount = 0.0;
		if (pulses[i].w < 1.5) {
			amount = wave(length(at),age);
		} else {
			vec2 d = abs(at)-vec2(3.21);
			float dist = length(max(d,vec2(0.0)));
			if (pulses[i].w < 2.5) {
				float beat = smoothstep(0.0,0.12,age)*pow(1.0-age,1.5);
				amount = beat*(1.05*exp(-dist*0.85)+1.1*band(dist-3.0*sqrt(age),0.09,aa*2.0));
			} else {
				float around = fract(atan(at.x,-at.y)/TAU);
				float head = age*1.55;
				float trail = around < head ? 0.45+0.55*exp((around-head)*9.0) : 0.0;
				float flash = exp(-pow((age-0.68)*9.0,2.0));
				amount = trail*(band(dist-0.42,0.11,aa)+0.7*exp(-abs(dist-0.42)*2.6));
				amount += flash*0.55*exp(-dist*0.9);
				amount *= 1.0-smoothstep(0.74,1.0,age);
			}
		}
		sum += pulse_tints[i]*amount;
	}
	return sum;
}

// The ring draws itself from the far side round both ways, then the light runs inwards
// over the glass and outwards over the city. Returns what is there already.
float start_up(float r, float angle, inout vec3 flare) {
	float way = abs(angle)/PI;
	float drawn = boot*2.3;
	float ring = exp(-abs(r-rim)*2.4);
	flare += vec3(0.31,0.82,1.0)*ring*1.3*exp(-abs(way-drawn)*16.0)*(1.0-smoothstep(1.0,1.12,drawn));
	if (abs(r-rim) < 1.0 && way < drawn) {
		return 1.0;
	}
	float gone = r < rim ? (boot-0.30)*34.0-(rim-r) : (boot-0.36)*44.0-(r-rim);
	flare += vec3(0.31,0.82,1.0)*0.42*exp(-abs(gone)*1.3)*(1.0-smoothstep(0.75,1.0,boot));
	return smoothstep(0.0,2.6,gone);
}

// Lines brighter than white feed the bloom. Their core turns white instead of clipping
// to a flat cyan. Only the table does this: the printed colours of cards stay exact.
vec3 expose(vec3 map, float lit, float heat, vec3 flare) {
	vec3 color = ink(map);
	if (OUTPUT_IS_SRGB || bloom <= 0.0) return color;
	color += ink(light_color(heat))*lit*bloom*4.2 + flare*flare*bloom*2.4;
	float peak = max(color.r,max(color.g,color.b));
	float over = max(peak-1.0,0.0);
	return mix(color,vec3(peak),over/(over+5.0));
}

void fragment() {
	vec2 p = point;
	float r = length(p);
	float aa = max(fwidth(p.x),fwidth(p.y))*0.65;
	float angle = atan(p.x,-p.y+0.00001);
	float heat = heat_at(p);
	vec3 light = light_color(heat);
	float lit = 0.0;
	vec3 map = city(survey(p),aa,heat,lit);
	float falloff = 1.0-smoothstep(18.5,36.0,r);
	map *= 0.45+0.55*falloff;
	map = haze(map,r-rim,0.0,heat);
	lit *= 1.0-depth*smoothstep(rim,rim+13.0,r);
	vec2 badge = (p-seal)/3.83;
	if (length(badge) < 1.05) {
		map *= mix(0.71,1.0,smoothstep(0.87,1.0,length(badge)));
		float eagle = insignia(badge,aa/3.83);
		map += light * eagle*0.51;
		lit += eagle*0.17;
	}
	if (r <= rim) {
		map = projection(map,p,r,angle,aa,heat,CAMERA_POSITION_WORLD,lit);
	}
	// Laminated light guide: soft spill outside, narrow lit bevel, engraved scale.
	float edge = rim-r;
	float tick = smoothstep(0.66,0.92,cos(angle*180.0));
	float major = smoothstep(0.988,0.999,cos(angle*36.0));
	float segment = smoothstep(0.64,0.72,cos(angle*12.0+0.4));
	float rim_light = 0.26*band(edge-1.65,0.019,aa);
	rim_light += (0.21*tick+0.2*major)*band(edge-0.30,0.123,aa);
	rim_light += (0.30+0.49*segment)*band(edge-0.07,0.024+segment*0.036,aa);
	rim_light += 0.23*band(edge+0.21,0.022,aa);
	rim_light += (0.17+0.29*segment)*exp(-abs(edge)*2.65);
	// Leave a dark break in the bezel where the lateral sector legends sit.
	float gap = 1.0-smoothstep(0.85,1.18,abs(p.y+0.92));
	gap *= smoothstep(12.75,13.4,abs(p.x))*(1.0-smoothstep(15.14,15.7,abs(p.x)));
	map += light*rim_light*(1.0-gap);
	lit += 0.62*rim_light*(1.0-gap);
	map *= 1.0-0.42*gap;
	vec3 flare = reactions(p,aa);
	flare += crest(p);
	if (boot < 1.0) {
		float shown = start_up(r,angle,flare);
		map = mix(vec3(0.010,0.022,0.042),map,shown);
		lit *= shown;
	}
	map += flare*0.8;
	ALBEDO = expose(map,lit,heat,flare);
}
