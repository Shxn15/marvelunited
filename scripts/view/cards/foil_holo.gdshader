shader_type canvas_item;
render_mode unshaded;

// "Hologramm": the rainbow lines of the gallery cards, moving with the lean.
vec3 foil(vec2 at, vec2 tilt, vec3 ink) {
	float band = at.x * 0.9 + at.y * 0.55 + tilt.x * 2.4 - tilt.y * 1.8;
	vec3 colour = 0.5 + 0.5 * cos(6.2831 * (band * 1.4 + vec3(0.0, 0.33, 0.67)));
	float lines = pow(0.5 + 0.5 * sin(band * 26.0), 8.0);
	float sweep = 1.0 - smoothstep(0.0, 0.22, abs(fract(band * 0.5) - 0.5));
	vec2 centre = vec2(0.5) + vec2(tilt.x, -tilt.y) * 1.8;
	float glare = (1.0 - smoothstep(0.0, 0.62, distance(at, centre))) * 0.22;
	return colour * (0.08 + 0.26 * lines + 0.24 * sweep) + vec3(glare);
}

#include "res://scripts/view/cards/card_paper.gdshaderinc"
