shader_type sky;

float hash(vec2 p) {
	return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.54);
}
float noise(vec2 p) {
	vec2 i=floor(p);
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void sky() {
	vec3 dir = normalize(vec3(-.84,.13,-.35));
	float d = distance(dir,EYEDIR);
	float h = EYEDIR.y;
	vec3 c = mix(vec3(1.,.44,.32),vec3(.09,.12,.48),smoothstep(.0,.57,h));
	vec2 p = EYEDIR.xz / max(.035,h) * vec2(.9,3.8);
	float cloud = noise(p)+.35*noise(p*3.)+.15*noise(p*9.);
	c = mix(c,vec3(1.,.37,.37),smoothstep(.85,.89,cloud)*smoothstep(.04,.19,h)*.8);
	c += vec3(1.,.57,.14)*exp(-4.*d);
	c = mix(vec3(1.,.97,.75),c,smoothstep(.052,.055,d));
	COLOR = mix(vec3(.09,.15,.36),c,smoothstep(-.16,.0,h));
}
