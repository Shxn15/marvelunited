shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://scripts/view/holo_city.gdshaderinc"

uniform float floor_height;
uniform int bridge_parts;

varying float bridge;
varying float roof;
varying float facing;
varying float height;
varying float fade;
varying float outside;

void vertex() {
	vec2 center = MODEL_MATRIX[3].xz;
	vec2 river = channel(survey(center));
	// Leave room for the quays, including on the outside of a bend.
	bridge = INSTANCE_ID < bridge_parts ? 1.0 : 0.0;
	if (bridge == 0.0 && abs(river.x) < river.y + 1.02) {
		VERTEX = vec3(0.0);
	}
	roof = NORMAL.y;
	facing = dot(NORMAL, vec3(-0.45,0.75,0.2));
	height = (MODEL_MATRIX * vec4(VERTEX,1.0)).y - floor_height;
	outside = length(center)-15.0;
	fade = 1.0 - smoothstep(21.0,34.0,length(center));
}

void fragment() {
	vec2 edge = min(UV,1.0-UV) / max(fwidth(UV),vec2(0.0001));
	float line = 1.0 - smoothstep(0.0,1.25,min(edge.x,edge.y));
	float floors = smoothstep(0.7,1.0,cos(height*42.0)) * (1.0-smoothstep(0.04,0.12,fwidth(height)));
	float level = 0.105 + 0.06*facing + 0.03*height;
	level += line*(0.057 + 0.065*max(roof,0.0) + 0.04*height);
	level += floors*(1.0-abs(roof))*0.073;
	level += 0.135*smoothstep(1.05,2.1,height);
	level += bridge*(0.14+0.21*line+0.16*height);
	vec3 base = mix(vec3(0.014,0.035,0.069),vec3(0.070,0.013,0.034),alarm);
	ALBEDO = ink(haze(base + level * light_color() * fade, outside, height));
}
