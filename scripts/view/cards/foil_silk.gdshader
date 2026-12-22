shader_type canvas_item;
render_mode unshaded;

// "Seidenglanz": one broad, soft streak of light slides over the print with the lean,
// warm on one side and cool on the other, with a thin companion beside it.
vec3 foil(vec2 at, vec2 tilt, vec3 ink) {
	float way = at.x * 0.86 + at.y * 0.5 - 0.68 - tilt.x * 2.1 + tilt.y * 1.9;
	float streak = exp(-way * way * 16.0);
	float companion = exp(-(way - 0.3) * (way - 0.3) * 260.0);
	vec3 tone = mix(vec3(1.0, 0.93, 0.78), vec3(0.76, 0.92, 1.0), smoothstep(-0.28, 0.28, way));
	// Printed light catches more of it than black ink.
	float body = 0.55 + 0.75 * dot(ink, vec3(0.299, 0.587, 0.114));
	return tone * (0.27 * streak + 0.2 * companion) * body;
}

#include "res://scripts/view/cards/card_paper.gdshaderinc"
