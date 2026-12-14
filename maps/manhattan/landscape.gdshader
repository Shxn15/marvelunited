shader_type spatial;
render_mode unshaded;

uniform bool river = false;
varying vec2 position;

void vertex() {
	position = VERTEX.xz;
}

// Long, tapered highlights move at different speeds on the two bodies of water.
float streaks(vec2 p, float time) {
	float y = p.y*14.0 + 1.15*sin(p.x*3.0+time) + 0.53*sin(p.x*7.0+p.y);
	float line = 1.0-smoothstep(0.055,0.19+min(0.28,fwidth(y)),abs(sin(y)));
	float crest = sin(4.0*p.x+6.0*p.y-time) + sin(p.x*1.6-4.0*p.y+time*0.68);
	return line*smoothstep(0.83,1.66,crest)*(1.0-smoothstep(1.0,3.8,fwidth(y)));
}

vec3 harbor(vec2 p) {
	float wave = sin(1.6*p.y+0.29*p.x+TIME*0.53)+0.4*sin(5.2*p.y+TIME);
	float sun = exp(-0.032*abs(p.x+40.0+wave*3.8));
	float depth = smoothstep(36.0,49.0,max(abs(p.x),abs(p.y)));
	vec3 water = mix(vec3(0.12,0.19,0.36),vec3(0.27,0.42,0.68),depth);
	water += vec3(0.48,0.15,0.065)*sun;
	water += vec3(0.22,0.28,0.32)*streaks(p*0.61, TIME*0.53)*(0.5+sun);
	return water;
}

vec3 lawn(vec2 p) {
	float bed = sin(0.88*p.x+0.43*p.y) + cos(p.y*1.31+sin(p.x)) + sin(1.76*p.x-p.y*0.65)*0.47;
	vec3 grass = mix(vec3(0.175,0.35,0.23),vec3(0.32,0.50,0.246),smoothstep(-2.2,1.8,bed));
	grass += vec3(0.063,0.056,0.014)*smoothstep(0.51,0.67,bed);
	grass *= 0.74+0.26*smoothstep(4.6,12.0,length(p));

	vec2 q = p-vec2(0.0,-8.60);
	q.x += 0.21*sin(q.y*1.65)+0.09*cos(q.y*3.08);
	float lake = length(q/vec2(1.17+0.12*sin(q.y*2.9),3.12));
	float shore = 1.0-smoothstep(1.022,1.047,lake);
	vec3 bank = mix(grass,vec3(0.61,0.59,0.34),shore);
	float ripple = sin(q.y*11.0+q.x*1.6+0.7*TIME);
	vec3 water = mix(vec3(0.17,0.34,0.47),vec3(0.24,0.61,0.65),smoothstep(0.28,1.0,lake));
	water += vec3(0.09,0.105,0.17)*smoothstep(-1.6,1.7,-q.y+ripple*0.16);
	float reflection = 0.5+0.5*sin(q.x*10.0+1.6*ripple);
	water = mix(water, vec3(0.60,0.62,0.80),0.32*reflection*smoothstep(0.28,0.74,lake));
	water += vec3(0.17,0.069,0.035)*smoothstep(0.1,0.82,-q.x);
	water += streaks(q*1.42,TIME*0.68)*vec3(0.38,0.37,0.27);
	water *= 1.0-0.42*smoothstep(0.74,0.98,lake+0.035*ripple);
	return mix(water,bank,smoothstep(0.968,0.99,lake));
}

void fragment() {
	vec3 paint = river ? harbor(position) : lawn(position);
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
}
