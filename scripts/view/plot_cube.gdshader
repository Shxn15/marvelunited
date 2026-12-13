shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

// Acrylläufer: klare Mitte, polierter Rand und ein Lichtstreifen auf der Oberseite.
varying float top;
void vertex() {
	top = NORMAL.y;
}
void fragment() {
	vec2 dist = min(UV, 1.0 - UV);
	float edge = min(dist.x, dist.y);
	float rim = 1.0 - smoothstep(0.0, 0.06, edge);
	float glint = 1.0 - smoothstep(0.0, 0.057, abs(UV.y - (0.12 + UV.x * 0.05)));
	float face = step(0.5,top);
	vec3 blue = mix(vec3(0.018,0.07,0.43),vec3(0.16,0.36,0.98),face);
	blue = mix(blue,vec3(0.70,0.87,1.0),face * (glint*0.52 + 0.22*(1.0-UV.y)));
	ALBEDO = mix(blue,vec3(0.02,0.06,0.23),rim*0.8);
	ALPHA = mix(0.74,0.48,face) + 0.22*rim + 0.23*glint*face;
}
