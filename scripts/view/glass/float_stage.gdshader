shader_type canvas_item;
// The pieces are drawn over nothing: their soft edges come mixed with black.
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(c.rgb / max(c.a, 0.004), c.a);
}
