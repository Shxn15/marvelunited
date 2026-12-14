shader_type sky;

uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;

void sky() {
	// Align the evening sun in the original equirectangular panorama with
	// the direction used for the west-facing walls and tree highlights.
	float longitude = atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.393;
	float latitude = 0.5 - asin(clamp(EYEDIR.y,-1.0,1.0)) / PI;
	COLOR = texture(panorama, vec2(longitude, latitude)).rgb;
}
