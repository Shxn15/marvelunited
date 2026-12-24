shader_type canvas_item;
// The ring of the turn banner with the beaten villain, struck in two.
uniform sampler2D pic : source_color, filter_linear_mipmap;
// Middle of the face, and half of what the ring shows, as parts of the picture.
uniform vec2 crop_at = vec2(0.5, 0.36);
uniform vec2 crop = vec2(0.49, 0.345);

float jag(float t){ float a=abs(fract(t * 1.55+0.30)-0.5) * 2.0; float b=abs(fract(t * 3.7+0.1)-0.5) * 2.0; return (a-0.5) * 0.24+(b-0.5) * 0.07; }
vec4 piece(vec2 p, float side, vec2 off, float turn){
	p -= off; p = mat2(vec2(cos(turn),-sin(turn)),vec2(sin(turn),cos(turn))) * p;
	float r = length(p);
	float line = (p.x * 0.90+p.y * -0.43) + 0.47 - jag(p.x * 0.43+p.y * 0.90);
	float cut = side * line;
	float in_ring = 1.0-smoothstep(0.953,0.965,r);
	float in_cut = smoothstep(0.0,0.012,cut);
	vec2 uv = crop_at + p * crop;
	vec3 c = texture(pic, clamp(uv,0.0,1.0)).rgb;
	float l = dot(c,vec3(0.3,0.55,0.15)); c = mix(vec3(l),c,0.72) * vec3(0.92,0.95,1.04);
	vec2 g = (p * 150.0) / 6.0; g.x += floor(g.y) * 0.5;
	float sh = clamp(smoothstep(0.1,1.1,-p.x * 0.5+p.y * 0.9) * 0.7,0.0,1.0);
	c = mix(c, c * vec3(0.15,0.20,0.34), (1.0-smoothstep(-0.06,0.06,length(fract(g)-0.5)-0.54 * sh)) * 0.8);
	c += vec3(0.25,0.85,1.0) * smoothstep(0.07,0.0,cut) * 0.5;
	float rim = smoothstep(0.845,0.86,r); c = mix(c, vec3(0.010,0.022,0.06), rim);
	float steel = smoothstep(0.868,0.878,r) * (1.0-smoothstep(0.918,0.928,r)); c = mix(c, vec3(0.62,0.72,0.86) * (0.65+0.5 * smoothstep(0.6,-0.8,p.x+p.y)), steel);
	c = mix(vec3(0.010,0.022,0.06), c, smoothstep(0.012,0.028,cut));
	return vec4(c, in_ring * in_cut);
}
void fragment(){
	vec2 p = (UV-0.5) * 2.6;
	vec4 a = piece(p, -1.0, vec2(-0.13,0.12), -0.20);
	vec4 b = piece(p, 1.0, vec2(0.05,-0.02), 0.13);
	COLOR = mix(a, b, b.a); COLOR.a = max(a.a,b.a);
}
