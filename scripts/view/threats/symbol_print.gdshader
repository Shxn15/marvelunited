// The print of an action symbol on its piece: the symbol on paper, and a light that runs over
// it once when the piece has been put down.
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 paper : source_color;
// Place of the light, from the lower left (0) to the upper right edge (1), and its strength.
uniform float glint = 0.0;
uniform float glint_strength = 0.0;

void fragment() {
	vec4 ink = texture(art, UV);
	vec3 print = mix(paper.rgb, ink.rgb, ink.a);
	float place = (UV.x + 1.0 - UV.y) * 0.5;
	float band = 1.0 - smoothstep(0.0, 0.13, abs(place - mix(-0.15, 1.15, glint)));
	ALBEDO = mix(print, vec3(1.0), band * band * glint_strength);
}
