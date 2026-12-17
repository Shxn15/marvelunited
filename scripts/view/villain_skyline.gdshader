shader_type canvas_item;
render_mode unshaded;

// Treat the skyline's existing blue brushwork as the red channel.
// Keep the black ink, halftone and warm lights in the windows.
void fragment() {
	vec4 art = texture(TEXTURE, UV);
	float glow = max(art.r, art.b * 0.87);
	float lights = max(art.r - art.b * 0.45, 0.0);
	vec3 wine = vec3(glow, art.g * 0.27 + lights * 0.56, art.b * 0.22 + art.r * 0.23);
	COLOR = vec4(wine + vec3(0.018, 0.003, 0.018), art.a);
}
