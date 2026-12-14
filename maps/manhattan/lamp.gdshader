shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 offset = (INV_VIEW_MATRIX * vec4(VERTEX,0.0)).xyz;
	VERTEX = (inverse(MODEL_MATRIX)*vec4(center + offset,1.0)).xyz;
}

void fragment() {
	float r = length(UV*2.0-1.0);
	ALBEDO = vec3(1.0,0.49,0.075);
	ALPHA = 0.62*pow(max(0.0,1.0-r),3.0);
}
