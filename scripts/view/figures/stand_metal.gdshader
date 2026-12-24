shader_type spatial;
render_mode unshaded;
// The projector foot with its jaws and the frame. The light on the metal and the light the
// lamps throw on it are baked (tools/make_figure_stand.py); the colours come from here.
#include "res://scripts/view/figures/stand_light.gdshaderinc"
uniform sampler2D metal : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D masks : filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
// The light that runs around the ring in the hero's turn.
uniform float chase = 0.0;
varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec3 mask = texture(masks, UV).rgb;
	float glow = mask.r * mask.r;
	float turn = atan(place.x, place.z) - TIME * 1.7;
	float comet = pow(0.5 + 0.5 * cos(turn), 5.0) + pow(0.5 + 0.5 * cos(turn + PI), 5.0);
	float deck = 1.0 - smoothstep(0.24, 0.34, place.y);
	float beat = power * (1.0 + chase * deck * (1.1 * comet - 0.25));
	vec3 color = texture(metal, UV).rgb;
	color *= mix(vec3(1.0), tint * 1.35, mask.g);
	// The core of a lamp is nearly white, what it lights takes its colour.
	color += mix(lamp, vec3(1.0), 0.16 * smoothstep(0.8, 1.0, glow)) * glow * beat * 1.1;
	ALBEDO = state_of(color, 0.0);
}
