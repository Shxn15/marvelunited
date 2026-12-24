shader_type canvas_item;
// The dark panel as a plate far flatter than the artwork: the frame stays as it is drawn, and
// the shading runs over the height of the plate instead of breaking off in the middle.
uniform float height = 50.0;
varying float y;

void vertex() {
	y = VERTEX.y;
}

void fragment() {
	vec3 here = texture(TEXTURE, vec2(0.42, clamp(y / height, 0.04, 0.95))).rgb;
	COLOR.rgb += here - texture(TEXTURE, vec2(0.42, clamp(UV.y, 0.04, 0.95))).rgb;
}
