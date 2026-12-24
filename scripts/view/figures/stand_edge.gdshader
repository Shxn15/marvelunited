shader_type spatial;
render_mode unshaded, cull_disabled;
// The thick edge of a cut-out figure: grey cardboard, lighter where it looks up, with the seam
// between its two halves.
#include "res://scripts/view/figures/stand_light.gdshaderinc"
uniform vec3 board : source_color = vec3(0.8);
uniform vec3 backlight : source_color = vec3(0.0);
uniform float depth = 0.1;
varying vec3 place;
varying vec3 out_of;

void vertex() {
	place = VERTEX;
	out_of = NORMAL;
}

void fragment() {
	float across = abs(place.z) / depth;
	float light = 0.50 + 0.38 * out_of.y + 0.14 * out_of.x;
	light *= mix(0.55, 1.0, smoothstep(0.02, 0.10, across));
	vec3 color = board * light + backlight * 0.55;
	ALBEDO = state_of(from_below(color, place.y - 0.09, 0.24), 0.10);
}
