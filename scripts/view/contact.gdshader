shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://scripts/view/outline.gdshaderinc"
uniform vec2 half_size;
uniform float falloff;
uniform float corner;
uniform float strength;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * (half_size + vec2(falloff)) * 2.0;
	vec2 q = abs(p) - half_size + vec2(corner);
	float edge = min(max(q.x,q.y),0.0) + length(max(q,vec2(0.0))) - corner;
	if (corners > 0) edge = outline_edge(p);
	ALBEDO = vec3(0.002,0.008,0.019);
	ALPHA = strength * (1.0 - smoothstep(-0.15*falloff,falloff,edge));
}
