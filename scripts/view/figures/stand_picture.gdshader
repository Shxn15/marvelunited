shader_type spatial;
render_mode unshaded, cull_disabled;
// The background in the frame: the portrait, a little darker than the figure before it.
#include "res://scripts/view/figures/stand_light.gdshaderinc"
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float shade = 0.62;
varying vec2 place;

void vertex() {
	place = VERTEX.xy;
}

void fragment() {
	vec3 color = texture(art, UV).rgb;
	float rim = smoothstep(0.30, 0.72, abs(place.x)) * 0.35 + smoothstep(1.15, 1.70, place.y) * 0.30;
	ALBEDO = state_of(from_below(color * shade * (1.0 - rim), place.y - 0.09, 0.30), 0.0);
}
