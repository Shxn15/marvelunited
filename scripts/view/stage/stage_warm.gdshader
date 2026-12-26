shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled;
// Where everything is red the table loses the blue between its lines.
uniform float most = 0.0;
uniform float table = 14.7;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float inside = 1.0 - smoothstep(table - 0.12, table, length(place.xz));
	ALBEDO = mix(vec3(1.0), vec3(1.0, 0.30, 0.32), inside * most);
}
