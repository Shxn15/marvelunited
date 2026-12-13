shader_type canvas_item;
render_mode unshaded;
uniform bool gallery = false;

void fragment() {
	float y = UV.y;
	vec3 ink = mix(vec3(0.018,0.206,0.475),vec3(0.14,0.405,0.760),smoothstep(0.0,0.42,y));
	ink = mix(ink,vec3(0.445,0.165,0.681),smoothstep(0.36,0.64,y));
	ink = mix(ink,vec3(0.872,0.088,0.306),smoothstep(0.54,0.90,y));
	ink = mix(ink,vec3(0.615,0.040,0.154),smoothstep(0.86,1.0,y));
	if (gallery) {
		ink = mix(vec3(0.68,0.87,0.98),vec3(0.20,0.46,0.79),smoothstep(0.0,0.64,y));
		ink = mix(ink,vec3(0.04,0.16,0.34),smoothstep(0.58,1.0,y));
	}
	vec2 p = UV / SCREEN_PIXEL_SIZE;
	float spacing = max(6.0, 0.0105 / SCREEN_PIXEL_SIZE.y);
	vec2 lattice = mat2(vec2(0.982,0.19),vec2(-0.19,0.982))*p/spacing;
	float radius = clamp(0.26 - 0.17*sin(y*3.14159) + 0.06*cos(9.0*UV.x+11.0*y),0.03,0.34);
	float edge = distance(fract(lattice),vec2(0.5));
	float dots = 1.0-smoothstep(radius-0.045,radius+0.045,edge);
	float vignette = 0.88 + 0.15*sin(3.14159*UV.x);
	COLOR = vec4(ink*vignette*(1.0-dots*0.17),1.0);
}
