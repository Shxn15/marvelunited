shader_type canvas_item;
render_mode unshaded;

// Halftone paper and the skyline in a single draw. Fading a screen then fades
// one opaque picture: the coloured paper never shines through the skyline.
uniform float sky_amount : hint_range(0.0, 1.0) = 1.0;
uniform vec4 sky_tint : source_color = vec4(1.0);
// 0: blue to crimson like the selection, 1: teal to violet for the gallery.
uniform int palette = 0;

vec3 paper(float y) {
	vec3 ink;
	if (palette == 1) {
		ink = mix(vec3(0.012,0.135,0.170),vec3(0.040,0.330,0.390),smoothstep(0.0,0.42,y));
		ink = mix(ink,vec3(0.220,0.200,0.520),smoothstep(0.40,0.72,y));
		ink = mix(ink,vec3(0.060,0.070,0.210),smoothstep(0.70,1.0,y));
		return ink;
	}
	ink = mix(vec3(0.018,0.206,0.475),vec3(0.14,0.405,0.760),smoothstep(0.0,0.42,y));
	ink = mix(ink,vec3(0.445,0.165,0.681),smoothstep(0.36,0.64,y));
	ink = mix(ink,vec3(0.872,0.088,0.306),smoothstep(0.54,0.90,y));
	return mix(ink,vec3(0.615,0.040,0.154),smoothstep(0.86,1.0,y));
}

void fragment() {
	vec2 screen = SCREEN_UV;
	vec2 p = screen / SCREEN_PIXEL_SIZE;
	float spacing = max(6.0, 0.0105 / SCREEN_PIXEL_SIZE.y);
	vec2 lattice = mat2(vec2(0.982,0.19),vec2(-0.19,0.982))*p/spacing;
	float radius = clamp(0.26 - 0.17*sin(screen.y*3.14159) + 0.06*cos(9.0*screen.x+11.0*screen.y),0.03,0.34);
	float dots = 1.0-smoothstep(radius-0.045,radius+0.045,distance(fract(lattice),vec2(0.5)));
	float vignette = 0.88 + 0.15*sin(3.14159*screen.x);
	vec3 base = paper(screen.y)*vignette*(1.0-dots*0.17);
	vec3 sky = texture(TEXTURE, UV).rgb * sky_tint.rgb;
	COLOR = vec4(mix(base, sky, sky_amount), COLOR.a);
}
