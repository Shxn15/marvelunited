shader_type spatial;
render_mode unshaded, depth_prepass_alpha, cull_disabled, shadows_disabled;
// The figure, cut out along its outline with a dark rim. The mask holds the distance to the
// outline (tools/make_figure_masks.py). Layers behind the first are the cardboard.
#include "res://scripts/view/figures/stand_light.gdshaderinc"
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
// Width of the rim and the reach of the mask, both as a part of the picture's width.
uniform float rim = 0.016;
uniform float spread = 0.06;
uniform vec3 ink : source_color = vec3(0.02, 0.035, 0.07);
uniform vec3 board : source_color = vec3(0.8);
uniform bool cardboard = false;
// Light of the mist behind an enemy on the edge of the figure.
uniform vec3 backlight : source_color = vec3(0.0);
// Half the width of the picture, and its slanted lower corners.
uniform vec3 corner = vec3(0.70, 0.44, 0.33);
// Upper edge of the picture, its rounding, and where the frame begins to narrow.
uniform float top = 2.03;
uniform float round_top = 0.24;
uniform float shoulder = 1.50;
varying vec2 place;

void vertex() {
	place = VERTEX.xy;
}

void fragment() {
	float away = (texture(mask, clamp(UV, vec2(0.001), vec2(0.999))).r - 0.502) * 2.0 * spread;
	// Above the frame a figure that is as wide as its picture ends in a round shape.
	vec2 past = vec2(abs(place.x), place.y) - vec2(corner.x, top) + vec2(round_top);
	float inside = round_top - length(max(past, vec2(0.0)));
	away = min(away, mix(spread, inside / (2.0 * corner.x), step(shoulder, place.y)));
	float soft = max(fwidth(away), 0.0006);
	// The slanted corners of the frame below.
	vec2 side = vec2(corner.x - abs(place.x), place.y);
	if (place.y < shoulder && side.x < 0.0) discard;
	float slant = side.x * corner.z + side.y * (corner.x - corner.y) - corner.z * (corner.x - corner.y);
	ALPHA = smoothstep(-rim - soft, -rim + soft, away) * step(0.0, slant);
	vec3 color = board;
	if (!cardboard) {
		color = mix(ink, texture(art, clamp(UV, vec2(0.0), vec2(1.0))).rgb, smoothstep(-soft, soft, away));
	}
	color += backlight * smoothstep(0.030, 0.0, abs(away + rim * 0.3)) * (cardboard ? 1.0 : 0.75);
	color = from_below(color, place.y - 0.09, 0.24);
	ALBEDO = state_of(color, 0.10);
}
