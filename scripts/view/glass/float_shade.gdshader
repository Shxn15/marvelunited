shader_type canvas_item;
// The coloured light below a floating piece.
uniform vec3 hue;
uniform float strength = 0.8;

void fragment() {
	float r = length((UV - 0.5) * 2.0);
	COLOR = vec4(hue, exp(-r * r * 3.2) * (1.0 - smoothstep(0.7, 1.0, r)) * strength);
}
